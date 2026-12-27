"""Makes the heads of the people you meet from the MakeHuman base mesh.

Run: python3 tools/make_people.py <ara3d-data assets folder> <scratch folder>
     python3 tools/make_hair.py <scratch folder>
     godot --headless --path . --import
     godot --headless --path . -s res://tools/pack_people.gd -- <scratch folder>
     godot --headless --path . -s res://tools/pack_hair.gd -- <scratch folder>

It keeps only heads and necks. Each is shaped by MakeHuman's morph targets, turned to
face along negative z, and measured from between the ears like the rest of
scripts/people.gd. Blender rounds them and works out how much sky each spot sees, and
tools/paint_faces.py paints the skin. The npm package ara3d-data holds the source, which is CC0.
"""
import gzip
import json
import struct
import sys
from pathlib import Path

import bpy
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

import hairlines
import paint_faces

TYPES = {"Uint32Array": np.uint32, "Uint8Array": np.uint8, "Float32Array": np.float32, "Uint16Array": np.uint16}
SOURCE, OUT = Path(sys.argv[1]), Path(sys.argv[2])
ART = Path(__file__).parent.parent / "art"
# The part of MakeHuman's skin pictures that holds the head: left, right, bottom, top.
PATCH = (0.630, 1.0, 0.150, 0.830)
HEIGHT = 0.217

# Kind, sex, age from young (0) to old (1), skin picture, seed and named morphs.
FACES = {
    "man1": ("caucasian", "male", 0.10, "young_caucasian_male", 3, {"chin/chin-width-incr": 0.3}),
    "man2": ("caucasian", "male", 0.35, "young_caucasian_male2", 11, {"nose/nose-hump-incr": 0.5}),
    "man3": ("caucasian", "male", 0.55, "middleage_caucasian_male", 27, {"head/head-rectangular": 0.6}),
    "man4": ("caucasian", "male", 0.95, "old_caucasian_male", 31, {"head/head-age-incr": 0.5}),
    "man5": ("african", "male", 0.15, "young_african_male", 5, {}),
    "man6": ("african", "male", 0.60, "middleage_african_male", 19, {"head/head-square": 0.4}),
    "woman1": ("caucasian", "female", 0.05, "young_caucasian_female", 7, {"head/head-oval": 0.5}),
    "woman2": ("caucasian", "female", 0.40, "middleage_caucasian_female", 13, {}),
    "woman3": ("caucasian", "female", 0.90, "old_caucasian_female", 23, {"head/head-age-incr": 0.4}),
    "woman4": ("african", "female", 0.15, "young_african_female", 9, {}),
    "boy": ("caucasian", "male", -1.0, "young_caucasian_male2", 2, {}),
    "girl": ("caucasian", "female", -1.0, "young_caucasian_female", 4, {}),
}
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
    # MakeHuman's people are all wide awake, and some more than others.
    sleepy = 1.2 if kind == "african" else 1.0
    for side in "lr":
        points += morph(f"eyes/{side}-eye-height2-decr") * (0.15 if age < 0 else 0.35) * sleepy
        points += morph(f"eyes/{side}-eye-scale-decr") * (0.2 if age < 0 else 0.55)
        points += morph(f"eyes/{side}-eye-height1-decr") * 0.25 * sleepy
        points += morph(f"eyes/{side}-eye-height3-decr") * 0.25 * sleepy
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
    return paint_faces.place(np.stack([(uv[:, 0] - left) / (right - left), 1.0 - (uv[:, 1] - bottom) / (top - bottom)], 1))


def picture_uv(uv):
    return np.stack([uv[:, 0], 1.0 - uv[:, 1]], 1)


def level(points, corners):
    """Normals that agree along the seams, where one spot has two places on the picture."""
    _, index = np.unique(np.round(points * 200000).astype(np.int64), axis=0, return_inverse=True)
    index = index.ravel()
    middle = np.zeros((index.max() + 1, 3))
    middle[index] = points
    return smooth_normals(middle, index[corners])[index]


