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
## Height of the floor inside a building, above the ground it stands on.
const FLOOR := 0.29
const DOOR := Vector2(1.2, 2.2)
const BARN_DOOR := Vector2(3.4, 2.7)
const WINDOW := Vector2(0.85, 1.35)

var world: World
var land: Land
## The buildings you can walk into.
var rooms: Array[Room] = []
## Your own land, when it is here.
var homeplace: Homeplace
## The smoke from your own chimney.
var chimney_smoke: Node3D
var _solid := StaticBody3D.new()


func _init(into: World) -> void:
	world = into
	land = into.land
	_solid.name = "Walls"
	add_child(_solid)


## Puts up a house facing the road and returns the spot in front of its door.
## [param side] is 1 for the right of the road and -1 for the left.
## Looks: wall, roof, storeys, porch, logs, barn, chimneys, columns, sign, and
## inside, which names a kind of [Room] and leaves the door open.
func house(z: float, side: float, setback: float, size: Vector2, look: Dictionary) -> Vector3:
	var wide := size.x
	var deep := size.y
	var middle := land.by_road(z, side * (setback + deep * 0.5))
	var front := land.by_road(z, side * (setback - 1.6))
	middle.y = maxf(middle.y, front.y)
	var turned := Basis(Vector3.UP, land.heading(z) - side * PI / 2.0)
	var inside: String = look.get("inside", "")
	if inside != "":
		# No hump in the ground may come up through the floor.
		for x: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
			for back: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
				var under := middle + turned * Vector3(x * wide, 0, back * deep)
				middle.y = maxf(middle.y, land.height(under.x, under.z) - 0.1)
	var node := Node3D.new()
	node.transform = Transform3D(turned, middle)
	add_child(node)
	world.keep_clear(middle, maxf(wide, deep) * 0.5 + 4.5)
	var apron := 4.4 if look.get("porch", false) else 1.2
	world.mow(node.transform * Vector3(0, 0, apron * 0.5 - 0.3), Vector2(wide + 1.0, deep + apron), node.rotation.y)

	var kit := MeshKit.new()
	var wall_color: Color = look.get("wall", BOARD)
	var storeys: int = look.get("storeys", 1)
	var tall := storeys * STOREY
	var rise: float = look.get("rise", deep * 0.36)
	var base := 0.25
	kit.box(Vector3(wide + 0.25, 2.6, deep + 0.25), Vector3(0, base - 1.3, 0), STONE)
	if inside == "":
		kit.box(Vector3(wide, tall, deep), Vector3(0, base + tall * 0.5, 0), wall_color)
	else:
		_hollow(kit, node, wide, deep, base, storeys, wall_color, look)
	_gable_roof(kit, Vector3(wide, base + tall, deep), rise, wall_color, look.get("roof", SHINGLE))
	if look.get("logs", false):
		_logs(kit, wide, deep, base, tall, _holes(wide, base, look, true), _holes(wide, base, look, false))
	if look.get("barn", false):
		_barn_door(kit, deep, base, inside != "")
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
	node.add_child(kit.node(MeshKit.weathered()))

	if inside == "":
		var shape := BoxShape3D.new()
		shape.size = Vector3(wide + 0.3, tall + 3.0, deep + 0.3)
		wall(shape, node.transform * Transform3D(Basis.IDENTITY, Vector3(0, tall * 0.5, 0)))
	else:
		_way_in(node, wide, deep, look)
		var place := Room.new(self, inside, node, Vector2(wide - 0.4, deep - 0.4), FLOOR)
		place.furnish(int(look.get("chimneys", 1)) > 0 and inside != "smithy")
		rooms.append(place)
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
		kit.box(Vector3(at.x + 0.7, 0.14, slope + 0.42), middle, MeshKit.snowy(roof), turned)


## How many bays of doors and windows a wall has.
static func _bays(wide: float) -> int:
	return maxi(3, int(wide / 2.6)) | 1


