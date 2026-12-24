class_name Crops
## The shapes of what you grow. Each is one plant, to be repeated over a field.

const SPRIG_BUSH := 0
const SPRIG_FINE := 1
const SPRIG_BROAD := 2

static var _paint: ShaderMaterial

var _surface := SurfaceTool.new()
var _luck := RandomNumberGenerator.new()


func _init(luck: int) -> void:
	_luck.seed = luck
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)


## One corn plant, two meters tall and a little more.
static func corn(ripe: bool) -> ArrayMesh:
	var plant := Crops.new(3)
	var green := Color(0.62, 0.52, 0.32) if ripe else Color(0.33, 0.45, 0.17)
	plant._stem(Vector3.ZERO, Vector3(0.03, 2.1, 0.02), 0.019, 0.008, green.lerp(Color(0.52, 0.52, 0.28), 0.4))
	for i in 11:
		var share := i / 10.0
		var at := Vector3(0.03 * share, 0.22 + share * 1.55, 0.02 * share)
		var side := i * PI + plant._luck.randf_range(-0.5, 0.5)
		var long := lerpf(0.75, 0.98, sin(share * PI)) * (0.8 if i > 8 else 1.0)
		var drop := plant._luck.randf_range(1.9, 2.6) + (0.45 if ripe else 0.0)
		plant._blade(at, side, long, 0.092, plant._luck.randf_range(0.35, 0.6), drop,
			green.lightened(plant._luck.randf() * 0.1).lerp(Color(0.55, 0.48, 0.26), 0.45 * (1.0 - share) * (1.0 - share)))
	for i in 9:
		plant._blade(Vector3(0.03, 2.05 + i * 0.012, 0.02), i * 2.4, 0.30, 0.014, 0.12 + 0.05 * i, 0.5 + 0.12 * i,
			Color(0.68, 0.58, 0.34), 3)
	for ear in 2:
		var foot := Vector3(0.02, 0.92 + ear * 0.22, 0.01)
		var lean := Vector3(sin(ear * PI + 0.4) * 0.12, 0.27, cos(ear * PI + 0.4) * 0.12)
		var husk := Color(0.70, 0.60, 0.38) if ripe else Color(0.45, 0.55, 0.26)
		plant._stem(foot, foot + lean * 0.55, 0.018, 0.036, husk)
		plant._stem(foot + lean * 0.55, foot + lean * 1.1, 0.036, 0.008, husk)
		plant._blade(foot + lean * 1.05, ear * PI + 0.4, 0.12, 0.03, 0.4, 2.4, Color(0.42, 0.22, 0.12), 3)
	return plant._finish()


## A tuft of wheat, a meter tall.
static func wheat(ripe: bool) -> ArrayMesh:
	var plant := Crops.new(5)
	var tone := Color(0.74, 0.60, 0.34) if ripe else Color(0.34, 0.47, 0.19)
	for i in 6:
		var turn := i * 1.05 + plant._luck.randf_range(-0.3, 0.3)
		var foot := Vector3(sin(turn), 0.0, cos(turn)) * plant._luck.randf_range(0.02, 0.10)
		var top := foot * 2.0 + Vector3.UP * plant._luck.randf_range(0.80, 0.94)
		var stalk := tone.lerp(Color(0.62, 0.58, 0.32), 0.3)
		plant._blade(foot, turn, top.y, 0.009, 0.05, 0.22 if ripe else 0.12, stalk, 2)
		# A full head nods when it is ripe.
		var from := foot + Vector3(sin(turn), 0.0, cos(turn)) * top.y * (0.135 if ripe else 0.085) + Vector3.UP * top.y * 0.985
		var nod := Vector3(sin(turn), 0.0, cos(turn)) * (0.07 if ripe else 0.02)
		plant._stem(from, from + Vector3.UP * 0.05 + nod * 0.5, 0.004, 0.011, tone, 4)
		plant._stem(from + Vector3.UP * 0.05 + nod * 0.5, from + Vector3.UP * 0.10 + nod * 1.4, 0.011, 0.003, tone, 4)
		plant._blade(foot + Vector3.UP * 0.12, turn + 2.0, 0.42, 0.014, 0.25, 1.9, tone.darkened(0.08), 3)
	return plant._finish()


## A pumpkin plant: broad leaves held up off a trailing vine.
static func vine() -> ArrayMesh:
	var plant := Crops.new(9)
	var green := Color(0.28, 0.40, 0.17)
	for i in 9:
		var turn := i * 2.4
		var far := 0.10 + 0.045 * i
		var foot := Vector3(sin(turn), 0.0, cos(turn)) * far
		var top := foot + Vector3(0.03, plant._luck.randf_range(0.14, 0.30), 0.02)
		plant._stem(foot, top, 0.006, 0.005, green.lightened(0.15), 3)
		# Five short blades round one point make a lobed leaf.
		for lobe in 5:
			plant._blade(top, turn + (lobe - 2) * 0.72, 0.17 - 0.02 * absf(lobe - 2), 0.13, 1.25, 1.95, green.lightened(0.03 * (i % 3)), 3)
	return plant._finish()


