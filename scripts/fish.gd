class_name Fish
extends RefCounted
## One fish on the line: what it is, how big, and what it looks like.
## What lives where, and what each kind wants, is in data/fish.json.

const PATH := "res://data/fish.json"
const BAITS: Array[String] = ["worms", "crayfish", "dough"]
## Back, side and belly.
const PAINT := {
	"brook_trout": [Color(0.16, 0.19, 0.10), Color(0.34, 0.32, 0.18), Color(0.64, 0.29, 0.10)],
	"chub": [Color(0.22, 0.24, 0.16), Color(0.45, 0.43, 0.32), Color(0.68, 0.64, 0.54)],
	"sucker": [Color(0.24, 0.22, 0.16), Color(0.46, 0.42, 0.29), Color(0.72, 0.70, 0.64)],
	"redbreast": [Color(0.18, 0.24, 0.21), Color(0.34, 0.40, 0.30), Color(0.69, 0.30, 0.10)],
	"fallfish": [Color(0.24, 0.26, 0.26), Color(0.58, 0.60, 0.59), Color(0.74, 0.74, 0.72)],
	"eel": [Color(0.16, 0.17, 0.10), Color(0.29, 0.27, 0.16), Color(0.64, 0.61, 0.45)],
	"green_sunfish": [Color(0.13, 0.20, 0.14), Color(0.24, 0.34, 0.23), Color(0.66, 0.54, 0.26)],
	"channel_catfish": [Color(0.22, 0.26, 0.27), Color(0.40, 0.42, 0.42), Color(0.72, 0.71, 0.68)],
	"flathead_catfish": [Color(0.22, 0.18, 0.10), Color(0.38, 0.30, 0.18), Color(0.67, 0.61, 0.45)],
}
## For each form: half the width and half the height along the body, from the
## nose to the root of the tail, as parts of its length.
const SHAPES := {
	"trout": [[0.012, 0.018], [0.036, 0.052], [0.052, 0.088], [0.058, 0.110], [0.056, 0.112], [0.044, 0.088], [0.026, 0.055], [0.014, 0.040]],
	"chub": [[0.018, 0.022], [0.048, 0.058], [0.062, 0.092], [0.066, 0.108], [0.060, 0.102], [0.044, 0.076], [0.026, 0.048], [0.013, 0.036]],
	"sucker": [[0.022, 0.024], [0.050, 0.056], [0.064, 0.086], [0.066, 0.100], [0.060, 0.092], [0.044, 0.070], [0.027, 0.046], [0.014, 0.036]],
	"sunfish": [[0.016, 0.028], [0.048, 0.120], [0.066, 0.190], [0.068, 0.222], [0.058, 0.208], [0.042, 0.150], [0.024, 0.080], [0.012, 0.054]],
	"eel": [[0.010, 0.010], [0.021, 0.022], [0.026, 0.029], [0.027, 0.031], [0.026, 0.031], [0.022, 0.030], [0.015, 0.026], [0.006, 0.016]],
	"catfish": [[0.040, 0.022], [0.082, 0.062], [0.086, 0.090], [0.072, 0.104], [0.058, 0.094], [0.042, 0.074], [0.026, 0.052], [0.014, 0.038]],
	"flathead": [[0.062, 0.020], [0.104, 0.050], [0.108, 0.074], [0.088, 0.088], [0.068, 0.084], [0.048, 0.070], [0.030, 0.054], [0.016, 0.042]],
}

static var _all: Array[Dictionary] = []

var kind: Dictionary
var pounds := 1.0


func _init(id: String, weighs: float) -> void:
	kind = named(id)
	pounds = weighs


static func all() -> Array[Dictionary]:
	if _all.is_empty():
		var table: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if table is Dictionary:
			_all.assign(table["fish"])
		else:
			push_error("Could not read " + PATH)
	return _all


static func named(id: String) -> Dictionary:
	for one in all():
		if one["id"] == id:
			return one
	return {}


## How keen each kind is to feed here and now. [param light] is 0 by day, 1 at
## dawn and dusk and 2 at night.
static func hunger(one: Dictionary, waters: String, warm: float, light: int, bait: String) -> float:
	var likes: Array = one["warm"]
	var fit := smoothstep(likes[0], likes[1], warm) * (1.0 - smoothstep(likes[2], likes[3], warm))
	return float(one["waters"].get(waters, 0.0)) * fit * float(one["hours"][light]) * float(one["bait"].get(bait, 0.0))


## How keen the keenest fish in the water is, from 0 to about 1.
static func appetite(waters: String, warm: float, light: int, bait: String) -> float:
	var most := 0.0
	for one in all():
		most = maxf(most, hunger(one, waters, warm, light, bait))
	return minf(most, 1.2)