## The openings in the ground floor of the front or the back wall. Only for
## buildings you can enter, since the others are solid.
func _holes(wide: float, base: float, look: Dictionary, front: bool) -> Array[Rect2]:
	var holes: Array[Rect2] = []
	if not look.has("inside"):
		return holes
	if look.get("barn", false):
		if front:
			holes.append(Rect2(-BARN_DOOR.x * 0.5, base, BARN_DOOR.x, BARN_DOOR.y))
		return holes
	var bays := _bays(wide)
	for i in bays:
		if front and i == bays / 2:
			holes.append(Rect2(-DOOR.x * 0.5, base, DOOR.x, DOOR.y))
		else:
			var x := (float(i) - (bays - 1) * 0.5) * wide / bays
			holes.append(Rect2(x - WINDOW.x * 0.5, base + 1.55 - WINDOW.y * 0.5, WINDOW.x, WINDOW.y))
	return holes


## The parts of a wall at height [param y] that no opening cuts, as [from, to].
static func _solid_parts(long: float, y: float, holes: Array[Rect2]) -> Array[Vector2]:
	var parts: Array[Vector2] = []
	var from := -long * 0.5
	for hole in holes:
		if y > hole.position.y and y < hole.end.y:
			parts.append(Vector2(from, hole.position.x))
			from = hole.end.x
	parts.append(Vector2(from, long * 0.5))
	return parts


## A wall across the front or back with its openings left out.
static func _pierced(kit: MeshKit, long: float, base: float, z: float, thick: float, holes: Array[Rect2], color: Color) -> void:
	var levels: Array[float] = [base, base + STOREY]
	for hole in holes:
		for y: float in [hole.position.y, hole.end.y]:
			if not levels.has(y):
				levels.append(y)
	levels.sort()
	for i in levels.size() - 1:
		var tall := levels[i + 1] - levels[i]
		var y := levels[i] + tall * 0.5
		for part in _solid_parts(long, y, holes):
			kit.box(Vector3(part.y - part.x, tall, thick), Vector3((part.x + part.y) * 0.5, y, z), color)


## Walls, floor and ceiling around a room, with a solid upper storey if there is one.
func _hollow(kit: MeshKit, node: Node3D, wide: float, deep: float, base: float, storeys: int, color: Color, look: Dictionary) -> void:
	var rough: bool = look.get("logs", false) or look.get("barn", false)
	var lining := color.darkened(0.12) if rough else Room.PLASTER
	for face: float in [1.0, -1.0]:
		var holes := _holes(wide, base, look, face > 0.0)
		_pierced(kit, wide, base, face * (deep * 0.5 - 0.06), 0.12, holes, color)
		_pierced(kit, wide - 0.3, base, face * (deep * 0.5 - 0.16), 0.08, holes, lining)
		kit.box(Vector3(0.12, STOREY, deep), Vector3(face * (wide * 0.5 - 0.06), base + STOREY * 0.5, 0), color)
		kit.box(Vector3(0.08, STOREY, deep - 0.3), Vector3(face * (wide * 0.5 - 0.16), base + STOREY * 0.5, 0), lining)
		if not rough:
			kit.box(Vector3(0.03, 0.18, deep - 0.4), Vector3(face * (wide * 0.5 - 0.21), FLOOR + 0.09, 0), Room.DARK_WOOD)
	if storeys > 1:
		var above := (storeys - 1) * STOREY
		kit.box(Vector3(wide, above, deep), Vector3(0, base + STOREY + above * 0.5, 0), color)
	var planks := int(wide / 0.34)
	for i in planks:
		var x := (i + 0.5) * wide / planks - wide * 0.5
		kit.box(Vector3(wide / planks - 0.012, 0.04, deep - 0.2), Vector3(x, FLOOR - 0.02, 0), BOARD.darkened(0.06 * (i * 7 % 4)))
	kit.box(Vector3(wide - 0.2, 0.04, deep - 0.2), Vector3(0, base + STOREY - 0.02, 0), BOARD.darkened(0.1))
	for i in int(wide / 1.3):
		kit.box(Vector3(0.14, 0.18, deep - 0.3), Vector3((i + 0.5) * 1.3 - int(wide / 1.3) * 0.65, base + STOREY - 0.13, 0), Room.DARK_WOOD.lightened(0.05))

	var glass := MeshKit.new()
	for face: float in [1.0, -1.0]:
		for hole in _holes(wide, base, look, face > 0.0):
			if hole.position.y > base:
				var middle := hole.get_center()
				glass.box(Vector3(hole.size.x, hole.size.y, 0.015), Vector3(middle.x, middle.y, face * (deep * 0.5 - 0.08)), Color.WHITE)
	if look.get("barn", false):
		return
	var pane := StandardMaterial3D.new()
	pane.albedo_color = Color(0.55, 0.66, 0.74, 0.20)
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.roughness = 0.12
	var panes := glass.node(pane)
	panes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(panes)


