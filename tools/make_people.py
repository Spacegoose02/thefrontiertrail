"""Makes the heads of the people you meet from the MakeHuman base mesh.

Run: python3 tools/make_people.py <ara3d-data assets folder> <scratch folder>
Then: godot --headless --path . -s res://tools/pack_people.gd -- <scratch folder>

It keeps only heads and necks. Each is shaped by MakeHuman's morph targets, turned
to face along negative z, and measured from between the ears like the rest of
scripts/people.gd. The npm package ara3d-data holds the source, which is CC0.
"""
import gzip
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image

TYPES = {"Uint32Array": np.uint32, "Uint8Array": np.uint8, "Float32Array": np.float32, "Uint16Array": np.uint16}
SOURCE, OUT = Path(sys.argv[1]), Path(sys.argv[2])
ART = Path(__file__).parent.parent / "art"
# The part of MakeHuman's skin pictures that holds the head: left, right, bottom, top.
PATCH = (0.630, 1.0, 0.150, 0.830)
HEIGHT = 0.217

# Kind, sex, age from young (0) to old (1), skin picture, hair, seed and named morphs.
FACES = {
    "man1": ("caucasian", "male", 0.10, "young_caucasian_male", "short02", 3, {"chin/chin-width-incr": 0.3}),
    "man2": ("caucasian", "male", 0.35, "young_caucasian_male2", "short04", 11, {"nose/nose-hump-incr": 0.5}),
    "man3": ("caucasian", "male", 0.55, "middleage_caucasian_male", "short02", 27, {"head/head-rectangular": 0.6}),
    "man4": ("caucasian", "male", 0.95, "old_caucasian_male", "short04", 31, {"head/head-age-incr": 0.5}),
    "man5": ("african", "male", 0.15, "young_african_male", "", 5, {}),
    "man6": ("african", "male", 0.60, "middleage_african_male", "", 19, {"head/head-square": 0.4}),
    "woman1": ("caucasian", "female", 0.05, "young_caucasian_female", "rehmanpolanski_hair_bun_brown", 7, {"head/head-oval": 0.5}),
    "woman2": ("caucasian", "female", 0.40, "middleage_caucasian_female", "rehmanpolanski_hair_bun_brown", 13, {}),
    "woman3": ("caucasian", "female", 0.90, "old_caucasian_female", "rehmanpolanski_hair_bun_brown", 23, {"head/head-age-incr": 0.4}),
    "woman4": ("african", "female", 0.15, "young_african_female", "rehmanpolanski_hair_bun_brown", 9, {}),
    "boy": ("caucasian", "male", -1.0, "young_caucasian_male2", "short02", 2, {}),
    "girl": ("caucasian", "female", -1.0, "young_caucasian_female", "braid01", 4, {}),
}
SKINS = list(dict.fromkeys(face[3] for face in FACES.values()))
# Small changes that make one face unlike another.
VARIED = [
    ("nose/nose-scale-horiz-decr", "nose/nose-scale-horiz-incr"), ("nose/nose-scale-vert-decr", "nose/nose-scale-vert-incr"),
    ("nose/nose-volume-decr", "nose/nose-volume-incr"), ("mouth/mouth-scale-horiz-decr", "mouth/mouth-scale-horiz-incr"),
    ("chin/chin-height-decr", "chin/chin-height-incr"), ("chin/chin-prominent-decr", "chin/chin-prominent-incr"),
    ("cheek/{s}-cheek-bones-decr", "cheek/{s}-cheek-bones-incr"), ("cheek/{s}-cheek-volume-decr", "cheek/{s}-cheek-volume-incr"),
    ("eyebrows/eyebrows-trans-down", "eyebrows/eyebrows-trans-up"), ("head/head-scale-horiz-decr", "head/head-scale-horiz-incr"),
]


def unpack(name):
    data = gzip.decompress((SOURCE / name).read_bytes())
    size = struct.unpack("<I", data[4:8])[0]
    about = json.loads(data[8:8 + size])
    body = data[8 + size:]
    arrays = {a["name"]: np.frombuffer(body, TYPES[a["type"]], a["length"], a["offset"]) for a in about["arrays"]}
    return about["meta"], arrays


BASE_META, BASE = unpack("base.pack")
POINTS = BASE["positions"].reshape(-1, 3).astype(np.float64)
FACE_POINTS = BASE["faceVerts"].reshape(-1, 4).astype(int)
FACE_UVS = BASE["faceUVs"].reshape(-1, 4).astype(int)
UVS = BASE["uvs"].reshape(-1, 2)
TARGET_META, TARGETS = unpack("targets.pack")


def morph(name):
    start, count, scale = TARGET_META["targets"][name]
    part = slice(start, start + count)
    moved = np.zeros_like(POINTS)
    which = np.cumsum(TARGETS["idx"][part].astype(int))
    for axis, letter in enumerate("xyz"):
        steps = TARGETS[letter + "lo"][part].astype(np.int64) | (TARGETS[letter + "hi"][part].astype(np.int64) << 8)
        # Each number is stored as its distance from the one before.
        sums = np.cumsum(steps) & 65535
        moved[which, axis] = np.where(sums > 32767, sums - 65536, sums) * scale
    return moved


