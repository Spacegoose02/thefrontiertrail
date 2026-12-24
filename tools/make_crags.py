"""Carves the pale rock across the river at Clifton Forge.

It takes three steps, because the rock has to fit the land:
  godot --headless --path . -s res://tools/pack_crags.gd -- land /tmp/crags
  python3 tools/make_crags.py /tmp/crags
  godot --headless --path . -s res://tools/pack_crags.gd -- pack /tmp/crags

Each rock is a solid cut by its beds and cracks into blocks, some further out
than others. Its surface is then traced and shaded by how hemmed in each spot is.
"""
import json
import sys
from pathlib import Path

import numpy as np
from scipy.ndimage import gaussian_filter, label, map_coordinates
from skimage.measure import marching_cubes

WORK = Path(sys.argv[1])
SPAN = 1.8  # Meters one picture of rock covers, as in scripts/mesh_kit.gd.
PALE, GRAY = np.array([0.62, 0.60, 0.56]), np.array([0.42, 0.42, 0.41])
RUST, MOSS = np.array([0.56, 0.42, 0.30]), np.array([0.27, 0.29, 0.19])


def turned(tip, roll):
    """How the beds lie: tipped about x, then rolled about z."""
    a, b = np.cos(tip), np.sin(tip)
    c, d = np.cos(roll), np.sin(roll)
    return np.array([[1, 0, 0], [0, a, -b], [0, b, a]]) @ np.array([[c, -d, 0], [d, c, 0], [0, 0, 1]])


def luck(*cells):
    """A steady random number from 0 to 1 for each block."""
    mixed = np.zeros(cells[0].shape, np.uint32)
    for cell, prime in zip(cells, (374761393, 668265263, 2147483647)):
        mixed = (mixed ^ (cell.astype(np.int64) & 0xFFFFFFFF).astype(np.uint32)) * np.uint32(prime | 1)
        mixed ^= mixed >> 15
    mixed = mixed * np.uint32(1274126177)
    return ((mixed ^ (mixed >> 16)) & 0xFFFF).astype(np.float32) / 65535


def noise(points, size, seed):
    """Smooth noise from about -1 to 1, with lumps [size] meters wide."""
    table = gaussian_filter(np.random.default_rng(seed).standard_normal((48, 48, 48)).astype(np.float32), 0.7, mode="wrap")
    table /= table.std() * 2
    return map_coordinates(table, [points[k] / size % 48 for k in range(3)], order=1, mode="grid-wrap")


def flattened(solid, p, block):
    """Gives every block one flat face, as near as it can lie to the curve it had."""
    name = np.zeros(solid.shape, np.int64)
    for part in block:
        part = part.astype(np.int64) - int(part.min())
        name = name * (int(part.max()) + 1) + part
    _, name = np.unique(name.ravel(), return_inverse=True)
    name = name.reshape(-1)
    count = name.max() + 1
    near = np.where(np.abs(solid) < 3.5, 1.0, 0.001).ravel()
    total = np.bincount(name, near, count)
    value = solid.ravel().astype(np.float64)
    places = [p[k].ravel().astype(np.float64) for k in range(3)]
    middle = [np.bincount(name, near * at, count) / total for at in places]
    mean = np.bincount(name, near * value, count) / total
    places = [at - m[name] for at, m in zip(places, middle)]
    square, reach = np.zeros((count, 3, 3)), np.zeros((count, 3))
    for a in range(3):
        reach[:, a] = np.bincount(name, near * places[a] * (value - mean[name]), count)
        for b in range(a, 3):
            square[:, a, b] = square[:, b, a] = np.bincount(name, near * places[a] * places[b], count)
    square += np.eye(3) * (total * 0.03 + 0.01)[:, None, None]
    tilt = np.linalg.solve(square, reach[:, :, None])[:, :, 0]
    # No two blocks face quite the same way.
    tilt += (np.random.default_rng(count).random((count, 3)) - 0.5) * 0.85
    flat = mean[name]
    for k in range(3):
        flat = flat + tilt[name, k] * places[k]
    return flat.reshape(solid.shape).astype(np.float32)


