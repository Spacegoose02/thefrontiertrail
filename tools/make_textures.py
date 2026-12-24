"""Makes the pictures in art/textures from the free photographs listed in art/CREDITS.md.

Run: python3 tools/make_textures.py <enviropacks asset folder> <ez-tree package folder>

Every layer is scaled so that its average brightness is the same. The shaders
multiply it by the color a thing already has, so one photograph of wood serves
every kind of wood. The "detail" sheet holds the slope of the surface in red and
green, and how rough it is in blue.
"""
import sys
from pathlib import Path

import cv2
import numpy as np

ENVIRO, TREES = Path(sys.argv[1]), Path(sys.argv[2])
OUT = Path(__file__).resolve().parent.parent / "art" / "textures"
SIZE = 1024
MEAN = 0.22  # In linear light. The shaders divide by it again.
luck = np.random.default_rng(1849)
Y, X = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32) / SIZE


def load(path):
    picture = cv2.imread(str(path), cv2.IMREAD_COLOR)[:, :, ::-1]
    return cv2.resize(picture, (SIZE, SIZE), interpolation=cv2.INTER_AREA).astype(np.float32) / 255


def noise(across, down, falloff=1.6):
    """Seamless noise from 0 to 1, with features of about 1/across by 1/down."""
    fy = np.fft.fftfreq(SIZE)[:, None] * SIZE / down
    fx = np.fft.rfftfreq(SIZE)[None, :] * SIZE / across
    reach = np.sqrt(fx**2 + fy**2)
    shape = 1.0 / (1.0 + reach**2) ** falloff
    shape[0, 0] = 0
    field = np.fft.irfft2(np.fft.rfft2(luck.standard_normal((SIZE, SIZE))) * shape, (SIZE, SIZE))
    field = (field - field.mean()) / field.std()
    return np.clip(0.5 + field * 0.22, 0, 1).astype(np.float32)


def blur(field, size):
    return cv2.GaussianBlur(np.pad(field, 64, mode="wrap"), (0, 0), size)[64:-64, 64:-64]


def slope(height, strength):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    long = np.sqrt(dx**2 + dy**2 + 1)
    return np.dstack([0.5 - 0.5 * dx / long, 0.5 - 0.5 * dy / long])


def gray(picture):
    return picture @ np.array([0.30, 0.59, 0.11], np.float32)


def level(color, keep=1.0, contrast=1.0):
    """Evens out the average, keeping some of the color and contrast."""
    if color.ndim == 2:
        color = np.dstack([color] * 3)
    light = np.clip(color, 0.002, 1) ** 2.2
    light = light / light.mean(axis=(0, 1))
    tone = gray(light)[:, :, None]
    light = tone + (light - tone) * keep
    light = np.maximum(light, 0.01) ** contrast
    light = light / gray(light).mean() * MEAN
    return np.clip(light, 0, 1) ** (1 / 2.2)


def surface(color, height, strength, rough, keep=1.0, contrast=1.0, normal=None):
    slopes = slope(height, strength) if normal is None else normal[:, :, :2]
    if np.isscalar(rough):
        rough = np.full((SIZE, SIZE), rough, np.float32)
    return level(color, keep, contrast), np.dstack([slopes, rough])


def photo(name, kind, rough=None, keep=1.0, contrast=1.0, turn=False):
    folder = ENVIRO / kind
    color = load(next(p for p in folder.iterdir() if "diff" in p.name or "Color" in p.name))
    normal = load(next(p for p in folder.iterdir() if "_nor" in p.name.lower()))
    if rough is None:
        rough = gray(load(next(p for p in folder.iterdir() if "rough" in p.name.lower())))
    if turn:
        # A quarter turn, so the slopes trade places too.
        color = np.rot90(color).copy()
        normal = np.rot90(normal).copy()
        normal = np.dstack([1 - normal[:, :, 1], normal[:, :, 0], normal[:, :, 2]])
    return surface(color, None, 0, rough, keep, contrast, normal)


