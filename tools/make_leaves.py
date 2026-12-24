"""Makes the leaf and bark sheets in art/textures from EZ-Tree's pictures.

Run: python3 tools/make_leaves.py <ez-tree package folder>

Leaves are kept as brightness only, since the shader gives them the color of the
season. Red is how light the leaf is and green how much of the dot is twig.
"""
import sys
from pathlib import Path

import cv2
import numpy as np

SOURCE = Path(sys.argv[1]) / "src/lib/assets"
OUT = Path(__file__).resolve().parent.parent / "art" / "textures"

cells = []
for name in ("oak", "ash", "aspen", "pine"):
    cut = cv2.imread(str(SOURCE / "leaves" / f"{name}_color.png"), cv2.IMREAD_UNCHANGED).astype(np.float32) / 255
    cut = cv2.resize(cut, (512, 512), interpolation=cv2.INTER_AREA)
    blue, green, red, cover = [cut[:, :, i] for i in range(4)]
    light = 0.3 * red + 0.59 * green + 0.11 * blue
    solid = cover > 0.5
    # A twig has little color of its own. The rest is leaf.
    vivid = (cut[:, :, :3].max(2) - cut[:, :, :3].min(2)) / np.maximum(cut[:, :, :3].max(2), 0.05)
    twig = np.clip((0.42 - vivid) * 5, 0, 1) * np.clip((0.55 - light) * 6, 0, 1)
    light = np.clip(light / light[solid].mean() * 0.5, 0, 1)
    # Spread the leaf color outward, so edges do not turn dark when small.
    fill, known = light * solid, solid.astype(np.float32)
    for size in (2, 4, 8, 16, 32, 64):
        spread, much = cv2.GaussianBlur(fill, (0, 0), size), cv2.GaussianBlur(known, (0, 0), size)
        fresh = (known < 0.5) & (much > 0.02)
        fill[fresh], known[fresh] = (spread / np.maximum(much, 1e-4))[fresh], 1.0
    fill[known < 0.5] = 0.5
    cells.append(np.dstack([np.zeros_like(fill), twig, fill, cover]))
sheet = np.vstack([np.hstack(cells[:2]), np.hstack(cells[2:])])
cv2.imwrite(str(OUT / "leaves.png"), np.clip(sheet * 255 + 0.5, 0, 255).astype(np.uint8))

# Bark, side by side: oak, ash and poplar, then pine. Each is its own layer.
for part in ("color", "normal"):
    layers = [cv2.resize(cv2.imread(str(SOURCE / "bark" / f"{kind}_{part}_1k.jpg")), (512, 512), interpolation=cv2.INTER_AREA)
              for kind in ("oak", "willow", "pine")]
    cv2.imwrite(str(OUT / f"bark_{part}.jpg"), np.vstack(layers), [cv2.IMWRITE_JPEG_QUALITY, 90])
