"""Makes the everyday things that stand about a town in Blender, for art/goods.

Run: python3 tools/make_goods.py <scratch folder> [names]
     godot --headless --path . -s res://tools/pack_goods.gd -- <scratch folder>

Every board, stave and stick is a piece of its own with worn edges, sacks are cloth that
falls, and the shade that things cast on themselves is baked into the vertex colors.
Colors and materials are those of scripts/mesh_kit.gd. Along x lies the grain.
"""
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector, noise

OUT = Path(sys.argv[1])
WOOD, HEWN, CLOTH, STRAW, BARK, SMOOTH = 0, 1, 9, 10, 11, 13
SPAN = {WOOD: 1.3, HEWN: 2.4, CLOTH: 0.22, STRAW: 0.9, BARK: 1.3, SMOOTH: 0.7}
OAK = (0.44, 0.33, 0.215)
GREY = (0.43, 0.375, 0.305)
PINE = (0.56, 0.435, 0.275)
IRON = (0.20, 0.185, 0.17)
SACKING = (0.60, 0.51, 0.37)
luck = np.random.default_rng(1849)


def tone(color, much=0.10):
    return tuple(np.clip(np.array(color) * (1 + luck.uniform(-much, much)) * (1 + luck.uniform(-0.02, 0.02, 3)), 0, 1))


