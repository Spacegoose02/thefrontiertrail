"""Makes your own hands in Blender, as you see them when you hold something, for art/people.

Run: python3 tools/make_hands.py <ara3d-data assets folder> <scratch folder>
     godot --headless --path . --import
     godot --headless --path . -s res://tools/pack_hands.gd -- <scratch folder>

The hands are MakeHuman's, which are CC0. Every finger closes until it touches what is
held, and then the thumb reaches around the other side. What is held lies along z with
the thumb toward negative z, and the palm faces it from the side: the right hand lies at
its right. The hand that pinches points along negative z with its thumb up.
"""
import json
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from PIL import Image
from scipy.optimize import least_squares

import make_goods as goods
from make_clothes import Figure, smooth, turn_between
from make_people import ART, BASE_META, FACE_POINTS, FACE_UVS, OUT, SOURCE, UVS

# The part of MakeHuman's skin pictures that holds both hands: left, right, bottom, top.
PATCH = (0.352, 0.772, 0.0, 0.205)
# Which hand, how far across the palm the thing lies (degrees), how thick it is, and
# how far each joint bends where a finger does not close all the way.
POSES = {
    "rod": ("R", 38, 0.0165, {}),
    "stock": ("R", 38, 0.0225, {2: (38, 42, 22)}),
    "fore": ("L", 34, 0.0190, {}),
    "rein_left": ("L", 8, 0.0110, {}),
    "rein_right": ("R", 8, 0.0110, {}),
    "pinch": ("L", None, 0.0, {2: (46, 48, 22), 3: (56, 54, 28), 4: (64, 60, 34), 5: (68, 62, 36)}),
}
# Which way the forearm goes from the wrist, as scripts/hand.gd lays the sleeve.
FOREARMS = {
    "rod": (0.35, -0.41, 0.84), "stock": (0.3, -0.65, 0.7), "fore": (-0.66, 0.35, 0.67),
    "rein_left": (-0.47, 0.67, 0.57), "rein_right": (0.47, 0.67, 0.57), "pinch": (-0.50, -0.28, 0.82),
}
MOST = (88, 102, 66)
FLESH = 0.0078


def unit(v):
    return v / np.linalg.norm(v)


def spin(axis, angle):
    x, y, z = unit(axis)
    k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + np.sin(angle) * k + (1 - np.cos(angle)) * k @ k


def from_line(p, at, way):
    q = np.atleast_2d(p) - at
    return np.linalg.norm(q - np.outer(q @ way, way), axis=1)


def along(p, chain):
    """How far each point is from a finger, and how far along it lies."""
    best, place, before = np.full(len(p), 9.0), np.zeros(len(p)), 0.0
    for i, (a, b) in enumerate(zip(chain[:-1], chain[1:])):
        long = np.linalg.norm(b - a)
        t = (p - a) @ (b - a) / long**2
        low = -1.0 if i == 0 else 0.0
        t = np.clip(t, low, 1)
        far = np.linalg.norm(p - a - t[:, None] * (b - a), axis=1)
        near = far < best
        best[near], place[near] = far[near], (before + t * long)[near]
        before += long
    return best, place


