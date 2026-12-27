"""Dresses the people of 1849 in Blender, for art/people.

Run: python3 tools/make_clothes.py <ara3d-data assets folder> <scratch folder> [coat shirt dress]
     godot --headless --path . --import
     godot --headless --path . -s res://tools/pack_clothes.gd -- <scratch folder>

Bodies, coats, shirts, trousers and shoes start from MakeHuman, which is CC0. Its
people stand with their arms out, so Blender lets the arms down while the cloth falls
over them. That is where the folds come from. They are baked into one picture for each
outfit: red and green tilt the surface, and blue is how much sky it sees.
"""
import json
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from PIL import Image
from scipy.ndimage import gaussian_filter, maximum_filter
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree

import tack
from make_people import ART, BASE_META, FACE_POINTS, OUT, SOURCE, fitted, shape, triangles

EYES = 1.633
SOLE = 0.022
PICTURE = 1536
STAGES = 10
BONES = ["body", "arm_left", "forearm_left", "hand_left", "arm_right", "forearm_right", "hand_right", "thigh_left", "shin_left", "thigh_right", "shin_right", "skirt"]


def smooth(low, high, x):
    t = np.clip((x - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def turn_between(a, b, much=1.0):
    """The shortest turn that brings a to b, or part of it."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    axis = np.cross(a, b)
    size = np.linalg.norm(axis)
    if size < 1e-9:
        return np.eye(3)
    axis /= size
    angle = np.arctan2(size, a @ b) * much
    k = np.array([[0, -axis[2], axis[1]], [axis[2], 0, -axis[0]], [-axis[1], axis[0], 0]])
    return np.eye(3) + np.sin(angle) * k + (1 - np.cos(angle)) * k @ k


class Figure:
    """One body, measured in the game's meters and facing along negative z."""

    def __init__(self, sex):
        raw = shape("caucasian", sex, 0.35, 3, {})
        self.raw = raw
        joint = lambda name: raw[BASE_META["joints"][name + "____head"]].mean(0)
        self.floor = raw[:13380, 1].min()
        self.scale = (EYES - SOLE) / (joint("eye.L")[1] - self.floor)
        self.at = {}
        for ours, theirs in (("shoulder", "upperarm01"), ("elbow", "lowerarm01"), ("wrist", "wrist"), ("finger", "finger3-1"), ("hip", "upperleg01"), ("knee", "lowerleg01"), ("ankle", "foot")):
            for side, mark in ((-1, "L"), (1, "R")):
                self.at[ours, side] = self.game(joint(f"{theirs}.{mark}"))
        self.points = self.game(raw)
        self.faces = triangles(FACE_POINTS[(FACE_POINTS < 13380).all(1)])
        self.women = sex == "female"

    def game(self, p):
        return (np.asarray(p, float) - [0, self.floor, 0]) * self.scale * [-1, 1, -1] + [0, SOLE, 0]

    def weights(self, p, skirt=False):
        """How much each bone carries each point, measured with the arms out."""
        w = np.zeros((len(p), len(BONES)))
        if skirt:
            w[:, 11] = 1
            return w
        for side in (-1, 1):
            a, b, c = (self.at[k, side] for k in ("shoulder", "elbow", "wrist"))
            d = c + (self.at["finger", side] - c) * 2.2
            near = np.min([far_from(p, *part) for part in ((a, b), (b, c), (c, d))], 0)
            inside = np.stack([np.clip(p[:, 0], -0.100, 0.100), np.clip(p[:, 1], self.at["hip", 1][1], a[1] - 0.01), np.zeros(len(p))], 1)
            trunk = np.linalg.norm(p - inside, axis=1)
            hip, knee, ankle = (self.at[k, side] for k in ("hip", "knee", "ankle"))
            trunk = np.min([trunk] + [far_from(p, *part) for part in ((hip, knee), (knee, ankle), (ankle, ankle + [0, -0.06, -0.20]))], 0)
            share = near / (near + trunk + 1e-9)
            way = (b - a) / np.linalg.norm(b - a)
            arm = smooth(0.56, 0.40, share) * smooth(-0.035, 0.075, (p - a) @ way) * (p[:, 0] * side > 0)
            way = (c - a) / np.linalg.norm(c - a)
            lower = smooth(-0.035, 0.035, (p - b) @ way) * arm
            way = (c - b) / np.linalg.norm(c - b)
            hand = smooth(-0.022, 0.018, (p - c) @ way) * arm
            first = 1 if side < 0 else 4
            w[:, first], w[:, first + 1], w[:, first + 2] = arm - lower, lower - hand, hand
            hip, knee = self.at["hip", side], self.at["knee", side]
            leg = smooth(hip[1] + 0.05, hip[1] - 0.11, p[:, 1]) * smooth(-0.018, 0.018, p[:, 0] * side) * (1 - w[:, 1:7].sum(1))
            shin = smooth(knee[1] + 0.055, knee[1] - 0.055, p[:, 1]) * leg
            first = 7 if side < 0 else 9
            w[:, first], w[:, first + 1] = leg - shin, shin
        w[:, 0] = np.maximum(1 - w[:, 1:].sum(1), 0)
        return w / w.sum(1, keepdims=True)

    def stance(self, much):
        """How each bone has turned and moved once the arms are much of the way down."""
        turns, moves = [np.eye(3)] * len(BONES), [np.zeros(3)] * len(BONES)
        joints = {}
        for side in (-1, 1):
            a, b, c = (self.at[k, side] for k in ("shoulder", "elbow", "wrist"))
            upper = turn_between(b - a, np.array([side * 0.21, -1.0, 0.10]), much)
            elbow = a + upper @ (b - a)
            fore = turn_between(upper @ (c - b), np.array([side * 0.03, -1.0, -0.24]), much) @ upper
            wrist = elbow + fore @ (c - b)
            first = 1 if side < 0 else 4
            for i, (turn, old, new) in enumerate(((upper, a, a), (fore, b, elbow), (fore, c, wrist))):
                turns[first + i], moves[first + i] = turn, new - turn @ old
            joints["shoulder", side], joints["elbow", side], joints["wrist", side] = a, elbow, wrist
            hip, knee, ankle = (self.at[k, side] for k in ("hip", "knee", "ankle"))
            leg = turn_between(ankle - hip, np.array([side * 0.100 - hip[0], ankle[1] - hip[1], 0.012 - hip[2]]), much)
            first = 7 if side < 0 else 9
            for i in range(2):
                turns[first + i], moves[first + i] = leg, hip - leg @ hip
            joints["hip", side], joints["knee", side] = hip, hip + leg @ (knee - hip)
        return np.array(turns), np.array(moves), joints

    def posed(self, p, w, much):
        turns, moves, _ = self.stance(much)
        each = np.einsum("bij,pj->pbi", turns, p) + moves
        return (each * w[..., None]).sum(1)


def far_from(p, a, b):
    way = b - a
    t = np.clip((p - a) @ way / (way @ way), 0, 1)
    return np.linalg.norm(p - a - t[:, None] * way, axis=1)


def to_blender(p):
    return np.stack([p[:, 0], -p[:, 2], p[:, 1]], 1)


def from_blender(p):
    return np.stack([p[:, 0], p[:, 2], -p[:, 1]], 1)


def add_mesh(name, points, faces, uvs=None):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(to_blender(points).tolist(), [], np.asarray(faces).tolist())
    mesh.shade_smooth()
    if uvs is not None:
        mesh.uv_layers.new().data.foreach_set("uv", np.asarray(uvs, np.float32).ravel())
    thing = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(thing)
    return thing


def points_of(thing, finished=False):
    mesh = thing.evaluated_get(bpy.context.evaluated_depsgraph_get()).data if finished else thing.data
    flat = np.empty(len(mesh.vertices) * 3, np.float32)
    mesh.vertices.foreach_get("co", flat)
    return from_blender(flat.reshape(-1, 3))


def faces_of(thing):
    mesh = thing.data
    mesh.calc_loop_triangles()
    tri = np.empty(len(mesh.loop_triangles) * 3, np.int32)
    loops = np.empty(len(mesh.loop_triangles) * 3, np.int32)
    mesh.loop_triangles.foreach_get("vertices", tri)
    mesh.loop_triangles.foreach_get("loops", loops)
    return tri.reshape(-1, 3), loops.reshape(-1, 3)


def pick(*things):
    bpy.ops.object.select_all(action="DESELECT")
    for thing in things:
        thing.select_set(True)
    bpy.context.view_layer.objects.active = things[-1]


def modify(thing, kind, **settings):
    pick(thing)
    one = thing.modifiers.new("x", kind)
    for key, value in settings.items():
        setattr(one, key, value)
    bpy.ops.object.modifier_apply(modifier="x")


def lowered(thing, stages):
    """Gives a mesh one shape for each stage of letting the arms down, and plays them."""
    thing.shape_key_add(name="still")
    for i, points in enumerate(stages):
        key = thing.shape_key_add(name=str(i))
        key.data.foreach_set("co", to_blender(points).astype(np.float32).ravel())
        key.value = 0
        for frame, value in ((1 + i * 4, 0), (5 + i * 4, 1), (9 + i * 4, 0 if i < len(stages) - 1 else 1)):
            key.value = value
            key.keyframe_insert("value", frame=frame)
    for curve in curves_of(thing.data.shape_keys):
        for key in curve.keyframe_points:
            key.interpolation = "LINEAR"


def curves_of(owner):
    action = owner.animation_data.action
    if hasattr(action, "fcurves"):
        return action.fcurves
    return [curve for layer in action.layers for strip in layer.strips for bag in strip.channelbags for curve in bag.fcurves]


def fall(thing, solid, held, frames=62, stiff=6.0, bend=0.6, mass=0.25, gap=0.004):
    """Lets cloth fall over something solid. held says how firmly each point keeps to
    where the body carries it, from 0 to 1."""
    group = thing.vertex_groups.new(name="held")
    for level in np.unique(np.round(held, 2)):
        if level > 0:
            group.add(np.nonzero(np.round(held, 2) == level)[0].tolist(), float(level), "REPLACE")
    for other in solid:
        if "Collision" not in other.modifiers:
            other.modifiers.new("Collision", "COLLISION")
        other.collision.thickness_outer = gap
        other.collision.cloth_friction = 8
    cloth = thing.modifiers.new("Cloth", "CLOTH")
    s = cloth.settings
    s.quality = 7
    s.mass = mass
    s.tension_stiffness = s.compression_stiffness = 15 * stiff / 6
    s.shear_stiffness = 5 * stiff / 6
    s.bending_stiffness = bend
    s.air_damping = 2.0
    s.vertex_group_mass = "held"
    s.pin_stiffness = 1.0
    cloth.collision_settings.distance_min = gap
    cloth.collision_settings.collision_quality = 3
    cloth.point_cache.frame_start, cloth.point_cache.frame_end = 1, frames
    scene = bpy.context.scene
    for frame in range(1, frames + 1):
        scene.frame_set(frame)
    done = points_of(thing, True)
    for other in solid:
        other.modifiers.remove(other.modifiers["Collision"])
    return done


class Garment:
    """A piece of an outfit: a full version to bake from, and a light one to wear."""

    def __init__(self, name, points, faces, uvs, bones, picture=None, light=1.0, fine=0):
        self.name, self.points, self.faces, self.uvs, self.bones = name, points, np.asarray(faces), uvs, bones
        self.picture, self.light, self.fine = picture, light, fine


def pieces(figure, name, keep=None):
    """Something worn from MakeHuman, split into parts that are not joined."""
    at, corners, uv_corners, uvs, meta = fitted(name, figure.raw)
    edges = np.concatenate([corners[:, [0, 1]], corners[:, [1, 2]]])
    _, part = connected_components(coo_matrix((np.ones(len(edges)), (edges[:, 0], edges[:, 1])), (len(at),) * 2))
    return figure.game(at), corners, uvs[uv_corners], part[corners[:, 0]], meta


def only(points, faces, uvs, which):
    """Just these faces, with no loose points left over."""
    used, index = np.unique(faces[which], return_inverse=True)
    return points[used], index.reshape(-1, 3), uvs[which]


def cut(points, faces, uvs, where):
    """Keeps the side where the given number is above zero, with a clean edge."""
    p, f, u, k = list(points), [], [], list(where)
    made = {}

    def between(i, j):
        key = (min(i, j), max(i, j))
        t = k[i] / (k[i] - k[j])
        if key not in made:
            made[key] = len(p)
            p.append(p[i] + (p[j] - p[i]) * t)
            k.append(0.0)
        return made[key], t

    for face, corner in zip(faces, uvs):
        inside = [k[i] > 0 for i in face]
        if all(inside):
            f.append(face)
            u.append(corner)
            continue
        ring, places = [], []
        for a in range(3):
            b = (a + 1) % 3
            if inside[a]:
                ring.append(face[a])
                places.append(corner[a])
            if inside[a] != inside[b]:
                new, t = between(face[a], face[b])
                ring.append(new)
                places.append(corner[a] + (corner[b] - corner[a]) * t)
        for m in range(1, len(ring) - 1):
            f.append([ring[0], ring[m], ring[m + 1]])
            u.append([places[0], places[m], places[m + 1]])
    return only(np.array(p), np.array(f), np.array(u), slice(None))


def mended(points, faces, uvs, most=16):
    """Closes the small slits that were left open where seams meet."""
    ways = {}
    for face, corner in zip(faces, uvs):
        for a in range(3):
            ways[face[a], face[(a + 1) % 3]] = corner[a]
    after = {j: i for i, j in ways if (j, i) not in ways}
    f, u = [], []
    while after:
        first, here = after.popitem()
        ring = [first]
        while here in after:
            ring.append(here)
            here = after.pop(here)
        if here == first and 3 <= len(ring) <= most:
            for m in range(1, len(ring) - 1):
                f.append([ring[0], ring[m], ring[m + 1]])
                u.append([ways[ring[1], ring[0]]] * 3)
    if not f:
        return points, faces, uvs
    return points, np.concatenate([faces, f]), np.concatenate([uvs, u])


def outward(points, faces):
    a, b, c = (points[faces[:, i]] for i in range(3))
    flat = np.cross(b - a, c - a)
    n = np.zeros_like(points)
    for i in range(3):
        np.add.at(n, faces[:, i], flat)
    return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-12)


def drop(figure, garment, body, held, **how):
    """Runs one garment through the lowering of the arms. Keeps the full result, and
    carries the light copy along with it."""
    full = add_mesh(garment.name, garment.points, garment.faces, garment.uvs)
    if garment.fine:
        modify(full, "SUBSURF", levels=garment.fine, subdivision_type="CATMULL_CLARK", boundary_smooth="PRESERVE_CORNERS")
    light = add_mesh(garment.name + "_light", garment.points, garment.faces, garment.uvs)
    if garment.light < 1:
        modify(light, "DECIMATE", ratio=garment.light)
    start = points_of(full)
    w = garment.bones(start)
    if held is None:
        done = figure.posed(start, w, 1.0)
        # Where a joint pinches, the cloth is eased out again.
        done = 0.5 * done + 0.5 * relaxed(done, faces_of(full)[0], 4)
    else:
        lowered(full, [figure.posed(start, w, (i + 1) / STAGES) for i in range(STAGES)])
        done = fall(full, body if isinstance(body, list) else [body], held(start), **how)
        full.modifiers.clear()
        full.shape_key_clear()
        # Folds finer than the threads of the cloth can hold are only noise.
        done = 0.3 * done + 0.7 * relaxed(done, faces_of(full)[0], 3)
    full.data.vertices.foreach_set("co", to_blender(done).astype(np.float32).ravel())
    full.data.update()
    # Each point of the light copy moves as the spot it lay on did.
    tri = faces_of(full)[0]
    tree = BVHTree.FromPolygons(start.tolist(), tri.tolist())
    p = points_of(light)
    moved = np.zeros_like(p)
    for i, q in enumerate(p):
        at, _, face, _ = tree.find_nearest(Vector(q))
        a, b, c = start[tri[face]]
        k = np.linalg.lstsq(np.stack([a - c, b - c], 1), np.array(at) - c, rcond=None)[0]
        moved[i] = done[tri[face]].T @ np.array([k[0], k[1], 1 - k.sum()]) + (q - np.array(at))
    light.data.vertices.foreach_set("co", to_blender(moved).astype(np.float32).ravel())
    light.data.update()
    garment.full, garment.worn, garment.w = full, light, garment.bones(p)
    print(f"{garment.name}: {len(start)} points, light {len(p)}", flush=True)
    return garment


def relaxed(p, faces, times):
    edges = np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]])
    n = len(p)
    links = coo_matrix((np.ones(len(edges)), (edges[:, 0], edges[:, 1])), (n, n)).tocsr()
    links = links + links.T
    count = np.asarray(links.sum(1)).clip(1)
    for _ in range(times):
        p = 0.5 * p + 0.5 * (links @ p) / count
    return p