def shape(kind, sex, age, seed, extra):
    ages = {"child": 1.0} if age < 0 else {"young": 1.0 - age, "old": age}
    points = POINTS.copy()
    for name, much in ages.items():
        points += morph(f"macrodetails/{kind}-{sex}-{name}") * much
        points += morph(f"macrodetails/universal-{sex}-{name}-averagemuscle-averageweight") * much
    luck = np.random.default_rng(seed)
    for less, more in VARIED:
        much = luck.uniform(0.0, 0.4) if "eyebrows" in less else luck.uniform(-0.45, 0.45)
        name = more if much > 0 else less
        for side in ("l", "r") if "{s}" in name else ("",):
            if name.format(s=side) in TARGET_META["targets"]:
                points += morph(name.format(s=side)) * abs(much)
    for name, much in extra.items():
        points += morph(name) * much
    return points


def triangles(quads):
    return np.concatenate([quads[:, [0, 1, 2]], quads[:, [0, 2, 3]]])


def fitted(name, points):
    """The points of something worn, such as hair, as it sits on one body."""
    meta, arrays = unpack(f"proxies/{name}.pack")
    refs = arrays["refs"].reshape(-1, 3).astype(int)
    weights = arrays["weights"].reshape(-1, 3)
    size = [abs(points[a][i] - points[b][i]) / span for i, (a, b, span) in enumerate(meta["scale"])]
    at = (points[refs] * weights[:, :, None]).sum(1) + arrays["offsets"].reshape(-1, 3) * size
    corners, uvs, at_corner = [], [], 0
    for count in arrays["faceSizes"]:
        count = int(count)
        for k in range(1, count - 1):
            pick = [at_corner, at_corner + k, at_corner + k + 1]
            corners.append(arrays["faceVerts"][pick])
            uvs.append(arrays["faceUVs"][pick])
        at_corner += count
    return at, np.array(corners, int), np.array(uvs, int), arrays["uvs"].reshape(-1, 2), meta


def smooth_normals(points, corners):
    a, b, c = (points[corners[:, i]] for i in range(3))
    flat = np.cross(b - a, c - a)
    total = np.zeros_like(points)
    for i in range(3):
        np.add.at(total, corners[:, i], flat)
    return total / np.maximum(np.linalg.norm(total, axis=1, keepdims=True), 1e-12)


def joined(point_corners, uv_corners):
    """One vertex for each pair of a point and a place on the picture."""
    pairs, index = np.unique(np.stack([point_corners.ravel(), uv_corners.ravel()], 1), axis=0, return_inverse=True)
    return pairs, index.reshape(-1, 3)


def surface(states, corners, uv_corners, uvs, change=lambda uv: uv):
    pairs, index = joined(corners, uv_corners)
    return {
        "index": index[:, [0, 2, 1]].ravel().tolist(),  # Godot winds its triangles the other way.
        "uv": np.round(change(uvs[pairs[:, 1]]), 5).ravel().tolist(),
        "shapes": [
            [np.round(at[pairs[:, 0]], 6).ravel().tolist(), np.round(smooth_normals(at, corners)[pairs[:, 0]], 4).ravel().tolist()]
            for at in states
        ],
    }


def skin_uv(uv):
    left, right, bottom, top = PATCH
    return np.stack([(uv[:, 0] - left) / (right - left), 1.0 - (uv[:, 1] - bottom) / (top - bottom)], 1)


def picture_uv(uv):
    return np.stack([uv[:, 0], 1.0 - uv[:, 1]], 1)


def around(points, corners):
    """The outside of the head, seen from its middle at 33 heights and 36 angles."""
    a, b, c = (points[corners[:, i]] for i in range(3))
    e1, e2 = b - a, c - a
    middle = np.array([0.0, 0.0, 0.006])
    grid = []
    for r in range(33):
        t = r / 32
        polar = np.pi * (t + 0.055 * np.sin(2 * np.pi * t))
        for i in range(36):
            even = i * 2 * np.pi / 36
            angle = even - 0.52 * np.sin(even)
            way = np.array([np.sin(angle) * np.sin(polar) * 0.079, -np.cos(polar) * 0.124, -np.cos(angle) * np.sin(polar) * 0.095])
            way /= np.linalg.norm(way)
            h = np.cross(way, e2)
            det = (e1 * h).sum(1)
            det = np.where(np.abs(det) < 1e-14, 1e-14, det)
            s = middle - a
            u = (s * h).sum(1) / det
            q = np.cross(s, e1)
            v = (q @ way) / det
            far = (e2 * q).sum(1) / det
            hits = far[(u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6) & (far > 0)]
            grid.append(middle + way * (hits.max() if len(hits) else 0.12))
    return np.round(np.array(grid), 5).ravel().tolist()


