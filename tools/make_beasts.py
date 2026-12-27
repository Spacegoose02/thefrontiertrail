"""Sculpts the horse and the ox in Blender, for art/beasts.

Run: pip install bpy scipy scikit-image pillow
     python3 tools/make_beasts.py <scratch folder>
     godot --headless --path . --import
     godot --headless --path . -s res://tools/pack_beasts.gd -- <scratch folder>

The clay is shaped in tools/beast_shapes.py. Blender then makes a light copy of it,
unfolds that copy, and bakes what was lost and how deep each fold lies into a
picture: red and green tilt the surface, and blue is how much sky it sees. Each
point also learns which bones carry it.
"""
import json
import sys
from pathlib import Path

import bpy
import numpy as np
from PIL import Image
from scipy.interpolate import CubicSpline
from scipy.ndimage import gaussian_filter, median_filter
from scipy.spatial import cKDTree

import beast_shapes
import tack

OUT = Path(sys.argv[1])
ART = Path(__file__).parent.parent / "art" / "beasts"
CELL = 0.006
FACES = {"horse": 15000, "ox": 15000}
PICTURE = 1024
# Where each bone turns, and which one carries it. Legs go left front, right
# front, left hind, right hind, each with an upper part, a lower part and a foot.
BONES = {
    "horse": [
        ("body", -1, (0, 1.15, 0)), ("neck", 0, (0, 1.24, -0.50)), ("crest", 1, (0, 1.60, -0.88)), ("head", 2, (0, 1.95, -1.11)),
        ("tail", 0, (0, 1.42, 0.80)), ("switch", 4, (0, 1.12, 0.93)),
        ("shoulder", 0, (0.15, 1.10, -0.58)), ("knee", 6, (0.152, 0.51, -0.585)), ("fetlock", 7, (0.150, 0.205, -0.575)),
        ("hip", 0, (0.16, 1.10, 0.52)), ("hock", 9, (0.155, 0.58, 0.725)), ("pastern", 10, (0.150, 0.220, 0.688)),
    ],
    "ox": [
        ("body", -1, (0, 1.02, 0)), ("neck", 0, (0, 1.10, -0.60)), ("crest", 1, (0, 1.20, -0.95)), ("head", 2, (0, 1.29, -1.17)),
        ("tail", 0, (0, 1.32, 0.76)), ("switch", 4, (0, 0.95, 0.865)),
        ("shoulder", 0, (0.19, 1.00, -0.58)), ("knee", 6, (0.183, 0.42, -0.584)), ("fetlock", 7, (0.186, 0.175, -0.575)),
        ("hip", 0, (0.20, 1.00, 0.47)), ("hock", 9, (0.195, 0.49, 0.640)), ("pastern", 10, (0.196, 0.175, 0.575)),
    ],
}


