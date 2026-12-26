"""Combs hair and beards over the heads from tools/make_people.py, for art/people.

Run after make_people.py: python3 tools/make_hair.py <scratch folder> [names]
Then pack both as it says there.

Hair is many narrow ribbons, each with a picture of a lock on it. A ribbon starts at a
root on the scalp and is combed forward in small steps: the style says which way, and
the head below, found with Blender, keeps it from sinking in.
"""
import json
import sys
from pathlib import Path

import numpy as np
import bpy  # noqa: F401  (brings mathutils)
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from PIL import Image, ImageDraw

from hairlines import HIGH, scalp, smooth, whiskers

SCRATCH = Path(sys.argv[1])
ART = Path(__file__).parent.parent / "art" / "people"
COLUMNS = 8
DENSE, LOOSE, WISPY, CURLY = (0, 1, 2), (3, 4), (5,), (6, 7)
BUN = np.array([0.0, -0.004, 0.106])


def unit(v):
    return v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-9)


class Head:
    def __init__(self, name, seed):
        data = np.load(SCRATCH / f"{name}.npz")
        self.points, self.corners = data["points"], data["corners"]
        self.tree = BVHTree.FromPolygons(self.points.tolist(), self.corners.tolist())
        self.luck = np.random.default_rng(seed)
        a, b, c = (self.points[self.corners[:, i]] for i in range(3))
        flat = np.cross(b - a, c - a)
        self.area = np.linalg.norm(flat, axis=1)
        self.flat = unit(flat)
        middle = np.array([0, 0.02, 0.0])
        # Only the outside: not the mouth, and not the hollow behind the eyes.
        self.outer = np.array([self.tree.ray_cast(Vector(p + n * 0.0006), Vector(unit(p - middle)), 0.3)[0] is None for p, n in zip((a + b + c) / 3, self.flat)])
        self.outer &= (self.flat * unit((a + b + c) / 3 - middle)).sum(1) > 0.05
        self.ribbons = []

    def roots(self, count, inside):
        """Spots on the skin, as many to a patch as inside says, from 0 to 1."""
        chance = self.area * self.outer
        found = []
        for _ in range(60):
            pick = self.luck.choice(len(chance), count * 2, p=chance / chance.sum())
            u, v = self.luck.random((2, count * 2))
            u, v = np.where(u + v > 1, 1 - u, u), np.where(u + v > 1, 1 - v, v)
            a, b, c = (self.points[self.corners[pick, i]] for i in range(3))
            p = a + (b - a) * u[:, None] + (c - a) * v[:, None]
            keep = self.luck.random(len(p)) < inside(p)
            found.append(p[keep])
            if sum(map(len, found)) >= count:
                break
        return np.concatenate(found)[:count]

    def below(self, p):
        at, normal, _, _ = self.tree.find_nearest(Vector(p))
        at, normal = np.array(at), np.array(normal)
        away = p - at
        far = np.linalg.norm(away)
        if far > 0.004 and away @ normal > 0:
            normal = unit(normal * 0.4 + away / far)
        return at, normal, far if away @ normal > 0 else -far

    def comb(self, root, way, long, lift, steps=9, cling=1.0):
        """Lays one lock from its root. way gives a direction for a spot and how far
        along the lock it is. lift says how high above the skin it runs there."""
        p = np.array(root)
        at, n, _ = self.below(p)
        line, normals = [at - n * 0.0010], [n]
        before = None
        for i in range(1, steps + 1):
            t = i / steps
            d = way(p, n, t)
            if d is None:
                break
            d = unit(d - n * (d @ n) * cling)
            if before is not None:
                d = unit(d * 0.6 + before * 0.4)
            before = d
            p = p + d * long / steps
            at, n, far = self.below(p)
            want = lift(t) if callable(lift) else lift
            if far < want:
                p = at + n * want
            elif cling > 0.5 and far > want and p[1] > -0.07:
                p = p + (at + n * want - p) * 0.6
            line.append(p.copy())
            normals.append(n)
        return np.array(line), np.array(normals)

    # start says how far down the picture it begins, for hair that is shorter than a lock.
    def ribbon(self, line, normals, wide, column, layer=1.0, roll=0.0, tip=0.35, bulge=0.55, start=0.0):
        if len(line) < 3:
            return
        way = unit(np.gradient(line, axis=0))
        side = unit(np.cross(way, normals))
        t = np.linspace(0, 1, len(line))[:, None]
        side = unit(side * np.cos(roll) + normals * np.sin(roll))
        half = wide / 2 * (1 - (1 - tip) * smooth(0.45, 1.0, t)) * smooth(-0.25, 0.12, t)
        self.ribbons.append((line, way, side, normals, half, column, layer, self.luck.random(), bulge, start))

    def write(self, name, far=3):
        """All of it for close by, and one lock in three, broader, for farther off."""
        out = {}
        for what, every, broad, skip in (("near", 1, 1.0, 1), ("far", far, far * 0.77, 2)):
            points, normals, uvs, colors, tangents, index = [], [], [], [], [], []
            count = 0
            for line, way, side, up, half, column, layer, luck, bulge, start in self.ribbons[::every]:
                rows = np.unique(np.append(np.arange(0, len(line), skip), len(line) - 1))
                for r in rows:
                    t = r / (len(line) - 1)
                    for s in (-1, 1):
                        points.append(line[r] + side[r] * half[r] * s * broad)
                        normals.append(unit(up[r] + side[r] * s * bulge))
                        uvs.append([(column + 0.5 + s * 0.48) / COLUMNS, start + (1 - start) * t])
                        colors.append([layer, luck, t, 1])
                        tangents.append([*way[r], 1.0])
                for k in range(len(rows) - 1):
                    a = count + k * 2
                    index += [a, a + 1, a + 2, a + 1, a + 3, a + 2]
                count += len(rows) * 2
            flat = lambda v, d: np.round(np.array(v), d).ravel().tolist()
            out[what] = {"index": index, "points": flat(points, 5), "normals": flat(normals, 3), "uv": flat(uvs, 4), "color": flat(colors, 3), "tangents": flat(tangents, 3)}
            print(name, what, len(self.ribbons[::every]), "locks", len(index) // 3, "triangles", flush=True)
        (SCRATCH / f"{name}.locks").write_text(json.dumps(out))


def edge(head, high=0.0, soft=0.007):
    """Hair thins out toward the hairline, which is never a clean line."""
    return lambda p: smooth(-0.001, soft, scalp(p, high) + head.luck.normal(0, 0.0022, len(p)))


def rows_of(head, count, inside, part=None, high=0.0):
    """Roots for a head of hair, with more of them where bare skin would show: along
    the hairline in front, and beside a parting."""
    found = [head.roots(count, inside)]
    found.append(head.roots(count // 7, lambda p: (np.abs(scalp(p, high) - 0.004) < 0.0045) * (p[:, 1] > 0.02)))
    if part is not None:
        beside = lambda p: (np.abs(np.abs(p[:, 0] - part) - 0.0028) < 0.0022) * (scalp(p, high) > 0.001) * (p[:, 2] < 0.045) * (p[:, 1] > 0.05)
        close = head.roots(count // 5, beside)
        # They start from just across the parting, so that it is no more than a line.
        close[:, 0] -= np.sign(close[:, 0] - part) * 0.0030
        found.append(close)
    return np.concatenate(found)


def parted(head, part=-0.030, high=0.0, top=1.0, count=900):
    """Combed to both sides from a parting, over the tops of the ears."""
    luck = head.luck
    thin = edge(head, high)
    for p in sorted(rows_of(head, count, lambda p: thin(p) * np.where(p[:, 1] > 0.07, top, 1.0), part, high), key=lambda p: p[1]):
        s = 1.0 if p[0] > part else -1.0
        if abs(p[0] - part) < 0.0030 and p[1] > 0.05:
            s = luck.choice((-1.0, 1.0))
        crown = smooth(0.045, 0.085, p[1])
        front = smooth(0.0, -0.05, p[2])
        stray = luck.normal(0, 0.16, 3)

        def way(q, n, t, s=s, crown=crown, front=front, stray=stray):
            over = smooth(0.035, 0.075, abs(q[0]))
            sweep = np.array([s * 1.0, 0.0, 0.25 + 0.35 * front])
            down = np.array([0.0, -1.0, 0.42 + 0.5 * smooth(0.02, -0.04, q[2])])
            # The parting ends at the crown. Behind it the hair hangs straight down.
            over = max(over, smooth(0.030, 0.060, q[2]))
            return sweep * (1 - over) + down * over + stray * (0.5 + t)

        long = (0.052 + 0.045 * crown + 0.012 * front) * luck.uniform(0.85, 1.12)
        if p[1] < 0.0:
            long *= 0.55
        layer = luck.random()
        high_up = (0.0035 + 0.0125 * crown + 0.006 * front * crown) * (0.35 + 0.75 * layer)
        line, normals = head.comb(p, way, long, lambda t: high_up * np.sin(np.pi * min(0.15 + 0.78 * t, 1)), 9)
        head.ribbon(line, normals, luck.uniform(0.010, 0.015), luck.choice(DENSE if layer < 0.7 else LOOSE), 0.35 + 0.65 * layer, luck.normal(0, 0.22))


def back(head, high=0.0, count=900):
    """Combed straight back, down to the collar."""
    luck = head.luck
    for p in sorted(rows_of(head, count, edge(head, high), None, high), key=lambda p: -p[2]):
        crown, stray = smooth(0.03, 0.08, p[1]), luck.normal(0, 0.13, 3)

        def way(q, n, t, stray=stray):
            fall = smooth(0.02, 0.085, q[2])
            return np.array([np.sign(q[0]) * 0.22, -0.30 - 1.1 * fall, 1.0 - 0.8 * fall]) + stray * (0.5 + t)

        long = (0.070 + 0.045 * crown) * luck.uniform(0.85, 1.15) * (0.62 if p[1] < -0.02 else 1.0)
        layer = luck.random()
        high_up = (0.004 + 0.012 * crown) * (0.35 + 0.75 * layer)
        line, normals = head.comb(p, way, long, lambda t: high_up * np.sin(np.pi * min(0.18 + 0.76 * t, 1)), 9)
        head.ribbon(line, normals, luck.uniform(0.010, 0.015), luck.choice(DENSE if layer < 0.7 else LOOSE), 0.35 + 0.65 * layer, luck.normal(0, 0.22))


def tousled(head, count=850):
    """A boy's hair, that nobody has combed."""
    luck = head.luck
    crown = np.array([0.012, 0.115, 0.045])
    for p in sorted(rows_of(head, count, edge(head)), key=lambda p: p[1]):
        stray = luck.normal(0, 0.38, 3)

        def way(q, n, t, stray=stray):
            out = unit(q - crown)
            return out + np.array([0.35, -0.35, 0]) + stray

        layer = luck.random()
        high_up = 0.004 + 0.013 * layer * smooth(-0.02, 0.05, p[1])
        line, normals = head.comb(p, way, luck.uniform(0.038, 0.060) * (0.65 if p[1] < 0 else 1), lambda t: high_up * (0.4 + 0.8 * t), 7, 0.85)
        head.ribbon(line, normals, luck.uniform(0.009, 0.014), luck.choice(DENSE if layer < 0.6 else LOOSE), 0.35 + 0.65 * layer, luck.normal(0, 0.35), 0.2, start=0.4)


def drawn(head, ends, sag=1.0, count=980):
    """Parted in the middle and smoothed over the ears, as women wore it, to where it
    is gathered. ends gives that place for each side."""
    luck = head.luck
    for p in sorted(rows_of(head, count, edge(head, 0.0, 0.004), 0.0), key=lambda p: p[2]):
        s = 1.0 if p[0] > 0 else -1.0
        if abs(p[0]) < 0.0030 and p[1] > 0.05:
            s = luck.choice((-1.0, 1.0))
        end = ends(s)
        front = smooth(0.03, -0.03, p[2])
        ear = np.array([s * 0.080, 0.004 - 0.016 * sag, 0.004])
        stray = luck.normal(0, 0.05, 3)

        def way(q, n, t, s=s, end=end, front=front, stray=stray, ear=ear):
            left = end - q
            if np.linalg.norm(left) < 0.012:
                return None
            passed = smooth(-0.030, 0.012, q[2])
            first = unit(np.array([s * 0.9, -0.75 * smooth(0.02, 0.06, abs(q[0])), 0.18])) * 0.5 + unit(ear - q) * 0.7
            return first * front * (1 - passed) + unit(left) * (1 - front * (1 - passed)) + stray

        long = 0.07 + 0.95 * np.linalg.norm(end - p) + 0.075 * front
        layer = luck.random()
        high_up = 0.0025 + 0.0060 * layer
        puff = 0.005 * front
        line, normals = head.comb(p, way, long, lambda t: high_up + puff * np.sin(np.pi * t), 15)
        head.ribbon(line, normals, luck.uniform(0.011, 0.016), luck.choice(DENSE if layer < 0.8 else LOOSE), 0.45 + 0.55 * layer, luck.normal(0, 0.12), 0.7)
    # A few that got away.
    for p in head.roots(26, lambda p: (np.abs(scalp(p)) < 0.006) * (p[:, 1] < 0.075)):
        stray = luck.normal(0, 0.5, 3)
        line, normals = head.comb(p, lambda q, n, t: np.array([0, -0.8, 0.5]) + stray, luck.uniform(0.02, 0.045), lambda t: 0.003 + 0.007 * t, 6, 0.6)
        head.ribbon(line, normals, 0.006, WISPY[0], 1.0, 0, 0.2)


def bun(head):
    """The knot at the back, wound around itself."""
    luck = head.luck
    drawn(head, lambda s: BUN)
    middle = BUN + [0, -0.002, 0.012]
    size = np.array([0.037, 0.034, 0.024])
    for i in range(130):
        around = luck.uniform(0, 2 * np.pi)
        ring = np.sqrt(luck.uniform(0.02, 1.0))
        layer = luck.random()
        line, normals = [], []
        for k in range(10):
            a = around + k * 0.24
            r = ring * (1 - 0.03 * k)
            up = np.sqrt(max(1 - r * r, 0.0))
            n = np.array([np.cos(a) * r, np.sin(a) * r, up])
            groove = 1 - 0.10 * np.cos(ring * 2 * np.pi * 2 + a) ** 2
            line.append(middle + n * size * (0.90 + 0.13 * layer) * groove)
            normals.append(unit(n / size))
        head.ribbon(np.array(line), np.array(normals), luck.uniform(0.010, 0.014), luck.choice(DENSE), 0.4 + 0.6 * layer, luck.normal(0, 0.15), 0.8)


def braids(head):
    luck = head.luck
    end = lambda s: np.array([s * 0.060, -0.052, 0.050])
    drawn(head, end, 0.4)
    for s in (-1, 1):
        rows = 60
        t = np.linspace(0, 1, rows)
        middle = np.stack([s * (0.062 + 0.014 * t), -0.050 - 0.185 * t, 0.050 + 0.050 * smooth(0, 0.5, t)], 1)
        for strand in range(3):
            a = t * 2 * np.pi * 4.2 + strand * 2 * np.pi / 3
            thin = 1 - 0.35 * t
            core = middle + np.stack([np.sin(a) * 0.0088 * thin, 0 * t, np.sin(2 * a) * 0.0048 * thin], 1)
            for k in range(12):
                b = 2 * np.pi * k / 12
                out = np.stack([np.full(rows, np.cos(b)), 0 * t, np.full(rows, np.sin(b))], 1)
                for part in range(5):
                    piece = slice(part * 12, min(part * 12 + 13, rows))
                    head.ribbon((core + out * 0.0072 * thin[:, None])[piece], out[piece], 0.0064, luck.choice(DENSE), luck.uniform(0.6, 1), 0, 1.0)
        tail = middle[-1]
        for k in range(26):
            d = np.array([luck.normal(0, 0.22), -1, luck.normal(0, 0.22)])
            q = np.linspace(0, luck.uniform(0.025, 0.04), 5)[:, None]
            head.ribbon(tail + [luck.normal(0, 0.003), 0.004, luck.normal(0, 0.003)] + d * q, np.tile(unit(np.array([d[0], 0.1, d[2]])), (5, 1)), 0.008, luck.choice(LOOSE), 0.9, 0, 0.3)


def curls(head, inside, count, long, wide=0.0145):
    """Short, tight hair, standing every way."""
    luck = head.luck
    for p in head.roots(count, inside):
        at, n, _ = head.below(p)
        layer = luck.random()
        d = unit(n + luck.normal(0, 0.42, 3))
        size = long(p) * (0.6 + 0.55 * layer)
        q = np.linspace(-0.12, 1, 4)[:, None]
        line = at + d * size * q
        head.ribbon(line, np.tile(unit(n + 0.25 * unit(np.cross(d, luck.normal(size=3)))), (4, 1)), wide * luck.uniform(0.8, 1.2), luck.choice(CURLY), 0.25 + 0.75 * layer, luck.uniform(0, np.pi), 1.0, 0.3, 0.66)


def beard(head, curly):
    luck = head.luck
    inside = lambda p: smooth(-0.001, 0.007, whiskers(p) + luck.normal(0, 0.0016, len(p)))
    size = lambda p: 0.012 + 0.026 * smooth(-0.075, -0.115, p[1]) * smooth(0.0, -0.06, p[2]) + 0.006 * smooth(-0.04, -0.09, p[1])
    if curly:
        curls(head, inside, 900, lambda p: size(p) * 0.75, 0.011)
        return
    lip_only = lambda p: inside(p) * (p[:, 1] > -0.0610) * (np.abs(p[:, 0]) < 0.030) * (p[:, 2] < -0.06)
    for p in sorted(np.concatenate([head.roots(1250, inside), head.roots(260, lip_only)]), key=lambda p: p[1]):
        lip = p[1] > -0.0610 and abs(p[0]) < 0.030 and p[2] < -0.06
        stray = luck.normal(0, 0.22, 3)
        layer = luck.random()
        if lip:
            d = np.array([np.sign(p[0]) * 0.95, -0.55 - 6 * abs(p[0]), 0.10])
            long = luck.uniform(0.013, 0.022)
        else:
            d = np.array([-p[0] * 2.5, -1.0, -0.12])
            long = size(p) * luck.uniform(0.8, 1.35)
        line, normals = head.comb(p, lambda q, n, t: d + stray + n * (0.55 if not lip else 0.15), long, lambda t: (0.0015 + 0.006 * layer) * (0.3 + t), 5, 0.35)
        head.ribbon(line, normals, luck.uniform(0.006, 0.0095), luck.choice(DENSE if layer < 0.7 else LOOSE), 0.5 + 0.5 * layer, luck.normal(0, 0.3), 0.45, 0.55)


def brows(head, name):
    """Hairs over the thin eyebrows that make_people.py laid on the skin."""
    luck = head.luck
    man = name.startswith("man")
    parts = json.loads((SCRATCH / f"{name}.json").read_text())["parts"]
    p = np.array(parts[2]["shapes"][0][0]).reshape(-1, 3)
    f = np.array(parts[2]["index"]).reshape(-1, 3)
    for s in (-1, 1):
        side = p[p[:, 0] * s > 0]
        inner, outer = np.abs(side[:, 0]).min(), np.abs(side[:, 0]).max()
        for _ in range(95 if man else 40):
            t = luck.uniform(0.10, 0.90) ** 0.9
            x = s * (inner + (outer - inner) * t)
            near = side[np.abs(side[:, 0] - x) < 0.004]
            low, high = near[:, 1].min(), near[:, 1].max()
            # The hairs of the picture run along the middle of the card.
            half = (high - low) * (0.17 if man else 0.10) * (1 - 0.65 * t)
            y = (low + high) / 2 + luck.uniform(-half, half)
            root = np.array([x, y, near[:, 2].min()])
            d = np.array([s, 0.75 * (1 - t) - 0.38 * t + luck.normal(0, 0.12), 0.0])
            line, normals = head.comb(root, lambda q, n, k: d, luck.uniform(0.0075, 0.0115) * (1 if man else 0.8), lambda k: 0.0006 + 0.0010 * k, 3)
            head.ribbon(line, normals, 0.0042 if man else 0.0030, luck.choice(LOOSE), 0.55, luck.normal(0, 0.2), 0.5, 0.2, 0.7)


STYLES = {
    "man1": (parted, {}), "man2": (parted, {"part": 0.030}), "man3": (back, {}),
    "man4": (parted, {"part": -0.040, "top": 0.62, "count": 760}), "man5": None, "man6": None,
    "woman1": (bun, {}), "woman2": (bun, {}), "woman3": (bun, {}), "woman4": (bun, {}), "boy": (tousled, {}), "girl": (braids, {}),
}


def picture():
    """Eight locks side by side, with the roots at the top. Red is how light a hair is,
    green tells hairs apart, and blue is how deep in the lock it lies."""
    luck = np.random.default_rng(49)
    wide, tall, more = 128, 1024, 3
    sheet = Image.new("RGBA", (wide * COLUMNS, tall))
    for column in range(COLUMNS):
        lock = Image.new("RGBA", (wide * more, tall * more), (120, 120, 110, 0))
        draw = ImageDraw.Draw(lock)
        curly = column in CURLY
        count = 150 if column in DENSE else (70 if column in LOOSE else (16 if column in WISPY else 95))
        for i in range(count):
            deep = i / count
            x0 = luck.normal(0.5, 0.19 if not curly else 0.17)
            x1 = 0.5 + (x0 - 0.5) * luck.uniform(0.55, 1.15) + luck.normal(0, 0.05)
            end = luck.uniform(0.72, 1.0) if column in DENSE else luck.uniform(0.55, 1.0)
            t = np.linspace(0, end, 60 if not curly else 220)
            wave = luck.uniform(0.004, 0.022) * np.sin(t * luck.uniform(3, 8) + luck.uniform(0, 6))
            x = x0 + (x1 - x0) * t + wave
            y = t.copy()
            if curly:
                turn = t * luck.uniform(30, 46) + luck.uniform(0, 6)
                x = 0.5 + (x0 - 0.5) * (0.6 + 0.6 * t) + 0.105 * np.sin(turn)
                y = np.clip(t + 0.020 * np.cos(turn), 0, 1)
            x = np.clip(x, 0.03, 0.97)
            light = int(np.clip((0.35 + 0.55 * deep) * luck.uniform(0.75, 1.25), 0.1, 1) * 255)
            color = (light, int(luck.uniform(0, 255)), int(90 + 165 * deep), 255)
            thick = luck.uniform(1.4, 3.0) * more / 1.6 * (1.25 if curly else 1.0)
            path = list(zip(x * wide * more, y * tall * more))
            cut = int(len(path) * 0.8)
            draw.line(path[:cut + 1], fill=color, width=max(int(round(thick)), 1))
            draw.line(path[cut:], fill=color, width=max(int(round(thick * 0.6)), 1))
        # Shrunk with its color spread under the gaps, so that no pale rim shows.
        small = np.asarray(lock).astype(np.float32)
        a = small[..., 3:] / 255
        pack = lambda v: v.reshape(tall, more, wide, more, -1).mean((1, 3))
        total, color = pack(a), pack(small[..., :3] * a)
        plain = (small[..., :3] * a).sum((0, 1)) / a.sum()
        done = np.where(total > 0.02, color / np.maximum(total, 0.02), plain)
        sheet.paste(Image.fromarray(np.concatenate([done, total * 255], -1).clip(0, 255).astype(np.uint8)), (wide * column, 0))
    sheet.save(ART / "locks.png")


def main():
    picture()
    for name in sys.argv[2:] or STYLES:
        style = STYLES[name]
        head = Head(name, sum(map(ord, name)))
        if style is None:
            curls(head, edge(head, 0.002, 0.004), 2100, lambda p: 0.012 + 0.010 * smooth(-0.02, 0.07, p[1]))
        else:
            options = dict(style[1])
            if style[0] in (parted, back):
                options["high"] = HIGH.get(name, 0.0)
            style[0](head, **options)
        brows(head, name)
        head.write(name + "_hair", 2 if style is None else 3)
        if name.startswith("man"):
            head.ribbons = []
            beard(head, style is None)
            head.write(name + "_beard")


if __name__ == "__main__":
    main()