def grain():
    """Weathered wood, running left to right."""
    fine = noise(3, 170, 1.1)
    broad = noise(1.5, 26, 1.4)
    warp = (noise(3, 5) - 0.5) * 0.10
    rings = 0.5 + 0.5 * np.sin((Y + warp) * np.pi * 2 * 14 + broad * 9)
    cracks = np.clip((noise(4, 120, 1.3) - 0.70) * 7, 0, 1)
    height = 0.45 * fine + 0.25 * rings + 0.30 * broad - 0.9 * cracks
    return height, fine, rings, broad, cracks


def wood():
    photo_tone = gray(load(ENVIRO / "Wood027_2K-JPG/Wood027_2K_Color.jpg"))
    photo_tone = photo_tone / photo_tone.mean()
    height, fine, rings, broad, cracks = grain()
    tone = photo_tone * (0.62 + 0.36 * fine + 0.16 * rings + 0.30 * broad) * (1 - 0.72 * cracks)
    color = np.dstack([tone * 1.02, tone, tone * (0.95 + 0.08 * broad)]) * 0.5
    return surface(color, height, 5.0, 0.80 + 0.15 * fine, 1.0, 1.05)


def hewn():
    """A log squared with a broadaxe: grain, axe cuts and long cracks."""
    height, fine, rings, broad, cracks = grain()
    cuts = np.zeros((SIZE, SIZE), np.float32)
    for _ in range(46):
        x, y, lean = luck.random(), luck.random(), luck.uniform(-0.5, 0.5)
        dx = (X - x + 0.5) % 1 - 0.5 + ((Y - y + 0.5) % 1 - 0.5) * lean
        dy = (Y - y + 0.5) % 1 - 0.5
        wide = luck.uniform(0.02, 0.05)
        cuts += np.where((dx > 0) & (dx < wide), 1 - dx / wide, 0) * np.exp(-(dy / 0.09) ** 2)
    cuts = np.clip(cuts, 0, 1)
    tone = (0.55 + 0.42 * fine + 0.22 * rings + 0.42 * broad) * (1 - 0.78 * cracks) * (1 - 0.12 * cuts)
    color = np.dstack([tone * 1.04, tone, tone * (0.92 + 0.14 * broad)]) * 0.45
    return surface(color, height - 0.45 * cuts, 6.0, 0.9)


def cells(rows, uneven, narrow, broad, wander):
    """Rows of blocks of uneven width. Gives each dot its block's luck, and how
    far it is from the block's edge, in parts of the picture."""
    wx = (noise(12, 12) - 0.5) * wander
    wy = (noise(12, 12) - 0.5) * wander
    x, y = (X + wx) % 1, (Y + wy) % 1
    tops = np.cumsum(luck.uniform(1 - uneven, 1 + uneven, rows))
    tops = np.concatenate([[0], tops / tops[-1]])
    ident = np.zeros((SIZE, SIZE), np.float32)
    edge = np.zeros((SIZE, SIZE), np.float32)
    down = np.zeros((SIZE, SIZE), np.float32)
    for r in range(rows):
        wides = []
        while sum(wides) < 1:
            wides.append(luck.uniform(narrow, broad))
        ends = np.cumsum(wides) / sum(wides)
        starts = np.concatenate([[0], ends[:-1]])
        here = (y >= tops[r]) & (y < tops[r + 1])
        shifted = (x + luck.random()) % 1
        for a, b in zip(starts, ends):
            block = here & (shifted >= a) & (shifted < b)
            ident[block] = luck.random()
            near = np.minimum(np.minimum(shifted - a, b - shifted), np.minimum(y - tops[r], tops[r + 1] - y))
            edge[block] = near[block]
            down[block] = ((y - tops[r]) / (tops[r + 1] - tops[r]))[block]
    return ident, edge, down