class Thing:
    """One thing, gathered from pieces."""

    def __init__(self):
        self.pieces = []

    def add(self, points, faces, color, kind, place=Matrix(), bevel=0.0, shine=0.0, warp=None, smooth=True, rough=0.0, ends=None, uv=None):
        """Points lie as they were sawn, and place says where the piece ends up. warp
        bends it on the way. ends is the color of sawn ends."""
        mesh = bpy.data.meshes.new("piece")
        mesh.from_pydata([tuple(p) for p in points], [], [tuple(int(i) for i in f) for f in faces])
        mesh.validate()
        piece = bpy.data.objects.new("piece", mesh)
        bpy.context.scene.collection.objects.link(piece)
        if bevel:
            one = piece.modifiers.new("bevel", "BEVEL")
            one.width, one.segments, one.limit_method, one.angle_limit = bevel, 2, "ANGLE", math.radians(40)
            one.harden_normals = False
            done = bpy.data.meshes.new_from_object(piece.evaluated_get(bpy.context.evaluated_depsgraph_get()))
            piece.modifiers.clear()
            piece.data = mesh = done
        n = len(mesh.vertices)
        p = np.empty(n * 3, np.float32)
        mesh.vertices.foreach_get("co", p)
        p = p.reshape(-1, 3)
        # Places on the picture, measured before anything bends.
        shift = luck.uniform(0, 9, 2)
        places = mesh.uv_layers.new(name="map") if not mesh.uv_layers else mesh.uv_layers[0]
        tint = mesh.color_attributes.new("paint", "FLOAT_COLOR", "CORNER")
        stuff = mesh.attributes.new("kind", "FLOAT2", "FACE")
        for face in mesh.polygons:
            side = np.abs(np.array(face.normal))
            most = int(side.argmax())
            end = most == 0 and ends is not None
            stuff.data[face.index].vector = (WOOD if end else kind, shine)
            for loop in face.loop_indices:
                q = p[mesh.loops[loop].vertex_index]
                if uv is not None:
                    at = uv(q)
                elif most == 0:
                    at = (q[1], q[2])
                else:
                    at = (q[0], q[2] if most == 1 else q[1])
                places.data[loop].uv = ((at[0] + shift[0]) / SPAN[kind], (at[1] + shift[1]) / SPAN[kind])
                tint.data[loop].color = (*(ends if end else color), 1)
        if rough:
            for i, q in enumerate(p):
                q += np.array(noise.noise_vector(Vector(q * 9 + shift[0]))) * rough
        if warp:
            p = np.array([warp(q) for q in p], np.float32)
        mesh.vertices.foreach_set("co", p.ravel())
        mesh.transform(place)
        if place.determinant() < 0:
            mesh.flip_normals()
        if smooth:
            mesh.shade_smooth()
        mesh.update()
        self.pieces.append(piece)
        return self

    def board(self, size, color, at=(0, 0, 0), turn=(0, 0, 0), bevel=0.006, cuts=1, kind=WOOD, ends=None, rough=0.0012, **more):
        """Its length is along x."""
        x, y, z = np.array(size) / 2
        rows = np.linspace(-x, x, cuts + 1)
        p = [(r, sy * y, sz * z) for r in rows for sy, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        f = [(0, 3, 2, 1), (cuts * 4, cuts * 4 + 1, cuts * 4 + 2, cuts * 4 + 3)]
        for r in range(cuts):
            for k in range(4):
                m = (k + 1) % 4
                f.append((r * 4 + k, r * 4 + m, r * 4 + 4 + m, r * 4 + 4 + k))
        place = Matrix.Translation(Vector(at)) @ Euler(turn).to_matrix().to_4x4()
        return self.add(p, f, tone(color), kind, place, bevel, ends=ends, rough=rough, **more)

    def pole(self, line, thick, color, kind=WOOD, sides=10, ends=None, shine=0.0, rough=0.0, bumps=0.0, closed=False):
        """A round stick or cord along a line."""
        line = np.array(line, float)
        n = len(line)
        thick = np.broadcast_to(thick, n)
        way = np.gradient(line, axis=0)
        if closed:
            way = np.roll(line, -1, 0) - np.roll(line, 1, 0)
        way /= np.linalg.norm(way, axis=1, keepdims=True)
        side = np.cross(way, [0.0, 0, 1.0]) if abs(way[0][2]) < 0.8 else np.cross(way, [0.0, 1.0, 0])
        side /= np.linalg.norm(side, axis=1, keepdims=True)
        other = np.cross(way, side)
        a = np.linspace(0, 2 * np.pi, sides + 1)[:-1]
        size = 1 + bumps * np.array([[noise.noise(Vector((r * 0.35, math.cos(b) * 1.3 + thick[0] * 90, math.sin(b) * 1.3))) for b in a] for r in range(n)])
        p = line[:, None] + (np.cos(a)[None, :, None] * side[:, None] + np.sin(a)[None, :, None] * other[:, None]) * (thick[:, None] * size)[..., None]
        far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
        p = p.reshape(-1, 3)
        rows = n if closed else n - 1
        f = [(r * sides + k, r * sides + (k + 1) % sides, (r + 1) % n * sides + (k + 1) % sides, (r + 1) % n * sides + k) for r in range(rows) for k in range(sides)]
        mesh = self.sheet(p, f, color, kind, [(far[min(r + (1 if c in (2, 3) else 0), n - 1)], (k + (1 if c in (1, 2) else 0)) * 2 * math.pi / sides * thick.mean()) for r in range(rows) for k in range(sides) for c in range(4)], shine, rough)
        if not closed:
            for row, at in ((0, -1), (n - 1, 1)):
                ring = p.reshape(n, sides, 3)[row]
                middle = ring.mean(0) + way[row] * at * thick[row] * 0.10
                rim = middle + (ring - middle) * 0.86
                q = np.concatenate([ring, rim, [middle]])
                g = [(k, (k + 1) % sides, sides + (k + 1) % sides, sides + k) for k in range(sides)] + [(sides + k, sides + (k + 1) % sides, 2 * sides) for k in range(sides)]
                if at < 0:
                    g = [t[::-1] for t in g]
                flat = lambda v: ((v - middle) @ side[row], (v - middle) @ other[row])
                self.sheet(q, g, ends or color, WOOD if ends else kind, [flat(q[i]) for t in g for i in t], shine, 0)
        return self

    def sheet(self, points, faces, color, kind, uv, shine=0.0, rough=0.0):
        mesh = bpy.data.meshes.new("piece")
        mesh.from_pydata([tuple(p) for p in points], [], [tuple(int(i) for i in f) for f in faces])
        piece = bpy.data.objects.new("piece", mesh)
        bpy.context.scene.collection.objects.link(piece)
        shift = luck.uniform(0, 9, 2)
        places, tint = mesh.uv_layers.new(name="map"), mesh.color_attributes.new("paint", "FLOAT_COLOR", "CORNER")
        stuff = mesh.attributes.new("kind", "FLOAT2", "FACE")
        for i, at in enumerate(uv):
            places.data[i].uv = ((at[0] + shift[0]) / SPAN[kind], (at[1] + shift[1]) / SPAN[kind])
            tint.data[i].color = (*color, 1)
        for one in stuff.data:
            one.vector = (kind, shine)
        if rough:
            for v in mesh.vertices:
                v.co += noise.noise_vector(v.co * 7 + Vector((shift[0], 0, 0))) * rough
        mesh.shade_smooth()
        self.pieces.append(piece)
        return self

    def finish(self, name):
        """Joins it, bakes its shade, and writes it for the game."""
        bpy.ops.object.select_all(action="DESELECT")
        for piece in self.pieces:
            piece.select_set(True)
        whole = self.pieces[0]
        bpy.context.view_layer.objects.active = whole
        bpy.ops.object.join()
        mesh = whole.data
        shade = mesh.color_attributes.new("shade", "FLOAT_COLOR", "CORNER")
        mesh.color_attributes.active_color = shade
        scene = bpy.context.scene
        scene.render.engine = "CYCLES"
        scene.cycles.samples = 24
        scene.world = scene.world or bpy.data.worlds.new("sky")
        scene.world.light_settings.distance = 0.5
        low = min(v.co.z for v in mesh.vertices)
        bpy.ops.mesh.primitive_plane_add(size=8, location=(0, 0, low))
        ground = bpy.context.object
        bpy.ops.object.select_all(action="DESELECT")
        whole.select_set(True)
        bpy.context.view_layer.objects.active = whole
        bpy.ops.object.bake(type="AO", target="VERTEX_COLORS")
        bpy.data.objects.remove(ground)
        mesh = whole.data
        mesh.calc_loop_triangles()
        loops = np.array([t.loops[:] for t in mesh.loop_triangles])
        of = np.array([t.polygon_index for t in mesh.loop_triangles])
        n = len(mesh.loops)

        def read(data, what, size, count):
            flat = np.empty(count * size, np.float32)
            data.foreach_get(what, flat)
            return flat.reshape(-1, size)

        corner = np.empty(n, np.int32)
        mesh.loops.foreach_get("vertex_index", corner)
        p = read(mesh.vertices, "co", 3, len(mesh.vertices))[corner]
        normal = read(mesh.corner_normals, "vector", 3, n)
        uv = read(mesh.uv_layers["map"].data, "uv", 2, n)
        paint = read(mesh.color_attributes["paint"].data, "color", 4, n)
        dark = read(mesh.color_attributes["shade"].data, "color", 4, n)[:, :1]
        kind = read(mesh.attributes["kind"].data, "vector", 2, len(mesh.polygons))
        each = np.zeros((n, 2), np.float32)
        each[loops.ravel()] = np.repeat(kind[of], 3, 0)
        # Neighbors share their shade, so that no triangle stands out.
        total, count = np.zeros(len(mesh.vertices)), np.zeros(len(mesh.vertices))
        np.add.at(total, corner, dark[:, 0])
        np.add.at(count, corner, 1)
        dark = 0.5 * dark + 0.5 * (total / np.maximum(count, 1))[corner][:, None]
        color = paint.copy()
        # Colors here are as the eye sees them, so half the light is not half the number.
        color[:, :3] *= (0.22 + 0.78 * np.clip(dark, 0, 1)) ** 0.62
        game = lambda v: np.stack([v[:, 0], v[:, 2], -v[:, 1]], 1)
        rows = np.concatenate([game(p), game(normal), uv, color, each], 1).astype(np.float32)
        used = loops[:, ::-1].ravel()
        _, first, index = np.unique(np.round(rows[used] * 20000).astype(np.int64), axis=0, return_index=True, return_inverse=True)
        rows = rows[used][first]
        for what, part in (("points", rows[:, :3]), ("normals", rows[:, 3:6]), ("uvs", rows[:, 6:8]), ("colors", rows[:, 8:12]), ("rest", rows[:, 12:14])):
            np.ascontiguousarray(part, np.float32).tofile(OUT / f"{name}_{what}.bin")
        index.reshape(-1).astype(np.int32).tofile(OUT / f"{name}_faces.bin")
        print(name, len(rows), "points", len(index.reshape(-1)) // 3, "faces", flush=True)


def lathe(thing, rows, color, kind=SMOOTH, sides=28, shine=0.0, at=(0, 0, 0)):
    """Spins a line of [radius, height] around."""
    rows = np.array(rows, float)
    a = np.linspace(0, 2 * np.pi, sides + 1)[:-1]
    p = [(r * math.cos(b) + at[0], r * math.sin(b) + at[1], z + at[2]) for r, z in rows for b in a]
    f = [(r * sides + k, r * sides + (k + 1) % sides, (r + 1) * sides + (k + 1) % sides, (r + 1) * sides + k) for r in range(len(rows) - 1) for k in range(sides)]
    far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(rows, axis=0), axis=1))])
    uv = [((k + (c in (1, 2))) * 2 * math.pi / sides * max(rows[r][0], 0.05), far[r + (c in (2, 3))]) for r in range(len(rows) - 1) for k in range(sides) for c in range(4)]
    return thing.sheet(p, f, color, kind, uv, shine)