class Hand:
    def __init__(self, figure, mark):
        joints = BASE_META["joints"]
        p = figure.points
        at = lambda name: p[joints[name]].mean(0)
        self.right = mark == "R"
        self.wrist = figure.at["wrist", 1 if self.right else -1]
        elbow = figure.at["elbow", 1 if self.right else -1]
        self.chains = {f: np.array([at(f"finger{f}-{k}.{mark}____head") for k in (1, 2, 3)] + [at(f"finger{f}-3.{mark}____tail")]) for f in range(1, 6)}
        self.a = unit(self.chains[3][0] - self.wrist)
        c = self.chains[2][0] - self.chains[5][0]
        self.c = unit(c - self.a * (c @ self.a))
        self.n = np.cross(self.c, self.a) if self.right else np.cross(self.a, self.c)
        fore = self.fore = unit(self.wrist - elbow)
        beside = p[:, 0] > 0 if self.right else p[:, 0] < 0
        mine = beside & ((p - self.wrist) @ fore > -0.055) & (np.linalg.norm(p - self.wrist, axis=1) < 0.30)
        body = (FACE_POINTS < 13380).all(1)
        which = body & mine[FACE_POINTS].all(1)
        quads = FACE_POINTS[which]
        used, inner = np.unique(quads, return_inverse=True)
        self.p, self.f, self.uv = p[used].copy(), inner.reshape(-1, 4), UVS[FACE_UVS[which]]
        fars, places = zip(*(along(self.p, self.chains[k]) for k in range(1, 6)))
        self.nearest = np.argmin(fars, 0) + 1
        self.place = np.array(places)

    def turned(self, finger, k, turn):
        """Turns a finger from one of its joints on."""
        chain = self.chains[finger]
        here = chain[k].copy()
        start = np.linalg.norm(np.diff(self.rest[finger], axis=0), axis=1)[:k].sum()
        soft = (0.013, 0.013) if k == 0 and finger > 1 else (0.022, 0.012) if k == 0 else (0.0065, 0.0065)
        share = smooth(start - soft[0], start + soft[1], self.place[finger - 1]) * (self.nearest == finger)
        self.p = self.p * (1 - share[:, None]) + (here + (self.p - here) @ turn.T) * share[:, None]
        chain[k:] = here + (chain[k:] - here) @ turn.T

    def hinge(self, finger, k):
        way = unit(self.chains[finger][k + 1] - self.chains[finger][k])
        return unit(np.cross(way, self.palm[finger]))

    def bend(self, finger, k, angle):
        turn = spin(self.hinge(finger, k), angle)
        self.palm[finger] = turn @ self.palm[finger]
        self.turned(finger, k, turn)

    def close(self, name):
        _, slant, thick, given = POSES[name]
        self.rest = {f: c.copy() for f, c in self.chains.items()}
        self.palm = {f: self.n.copy() for f in range(2, 6)}
        # Fingers lie side by side when they hold something.
        middle = unit(self.chains[3][3] - self.chains[3][0])
        for f in (2, 4, 5):
            way = unit(self.chains[f][3] - self.chains[f][0])
            flat = lambda v: unit(v - self.n * (v @ self.n))
            angle = np.arctan2(np.cross(flat(way), flat(middle)) @ self.n, flat(way) @ flat(middle))
            self.turned(f, 0, spin(self.n, angle * 0.85))
        if slant is None:
            self.d = self.a
            for f, bends in given.items():
                for k in range(3):
                    self.bend(f, k, np.radians(bends[k]))
            tip = self.chains[2][3] - unit(self.chains[2][3] - self.chains[2][2]) * 0.007
            pad = tip + self.palm[2] * FLESH
            self.at = pad + self.palm[2] * 0.0045
            self.thumb(lambda ball, end: [ball - (self.at + self.palm[2] * (0.0045 + FLESH * 1.15))], unit(self.chains[2][3] - self.chains[2][2]))
            return
        d = self.d = unit(np.cos(np.radians(slant)) * self.c + np.sin(np.radians(slant)) * self.a)
        base = np.mean([self.chains[f][0] for f in range(2, 6)], 0) - self.a * 0.010
        near = np.linalg.norm((self.p - base) - np.outer((self.p - base) @ self.n, self.n), axis=1) < 0.018
        deep = np.percentile((self.p[near] - base) @ self.n, 97)
        self.at = base + self.n * (deep + thick - 0.002)
        for f in range(2, 6):
            for k in range(3):
                if f in given:
                    self.bend(f, k, np.radians(given[f][k]))
                    continue
                chain = self.chains[f]
                for step in range(MOST[k]):
                    turn = spin(self.hinge(f, k), np.radians(step + 1))
                    end = chain[k] + turn @ (chain[k + 1] - chain[k])
                    line = chain[k] + np.linspace(0.35, 1, 7)[:, None] * (end - chain[k])
                    if from_line(line, self.at, d).min() < thick + FLESH * (0.95 if k == 2 else 1.05):
                        break
                self.bend(f, k, np.radians(step))
        side = unit(np.cross(d, self.n))
        side = side if side @ self.a < 0 else -side
        spot = self.at + d * (0.052 if thick > 0.012 else 0.030) + unit(0.95 * self.n + 0.55 * side) * (thick + FLESH * 1.1)

        def held(ball, end):
            return [(ball - spot) * 0.8, [min(from_line(end, self.at, d)[0] - thick - FLESH, 0) * 2]]

        self.thumb(held, None)

    def thumb(self, held, meet):
        """Brings the ball of the thumb where it belongs, bending as little as it can."""
        chain = self.chains[1].copy()
        hinge = unit(np.cross(chain[2] - chain[1], self.n * 0.5 - self.c * 0.9))

        def moved(x):
            q = chain.copy()
            turn = spin(x[:3] + 1e-9, np.linalg.norm(x[:3]) + 1e-12)
            turns = [turn]
            q[1:] = q[0] + (q[1:] - q[0]) @ turn.T
            axis = turn @ hinge
            for k in (1, 2):
                bend = spin(axis, x[2 + k])
                q[k + 1:] = q[k] + (q[k + 1:] - q[k]) @ bend.T
                turns.append(bend)
            return q, turns, axis

        def cost(x):
            q, _, axis = moved(x)
            way = unit(q[3] - q[2])
            inward = np.cross(axis, way)
            ball = q[3] - way * 0.010
            parts = held(ball, (q[2] + q[3]) / 2)
            if meet is not None:
                parts.append([(way @ meet - 0.75) * 0.012])
            return np.concatenate([np.ravel(v) for v in parts] + [x[:3] * 0.0035, (x[3:] - [0.35, 0.40]) * 0.0030])

        found = least_squares(cost, np.array([0, 0, 0, 0.3, 0.35]), bounds=([-1.2] * 3 + [-0.1, -0.15], [1.2] * 3 + [0.95, 1.15]))
        _, turns, _ = moved(found.x)
        for k in range(3):
            self.turned(1, k, turns[k])
        print("  thumb", np.round(np.degrees(found.x)), "off by mm", np.round(1000 * np.linalg.norm(cost(found.x)[:3]), 1))

    def fold(self, way):
        """Bends what is left of the forearm to go up the sleeve, and thins it there."""
        behind = (self.p - self.wrist) @ -self.fore
        turn = turn_between(-self.fore, way)
        share = smooth(-0.022, 0.020, behind) * (1.0)
        q = self.p - self.wrist
        self.p = self.wrist + q * (1 - share[:, None]) + (q @ turn.T) * share[:, None]
        thin = 1 - 0.22 * smooth(0.004, 0.040, behind)
        q = self.p - self.wrist
        middle = np.outer(np.maximum(q @ way, 0), way)
        self.p = self.wrist + middle + (q - middle) * thin[:, None]

    def frame(self, name):
        """What turns the hand to how the game holds it."""
        x = -self.n if self.right else self.n
        z = -self.d
        x = unit(x - z * (x @ z))
        return np.stack([x, np.cross(z, x), z])