def brick():
    rows, across = 24, 8
    x = X * across + 0.5 * (np.floor(Y * rows) % 2)
    column, row = np.floor(x) % across, np.floor(Y * rows)
    table = luck.random((rows, across)).astype(np.float32)
    ident = table[row.astype(int), column.astype(int)]
    wander = (noise(40, 40) - 0.5) * 0.0032
    edge = np.minimum(np.minimum(x % 1, 1 - x % 1) / across, np.minimum(Y * rows % 1, 1 - Y * rows % 1) / rows) + wander
    inside = np.clip((edge - 0.0030) / 0.0022, 0, 1)
    grit = noise(150, 150, 0.9)
    stains = noise(3, 3)
    tone = (0.62 + 0.55 * ident) * (0.78 + 0.44 * grit) * (0.78 + 0.44 * stains)
    red = np.dstack([tone, tone * (0.92 + 0.22 * ident), tone * (0.90 + 0.30 * ident)]) * 0.40
    lime = (0.50 + 0.22 * grit)[:, :, None] * np.array([0.92, 1.12, 1.26], np.float32)
    color = lime * (1 - inside[:, :, None]) + red * inside[:, :, None]
    return surface(color, blur(inside, 1.2) * 1.0 + 0.35 * grit + 0.22 * ident * inside, 5.0, 0.92)


def rubble():
    ident, edge, _ = cells(8, 0.35, 0.09, 0.26, 0.012)
    inside = np.clip((edge - 0.004) / 0.010, 0, 1) ** 0.6
    stone = gray(load(ENVIRO / "rock_05_2k_jpg/rock_05_diff_2k.jpg"))
    stone = stone / stone.mean()
    warm = noise(5, 5)
    tone = stone * (0.62 + 0.62 * ident)
    color = np.dstack([tone * (0.96 + 0.12 * warm), tone, tone * (1.06 - 0.18 * warm)]) * 0.45
    clay = (0.40 + 0.2 * noise(90, 90, 1.0))[:, :, None] * np.array([1.05, 1.0, 0.9], np.float32)
    color = clay * (1 - inside[:, :, None]) + color * inside[:, :, None]
    height = blur(inside, 2.0) * 1.5 + 0.5 * stone + 0.35 * ident * inside
    return surface(color * (0.45 + 0.55 * inside[:, :, None]), height, 5.0, 0.93)


def shingles():
    """Split oak shingles. The bottom edge of each row is lower in the picture."""
    ident, edge, down = cells(8, 0.05, 0.05, 0.115, 0.004)
    streak = noise(150, 3, 1.1)
    broad = noise(4, 3)
    gap = np.clip(edge / 0.0028, 0, 1)
    under = np.clip(down / 0.16, 0, 1)
    tone = (0.78 + 0.36 * ident) * (0.60 + 0.80 * streak) * (0.72 + 0.56 * broad) * (0.30 + 0.70 * gap)
    tone *= 0.42 + 0.58 * under
    color = np.dstack([tone * (0.97 + 0.10 * ident), tone, tone * (1.05 - 0.14 * ident)]) * 0.42
    height = down * 1.9 * np.clip(gap, 0.35, 1) + 0.3 * streak + 0.45 * ident
    return surface(color, height, 4.0, 0.9)


def plaster():
    tone = gray(load(ENVIRO / "sandstone_cracks_2k_jpg/sandstone_cracks_diff_2k.jpg"))
    tone = 0.72 + 0.20 * tone / tone.mean() + 0.10 * noise(4, 4) + 0.05 * noise(120, 120, 0.9)
    return surface(tone * 0.6, 0.6 * noise(14, 14) + 0.5 * tone, 3.0, 0.94)


