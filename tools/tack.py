"""Saddles, bridles, blankets and harness for tools/make_beasts.py. Each strap is laid
against the finished animal, so that it fits.

A part is points, normals, places on the picture, faces, colors and what it is made
of, in the terms of scripts/mesh_kit.gd.
"""
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from scipy.ndimage import gaussian_filter1d

from sculpt import Clay

WOOD, CLOTH, SMOOTH = 0, 9, 13
SPAN = {WOOD: 1.3, CLOTH: 0.22, SMOOTH: 0.7}
LEATHER = (0.235, 0.135, 0.080)
DARK = (0.105, 0.075, 0.058)
BRASS = (0.52, 0.40, 0.20)
IRON = (0.21, 0.20, 0.19)
ROPE = (0.55, 0.46, 0.32)


class Kit:
    def __init__(self):
        self.parts = []
        self.count = 0

    def add(self, points, normals, uv, faces, color, kind, shine=0.0):
        n = len(points)
        color = np.broadcast_to(np.append(color, 1.0) if np.ndim(color) == 1 else color, (n, 4))
        a = np.cross(points[faces[:, 2]] - points[faces[:, 0]], points[faces[:, 1]] - points[faces[:, 0]])
        wrong = (a * normals[faces].sum(1)).sum(1) < 0
        faces = np.where(wrong[:, None], faces[:, ::-1], faces)
        self.parts.append((points, normals, uv / SPAN[kind], faces + self.count, color, np.tile([kind, shine], (n, 1))))
        self.count += n

    def tube(self, line, thick, color, kind=SMOOTH, shine=0.3, sides=9, closed=False):
        """A round cord, or a ring when closed."""
        line = np.array(line, float)
        if closed:
            line = np.concatenate([line, line[:1]])
        way = np.gradient(line, axis=0)
        if closed:
            way[0] = way[-1] = line[1] - line[-2]
        way /= np.linalg.norm(way, axis=1, keepdims=True) + 1e-9
        up = np.cross(way, np.where(np.abs(way[:, :1]) > 0.8, [[0, 0, 1.0]], [[1.0, 0, 0]]))
        up /= np.linalg.norm(up, axis=1, keepdims=True) + 1e-9
        side = np.cross(way, up)
        b = np.linspace(0, 2 * np.pi, sides)
        n = np.cos(b)[None, :, None] * up[:, None] + np.sin(b)[None, :, None] * side[:, None]
        thick = np.broadcast_to(thick, len(line))
        p = line[:, None] + n * thick[:, None, None]
        along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
        uv = np.stack(np.broadcast_arrays(along[:, None], b[None] * thick.mean()), -1)
        self.add(p.reshape(-1, 3), n.reshape(-1, 3), uv.reshape(-1, 2), grid(len(line), sides), color, kind, shine)

    def strap(self, line, out, wide, color, deep=0.004, shine=0.3, kind=SMOOTH):
        """A flat band whose face looks along out, with rounded edges."""
        line, out = np.array(line, float), np.array(out, float)
        way = np.gradient(line, axis=0)
        way /= np.linalg.norm(way, axis=1, keepdims=True) + 1e-9
        out = out - way * (out * way).sum(1, keepdims=True)
        out /= np.linalg.norm(out, axis=1, keepdims=True) + 1e-9
        side = np.cross(way, out)
        half = wide / 2
        shape = np.array([[-half, 0], [-half, deep * 0.6], [-half * 0.84, deep], [0, deep * 1.15], [half * 0.84, deep], [half, deep * 0.6], [half, 0]])
        turn = np.array([[-1, 0], [-0.9, 0.4], [-0.35, 0.95], [0, 1], [0.35, 0.95], [0.9, 0.4], [1, 0]])
        turn = turn / np.linalg.norm(turn, axis=1, keepdims=True)
        p = line[:, None] + side[:, None] * shape[None, :, :1] + out[:, None] * shape[None, :, 1:]
        n = side[:, None] * turn[None, :, :1] + out[:, None] * turn[None, :, 1:]
        along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
        uv = np.stack(np.broadcast_arrays(along[:, None], shape[None, :, 0]), -1)
        self.add(p.reshape(-1, 3), n.reshape(-1, 3), uv.reshape(-1, 2), grid(len(line), 7), color, kind, shine)

    def sheet(self, top, normals, color, deep, kind, shine=0.0):
        """A thick cloth or hide over rows of points, with its edges turned down."""
        rows, columns = top.shape[:2]
        u = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(top[:, columns // 2], axis=0), axis=1))])
        v = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(top[rows // 2], axis=0), axis=1))])
        uv = np.stack(np.broadcast_arrays(u[:, None], v[None]), -1)
        self.add(top.reshape(-1, 3), normals.reshape(-1, 3), uv.reshape(-1, 2), grid(rows, columns), color, kind, shine)
        rim = [(i, 0) for i in range(rows)] + [(rows - 1, j) for j in range(1, columns)] + [(i, columns - 1) for i in range(rows - 2, -1, -1)] + [(0, j) for j in range(columns - 2, -1, -1)]
        i, j = np.array(rim).T
        edge, n = top[i, j], normals[i, j]
        way = np.gradient(edge, axis=0)
        out = np.cross(way, n)
        out /= np.linalg.norm(out, axis=1, keepdims=True) + 1e-9
        if ((edge - top.mean((0, 1))) * out).sum() < 0:
            out = -out
        p = np.stack([edge, edge + out * deep * 0.3 - n * deep * 0.4, edge - n * deep], 1)
        m = np.stack([n * 0.7 + out * 0.7, out, out], 1)
        if color.__class__ is np.ndarray and color.ndim == 2:
            color = np.repeat(color.reshape(rows, columns, 4)[i, j], 3, 0)
        self.add(p.reshape(-1, 3), m.reshape(-1, 3), np.repeat(uv[i, j], 3, 0), grid(len(rim), 3), color, kind, shine)

    def clay(self, clay, color, kind, shine):
        points, faces = clay.skin()
        a = np.cross(points[faces[:, 2]] - points[faces[:, 0]], points[faces[:, 1]] - points[faces[:, 0]])
        n = np.zeros_like(points)
        for k in range(3):
            np.add.at(n, faces[:, k], a)
        n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
        solid_out = (n * (points - points.mean(0))).sum()
        if solid_out < 0:
            n = -n
        self.add(points, n, points[:, [2, 0]] + points[:, [1]], faces, color, kind, shine)

    def box(self, center, size, color, kind, shine=0.0):
        for axis in range(3):
            for side in (-1, 1):
                a, b = [(1, 2), (2, 0), (0, 1)][axis]
                p = np.zeros((4, 3))
                p[:, axis] = side * size[axis] / 2
                p[:, a] = np.array([-1, 1, 1, -1]) * size[a] / 2
                p[:, b] = np.array([-1, -1, 1, 1]) * size[b] / 2
                n = np.zeros((4, 3))
                n[:, axis] = side
                self.add(p + center, n, p[:, [a, b]], np.array([[0, 1, 2], [0, 2, 3]]), color, kind, shine)

    def all(self):
        p, n, uv, f, c, k = (np.concatenate(part) for part in zip(*self.parts))
        return p, n, uv, f, c, k


def grid(rows, columns):
    i = np.arange((rows - 1) * columns).reshape(rows - 1, columns)[:, :-1].ravel()
    return np.concatenate([np.stack([i, i + columns, i + 1], 1), np.stack([i + 1, i + columns, i + columns + 1], 1)])


class Body:
    """The finished animal, to lay things against."""

    def __init__(self, points, faces):
        self.tree = BVHTree.FromPolygons(points.tolist(), faces.tolist())

    def out(self, center, way, lift):
        """Where a line from inside the body comes out through the skin."""
        way = np.array(way, float) / np.linalg.norm(way)
        at, normal, _, _ = self.tree.ray_cast(Vector(np.array(center) + way * 1.2), Vector(-way), 1.4)
        if at is None:
            return np.array(center, float), way
        normal = np.array(normal)
        if normal @ way < 0:
            normal = -normal
        return np.array(at) + way * lift, normal

    def loop(self, center, a, b, lift, begin=0.0, end=2 * np.pi, count=40, smooth=1.0):
        """A line around the body in the plane of a and b, from angle to angle."""
        found = [self.out(center, np.cos(t) * np.array(a) + np.sin(t) * np.array(b), lift) for t in np.linspace(begin, end, count)]
        line, normals = (np.array(part) for part in zip(*found))
        return gaussian_filter1d(line, smooth, axis=0, mode="nearest"), gaussian_filter1d(normals, 1.5, axis=0, mode="nearest")


def drape(body, z_low, z_high, down, lift, rows=22, columns=33, center_y=1.18, flare=0.0):
    """A cloth laid over the back. down is how far around each side it hangs, in radians."""
    p, n = np.zeros((rows, columns, 3)), np.zeros((rows, columns, 3))
    for i, z in enumerate(np.linspace(z_low, z_high, rows)):
        for j, t in enumerate(np.linspace(-down, down, columns)):
            p[i, j], n[i, j] = body.out((0, center_y, z), (np.sin(t), np.cos(t), 0), lift)
    for k in range(3):
        for axis in (0, 1):
            p[..., k] = gaussian_filter1d(p[..., k], 1.0, axis=axis, mode="nearest")
            n[..., k] = gaussian_filter1d(n[..., k], 1.4, axis=axis, mode="nearest")
    wave = 0.006 * np.sin(np.linspace(0, 11, rows))[:, None] * np.linspace(-1, 1, columns)[None] ** 4
    p += n * wave[..., None]
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return p, n


def striped(rows, columns, base, band):
    color = np.zeros((rows, columns, 4))
    color[...] = (*base, 1.0)
    for at in (1, 2, rows - 3, rows - 2):
        color[at] = (*band, 1.0)
    return color.reshape(-1, 4)


def make(name, clay, points, faces):
    body = Body(points, faces)
    return horse(clay, body) if name == "horse" else ox(clay, body)


def bridle(clay, body, leather):
    kit = Kit()
    face = clay.nose - clay.poll
    long = np.linalg.norm(face)
    face /= long
    up = np.array([0, -face[2], face[1]])
    up = up if up[1] > 0 else -up
    x = np.array([1.0, 0, 0])
    at = lambda t, below=0.05: clay.poll + face * long * t - up * below
    # Around the nose, and across the brow below the ears.
    line, out = body.loop(at(0.62, 0.075), up, x, 0.002)
    kit.strap(line, out, 0.022, leather)
    line, out = body.loop(at(0.24, 0.085), up, x, 0.002, -1.35, 1.35, 24)
    kit.strap(line, out, 0.018, leather)
    bit = {}
    for side in (-1, 1):
        # The cheek strap, from behind the ears down to the bit.
        line, out = [], []
        for t in np.linspace(0.05, 0.80, 16):
            low = np.interp(t, [0.05, 0.3, 0.80], [0.06, 0.105, 0.055])
            q, n = body.out(at(t, low), side * x, 0.003)
            line.append(q)
            out.append(n)
        line, out = gaussian_filter1d(np.array(line), 0.8, axis=0, mode="nearest"), np.array(out)
        kit.strap(line, out, 0.017, leather)
        bit[side] = line[-1] + side * x * 0.006
        ring = [bit[side] + 0.026 * (np.cos(a) * up + np.sin(a) * face) for a in np.linspace(0, 2 * np.pi, 18)[:-1]]
        kit.tube(ring, 0.0035, IRON, shine=0.6, sides=7, closed=True)
        buckle = line[7] + out[7] * 0.006
        kit.box(buckle, (0.006, 0.022, 0.020), BRASS, SMOOTH, 0.6)
    line, out = body.loop(at(0.045, 0.06), up, x, 0.004, -1.75, 1.75, 26)
    kit.strap(line, out, 0.020, leather)
    line, out = body.loop(at(0.20, 0.10), -up * 0.9 - face * 0.4, x, 0.006, -1.5, 1.5, 26)
    kit.strap(line, out, 0.014, leather)
    print("bit at", bit[1])
    return kit.all()


def horse(clay, body):
    parts = {"bridle": bridle(clay, body, LEATHER)}
    # The blanket, the saddle over it, and the girth that holds both.
    kit = Kit()
    p, n = drape(body, -0.37, 0.33, 1.18, 0.014)
    kit.sheet(p, n, striped(22, 33, (0.36, 0.15, 0.13), (0.62, 0.55, 0.42)), 0.012, CLOTH)
    seat = Clay(0.30, 1.40, 1.75, 0.36, -0.36, 0.0095)
    top = [body.out((0, 1.18, z), (0, 1, 0), 0)[0][1] for z in (-0.24, -0.10, 0.05, 0.20, 0.29)]
    seat.loft([
        (0, top[0] + 0.070, -0.250, 0.060, 0.045, 0.05, 0), (0, top[0] + 0.062, -0.205, 0.088, 0.040, 0.05, 0.1), (0, top[1] + 0.045, -0.10, 0.105, 0.026, 0.04, 0.2),
        (0, top[2] + 0.040, 0.04, 0.150, 0.026, 0.04, 0.25), (0, top[3] + 0.062, 0.18, 0.180, 0.030, 0.045, 0.2), (0, top[4] + 0.092, 0.265, 0.165, 0.030, 0.05, 0.1), (0, top[4] + 0.100, 0.300, 0.11, 0.018, 0.03, 0),
    ], 0.02, square=2.6)
    seat.lump((0, top[0] + 0.105, -0.245), (0.036, 0.034, 0.034), 0.035)
    # A little of the seam that runs around the seat.
    seat.loft([(0.075, top[1] + 0.066, -0.16, 0.004, 0.004, 0.004, 0), (0.118, top[2] + 0.060, 0.03, 0.004, 0.004, 0.004, 0), (0.140, top[3] + 0.082, 0.19, 0.004, 0.004, 0.004, 0)], 0.006, True)
    kit.clay(seat, LEATHER, SMOOTH, 0.42)
    for side in (-1, 1):
        # The broad skirt, then the flap that lies under the rider's leg.
        for low, high, begin, end, lift, tone, narrow in ((-0.27, 0.30, 0.30, 0.92, 0.024, 0.86, 0.10), (-0.24, 0.09, 0.45, 1.48, 0.032, 1.0, 0.32)):
            rows, columns = 16, 18
            q, m = np.zeros((rows, columns, 3)), np.zeros((rows, columns, 3))
            for j, t in enumerate(np.linspace(begin, end, columns)):
                part = j / (columns - 1)
                middle, half = (low + high) / 2, (high - low) / 2
                # Rounded off toward the bottom.
                half *= (1 - narrow * part) * (1 - 0.65 * max(part - 0.8, 0) ** 2 / 0.04 * 0.6)
                for i, s in enumerate(np.linspace(-1, 1, rows)):
                    q[i, j], m[i, j] = body.out((0, 1.18, middle + s * half), (side * np.sin(t), np.cos(t), 0), lift)
            for k in range(3):
                q[..., k] = gaussian_filter1d(gaussian_filter1d(q[..., k], 1.2, axis=0, mode="nearest"), 1.2, axis=1, mode="nearest")
            kit.sheet(q, m, tuple(np.array(LEATHER) * tone), 0.009, SMOOTH, 0.34)
        # The stirrup on its strap.
        line, out = [], []
        for t in np.linspace(0.75, 1.42, 10):
            a, b = body.out((0, 1.18, -0.06), (side * np.sin(t), np.cos(t), 0), 0.046)
            line.append(a)
            out.append(b)
        low = line[-1]
        for drop in np.linspace(0.05, 0.30, 5):
            line.append(low + np.array([side * 0.012, -drop, -0.004]))
            out.append(np.array([side, 0, 0]))
        kit.strap(gaussian_filter1d(np.array(line), 0.9, axis=0, mode="nearest"), out, 0.030, tuple(np.array(LEATHER) * 0.8), 0.006)
        foot = line[-1]
        arch = [foot + np.array([side * 0.0, -0.01 - 0.115 * (1 - np.cos(a)) / 1.0 * 0.9, 0.062 * np.sin(a) * (1.0 if a < 1.9 else 1.0)]) for a in np.linspace(-1.75, 1.75, 22)]
        kit.tube(arch, 0.008, IRON, shine=0.45, sides=8)
        kit.box(foot + np.array([0, -0.138, 0]), (0.052, 0.012, 0.128), IRON, SMOOTH, 0.35)
        print("stirrup at", foot + np.array([0, -0.138, 0]))
    line, out = body.loop((0, 1.15, -0.16), (0, -1, 0), (1, 0, 0), 0.004, -1.75, 1.75, 44)
    kit.strap(line, out, 0.075, tuple(np.array(ROPE) * 0.75), 0.005, 0.0, CLOTH)
    parts["saddle"] = kit.all()

    # What a horse pulls a wagon in.
    kit = Kit()
    center = np.array([0, 1.27, -0.70])
    tip = np.array([0, 0.86, 0.46])
    tip /= np.linalg.norm(tip)
    line, out = body.loop(center, tip, (1, 0, 0), 0.030, 0, 2 * np.pi, 49)
    line[:, 1] += 0.02 * np.cos(np.linspace(0, 2 * np.pi, 49))
    kit.tube(line[:-1], 0.040, DARK, shine=0.22, sides=12, closed=True)
    # The hames: two curved irons over the collar, with a ball at each top.
    for side in (-1, 1):
        half = [line[i] + out[i] * 0.040 + np.array([0, 0, 0.012]) for i in (range(2, 23) if side > 0 else range(46, 25, -1))]
        kit.tube(half, np.linspace(0.012, 0.010, 21), IRON, shine=0.5, sides=8)
        horn = half[0] + np.array([side * 0.018, 0.075, 0.02])
        kit.tube([half[0], (half[0] + horn) / 2 + np.array([side * 0.01, 0, 0]), horn], 0.010, BRASS, shine=0.6, sides=8)
        # The trace, from the collar back along the side to the singletree.
        line2, out2 = [half[11] + np.array([side * 0.012, 0, 0])], [np.array([side, 0, 0.0])]
        for z in np.linspace(-0.40, 0.62, 14):
            a, b = body.out((0, 1.08 - 0.10 * (z + 0.4), z), (side, 0, 0), 0.010)
            line2.append(a)
            out2.append(np.array([side, 0.0, 0.0]))
        for i in range(1, len(line2)):
            line2[i][0] = side * max(abs(line2[i][0]), 0.30)
        end = np.array([side * 0.30, 0.75, 1.42])
        for t in np.linspace(0.12, 1, 7):
            line2.append(line2[14] * (1 - t) + end * t)
            out2.append(np.array([side, 0.0, 0.0]))
        kit.strap(gaussian_filter1d(np.array(line2), 1.5, axis=0, mode="nearest"), out2, 0.036, DARK, 0.006, 0.2)
    for z, wide, begin in ((-0.12, 0.050, 0.0), (0.44, 0.030, 0.0)):
        line, out = body.loop((0, 1.17, z), (0, 1, 0), (1, 0, 0), 0.005, -np.pi if z < 0 else -1.62, np.pi if z < 0 else 1.62, 56)
        kit.strap(line, out, wide, DARK, 0.007, 0.22)
    # Along the back, and around behind the thighs.
    line, out = zip(*[body.out((0, 1.18, z), (0, 1, 0), 0.012) for z in np.linspace(-0.50, 0.68, 24)])
    kit.strap(gaussian_filter1d(np.array(line), 1.0, axis=0, mode="nearest"), out, 0.028, DARK, 0.006, 0.22)
    line, out = body.loop((0, 1.12, 0.44), (0, 0, 1), (1, 0, 0), 0.008, -1.45, 1.45, 34)
    kit.strap(line, out, 0.040, DARK, 0.007, 0.22)
    parts["harness"] = kit.all()
    return parts


def ox(clay, body):
    kit = Kit()
    p, n = drape(body, -0.32, 0.36, 1.05, 0.014, center_y=1.02)
    kit.sheet(p, n, striped(22, 33, (0.44, 0.38, 0.27), (0.28, 0.24, 0.22)), 0.012, CLOTH)
    line, out = body.loop((0, 1.0, -0.05), (0, -1, 0), (1, 0, 0), 0.006, -2.1, 2.1, 50)
    kit.strap(line, out, 0.05, ROPE, 0.006, 0.0, CLOTH)
    halter = Kit()
    face = clay.nose - clay.poll
    long = np.linalg.norm(face)
    face /= long
    up = np.array([0, -face[2], face[1]])
    up = up if up[1] > 0 else -up
    line, out = body.loop(clay.poll + face * long * 0.66 - up * 0.085, up, (1, 0, 0), 0.006)
    halter.tube(line[:-1], 0.008, ROPE, CLOTH, 0.0, closed=True)
    for side in (-1, 1):
        line = []
        for t in np.linspace(0.10, 0.66, 12):
            line.append(body.out(clay.poll + face * long * t - up * np.interp(t, [0.1, 0.35, 0.66], [0.05, 0.13, 0.085]), (side, 0, 0), 0.007)[0])
        halter.tube(gaussian_filter1d(np.array(line), 1.0, axis=0, mode="nearest"), 0.007, ROPE, CLOTH, 0.0)
        if side > 0:
            print("halter at", line[-1])
    return {"blanket": kit.all(), "bridle": halter.all()}