def paint(thing, picture):
    stuff = bpy.data.materials.new(thing.name)
    stuff.use_nodes = True
    if picture:
        tree = stuff.node_tree
        image = tree.nodes.new("ShaderNodeTexImage")
        image.image = bpy.data.images.load(str(SOURCE / "textures" / picture))
        image.image.colorspace_settings.name = "Non-Color"
        tilt = tree.nodes.new("ShaderNodeNormalMap")
        tree.links.new(image.outputs[0], tilt.inputs["Color"])
        tree.links.new(tilt.outputs[0], tree.nodes["Principled BSDF"].inputs["Normal"])
    thing.data.materials.clear()
    thing.data.materials.append(stuff)


def bake(name, garments):
    """Folds the light pieces out side by side, and bakes each from its full version."""
    lights = [g.worn for g in garments]
    for g in garments:
        paint(g.full, g.picture)
        paint(g.worn, None)
        if not len(g.worn.data.uv_layers):
            g.worn.data.uv_layers.new()
        g.worn.data.uv_layers[0].name = "map"
    pick(*lights)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(rotate=False, margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.world = scene.world or bpy.data.worlds.new("sky")
    pictures = {}
    for what, samples in (("NORMAL", 4), ("AO", 32)):
        image = bpy.data.images.new(what, PICTURE, PICTURE, alpha=False, float_buffer=True)
        image.generated_color = (0.5, 0.5, 1, 1) if what == "NORMAL" else (1, 1, 1, 1)
        image.colorspace_settings.name = "Non-Color"
        scene.cycles.samples = samples
        for g in garments:
            nodes = g.worn.material_slots[0].material.node_tree.nodes
            slot = nodes.get("slot") or nodes.new("ShaderNodeTexImage")
            slot.name, slot.image = "slot", image
            nodes.active = slot
            for other in garments:
                other.worn.hide_render = other is not g
                # Not everyone wears a shawl, so it leaves no shade behind.
                spare = other.name in ("apron", "shawl") and g.name != other.name
                other.full.hide_render = other is not g and (what == "NORMAL" or spare)
            pick(g.full, g.worn)
            bpy.ops.object.bake(type=what, use_selected_to_active=True, cage_extrusion=0.006, max_ray_distance=0.016, margin=6, use_clear=False)
        flat = np.empty(PICTURE * PICTURE * 4, np.float32)
        image.pixels.foreach_get(flat)
        pictures[what] = flat.reshape(PICTURE, PICTURE, 4)[::-1, :, :3]
    both = pictures["NORMAL"].copy()
    both[..., 2] = gaussian_filter(pictures["AO"][..., 0], 1.2)
    Image.fromarray((np.clip(both, 0, 1) * 255 + 0.5).astype(np.uint8)).save(ART / "people" / f"{name}.png")


def write(name, garments, joints):
    about = {"parts": [], "joints": {f"{k}_{'left' if s < 0 else 'right'}": v.tolist() for (k, s), v in joints.items()}, "bones": BONES}
    for g in garments:
        mesh = g.worn.data
        tri, loops = faces_of(g.worn)
        uv = np.empty(len(mesh.loops) * 2, np.float32)
        mesh.uv_layers[0].data.foreach_get("uv", uv)
        uv = uv.reshape(-1, 2)
        uv[:, 1] = 1 - uv[:, 1]
        p = points_of(g.worn)
        n = outward(p, tri)
        keys = np.concatenate([tri.reshape(-1, 1), np.round(uv[loops.ravel()] * 8192).astype(np.int32)], 1)
        _, first, index = np.unique(keys, axis=0, return_index=True, return_inverse=True)
        of = tri.ravel()[first]
        best = np.argsort(-g.w, axis=1)[:, :4]
        much = np.take_along_axis(g.w, best, 1)
        much /= much.sum(1, keepdims=True)
        for what, array, kind in (
            ("points", p[of], np.float32), ("normals", n[of], np.float32), ("uvs", uv[loops.ravel()[first]], np.float32),
            ("weights", much[of], np.float32), ("bones", best[of], np.int32), ("faces", index.reshape(-1, 3)[:, ::-1], np.int32),
        ):
            np.ascontiguousarray(array, kind).tofile(OUT / f"{name}_{g.name}_{what}.bin")
        about["parts"].append(g.name)
        print(name, g.name, len(of), "points", len(tri), "faces", flush=True)
    (OUT / f"{name}.json").write_text(json.dumps(about))


def start(sex):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    figure = Figure(sex)
    w = figure.weights(figure.points)
    used = np.unique(figure.faces)
    index = np.zeros(len(figure.points), int)
    index[used] = np.arange(len(used))
    body = add_mesh("body", figure.points[used], index[figure.faces])
    lowered(body, [figure.posed(figure.points[used], w[used], (i + 1) / STAGES) for i in range(STAGES)])
    return figure, body


def hands(figure, from_elbow):
    """Bare hands, or bare arms from below the elbow."""
    p, f = figure.points, figure.faces
    w = figure.weights(p)
    bare = w[:, [3, 6]].sum(1) > 0.02
    # An open collar shows the throat, and there is a neck inside every collar. It lies
    # a little deeper than it should, so that it never comes through the cloth.
    top = figure.at["shoulder", 1][1]
    bare |= (np.abs(p[:, 0]) < 0.105) & (p[:, 1] > top - (0.13 if from_elbow else 0.05)) & (p[:, 1] < top + 0.12)
    if from_elbow:
        for side in (-1, 1):
            b, c = figure.at["elbow", side], figure.at["wrist", side]
            bare |= (w[:, [2, 5]].sum(1) > 0.6) & ((p - b) @ (c - b) / ((c - b) @ (c - b)) > 0.02) & (p[:, 0] * side > 0)
    # Fingers rest a little closed.
    p = p.copy()
    deep = smooth(0.13, 0.11, np.abs(p[:, 0])) * smooth(top - 0.20, top - 0.10, p[:, 1])
    p -= outward(p, f) * (deep * (0.0025 + 0.0045 * smooth(top + 0.06, top + 0.02, p[:, 1])))[:, None]
    joints = BASE_META["joints"]
    for side, mark in ((-1, "L"), (1, "R")):
        for finger in range(1, 6):
            names = [f"finger{finger}-{k}.{mark}____head" for k in (1, 2, 3)]
            at = [p[joints[n]].mean(0) for n in names]
            tip = p[joints[f"finger{finger}-3.{mark}____tail"]].mean(0)
            chain = at + [tip]
            mine = np.nonzero(far_line(p, chain) < 0.013)[0]
            mine = mine[(p[mine] - at[0]) @ (tip - at[0]) > 0]
            wrist = figure.at["wrist", side]
            across = p[joints[f"finger2-1.{mark}____head"]].mean(0) - p[joints[f"finger5-1.{mark}____head"]].mean(0)
            along = p[joints[f"finger3-1.{mark}____head"]].mean(0) - wrist
            palm = np.cross(across, along) * side
            palm /= np.linalg.norm(palm)
            for k in range(3):
                here = chain[k]
                way = (chain[k + 1] - here) / np.linalg.norm(chain[k + 1] - here)
                bend = 0.12 if finger == 1 else (0.30, 0.42, 0.25)[k]
                turn = turn_between(way, way * np.cos(bend) + palm * np.sin(bend))
                share = smooth(-0.004, 0.006, (p[mine] - here) @ way)[:, None]
                p[mine] = p[mine] * (1 - share) + (here + (p[mine] - here) @ turn.T) * share
                chain = chain[:k + 1] + [here + turn @ (c - here) for c in chain[k + 1:]]
    which = bare[f].all(1)
    q, g, _ = only(p, f, np.zeros((len(f), 3, 2)), which)
    return Garment("skin", q, g, None, figure.weights, None, 0.4)


def far_line(p, chain):
    return np.min([far_from(p, a, b) for a, b in zip(chain, chain[1:])], 0)


def unfold(g):
    """Gives a piece that has none its own places on the picture."""
    pick(g.worn)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")


def trousers(figure):
    p, f, uv, _, meta = pieces(figure, "outfit_male_casualsuit01")
    middle = uv.mean(1)
    legs = (middle[:, 0] > 0.355) & (middle[:, 0] < 0.715)
    q, g, u = only(p, f, uv, legs)
    # Wide and straight, as men wore them.
    for side in (-1, 1):
        knee, ankle = figure.at["knee", side], figure.at["ankle", side]
        mine = q[:, 0] * side > 0.02
        t = np.clip((knee[1] + 0.20 - q[:, 1]) / (knee[1] + 0.20 - ankle[1]), 0, 1)
        center = np.stack([np.interp(q[:, 1], [ankle[1], knee[1], figure.at["hip", side][1]], [ankle[0], knee[0], figure.at["hip", side][0]]), q[:, 1], np.interp(q[:, 1], [ankle[1], knee[1]], [ankle[2] - 0.012, knee[2]])], 1)
        grow = 1 + 0.22 * smooth(0, 1, t)
        q[mine] = center[mine] + (q[mine] - center[mine]) * np.stack([grow, np.ones_like(t), grow], 1)[mine]
    return Garment("legs", q, g, u, figure.weights, meta["material"]["normal"], 0.55)


def shoes(figure):
    p, f, uv, _, meta = pieces(figure, "shoes_shoes02")
    low = p[:, 1].min()
    p = p - [0, low, 0]
    return Garment("leather", p, f, uv, figure.weights, None, 0.5)


def coat():
    figure, body = start("male")
    done = []
    p, f, uv, part, meta = pieces(figure, "outfit_toigo_suit_with_jacket_and_bowtie")
    sizes = np.bincount(part)
    jacket = np.argsort(-sizes)[0]
    q, g, u = mended(*only(p, f, uv, part == jacket))
    waist, hem, low = figure.game([0, 1.5, 0])[1], q[:, 1].min(), 0.70
    below = np.clip((waist - q[:, 1]) / (waist - hem), 0, 1) * (np.abs(q[:, 0]) < 0.30)
    # The skirts of the coat reach to the middle of the thigh.
    w = figure.weights(q)
    below *= 1 - np.clip(w[:, 1:7].sum(1) * 3, 0, 1)
    q[:, 1] -= below ** 1.1 * (hem - low)
    wide = below ** 0.6
    q[:, 0] *= 1 + 0.10 * wide
    q[:, 2] *= 1 + 0.16 * wide

    def carried(points):
        w = figure.weights(points)
        legs = w[:, 7:11].copy()
        w[:, 7:11] = 0
        w[:, 7] = (legs[:, 0] + legs[:, 1]) * 0.55
        w[:, 9] = (legs[:, 2] + legs[:, 3]) * 0.55
        w[:, 0] = 1 - w[:, 1:].sum(1)
        return w

    def firm(points):
        # The collar and lapels keep their shape. The rest hangs.
        front = smooth(0.02, -0.03, points[:, 2]) * smooth(0.115, 0.075, np.abs(points[:, 0]))
        top = smooth(figure.at["shoulder", 1][1] - 0.02, figure.at["shoulder", 1][1] + 0.05, points[:, 1])
        return np.clip(np.maximum(front, top) * 0.9 + 0.06, 0, 1)

    done.append(drop(figure, Garment("coat", q, g, u, carried, None, 0.55, 1), body, firm, bend=0.9))
    # What shows between the lapels: a white shirt above, and the waistcoat below.
    small = [k for k in np.argsort(-sizes) if k != jacket]
    front = next(k for k in small if (uv[part == k][..., 0].min() > 0.75) and sizes[k] > 1200)
    q, g, u = only(p, f, uv, part == front)
    linen = Garment("linen", q, g, u, figure.weights, None, 1.0, 0)
    done.append(drop(figure, linen, body, None))
    line = figure.game([0, 5.15, 0])[1]
    fine = add_mesh("tmp", q, g, u)
    modify(fine, "SUBSURF", levels=1)
    q2 = points_of(fine)
    tri, loops = faces_of(fine)
    flat = np.empty(len(fine.data.loops) * 2, np.float32)
    fine.data.uv_layers[0].data.foreach_get("uv", flat)
    u2 = flat.reshape(-1, 2)[loops]
    bpy.data.objects.remove(fine)
    n = outward(q2, tri)
    if (n[:, 2] * (q2[:, 2] < 0)).sum() > 0:
        n = -n
    neck = np.minimum(line + 1.55 * np.abs(q2[:, 0]) - q2[:, 1], figure.at["shoulder", 1][1] + 0.02 - q2[:, 1])
    q3, g3, u3 = cut(q2 + n * 0.007, tri, u2, neck)
    done.append(drop(figure, Garment("vest", q3, g3, u3, figure.weights, None, 1.0, 0), body, None))
    ties = [k for k in small if uv[part == k][..., 0].min() > 0.81 and uv[part == k][..., 1].min() > 0.55 and k != front]
    q, g, u = only(p, f, uv, np.isin(part, ties))
    done.append(drop(figure, Garment("tie", q, g, u, figure.weights, None, 0.5), body, None))
    done.append(buttons(figure, q3, g3))
    legs = trousers(figure)
    # Under the coat they are drawn in, so that nothing shows through.
    high = smooth(low + 0.02, low + 0.10, legs.points[:, 1])
    legs.points[:, 2] *= 1 - 0.16 * high
    legs.points[:, 0] *= 1 - 0.12 * high
    for g in (legs, shoes(figure), hands(figure, False)):
        done.append(drop(figure, g, body, None))
        if g.uvs is None:
            unfold(g)
    finish("coat", figure, done)


def shirt():
    figure, body = start("male")
    done = []
    p, f, uv, _, meta = pieces(figure, "outfit_male_casualsuit01")
    middle = uv.mean(1)
    legs = (middle[:, 0] > 0.355) & (middle[:, 0] < 0.715)
    top = ~legs & (p[f][..., 1].min(1) > figure.at["hip", 1][1] - 0.12)
    q, g, u = only(p, f, uv, top)
    # The sleeves are turned up below the elbow.
    left = np.full(len(q), 1.0)
    w = figure.weights(q)
    for side in (-1, 1):
        b, c = figure.at["elbow", side], figure.at["wrist", side]
        t = (q - b) @ (c - b) / ((c - b) @ (c - b))
        mine = (w[:, 1:7].sum(1) > 0.6) & (q[:, 0] * side > 0)
        left[mine] = 0.26 - t[mine]
    q, g, u = cut(q, g, u, left)

    def firm(points):
        high = smooth(figure.at["shoulder", 1][1] + 0.02, figure.at["shoulder", 1][1] + 0.07, points[:, 1])
        low = smooth(figure.at["hip", 1][1] + 0.13, figure.at["hip", 1][1] + 0.08, points[:, 1])
        return np.clip(np.maximum(high, low) * 0.9 + 0.05, 0, 1)

    done.append(drop(figure, Garment("shirt", q, g, u, figure.weights, meta["material"]["normal"], 0.6, 1), body, firm, bend=0.3))
    for piece in (trousers(figure), shoes(figure), hands(figure, True)):
        done.append(drop(figure, piece, body, None))
        if piece.uvs is None:
            unfold(piece)
    cloth = done[0]
    tree = BVHTree.FromPolygons(points_of(cloth.full).tolist(), faces_of(cloth.full)[0].tolist())
    # The turned-up cuffs.
    turns, moves, joints = figure.stance(1.0)
    parts, faces, count = [], [], 0
    for side in (-1, 1):
        b, c = joints["elbow", side], joints["wrist", side]
        way = (c - b) / np.linalg.norm(c - b)
        x = np.cross(way, [0, 0, 1.0])
        x /= np.linalg.norm(x)
        z = np.cross(x, way)
        rows = []
        for t, out in ((0.03, -0.004), (0.04, 0.006), (0.08, 0.010), (0.13, 0.008), (0.18, 0.010), (0.23, 0.009), (0.265, 0.004), (0.262, -0.006), (0.22, -0.008)):
            ring = []
            for a in np.linspace(0, 2 * np.pi, 29)[:-1]:
                d = np.cos(a) * x + np.sin(a) * z
                at = b + (c - b) * min(t, 0.24)
                hit = tree.ray_cast(Vector(at + d * 0.12), Vector(-d), 0.12)[0]
                size = np.clip((np.array(hit) - at) @ d if hit else 0.052, 0.045, 0.064)
                ring.append(b + (c - b) * t + d * (0.4 * size + 0.6 * 0.053 + out + 0.0015 * np.sin(a * 5 + t * 30)))
            rows.append(ring)
        grid = np.array(rows).reshape(-1, 3)
        for r in range(len(rows) - 1):
            for k in range(28):
                m = (k + 1) % 28
                a, b2, c2, d2 = (count + r * 28 + k, count + r * 28 + m, count + r * 28 + 28 + k, count + r * 28 + 28 + m)
                faces += [[a, b2, c2], [b2, d2, c2]]
        parts.append(grid)
        count += len(grid)
    bone = lambda q: np.eye(len(BONES))[np.where(q[:, 0] < 0, 2, 5)]
    done.append(facing(fixed("cuffs", np.concatenate(parts), np.array(faces), bone), joints))
    kit = tack.Kit()
    girdle(kit, BVHTree.FromPolygons(*joined([g.full for g in done[:2]])), figure.at["hip", 1][1] + 0.083, 0.058, 0.002)
    p, _, _, f, _, _ = kit.all()
    f = f[:, ::-1]
    done.append(fixed("band", p, f))
    # Braces, over the shoulders and down to the waistband.
    kit = tack.Kit()
    waist = figure.at["hip", 1][1] + 0.10
    for side in (-1, 1):
        line, out = [], []
        for a in np.linspace(-1.28, 1.28, 34):
            x = side * (0.098 - 0.045 * smooth(0.5, 1.28, a))
            center = np.array([x, 1.22, 0.0])
            d = np.array([0, np.cos(a), np.sin(a)])
            at = tree.ray_cast(Vector(center + d * 0.5), Vector(-d), 0.5)
            line.append(np.array(at[0]) + d * (0.004 + 0.004 * smooth(0.1, 0.5, a)))
            out.append(d)
        for end, sign in ((0, -1), (-1, 1)):
            here = line[end]
            more, away = [], []
            for y in np.linspace(here[1] - 0.03, waist, 6):
                at = tree.ray_cast(Vector((here[0], y, sign * 0.5)), Vector((0, 0, -sign)), 0.5)[0]
                more.append(np.array(at) + [0, 0, sign * 0.004] if at else np.array([here[0], y, here[2]]))
                away.append(np.array([0, 0, sign * 1.0]))
            line, out = (more[::-1] + line, away[::-1] + out) if end == 0 else (line + more, out + away)
        line = gaussian_filter(np.array(line), (1.0, 0), mode="nearest")
        kit.strap(line, out, 0.028, (0, 0, 0), 0.003)
    p, _, _, f, _, _ = kit.all()
    f = f[:, ::-1]
    done.append(fixed("braces", p, f))
    whole = BVHTree.FromPolygons(*joined([done[0].full, done[1].full, done[-2].full]))
    done.append(apron(figure, whole, [done[0].full, done[1].full, done[-1].full], bib=True))
    finish("shirt", figure, done)


def facing(g, joints):
    """Turns the faces of the cuffs to look away from the arm."""
    for thing in (g.full, g.worn):
        p, f = points_of(thing), faces_of(thing)[0]
        n = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])
        middle = p[f].mean(1)
        elbow = np.where(middle[:, :1] < 0, [joints["elbow", -1]], [joints["elbow", 1]])
        wrist = np.where(middle[:, :1] < 0, [joints["wrist", -1]], [joints["wrist", 1]])
        way = wrist - elbow
        axis = elbow + way * (((middle - elbow) * way).sum(1) / (way * way).sum(1))[:, None]
        if (n * (middle - axis)).sum() < 0:
            thing.data.flip_normals()
    return g