def write(name, points, faces, uv, about):
    """Rounds the hand off, and works out how much sky each spot sees."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x, -z, y) for x, y, z in points], [], faces.tolist())
    layer = mesh.uv_layers.new(name="map")
    layer.data.foreach_set("uv", uv.reshape(-1).astype(np.float32))
    piece = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(piece)
    bpy.context.view_layer.objects.active = piece
    # Rounding draws the joints in a little, so they are eased first.
    ease = piece.modifiers.new("ease", "CORRECTIVE_SMOOTH")
    ease.iterations, ease.factor, ease.rest_source = 3, 0.35, "ORCO"
    round_off = piece.modifiers.new("round", "SUBSURF")
    round_off.levels = round_off.render_levels = 1
    done = piece.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    done.calc_loop_triangles()
    p = np.array([v.co for v in done.vertices])
    normals = np.array([v.normal for v in done.vertices])
    loops = np.array([t.loops for t in done.loop_triangles])
    corner = np.array([l.vertex_index for l in done.loops])
    at = np.array([u.uv for u in done.uv_layers[0].data])
    tree = BVHTree.FromPolygons([Vector(v) for v in p], [tuple(t.vertices) for t in done.loop_triangles])
    luck = np.random.default_rng(3)
    rays = luck.normal(size=(56, 3))
    rays /= np.linalg.norm(rays, axis=1, keepdims=True)
    open_to = np.zeros(len(p))
    for i in range(len(p)):
        up = rays @ normals[i]
        total = seen = 0.0
        for ray, lift in zip(rays, up):
            ray, lift = (ray, lift) if lift > 0 else (-ray, -lift)
            total += lift
            hit = tree.ray_cast(Vector(p[i] + normals[i] * 0.0006), Vector(ray), 0.06)
            seen += lift * (1.0 if hit[0] is None else min(hit[3] / 0.06, 1.0) ** 0.7)
        open_to[i] = seen / total
    key, back = np.unique(np.round(np.concatenate([corner[:, None], at * 40000], 1)).astype(int), axis=0, return_inverse=True)
    first = np.zeros(len(key), int)
    first[back.reshape(-1)] = np.arange(len(corner))
    vertex = corner[first]
    turn = lambda q: np.stack([q[:, 0], q[:, 2], -q[:, 1]], 1).astype(np.float32)
    left, right, bottom, top = PATCH
    where = np.stack([(at[first, 0] - left) / (right - left), 1 - (at[first, 1] - bottom) / (top - bottom)], 1).astype(np.float32)
    for what, data in (("points", turn(p[vertex])), ("normals", turn(normals[vertex])), ("uvs", where), ("open", open_to[vertex].astype(np.float32)), ("faces", back.reshape(-1)[loops][:, ::-1].astype(np.int32))):
        np.ascontiguousarray(data).tofile(OUT / f"{name}_{what}.bin")
    (OUT / f"{name}.json").write_text(json.dumps(about))
    print(name, len(vertex), "points", len(loops), "faces", flush=True)


def sleeve():
    """A shirt sleeve from the wrist up past the elbow, along z, gathered into a cuff."""
    goods.OUT = OUT
    bpy.ops.wm.read_factory_settings(use_empty=True)
    t = goods.Thing()
    sides, rows = 56, 74
    points = []
    for r in range(rows):
        u = r / (rows - 1)
        x = 0.008 + 0.50 * u
        for k in range(sides):
            a = 2 * np.pi * k / sides
            full = smooth(0.045, 0.13, x)
            size = 0.0350 + 0.0185 * full + 0.010 * smooth(0.16, 0.42, x)
            size += 0.0022 * np.sin(a * 13 + 2 * np.sin(a * 2)) * np.exp(-((x - 0.066) / 0.026) ** 2)
            # Folds run around where the arm bends, and slant along the rest.
            size += full * (0.0040 * np.sin(x * 105 + 1.7 * np.sin(a) + 0.8 * np.sin(3 * a)) * (0.35 + 0.65 * np.sin(a / 2 + 0.6) ** 2) + 0.0026 * np.sin(x * 47 - 2 * a) + 0.0020 * np.sin(5 * a + x * 24))
            droop = -0.010 * full
            points.append((x, size * np.cos(a) * 1.04, size * np.sin(a) * 0.95 + droop))
    faces = [(r * sides + k, (r + 1) * sides + k, (r + 1) * sides + (k + 1) % sides, r * sides + (k + 1) % sides) for r in range(rows - 1) for k in range(sides)]
    uv = [((r + (c in (1, 2))) * 0.0068 * 1.8, (k + (c in (2, 3))) * 0.0056 * 1.8) for r in range(rows - 1) for k in range(sides) for c in range(4)]
    t.sheet(points, [f[::-1] for f in faces], (1.0, 1.0, 1.0), goods.CLOTH, [uv[i + 3 - c] for i in range(0, len(uv), 4) for c in range(4)])
    # The cuff: a doubled band with an edge you can see, and a bone button.
    profile = [(0.050, 0.0345), (0.049, 0.0385), (0.045, 0.0395), (0.025, 0.0388), (0.004, 0.0380), (0.0005, 0.0372), (0.0, 0.0360), (0.003, 0.0345), (0.030, 0.0335)]
    ring = 48
    points = [(x, r * np.cos(a) * 1.04, r * np.sin(a) * 0.95) for x, r in profile for a in np.linspace(0, 2 * np.pi, ring + 1)[:-1]]
    faces = [(r * ring + k, r * ring + (k + 1) % ring, (r + 1) * ring + (k + 1) % ring, (r + 1) * ring + k) for r in range(len(profile) - 1) for k in range(ring)]
    faces = [f[::-1] for f in faces]
    t.sheet(points, faces, (1.0, 1.0, 1.0), goods.CLOTH, [(points[i][0] * 1.8, np.arctan2(points[i][2], points[i][1]) * 0.037 * 1.8) for f in faces for i in f])
    a = 0.75
    out = np.array([0, np.cos(a), np.sin(a)])
    t.pole([np.array([0.024, 0, 0]) + out * h for h in (0.0375, 0.0400, 0.0410)], [0.0058, 0.0062, 0.0050], (0.86, 0.80, 0.66), goods.SMOOTH, 14, shine=0.35)
    t.finish("sleeve")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for sex, who in (("male", "man"), ("female", "woman")):
        picture = Image.open(SOURCE / "textures" / f"skin_young_caucasian_{sex}.jpg").convert("RGB")
        wide, high = picture.size
        left, right, bottom, top = PATCH
        part = picture.crop((round(left * wide), round((1 - top) * high), round(right * wide), round((1 - bottom) * high)))
        part.resize((1024, 512), Image.LANCZOS).save(ART / "people" / f"hands_{who}.jpg", quality=90)
        figure = Figure(sex)
        for name, (mark, *_) in POSES.items():
            hand = Hand(figure, mark)
            hand.close(name)
            frame = hand.frame(name)
            hand.fold(unit(np.array(FOREARMS[name])) @ frame)
            game = lambda q: (q - hand.at) @ frame.T
            wrist = game(hand.wrist)
            write(f"{who}_{name}", game(hand.p), hand.f, hand.uv, {"wrist": wrist.tolist(), "way": (frame @ hand.a).tolist()})
    sleeve()


if __name__ == "__main__":
    main()