def smooth(low, high, x):
    t = np.clip((x - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def noise(p, size, seed):
    """Soft bumps, about one to each size meters."""
    luck = np.random.default_rng(seed)
    total = np.zeros(len(p))
    for _ in range(24):
        way = luck.normal(size=3)
        way *= luck.uniform(0.6, 1.5) / np.linalg.norm(way) / size
        total += np.sin(p @ way * np.pi + luck.uniform(0, 6.3))
    return total / 24 ** 0.5


def to_blender(points):
    return np.stack([points[:, 0], -points[:, 2], points[:, 1]], 1)


def from_blender(points):
    return np.stack([points[:, 0], points[:, 2], -points[:, 1]], 1)


def add_mesh(name, points, faces):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(to_blender(points).tolist(), [], faces.tolist())
    mesh.shade_smooth()
    thing = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(thing)
    return thing


def pick(*things):
    bpy.ops.object.select_all(action="DESELECT")
    for thing in things:
        thing.select_set(True)
    bpy.context.view_layer.objects.active = things[-1]


def points_of(thing):
    flat = np.empty(len(thing.data.vertices) * 3, np.float32)
    thing.data.vertices.foreach_get("co", flat)
    return from_blender(flat.reshape(-1, 3))


def normals_of(thing):
    flat = np.empty(len(thing.data.vertices) * 3, np.float32)
    thing.data.vertex_normals.foreach_get("vector", flat)
    return from_blender(flat.reshape(-1, 3))


def bake(name, clay):
    """The light copy with its picture."""
    clay.solid = gaussian_filter(clay.solid, 0.7)
    points, faces = clay.skin()
    high = add_mesh("high", points, faces)
    pick(high)
    low = high.copy()
    low.data = high.data.copy()
    bpy.context.scene.collection.objects.link(low)
    # Creases of skin and the play of muscle, too fine for the light copy.
    p, n = points_of(high), normals_of(high)
    fine = 0.0009 * noise(p * (1, 1, 2.2), 0.09, 1) + 0.0002 * noise(p, 0.02, 2)
    fold = np.sin((p[:, 1] * 0.55 - p[:, 2]) * 170 + noise(p, 0.10, 3) * 1.6)
    at_neck = smooth(-0.60, -0.72, p[:, 2]) * smooth(-1.10, -0.95, p[:, 2]) * smooth(0.02, 0.06, np.abs(p[:, 0]))
    fine += 0.0011 * fold * at_neck
    p = p + n * fine[:, None]
    high.data.vertices.foreach_set("co", to_blender(p).ravel())
    high.data.update()

    pick(low)
    thin = low.modifiers.new("thin", "DECIMATE")
    thin.ratio = FACES[name] / len(faces)
    bpy.ops.object.modifier_apply(modifier="thin")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.004)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(rotate=True, margin=0.006)
    bpy.ops.object.mode_set(mode="OBJECT")

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.world = scene.world or bpy.data.worlds.new("sky")
    paint = bpy.data.materials.new("paint")
    paint.use_nodes = True
    low.data.materials.append(paint)
    slot = paint.node_tree.nodes.new("ShaderNodeTexImage")
    paint.node_tree.nodes.active = slot
    pictures = {}
    for what, samples in (("NORMAL", 4), ("AO", 48)):
        image = bpy.data.images.new(what, PICTURE, PICTURE, alpha=False, float_buffer=True)
        image.colorspace_settings.name = "Non-Color"
        slot.image = image
        scene.cycles.samples = samples
        pick(high, low)
        bpy.ops.object.bake(type=what, use_selected_to_active=True, cage_extrusion=0.012, max_ray_distance=0.04, margin=8)
        flat = np.empty(PICTURE * PICTURE * 4, np.float32)
        image.pixels.foreach_get(flat)
        pictures[what] = flat.reshape(PICTURE, PICTURE, 4)[::-1, :, :3]
    both = pictures["NORMAL"].copy()
    # A ray that missed leaves a dot, which its neighbors can fill.
    calm = np.stack([median_filter(both[..., i], 7) for i in range(3)], -1)
    both = np.where(np.abs(both - calm).max(-1, keepdims=True) > 0.12, calm, both)
    both[..., 2] = gaussian_filter(pictures["AO"][..., 0], 1.0)
    Image.fromarray((np.clip(both, 0, 1) * 255 + 0.5).astype(np.uint8)).save(ART / f"{name}.png")
    return low


def corners(low):
    """Points split where the unfolded skin is cut: positions, normals, places on the picture and faces."""
    mesh = low.data
    mesh.calc_loop_triangles()
    loops = np.empty(len(mesh.loop_triangles) * 3, np.int32)
    mesh.loop_triangles.foreach_get("loops", loops)
    of = np.empty(len(mesh.loops), np.int32)
    mesh.loops.foreach_get("vertex_index", of)
    uv = np.empty(len(mesh.loops) * 2, np.float32)
    mesh.uv_layers.active.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)
    uv[:, 1] = 1 - uv[:, 1]
    keys = np.concatenate([of[loops][:, None], np.round(uv[loops] * 8192).astype(np.int32)], 1)
    _, first, index = np.unique(keys, axis=0, return_index=True, return_inverse=True)
    index = index.reshape(-1, 3)
    # Godot sees a face from the side where its corners run clockwise.
    return points_of(low)[of[loops[first]]], normals_of(low)[of[loops[first]]], uv[loops[first]], index[:, ::-1]