def girdle(kit, tree, y, wide, gap):
    """A band around the waist, over whatever is under it."""
    loop, out = [], []
    for a in np.linspace(-np.pi, np.pi, 49):
        d = np.array([np.sin(a), 0, -np.cos(a)])
        hits = [tree.ray_cast(Vector(np.array([0, y + up * wide, 0]) + d * 0.6), Vector(-d), 0.5)[0] for up in (-0.5, -0.2, 0.2, 0.5)]
        far = max([np.linalg.norm(np.array(hit)[[0, 2]]) for hit in hits if hit] or [0.13])
        loop.append([d[0] * (far + gap), y, d[2] * (far + gap)])
        out.append(d)
    loop = gaussian_filter(np.array(loop)[:-1], (0.8, 0), mode="wrap")
    kit.strap(np.concatenate([loop, loop[:1]]), out, wide, (0, 0, 0), 0.004)


def apron(figure, tree, solid, bib, waist=0):
    """A cloth tied on in front. It is hung a little off the body and then falls."""
    waist = waist or figure.at["hip", 1][1] + 0.10
    top, bottom = (1.30, 0.46) if bib else (waist, 0.17)
    rows, columns = 70, 46
    p = np.zeros((rows, columns, 3))
    for r, y in enumerate(np.linspace(top, bottom, rows)):
        reach = np.interp(y, [waist - 0.02, waist + 0.10], [1.15, 0.62]) if bib else np.interp(y, [bottom, waist], [0.80, 0.95])
        for c, a in enumerate(np.linspace(-reach, reach, columns)):
            d = np.array([np.sin(a), 0, -np.cos(a)])
            at = tree.ray_cast(Vector(np.array([0, y, 0]) + d * 0.8), Vector(-d), 0.8)[0]
            p[r, c] = [y, np.linalg.norm(np.array(at)[[0, 2]]) if at else 0.12, a]
    # Pulled tight across the tops of the folds.
    far = p[..., 1] if bib else maximum_filter(p[..., 1], (3, 7), mode="nearest")
    angles = p[..., 2]
    p = np.stack([np.sin(p[..., 2]) * (far + 0.012), p[..., 0], -np.cos(p[..., 2]) * (far + 0.012)], -1)
    if not bib:
        # It hangs in soft folds of its own, that open toward the hem.
        down = np.linspace(0, 1, rows)[:, None]
        far = np.maximum.accumulate(gaussian_filter(far, (4, 4), mode="nearest"), 0) + 0.006
        far = far + down ** 0.7 * (0.007 + 0.007 * np.cos(angles * 15 + 1.2 * np.sin(angles * 4)))
        p = np.stack([np.sin(angles) * far, p[..., 1], -np.cos(angles) * far], -1)
    p = np.stack([gaussian_filter(p[..., k], (2.5, 2.0 if bib else 0.8), mode="nearest") for k in range(3)], -1)
    p[..., 2] -= 0.004
    if bib:
        # Leather and stiff cloth hang from the chest without going in between the legs.
        for r in range(1, rows):
            slack = p[r - 1, :, 2] + 0.004 if p[r, 0, 1] < waist else p[r, :, 2]
            p[r, :, 2] = np.minimum(p[r, :, 2], slack)
    i = np.arange((rows - 1) * columns).reshape(rows - 1, columns)[:, :-1].ravel()
    f = np.concatenate([np.stack([i, i + 1, i + columns], 1), np.stack([i + 1, i + columns + 1, i + columns], 1)])
    p = p.reshape(-1, 3)
    full = add_mesh("apron", p, f)
    held = np.zeros(len(p))
    held[:columns * 2] = 1
    if bib:
        held[np.abs(p[:, 1] - waist) < 0.012] = 0.9
    else:
        held[:columns] = 1
    full.shape_key_add(name="still")
    done = relaxed(fall(full, solid, held, frames=45, bend=0.5, mass=0.4, gap=0.003), f, 2) if bib else p
    bpy.data.objects.remove(full)

    def bones(q):
        w = np.zeros((len(q), len(BONES)))
        if bib:
            much = smooth(waist - 0.10, bottom, q[:, 1]) * 0.55
            right = smooth(-0.09, 0.09, q[:, 0])
            w[:, 9], w[:, 7] = much * right, much * (1 - right)
            w[:, 0] = 1 - much
        else:
            w[:, 11] = 1
        return w

    n = outward(done, f)
    if (n[:, 2]).sum() > 0:
        f = f[:, ::-1]
    # The band that ties it on.
    kit = tack.Kit()
    girdle(kit, tree, waist, 0.030 if bib else 0.040, 0.004)
    band, _, _, g, _, _ = kit.all()
    both = np.concatenate([done, band])
    faces = np.concatenate([f, g[:, ::-1] + len(done)])
    made = fixed("apron", both, faces, bones)
    modify(made.worn, "DECIMATE", ratio=0.35)
    made.w = bones(points_of(made.worn))
    if not bib:
        made.w[:] = np.eye(len(BONES))[11]
    return made