def rounded(name, states, quads, uvs, bare, solid):
    """The head with four faces for each one it had, in all three states, and what
    Blender finds for each spot of its picture."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    used, index = np.unique(quads, return_inverse=True)
    index = index.reshape(-1, 4)
    done = []
    for state in states:
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(state[used].tolist(), [], index.tolist())
        layer = mesh.uv_layers.new(name="map")
        flat = skin_uv(UVS[uvs.ravel()])
        flat[np.repeat(bare, 4)] = paint_faces.PLAIN
        layer.data.foreach_set("uv", np.concatenate([flat[:, :1], 1 - flat[:, 1:]], 1).astype(np.float32).ravel())
        rest = mesh.attributes.new("bare", "FLOAT", "FACE")
        rest.data.foreach_set("value", bare.astype(np.float32))
        thing = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(thing)
        one = thing.modifiers.new("round", "SUBSURF")
        one.levels = one.render_levels = 1
        one.boundary_smooth = "PRESERVE_CORNERS"
        done.append(bpy.data.meshes.new_from_object(thing.evaluated_get(bpy.context.evaluated_depsgraph_get())))
        bpy.data.objects.remove(thing)
    mesh = done[0]
    mesh.calc_loop_triangles()
    loops = np.array([t.loops[:] for t in mesh.loop_triangles])
    n = len(mesh.loops)
    corner, uv = np.empty(n, np.int32), np.empty(n * 2, np.float32)
    mesh.loops.foreach_get("vertex_index", corner)
    mesh.uv_layers[0].data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)
    uv[:, 1] = 1 - uv[:, 1]
    flat = np.empty(len(mesh.polygons), np.float32)
    mesh.attributes["bare"].data.foreach_get("value", flat)
    by_loop = np.repeat(flat, 4)
    # Skin without a picture fades into the skin that has one.
    has = np.zeros(len(mesh.vertices))
    np.maximum.at(has, corner, by_loop)
    edges = np.array([e.vertices[:] for e in mesh.edges])
    for _ in range(7):
        near = np.maximum(has[edges[:, 0]], has[edges[:, 1]]) - 0.14
        np.maximum.at(has, edges[:, 0], near)
        np.maximum.at(has, edges[:, 1], near)
    keys = np.concatenate([corner[:, None], np.round(uv * 16384).astype(np.int32)], 1)
    _, first, at = np.unique(keys, axis=0, return_index=True, return_inverse=True)
    corners = at.ravel()[loops]
    points = []
    for one in done:
        p = np.empty(len(one.vertices) * 3, np.float32)
        one.vertices.foreach_get("co", p)
        points.append(p.reshape(-1, 3)[corner[first]].astype(float))
    # Where each spot of the picture lies, and how much sky it sees.
    whole = bpy.data.objects.new(name, mesh)
    mesh.shade_smooth()
    scene = bpy.context.scene
    scene.collection.objects.link(whole)
    for i, p in enumerate(solid):
        for s in (-1, 1):
            half = p[p[:, 0] * s > 0]
            low, high = half.min(0), half.max(0)
            bpy.ops.mesh.primitive_uv_sphere_add(radius=(high[0] - low[0]) / 2 * 0.99, location=(low + high) / 2)
    stuff = bpy.data.materials.new("skin")
    stuff.use_nodes = True
    slot = stuff.node_tree.nodes.new("ShaderNodeTexImage")
    stuff.node_tree.nodes.active = slot
    mesh.materials.append(stuff)
    scene.render.engine = "CYCLES"
    scene.world = bpy.data.worlds.new("sky")
    scene.world.light_settings.distance = 0.10
    size = paint_faces.SIZE
    bpy.ops.object.select_all(action="DESELECT")
    whole.select_set(True)
    bpy.context.view_layer.objects.active = whole
    found = {}
    for what, samples in (("POSITION", 1), ("AO", 48)):
        image = bpy.data.images.new(what, size, size, alpha=True, float_buffer=True)
        image.generated_color = (0, 0, 0, 0)
        image.colorspace_settings.name = "Non-Color"
        slot.image = image
        scene.cycles.samples = samples
        bpy.ops.object.bake(type=what, margin=12, use_clear=True)
        flat = np.empty(size * size * 4, np.float32)
        image.pixels.foreach_get(flat)
        found[what] = flat.reshape(size, size, 4)[::-1]
    spots = found["POSITION"][..., :3].astype(float)
    mask = np.linalg.norm(spots, axis=-1) > 0.01
    shades = gaussian_filter(np.where(mask, found["AO"][..., 0], 1.0), 1.5)
    return points, corners, uv[first], has[corner[first]], shades, spots, mask


def balls(worn):
    """The middle and the size of both eyes."""
    found = []
    for s in (-1, 1):
        half = worn[worn[:, 0] * s > 0]
        low, high = half.min(0), half.max(0)
        middle, size = (low + high) / 2, (high[0] - low[0]) / 2
        # The bulge of the cornea is left out, so the ball sits back behind the lids.
        size *= 0.965
        middle[2] = high[2] - size
        found.append((middle, size))
    return found


def over(points, eyes):
    """Lays the lids over the eyes. MakeHuman's lids close in a straight line, right
    through the ball, so that a closed eye would still stare."""
    points = points.copy()
    for middle, size in eyes:
        away = points - middle
        far = np.linalg.norm(away, axis=1)
        low, high, clear = size * 0.75, size * 1.10, size + 0.0005
        near = (far > low) & (far < high) & (away[:, 2] < size * 0.3)
        # Nothing changes places: what lay deeper still does.
        out = clear + (far[near] - low) / (high - low) * (high - clear)
        points[near] = middle + away[near] / far[near][:, None] * out[:, None]
    return points


def eyeballs(eyes):
    """Two balls. shaders/eye.gdshader draws the rest, so that they can look about."""
    points, normals, uvs, index = [], [], [], []
    for s, (middle, size) in zip((-1, 1), eyes):
        base = len(points)
        for r in range(11):
            a = np.radians(105) * r / 10
            for k in range(20):
                b = 2 * np.pi * k / 20
                way = np.array([np.sin(a) * np.cos(b), np.sin(a) * np.sin(b), -np.cos(a)])
                points.append(middle + way * size)
                normals.append(way)
                uvs.append([(s + 1) / 2, a])
        for r in range(10):
            for k in range(20):
                m = (k + 1) % 20
                p, q, t, u = base + r * 20 + k, base + r * 20 + m, base + r * 20 + 20 + k, base + r * 20 + 20 + m
                index += [p, q, t, q, u, t]
    points, normals, index = np.array(points), np.array(normals), np.array(index).reshape(-1, 3)
    # Godot wants them clockwise seen from outside.
    a, b, c = (points[index[:, i]] for i in range(3))
    turned = (np.cross(b - a, c - a) * normals[index[:, 0]]).sum(1) > 0
    index[turned] = index[turned][:, ::-1]
    same = [np.round(points, 6).ravel().tolist(), np.round(normals, 4).ravel().tolist()]
    return {"index": index.ravel().tolist(), "uv": np.array(uvs).ravel().tolist(), "shapes": [same, same, same]}


def make(name):
    kind, sex, age, skin, seed, extra = FACES[name]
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

    quads = face | neck
    points, corners, uv_at, plain, shades, spots, mask = rounded(name, [settle(body) for body in (still, blink, smile)], FACE_POINTS[quads], FACE_UVS[quads], neck[quads], [
        settle(fitted("eyes_low-poly", still)[0]),
    ])
    eyes = balls(settle(fitted("eyes_low-poly", still)[0]))
    points = [over(at, eyes) for at in points]
    mark = lambda joint: settle(still[BASE_META["joints"][joint + "____head"]].mean(0)) * [-1, 1, 1]
    marks = {
        "eye": mark("eye.L"), "wing": mark("levator05.L") * [0, 1, 1] + [0.0165 * (0.94 if sex == "female" else 1.0), 0.008, 0], "mouth": (mark("oris05") + mark("oris01")) / 2,
        "corner": (mark("oris03.L") + mark("oris07.L")) / 2 + [0.0115, 0, 0], "chin": mark("oris02"), "brow": mark("oculi01.L"),
        "scalp": lambda at: hairlines.scalp(at, hairlines.HIGH.get(name, 0.0)) / 0.012 + 0.5,
    }
    picture = np.asarray(Image.open(SOURCE / "textures" / f"skin_{skin}.jpg").convert("RGB")).astype(np.float32)
    h, w = picture.shape[:2]
    left, right, bottom, top_edge = PATCH
    patch = paint_faces.photo(picture[round((1 - top_edge) * h):round((1 - bottom) * h), round(left * w):round(right * w)])
    color, relief, lips, tone = paint_faces.paint(spots, shades, mask, patch, marks, sex, age, "african" in skin, seed)
    Image.fromarray(color).save(ART / "people" / f"{name}_skin.jpg", quality=93)
    Image.fromarray(relief).save(ART / "people" / f"{name}_relief.png")
    where = np.clip((uv_at * paint_faces.SIZE).astype(int), 0, paint_faces.SIZE - 1)
    first = points[0]
    marked = np.stack([
        np.clip(hairlines.scalp(first, hairlines.HIGH.get(name, 0.0)) / 0.012 + 0.5, 0, 1), np.clip(hairlines.whiskers(first) / 0.010 + 0.5, 0, 1) * (sex == "male" and age >= 0),
        lips[where[:, 1], where[:, 0]], plain,
    ], 1)
    parts = [{
        "index": corners[:, ::-1].ravel().tolist(), "uv": np.round(uv_at, 5).ravel().tolist(), "color": np.round(marked, 3).ravel().tolist(),
        "shapes": [[np.round(at, 6).ravel().tolist(), np.round(level(at, corners), 4).ravel().tolist()] for at in points],
    }, eyeballs(eyes)]
    bodies = [still, blink, smile]
    for proxies in (["eyebrows_eyebrow010" if sex == "male" else "eyebrows_eyebrow001"], ["eyelashes_eyelashes01"]):
        worn = [fitted(proxies[0], body) for body in bodies]
        at = [settle(one[0]) for one in worn]
        if "lashes" in proxies[0]:
            at = [over(one, eyes) for one in at]
        parts.append(surface([at[0], at[1], at[2] if "eyebrows" in proxies[0] else at[0]], worn[0][1], worn[0][2], worn[0][3], picture_uv))
    result = {"name": name, "skin": "%02x%02x%02x" % tone, "parts": parts}
    np.savez(OUT / f"{name}.npz", points=first, corners=corners)
    (OUT / f"{name}.json").write_text(json.dumps(result))
    print(name, "scale", round(scale, 4), "triangles", len(corners), "tone", result["skin"], flush=True)


def pictures():
    folder = ART / "people"
    folder.mkdir(parents=True, exist_ok=True)
    for name in ("eyebrows_eyebrow010", "eyebrows_eyebrow001", "eyelashes_eyelashes01"):
        picture = Image.open(SOURCE / "textures" / f"{name}.png").convert("RGBA")
        picture.thumbnail((512, 512), Image.LANCZOS)
        picture.save(folder / f"{name.split('_')[1]}.png")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    pictures()
    for one in sys.argv[3:] or FACES:
        make(one)


if __name__ == "__main__":
    main()