def cloth():
    """Homespun: an uneven plain weave."""
    threads = 128
    sway = (noise(10, 10) - 0.5) * 0.004
    warp = np.abs(np.sin((X + sway) * np.pi * threads))
    weft = np.abs(np.sin((Y + sway) * np.pi * threads))
    over = (np.floor((X + sway) * threads) + np.floor((Y + sway) * threads)) % 2
    weave = np.where(over > 0.5, warp, weft)
    slub = noise(200, 6, 1.0) * 0.5 + noise(6, 200, 1.0) * 0.5
    tone = (0.62 + 0.38 * weave) * (0.72 + 0.56 * slub) * (0.90 + 0.20 * noise(5, 5))
    return surface(tone * 0.5, weave * 0.8 + slub * 0.6, 1.6, 0.96)


def straw():
    height = np.zeros((SIZE, SIZE), np.float32)
    tone = np.full((SIZE, SIZE), 0.20, np.float32)
    for i in range(5200):
        x, y, turn = luck.integers(0, SIZE), luck.integers(0, SIZE), luck.normal(0, 0.55)
        long = luck.integers(50, 170)
        dx, dy = int(np.cos(turn) * long), int(np.sin(turn) * long)
        light = float(luck.uniform(0.35, 0.95) * (0.45 + 0.55 * i / 5200))
        for ox in (0, -SIZE if x + dx > SIZE else 0):
            for oy in (0, -SIZE if y + dy > SIZE else SIZE if y + dy < 0 else 0):
                a, b = (int(x + ox), int(y + oy)), (int(x + ox + dx), int(y + oy + dy))
                thick = int(luck.integers(2, 5))
                cv2.line(tone, a, b, light, thick, cv2.LINE_AA)
                cv2.line(height, a, b, 0.3 + i / 5200, thick, cv2.LINE_AA)
    return surface(tone * 0.7, blur(height, 0.8), 2.0, 0.9)


def bark(which, turn=False):
    folder = TREES / "src/lib/assets/bark"
    color, normal = load(folder / f"{which}_color_1k.jpg"), load(folder / f"{which}_normal_1k.jpg")
    if turn:
        color, normal = np.rot90(color).copy(), np.rot90(normal).copy()
        normal = np.dstack([1 - normal[:, :, 1], normal[:, :, 0], normal[:, :, 2]])
    return surface(color, None, 0, 0.95, 0.4, 0.9, normal)


def grass():
    """Short turf: thousands of thin blades lying every way, with old thatch below."""
    clumps = noise(9, 9)
    own = np.random.default_rng(1850)  # Leaves the luck of the later pictures alone.
    color = np.full((SIZE, SIZE, 3), 0.30, np.float32)
    height = np.zeros((SIZE, SIZE), np.float32)
    count = 42000
    for i in range(count):
        x, y = own.integers(0, SIZE, 2)
        turn, long = own.uniform(0, 2 * np.pi), own.uniform(22, 60)
        dx, dy = int(np.cos(turn) * long), int(np.sin(turn) * long)
        light = own.uniform(0.75, 1.15) * (0.32 + 0.30 * i / count)
        warm = own.uniform(-0.06, 0.06)
        for ox in {0, -SIZE if x + dx >= SIZE else SIZE if x + dx < 0 else 0}:
            for oy in {0, -SIZE if y + dy >= SIZE else SIZE if y + dy < 0 else 0}:
                a, b = (int(x + ox), int(y + oy)), (int(x + ox + dx), int(y + oy + dy))
                thick = 1 if i % 3 else 2
                cv2.line(color, a, b, (light * (1 + warm), light, light * (1 - warm)), thick, cv2.LINE_AA)
                cv2.line(height, a, b, 0.4 + 0.6 * i / count, thick, cv2.LINE_AA)
    color = color * (0.88 + 0.24 * clumps)[:, :, None]
    return surface(color, blur(height, 1.0), 1.6, 0.96, 0.8, 0.9)