def dress():
    figure, body = start("female")
    done = []
    p, f, uv, part, meta = pieces(figure, "outfit_female_elegantsuit01")
    waist = figure.game([0, 2.15, 0])[1]
    chosen = np.argmax(np.bincount(part))
    bodice = part == chosen
    q, g, u = only(p, f, uv, bodice)
    # Drawn in at the waist by the stays beneath it.
    inward = np.exp(-((q[:, 1] - waist) / 0.10) ** 2)
    trunk = np.abs(q[:, 0]) < 0.19
    q[trunk, 0] *= (1 - 0.13 * inward)[trunk]
    q[trunk, 2] *= (1 - 0.05 * inward)[trunk]
    q, g, u = cut(q, g, u, q[:, 1] - (waist - 0.035))

    def firm(points):
        high = smooth(figure.at["shoulder", 1][1] + 0.01, figure.at["shoulder", 1][1] + 0.05, points[:, 1])
        low = smooth(waist + 0.05, waist + 0.01, points[:, 1])
        trunk = smooth(0.17, 0.13, np.abs(points[:, 0])) * 0.45
        return np.clip(np.maximum(np.maximum(high, low) * 0.95, trunk) + 0.04, 0, 1)

    done.append(drop(figure, Garment("bodice", q, g, u, figure.weights, meta["material"]["normal"], 1.0, 1), body, firm, bend=0.3))
    q, g, u = only(p, f, uv, bodice)
    q, g, u = cut(q, g, u, np.minimum(q[:, 1] - figure.at["shoulder", 1][1] - 0.045, 0.10 - np.abs(q[:, 0])))
    q = q + outward(q, g) * 0.0025
    done.append(drop(figure, Garment("linen", q, g, u, figure.weights, None, 1.0, 0), body, None))
    # The waist, without the sleeves that hang beside it.
    q, g = points_of(done[0].full), faces_of(done[0].full)[0]
    tree = BVHTree.FromPolygons(q.tolist(), g[(np.abs(q[g][..., 0]) < 0.150).all(1)].tolist())
    done.append(skirt(figure, tree, waist))
    for piece in (shoes(figure), hands(figure, False)):
        done.append(drop(figure, piece, body, None))
        if piece.uvs is None:
            unfold(piece)
    done += placket(tree, waist, figure.at["shoulder", 1][1] + 0.04)
    whole = BVHTree.FromPolygons(*joined([done[2].full]))
    done.append(apron(figure, whole, [done[2].full], bib=False, waist=waist - 0.012))
    done.append(shawl(figure, [g.full for g in (done[0], done[2])], done[0]))
    finish("dress", figure, done)