## A cabbage, with loose leaves outside and a tight head.
static func cabbage() -> ArrayMesh:
	var plant := Crops.new(12)
	for i in 14:
		var share := i / 13.0
		plant._blade(Vector3.UP * 0.03, i * 2.4, lerpf(0.34, 0.20, share), lerpf(0.27, 0.22, share), lerpf(1.15, 0.45, share),
			lerpf(1.5, -1.1, share), Color(0.42, 0.53, 0.42).lerp(Color(0.60, 0.68, 0.46), share), 4)
	return plant._finish()


## A bush about half a meter tall made of sprigs: potatoes, beans and weeds.
static func bush(kind: int, tone: Color, sprigs := 7) -> ArrayMesh:
	var plant := Crops.new(20 + kind)
	for i in sprigs:
		var turn := i * 2.4
		var lean := 0.12 + 0.75 * i / sprigs
		var way := Vector3(sin(turn) * sin(lean), cos(lean), cos(turn) * sin(lean))
		plant._sprig(way * 0.02, way, turn, plant._luck.randf_range(0.42, 0.55), kind, tone.lightened(plant._luck.randf() * 0.08))
	return plant._finish()


## Beans climbing a pole, a meter and a half tall.
static func climber() -> ArrayMesh:
	var plant := Crops.new(31)
	for i in 16:
		var turn := i * 2.4
		var way := Vector3(sin(turn) * 0.9, 0.45, cos(turn) * 0.9).normalized()
		plant._sprig(Vector3.UP * (0.05 + i * 0.085), way, turn, 0.30, SPRIG_BROAD, Color(0.31, 0.43, 0.18).lightened(plant._luck.randf() * 0.08))
	return plant._finish()


## A leaf like a strap, folded along its rib. It leaves the stem at the angle
## [param rise] from upright and has bent to [param drop] by its tip.
func _blade(at: Vector3, turn: float, long: float, wide: float, rise: float, drop: float, tone: Color, parts := 6) -> void:
	var out := Vector3(sin(turn), 0.0, cos(turn))
	var side := Vector3(cos(turn), 0.0, -sin(turn))
	var rows: Array[Array] = []
	var here := at
	for i in parts + 1:
		var share := float(i) / parts
		var bend := lerpf(rise, drop, share * share * 0.6 + share * 0.4)
		var way := out * sin(bend) + Vector3.UP * cos(bend)
		var over := side.cross(way)
		var half := wide * 0.5 * minf(0.45 + share * 3.0, 1.0) * sqrt(maxf(1.0 - pow(share, 2.4), 0.0))
		rows.append([here - side * half + over * half * 0.35, here, here + side * half + over * half * 0.35,
			(over - side * 0.4).normalized(), over, (over + side * 0.4).normalized(), share])
		here += way * long / parts
	for i in parts:
		for half in 2:
			var a := rows[i]
			var b := rows[i + 1]
			for corner: Array in [[a, half], [b, half], [b, half + 1], [a, half], [b, half + 1], [a, half + 1]]:
				_point(corner[0][corner[1]], corner[0][corner[1] + 3], Vector2(corner[1] * 0.5, corner[0][6]), -1.0,
					Color(tone, corner[0][6]))


func _stem(from: Vector3, to: Vector3, thick: float, thin: float, tone: Color, sides := 5) -> void:
	var way := (to - from).normalized()
	var right := way.cross(Vector3.FORWARD).normalized()
	var front := right.cross(way)
	for i in sides:
		var a := right * cos(TAU * i / sides) + front * sin(TAU * i / sides)
		var b := right * cos(TAU * (i + 1) / sides) + front * sin(TAU * (i + 1) / sides)
		for corner: Array in [[from, thick, a], [to, thin, a], [to, thin, b], [from, thick, a], [to, thin, b], [from, thick, b]]:
			_point(corner[0] + corner[2] * corner[1], corner[2], Vector2(0.2, 0.4), -1.0, Color(tone, 0.0))


## A picture of a sprig on a card that grows out along [param way].
func _sprig(at: Vector3, way: Vector3, turn: float, long: float, kind: int, tone: Color) -> void:
	var side := way.cross(Vector3(sin(turn + 0.6), 0.3, cos(turn + 0.6))).normalized() * long * 0.5
	var over := side.normalized().cross(way)
	if over.y < 0.0:
		over = -over
	for corner: Vector2 in [Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1)]:
		_point(at + side * (corner.x * 2.0 - 1.0) + way * long * (1.0 - corner.y), (over + way * 0.5).normalized(), corner, kind,
			Color(tone, 1.0 - corner.y))


func _point(at: Vector3, normal: Vector3, uv: Vector2, sprig: float, color: Color) -> void:
	_surface.set_color(color)
	_surface.set_normal(normal)
	_surface.set_uv(uv)
	_surface.set_uv2(Vector2(sprig, 0.0))
	_surface.add_vertex(at)


func _finish() -> ArrayMesh:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://shaders/crop.gdshader")
		_paint.set_shader_parameter("sprigs", preload("res://art/textures/leaves.png"))
	_surface.index()
	_surface.set_material(_paint)
	return _surface.commit()
