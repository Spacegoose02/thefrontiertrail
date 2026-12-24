class_name Builder
extends Node3D
## Puts up houses, sheds, fences and signs beside the road. Salem and Clifton
## Forge are both made from this.

const BRICK := Color(0.56, 0.29, 0.21)
const WHITE := Color(0.86, 0.84, 0.78)
const LOG := Color(0.42, 0.33, 0.24)
const BOARD := Color(0.50, 0.41, 0.31)
const STONE := Color(0.50, 0.48, 0.44)
const SHINGLE := Color(0.33, 0.28, 0.24)
const GLASS := Color(0.17, 0.21, 0.25)
const GREEN := Color(0.20, 0.29, 0.22)
const STOREY := 2.9

var world: World
var land: Land
var _solid := StaticBody3D.new()


func _init(into: World) -> void:
	world = into
	land = into.land
	_solid.name = "Walls"
	add_child(_solid)


## Puts up a house facing the road and returns the spot in front of its door.
## [param side] is 1 for the right of the road and -1 for the left.
## Looks: wall, roof, storeys, porch, logs, barn, chimneys, columns, sign.
func house(z: float, side: float, setback: float, size: Vector2, look: Dictionary) -> Vector3:
	var wide := size.x
	var deep := size.y
	var middle := land.by_road(z, side * (setback + deep * 0.5))
	var front := land.by_road(z, side * (setback - 1.6))
	middle.y = maxf(middle.y, front.y)
	var node := Node3D.new()
	node.transform = Transform3D(Basis(Vector3.UP, land.heading(z) - side * PI / 2.0), middle)
	add_child(node)
	world.keep_clear(middle, maxf(wide, deep) * 0.5 + 4.5)
	var apron := 4.4 if look.get("porch", false) else 1.2
	world.mow(node.transform * Vector3(0, 0, apron * 0.5 - 0.3), Vector2(wide + 1.0, deep + apron), node.rotation.y)

	var kit := MeshKit.new()
	var wall: Color = look.get("wall", BOARD)
	var storeys: int = look.get("storeys", 1)
	var tall := storeys * STOREY
	var rise: float = look.get("rise", deep * 0.36)
	var base := 0.25
	kit.box(Vector3(wide + 0.25, 2.6, deep + 0.25), Vector3(0, base - 1.3, 0), STONE)
	kit.box(Vector3(wide, tall, deep), Vector3(0, base + tall * 0.5, 0), wall)
	_gable_roof(kit, Vector3(wide, base + tall, deep), rise, wall, look.get("roof", SHINGLE))
	if look.get("logs", false):
		_logs(kit, wide, deep, base, tall)
	if look.get("barn", false):
		_barn_door(kit, deep, base)
	else:
		_openings(kit, wide, deep, base, storeys, look)
	for end in int(look.get("chimneys", 1)):
		var x := (wide * 0.5 + 0.32) * (1.0 if end == 0 else -1.0)
		var top := tall + rise + 1.0
		var stack: Color = look.get("stack", BRICK.darkened(0.12))
		kit.box(Vector3(0.65, top * 0.62, 1.5), Vector3(x, top * 0.31, 0), stack)
		kit.box(Vector3(0.6, top + base, 0.85), Vector3(x, (top + base) * 0.5, 0), stack)
	if look.get("porch", false):
		_porch(kit, wide, deep, base, storeys)
	if look.get("columns", false):
		_portico(kit, wide, deep, base, tall)
	node.add_child(kit.node())

	var shape := BoxShape3D.new()
	shape.size = Vector3(wide + 0.3, tall + 3.0, deep + 0.3)
	_wall(shape, node.transform * Transform3D(Basis.IDENTITY, Vector3(0, tall * 0.5, 0)))
	if look.has("sign"):
		var out := 0.12
		if look.get("porch", false):
			out = 1.95
		elif storeys == 1 and not look.get("barn", false):
			out = 0.6  # Hangs clear of the low eaves.
		sign_board(node, look["sign"], Vector3(0, base + 2.75, deep * 0.5 + out))
	return front


func _gable_roof(kit: MeshKit, at: Vector3, rise: float, wall: Color, roof: Color) -> void:
	var gable := PrismMesh.new()
	gable.size = Vector3(at.z, rise, at.x)
	kit.add(gable, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0, at.y + rise * 0.5, 0)), wall)
	var slope := Vector2(at.z * 0.5, rise).length()
	var tilt := atan2(rise, at.z * 0.5)
	for side: float in [-1.0, 1.0]:
		var turned := Basis(Vector3.RIGHT, tilt * side)
		var middle := Vector3(0, at.y + rise * 0.5, side * at.z * 0.25)
		middle += turned.y * 0.08 + turned.z * side * 0.18
		kit.box(Vector3(at.x + 0.7, 0.14, slope + 0.42), middle, roof, turned)