def staves(thing, count, low, belly, high, tall, thick, color, lift=0.0, cuts=8):
    """A ring of staves, wider at the middle where they bulge."""
    for i in range(count):
        a0 = 2 * math.pi * (i + luck.uniform(-0.012, 0.012)) / count
        half = math.pi / count * 0.994
        out = luck.uniform(-0.0014, 0.0014)
        raised = luck.uniform(-0.002, 0.002)

        def warp(q):
            t = q[0] / tall + 0.5
            r = low + (high - low) * t + (belly - (low + high) / 2) * (1 - (2 * t - 1) ** 2) + out + q[2]
            a = a0 - q[1] / 0.05 * half
            return (r * math.cos(a), r * math.sin(a), lift + q[0] + tall / 2 + raised)

        x = tall / 2
        rows = np.linspace(-x, x, cuts + 1)
        p = [(r, y, z) for r in rows for y, z in ((-0.05, -thick), (0.0, -thick), (0.05, -thick), (0.05, 0), (0.0, 0), (-0.05, 0))]
        f = [(0, 5, 4, 3, 2, 1), tuple(cuts * 6 + k for k in range(6))]
        f += [(r * 6 + k, r * 6 + (k + 1) % 6, r * 6 + 6 + (k + 1) % 6, r * 6 + 6 + k) for r in range(cuts) for k in range(6)]
        thing.add(p, f, tone(color, 0.13), WOOD, bevel=0.0035, warp=warp, ends=tone(np.array(color) * 0.8))


