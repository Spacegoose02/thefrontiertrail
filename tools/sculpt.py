"""Clay for tools/make_beasts.py: shapes that melt into each other, measured on a
grid of small cells and turned into a skin.

Everything is in the game's own measure: meters, y up, facing along negative z.
Animals are the same on both sides, so only the half with x above zero is worked.
"""
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.spatial import cKDTree
from skimage.measure import marching_cubes


class Clay:
    def __init__(self, wide, low, high, back, front, cell):
        """A block from x=0 to wide, y=low to high and z=front to back."""
        self.cell = cell
        # Moves what is measured at one z to another, to make a body longer or shorter.
        self.move = lambda z: z
        # Turns what follows around a point in the side view: y, z and radians.
        self.bend = (0.0, 0.0, 0.0)
        self.x = np.arange(-2, int(wide / cell) + 1) * cell + cell * 0.5
        self.y = np.arange(low, high, cell)
        self.z = np.arange(front, back, cell)
        self.solid = np.full((len(self.x), len(self.y), len(self.z)), 1.0, np.float32)

    def _placed(self, y, z):
        z = self.move(z)
        at_y, at_z, turn = self.bend
        c, s = np.cos(turn), np.sin(turn)
        return at_y + c * (y - at_y) + s * (z - at_z), at_z - s * (y - at_y) + c * (z - at_z)

    def _part(self, low, high):
        """The cells around a shape, so that small shapes are quick."""
        cut = []
        for axis, a, b in zip((self.x, self.y, self.z), low, high):
            i, j = np.searchsorted(axis, a), np.searchsorted(axis, b)
            cut.append(slice(max(i - 1, 0), min(j + 1, len(axis))))
        return tuple(cut)

    def _join(self, cut, shape, melt, carve=False):
        old = self.solid[cut]
        new = -shape if carve else shape
        side = -1.0 if carve else 1.0
        a, b = old * side, new * side
        h = np.maximum(melt - np.abs(a - b), 0.0) / melt
        self.solid[cut] = side * (np.minimum(a, b) - h * h * melt * 0.25)

    def loft(self, stations, melt=0.03, carve=False, square=2.0):
        """A tube along a curve. Each station is x, y, z, then half its size to the
        side, toward its upper or front side, toward its lower or back side, and how
        much narrower it gets toward the upper side."""
        s = np.array(stations, float)
        s[:, 1], s[:, 2] = self._placed(s[:, 1], s[:, 2])
        along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(s[:, :3], axis=0), axis=1))])
        fine = np.linspace(0, along[-1], max(int(along[-1] / (self.cell * 0.5)), 24))
        f = PchipInterpolator(along, s)(fine)
        size = f[:, 3:6].max() + melt * 2 + self.cell * 2
        cut = self._part(f[:, :3].min(0) - size, f[:, :3].max(0) + size)
        x, y, z = self.x[cut[0]], self.y[cut[1]], self.z[cut[2]]
        spots = np.stack(np.meshgrid(y, z, indexing="ij"), -1).reshape(-1, 2)
        near = cKDTree(f[:, 1:3]).query(spots)[1]
        n = f[near]
        way = np.gradient(f[:, 1:3], axis=0)
        way = (way / np.linalg.norm(way, axis=1, keepdims=True))[near]
        off = spots - n[:, 1:3]
        up = -off[:, 0] * way[:, 1] + off[:, 1] * way[:, 0]
        past = np.abs((off * way).sum(1))
        # From one side to the other without a seam.
        side = 0.5 + 0.5 * np.tanh(up / (0.18 * (n[:, 4] + n[:, 5])))
        thick = n[:, 5] + (n[:, 4] - n[:, 5]) * side
        high = np.clip(up / np.maximum(thick, 1e-4), 0, 1)
        wide = n[:, 3] * (1 - n[:, 6] * high * high * (3 - 2 * high))
        aside = np.abs(x[:, None] - n[None, :, 0]) / np.maximum(wide, 1e-3)
        reach = ((aside ** square + np.abs(up / thick) ** square) ** (2 / square) + (past / np.minimum(wide, thick)) ** 2) ** 0.5
        shape = (reach - 1) * np.minimum(wide, thick)
        self._join(cut, shape.reshape(len(x), len(y), len(z)).astype(np.float32), melt, carve)

    def lump(self, at, size, melt=0.03, carve=False, tilt=0.0):
        """An egg at a spot, leaning by tilt radians in the side view."""
        at, size = np.array(at, float), np.array(size, float)
        at[1], at[2] = self._placed(at[1], at[2])
        tilt += self.bend[2]
        room = size.max() + melt * 2 + self.cell * 2
        cut = self._part(at - room, at + room)
        x = self.x[cut[0]][:, None, None] - at[0]
        y = self.y[cut[1]][None, :, None] - at[1]
        z = self.z[cut[2]][None, None, :] - at[2]
        c, s = np.cos(tilt), np.sin(tilt)
        y, z = c * y - s * z, s * y + c * z
        shape = (np.sqrt((x / size[0]) ** 2 + (y / size[1]) ** 2 + (z / size[2]) ** 2) - 1) * size.min()
        self._join(cut, shape.astype(np.float32), melt, carve)

    def spot(self, x, y, z):
        """Where a place in the plan ended up after the moves and turns above."""
        return np.array([x, *self._placed(y, z)])

    def flat_below(self, y):
        self.solid = np.maximum(self.solid, (y - self.y)[None, :, None].astype(np.float32))

    def skin(self):
        """Points and three-cornered faces of the whole animal, both halves."""
        # The cells left of the middle copy those right of it.
        half = self.solid[2:]
        whole = np.concatenate([half[::-1], half])
        points, faces, _, _ = marching_cubes(whole, 0.0)
        points = points * self.cell
        points[:, 0] -= (len(half) - 0.5) * self.cell
        points[:, 1] += self.y[0]
        points[:, 2] += self.z[0]
        return points, faces