func _openings(
	kit: MeshKit, wide: float, deep: float, base: float, storeys: int, look: Dictionary
) -> void:
	var shutters: Color = look.get("shutters", GREEN)
	var trim: Color = look.get("trim", WHITE)
	var columns := maxi(3, int(wide / 2.6)) | 1
	for face: float in [1.0, -1.0]:
		var z := face * (deep * 0.5 + 0.02)
		for storey in storeys:
			for i in columns:
				var x := (float(i) - (columns - 1) * 0.5) * wide / columns
				if storey == 0 and i == columns / 2 and face > 0.0:
					kit.box(Vector3(1.35, 2.35, 0.08), Vector3(x, base + 1.17, z), trim)
					kit.box(Vector3(1.05, 2.15, 0.14), Vector3(x, base + 1.07, z), shutters)
					continue
				var y := base + storey * STOREY + 1.55
				kit.box(Vector3(1.05, 1.55, 0.07), Vector3(x, y, z), trim)
				kit.box(Vector3(0.85, 1.35, 0.12), Vector3(x, y, z), GLASS)
				kit.box(Vector3(0.05, 1.35, 0.15), Vector3(x, y, z), trim)
				kit.box(Vector3(0.85, 0.05, 0.15), Vector3(x, y, z), trim)
				if not look.get("logs", false):
					for s: float in [-1.0, 1.0]:
						kit.box(Vector3(0.38, 1.5, 0.08), Vector3(x + s * 0.74, y, z), shutters)


func _logs(kit: MeshKit, wide: float, deep: float, base: float, tall: float) -> void:
	var rows := int(tall / 0.36)
	for i in rows:
		var y := base + 0.18 + i * 0.36
		var tone := LOG.lightened(0.05 * (i % 3))
		var stick := 0.35 if i % 2 == 0 else 0.1
		for s: float in [-1.0, 1.0]:
			kit.box(Vector3(wide + stick * 2.0, 0.27, 0.12), Vector3(0, y, s * deep * 0.5), tone)
			kit.box(
				Vector3(0.12, 0.27, deep + 0.9 - stick * 2.0), Vector3(s * wide * 0.5, y, 0), tone
			)


func _barn_door(kit: MeshKit, deep: float, base: float) -> void:
	var z := deep * 0.5 + 0.04
	kit.box(Vector3(3.4, 2.7, 0.06), Vector3(0, base + 1.3, z), Color(0.10, 0.08, 0.06))
	for s: float in [-1.0, 1.0]:
		var at := Vector3(s * 2.55, base + 1.3, z + 0.06)
		kit.box(Vector3(1.65, 2.6, 0.1), at, BOARD.darkened(0.2))
		for tilt: float in [0.99, -0.99]:
			kit.box(Vector3(2.7, 0.14, 0.05), at + Vector3(0, 0, 0.07), BOARD, Basis(Vector3.BACK, tilt))
	kit.box(Vector3(1.2, 1.1, 0.08), Vector3(0, base + 3.6, z), Color(0.10, 0.08, 0.06))


func _porch(kit: MeshKit, wide: float, deep: float, base: float, storeys: int) -> void:
	var z := deep * 0.5 + 0.95
	kit.box(Vector3(wide, 0.5, 1.9), Vector3(0, base - 0.22, z), BOARD)
	for storey in storeys:
		var top := base + (storey + 1) * STOREY - 0.15
		if storey < storeys - 1:
			kit.box(Vector3(wide, 0.16, 1.9), Vector3(0, top + 0.05, z), WHITE)
			kit.box(Vector3(wide, 0.08, 0.08), Vector3(0, top + 1.0, z + 0.88), WHITE)
		var posts := maxi(3, int(wide / 2.8)) + 1
		for i in posts:
			var x := lerpf(-wide * 0.5 + 0.1, wide * 0.5 - 0.1, float(i) / (posts - 1))
			kit.box(Vector3(0.16, STOREY, 0.16), Vector3(x, top - STOREY * 0.5, z + 0.85), WHITE)
	kit.box(
		Vector3(wide + 0.4, 0.12, 2.3), Vector3(0, base + storeys * STOREY + 0.08, z), SHINGLE,
		Basis(Vector3.RIGHT, 0.16)
	)