def dirt():
    folder = TREES / "src/app/public"
    return surface(load(folder / "dirt_color.jpg"), None, 0, 0.95, 0.6, 0.85, load(folder / "dirt_normal.jpg"))


def litter():
    """Fallen leaves, a few deep, laid from cut-out sprigs."""
    leaves = TREES / "src/lib/assets/leaves"
    sprigs = []
    for name in ("aspen", "oak", "ash"):
        cut = cv2.imread(str(leaves / f"{name}_color.png"), cv2.IMREAD_UNCHANGED).astype(np.float32) / 255
        sprigs.append((gray(cut[:, :, 2::-1]), cut[:, :, 3]))
    color = load(TREES / "src/app/public/dirt_color.jpg") * 0.55
    height = noise(8, 8) * 0.2
    tints = np.array([
        [0.58, 0.33, 0.13], [0.46, 0.25, 0.11], [0.70, 0.46, 0.17], [0.36, 0.20, 0.11], [0.52, 0.22, 0.09], [0.62, 0.42, 0.24],
    ], np.float32)
    count = 520
    for i in range(count):
        tone, cover = sprigs[int(luck.choice(3, p=[0.45, 0.45, 0.10]))]
        big = int(luck.integers(170, 270))
        spin = cv2.getRotationMatrix2D((tone.shape[1] / 2, tone.shape[0] / 2), luck.uniform(0, 360), big / tone.shape[1])
        spin[:, 2] += big / 2 - np.array([tone.shape[1] / 2, tone.shape[0] / 2])
        small = cv2.warpAffine(tone, spin, (big, big), flags=cv2.INTER_AREA)
        mask = np.clip(cv2.warpAffine(cover, spin, (big, big), flags=cv2.INTER_AREA) * 1.6 - 0.5, 0, 1)
        shade = cv2.GaussianBlur(mask, (0, 0), 4)
        x, y = luck.integers(0, SIZE, 2)
        xs, ys = (np.arange(big) + x) % SIZE, (np.arange(big) + y) % SIZE
        at = np.ix_(ys, xs)
        paint = np.clip(small / 0.42, 0.45, 1.7)[:, :, None] * tints[luck.integers(0, 6)] * luck.uniform(0.7, 1.15)
        under = color[at] * (1 - 0.45 * shade)[:, :, None]
        color[at] = under * (1 - mask[:, :, None]) + paint * mask[:, :, None]
        height[at] = height[at] * (1 - mask) + (0.4 + 1.2 * i / count + 0.5 * small) * mask
    return surface(color, blur(height, 0.8), 3.0, 0.88, 0.45, 0.8)


def gravel():
    points = luck.random((1500, 2)).astype(np.float32)
    first = np.full((SIZE, SIZE), 9.0, np.float32)
    second = first.copy()
    ident = np.zeros((SIZE, SIZE), np.float32)
    stretch = luck.uniform(0.75, 1.35, 1500)
    for i, (px, py) in enumerate(points):
        dx = (X - px + 0.5) % 1 - 0.5
        dy = (Y - py + 0.5) % 1 - 0.5
        away = np.sqrt((dx * stretch[i]) ** 2 + (dy / stretch[i]) ** 2)
        closer = away < first
        second = np.where(closer, first, np.minimum(second, away))
        first = np.where(closer, away, first)
        ident[closer] = luck.random()
    mound = np.clip((second - first) / 0.022, 0, 1) ** 0.8
    grit = noise(200, 200, 0.9)
    tone = (0.72 + 0.42 * ident) * (0.80 + 0.40 * grit) * (0.30 + 0.70 * mound)
    warm = (ident * 7.3) % 1
    color = np.dstack([tone * (0.94 + 0.16 * warm), tone, tone * (1.06 - 0.2 * warm)]) * 0.42
    return surface(color, blur(mound, 1.8) * 2.0 + 0.2 * grit, 4.0, 0.85, 0.6)