## Everything you bump into or walk on, and the steps up to the door.
func _way_in(node: Node3D, wide: float, deep: float, look: Dictionary) -> void:
	var door: float = BARN_DOOR.x if look.get("barn", false) else DOOR.x
	var beside := (wide - door) * 0.5
	for box: Array in [
		[Vector3(0.3, 3.4, deep + 0.1), Vector3(-wide * 0.5 + 0.1, 1.5, 0)],
		[Vector3(0.3, 3.4, deep + 0.1), Vector3(wide * 0.5 - 0.1, 1.5, 0)],
		[Vector3(wide, 3.4, 0.3), Vector3(0, 1.5, -deep * 0.5 + 0.1)],
		[Vector3(beside, 3.4, 0.3), Vector3(-(door + beside) * 0.5, 1.5, deep * 0.5 - 0.1)],
		[Vector3(beside, 3.4, 0.3), Vector3((door + beside) * 0.5, 1.5, deep * 0.5 - 0.1)],
		[Vector3(wide, 1.0, deep - 0.2), Vector3(0, FLOOR - 0.5, 0)],
	]:
		var shape := BoxShape3D.new()
		shape.size = box[0]
		wall(shape, node.transform * Transform3D(Basis.IDENTITY, box[1]))
	var edge := deep * 0.5
	var ramp := door + 0.6
	if look.get("porch", false):
		edge += 1.9
		ramp = wide
	elif look.get("columns", false):
		edge += 3.0
		ramp = wide * 0.62
	if edge > deep * 0.5:
		var deck := BoxShape3D.new()
		deck.size = Vector3(ramp, 1.0, edge - deep * 0.5 - 0.1)
		wall(deck, node.transform * Transform3D(Basis.IDENTITY, Vector3(0, FLOOR - 0.5, (edge + deep * 0.5) * 0.5 - 0.05)))
	var foot := node.transform * Vector3(0, 0, edge + 0.8)
	var drop := maxf(node.position.y + FLOOR - land.height(foot.x, foot.z), 0.1)
	var run := maxf(drop * 2.0, 0.5)
	var wedge := ConvexPolygonShape3D.new()
	# Its level top reaches under the floor, so there is no edge to catch your feet.
	var points := PackedVector3Array()
	for x: float in [-ramp * 0.5, ramp * 0.5]:
		points.append_array([
			Vector3(x, FLOOR, edge - 0.4), Vector3(x, FLOOR, edge), Vector3(x, FLOOR - drop - 0.05, edge + run),
			Vector3(x, FLOOR - drop - 0.6, edge + run), Vector3(x, FLOOR - drop - 0.6, edge - 0.4),
		])
	wedge.points = points
	wall(wedge, node.transform)
	var steps := MeshKit.new()
	var count := maxi(1, int(ceilf(drop / 0.19)) - 1)
	var broad := door + 0.6
	for i in count:
		var top := FLOOR - drop * (i + 1) / (count + 1)
		var out := run * (i + 1) / (count + 1)
		steps.box(Vector3(broad, 0.8, 0.02 + out), Vector3(0, top - 0.4, edge + out * 0.5), STONE.lightened(0.04 * i))
	node.add_child(steps.node())