## Whichever fish takes the bait, or null when nothing here wants it.
## [param deep] is the depth of the water in meters. Big fish keep to deep water.
static func biting(luck: RandomNumberGenerator, waters: String, warm: float, light: int, bait: String, deep: float) -> Fish:
	var total := 0.0
	for one in all():
		total += hunger(one, waters, warm, light, bait)
	if total <= 0.0:
		return null
	var roll := luck.randf() * total
	for one in all():
		roll -= hunger(one, waters, warm, light, bait)
		if roll <= 0.0:
			var least: float = one["pounds"][0]
			var most: float = one["pounds"][1]
			var rare := lerpf(5.0, 2.8, smoothstep(0.2, 1.8, deep))
			return Fish.new(one["id"], least + (most - least) * pow(luck.randf(), rare))
	return null


func inches() -> float:
	return float(kind["inches"]) * pow(pounds, 1.0 / 3.0)


## How hard it can pull, from about 0.15 for a small one to 1.4.
func strength() -> float:
	return clampf(sqrt(pounds / 12.0) * float(kind["fight"]), 0.12, 1.4)


func weight_text() -> String:
	if pounds < 0.95:
		return "%d ounces" % maxi(roundi(pounds * 16.0), 1)
	var half := roundi(pounds * 2.0)
	if half == 2:
		return "1 pound"
	return "%d%s pounds" % [half / 2, "½" if half % 2 == 1 else ""]


## A brook trout, 12 inches, 11 ounces.
func text() -> String:
	return "%s %s, %d inches, %s" % ["An" if String(kind["name"])[0] in "aeiou" else "A", kind["name"], roundi(inches()), weight_text()]


## The fish itself, life size, with its nose toward negative z and its middle
## at the origin.
func figure() -> Node3D:
	# Drawn ten times too big and shrunk, because MeshKit leaves out triangles as
	# small as those in a fish's eye.
	var long := inches() * 0.254
	var body := long * 0.84
	var paint: Array = PAINT[kind["id"]]
	var form: String = kind["form"]
	var shape: Array = SHAPES[form]
	var kit := MeshKit.new()
	kit.of(MeshKit.SMOOTH, 0.45)
	var points: Array[Vector3] = []
	var sizes: Array[Vector2] = []
	# Drawn between the listed sizes, so that the back is one smooth curve.
	for i in 43:
		var at := i / 42.0
		var place := at * (shape.size() - 1)
		var from := mini(int(place), shape.size() - 2)
		var part := place - from
		var size := Vector2.ZERO
		for k in 2:
			size[k] = cubic_interpolate(shape[from][k], shape[from + 1][k], shape[maxi(from - 1, 0)][k], shape[mini(from + 2, shape.size() - 1)][k], part)
		points.append(Vector3(0, 0, long * 0.5 - body * (1.0 - at) - long * 0.16))
		sizes.append(size * long)
	var tall := 0.0
	for size in sizes:
		tall = maxf(tall, size.y)
	kit.body(points, sizes, paint[1], 20, _skin.bind(paint, long, tall))
	var fin: Color = (paint[1] as Color).lerp(paint[0], 0.5)
	var low_fin: Color = Color(0.72, 0.30, 0.13) if form == "trout" else fin.lightened(0.1)
	var tail := points[-1].z
	if form == "eel":
		_fin(kit, [Vector2(-long * 0.12, sizes[18].y * 0.8), Vector2(long * 0.10, sizes[28].y * 2.0), Vector2(long * 0.46, 0.0), Vector2(long * 0.2, sizes[30].y * 0.5)], fin)
		_fin(kit, [Vector2(-long * 0.02, -sizes[22].y * 0.8), Vector2(long * 0.15, -sizes[28].y * 2.0), Vector2(long * 0.46, 0.0), Vector2(long * 0.2, -sizes[30].y * 0.5)], fin)
	else:
		var spread := long * (0.12 if form in ["flathead", "sunfish"] else 0.14)
		var notch := long * (0.02 if form in ["trout", "flathead"] else 0.07)
		_fin(kit, [Vector2(tail - long * 0.01, sizes[-1].y * 0.7), Vector2(tail + long * 0.15, spread), Vector2(tail + long * 0.155 - notch, 0.0), Vector2(tail + long * 0.15, -spread), Vector2(tail - long * 0.01, -sizes[-1].y * 0.7)], fin)
		var broad := form == "sunfish"
		var back := long * (-0.20 if broad else -0.08)
		_fin(kit, [Vector2(back, tall * 0.75), Vector2(back + long * 0.05, tall + long * 0.075), Vector2(back + long * (0.34 if broad else 0.14), tall * 0.75 + long * (0.09 if broad else 0.03)), Vector2(back + long * (0.38 if broad else 0.15), tall * 0.45)], fin)
		_fin(kit, [Vector2(long * 0.10, -tall * 0.55), Vector2(long * 0.16, -tall * 0.6 - long * 0.07), Vector2(long * 0.24, -tall * 0.5 - long * 0.02), Vector2(long * 0.24, -tall * 0.25)], low_fin)
		if form in ["trout", "catfish", "flathead"]:
			_fin(kit, [Vector2(long * 0.18, tall * 0.55), Vector2(long * 0.235, tall * 0.62 + long * 0.025), Vector2(long * 0.225, tall * 0.35)], fin)
		for side: float in [-1.0, 1.0]:
			var root := Vector3(side * sizes[12].x * 0.85, -tall * 0.45, -long * 0.22)
			_flap(kit, root, root + Vector3(side * long * 0.07, -long * 0.05, long * 0.09), root + Vector3(side * long * 0.02, -long * 0.06, long * 0.11), low_fin)
			root = Vector3(side * sizes[20].x * 0.5, -tall * 0.85, long * 0.0)
			_flap(kit, root, root + Vector3(side * long * 0.04, -long * 0.05, long * 0.06), root + Vector3(0, -long * 0.03, long * 0.08), low_fin)
	var eye := long * (0.022 if form == "sunfish" else (0.009 if form in ["eel", "flathead"] else 0.014))
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * sizes[6].x * 0.88, sizes[6].y * 0.38, points[6].z)
		kit.of(MeshKit.SMOOTH, 0.8).ball(Vector3(eye * 0.5, eye, eye), at, Color(0.72, 0.60, 0.26))
		kit.ball(Vector3(eye * 0.45, eye * 0.6, eye * 0.6), at + Vector3(side * eye * 0.25, 0, 0), Color(0.02, 0.02, 0.02))
		if form == "sunfish":
			kit.of(MeshKit.SMOOTH).ball(Vector3(0.004, 0.026, 0.034) * long, Vector3(side * sizes[14].x * 0.98, sizes[14].y * 0.1, points[14].z), Color(0.05, 0.06, 0.07))
		if form in ["catfish", "flathead"]:
			var lip := Vector3(side * sizes[2].x * 0.8, 0, points[2].z)
			kit.of(MeshKit.SMOOTH).limb([lip, lip + Vector3(side * long * 0.08, -long * 0.02, long * 0.02), lip + Vector3(side * long * 0.11, -long * 0.06, long * 0.10)] as Array[Vector3], [long * 0.006, long * 0.004, long * 0.0015] as Array[float], paint[0], 5)
			kit.limb([lip + Vector3(-side * long * 0.03, -sizes[2].y * 0.7, long * 0.03), lip + Vector3(0, -long * 0.09, long * 0.06)] as Array[Vector3], [long * 0.004, long * 0.0015] as Array[float], paint[2], 5)
	var skin := kit.node()
	skin.scale = Vector3.ONE * 0.1
	var whole := Node3D.new()
	whole.add_child(skin)
	return whole