def placket(tree, low, high):
    """The strip down the front of a bodice, with its buttons."""
    rows, across = [], np.linspace(-0.027, 0.027, 7)
    for y in np.linspace(low - 0.02, high, 40):
        z = []
        for x in (-0.036, 0.036):
            at = tree.ray_cast(Vector((x, y, -0.5)), Vector((0, 0, 1)), 0.5)[0]
            z.append(at[2] if at else np.nan)
        rows.append([y, np.nanmean(z) if not np.isnan(z).all() else np.nan])
    rows = np.array(rows)
    known = ~np.isnan(rows[:, 1])
    rows[:, 1] = gaussian_filter(np.interp(rows[:, 0], rows[known, 0], rows[known, 1]), 1.5, mode="nearest")
    p = np.array([[x, y, z - 0.0055 + 5.0 * x * x] for y, z in rows for x in across])
    i = np.arange(39 * 7).reshape(39, 7)[:, :-1].ravel()
    f = np.concatenate([np.stack([i, i + 1, i + 7], 1), np.stack([i + 1, i + 8, i + 7], 1)])
    if outward(p, f)[:, 2].sum() > 0:
        f = f[:, ::-1]
    points, faces = [], []
    for y in np.arange(low + 0.035, high - 0.02, 0.042):
        z = np.interp(y, rows[:, 0], rows[:, 1]) - 0.0055
        count = len(points)
        for size, out in ((0.0062, 0.0), (0.0058, 0.0025), (0.0030, 0.0040)):
            points += [[np.cos(a) * size, y + np.sin(a) * size, z - out] for a in np.linspace(0, 2 * np.pi, 11)[:-1]]
        points.append([0, y, z - 0.0042])
        for k in range(10):
            m = (k + 1) % 10
            for r in (0, 10):
                faces += [[count + r + k, count + r + 10 + k, count + r + m], [count + r + m, count + r + 10 + k, count + r + 10 + m]]
            faces.append([count + 20 + k, count + 30, count + 20 + m])
    q, g = np.array(points), np.array(faces)
    if outward(q, g)[:, 2].sum() > 0:
        g = g[:, ::-1]
    return [fixed("placket", p, f), fixed("buttons", q, g)]