func _openings(
	kit: MeshKit, wide: float, deep: float, base: float, storeys: int, look: Dictionary
) -> void:
	var shutters: Color = look.get("shutters", GREEN)
	var trim: Color = look.get("trim", WHITE)
	var columns := _bays(wide)
	var enters := look.has("inside")
	for face: float in [1.0, -1.0]:
		var z := face * (deep * 0.5 + 0.02)
		for storey in storeys:
			for i in columns:
				var x := (float(i) - (columns - 1) * 0.5) * wide / columns
				if enters and storey == 0:
					_open_bay(kit, x, base, z, face, i == columns / 2 and face > 0.0, trim, shutters, look)
					continue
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


## The frame of an open doorway or a window you can see through.
func _open_bay(
	kit: MeshKit, x: float, base: float, z: float, face: float, door: bool,
	trim: Color, shutters: Color, look: Dictionary
) -> void:
	var size := DOOR if door else WINDOW
	var y := base + (size.y * 0.5 if door else 1.55)
	var deep := 0.30
	var at := z - face * 0.11
	for s: float in [-1.0, 1.0]:
		kit.box(Vector3(0.10, size.y + 0.1, deep), Vector3(x + s * (size.x * 0.5 + 0.03), y, at), trim)
	kit.box(Vector3(size.x + 0.16, 0.10, deep), Vector3(x, y + size.y * 0.5 + 0.03, at), trim)
	if door:
		# The door stands open against the inside wall.
		var turned := Basis(Vector3.UP, 1.75)
		var hinge := Vector3(x - size.x * 0.5 - 0.02, y, z - 0.28)
		kit.box(Vector3(size.x - 0.06, size.y - 0.06, 0.06), hinge + turned * Vector3(size.x * 0.5, 0, 0), shutters, turned)
		return
	kit.box(Vector3(size.x + 0.16, 0.10, deep + 0.08), Vector3(x, y - size.y * 0.5 - 0.03, at), trim)
	kit.box(Vector3(0.04, size.y, 0.05), Vector3(x, y, z - face * 0.10), trim)
	kit.box(Vector3(size.x, 0.04, 0.05), Vector3(x, y, z - face * 0.10), trim)
	if not look.get("logs", false):
		for s: float in [-1.0, 1.0]:
			kit.box(Vector3(0.38, 1.5, 0.08), Vector3(x + s * 0.74, y, z), shutters)


func _logs(
	kit: MeshKit, wide: float, deep: float, base: float, tall: float,
	front: Array[Rect2], back: Array[Rect2]
) -> void:
	var rows := int(tall / 0.36)
	for i in rows:
		var y := base + 0.18 + i * 0.36
		var tone := LOG.lightened(0.05 * (i % 3))
		var stick := 0.35 if i % 2 == 0 else 0.1
		for s: float in [-1.0, 1.0]:
			for part in _solid_parts(wide + stick * 2.0, y, front if s > 0.0 else back):
				kit.box(Vector3(part.y - part.x, 0.27, 0.12), Vector3((part.x + part.y) * 0.5, y, s * deep * 0.5), tone)
			kit.box(
				Vector3(0.12, 0.27, deep + 0.9 - stick * 2.0), Vector3(s * wide * 0.5, y, 0), tone
			)


func _barn_door(kit: MeshKit, deep: float, base: float, open: bool) -> void:
	var z := deep * 0.5 + 0.04
	if not open:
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
		# An even number, so that none stands in front of the door.
		var posts := (maxi(3, int(wide / 2.8)) | 1) + 1
		for i in posts:
			var x := lerpf(-wide * 0.5 + 0.1, wide * 0.5 - 0.1, float(i) / (posts - 1))
			kit.box(Vector3(0.16, STOREY, 0.16), Vector3(x, top - STOREY * 0.5, z + 0.85), WHITE)
	kit.box(
		Vector3(wide + 0.4, 0.12, 2.3), Vector3(0, base + storeys * STOREY + 0.08, z), MeshKit.snowy(SHINGLE),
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
	wall(shape, Transform3D(Basis.IDENTITY, at + Vector3.UP * 1.4))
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
			wall(shape, Transform3D(turned, (a + b) * 0.5 + Vector3.UP * 0.7))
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
		wall(rail, node.transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.6, side * 1.45)))
	node.add_child(kit.node())
	var deck := BoxShape3D.new()
	deck.size = Vector3(long, 0.4, 3.0)
	wall(deck, node.transform * Transform3D(Basis.IDENTITY, Vector3(0, -0.2, 0)))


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
	wall(shape, Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.85))
	return at


