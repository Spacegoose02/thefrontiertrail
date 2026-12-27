"""Where hair and beards grow on a head, for tools/make_people.py and make_hair.py.
A head faces along negative z and is measured in meters from between the ears."""
import numpy as np


# Those whose hair has gone back from the forehead, and how far.
HIGH = {"man2": 0.003, "man3": 0.004, "man4": 0.024}


def smooth(low, high, x):
    t = np.clip((x - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def angle(p):
    """From 0 at the nose to half a turn at the back."""
    return np.arctan2(np.abs(p[..., 0]), -(p[..., 2] - 0.006))


def scalp(p, high=0.0):
    """How far inside the hairline a spot lies, in meters. high pushes it back."""
    a, y = angle(p), p[..., 1]
    line = np.interp(a, [0.0, 0.35, 0.62, 0.95, 1.18, 1.36, 1.55, 1.95, 2.25, np.pi], [0.080, 0.081, 0.079, 0.056, 0.030, -0.012, 0.020, 0.004, -0.050, -0.074])
    line = line + high * smooth(1.25, 0.3, a) * (1 + 0.8 * np.exp(-((a - 0.62) / 0.22) ** 2))
    ear = np.hypot((p[..., 2] - 0.010) / 0.024, (y + 0.004) / 0.036)
    inside = y - line
    return np.where((a > 1.05) & (a < 2.3), np.minimum(inside, (ear - 1.0) * 0.024), inside)


def whiskers(p):
    """The same for a beard, with the lips left bare."""
    a, x, y, z = angle(p), p[..., 0], p[..., 1], p[..., 2]
    line = np.interp(a, [0.0, 0.18, 0.45, 0.85, 1.10, 1.35], [-0.047, -0.046, -0.054, -0.040, -0.015, 0.030])
    inside = np.minimum(line - y, y + 0.132)
    inside = np.minimum(inside, (1.50 - a) * 0.07)
    mouth = (np.hypot(x / 0.0265, (y + 0.0665) / 0.0095) - 1.0) * 0.0095
    return np.where(z < -0.02, np.minimum(inside, mouth), inside)