def joined(things):
    points, faces, count = [], [], 0
    for thing in things:
        p, f = points_of(thing), faces_of(thing)[0]
        points += p.tolist()
        faces += (f + count).tolist()
        count += len(p)
    return points, faces


def ring_faces(rows, columns, closed=True):
    f = []
    for r in range(rows - 1):
        k = np.arange(columns if closed else columns - 1)
        m = (k + 1) % columns
        f += [np.stack([r * columns + k, r * columns + m, (r + 1) * columns + k], 1), np.stack([r * columns + m, (r + 1) * columns + m, (r + 1) * columns + k], 1)]
    return np.concatenate(f)


def skirt(figure, tree, waist):
    """Many yards of cloth gathered into a waistband, over petticoats."""
    rows, columns, pleats = 64, 288, 34
    around = np.linspace(0, 2 * np.pi, columns + 1)[:-1]
    size = []
    for a in around:
        d = np.array([np.sin(a), 0, -np.cos(a)])
        at = tree.ray_cast(Vector(np.array([0, waist, 0.0]) + d * 0.5), Vector(-d), 0.5)[0]
        size.append(np.linalg.norm(np.array(at)[[0, 2]]) if at else 0.12)
    size = gaussian_filter(np.array(size), 5, mode="wrap") + 0.004
    luck = np.random.default_rng(4)
    shift = gaussian_filter(luck.normal(size=columns), 5, mode="wrap") * 2.6
    bell = lambda t: 0.315 * (1 - (1 - t) ** 1.55)
    p, under = np.zeros((rows, columns, 3)), np.zeros((rows, 72, 3))
    for r in range(rows):
        t = r / (rows - 1)
        y = waist + 0.012 - (waist - 0.02) * t
        out = size * (1 - 0.25 * t) + bell(t) + 0.03 * t
        fold = (0.005 + 0.024 * t ** 0.8) * np.sin(around * pleats + shift * (0.4 + t)) if r else 0.0
        out = out + fold
        p[r] = np.stack([np.sin(around) * out, np.full(columns, y), -np.cos(around) * out * (1 - 0.05 * t)], 1)
        a = around[::4]
        q = size[::4] * (1 - 0.25 * t) + bell(t) * 0.97 - 0.006 - 0.035 * t
        under[r] = np.stack([np.sin(a) * q, np.full(72, y - 0.004), -np.cos(a) * q * (1 - 0.05 * t)], 1)
    f = ring_faces(rows, columns)
    p = p.reshape(-1, 3)
    full = add_mesh("skirt", p, f)
    solid = add_mesh("petticoat", under.reshape(-1, 3), ring_faces(rows, 72))
    held = np.zeros(len(p))
    held[:columns * 2] = 1
    full.shape_key_add(name="still")
    done = fall(full, [solid], held, frames=50, bend=0.25, mass=0.3, gap=0.004)
    done = 0.4 * done + 0.6 * relaxed(done, f, 2)
    done[:, 1] = np.maximum(done[:, 1], 0.018)
    bpy.data.objects.remove(full)
    bpy.data.objects.remove(solid)
    n = outward(done, f)
    if (n[:, [0, 2]] * done[:, [0, 2]]).sum() < 0:
        f = f[:, ::-1]
    whole = lambda q: np.tile(np.eye(len(BONES))[11], (len(q), 1))
    made = fixed("skirt", done, f, whole)
    modify(made.worn, "DECIMATE", ratio=0.42)
    made.w = whole(points_of(made.worn))
    return made