def carried(name, p):
    """How much each bone carries each point: columns are bones, with the legs of both sides."""
    bones = BONES[name]
    big = name == "ox"
    w = np.zeros((len(p), 18))
    y, z, aside = p[:, 1], p[:, 2], np.abs(p[:, 0])
    joint = lambda i: np.array(bones[i][2])
    along = lambda i, j, wide: smooth(-wide, wide, (p - joint(i)) @ ((joint(j) - joint(i)) / np.linalg.norm(joint(j) - joint(i))))
    neck = along(1, 2, 0.16) * smooth(-0.30, -0.50, z) * smooth(0.75, 0.95, y + 0.4 * smooth(-0.8, -0.9, z))
    crest = along(2, 3, 0.12) * neck
    way = np.array([0, -0.55, -0.83])
    head = smooth(-0.045, 0.055, (p - joint(3)) @ way) * neck
    ears = (y > joint(3)[1] + 0.02) * smooth(joint(3)[2] + 0.06, joint(3)[2] + 0.01, z)
    head = np.maximum(head, ears * neck)
    back = joint(4)[2]
    tail = smooth(back + 0.05, back + 0.13, z) * smooth(0.075, 0.045, aside) * smooth(0.3, 0.5, y)
    if not big:
        tail *= smooth(1.15, 1.25, y)
    switch = tail * smooth(joint(5)[1] + 0.12, joint(5)[1] - 0.12, y)
    w[:, 1], w[:, 2], w[:, 3] = neck - crest, crest - np.minimum(head, crest), np.minimum(head, crest)
    w[:, 1] = np.maximum(neck - np.maximum(crest, head), 0)
    w[:, 2] = np.maximum(crest - head, 0)
    w[:, 3] = head
    w[:, 4], w[:, 5] = tail - switch, switch
    for hind in (0, 1):
        at = 9 if hind else 6
        top, low, foot = joint(at), joint(at + 1), joint(at + 2)
        t = np.clip((top[1] - y) / (top[1] - low[1]), 0, 1)
        middle = top[2] + (low[2] - top[2]) * t
        reach = np.where(y > low[1] + 0.2, 0.0, 0.3)
        off = np.abs(z - middle)
        near = smooth(0.34 + reach, 0.20 + reach, off) if hind else smooth(0.28 + reach, 0.15 + reach, off)
        inner = (0.055, 0.12) if not big else (0.075, 0.155)
        apart = np.where(y > top[1] - 0.45, smooth(*inner, aside), 1.0)
        rise = smooth(top[1] + 0.16, top[1] - 0.20, y) if hind else smooth(top[1] + 0.08, top[1] - 0.22, y)
        leg = near * apart * rise * (1 - tail)
        below = smooth(low[1] + 0.07, low[1] - 0.05, y) * leg
        toe = smooth(foot[1] + 0.03, foot[1] - 0.03, y) * leg
        for side in (0, 1):
            mine = (p[:, 0] > 0) == bool(side)
            first = 6 + (hind * 2 + side) * 3
            w[:, first] = (leg - below) * mine
            w[:, first + 1] = (below - toe) * mine
            w[:, first + 2] = toe * mine
    w[:, 0] = 0
    total = w.sum(1)
    w /= np.maximum(total, 1)[:, None]
    w[:, 0] = np.maximum(1 - w.sum(1), 0)
    return w


def four(w):
    best = np.argsort(-w, axis=1)[:, :4]
    much = np.take_along_axis(w, best, 1)
    return best.astype(np.int32), (much / much.sum(1, keepdims=True)).astype(np.float32)


def round_part(center, radius, rings=10, sides=16):
    a = np.linspace(0, np.pi, rings)[:, None]
    b = np.linspace(0, 2 * np.pi, sides)[None]
    n = np.stack([np.sin(a) * np.cos(b), np.cos(a) * np.ones_like(b), np.sin(a) * np.sin(b)], -1).reshape(-1, 3)
    return n * radius + center, n, grid_faces(rings, sides)


