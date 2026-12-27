"""Makes the things of each trade in Blender, for art/goods: what an ironworks, a
smith, a farm, a wash yard, a ferry landing or a mountain camp has standing about.

Run: python3 tools/make_trade_goods.py <scratch folder> [names]
     godot --headless --path . -s res://tools/pack_goods.gd -- <scratch folder>

It works the same way as tools/make_goods.py, and with its tools. Every shape here is
our own, in the general style of the time. None is copied from a surviving piece.
"""
import math
import sys

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector, noise

import make_goods as goods
from make_goods import (BARK, CLOTH, GREY, HEWN, IRON, OAK, OUT, PINE, SMOOTH, STRAW, WOOD, Thing, head, hoop, lathe, luck, split, staves, tone)

ROCK, EARTH = 12, 14
goods.SPAN.update({ROCK: 1.8, EARTH: 1.1})
STONE = (0.50, 0.48, 0.44)
RUST = (0.34, 0.235, 0.175)
COAL = (0.105, 0.10, 0.10)
CLAY = (0.52, 0.47, 0.40)
HUSK = (0.64, 0.53, 0.31)
UP = math.pi / 2


def lump(t, at, size, color, kind=ROCK, rough=0.22, shine=0.0, detail=2, flat=False):
    """A stone, a coal or a clod."""
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=detail, radius=1)
    ball = bpy.context.object
    p = [v.co.copy() for v in ball.data.vertices]
    f = [tuple(face.vertices) for face in ball.data.polygons]
    bpy.data.objects.remove(ball)
    shift = Vector(luck.uniform(0, 40, 3))
    turn = Euler(luck.uniform(-3, 3, 3)).to_matrix()
    size = Vector(np.broadcast_to(size, 3))
    p = [turn @ (q * (1 + rough * 1.6 * noise.noise(q * 1.1 + shift) + rough * 0.6 * noise.noise(q * 2.7 + shift))) for q in p]
    p = [Vector((q.x * size.x, q.y * size.y, q.z * size.z)) + Vector(at) for q in p]
    uv = [((p[i].x + p[i].z * 0.6), (p[i].y + p[i].z * 0.6)) for face in f for i in face]
    t.sheet(p, f, tone(color), kind, uv, shine)
    if flat:
        t.pieces[-1].data.shade_flat()


def heap(t, color, kind, wide, high, small, count, shine=0.0, detail=1, rough=0.25):
    """Many lumps on a low mound of the same stuff."""
    rows, sides = 7, 26
    p = []
    for r in range(rows):
        out = r / (rows - 1)
        for k in range(sides):
            a = 2 * math.pi * k / sides
            far = wide * out * (1 + 0.16 * noise.noise(Vector((math.cos(a) * 1.4, math.sin(a) * 1.4, wide * 7))))
            p.append((far * math.cos(a), far * math.sin(a) * 0.86, high * (0.5 + 0.5 * math.cos(math.pi * out)) * 0.93 - 0.03 * out))
    f = [(r * sides + k, (r + 1) * sides + k, (r + 1) * sides + (k + 1) % sides, r * sides + (k + 1) % sides) for r in range(rows - 1) for k in range(sides)]
    t.sheet(p, f, tone(np.array(color) * 0.8), EARTH, [(p[i][0], p[i][1]) for q in f for i in q], 0.0, 0.03)
    for _ in range(count):
        out = math.sqrt(luck.uniform(0, 1.15))
        a = luck.uniform(0, 2 * math.pi)
        size = small * luck.uniform(0.55, 1.3)
        z = high * (0.5 + 0.5 * math.cos(math.pi * min(out, 1))) * 0.93
        lump(t, (wide * out * math.cos(a), wide * out * math.sin(a) * 0.86, max(z, 0) + size * 0.25), (size, size * 0.8, size * 0.68), color, kind, rough, shine, detail, True)