def shawl(figure, solid, bodice):
    """A square of wool around the shoulders, crossed in front."""
    rows, columns = 60, 150
    top = figure.at["shoulder", 1][1]
    p = np.zeros((rows, columns, 3))
    for r in range(rows):
        t = r / (rows - 1)
        for c in range(columns):
            s = c / (columns - 1)
            open_way = 0.16 + 0.42 * t ** 1.5
            a = open_way + (2 * np.pi - 2 * open_way) * s
            back = 0.5 - 0.5 * np.cos(a)
            wide, deep = 0.082 + 0.255 * t ** 0.75, 0.078 + 0.165 * t ** 0.8
            y = top + 0.075 - (0.05 * t + (0.34 + 0.10 * back) * t ** 1.6)
            ripple = 1 + 0.035 * t * np.sin(a * 13 + 2 * np.sin(a * 3))
            p[r, c] = [np.sin(a) * wide * ripple, y, 0.012 - np.cos(a) * deep * ripple]
    f = ring_faces(rows, columns, False)
    p = p.reshape(-1, 3)
    full = add_mesh("shawl", p, f)
    held = np.zeros(len(p))
    held[:columns * 2] = 0.8
    full.shape_key_add(name="still")
    done = fall(full, solid, held, frames=55, bend=0.35, mass=0.3, gap=0.006)
    done = relaxed(done, f, 2)
    bpy.data.objects.remove(full)
    n = outward(done, f)
    if (n * (done - done.mean(0))).sum() < 0:
        f = f[:, ::-1]
    lay, w = cKDTree(points_of(bodice.worn)), bodice.w

    def bones(q):
        far, near = lay.query(q, 12)
        much = 1 / (far + 0.02) ** 2
        mix = (w[near] * much[..., None]).sum(1) / much.sum(1)[:, None]
        # It covers the elbow, but only the shoulder moves it.
        mix[:, 1] = (mix[:, 1] + mix[:, 2]) * 0.8
        mix[:, 4] = (mix[:, 4] + mix[:, 5]) * 0.8
        mix[:, [2, 3, 5, 6, 7, 8, 9, 10, 11]] = 0
        mix[:, 0] = 1 - mix[:, 1:].sum(1)
        return mix

    made = fixed("shawl", done, f, bones)
    modify(made.worn, "DECIMATE", ratio=0.25)
    made.w = bones(points_of(made.worn))
    return made