def grid_faces(rows, columns):
    i = np.arange((rows - 1) * columns).reshape(rows - 1, columns)[:, :-1].ravel()
    return np.concatenate([np.stack([i, i + columns, i + 1], 1), np.stack([i + 1, i + columns, i + columns + 1], 1)])


def horn_part(path, sides=14):
    """A horn along a path, ringed at its root and drawn to a point."""
    path = np.array(path)
    t = np.linspace(0, 1, len(path))
    s = np.linspace(0, 1, 26)
    line = CubicSpline(t, path)(s)
    way = np.gradient(line, axis=0)
    way /= np.linalg.norm(way, axis=1, keepdims=True)
    up = np.cross(way, [0, 0, 1.0])
    up /= np.linalg.norm(up, axis=1, keepdims=True)
    side = np.cross(way, up)
    thick = 0.036 * (1 - s) ** 0.62 * (1 + 0.035 * np.sin(s * 70) * (s < 0.4)) + 0.002
    b = np.linspace(0, 2 * np.pi, sides)
    n = np.cos(b)[None, :, None] * up[:, None] + np.sin(b)[None, :, None] * side[:, None]
    return (line[:, None] + n * thick[:, None, None]).reshape(-1, 3), n.reshape(-1, 3), grid_faces(26, sides), np.repeat(s, sides)


class Locks:
    """Strips of hair, each hung along a line from its root."""

    def __init__(self):
        self.points, self.normals, self.uvs, self.faces, self.bones = [], [], [], [], []
        self.count = 0
        self.luck = np.random.default_rng(7)

    def hang(self, line, across, wide, bones):
        line = np.array(line)
        rows = len(line)
        way = np.gradient(line, axis=0)
        way /= np.linalg.norm(way, axis=1, keepdims=True) + 1e-9
        across = across - way * (way * across).sum(1, keepdims=True)
        across /= np.linalg.norm(across, axis=1, keepdims=True) + 1e-9
        out = np.cross(way, across)
        s = np.linspace(0, 1, rows)
        half = wide * 0.5 * (0.75 + 0.45 * np.sin(s * 2.4))[:, None]
        # Rounded a little, as a lock is.
        columns = np.array([-1.0, 0.0, 1.0])
        p = line[:, None] + across[:, None] * (half * columns[None])[..., None] + out[:, None] * (0.18 * half * (1 - columns[None] ** 2))[..., None]
        n = out[:, None] + across[:, None] * (columns * 0.55)[None, :, None]
        column = self.luck.integers(4)
        u = (column + 0.04 + 0.92 * (columns + 1) / 2) / 4
        self.points.append(p.reshape(-1, 3))
        self.normals.append((n / np.linalg.norm(n, axis=-1, keepdims=True)).reshape(-1, 3))
        self.uvs.append(np.stack(np.broadcast_arrays(u[None], s[:, None]), -1).reshape(-1, 2))
        self.faces.append(grid_faces(rows, 3) + self.count)
        self.bones.append(np.repeat(bones, 3, 0))
        self.count += rows * 3

    def all(self):
        return tuple(np.concatenate(part) for part in (self.points, self.normals, self.uvs, self.faces, self.bones))