def wheel(t, place, radius=0.62, spokes=12, color=(0.47, 0.30, 0.21), left=1.0):
    """A wagon wheel, standing in the xz plane before it is put in its place.
    Below 1, only that much of its rim is left."""
    def put(points):
        return [place @ Vector(q) for q in points]

    whole = left >= 1
    a = np.linspace(0, 2 * np.pi * left, 41)[: -1 if whole else None]
    for inner, outer, half, paint, kind, shine in ((radius - 0.075, radius - 0.010, 0.029, color, WOOD, 0), (radius - 0.010, radius, 0.030, RUST, SMOOTH, 0.2)):
        p = put([(r * math.cos(b), y, r * math.sin(b)) for b in a for r, y in ((inner, -half), (outer, -half), (outer, half), (inner, half))])
        n = len(a)
        f = [(i * 4 + k, i * 4 + (k + 1) % 4, (i + 1) % n * 4 + (k + 1) % 4, (i + 1) % n * 4 + k) for i in range(n if whole else n - 1) for k in range(4)]
        uv = [((i + (c in (0, 1))) * 0.157 * radius, k * 0.05) for i in range(len(f) // 4) for k in range(4) for c in range(4)]
        if not whole:
            f += [(3, 2, 1, 0), tuple(4 * (n - 1) + k for k in range(4))]
            uv += [(0, 0), (0.05, 0), (0.05, 0.05), (0, 0.05)] * 2
        t.sheet(p, f, tone(paint), kind, uv, shine)
    for i in range(spokes):
        b = 2 * math.pi * (i + 0.5) / spokes
        if b > 2 * math.pi * left and i % 2:
            continue
        line = [(r * math.cos(b), 0.022 * (1 - r / radius), r * math.sin(b)) for r in np.linspace(0.07, radius - 0.06, 5)]
        t.pole(put(line), [0.021, 0.019, 0.017, 0.016, 0.018], tone(color), WOOD, 8)
    line = np.linspace(-0.15, 0.13, 8)
    t.pole(put([(0, y, 0) for y in line]), [0.060, 0.066, 0.078, 0.092, 0.095, 0.088, 0.070, 0.064], tone(color), WOOD, 16, tone(np.array(OAK) * 0.5))
    for y, r in ((-0.135, 0.068), (0.112, 0.074)):
        t.pole(put([(0, y - 0.013, 0), (0, y + 0.013, 0)]), r, RUST, SMOOTH, 16, shine=0.2)


def handle(t, points, thick, color=(0.52, 0.38, 0.23), sides=8):
    t.pole(points, thick, tone(color), WOOD, sides, shine=0.2)


def pigs():
    """Pig iron as it came from the sand of the casting floor, stacked crosswise."""
    t = Thing()
    long, wide, high = 0.98, 0.108, 0.090

    def pig(at, turn):
        rows = np.linspace(-long / 2, long / 2, 9)
        ring = [(-0.5, 0.0), (-0.40, 0.62), (-0.18, 0.95), (0.18, 0.95), (0.40, 0.62), (0.5, 0.0)]
        shift = luck.uniform(0, 30)
        place = Matrix.Translation(Vector(at)) @ Euler((luck.uniform(-0.03, 0.03), 0, turn + luck.uniform(-0.05, 0.05))).to_matrix().to_4x4()
        p = []
        for x in rows:
            end = 1 - 0.20 * abs(2 * x / long) ** 6
            for y, z in ring:
                rough = 1 + 0.16 * noise.noise(Vector((x * 7, y * 3 + z, shift)))
                p.append(place @ Vector((x, y * wide * end * rough, z * high * end * rough)))
        n = len(ring)
        f = [(r * n + k, r * n + (k + 1) % n, (r + 1) * n + (k + 1) % n, (r + 1) * n + k)[::-1] for r in range(len(rows) - 1) for k in range(n)]
        f += [tuple(range(n)), tuple(range((len(rows) - 1) * n, len(rows) * n))[::-1]]
        color = tone(np.array(RUST) * luck.uniform(0.72, 1.02) if luck.random() < 0.6 else np.array(IRON) * 1.05)
        t.sheet(p, f, color, SMOOTH, [(i // n * 0.12, i % n * 0.03) for q in f for i in q], 0.10)

    for layer in range(5):
        across = layer % 2
        for i in range(7):
            if layer == 4 and i in (0, 4, 6):
                continue
            aside = (i - 3) * 0.142 + luck.uniform(-0.008, 0.008)
            pig((0 if not across else aside, aside if not across else 0, layer * high * 0.94), UP if across else 0)
    pig((0.86, 0.10, 0.0), 0.5)
    pig((0.80, -0.34, 0.0), -0.3)
    t.finish("pigs")


def bars():
    """Wrought iron drawn out under the hammer, laid across two trestles."""
    t = Thing()
    for x in (-0.75, 0.75):
        t.board((0.86, 0.11, 0.11), GREY, (x, 0, 0.44), (0, 0, UP), 0.012, 2, HEWN, ends=tone(PINE))
        for y in (-0.30, 0.30):
            for lean in (-1, 1):
                t.board((0.52, 0.055, 0.055), GREY, (x + lean * 0.075, y, 0.215), (0, UP - lean * 0.28, 0), 0.006)
    for i in range(15):
        row, place = divmod(i, 8)
        long = luck.uniform(2.3, 2.9)
        y = -0.29 + place * 0.082 + row * 0.04 + luck.uniform(-0.006, 0.006)
        z = 0.513 + row * 0.033
        t.board((long, 0.056, 0.026), np.array(IRON) * luck.uniform(0.85, 1.3), (luck.uniform(-0.12, 0.12), y, z), (0, luck.uniform(-0.003, 0.003), luck.uniform(-0.012, 0.012)), 0.004, 8, SMOOTH, rough=0.004, shine=0.28)
    t.finish("bars")


def basket(t, at, low, high, tall, color=(0.50, 0.40, 0.26)):
    """Woven from splints of white oak."""
    x0, y0, z0 = at
    count, rows = 22, 11
    radius = lambda z: low + (high - low) * (z / tall) ** 0.8
    for i in range(count):
        a = 2 * math.pi * i / count
        t.pole([(x0 + radius(z) * math.cos(a), y0 + radius(z) * math.sin(a), z0 + z) for z in np.linspace(0, tall, 5)], 0.0075, tone(color), WOOD, 4)
    for r in range(rows):
        z = tall * (r + 0.5) / rows
        b = np.linspace(0, 2 * np.pi, count * 2 + 1)[:-1]
        line = [(x0 + (radius(z) + 0.008 * math.cos(count * v / 2 * 2 + math.pi * r)) * math.cos(v), y0 + (radius(z) + 0.008 * math.cos(count * v + math.pi * r)) * math.sin(v), z0 + z) for v in b]
        t.pole(line, tall / rows * 0.50, tone(color, 0.16), WOOD, 4, closed=True)
    rim = [(x0 + (high + 0.004) * math.cos(v), y0 + (high + 0.004) * math.sin(v), z0 + tall) for v in np.linspace(0, 2 * np.pi, 33)[:-1]]
    t.pole(rim, 0.017, tone(np.array(color) * 0.9), WOOD, 7, closed=True)
    lathe(t, [(radius(tall * 0.05), z0 + 0.02), (0.002, z0 + 0.02)][::-1], tone(np.array(color) * 0.5), WOOD, 20, at=(x0, y0, 0))


def coals():
    """Charcoal in two big baskets, and some that fell."""
    t = Thing()
    for x, y, size in ((-0.42, 0.02, 1.0), (0.40, -0.06, 0.92)):
        basket(t, (x, y, 0), 0.24 * size, 0.36 * size, 0.46 * size)
        lathe(t, [(0.34 * size, 0.40 * size), (0.22 * size, 0.47 * size), (0.004, 0.52 * size)], COAL, EARTH, 20, at=(x, y, 0))
        for _ in range(46):
            out, a = math.sqrt(luck.uniform(0, 1)) * 0.31 * size, luck.uniform(0, 6.28)
            long = luck.uniform(0.045, 0.085)
            z = (0.51 - 0.10 * (out / 0.31 / size) ** 2) * size
            lump(t, (x + out * math.cos(a), y + out * math.sin(a), z), (long, long * 0.55, long * 0.5), COAL, BARK, 0.25, 0.12, 1, True)
    for _ in range(16):
        a, out = luck.uniform(0, 6.28), luck.uniform(0.45, 0.72)
        lump(t, (out * 1.3 * math.cos(a), out * 0.75 * math.sin(a), 0.02), (0.05, 0.03, 0.026), COAL, BARK, 0.25, 0.12, 1, True)
    t.finish("coals")


def ore():
    """Brown iron ore, broken small for the furnace, with a shovel stuck in it."""
    t = Thing()
    heap(t, (0.44, 0.27, 0.17), ROCK, 1.35, 0.72, 0.080, 620)
    handle(t, [(0.42 + 0.42 * u, -0.30 - 0.12 * u, 0.50 + 0.98 * u) for u in np.linspace(0, 1, 6)], 0.0165)
    t.board((0.30, 0.21, 0.006), IRON, (0.365, -0.284, 0.37), (0, math.radians(-67), math.radians(-16)), 0.002, 2, SMOOTH, shine=0.3)
    t.finish("ore")


def grindstone():
    """A wheel of sandstone in a frame, turned by a crank."""
    t = Thing()
    middle = (0, 0, 0.72)
    r, half = 0.335, 0.055
    a = np.linspace(0, 2 * np.pi, 37)[:-1]
    profile = [(0.03, -half), (r - 0.012, -half), (r, -half * 0.7), (r, half * 0.7), (r - 0.012, half), (0.03, half)]
    p = [(q * math.cos(b), y, middle[2] + q * math.sin(b)) for q, y in profile for b in a]
    n = len(a)
    f = [(i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k)[::-1] for i in range(5) for k in range(n)]
    t.sheet(p, f, tone((0.56, 0.51, 0.43)), ROCK, [(p[i][0], p[i][2] + p[i][1]) for q in f for i in q], 0.0, 0.003)
    for y in (-0.145, 0.145):
        t.board((1.25, 0.065, 0.085), OAK, (0, y, 0.68), (0, 0, 0), 0.008, 3, ends=tone(PINE))
        for x in (-0.50, 0.50):
            t.board((0.74, 0.06, 0.07), OAK, (x * 1.12, y * 1.25, 0.34), (0, UP + math.copysign(0.17, x), 0), 0.007)
    for x in (-0.58, 0.58):
        t.board((0.36, 0.06, 0.07), OAK, (x, 0, 0.60), (0, 0, UP), 0.006)
    t.pole([(0, y, 0.735) for y in (-0.26, 0.27)], 0.014, IRON, SMOOTH, 10, shine=0.35)
    t.pole([(0, 0.265, 0.735), (0.03, 0.275, 0.68), (0.115, 0.285, 0.53)], 0.0125, IRON, SMOOTH, 8, shine=0.35)
    t.pole([(0.115, y, 0.54) for y in (0.27, 0.43)], 0.0115, IRON, SMOOTH, 8, shine=0.35)
    t.pole([(0.115, y, 0.54) for y in (0.31, 0.36, 0.42)], [0.017, 0.021, 0.018], tone(OAK), WOOD, 10, shine=0.3)
    # A trough under it for water.
    t.board((0.62, 0.17, 0.03), GREY, (0, 0, 0.36), bevel=0.004, cuts=2)
    for y in (-0.09, 0.09):
        t.board((0.66, 0.02, 0.14), GREY, (0, y, 0.42), bevel=0.003, cuts=2)
    for x in (-0.31, 0.31):
        t.board((0.17, 0.02, 0.14), GREY, (x, 0, 0.42), (0, 0, UP), 0.003)
    t.finish("grindstone")


def wheels():
    """Wagon wheels waiting for tires or for an owner, leaned on a post and rail."""
    t = Thing()
    for x in (-1.05, 1.05):
        t.pole([(x, 0.20, z) for z in np.linspace(-0.25, 0.92, 6)], 0.058, tone(GREY), BARK, 10, tone(PINE), rough=0.005, bumps=0.12)
    t.pole([(x, 0.115, 0.78) for x in np.linspace(-1.3, 1.3, 11)], 0.043, tone(GREY), WOOD, 10, tone(PINE), rough=0.003, bumps=0.1)
    for x, r, lean, y in ((-0.68, 0.62, 0.20, -0.09), (0.52, 0.52, 0.27, -0.08), (0.02, 0.62, 0.30, -0.28)):
        place = Matrix.Translation((x, y, r * math.cos(lean))) @ Matrix.Rotation(-lean, 4, "X") @ Matrix.Rotation(luck.uniform(0, 3), 4, "Y")
        wheel(t, place, r, 12 if r > 0.6 else 10, (0.47, 0.30, 0.21) if x else GREY)
    t.finish("wheels")


def broken_wheel():
    """One that gave out on the mountain, with a part of its rim gone."""
    t = Thing()
    wheel(t, Matrix.Translation((0, 0, 0.13)) @ Matrix.Rotation(UP - 0.14, 4, "X") @ Matrix.Rotation(0.4, 4, "Y"), 0.62, 12, GREY, 0.80)
    t.board((0.55, 0.055, 0.05), GREY, (0.78, -0.30, 0.03), (0, 0, 0.9), 0.006, 3)
    t.board((0.42, 0.038, 0.036), GREY, (-0.72, -0.42, 0.02), (0, 0, -0.4), 0.006)
    t.finish("broken_wheel")


def plow():
    """A shovel plow with its share worn bright."""
    t = Thing()
    beam = [(-1.05 + 2.0 * u, 0, 0.50 + 0.10 * math.sin(u * math.pi) - 0.02 * u) for u in np.linspace(0, 1, 9)]
    t.pole(beam, np.linspace(0.036, 0.050, 9), tone(OAK), WOOD, 8, tone(PINE))
    t.board((0.74, 0.085, 0.07), OAK, (0.50, 0, 0.29), (0, UP + 0.42, 0), 0.008, 2)
    for y in (-1, 1):
        handle(t, [(0.42, y * 0.05, 0.28), (0.66, y * 0.12, 0.46), (0.98, y * 0.23, 0.72), (1.26, y * 0.29, 0.90), (1.42, y * 0.30, 0.92)], [0.025, 0.024, 0.022, 0.020, 0.018], OAK, 8)
    t.pole([(0.86, y, 0.62) for y in (-0.19, 0.19)], 0.014, tone(OAK), WOOD, 8)
    # The share, a pointed shield of iron.
    p = [(0.42, -0.02, 0.30), (0.42, 0.02, 0.30), (0.30, -0.13, 0.22), (0.24, 0, 0.23), (0.30, 0.13, 0.22), (0.20, -0.11, 0.09), (0.13, 0, 0.10), (0.20, 0.11, 0.09), (0.05, 0, -0.03)]
    f = [(0, 1, 3), (0, 3, 2), (1, 4, 3), (2, 3, 6, 5), (3, 4, 7, 6), (5, 6, 8), (6, 7, 8)]
    f += [q[::-1] for q in f]
    p2 = p + [(x + 0.012, y, z - 0.004) for x, y, z in p]
    n = len(f) // 2
    f = f[:n] + [tuple(i + 9 for i in q) for q in f[n:]]
    t.sheet(p2, f, tone((0.36, 0.34, 0.32), 0.03), SMOOTH, [(p2[i][1], p2[i][2]) for q in f for i in q], 0.5)
    t.pole([(-1.05, 0, 0.50), (-1.12, -0.030, 0.50), (-1.16, 0, 0.50), (-1.12, 0.030, 0.50), (-1.06, 0.010, 0.50)], 0.010, IRON, SMOOTH, 7, shine=0.3)
    t.finish("plow")


def tub(t, at, low, high, tall, full, color=PINE):
    """Staves and two hoops, as for washing."""
    first = len(t.pieces)
    staves(t, 20, low, (low + high) / 2 + 0.004, high, tall, 0.016, color, cuts=3)
    head(t, low - 0.012, 0.045, color, 4)
    radius = lambda z: low + (high - low) * z / tall
    hoop(t, radius, 0, tall * 0.20, 0.028)
    hoop(t, radius, 0, tall * 0.74, 0.028)
    lathe(t, [(radius(full) - 0.016, full), (0.12, full + 0.002), (0.002, full + 0.001)], (0.42, 0.44, 0.43), shine=0.80)
    for piece in t.pieces[first:]:
        piece.data.transform(Matrix.Translation(at))


def washtub():
    """Two tubs on a bench, a scrubbing board, and what is being washed."""
    t = Thing()
    for y in (-0.13, 0.13):
        t.board((1.75, 0.25, 0.045), GREY, (0, y, 0.47), (0, 0, 0), 0.006, 4, ends=tone(PINE))
    for x in (-0.66, 0.66):
        for y in (-0.17, 0.17):
            t.pole([(x * 1.0, y * 0.8, 0.45), (x * 1.13, y * 1.35, 0)], 0.026, tone(OAK), WOOD, 8)
    tub(t, (-0.42, 0, 0.495), 0.255, 0.305, 0.27, 0.21)
    tub(t, (0.42, 0, 0.495), 0.24, 0.285, 0.25, 0.19)
    way = Matrix.Translation((-0.50, 0.03, 0.80)) @ Euler((math.radians(-24), 0, 0.12)).to_matrix().to_4x4()

    def boarded(size, at, turn=(0, 0, 0), color=PINE, **more):
        t.board(size, color, (0, 0, 0), (0, 0, 0), **more)
        t.pieces[-1].data.transform(way @ Matrix.Translation(at) @ Euler(turn).to_matrix().to_4x4())

    for x in (-0.15, 0.15):
        boarded((0.62, 0.028, 0.034), (x, 0, 0), (0, UP, 0), bevel=0.004)
    boarded((0.28, 0.020, 0.13), (0, 0, 0.225), bevel=0.003)
    for i in range(12):
        t.pole([way @ Vector((x, 0, 0.14 - i * 0.027)) for x in (-0.14, 0.14)], 0.0135, tone((0.50, 0.42, 0.30)), WOOD, 7)
    # A wet shirt over the rim of the second tub.
    rows, columns = 13, 13
    p = []
    for r in range(rows):
        u = r / (rows - 1) * 2 - 1
        for c in range(columns):
            v = c / (columns - 1) * 2 - 1
            fold = 0.016 * math.sin(v * 9 + u * 2) + 0.010 * math.sin(v * 17 + 1)
            y = -0.285 - 0.03 * math.cos(u * 2.4) * (1 if u > 0 else -1) + (0.09 if u < 0 else 0) * abs(u) ** 1.5 + fold * (0.5 + abs(u))
            z = 0.762 - 0.24 * abs(u) ** 1.5 * (1 if u > 0 else 0.35) + 0.004 * math.sin(v * 13)
            p.append((0.42 + v * 0.17 * (1 - 0.1 * abs(u)), y - 0.03 * v * v * -1.0, z))
    f = [(r * columns + c, r * columns + c + 1, (r + 1) * columns + c + 1, (r + 1) * columns + c) for r in range(rows - 1) for c in range(columns - 1)]
    n = len(p)
    p += [(x, y + 0.006, z - 0.005) for x, y, z in p]
    f = [q[::-1] for q in f] + [tuple(i + n for i in q) for q in f]
    t.sheet(p, f, tone((0.90, 0.88, 0.82), 0.02), CLOTH, [((i % n % columns) * 0.03, (i % n // columns) * 0.04) for q in f for i in q])
    t.finish("washtub")


def kettle():
    """An iron pot hung from three poles, over ashes and charred ends."""
    t = Thing()
    top = Vector((0, 0, 1.62))
    for i in range(3):
        a = i * 2 * math.pi / 3 + 0.4
        foot = Vector((0.82 * math.cos(a), 0.82 * math.sin(a), 0))
        past = top + (top - foot) * 0.12 + Vector((0.03 * math.cos(a + 1.6), 0.03 * math.sin(a + 1.6), 0))
        t.pole([foot.lerp(past, u) for u in np.linspace(0, 1, 7)], np.linspace(0.034, 0.024, 7), tone(GREY), BARK, 9, tone(PINE), rough=0.004, bumps=0.12)
    for k in range(3):
        t.pole([(0.075 * math.cos(b), 0.075 * math.sin(b), 1.60 + k * 0.016) for b in np.linspace(0, 2 * np.pi, 13)[:-1]], 0.008, tone((0.55, 0.46, 0.32)), CLOTH, 6, closed=True)
    # A chain of long links down to the bail.
    for i in range(10):
        z = 1.555 - i * 0.058
        flat = i % 2
        ring = [(0.014 * math.cos(b) * (1 - flat), 0.014 * math.cos(b) * flat, z + 0.036 * math.sin(b)) for b in np.linspace(0, 2 * np.pi, 11)[:-1]]
        t.pole(ring, 0.0042, IRON, SMOOTH, 5, shine=0.3, closed=True)
    base = 0.30
    lathe(t, [(0.002, base), (0.12, base + 0.008), (0.215, base + 0.07), (0.262, base + 0.17), (0.262, base + 0.27), (0.235, base + 0.345), (0.255, base + 0.385), (0.262, base + 0.392), (0.248, base + 0.394), (0.222, base + 0.345), (0.225, base + 0.31)], tone(np.array(IRON) * 0.62, 0.03), SMOOTH, 30, 0.22)
    lathe(t, [(0.226, base + 0.315), (0.1, base + 0.317), (0.002, base + 0.316)], (0.30, 0.29, 0.26), SMOOTH, 24, 0.75)
    t.pole([(0.25 * math.cos(b), 0, base + 0.37 + 0.33 * math.sin(b)) for b in np.linspace(0, math.pi, 15)], 0.007, IRON, SMOOTH, 6, shine=0.3)
    lathe(t, [(0.46, 0.0), (0.34, 0.035), (0.15, 0.06), (0.002, 0.065)], (0.46, 0.44, 0.42), EARTH, 22)
    for i in range(7):
        a = i * 0.9 + 0.2
        q = [Vector((r * math.cos(a), r * math.sin(a), 0.10 - r * 0.06)) for r in np.linspace(0.07, 0.52, 5)]
        t.pole(q, [0.026, 0.032, 0.036, 0.036, 0.035], tone(COAL if i % 3 else (0.20, 0.16, 0.13)), BARK, 8, tone(PINE), rough=0.004, bumps=0.15)
    for i in range(11):
        a = i * 2 * math.pi / 11
        lump(t, (0.62 * math.cos(a), 0.62 * math.sin(a), 0.05), (0.13, 0.10, 0.09), STONE, ROCK, 0.2)
    t.finish("kettle")


def sawbuck():
    """A log across two crossed frames, half sawn, and the saw in the cut."""
    t = Thing()
    for x in (-0.42, 0.42):
        for s in (-1, 1):
            t.board((1.12, 0.075, 0.05), GREY, (x + s * 0.026, 0, 0.44), (0, 0, 0), 0.006, 2, ends=tone(PINE))
            t.pieces[-1].data.transform(Matrix.Translation((x + s * 0.026, 0, 0.44)) @ Euler((s * 0.60, 0, 0)).to_matrix().to_4x4() @ Euler((0, UP, 0)).to_matrix().to_4x4() @ Matrix.Translation((-x - s * 0.026, 0, -0.44)))
    t.pole([(x, 0, 0.36) for x in (-0.46, 0.46)], 0.022, tone(OAK), WOOD, 8)
    t.pole([(x, 0.012 * math.sin(x * 3), 0.66) for x in np.linspace(-0.98, 0.98, 11)], np.linspace(0.108, 0.094, 11), tone((0.36, 0.30, 0.25)), BARK, 16, tone(PINE), rough=0.007, bumps=0.10)
    # The bow saw: a blade, two arms, a bar between them and a twisted cord.
    x = 0.12
    t.board((0.92, 0.003, 0.045), (0.42, 0.40, 0.38), (x, 0, 0.70), (0, 0, UP), 0.0008, 2, SMOOTH, shine=0.55)
    for s in (-1, 1):
        handle(t, [(x, s * 0.45, 0.66), (x, s * 0.452, 0.78), (x, s * 0.440, 0.92), (x, s * 0.462, 1.09)], [0.017, 0.016, 0.017, 0.013])
    handle(t, [(x, -0.44, 0.90), (x, 0.44, 0.90)], 0.012)
    t.pole([(x, y, 1.065) for y in np.linspace(-0.455, 0.455, 7)], 0.006, tone((0.55, 0.46, 0.32)), CLOTH, 6)
    heap_at = len(t.pieces)
    lathe(t, [(0.30, 0.0), (0.20, 0.022), (0.08, 0.05), (0.002, 0.058)], (0.68, 0.55, 0.37), EARTH, 18, at=(x, 0.05, 0))
    for i in range(6):
        a = 0.6 + i * 0.75
        split(t, (0.95 * math.cos(a) * (0.9 + 0.12 * (i % 2)), 0.55 * math.sin(a) + (0.30 if math.sin(a) > 0 else -0.30), 0.065), 0.095, 0.44, luck.uniform(-0.3, 0.3), luck.uniform(0, 3), i % 3 == 0)
    t.finish("sawbuck")


def pumpkin(t, at, size, color, squat=0.74):
    ribs, rows, sides = 10, 9, 40
    p = []
    turn = Euler((luck.uniform(-0.25, 0.25), luck.uniform(-0.25, 0.25), luck.uniform(0, 6))).to_matrix()
    for r in range(rows):
        b = math.pi * (r / (rows - 1)) - UP
        for k in range(sides):
            a = 2 * math.pi * k / sides
            rib = 1 - 0.105 * abs(math.cos(a * ribs / 2)) ** 3 * math.cos(b) ** 0.5
            rr = math.cos(b) ** 0.75 * rib if abs(math.cos(b)) > 1e-4 else 0.01
            z = math.sin(b) * squat - (0.13 if r == rows - 1 else 0.02 if r == rows - 2 else 0)
            p.append(Vector(at) + turn @ (Vector((rr * math.cos(a), rr * math.sin(a), z)) * size))
    f = [(r * sides + k, r * sides + (k + 1) % sides, (r + 1) * sides + (k + 1) % sides, (r + 1) * sides + k) for r in range(rows - 1) for k in range(sides)]
    t.sheet(p, f, tone(color, 0.10), SMOOTH, [((k + (c in (1, 2))) * 0.05 * size, (r + (c in (2, 3))) * 0.2 * size) for r in range(rows - 1) for k in range(sides) for c in range(4)], 0.22)
    stem = [(0, 0, 0.56), (0.02, 0.01, 0.74), (0.09, 0.03, 0.88), (0.17, 0.02, 0.92)]
    t.pole([Vector(at) + turn @ (Vector(q) * size) for q in stem], np.array([0.12, 0.065, 0.055, 0.075]) * size, tone((0.36, 0.36, 0.20)), BARK, 6)


def pumpkins():
    t = Thing()
    gold = [(0.74, 0.40, 0.13), (0.78, 0.47, 0.17), (0.68, 0.34, 0.12), (0.72, 0.52, 0.24)]
    for i, (x, y, z, size) in enumerate((
        (-0.72, 0.05, 0, 0.215), (-0.27, 0.12, 0, 0.235), (0.20, 0.06, 0, 0.20), (0.62, 0.12, 0, 0.225), (-0.50, -0.34, 0, 0.18), (-0.06, -0.30, 0, 0.195),
        (0.38, -0.31, 0, 0.17), (-0.50, 0.05, 0.27, 0.165), (-0.03, 0.02, 0.27, 0.175), (0.42, 0.04, 0.26, 0.155), (0.98, -0.22, 0, 0.15),
    )):
        pumpkin(t, (x, y, z + size * 0.72), size, gold[i % 4])
    # Two long-necked squashes among them.
    for x, y, a in ((0.80, -0.42, 0.4), (-0.92, -0.32, 2.2)):
        line = [(x + 0.44 * u * math.cos(a), y + 0.44 * u * math.sin(a), 0.075 + 0.05 * u * u) for u in np.linspace(0, 1, 9)]
        t.pole(line, [0.03, 0.072, 0.086, 0.078, 0.055, 0.042, 0.038, 0.036, 0.020], tone((0.72, 0.58, 0.32)), SMOOTH, 14, shine=0.2)
    t.finish("pumpkins")


def skeps():
    """Beehives coiled from straw, on a bench."""
    t = Thing()
    for y in (-0.15, 0.15):
        t.board((1.95, 0.28, 0.05), GREY, (0, y, 0.50), (0, 0, 0), 0.007, 4, ends=tone(PINE))
    for x in (-0.72, 0.72):
        for y in (-0.20, 0.20):
            t.pole([(x, y * 0.9, 0.48), (x * 1.08, y * 1.25, -0.05)], 0.034, tone(GREY), BARK, 8, rough=0.003)
    for x, size in ((-0.60, 1.0), (0.02, 0.93), (0.62, 1.03)):
        z, turns = 0.545, 12
        for i in range(turns):
            u = i / (turns - 1)
            r = 0.225 * size * math.sqrt(max(1 - (max(u - 0.25, 0) / 0.77) ** 2.2, 0.012))
            ring = [(x + r * math.cos(b), r * math.sin(b), z + 0.4 * size * u) for b in np.linspace(0, 2 * np.pi, 29)[:-1]]
            t.pole(ring, 0.0225 * size, tone(HUSK, 0.08), STRAW, 8, closed=True, rough=0.002)
            for k in range(12):
                b = 2 * math.pi * (k + 0.5 * (i % 2)) / 12
                if r > 0.05:
                    out = (math.cos(b), math.sin(b))
                    t.pole([(x + out[0] * (r + 0.021 * size), out[1] * (r + 0.021 * size), z + 0.4 * size * u + h) for h in (-0.019, 0.019)], 0.0045, tone((0.45, 0.35, 0.20)), WOOD, 4)
        lathe(t, [(0.07 * size, z + 0.375 * size), (0.05 * size, z + 0.412 * size), (0.002, z + 0.425 * size)], tone(HUSK), STRAW, 14, at=(x, 0, 0))
        lump(t, (x, -0.236 * size, 0.560), (0.045, 0.014, 0.022), (0.05, 0.04, 0.03), SMOOTH, 0.0)
    t.finish("skeps")


def lumber():
    """Sawn boards stacked with sticks between, so that they dry."""
    t = Thing()
    for x in (-1.15, 0, 1.15):
        t.board((0.95, 0.12, 0.11), GREY, (x, 0, 0.055), (0, 0, UP), 0.010, 2, HEWN, ends=tone(PINE))
    z = 0.11
    for layer in range(6):
        y = -0.44
        while y < 0.36:
            wide = luck.uniform(0.17, 0.26)
            if y + wide > 0.48:
                wide = 0.47 - y
            if not (layer == 5 and y < -0.1):
                long = luck.uniform(2.95, 3.25)
                fresh = np.array(PINE) * luck.uniform(0.95, 1.15) if layer > 2 or luck.random() < 0.4 else np.array(GREY)
                t.board((long, wide - 0.008, 0.030), fresh, (luck.uniform(-0.07, 0.07), y + wide / 2, z + 0.015), (0, 0, luck.uniform(-0.004, 0.004)), 0.003, 4, ends=tone(np.array(PINE) * 1.05))
            y += wide
        z += 0.031
        if layer < 5:
            for x in (-1.12, 0.02, 1.13):
                t.board((0.92, 0.035, 0.024), PINE, (x + luck.uniform(-0.03, 0.03), 0.01, z + 0.012), (0, 0, UP), 0.002)
            z += 0.0245
    t.finish("lumber")


def jugs():
    """Stoneware on a rough bench: jugs, a crock with a lid, and a churn beside it."""
    t = Thing()
    t.board((1.45, 0.34, 0.055), GREY, (0, 0, 0.44), (0, 0, 0), 0.010, 4, HEWN, ends=tone(PINE))
    for x in (-0.55, 0.55):
        for y in (-0.11, 0.11):
            t.pole([(x, y, 0.42), (x * 1.13, y * 1.6, 0)], 0.026, tone(GREY), BARK, 8)
    top = 0.468

    def jug(x, y, s, color):
        lathe(t, [(0.002, 0.002), (0.095, 0), (0.112, 0.02), (0.128, 0.10), (0.126, 0.18), (0.098, 0.255), (0.045, 0.305), (0.030, 0.325), (0.032, 0.350), (0.040, 0.356), (0.040, 0.372), (0.026, 0.376), (0.020, 0.35)], (0, 0, 0), SMOOTH, 26, 0.42)
        piece = t.pieces[-1]
        paint = piece.data.color_attributes["paint"]
        for loop in piece.data.loops:
            z = piece.data.vertices[loop.vertex_index].co.z
            band = 0.75 if 0.262 < z < 0.31 else 1.0
            paint.data[loop.index].color = (*(np.array(color) * band), 1)
        piece.data.transform(Matrix.Translation((x, y, top)) @ Matrix.Scale(s, 4))
        a = luck.uniform(0, 6)
        loop = [(0.074 + 0.048 * math.cos(b) + 0.020 * (1 - math.sin(b)) * 0.5, 0.283 + 0.062 * math.sin(b)) for b in np.linspace(2.6, -1.1, 12)]
        t.pole([(x + r * math.cos(a) * s, y + r * math.sin(a) * s, top + z * s) for r, z in loop], 0.014 * s, tone(color, 0.03), SMOOTH, 7, shine=0.4)
        t.pole([(x, y, top + 0.35 * s), (x, y, top + 0.40 * s)], 0.018 * s, tone((0.55, 0.42, 0.28)), WOOD, 8)

    jug(-0.52, 0.02, 1.0, tone(CLAY, 0.05))
    jug(-0.22, -0.03, 0.82, tone((0.38, 0.27, 0.19), 0.05))
    jug(0.54, 0.03, 0.92, tone(CLAY, 0.05))
    lathe(t, [(0.002, 0.002), (0.128, 0), (0.140, 0.015), (0.150, 0.15), (0.142, 0.25), (0.154, 0.262), (0.154, 0.284), (0.135, 0.286)], tone(CLAY, 0.05), SMOOTH, 28, 0.42, at=(0.16, 0, top))
    lathe(t, [(0.158, 0.287), (0.158, 0.305), (0.03, 0.312), (0.022, 0.33), (0.028, 0.345), (0.002, 0.352)], tone(PINE), WOOD, 24, at=(0.16, 0, top))
    # The churn stands on the ground, with its dasher.
    first = len(t.pieces)
    staves(t, 14, 0.150, 0.140, 0.112, 0.62, 0.014, PINE, cuts=3)
    radius = lambda z: 0.150 - 0.038 * z / 0.62 + 0.006
    for z in (0.06, 0.30, 0.56):
        hoop(t, radius, 0, z, 0.026)
    head(t, 0.106, 0.612, PINE, 3)
    t.pole([(0, 0, 0.60), (0.01, 0, 1.02)], 0.0135, tone((0.52, 0.38, 0.23)), WOOD, 8, shine=0.2)
    for piece in t.pieces[first:]:
        piece.data.transform(Matrix.Translation((0.98, -0.06, 0)))
    t.finish("jugs")


def skiff():
    """A flat-bottomed river boat drawn up on the bank, with its poles and a rope."""
    t = Thing()
    long, wide = 4.6, 1.15
    columns = 25
    xs = np.linspace(-long / 2, long / 2, columns)
    half = lambda x: wide / 2 * (1 - 0.42 * abs(2 * x / long) ** 2.6)
    rise = lambda x: 0.26 * abs(2 * x / long) ** 3.2
    tone_of = np.array(GREY) * 0.92
    # The bottom is planked across.
    for i in range(18):
        x = -long / 2 + 0.17 + (long - 0.34) * i / 17
        slope = 0.26 * 3.2 * abs(2 * x / long) ** 2.2 * 2 / long * math.copysign(1, x)
        t.board((half(x) * 2 - 0.02, 0.244, 0.024), tone_of, (x, 0, 0.06 + rise(x)), (0, 0, 0), 0.003)
        t.pieces[-1].data.transform(Matrix.Translation((x, 0, 0.06 + rise(x))) @ Euler((0, -math.atan(slope), 0)).to_matrix().to_4x4() @ Euler((0, 0, UP)).to_matrix().to_4x4() @ Matrix.Translation((-x, 0, -0.06 - rise(x))))
    # Two strakes on each side.
    for s in (-1, 1):
        for low, high, out0, out1 in ((0.0, 0.21, 0.0, 0.035), (0.20, 0.40, 0.045, 0.085)):
            p = []
            for x in xs:
                for z, out, thick in ((low, out0, 0), (high, out1, 0), (high, out1, 0.024), (low, out0, 0.024)):
                    p.append((x, s * (half(x) + out - thick), 0.05 + rise(x) + z))
            f = [(r * 4 + k, r * 4 + (k + 1) % 4, r * 4 + 4 + (k + 1) % 4, r * 4 + 4 + k)[::s] for r in range(columns - 1) for k in range(4)]
            f += [(0, 1, 2, 3)[::-s], tuple(4 * (columns - 1) + k for k in range(4))[::s]]
            t.sheet(p, f, tone(tone_of), WOOD, [(p[i][0], p[i][2] + p[i][1] * 0.4) for q in f for i in q], 0.0, 0.002)
        t.pole([(x, s * (half(x) + 0.092), 0.455 + rise(x)) for x in xs], 0.023, tone(OAK), WOOD, 7, tone(PINE))
    for x in (-1.45, -0.72, 0, 0.72, 1.45):
        for s in (-1, 1):
            t.board((0.40, 0.045, 0.04), OAK, (x, s * (half(x) + 0.005), 0.25 + rise(x)), (0, UP, 0), 0.005)
            t.pieces[-1].data.transform(Matrix.Translation((0, 0, 0)))
        t.board((half(x) * 2 - 0.05, 0.055, 0.045), OAK, (x, 0, 0.095 + rise(x)), (0, 0, UP), 0.005)
    for x, deep in ((-1.0, 0.24), (1.05, 0.24)):
        t.board((half(x) * 2 + 0.05, deep, 0.030), GREY, (x, 0, 0.36 + rise(x)), (0, 0, UP), 0.005, 2)
    for s in (-1, 1):
        x = s * (long / 2 - 0.02)
        t.board((half(x) * 2 + 0.17, 0.045, 0.44), tone_of, (x, 0, 0.27 + rise(x)), (0, 0, UP), 0.006, 2)
        t.board((half(x) * 2 + 0.17, 0.40, 0.028), GREY, (x - s * 0.20, 0, 0.45 + rise(x - s * 0.2)), (0, 0, UP), 0.005, 2)
    for y, a in ((0.16, 0.02), (0.02, -0.03)):
        t.pole([(x, y + a * x, 0.47 + 0.12 * abs(x / 2) ** 2) for x in np.linspace(-2.1, 2.2, 8)], 0.022, tone((0.52, 0.40, 0.26)), WOOD, 8, tone(PINE), shine=0.15)
    # A coil of rope in the bow.
    turns = np.linspace(0, 5 * 2 * np.pi, 90)
    t.pole([((0.10 + 0.012 * a / 6.28) * math.cos(a) + 1.72, (0.10 + 0.012 * a / 6.28) * math.sin(a) - 0.05, 0.30 + 0.008 * a) for a in turns], 0.014, tone((0.58, 0.49, 0.34)), CLOTH, 6)
    t.finish("skiff")


def milestone():
    """A squared stone beside the road, sunk a little to one side."""
    t = Thing()
    p, f = [], []
    rows = [(0.0, 1.06), (0.25, 1.02), (0.55, 1.0), (0.74, 0.98), (0.82, 0.90), (0.87, 0.70), (0.895, 0.40)]
    ring = [(-1, -1), (-0.33, -1), (0.33, -1), (1, -1), (1, 0), (1, 1), (0.33, 1), (-0.33, 1), (-1, 1), (-1, 0)]
    for z, s in rows:
        for x, y in ring:
            q = Vector((x * 0.185 * s, y * 0.095 * (s if z < 0.8 else 1), z - 0.15))
            p.append(q + noise.noise_vector(q * 4) * 0.010)
    n = len(ring)
    f = [(r * n + k, r * n + (k + 1) % n, (r + 1) * n + (k + 1) % n, (r + 1) * n + k) for r in range(len(rows) - 1) for k in range(n)] + [tuple(range((len(rows) - 1) * n, len(rows) * n))]
    lean = Euler((0.05, 0.09, 0)).to_matrix()
    p = [lean @ q for q in p]
    t.sheet(p, f, tone(np.array(STONE) * 1.08), ROCK, [(p[i].x + p[i].y, p[i].z + p[i].y * 0.3) for q in f for i in q])
    for i in range(6):
        a = i * 1.1 + 0.4
        lump(t, (0.30 * math.cos(a), 0.24 * math.sin(a), 0.01), (0.09, 0.07, 0.05), STONE)
    t.finish("milestone")


def camp():
    """Where others stopped for the night: a dead fire, a log to sit on, a few sticks."""
    t = Thing()
    for i in range(12):
        a = 2 * math.pi * i / 12
        if i == 4:
            a += 0.2
        lump(t, (0.52 * math.cos(a), 0.52 * math.sin(a), 0.055), (0.15, 0.115, 0.10), np.array(STONE) * (0.75 if i % 3 else 1), ROCK, 0.2)
    lathe(t, [(0.45, 0.0), (0.34, 0.03), (0.14, 0.055), (0.002, 0.06)], (0.40, 0.385, 0.37), EARTH, 22)
    for i in range(7):
        a = i * 0.92
        q = [Vector((r * math.cos(a), r * math.sin(a), 0.085 - r * 0.07)) for r in np.linspace(-0.10, 0.36, 4)]
        t.pole(q, 0.026, tone(COAL), BARK, 7, rough=0.004, bumps=0.15)
    t.pole([(x, 1.22 + 0.03 * math.sin(x * 3), 0.175) for x in np.linspace(-1.0, 1.0, 11)], np.linspace(0.185, 0.165, 11), tone((0.36, 0.30, 0.25)), BARK, 18, tone(np.array(PINE) * 0.85), rough=0.010, bumps=0.12)
    for i in range(8):
        split(t, (-1.35 + 0.12 * (i % 4) + 0.06 * (i // 4), 0.15, 0.07 + 0.125 * (i // 4)), 0.085, 0.55, math.pi * (i % 2), UP + luck.uniform(-0.1, 0.1), i % 3 == 0)
    t.finish("camp")


def corn():
    """Ears of corn heaped in a basket, their husks pulled back, and some on the ground."""
    t = Thing()
    basket(t, (0, 0, 0), 0.23, 0.33, 0.36)
    lathe(t, [(0.30, 0.31), (0.18, 0.36), (0.002, 0.38)], tone(np.array(HUSK) * 0.5), STRAW, 16)

    def ear(at, turn, tilt):
        place = Matrix.Translation(at) @ Euler((0, tilt, turn)).to_matrix().to_4x4()
        long, sides, rows = 0.20, 12, 12
        gold = tone((0.80, 0.60, 0.22) if luck.random() < 0.7 else (0.80, 0.73, 0.55), 0.06)
        p = []
        for r in range(rows):
            u = r / (rows - 1)
            for k in range(sides):
                a = 2 * math.pi * k / sides
                size = 0.0235 * (1 - 0.55 * u ** 3) * (1 + 0.09 * (-1) ** k) * (1.04 if r % 2 else 0.97)
                p.append(place @ Vector((u * long, size * math.cos(a), size * math.sin(a))))
        f = [(r * sides + k, r * sides + (k + 1) % sides, (r + 1) * sides + (k + 1) % sides, (r + 1) * sides + k) for r in range(rows - 1) for k in range(sides)] + [tuple(range((rows - 1) * sides, rows * sides))]
        t.sheet(p, f, gold, SMOOTH, [(0, 0)] * sum(len(q) for q in f), 0.35)
        for k in range(5):
            a = 2 * math.pi * k / 5 + luck.uniform(-0.3, 0.3)
            out = Vector((0, math.cos(a), math.sin(a)))
            side = Vector((0, -math.sin(a), math.cos(a)))
            line = [(0.01, 0.018), (-0.045, 0.034), (-0.11, 0.045 + luck.uniform(-0.02, 0.03))]
            q = [place @ (Vector((x, 0, 0)) + out * r + side * w * s) for (x, r), w in zip(line, (0.014, 0.018, 0.004)) for s in (-1, 1)]
            g = [(0, 1, 3, 2), (2, 3, 5, 4)]
            q += [v + (place.to_3x3() @ out) * -0.0015 for v in q]
            g = [h[::-1] for h in g] + [tuple(i + 6 for i in h) for h in g]
            t.sheet(q, g, tone(HUSK, 0.1), STRAW, [(i % 6 * 0.02, i % 2 * 0.03) for h in g for i in h])

    for i in range(26):
        out, a = math.sqrt(luck.uniform(0, 1)) * 0.21, luck.uniform(0, 6.28)
        ear(Vector((out * math.cos(a), out * math.sin(a), 0.41 - out * 0.22 + 0.035 * (i % 3))), luck.uniform(0, 6.28), luck.uniform(-0.35, 0.35))
    for i in range(6):
        a = luck.uniform(0, 6.28)
        ear(Vector((0.48 * math.cos(a), 0.44 * math.sin(a), 0.025)), luck.uniform(0, 6.28), 0.0)
    t.finish("corn")


def timbers():
    """Trunks squared with the broadax, on skids."""
    t = Thing()
    for x in (-1.3, 1.3):
        t.pole([(x, y, 0.09) for y in np.linspace(-0.8, 0.8, 6)], 0.085, tone((0.36, 0.30, 0.25)), BARK, 10, tone(PINE), rough=0.006, bumps=0.1)
    for i, (y, z) in enumerate(((-0.50, 0), (-0.16, 0), (0.18, 0), (0.52, 0), (-0.32, 1), (0.03, 1))):
        size = 0.29 + luck.uniform(-0.015, 0.02)
        t.board((3.9 + luck.uniform(-0.3, 0.4), size, size), np.array(PINE) * luck.uniform(0.80, 1.0), (luck.uniform(-0.12, 0.12), y, 0.175 + size / 2 + z * 0.305), (0, 0, luck.uniform(-0.012, 0.012)), 0.022, 7, HEWN, ends=tone(np.array(PINE) * 1.08), rough=0.008)
    for i in range(16):
        lump(t, (luck.uniform(-1.9, 1.9), luck.choice([-1, 1]) * luck.uniform(0.75, 1.05), 0.012), (0.07, 0.04, 0.010), PINE, WOOD, 0.15, detail=1, flat=True)
    t.finish("timbers")


ALL = ["pigs", "bars", "coals", "ore", "grindstone", "wheels", "broken_wheel", "plow", "washtub", "kettle", "sawbuck", "pumpkins", "skeps", "lumber", "jugs", "skiff", "milestone", "camp", "corn", "timbers"]


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[2:] or ALL:
        goods.luck = luck
        bpy.ops.wm.read_factory_settings(use_empty=True)
        globals()[name]()


if __name__ == "__main__":
    main()