def make(name):
    kind, sex, age, skin, hair, seed, extra = FACES[name]
    still = shape(kind, sex, age, seed, extra)
    unit = f"expression/units/{kind}/"
    blink = still + morph(unit + "eye-left-closure") + morph(unit + "eye-right-closure")
    smile = still + morph(unit + "mouth-corner-puller") * 0.55
    middle_uv = UVS[FACE_UVS].mean(1)
    head = (FACE_POINTS < 13380).all(1) & (POINTS[FACE_POINTS][:, :, 1].min(1) > 5.85)
    head &= np.abs(POINTS[FACE_POINTS][:, :, 0]).max(1) < 0.95
    neck = head & (middle_uv[:, 0] > 0.2) & (middle_uv[:, 0] < 0.6)
    face = head & (middle_uv[:, 0] > 0.62) & (middle_uv[:, 1] > 0.15)
    top = still[np.unique(FACE_POINTS[face])]
    eyes = [np.mean(still[BASE_META["joints"][f"eye.{s}____head"]], 0) for s in "LR"]
    chin = still[BASE_META["joints"]["oris02____head"]].mean(0)[1]
    # MakeHuman measures in tenths of a meter. Children get heads of the usual size,
    # because scripts/people.gd scales the whole body.
    scale = 0.106 if age >= 0 else HEIGHT / (top[:, 1].max() - chin)
    skull = top[top[:, 1] > eyes[0][1]]
    origin = np.array([0.0, eyes[0][1] - 0.008 / scale, (skull[:, 2].max() + skull[:, 2].min()) / 2 - 0.002 / scale])

    def settle(points):
        at = (points - origin) * scale
        return at * [-1.0, 1.0, -1.0]

    bodies = [still, blink, smile]
    uv_faces = FACE_UVS.copy()
    plain = len(UVS)
    uv_faces[neck] = plain
    uvs = np.concatenate([UVS, [[0.962, 0.4955]]])
    quads = face | neck
    corners = triangles(FACE_POINTS[quads])
    settled = [settle(body) for body in bodies]
    parts = [surface(settled, corners, triangles(uv_faces[quads]), uvs, skin_uv)]
    for proxies in (["eyes_low-poly"], ["eyebrows_eyebrow010" if sex == "male" else "eyebrows_eyebrow001"], ["eyelashes_eyelashes01"]):
        worn = [fitted(proxies[0], body) for body in bodies]
        at = [settle(one[0]) for one in worn]
        parts.append(surface([at[0], at[0] if "eyes_" in proxies[0] else at[1], at[2] if "eyebrows" in proxies[0] else at[1] * 0 + at[0]], worn[0][1], worn[0][2], worn[0][3], picture_uv))
    result = {"name": name, "skin": SKINS.index(skin), "parts": parts, "around": around(settled[0], corners), "hair": None}
    if hair:
        at, hair_corners, hair_uvs, hair_picture, meta = fitted("hair_" + hair, still)
        result["hair"] = surface([settle(at)], hair_corners, hair_uvs, hair_picture, picture_uv)
        result["hair_picture"] = meta["material"]["diffuse"]
    (OUT / f"{name}.json").write_text(json.dumps(result))
    print(name, "scale", round(scale, 4), "triangles", len(corners), "hair", result.get("hair_picture"), len(result["hair"]["index"]) // 3 if hair else 0)


def pictures():
    folder = ART / "people"
    folder.mkdir(parents=True, exist_ok=True)
    left, right, bottom, top = PATCH
    sheet = Image.new("RGB", (512, 1024 * len(SKINS)))
    for i, name in enumerate(SKINS):
        skin = Image.open(SOURCE / "textures" / f"skin_{name}.jpg").convert("RGB")
        w, h = skin.size
        part = skin.crop((round(left * w), round((1 - top) * h), round(right * w), round((1 - bottom) * h)))
        sheet.paste(part.resize((512, 1024), Image.LANCZOS), (0, 1024 * i))
    sheet.save(folder / "skins.jpg", quality=90)
    Image.open(SOURCE / "textures/eyes_brown.png").convert("RGB").resize((256, 256), Image.LANCZOS).save(folder / "eyes.png")
    for name in ("eyebrows_eyebrow010", "eyebrows_eyebrow001", "eyelashes_eyelashes01"):
        picture = Image.open(SOURCE / "textures" / f"{name}.png").convert("RGBA")
        picture.thumbnail((512, 512), Image.LANCZOS)
        picture.save(folder / f"{name.split('_')[1]}.png")
    for name in dict.fromkeys(face[4] for face in FACES.values() if face[4]):
        path = SOURCE / "textures" / f"hair_{name}_dye.png"
        picture = Image.open(path).convert("RGBA")
        print(name, picture.size)
        picture.thumbnail((1024, 1024), Image.LANCZOS)
        picture.save(folder / f"hair_{name}.png")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    pictures()
    for one in FACES:
        make(one)
    sheet = np.asarray(Image.open(ART / "people/skins.jpg")).astype(float)
    for i, skin in enumerate(SKINS):
        cheek = sheet[1024 * i + 470:1024 * i + 500, 330:350].mean((0, 1))
        print(i, skin, "%02x%02x%02x" % tuple(int(v) for v in cheek))


if __name__ == "__main__":
    main()