def buttons(figure, p, f, count=6):
    tree = BVHTree.FromPolygons(p.tolist(), f.tolist())
    points, faces = [], []
    top = figure.game([0, 4.9, 0])[1]
    a, b = np.linspace(0, np.pi / 2, 4), np.linspace(0, 2 * np.pi, 11)[:-1]
    for i in range(count):
        at = tree.ray_cast(Vector((0.004, top - i * 0.052, -0.5)), Vector((0, 0, 1)))[0]
        if at is None:
            continue
        dome = np.array([[np.sin(s) * np.cos(t) * 0.0075, np.sin(s) * np.sin(t) * 0.0075, -np.cos(s) * 0.004] for s in a for t in b])
        first = len(points) * len(dome)
        points.append(dome + np.array(at) + [0, 0, -0.001])
        for r in range(3):
            for k in range(10):
                m = (k + 1) % 10
                faces += [[first + r * 10 + k, first + r * 10 + 10 + k, first + r * 10 + m], [first + r * 10 + m, first + r * 10 + 10 + k, first + r * 10 + 10 + m]]
    return fixed("brass", np.concatenate(points), np.array(faces))


def fixed(name, points, faces, bones=None):
    """A piece made where it belongs, after the cloth has fallen."""
    g = Garment(name, points, faces, None, bones or (lambda q: np.tile(np.eye(len(BONES))[0], (len(q), 1))))
    g.full, g.worn = add_mesh(name, points, faces), add_mesh(name + "_light", points, faces)
    g.w = g.bones(points)
    unfold(g)
    return g


def finish(name, figure, garments):
    bake(name, garments)
    write(name, garments, figure.stance(1.0)[2])
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / f"{name}.blend"))


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[3:] or ["coat", "shirt", "dress"]:
        globals()[name]()


if __name__ == "__main__":
    main()