def hoop(thing, radius, slope, z, wide, thick=0.0025):
    r0, r1 = radius(z - wide / 2) + thick, radius(z + wide / 2) + thick
    lathe(thing, [(r0 - 0.004, z - wide / 2), (r0, z - wide / 2 + 0.001), (r1, z + wide / 2 - 0.001), (r1 - 0.004, z + wide / 2)], tone(IRON, 0.05), shine=0.25, sides=36)
    a = luck.uniform(0, 6.28)
    for da in (-0.03, 0.03):
        rivet(thing, ((r0 + r1) / 2 * math.cos(a + da), (r0 + r1) / 2 * math.sin(a + da), z), a + da, 0.005)


def rivet(thing, at, a, size):
    out, side = np.array([math.cos(a), math.sin(a), 0]), np.array([-math.sin(a), math.cos(a), 0])
    p = [np.array(at) + (side * math.cos(b) + np.array([0, 0, 1]) * math.sin(b)) * size * r + out * h for r, h in ((1, 0), (0.7, 0.0028)) for b in np.linspace(0, 6.2832, 7)[:-1]] + [np.array(at) + out * 0.0035]
    f = [(k, (k + 1) % 6, 6 + (k + 1) % 6, 6 + k) for k in range(6)] + [(6 + k, 6 + (k + 1) % 6, 12) for k in range(6)]
    thing.sheet(p, f, IRON, SMOOTH, [(0, 0)] * (6 * 4 + 6 * 3), 0.25)


def head(thing, radius, z, color, boards=5):
    """The round lid of a barrel, sawn from boards."""
    wide = 2 * radius / boards
    for i in range(boards):
        y0, y1 = -radius + i * wide + 0.001, -radius + (i + 1) * wide - 0.001
        rows = np.linspace(y0, y1, 5)
        reach = [math.sqrt(max(radius ** 2 - y * y, 0.0004)) for y in rows]
        p = [(-r, y, 0) for r, y in zip(reach, rows)] + [(r, y, 0) for r, y in zip(reach, rows)]
        ring = list(range(5, 10)) + list(range(4, -1, -1))
        p = p + [(x, y, -0.016) for x, y, _ in p]
        f = [tuple(ring), tuple(10 + k for k in ring[::-1])] + [(ring[k], 10 + ring[k], 10 + ring[(k + 1) % 10], ring[(k + 1) % 10]) for k in range(10)]
        thing.add(p, f, tone(color, 0.12), WOOD, Matrix.Translation((0, 0, z + luck.uniform(-0.001, 0.001))), 0.002)


def barrel():
    t = Thing()
    tall, low, belly = 0.86, 0.245, 0.312
    radius = lambda z: low + (belly - low) * (1 - (2 * z / tall - 1) ** 2)
    staves(t, 18, low, belly, low, tall, 0.020, OAK)
    lathe(t, [(radius(z) - 0.014, z) for z in np.linspace(0.01, tall - 0.05, 9)], (0.10, 0.07, 0.05))
    head(t, low - 0.016, tall - 0.035, OAK)
    for z, wide in ((0.030, 0.045), (0.155, 0.036), (0.285, 0.036), (0.575, 0.036), (0.705, 0.036), (0.830, 0.045)):
        hoop(t, radius, 0, z, wide)
    t.finish("barrel")


def bucket():
    t = Thing()
    staves(t, 14, 0.120, 0.137, 0.152, 0.27, 0.012, PINE, cuts=3)
    head(t, 0.116, 0.035, PINE, 3)
    radius = lambda z: 0.120 + 0.032 * z / 0.27
    hoop(t, radius, 0, 0.05, 0.022)
    hoop(t, radius, 0, 0.20, 0.022)
    lathe(t, [(0.136, 0.215), (0.07, 0.217), (0.002, 0.216)], (0.13, 0.15, 0.15), shine=0.93)
    a = np.linspace(0, math.pi, 17)
    t.pole([(0.155 * math.cos(b), 0.05 * math.sin(b), 0.25 + 0.15 * math.sin(b)) for b in a], 0.0045, IRON, SMOOTH, 6, shine=0.3)
    t.finish("bucket")


