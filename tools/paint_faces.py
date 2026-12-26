"""Paints the skin of each person for tools/make_people.py: pores, folds, lips, blush
and the shade between, worked out on the shape of that one face.

Every spot of the picture knows where on the head it lies, in meters, so a fold is
drawn from the nose to the mouth and not across a flat picture.
"""
import numpy as np
from PIL import Image
from scipy.interpolate import splev, splprep
from scipy.ndimage import gaussian_filter, map_coordinates

SIZE = 1024
# The face gets most of the picture, and the back of the head what is left.
ACROSS = (np.array([0.0, 0.29, 0.40, 0.60, 0.71, 1.0]), np.array([0.0, 0.10, 0.26, 0.74, 0.90, 1.0]))
DOWN = (np.array([0.0, 0.22, 0.34, 0.86, 1.0]), np.array([0.0, 0.07, 0.17, 0.93, 1.0]))
# A corner nobody uses, for skin without a picture.
PLAIN = (0.985, 0.012)


def _curve(knots):
    from scipy.interpolate import PchipInterpolator
    return PchipInterpolator(*knots), PchipInterpolator(knots[1], knots[0])


ACROSS_TO, ACROSS_FROM = _curve(ACROSS)
DOWN_TO, DOWN_FROM = _curve(DOWN)


def place(uv):
    """From MakeHuman's place on its head patch, turned upright, to ours."""
    return np.stack([ACROSS_TO(np.clip(uv[:, 1], 0, 1)), DOWN_TO(np.clip(uv[:, 0], 0, 1))], 1)


def photo(patch):
    """The photograph, turned upright and stretched the same way."""
    h, w = patch.shape[:2]
    v, u = np.meshgrid((np.arange(SIZE) + 0.5) / SIZE, (np.arange(SIZE) + 0.5) / SIZE, indexing="ij")
    rows, columns = ACROSS_FROM(u) * h - 0.5, DOWN_FROM(v) * w - 0.5
    return np.stack([map_coordinates(patch[..., k], [rows, columns], order=3, mode="nearest") for k in range(3)], -1)