## Someone walking up and down, by way of points given as [along the road, aside].
func walker(points: Array[Vector2], look: Dictionary) -> void:
	var path: Array[Vector3] = []
	for point in points:
		path.append(land.by_road(point.x, point.y))
	var body := People.figure(look)
	add_child(body)
	body.stroll(land, path)


## The home you build, with a lit hearth.
## Your own house: 0 for the first cabin, 1 with a second room, and 2 for the
## farmhouse. The new end is the one away from the chimney.
func cabin(z: float, side: float, setback: float, grown := 0) -> void:
	var size: Vector2 = [Vector2(7.0, 5.5), Vector2(9.6, 5.5), Vector2(9.6, 8.0)][grown]
	if grown > 0:
		z -= side * (size.x - 7.0) * 0.5
	if grown == 2:
		house(z, side, setback, size, {"wall": WHITE, "storeys": 2, "porch": true, "inside": "home"})
	else:
		house(z, side, setback, size, {"wall": LOG, "logs": true, "stack": STONE, "porch": true, "inside": "home"})
	var chimney := land.by_road(z, side * (setback + size.y * 0.5))
	# The house puts its chimney at its own right-hand end.
	chimney += Vector3(0, 11.0 if grown == 2 else 6.6, side * (size.x * 0.5 + 0.32)).rotated(Vector3.UP, land.heading(z))
	chimney_smoke = _smoke(self, chimney, 0.6)


## The room you are standing in, or null outdoors.
func room_at(at: Vector3) -> Room:
	for one in rooms:
		if one.holds(at):
			return one
	return null


func room(kind: String) -> Room:
	for one in rooms:
		if one.kind == kind:
			return one
	return null


static func _smoke(holder: Node3D, at: Vector3, size: float) -> Node3D:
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
	return smoke


## A burning campfire. Free it when the fire goes out.
static func campfire(at: Vector3) -> Node3D:
	var node := flames(at, 1.0)
	var kit := MeshKit.new()
	for i in 8:
		kit.ball(Vector3(0.16, 0.13, 0.16), Vector3(cos(i * 0.785) * 0.5, 0.06, sin(i * 0.785) * 0.5), STONE)
	for i in 3:
		kit.cone(0.05, 0.05, 0.8, 6, Vector3.UP * 0.12, Color(0.14, 0.10, 0.08), Basis(Vector3.UP, i * 1.05) * Basis(Vector3.RIGHT, 1.45))
	node.add_child(kit.node())
	return node


## Flames, their light and their smoke, [param size] times as big as a campfire's.
static func flames(at: Vector3, size: float) -> Node3D:
	var node := Node3D.new()
	node.position = at
	var fire := StandardMaterial3D.new()
	fire.albedo_color = Color(1.0, 0.5, 0.15)
	fire.emission_enabled = true
	fire.emission = Color(1.0, 0.42, 0.1)
	fire.emission_energy_multiplier = 2.6
	var kit := MeshKit.new()
	for i in 4:
		kit.cone(0.09 * size, 0.0, (0.42 + 0.08 * i) * size, 5, Vector3(cos(i * 1.6) * 0.1, 0.32, sin(i * 1.6) * 0.1) * size, Color.WHITE)
	node.add_child(kit.node(fire))
	var light := OmniLight3D.new()
	light.position = Vector3.UP * 0.9 * size
	light.light_color = Color(1.0, 0.58, 0.28)
	light.light_energy = 2.2
	light.omni_range = 9.0 * sqrt(size)
	node.add_child(light)
	_smoke(node, Vector3.UP * 0.4 * size, 0.3 * size)
	return node


## Adds something solid.
func wall(shape: Shape3D, stand: Transform3D) -> void:
	var holder := CollisionShape3D.new()
	holder.shape = shape
	holder.transform = stand
	_solid.add_child(holder)