func _portico(kit: MeshKit, wide: float, deep: float, base: float, tall: float) -> void:
	var z := deep * 0.5 + 1.5
	kit.box(Vector3(wide * 0.62, 0.5, 3.0), Vector3(0, base - 0.2, z), STONE)
	for i in 4:
		var x := lerpf(-wide * 0.27, wide * 0.27, i / 3.0)
		kit.cone(0.32, 0.26, tall, 10, Vector3(x, base + tall * 0.5, z + 1.1), WHITE)
	kit.box(Vector3(wide * 0.64, 0.5, 3.1), Vector3(0, base + tall + 0.2, z), WHITE)
	var pediment := PrismMesh.new()
	pediment.size = Vector3(wide * 0.64, 1.5, 3.1)
	kit.add(pediment, Transform3D(Basis.IDENTITY, Vector3(0, base + tall + 1.2, z)), WHITE)
	var top := base + tall + deep * 0.36
	kit.box(Vector3(2.0, 1.8, 2.0), Vector3(0, top + 0.5, 0), WHITE)
	kit.cone(0.95, 0.9, 1.7, 8, Vector3(0, top + 2.2, 0), WHITE)
	kit.ball(Vector3(1.05, 0.9, 1.05), Vector3(0, top + 3.0, 0), Color(0.30, 0.34, 0.34))
	kit.cone(0.05, 0.02, 1.4, 5, Vector3(0, top + 4.4, 0), SHINGLE)


## A painted board. [param at] is relative to [param holder], facing its front.
func sign_board(holder: Node3D, words: String, at: Vector3) -> void:
	var wide := words.length() * 0.21 + 0.5
	var kit := MeshKit.new()
	kit.box(Vector3(wide, 0.6, 0.07), at, Color(0.17, 0.20, 0.17))
	kit.box(Vector3(wide + 0.1, 0.7, 0.04), at + Vector3(0, 0, -0.02), WHITE)
	holder.add_child(kit.node())
	var label := Label3D.new()
	label.text = words
	label.font_size = 72
	label.pixel_size = 0.005
	label.outline_size = 0
	label.modulate = Color(0.93, 0.87, 0.70)
	label.position = at + Vector3(0, 0, 0.05)
	label.double_sided = false
	holder.add_child(label)


## A post with arms pointing along the roads. Each arm is [words, 1 for right or
## -1 for left], as seen by someone coming from the start.
## [param turn] angles the whole post toward the road.
func signpost(at: Vector3, turn: float, arms: Array) -> void:
	var node := Node3D.new()
	node.position = at
	node.rotation.y = turn
	add_child(node)
	var kit := MeshKit.new()
	kit.box(Vector3(0.16, 3.2, 0.16), Vector3(0, 1.3, 0), BOARD)
	node.add_child(kit.node())
	for i in arms.size():
		var arm := Node3D.new()
		arm.position.y = 2.6 - i * 0.62
		var way: float = arms[i][1]
		arm.rotation.y = way * 0.08
		node.add_child(arm)
		var words: String = arms[i][0]
		sign_board(arm, words, Vector3(way * (words.length() * 0.105 + 0.15), 0, 0.1))
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.3, 3.0, 0.3)
	_wall(shape, Transform3D(Basis.IDENTITY, at + Vector3.UP * 1.4))
	world.keep_clear(at, 4.0)


## A post and rail fence around a yard.
func yard(z: float, side: float, near: float, far: float, half: float) -> void:
	var kit := MeshKit.new()
	var corners: Array[Vector3] = [
		land.by_road(z - half, side * near), land.by_road(z - half, side * far),
		land.by_road(z + half, side * far), land.by_road(z + half, side * near),
		land.by_road(z - half, side * near),
	]
	for i in 4:
		var from := corners[i]
		var to := corners[i + 1]
		var parts := maxi(1, int(from.distance_to(to) / 2.6))
		for part in parts:
			var a := from.lerp(to, float(part) / parts)
			var b := from.lerp(to, float(part + 1) / parts)
			a = land.on_ground(a.x, a.z)
			b = land.on_ground(b.x, b.z)
			kit.box(Vector3(0.16, 1.9, 0.16), a + Vector3.UP * 0.5, BOARD)
			var turned := Basis.looking_at(b - a, Vector3.UP)
			for rail: float in [0.55, 1.15]:
				kit.box(
					Vector3(0.07, 0.15, a.distance_to(b)), (a + b) * 0.5 + Vector3.UP * rail,
					BOARD.lightened(0.05), turned
				)
			var shape := BoxShape3D.new()
			shape.size = Vector3(0.2, 1.6, a.distance_to(b))
			_wall(shape, Transform3D(turned, (a + b) * 0.5 + Vector3.UP * 0.7))
	add_child(kit.node())
	world.keep_clear(land.by_road(z, side * (near + far) * 0.5), maxf(half, (far - near) * 0.5) + 3.0)