def hair(name, clay, p):
    locks, luck = Locks(), np.random.default_rng(11)
    right = p[p[:, 0] > 0]
    beside = cKDTree(right[:, 1:])

    def side(y, z):
        near = beside.query_ball_point([y, z], 0.03)
        return right[near, 0].max() if near else None

    def bones_at(points):
        points = np.array(points)
        w = carried(name, points * (0, 1, 1))
        w[:, 6:] = 0
        return w / w.sum(1, keepdims=True)

    # The line along the back, filled in so that no gap is left between points.
    middle = p[np.abs(p[:, 0]) < 0.022]
    middle = np.concatenate([middle, (middle[:, None] + middle[cKDTree(middle).query(middle, 5)[1]]).reshape(-1, 3) / 2])
    if name == "horse":
        roots = []
        foot, top = np.array([1.50, -0.46]), clay.poll[1:]
        way = (top - foot) / np.linalg.norm(top - foot)
        up = np.array([-way[1], way[0]])
        for t in np.linspace(0, 1, 40):
            at = foot + (top - foot) * t
            near = middle[np.abs((middle[:, 1:] - at) @ way) < 0.03]
            roots.append(near[((near[:, 1:] - at) @ up).argmax(), 1:])
        roots = gaussian_filter(np.array(roots), (2, 0), mode="nearest")
        for layer in range(4):
            for i in range(46):
                t = np.clip((i + luck.uniform(-0.5, 0.5)) / 45, 0, 1)
                root = np.array([np.interp(t * 39, range(40), roots[:, k]) for k in (0, 1)])
                left = layer == 3
                long = (0.12 if left else (0.20 + 0.17 * np.sin(np.pi * min(t * 1.1 + 0.12, 1)))) * luck.uniform(0.8, 1.15)
                line, out = [], 0.0
                drift = luck.uniform(-0.02, 0.10) * long / 0.3
                for s in np.linspace(0, 1, 8):
                    y, z = root[0] + 0.012 * np.sin(s * np.pi) - long * s ** 1.15 - 0.012, root[1] + drift * s
                    skin = side(y, z)
                    rest = (skin if skin is not None else out) + 0.004 + 0.006 * layer * min(s * 4, 1)
                    out = max(out, rest) if s > 0.02 else 0.0
                    if s > 0.6:
                        out = out - 0.004
                    line.append([(out - 0.022 * (1 - min(s * 5, 1))) * (-1 if left else 1), y + 0.010 * (1 - min(s * 5, 1)), z])
                along = np.tile([0, way[0], way[1]], (8, 1)) * (-1 if left else 1)
                locks.hang(line, along, luck.uniform(0.045, 0.075), bones_at(np.tile([0, root[0], root[1]], (8, 1))))
        # The forelock, between the ears and down the brow.
        brow = clay.nose - clay.poll
        for i in range(12):
            aside, line = luck.uniform(-0.032, 0.032), []
            for s in np.linspace(0, 1, 7):
                at = clay.poll + brow * (s * luck.uniform(0.30, 0.34) - 0.02)
                near = middle[np.abs((middle - at) @ brow / np.linalg.norm(brow)) < 0.02]
                high = near[(near @ [0, 0.80, -0.60]).argmax()]
                line.append([aside * (1 + s), high[1] + 0.010 + 0.004 * (i % 3), high[2] - 0.006])
            line = gaussian_filter(np.array(line), (0.8, 0), mode="nearest")
            w = np.zeros((7, 18))
            w[:, 3] = 1
            locks.hang(line, np.tile([1.0, 0, 0], (7, 1)), 0.045, w)
    # The tail: full on a horse, a tuft at the end on an ox.
    horse = name == "horse"
    behind = middle[(middle[:, 1] > 0.5) & (middle[:, 2] > 0.6)]
    for i in range(64 if horse else 26):
        turn = luck.uniform(-np.pi, np.pi)
        if horse:
            start = luck.uniform(0, 1)
            y = 1.425 - 0.20 * start
            z = behind[np.abs(behind[:, 1] - y) < 0.03][:, 2].max() - 0.02
            long, spread = luck.uniform(0.75, 0.95) - 0.18 * start, 0.035 + 0.045 * luck.uniform()
        else:
            y, z = 0.66 - luck.uniform(0, 0.10), 0.862
            long, spread = luck.uniform(0.20, 0.27), 0.028
        line = []
        for s in np.linspace(0, 1, 11):
            full = np.sin(np.pi * min(s * 0.85 + 0.12, 1)) if horse else np.sin(np.pi * min(s * 0.9 + 0.1, 1))
            line.append([np.sin(turn) * spread * full, y - long * s + (0.02 * np.sin(s * np.pi) if horse else 0), z + np.cos(turn) * spread * full + (0.055 * np.sin(min(s * 2.4, 1) * np.pi / 2) if horse else 0)])
        w = np.zeros((11, 18))
        low = smooth(1.25, 0.95, np.array(line)[:, 1]) if horse else np.ones(11)
        w[:, 4], w[:, 5] = 1 - low, low
        locks.hang(line, np.tile([np.cos(turn), 0, -np.sin(turn)], (11, 1)), 0.055 if horse else 0.035, w)
    if not horse:
        for i in range(26):
            aside, back = luck.uniform(-0.07, 0.07), luck.uniform(-0.02, 0.03)
            root = clay.poll + [aside, 0.0, back]
            line = [root + np.array([aside * 0.35 * s, 0.018 * np.sin(s * 3) - 0.10 * s ** 1.5, -0.075 * s]) for s in np.linspace(0, 1, 6)]
            w = np.zeros((6, 18))
            w[:, 3] = 1
            locks.hang(line, np.tile([1.0, 0, 0], (6, 1)), 0.040, w)
    return locks.all()