def carve(rock, land, grain):
    spine = np.array(rock["spine"], np.float32)
    tall, thick, lean = rock["tall"], rock["thick"], rock["lean"]
    low = spine.min(0) - [thick + 6, 14, thick + 6]
    high = spine.max(0) + [thick + 6, tall + 6, thick + 6]
    axes = [np.arange(low[k], high[k], grain, np.float32) for k in range(3)]
    p = np.stack(np.meshgrid(*axes, indexing="ij"))

    # How far along the spine each column of the grid is, and how far to its side.
    x, z = p[0][:, 0, :], p[2][:, 0, :]
    best = np.full(x.shape, 1e9, np.float32)
    part, side, foot = np.zeros_like(x), np.zeros_like(x), np.zeros_like(x)
    long = 0.0
    for a, b in zip(spine[:-1], spine[1:]):
        run = b - a
        flat = np.hypot(run[0], run[2])
        t = np.clip(((x - a[0]) * run[0] + (z - a[2]) * run[2]) / flat**2, 0, 1)
        dx, dz = x - a[0] - t * run[0], z - a[2] - t * run[2]
        away = np.hypot(dx, dz)
        nearer = away < best
        best = np.where(nearer, away, best)
        part = np.where(nearer, long + t * flat, part)
        # Positive on the river's side, which is toward negative x.
        side = np.where(nearer, np.sign(-dx + 1e-6) * away, side)
        foot = np.where(nearer, a[1] + t * run[1], foot)
        long += flat

    along = part / long
    wave = np.random.default_rng(rock["seed"])
    steps = np.arange(0, long + 20, 1.0)
    ragged = gaussian_filter(wave.standard_normal(len(steps)), 7)
    ragged = np.interp(part, steps, ragged / ragged.std())
    teeth = np.interp(part, steps, np.repeat(wave.standard_normal(len(steps) // 4 + 1), 4)[: len(steps)])
    crest = np.sin(np.pi * np.clip(along * 0.94 + 0.03, 0, 1)) ** 0.5 * (0.95 + 0.17 * ragged + 0.07 * teeth)
    if rock["gaps"] > 0:
        broken = gaussian_filter(wave.standard_normal(len(steps)), 5)
        broken = np.interp(part, steps, broken / broken.std())
        crest = crest * np.clip((broken + 1.3 - 2 * rock["gaps"]) / 0.6, 0, 1)

    up = p[1] - foot[:, None, :]
    share = np.clip(up / np.maximum(tall * crest, 0.5)[:, None, :], 0, 1)
    width = thick * (0.35 + 0.65 * crest)[:, None, :] * (1 - 0.72 * share**1.6)
    solid = np.minimum(width - np.abs(side[:, None, :] + lean * np.maximum(up, 0)), (tall * crest)[:, None, :] - up)
    solid = np.minimum(solid, (long * 0.5 - np.abs(part - long * 0.5))[:, None, :] + thick)

    # Blocks between the beds and the cracks.
    q = np.tensordot(turned(*rock["beds"]).T, p, 1)
    # Nothing in it is straight, and no two beds are equally thick.
    q = q + np.stack([noise(p, 23.0, s) for s in (1, 2, 3)]) * 2.6 + np.stack([noise(p, 6.0, s) for s in (4, 5, 6)]) * 0.55
    q[1] = q[1] + 0.9 * np.sin(q[1] * 0.83) + 0.35 * np.sin(q[1] * 2.1 + 1.0)
    solid = solid + noise(p, 11.0, rock["seed"]) * 1.4
    crack = np.zeros_like(solid)
    for size, depth in (((7.4, 4.6, 6.4), 2.9), ((3.3, 1.9, 2.8), 1.7), ((1.7, 0.95, 1.5), 0.25)):
        layer = np.floor(q[1] / size[1])
        slide = luck(layer, layer * 0 + 3, layer * 0 + rock["seed"]) * 7
        cell = [q[0] / size[0] + slide, q[1] / size[1], q[2] / size[2] + slide * 1.7]
        block = [np.floor(c) for c in cell]
        solid = np.clip(solid, -4, 4)
        if size[0] > 2:
            solid = flattened(solid, p, block)
        solid = solid + (luck(*block) - 0.5) * depth
        edge = np.min([np.minimum(c % 1, 1 - c % 1) * s for c, s in zip(cell, size)], axis=0)
        deep = np.clip(1 - edge / (0.04 * size[0] + 0.30), 0, 1)
        # Some cracks gape, and others are only a line.
        gape = np.clip(noise(p, 4.0, 21 + int(size[0])) * 1.6 + 0.35, 0, 1)
        solid -= deep * gape * depth * 0.45
        crack = np.maximum(crack, deep * min(depth, 1.0))
    solid += noise(p, 0.9, 5) * 0.10

    # Only what stands on the ground is kept, so that no crumbs hang in the air.
    solid = gaussian_filter(np.clip(solid, -2, 2), 0.3)
    buried = p[1] < land(x, z)[:, None, :]
    pieces, count = label(solid > 0)
    sizes = np.bincount(pieces.ravel(), minlength=count + 1)
    rooted = np.bincount(pieces.ravel(), buried.ravel(), count + 1)
    loose = (rooted < 40) | (sizes < 300)
    loose[0] = False
    solid = np.where(loose[pieces], -0.5, solid)
    points, faces, _, _ = marching_cubes(solid, 0.0)
    filled = (np.clip(solid * 2, -0.5, 0.5) + 0.5) + buried
    filled = np.clip(filled, 0, 1)

    at = points.T
    pull = np.stack([gaussian_filter(solid, 0.42, order=[int(k == a) for a in range(3)]) for k in range(3)])
    normal = -np.stack([map_coordinates(pull[k], at, order=1) for k in range(3)])
    normal /= np.linalg.norm(normal, axis=0) + 1e-9
    near = map_coordinates(gaussian_filter(filled, 1.1 / grain), at, order=1)
    wide = map_coordinates(gaussian_filter(filled, 3.2 / grain), at, order=1)
    open_sky = np.clip(1.25 - 1.0 * np.clip(near - 0.42, 0, 1) * 2.2 - np.clip(wide - 0.45, 0, 1) * 1.1, 0.22, 1.12)
    world = points * grain + low

    # What the ground hides is left out.
    under = land(world[:, 0], world[:, 2]) - world[:, 1]
    faces = faces[(under[faces] < 1.2).any(1)]

    w = world.T
    tone = np.clip(0.55 + 0.5 * noise(w, 5.0, 11) + 0.35 * normal[1], 0, 1)[:, None]
    color = GRAY + (PALE - GRAY) * tone
    streak = np.stack([w[0], w[1] * 0.22, w[2]])
    rust = np.clip(noise(streak, 1.7, 12) * 1.2 - 0.25, 0, 1)[:, None] * 0.65
    color = color + (RUST - color) * rust
    moss = np.clip(noise(w, 4.0, 13) + 0.5 * np.clip(normal[1], 0, 1) - 0.45, 0, 1)[:, None] * 0.8
    color = color + (MOSS - color) * moss
    split = map_coordinates(crack, at, order=1)[:, None]
    color = color * open_sky[:, None] * (1 - 0.42 * split)

    # A face takes its picture from the side it looks to, so points where two
    # such sides meet are doubled.
    if np.einsum("ij,ij->i", np.cross(world[faces[:, 1]] - world[faces[:, 0]], world[faces[:, 2]] - world[faces[:, 0]]), normal.T[faces[:, 0]]).mean() > 0:
        faces = faces[:, ::-1]  # Clockwise from outside, as Godot wants.
    corner_normals = creased(world, faces)
    looks = np.repeat(np.abs(corner_normals.reshape(-1, 3, 3).sum(1)).argmax(1), 3)
    corner = faces.ravel()
    steps = np.round(corner_normals * 24).astype(np.int64) + 24
    keys = (((corner.astype(np.int64) * 3 + looks) * 49 + steps[:, 0]) * 49 + steps[:, 1]) * 49 + steps[:, 2]
    _, first, indices = np.unique(keys, return_index=True, return_inverse=True)
    from_point, axis = corner[first], looks[first]
    v = world[from_point]
    uv = np.where(axis[:, None] == 0, np.stack([v[:, 2], -v[:, 1]], 1), np.where(axis[:, None] == 1, v[:, [0, 2]], np.stack([v[:, 0], -v[:, 1]], 1))) / SPAN
    return v, corner_normals[first], np.clip(color[from_point], 0, 1), uv, indices.reshape(-1)


def creased(points, faces, widest=0.80):
    """The way each corner of each face looks: smooth across a flat side, but sharp
    where two sides meet. [widest] is the cosine of the angle that counts as sharp."""
    out = np.cross(points[faces[:, 2]] - points[faces[:, 0]], points[faces[:, 1]] - points[faces[:, 0]])
    straight = out / (np.linalg.norm(out, axis=1, keepdims=True) + 1e-12)
    corner = faces.ravel()
    order = np.argsort(corner, kind="stable")
    counts = np.bincount(corner, minlength=len(points))
    starts = np.concatenate([[0], np.cumsum(counts)[:-1]])
    total = np.zeros((len(corner), 3))
    owner = np.repeat(np.arange(len(faces)), 3)
    for k in range(counts.max()):
        some = np.nonzero(counts[corner] > k)[0]
        other = owner[order[starts[corner[some]] + k]]
        alike = (straight[other] * straight[owner[some]]).sum(1) > widest
        total[some[alike]] += out[other[alike]]
    return total / (np.linalg.norm(total, axis=1, keepdims=True) + 1e-12)


def main():
    plan = json.loads((WORK / "plan.json").read_text())
    side, step, start = plan["side"], plan["step"], plan["start"]
    heights = np.fromfile(WORK / "land.bin", np.float32).reshape(side, side)

    def land(x, z):
        return map_coordinates(heights, [(np.asarray(z) - start) / step, (np.asarray(x) - start) / step], order=1, mode="nearest")

    for rock in plan["rocks"]:
        v, n, c, uv, i = carve(rock, land, rock["grain"])
        for name, data in (("points", v), ("normals", n), ("colors", c), ("uvs", uv)):
            data.astype(np.float32).tofile(WORK / f"{rock['name']}_{name}.bin")
        i.astype(np.int32).tofile(WORK / f"{rock['name']}_indices.bin")
        print(rock["name"], len(v), "points", len(i) // 3, "triangles")


main()