## A plank bridge on posts across the river, level with the banks.
func bridge(z: float) -> void:
	var node := Node3D.new()
	node.position = Vector3(land.river_x(z), land.place.river_level + 1.78, z)
	node.rotation.y = land.heading(z)
	add_child(node)
	world.keep_clear(node.position, land.place.river_width * 0.5 + 9.0)
	var long := land.place.river_width + 13.0
	var kit := MeshKit.new()
	var planks := int(long / 0.42)
	for i in planks:
		var x := (i + 0.5) * long / planks - long * 0.5
		kit.box(Vector3(0.38, 0.1, 3.0), Vector3(x, -0.05, 0), BOARD.darkened(0.05 * (i * 7 % 4)))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(long, 0.28, 0.24), Vector3(0, -0.24, side * 1.2), BOARD.darkened(0.25))
		kit.box(Vector3(long, 0.11, 0.09), Vector3(0, 1.0, side * 1.45), BOARD)
		kit.box(Vector3(long, 0.09, 0.07), Vector3(0, 0.55, side * 1.45), BOARD)
		for i in 9:
			var x := lerpf(-long * 0.5 + 0.1, long * 0.5 - 0.1, i / 8.0)
			kit.box(Vector3(0.14, 1.15, 0.14), Vector3(x, 0.5, side * 1.45), BOARD.darkened(0.1))
			if i % 2 == 0:
				kit.box(Vector3(0.3, 4.4, 0.3), Vector3(x, -2.3, side * 1.2), BOARD.darkened(0.3))
		var rail := BoxShape3D.new()
		rail.size = Vector3(long, 1.4, 0.15)
		_wall(rail, node.transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.6, side * 1.45)))
	node.add_child(kit.node())
	var deck := BoxShape3D.new()
	deck.size = Vector3(long, 0.4, 3.0)
	_wall(deck, node.transform * Transform3D(Basis.IDENTITY, Vector3(0, -0.2, 0)))


## Someone standing beside the road, facing it. Returns where they stand.
func person(z: float, aside: float, look: Dictionary) -> Vector3:
	var at := land.by_road(z, aside)
	var body := People.figure(look)
	body.position = at
	body.rotation.y = signf(aside) * PI / 2.0 + float(look.get("turn", 0.0))
	add_child(body)
	var shape := CylinderShape3D.new()
	shape.radius = 0.3
	shape.height = 1.7
	_wall(shape, Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.85))
	return at


## The home you build, with a woodpile and a lit hearth.
func cabin(z: float, side: float, setback: float) -> void:
	house(z, side, setback, Vector2(7.0, 5.5), {"wall": LOG, "logs": true, "stack": STONE, "porch": true})
	var kit := MeshKit.new()
	var pile := land.by_road(z + 6.0, side * (setback + 2.0))
	for row in 3:
		for i in 5 - row:
			kit.cone(
				0.14, 0.14, 1.3, 7, pile + Vector3(0, 0.14 + row * 0.24, (i + row * 0.5) * 0.28),
				LOG.lightened(0.06 * (i % 3)), Basis(Vector3.BACK, PI / 2.0)
			)
	add_child(kit.node())
	var chimney := land.by_road(z, side * (setback + 2.75))
	# The house puts its chimney at its own right-hand end.
	chimney += Vector3(0, 6.6, -side * 3.8).rotated(Vector3.UP, land.heading(z))
	_smoke(self, chimney, 0.6)


func _smoke(holder: Node3D, at: Vector3, size: float) -> void:
	var puff := SphereMesh.new()
	puff.radius = 0.5
	puff.height = 1.0
	puff.radial_segments = 8
	puff.rings = 4
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.45, 0.43, 0.41, 0.32)
	grey.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grey.vertex_color_use_as_albedo = true
	grey.roughness = 1.0
	puff.material = grey
	var smoke := CPUParticles3D.new()
	smoke.mesh = puff
	smoke.amount = 26
	smoke.lifetime = 9.0
	smoke.preprocess = 9.0
	smoke.position = at
	smoke.direction = Vector3(0.25, 1.0, 0.1)
	smoke.spread = 9.0
	smoke.gravity = Vector3(0.12, 0.05, 0.04)
	smoke.initial_velocity_min = 1.0
	smoke.initial_velocity_max = 1.7
	smoke.scale_amount_min = size
	smoke.scale_amount_max = size * 1.8
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(1.0, 1.0))
	smoke.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	smoke.color_ramp = fade
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(smoke)


func _wall(shape: Shape3D, stand: Transform3D) -> void:
	var holder := CollisionShape3D.new()
	holder.shape = shape
	holder.transform = stand
	_solid.add_child(holder)