def smooth():
    """Iron, tin, leather and paint: nearly plain, a little worn."""
    tone = 0.80 + 0.22 * noise(5, 5) + 0.16 * noise(90, 90, 1.0)
    return surface(tone * 0.5, noise(60, 60, 1.0), 1.0, 0.55 + 0.3 * noise(12, 12))


def painted_boards():
    """Lapped weatherboards under old paint."""
    color, detail = photo("", "brown_planks_04_2k_jpg", None, 0.12, 0.62)
    worn = np.clip((noise(5, 60, 1.3) - 0.80) * 5, 0, 1)[:, :, None]
    color = color * (1 - worn * 0.34) * (0.92 + 0.12 * noise(3, 3))[:, :, None]
    return level(color, 1.0), detail


# The order here is the order of MeshKit's surfaces.
BUILDING = [
    wood, hewn, lambda: photo("", "brown_planks_04_2k_jpg", None, 0.6), painted_boards, brick, rubble, shingles,
    lambda: photo("", "WoodFloor041_2K-JPG", None, 0.6, 0.9), plaster, cloth, straw, lambda: bark("oak", True),
    lambda: photo("", "rock_05_2k_jpg", None, 0.6), smooth,
    dirt,
]
# And this is the order in shaders/ground.gdshader.
GROUND = [
    grass, dirt, litter, gravel, lambda: photo("", "mossy_rock_2k_jpg", None, 0.5),
    lambda: photo("", "Snow003_2K-JPG", None, 0.4),
]


def waves():
    """Slopes of small ripples in red and green, and flecks of foam in blue."""
    height = noise(14, 22, 1.5) * 1.2 + noise(40, 60, 1.4) * 0.6 + noise(110, 130, 1.3) * 0.25
    slopes = slope(blur(height, 1.0), 9.0)
    foam = np.clip((noise(26, 26, 1.0) * 0.6 + noise(90, 90, 0.9) * 0.4 - 0.42) * 3.2, 0, 1)
    return np.dstack([slopes, foam])


def clouds():
    """Heaped cloud in red, thin high streaks in green and fine wisps in blue."""
    points = [luck.random((count, 2)).astype(np.float32) for count in (26, 110, 420)]
    heaps = np.zeros((SIZE, SIZE), np.float32)
    for spots, weight in zip(points, (0.55, 0.30, 0.15)):
        near = np.full((SIZE, SIZE), 9.0, np.float32)
        for px, py in spots:
            near = np.minimum(near, ((X - px + 0.5) % 1 - 0.5) ** 2 + ((Y - py + 0.5) % 1 - 0.5) ** 2)
        near = np.sqrt(near) * np.sqrt(len(spots))
        heaps += np.clip(1 - near * 1.15, 0, 1) * weight
    heaped = 0.50 * heaps / heaps.max() + 0.50 * noise(5, 5, 1.15)
    heaped = (heaped - heaped.min()) / (heaped.max() - heaped.min())
    return np.dstack([heaped, noise(3, 14, 1.15), noise(24, 24, 1.05)])


def sheet(name, makers):
    colors, details = zip(*(make() for make in makers))
    for part, layers in (("color", colors), ("detail", details)):
        tall = np.clip(np.vstack(layers) * 255 + 0.5, 0, 255).astype(np.uint8)
        cv2.imwrite(str(OUT / f"{name}_{part}.jpg"), tall[:, :, ::-1], [cv2.IMWRITE_JPEG_QUALITY, 90])
        print(name, part, tall.shape)


OUT.mkdir(parents=True, exist_ok=True)
for name, make in (("water", waves), ("clouds", clouds)):
    cv2.imwrite(str(OUT / f"{name}.png"), np.clip(make() * 255 + 0.5, 0, 255).astype(np.uint8)[:, :, ::-1])
if "sky" not in sys.argv:  # Add "sky" to make only the two above again.
    sheet("surfaces", BUILDING)
    sheet("ground", GROUND)