def crate(name="crate", open_top=False):
    t = Thing()
    x, y, z = 0.72, 0.50, 0.46
    thick = 0.018
    slats = 4
    wide = z / slats
    for i in range(slats):
        h = wide * (i + 0.5)
        for side in (-1, 1):
            t.board((x + luck.uniform(-0.004, 0.006), thick, wide - 0.006), PINE, (0, side * (y / 2), h), (luck.uniform(-0.01, 0.01), luck.uniform(-0.006, 0.006), 0), 0.003, 3)
            t.board((y - thick, thick, wide - 0.006), PINE, (side * (x / 2 - thick / 2 - 0.02), 0, h), (0, 0, math.pi / 2), 0.003, 2)
    for sx in (-1, 1):
        for sy in (-1, 1):
            t.board((z - 0.004, 0.045, 0.045), PINE, (sx * (x / 2 - 0.055), sy * (y / 2 - 0.035), z / 2), (0, math.pi / 2, 0), 0.003)
            # Battens nailed over the ends.
            t.board((z + 0.004, 0.014, 0.065), np.array(PINE) * 0.92, (sx * (x / 2 - 0.045), sy * (y / 2 + 0.017), z / 2), (0, math.pi / 2, 0), 0.003)
            for i in range(slats):
                a = math.pi / 2 * sy
                rivet(t, (sx * (x / 2 - 0.045) + luck.uniform(-0.012, 0.012), sy * (y / 2 + 0.0245), wide * (i + 0.5)), a, 0.0035)
    for i in range(5):
        t.board((x - 0.05, (y - 0.02) / 5 - 0.004, 0.014), PINE, (0, (i - 2) * (y - 0.02) / 5, 0.012), (0, 0, 0), 0.002)
    if not open_top:
        for i in range(5):
            t.board((x + 0.012, (y + 0.03) / 5 - 0.005, 0.018), PINE, (luck.uniform(-0.004, 0.004), (i - 2) * (y + 0.03) / 5, z + 0.010), (0, 0, luck.uniform(-0.008, 0.008)), 0.003, 3)
    else:
        # Apples, heaped.
        for i in range(74):
            layer = 0 if i < 42 else (1 if i < 66 else 2)
            shrink = (1.0, 0.78, 0.45)[layer]
            px, py = luck.uniform(-0.285, 0.285) * shrink, luck.uniform(-0.18, 0.18) * shrink
            if layer == 0:
                px, py = -0.27 + (i % 7) * 0.09 + luck.uniform(-0.01, 0.01), -0.185 + (i // 7) * 0.074 + luck.uniform(-0.01, 0.01)
            apple(t, (px, py, 0.405 + layer * 0.052 + luck.uniform(-0.008, 0.008)))
    t.finish(name)


def apple(t, at):
    size = luck.uniform(0.034, 0.041)
    red = [(0.50, 0.13, 0.09), (0.55, 0.22, 0.10), (0.52, 0.42, 0.14), (0.42, 0.10, 0.08)][luck.integers(4)]
    rows = [(0.004, 0.62), (0.30, 0.86), (0.66, 0.80), (0.95, 0.35), (0.98, 0.0), (0.80, -0.50), (0.45, -0.83), (0.01, -0.75)][::-1]
    turn = Euler(luck.uniform(-1.2, 1.2, 3)).to_matrix()
    a = np.linspace(0, 2 * np.pi, 11)[:-1]
    p = [Vector(at) + turn @ Vector((r * math.cos(b), r * math.sin(b), h)) * size for r, h in rows for b in a]
    f = [(r * 10 + k, r * 10 + (k + 1) % 10, r * 10 + 10 + (k + 1) % 10, r * 10 + 10 + k) for r in range(7) for k in range(10)]
    t.sheet(p, f, tone(red, 0.12), SMOOTH, [(0, 0)] * (len(f) * 4), 0.45)


def apples():
    crate("apples", True)


def trough():
    """Hollowed from one log, on two sills, and full."""
    t = Thing()
    long, r, inside = 2.3, 0.27, 0.205
    rows = np.linspace(-long / 2, long / 2, 15)
    outer = [(math.cos(a) * r, math.sin(a) * r) for a in np.linspace(math.radians(-196), math.radians(16), 19)]
    p = [(x, y * (1 + 0.05 * noise.noise(Vector((x * 1.2, y * 4, z * 4)))), z * (1 + 0.04 * noise.noise(Vector((x * 1.5 + 5, y * 4, z * 4)))) + 0.30) for x in rows for y, z in outer]
    n = len(outer)
    f = [(i * n + k, (i + 1) * n + k, (i + 1) * n + k + 1, i * n + k + 1) for i in range(14) for k in range(n - 1)]
    far = [rows[i + (c in (1, 2))] for i in range(14) for k in range(n - 1) for c in range(4)]
    girth = [(k + (c in (2, 3))) * r * 0.2 for i in range(14) for k in range(n - 1) for c in range(4)]
    t.sheet(p, f, tone(GREY), BARK, list(zip(far, girth)))
    rim = outer[0][1] + 0.30
    # The rim, the hollow and both ends, hewn smooth.
    hollow = [(outer[0][0], rim), (-inside - 0.012, rim + 0.004), (-inside, rim - 0.012), (-inside * 0.93, rim - 0.11), (-inside * 0.72, rim - 0.19), (0, rim - 0.225), (inside * 0.72, rim - 0.19), (inside * 0.93, rim - 0.11), (inside, rim - 0.012), (inside + 0.012, rim + 0.004), (outer[-1][0], rim)]
    inner = np.linspace(-long / 2 + 0.12, long / 2 - 0.12, 9)
    m = len(hollow)
    p = [(x, y, z + 0.004 * noise.noise(Vector((x * 6, y * 9, z * 9)))) for x in inner for y, z in hollow]
    f = [(i * m + k, i * m + k + 1, (i + 1) * m + k + 1, (i + 1) * m + k) for i in range(8) for k in range(m - 1)]
    f = [q[::-1] for q in f]
    uv = [(p[i][0], p[i][1] + p[i][2]) for q in f for i in q]
    t.sheet(p, f, tone(GREY), WOOD, uv)
    for s in (-1, 1):
        # Closed ends: the wall inside, the top, and the sawn face.
        x0, x1 = s * (long / 2 - 0.12), s * long / 2
        wall = [(x0, y, z) for y, z in hollow[1:-1]]
        t.sheet(wall, [tuple(range(len(wall)))[::s]], tone(np.array(GREY) * 0.9), WOOD, [(q[1], q[2]) for q in wall[::s]])
        top = [(x0, hollow[0][0], rim), (x0, hollow[-1][0], rim), (x1, hollow[-1][0], rim), (x1, hollow[0][0], rim)]
        t.sheet(top, [(0, 1, 2, 3)[::-s]], tone(GREY), WOOD, [(q[0], q[1]) for q in top[::-s]])
        face = [(x1, y, z + 0.30) for y, z in outer]
        t.sheet(face, [tuple(range(n))[::s]], tone(PINE), WOOD, [(q[1], q[2]) for q in face[::s]])
        t.board((0.62, 0.17, 0.12), GREY, (s * 0.72, 0, 0.055), (0, 0, math.pi / 2), 0.014, 2, HEWN)
    water = [(x, y, rim - 0.045) for x in (-long / 2 + 0.125, long / 2 - 0.125) for y in (-0.196, 0.196)]
    t.sheet(water, [(0, 2, 3, 1)], (0.13, 0.155, 0.15), SMOOTH, [(0, 0), (1, 0), (1, 1), (0, 1)], 0.95)
    t.finish("trough")


def hitch():
    """Two posts and a rail, worn smooth by reins."""
    t = Thing()
    for s in (-1, 1):
        lean = luck.uniform(-0.03, 0.03)
        t.pole([(s * 1.35 + lean * z, 0.02 * math.sin(z * 3), z) for z in np.linspace(-0.25, 1.12, 9)], np.linspace(0.082, 0.070, 9), tone(GREY), BARK, 12, tone(PINE), rough=0.006, bumps=0.14)
        # Lashed on with rope.
        for k in range(4):
            a = np.linspace(0, 2 * np.pi, 15)[:-1]
            tilt = 0.35 * (1 if k % 2 else -1)
            t.pole([(s * 1.35 + 0.088 * math.cos(b), -0.055 + 0.150 * math.sin(b), 0.94 + (k - 1.5) * 0.016 + tilt * 0.09 * math.cos(b)) for b in a], 0.0085, tone((0.55, 0.46, 0.32)), CLOTH, 6, closed=True)
    line = [(x, -0.125 + 0.012 * math.sin(x * 2.1), 0.94 - 0.018 * (1 - (x / 1.6) ** 2) + 0.008 * math.sin(x * 4)) for x in np.linspace(-1.68, 1.68, 19)]
    t.pole(line, np.linspace(0.058, 0.047, 19), tone(np.array(GREY) * 1.08), WOOD, 12, tone(PINE), shine=0.12, rough=0.003, bumps=0.10)
    t.finish("hitch")


def split(t, at, size, long, roll, turn=0.0, round_log=False):
    """A stick of firewood: a wedge of a log with the bark still on its back."""
    place = Matrix.Translation(Vector(at)) @ Euler((roll, 0, turn)).to_matrix().to_4x4()
    if round_log:
        q = [place @ Vector((x, 0, 0)) for x in np.linspace(-long / 2, long / 2, 5)]
        t.pole(q, size * 0.62, tone((0.36, 0.30, 0.25)), BARK, 11, tone(PINE, 0.15), rough=0.005, bumps=0.12)
        return
    spread = luck.uniform(0.75, 1.05)
    bark = [(math.sin(a) * size, math.cos(a) * size - size * 0.55) for a in np.linspace(-spread, spread, 6)]
    cut = (luck.uniform(-0.15, 0.15) * size, -size * 0.55)
    rows = np.linspace(-long / 2, long / 2, 5)
    bent = lambda x, y, z: place @ Vector((x, y + 0.012 * math.sin(x * 5 + roll) + 0.004 * noise.noise(Vector((x * 14, y * 20, roll))), z + 0.006 * noise.noise(Vector((x * 11, z * 25, roll + 3)))))
    p = [bent(x, y, z) for x in rows for y, z in bark]
    f = [(i * 6 + k, i * 6 + k + 1, i * 6 + 7 + k, i * 6 + 6 + k)[::-1] for i in range(4) for k in range(5)]
    t.sheet(p, f, tone((0.36, 0.30, 0.25)), BARK, [(rows[i // 6], i % 6 * size * 0.35) for q in f for i in q])
    fresh = tone((0.60, 0.46, 0.30), 0.16)
    for a, b in ((bark[-1], cut), (cut, bark[0])):
        p = [bent(x, y, z) for x in rows for y, z in (a, ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2 + 0.004), b)]
        f = [(i * 3 + k, i * 3 + k + 1, i * 3 + 4 + k, i * 3 + 3 + k)[::-1] for i in range(4) for k in range(2)]
        t.sheet(p, f, fresh, WOOD, [(rows[i // 3], i % 3 * size * 0.5) for q in f for i in q])
    for x, way in ((-long / 2, 1), (long / 2, -1)):
        face = [bent(x, y, z) for y, z in bark + [cut]]
        flat = bark + [cut]
        t.sheet(face, [tuple(range(7))[::way]], tone(PINE, 0.15), WOOD, [flat[i] for i in range(7)[::way]])


def woodpile():
    t = Thing()
    wide, tall, long = 2.2, 0.95, 0.46
    for s in (-1, 1):
        for y in (-0.13, 0.13):
            t.pole([(s * (wide / 2 + 0.05) + s * 0.05 * z, y, z) for z in np.linspace(-0.2, tall + 0.16, 6)], 0.030, tone(GREY), BARK, 8, tone(PINE), rough=0.004, bumps=0.1)
    z = 0.07
    row = 0
    while z < tall:
        x = -wide / 2 + (0.06 if row % 2 else 0.0)
        while x < wide / 2 - 0.04:
            size = luck.uniform(0.075, 0.105)
            lift = 0.02 * math.sin(x * 2.3 + row)
            if row > 7 and luck.random() < 0.25:
                x += size * 1.5
                continue
            split(t, (x + size * 0.72, luck.uniform(-0.03, 0.03), z + lift), size, long + luck.uniform(-0.05, 0.05), math.pi * (row + luck.integers(2)) + luck.uniform(-0.5, 0.5), math.pi / 2 + luck.uniform(-0.05, 0.05), luck.random() < 0.18)
            x += size * 1.36
        z += 0.098
        row += 1
    t.finish("woodpile")


def block():
    """A chopping block with the ax left in it, and split wood around."""
    t = Thing()
    t.pole([(0.01 * math.sin(z * 9), 0, z) for z in np.linspace(0, 0.46, 6)], np.array([0.27, 0.25, 0.235, 0.232, 0.23, 0.228]), tone((0.36, 0.30, 0.25)), BARK, 22, tone(PINE), rough=0.012, bumps=0.12)
    grip = [(0.02 + 0.60 * u, 0.02, 0.50 + 0.36 * u + 0.022 * math.sin(u * 5.2)) for u in np.linspace(0, 1, 12)]
    t.pole(grip, np.interp(np.linspace(0, 1, 12), [0, 0.5, 0.9, 1], [0.016, 0.0145, 0.017, 0.020]), tone((0.52, 0.38, 0.23)), WOOD, 10, shine=0.25)
    # The head, tapering to its edge in the wood.
    way = Euler((0, math.radians(-31), 0)).to_matrix().to_4x4()
    p = [(-0.028, -0.017, 0.065), (0.028, -0.017, 0.065), (0.028, 0.017, 0.065), (-0.028, 0.017, 0.065), (-0.030, -0.013, -0.02), (0.030, -0.013, -0.02), (0.030, 0.013, -0.02), (-0.030, 0.013, -0.02), (-0.052, -0.002, -0.115), (0.052, -0.002, -0.115), (0.052, 0.002, -0.115), (-0.052, 0.002, -0.115)]
    f = [(0, 1, 2, 3)] + [(a + k, a + 4 + k, a + 4 + (k + 1) % 4, a + (k + 1) % 4) for a in (0, 4) for k in range(4)] + [(11, 10, 9, 8)]
    t.add(p, f, IRON, SMOOTH, Matrix.Translation((0.03, 0.02, 0.525)) @ way, 0.004, 0.42)
    for i in range(9):
        a = luck.uniform(0, 6.28)
        r = luck.uniform(0.42, 0.75)
        size = luck.uniform(0.07, 0.10)
        split(t, (r * math.cos(a), r * math.sin(a), size * 0.62), size, 0.42, luck.uniform(-0.3, 0.3) + (0 if i % 2 else 2.2), luck.uniform(0, 3.1))
    t.finish("block")


def sacks():
    """Three sacks of meal, dropped one on another."""
    t = Thing()
    scene = bpy.context.scene
    bpy.ops.mesh.primitive_plane_add(size=6)
    solid = [bpy.context.object]
    for number, (at, turn) in enumerate((((-0.02, 0.0, 0.16), 0.05), ((0.50, 0.06, 0.16), 1.45), ((0.20, 0.02, 0.56), 0.55))):
        long, wide = 0.72, 0.44
        columns, rows = 21, 33
        p, f = [], []
        for up in (1, -1):
            for r in range(rows):
                for c in range(columns):
                    u, v = r / (rows - 1) * 2 - 1, c / (columns - 1) * 2 - 1
                    puff = 0.075 * (1 - u ** 4) * (1 - v ** 4) + 0.001
                    p.append((u * long / 2, v * wide / 2, up * puff))
        half = rows * columns
        for r in range(rows - 1):
            for c in range(columns - 1):
                i = r * columns + c
                f += [(i, i + columns, i + columns + 1, i + 1), (half + i, half + i + 1, half + i + columns + 1, half + i + columns)]
        mesh = bpy.data.meshes.new("sack")
        mesh.from_pydata(p, [], f)
        sack = bpy.data.objects.new("sack", mesh)
        scene.collection.objects.link(sack)
        flat = {(round(q[0], 4), round(q[1], 4), q[2] > 0): q for q in p}
        bpy.ops.object.select_all(action="DESELECT")
        sack.select_set(True)
        bpy.context.view_layer.objects.active = sack
        sack.data.transform(Matrix.Translation(at) @ Euler((0, 0, turn)).to_matrix().to_4x4())
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.remove_doubles(threshold=0.0025)
        bpy.ops.object.mode_set(mode="OBJECT")
        rest = np.array([v.co for v in sack.data.vertices])
        for other in solid:
            if "Collision" not in other.modifiers:
                other.modifiers.new("Collision", "COLLISION")
            other.collision.thickness_outer = 0.004
            other.collision.cloth_friction = 40
        cloth = sack.modifiers.new("Cloth", "CLOTH")
        s = cloth.settings
        s.quality, s.mass = 8, 0.02
        s.tension_stiffness = s.compression_stiffness = 25
        s.shear_stiffness, s.bending_stiffness = 8, 0.6
        s.use_pressure, s.uniform_pressure_force = True, 5.0
        s.shrink_min = -0.02
        s.air_damping = 4
        cloth.collision_settings.distance_min = 0.004
        cloth.collision_settings.collision_quality = 4
        cloth.point_cache.frame_end = 50
        for frame in range(1, 51):
            scene.frame_set(frame)
        flat_place = (Matrix.Translation(at) @ Euler((0, 0, turn)).to_matrix().to_4x4()).inverted()
        done = bpy.data.meshes.new_from_object(sack.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        sack.modifiers.clear()
        sack.data = done
        solid.append(sack)
        q = np.array([v.co for v in done.vertices])
        print(number, q.min(0), q.max(0), flush=True)
        faces = [tuple(face.vertices) for face in done.polygons]
        sewn = [flat_place @ Vector(v) for v in rest]
        t.sheet(q, faces, tone(SACKING, 0.08), CLOTH, [(sewn[i][0], sewn[i][1]) for face in faces for i in face])
    for other in solid:
        bpy.data.objects.remove(other)
    t.finish("sacks")


def barrow():
    """A wheelbarrow of boards."""
    t = Thing()
    for s in (-1, 1):
        t.board((1.55, 0.045, 0.055), OAK, (0.10, s * 0.25, 0.42), (0, math.radians(-6), s * math.radians(5)), 0.007, 4)
        t.board((0.42, 0.045, 0.05), OAK, (0.42, s * 0.29, 0.20), (0, math.radians(82), 0), 0.006)
        t.board((0.86, 0.018, 0.27), GREY, (0.10, s * 0.29, 0.585), (s * math.radians(-16), math.radians(-6), s * math.radians(3)), 0.004, 3)
    for i in range(4):
        t.board((0.84, 0.125, 0.018), GREY, (0.10, (i - 1.5) * 0.130, 0.462), (0, math.radians(-6), 0), 0.003, 3)
    t.board((0.60, 0.018, 0.30), GREY, (-0.33, 0, 0.56), (math.radians(20), 0, math.pi / 2), 0.004, 2)
    # The wheel.
    middle = Vector((-0.72, 0, 0.235))
    a = np.linspace(0, 2 * np.pi, 25)[:-1]
    for inner, outer, half, color, kind in ((0.170, 0.222, 0.024, OAK, WOOD), (0.222, 0.230, 0.022, IRON, SMOOTH)):
        p = [middle + Vector((r * math.cos(b), y, r * math.sin(b))) for b in a for r, y in ((inner, -half), (outer, -half), (outer, half), (inner, half))]
        f = [(i * 4 + k, i * 4 + (k + 1) % 4, (i + 1) % 24 * 4 + (k + 1) % 4, (i + 1) % 24 * 4 + k)[::-1] for i in range(24) for k in range(4)]
        t.add(p, f, tone(color), kind, bevel=0.004, uv=lambda q: (math.atan2(q[2] - 0.235, q[0] + 0.72) * 0.2, q[1]))
    for i in range(6):
        b = i * math.pi / 3
        t.pole([middle + Vector((r * math.cos(b), 0, r * math.sin(b))) for r in (0.03, 0.10, 0.175)], 0.0135, tone(OAK), WOOD, 8)
    t.pole([middle + Vector((0, y, 0)) for y in (-0.055, 0.0, 0.055)], [0.036, 0.042, 0.036], tone(OAK), WOOD, 12)
    t.pole([middle + Vector((0, y, 0)) for y in (-0.20, 0.20)], 0.012, IRON, SMOOTH, 8, shine=0.3)
    t.finish("barrow")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    names = sys.argv[2:] or ["barrel", "bucket", "crate", "apples", "trough", "hitch", "woodpile", "block", "sacks", "barrow"]
    for name in names:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        globals()[name]()


if __name__ == "__main__":
    main()