def smooth(low, high, x):
    t = np.clip((x - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def far(x, y, line):
    """How far each spot is from a line, and how far along it, from 0 to 1."""
    line = np.array(line, float)
    best, along = np.full(x.shape, 9.0), np.zeros(x.shape)
    count = len(line) - 1
    for i in range(count):
        a, b = line[i], line[i + 1]
        way = b - a
        t = np.clip(((x - a[0]) * way[0] + (y - a[1]) * way[1]) / (way @ way + 1e-12), 0, 1)
        d = np.hypot(x - a[0] - t * way[0], y - a[1] - t * way[1])
        near = d < best
        best[near], along[near] = d[near], ((i + t) / count)[near]
    return best, along


def groove(x, y, line, wide, ends=0.25):
    """A crease, deepest in the middle, with the skin a little raised beside it."""
    line = np.array(line, float)
    if len(line) > 2:
        turn, _ = splprep(line.T, s=0, k=min(3, len(line) - 1))
        line = np.array(splev(np.linspace(0, 1, 22), turn)).T
    d, t = far(x, y, line)
    # No crease is as wide all along.
    wide = wide * (0.75 + 0.5 * np.sin(np.pi * t) + 0.12 * np.sin(t * 23))
    fade = smooth(0, ends, t) * smooth(1, 1 - ends, t)
    return (-np.exp(-(d / wide) ** 2) + 0.35 * np.exp(-((d - wide * 2.2) / (wide * 1.3)) ** 2)) * fade


def cells(luck, count, size=SIZE):
    """Small dents spread evenly at random, such as pores."""
    dots = np.zeros((size, size), np.float32)
    at = luck.integers(0, size, (count, 2))
    dots[at[:, 0], at[:, 1]] = luck.uniform(0.4, 1.0, count)
    return dots


def grain(luck, sigma):
    noise = gaussian_filter(luck.normal(size=(SIZE, SIZE)).astype(np.float32), sigma, mode="wrap")
    return noise / noise.std()


def paint(at, shade, mask, patch, marks, sex, age, dark, seed):
    """at is where each spot lies, shade how much sky it sees, and marks are the eyes,
    lips and nose. Gives the color, and the relief with the shade as its blue."""
    luck = np.random.default_rng(seed)
    x, y, z = at[..., 0], at[..., 1], at[..., 2]
    front = smooth(0.01, -0.03, z) * mask
    side = np.where(x < 0, -1.0, 1.0)
    ax = np.abs(x)
    eye, wing, mouth, corner, chin, brow = (marks[k] for k in ("eye", "wing", "mouth", "corner", "chin", "brow"))
    # The lips meet where the least light falls.
    middle = SIZE // 2
    row = np.where((y[:, middle] < wing[1] - 0.010) & (y[:, middle] > chin[1] + 0.004) & mask[:, middle], shade[:, middle], 9)
    at_lips = int(row.argmin())
    mouth, corner = mouth.copy(), corner.copy()
    mouth[1] = y[at_lips, middle]
    dark_row = np.nonzero(shade[at_lips] < 0.45)[0]
    dark_row = dark_row[np.abs(dark_row - middle) < 170]
    if len(dark_row) > 20:
        corner[0] = np.abs(x[at_lips, dark_row]).max() + 0.001
    corner[1] = mouth[1] - 0.001
    old = float(np.clip(age, 0, 1))
    child = age < 0

    # How many meters one step on the picture is.
    good = gaussian_filter(mask.astype(np.float32), 2) > 0.98
    step = lambda axis: np.clip(np.linalg.norm(np.gradient(at, axis=axis), axis=-1), 4e-5, 2e-3)
    wide, tall = gaussian_filter(step(1), 3), gaussian_filter(step(0), 3)

    # --- The relief, in meters.
    deep = np.zeros((SIZE, SIZE), np.float32)
    lines = np.zeros_like(deep)
    if not child:
        for i in range(4):
            # The brow, furrowed by looking into the sun.
            up = brow[1] + 0.017 + i * 0.0095
            bend = luck.uniform(-0.002, 0.002, 7)
            row = [(-0.042 + k * 0.014, up + bend[k] + 0.003 * np.cos((k - 3) * 0.9)) for k in range(7)]
            lines += groove(x, y, row, 0.0013, 0.3) * (0.10 + 0.95 * old) * luck.uniform(0.6, 1.1) * (0.5 if sex == "female" else 0.8)
        for s in (-1, 1):
            own = x * s > -0.004
            lines += own * groove(x, y, [(s * 0.0065, brow[1] - 0.006), (s * 0.0055, brow[1] + 0.004), (s * 0.0075, brow[1] + 0.014)], 0.0014) * (0.15 + 0.8 * old)
            out = eye[0] + 0.0165
            for k in range(4):
                # Crow's feet.
                turn = np.radians(26 - k * 21)
                a = (s * (out + 0.001), eye[1] - 0.001 + 0.0022 * (1.5 - k))
                b = (s * (out + 0.017 * np.cos(turn)), a[1] + 0.017 * np.sin(turn))
                lines += groove(x, y, [a, ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2 - 0.0008), b], 0.0010, 0.35) * (0.06 + 0.95 * old)
            # Under the eye.
            pouch = [(s * (eye[0] - 0.015), eye[1] - 0.0085), (s * (eye[0] - 0.006), eye[1] - 0.0145), (s * (eye[0] + 0.006), eye[1] - 0.0155), (s * (eye[0] + 0.015), eye[1] - 0.0110)]
            lines += groove(x, y, pouch, 0.0019, 0.35) * (0.22 + 0.75 * old)
            # From the nose to beside the mouth.
            fold = [(s * (wing[0] + 0.004), wing[1] + 0.006), (s * (wing[0] + 0.0105), wing[1] - 0.004), (s * (corner[0] + 0.0085), corner[1] + 0.010), (s * (corner[0] + 0.0105), corner[1] - 0.003), (s * (corner[0] + 0.008), corner[1] - 0.012)]
            lines += groove(x, y, fold, 0.0024, 0.30) * (0.32 + 0.95 * old)
            lines += groove(x, y, [(s * (corner[0] + 0.001), corner[1] + 0.001), (s * (corner[0] + 0.005), corner[1] - 0.005), (s * (corner[0] + 0.004), corner[1] - 0.012)], 0.0015, 0.3) * (0.15 + 0.7 * old)
        lines += groove(x, y, [(-0.012, (mouth[1] + chin[1]) / 2 + 0.004), (0, (mouth[1] + chin[1]) / 2 + 0.006), (0.012, (mouth[1] + chin[1]) / 2 + 0.004)], 0.0026, 0.3) * 0.35
    # The groove under the nose.
    lines += groove(x, y, [(0, wing[1] - 0.004), (0, mouth[1] + 0.0085)], 0.0022, 0.2) * 0.35
    for i in range(3 if not child else 0):
        up = chin[1] - 0.030 - i * 0.014
        lines += groove(x, y, [(-0.05, up + 0.012), (-0.02, up), (0.02, up), (0.05, up + 0.012)], 0.0015) * (0.12 + 0.5 * old)
    deep += lines * front * 0.00075

    lips = np.exp(-(np.maximum(np.hypot(x / (corner[0] + 0.001), (y - mouth[1]) / 0.0088) - 0.62, 0) / 0.24) ** 2) * front
    red = patch[..., 0] - patch[..., 1]
    around_mouth = (np.hypot(x / (corner[0] + 0.006), (y - mouth[1]) / 0.014) < 1.0) * front
    if around_mouth.sum() > 50:
        # The photograph knows best where its lips end.
        low, high = np.percentile(red[around_mouth > 0.5], [30, 90])
        lips = np.clip(gaussian_filter(smooth(low, low + 0.7 * (high - low + 1e-6), red) * around_mouth, 2.5) * 1.15, 0, 1)
    crease = np.sin(x * 2 * np.pi / 0.00135 + 2.2 * grain(luck, 9)) * (0.6 + 0.4 * grain(luck, 14))
    deep += crease * lips * 0.000050 * (0.6 if child else 1.0)

    # Pores are widest on the nose and the cheeks beside it.
    oily = np.exp(-(ax / 0.030) ** 2 - ((y - wing[1] - 0.006) / 0.030) ** 2)
    pores = gaussian_filter(cells(luck, 52000), 1.05) * 6.0 + gaussian_filter(cells(luck, 90000), 0.7) * 1.6
    rough = grain(luck, 1.3) * 0.5 + grain(luck, 3.0) * 0.8 + grain(luck, 7.0) * 0.9
    much = (0.35 if child else (0.75 if sex == "female" else 1.0) + 0.35 * old)
    deep += (-pores * (0.35 + 1.1 * oily) * 0.000040 + rough * 0.0000105) * much * (1 - lips)
    # Loose, crossing lines in old skin.
    if old > 0.4:
        cross = np.sin((x + y) * 2 * np.pi / 0.0026 + 2.5 * grain(luck, 16)) + np.sin((x - y * 1.3) * 2 * np.pi / 0.0031 + 2.5 * grain(luck, 19))
        deep += cross * 0.000017 * (old - 0.3) * front * (1 - lips)

    slope_x = -np.gradient(deep, axis=1) / wide
    slope_y = np.gradient(deep, axis=0) / tall
    size = np.sqrt(1 + slope_x ** 2 + slope_y ** 2)
    slope = np.stack([slope_x / size, slope_y / size], -1) * good[..., None]

    # --- The color.
    base = patch.copy()
    scalp = smooth(0.0, 1.0, marks["scalp"](at))
    cheek = np.median(patch[(np.abs(ax - 0.035) < 0.012) & (np.abs(y - wing[1]) < 0.012) & (z < 0) & mask], 0)
    # The photograph shows a shaved head. The hair is ours, so its stubble goes.
    base = base * (1 - scalp[..., None]) + cheek * np.array([0.97, 0.94, 0.92]) * scalp[..., None]
    # Bring the photographs, which are lit alike all over, back to skin seen outdoors.
    grey = base.mean(-1, keepdims=True)
    base = grey + (base - grey) * (1.10 if dark else 1.12)
    base *= np.array([1.0, 0.955, 0.915]) if not dark else np.array([1.0, 0.97, 0.94])
    # The lids slide out from folds that are dark while the eye is open. The photograph
    # has lashes and an eye there, and those are made of their own.
    lids = np.exp(-(np.hypot((ax - eye[0]) / 1.35, y - eye[1]) / 0.0125) ** 6) * front
    base = base * (1 - lids[..., None]) + cheek * np.array([0.93, 0.82, 0.79]) * lids[..., None]
    shade = np.maximum(shade, 0.80 * lids)
    blood = np.zeros_like(x)
    blood += 0.75 * np.exp(-((ax - 0.036) / 0.016) ** 2 - ((y - wing[1] - 0.010) / 0.015) ** 2) * front
    blood += 0.80 * np.exp(-(ax / 0.012) ** 2 - ((y - wing[1] - 0.004) / 0.011) ** 2) * front
    blood += 0.35 * np.exp(-(ax / 0.016) ** 2 - ((y - chin[1] - 0.008) / 0.010) ** 2) * front
    blood += 0.35 * smooth(0.066, 0.074, ax) * smooth(-0.05, -0.02, y) * smooth(0.05, 0.03, y)
    blood += 0.40 * np.exp(-((np.hypot((ax - eye[0]) / 1.35, y - eye[1]) - 0.0125) / 0.004) ** 2) * front
    blood *= (0.8 + 0.14 * grain(luck, 16) + 0.06 * grain(luck, 5)) * (1.35 if child else (1.0 + 0.25 * old))
    much = 0.5 if dark else 1.0
    base *= 1 - np.clip(blood, 0, 1.3)[..., None] * np.array([0.015, 0.165, 0.150]) * much
    hollow = np.exp(-(np.hypot((ax - eye[0] + 0.003) / 1.25, y - eye[1] + 0.004) / 0.0150) ** 4) * front
    base *= 1 - hollow[..., None] * np.array([0.10, 0.145, 0.105]) * (0.55 + 0.6 * old) * (0.5 if child else 1.0)
    lip = np.array([0.735, 0.470, 0.445]) if sex == "female" or child else np.array([0.690, 0.475, 0.440])
    lip_color = cheek * lip * (np.array([0.95, 1.05, 1.08]) if dark else 1.0)
    base = base * (1 - 0.62 * lips[..., None]) + (lip_color * (1 + 0.055 * crease[..., None])) * 0.62 * lips[..., None]
    if not child and not dark:
        # Freckles and marks of the sun.
        spots = gaussian_filter(cells(luck, 1500), 1.6) * 16
        spots += gaussian_filter(cells(luck, int(40 + 260 * old)), 3.2) * 34 * (0.4 + old)
        base *= 1 - np.clip(spots, 0, 1)[..., None] * np.array([0.10, 0.17, 0.21]) * (front * (0.35 + 0.65 * oily) + 0.2)[..., None] * mask[..., None]
    base *= 1 + (0.020 * grain(luck, 2.0) + 0.010 * grain(luck, 9))[..., None] * np.array([0.7, 1.0, 1.1])
    # Dirt and shadow lie in the creases.
    pit = np.clip(-(deep - gaussian_filter(deep, 5)) / 0.00022, 0, 1)
    base *= 1 - pit[..., None] * np.array([0.09, 0.13, 0.13])
    plain = cheek * np.array([0.98, 0.93, 0.90])
    # Inside the lips it is dark.
    inside = (np.hypot(x / (corner[0] + 0.004), (y - mouth[1]) / 0.014) < 1.0) & ~(mask > 0.5) & (front > 0.5)
    base = np.where(mask[..., None], base, np.where(inside[..., None], lip_color * 0.42, plain))
    corner_of = slice(0, 40), slice(SIZE - 60, SIZE)
    base[corner_of], slope[corner_of], shade = plain, 0, shade.copy()
    shade[corner_of] = 1
    shape = np.concatenate([slope * 0.5 / 0.9 + 0.5, shade[..., None]], -1)
    return np.clip(base, 0, 255).astype(np.uint8), (np.clip(shape, 0, 1) * 255 + 0.5).astype(np.uint8), lips, tuple(int(v) for v in np.clip(plain, 0, 255))