def draw_locks():
    """Four locks side by side, each of many hairs that end at their own length."""
    size, luck = 1024, np.random.default_rng(3)
    light, solid = np.zeros((size, size), np.float32), np.zeros((size, size), np.float32)
    rows = np.arange(size)
    for column in range(4):
        for i in range(210):
            root = luck.normal(0, 0.19)
            root = np.clip(root, -0.44, 0.44)
            end = luck.uniform(0.62, 1.0) * (1 - 0.35 * abs(root))
            wave = luck.uniform(-0.03, 0.03) * np.sin(rows / size * luck.uniform(3, 8) + luck.uniform(0, 6))
            at = (column + 0.5 + root * (1 - 0.35 * (rows / size) ** 2) + wave) * size / 4
            fade = np.clip((end - rows / size) * 14, 0, 1)
            shade = luck.uniform(0.35, 1.0)
            for step in range(-2, 3):
                x = np.floor(at).astype(int) + step
                much = np.clip(1.25 - np.abs(x + 0.5 - at) / 1.15, 0, 1) * fade
                ok = (x >= column * 256 + 3) & (x < column * 256 + 253)
                r, c, m = rows[ok], x[ok], much[ok]
                light[r, c] = light[r, c] * (1 - m) + shade * m
                solid[r, c] = np.maximum(solid[r, c], m)
    # Between the hairs the color carries on, so that small copies have no dark rims.
    spread = gaussian_filter(light * solid, 6) / (gaussian_filter(solid, 6) + 1e-4)
    light = np.where(solid > 0.02, light, spread)
    grey = (np.clip(light, 0, 1) * 255).astype(np.uint8)
    Image.fromarray(np.stack([grey, grey, grey, (np.clip(solid, 0, 1) * 255).astype(np.uint8)], -1)).resize((512, 1024), Image.LANCZOS).save(ART / "locks.png")


def draw_coat():
    """A patch of short coat that repeats: red and green are its slope, blue its shade."""
    luck = np.random.default_rng(5)
    base = luck.normal(size=(512, 512)).astype(np.float32)
    hairs = gaussian_filter(base, (1.0, 9.0), mode="wrap")
    tufts = gaussian_filter(luck.normal(size=(512, 512)), (7, 22), mode="wrap")
    high = hairs / hairs.std() + 0.8 * tufts / tufts.std()
    across, down = np.roll(high, -1, 1) - np.roll(high, 1, 1), np.roll(high, 1, 0) - np.roll(high, -1, 0)
    pack = np.stack([0.5 - across * 0.10, 0.5 - down * 0.10, 0.5 + high * 0.11], -1)
    Image.fromarray((np.clip(pack, 0, 1) * 255).astype(np.uint8)).save(ART / "coat.png")