## The color of the skin at one point.
func _skin(at: Vector3, paint: Array, long: float, tall: float) -> Color:
	var up := at.y / tall
	var color: Color = (paint[1] as Color).lerp(paint[0], smoothstep(-0.05, 0.6, up)).lerp(paint[2], smoothstep(-0.3, -0.75, up))
	var along := at.z / long
	match String(kind["id"]):
		"brook_trout":
			var dots := sin(along * 95.0 + up * 3.0) * sin(up * 9.0 + along * 23.0)
			color = color.lerp(Color(0.78, 0.72, 0.42), smoothstep(0.45, 0.8, dots) * smoothstep(-0.4, -0.1, up) * 0.8)
		"flathead_catfish":
			color = color.darkened(0.35 * smoothstep(0.1, 0.7, sin(along * 31.0) * sin(up * 4.0 + along * 13.0)))
		"channel_catfish":
			color = color.darkened(0.4 * smoothstep(0.75, 0.95, sin(along * 47.0 + up * 5.0) * sin(up * 7.0)))
		"green_sunfish", "redbreast":
			color = color.darkened(0.22 * smoothstep(0.2, 0.9, sin(along * 48.0)) * smoothstep(-0.5, 0.2, up))
	# The edge of the gill cover curves back at its middle.
	var gill := along + 0.275 + 0.035 * up * up
	return color.darkened(0.45 * (1.0 - smoothstep(0.004, 0.014, absf(gill))) * smoothstep(0.75, 0.5, absf(up)))


## A thin fin standing upright along the body, from its corners as (z, y).
func _fin(kit: MeshKit, corners: Array, color: Color) -> void:
	var middle := Vector2.ZERO
	for corner: Vector2 in corners:
		middle += corner / corners.size()
	for i in corners.size():
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % corners.size()]
		_flap(kit, Vector3(0, middle.y, middle.x), Vector3(0, a.y, a.x), Vector3(0, b.y, b.x), color)


func _flap(kit: MeshKit, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	kit.of(MeshKit.SMOOTH, 0.3)
	kit.skin([PackedVector3Array([a, a.lerp(b, 0.5)]), PackedVector3Array([c, b])] as Array[PackedVector3Array], color, false, true)