def write(name, what, array):
    array.tofile(OUT / f"{name}_{what}.bin")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    ART.mkdir(parents=True, exist_ok=True)
    draw_locks()
    draw_coat()
    for name in ("horse", "ox"):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        clay = getattr(beast_shapes, name)(CELL)
        low = bake(name, clay)
        p, n, uv, faces = corners(low)
        w = carried(name, p)
        legs = w[:, 6:].sum(1)
        head = w[:, 3]
        toward = clay.nose - clay.poll
        down_face = (p - clay.poll) @ toward / (toward @ toward)
        muzzle = head * smooth(0.72, 0.90, down_face)
        color = np.zeros((len(p), 4))
        if name == "horse":
            points = np.maximum(legs * smooth(0.66, 0.40, p[:, 1]), muzzle * 0.85)
            tips = head * smooth(clay.poll[1] + 0.05, clay.poll[1] + 0.13, p[:, 1])
            color[:, 0] = np.maximum(points, tips * 0.8)
        else:
            color[:, 0] = np.maximum(muzzle * smooth(0.80, 0.97, down_face), 0.5 * legs * smooth(0.40, 0.10, p[:, 1]))
        color[:, 1] = smooth(0.1, -0.7, n[:, 1]) * (1 - legs * 0.6) + 0.35 * smooth(0.2, 0.05, np.abs(p[:, 0])) * legs
        hoof = smooth(0.098, 0.086, p[:, 1]) if name == "horse" else smooth(0.082, 0.070, p[:, 1])
        color[:, 3] = hoof
        color[:, 0] = np.maximum(color[:, 0], hoof)
        # Around the eye the skin is bare and dark.
        for side in (-1, 1):
            far = np.linalg.norm(p - clay.eye[0] * (side, 1, 1), axis=1)
            color[:, 0] = np.maximum(color[:, 0], smooth(0.042, 0.026, far))
        around = np.arctan2(p[:, 0], p[:, 1] - 1.05) * 0.35
        parts = {"skin": (p, n, uv, faces, w, color, np.stack([p[:, 2], around], 1))}
        head_only = lambda count: np.tile(np.eye(18)[3], (count, 1))
        eyes = [round_part(clay.eye[0] * (side, 1, 1), clay.eye[1]) for side in (-1, 1)]
        joined = [[], [], [], [], []]
        count = 0
        for q, m, f in eyes:
            joined[0].append(q); joined[1].append(m); joined[3].append(f + count)
            count += len(q)
        parts["eyes"] = (np.concatenate(joined[0]), np.concatenate(joined[1]), np.zeros((count, 2)), np.concatenate(joined[3]), head_only(count), np.zeros((count, 4)), np.zeros((count, 2)))
        if name == "ox":
            q, m, f, s = horn_part(clay.horn)
            flip = q * (-1, 1, 1), m * (-1, 1, 1), f[:, ::-1] + len(q)
            tip = np.tile(smooth(0.55, 0.95, s), 2)
            parts["horns"] = (np.concatenate([q, flip[0]]), np.concatenate([m, flip[1]]), np.zeros((2 * len(q), 2)), np.concatenate([f, flip[2]]), head_only(2 * len(q)), np.stack([tip * 0.8, 0 * tip, 0 * tip, 0 * tip + 1], 1), np.stack([np.tile(s, 2), 0 * tip], 1))
        q, m, u, f, b = hair(name, clay, p)
        parts["hair"] = (q, m, u, f, b, np.ones((len(q), 4)), np.zeros((len(q), 2)))
        for what, (q, m, u, f, b, c, r) in parts.items():
            which, much = four(b)
            # Turn every face to look the way its corners do.
            a = np.cross(q[f[:, 2]] - q[f[:, 0]], q[f[:, 1]] - q[f[:, 0]])
            wrong = (a * m[f].sum(1)).sum(1) < 0
            f = np.where(wrong[:, None], f[:, ::-1], f)
            for part, array in (("points", q), ("normals", m), ("uvs", u), ("weights", much), ("colors", c), ("rest", r)):
                write(f"{name}_{what}", part, np.asarray(array, np.float32))
            write(f"{name}_{what}", "bones", which)
            write(f"{name}_{what}", "faces", np.asarray(f, np.int32))
            print(name, what, len(q), "points", len(f), "faces")
        for what, (q, m, u, f, c, r) in tack.make(name, clay, p, faces).items():
            for part, array in (("points", q), ("normals", m), ("uvs", u), ("colors", c), ("rest", r)):
                write(f"{name}_{what}", part, np.asarray(array, np.float32))
            write(f"{name}_{what}", "faces", np.asarray(f, np.int32))
            print(name, what, len(q), "points", len(f), "faces")
        (OUT / f"{name}.json").write_text(json.dumps({"parts": list(parts), "bones": [[a, b, list(at)] for a, b, at in BONES[name]]}))


main()
