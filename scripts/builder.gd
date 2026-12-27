class_name Builder
extends Node3D
## Puts up houses, sheds, fences and signs beside the road. Salem and Clifton
## Forge are both made from this.

const BRICK := Color(0.44, 0.27, 0.215)
const WHITE := Color(0.74, 0.72, 0.66)
const LOG := Color(0.42, 0.33, 0.24)
const BOARD := Color(0.50, 0.41, 0.31)
const STONE := Color(0.50, 0.48, 0.44)
const SHINGLE := Color(0.33, 0.28, 0.24)
const GLASS := Color(0.17, 0.21, 0.25)
const GREEN := Color(0.16, 0.22, 0.17)
## The clay between the logs of a cabin.
const CHINK := Color(0.60, 0.55, 0.46)
const STOREY := 2.9
## Height of the floor inside a building, above the ground it stands on.
const FLOOR := 0.29
const DOOR := Vector2(1.2, 2.2)
const BARN_DOOR := Vector2(3.4, 2.7)
const WINDOW := Vector2(0.85, 1.35)

## What is set into the ground or leveled by hand. The rest lies as the ground does.
const UPRIGHT: Array[String] = ["hitch", "milestone", "trough", "skeps"]

var world: World
var land: Land
## The buildings you can walk into.
var rooms: Array[Room] = []
## Your own land, when it is here.
var homeplace: Homeplace
## The people who live here, in the towns.
var town: Town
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
	# Short turf in the yard, and nothing at all under the floors and steps.
	var yard := 2.0 + (1.9 if look.get("porch", false) else 3.0 if look.get("columns", false) else 0.0)
	world.mow(node.transform * Vector3(0, 0, yard * 0.5), Vector2(wide + 2.4, deep + yard + 1.6), node.rotation.y, 0.70)
	var floors := yard - 2.0
	world.mow(node.transform * Vector3(0, 0, floors * 0.5), Vector2(wide + 0.5, deep + floors + 0.5), node.rotation.y)
	world.mow(node.transform * Vector3(0, 0, deep * 0.5 + floors + 0.5), Vector2(2.0, 1.4), node.rotation.y)

	var kit := MeshKit.new()
	var wall_color: Color = look.get("wall", BOARD)
	var storeys: int = look.get("storeys", 1)
	var tall := storeys * STOREY
	var rise: float = look.get("rise", deep * 0.36)
	var base := 0.25
	var made_of := _walls_of(wall_color, look)
	if look.get("logs", false):
		wall_color = CHINK
	kit.of(MeshKit.RUBBLE).box(Vector3(wide + 0.25, 2.6, deep + 0.25), Vector3(0, base - 1.3, 0), STONE)
	kit.of(made_of)
	if inside == "":
		kit.box(Vector3(wide, tall, deep), Vector3(0, base + tall * 0.5, 0), wall_color)
	else:
		_hollow(kit, node, wide, deep, base, storeys, wall_color, look)
	if look.get("logs", false):
		wall_color = LOG
		made_of = MeshKit.BOARDS
	_gable_roof(kit, Vector3(wide, base + tall, deep), rise, wall_color, look.get("roof", SHINGLE), made_of)
	if made_of in [MeshKit.SIDING, MeshKit.BRICK] and not look.get("barn", false):
		_cornice(kit, wide, deep, base + tall, base if made_of == MeshKit.SIDING else INF, look.get("trim", WHITE))
	if look.get("logs", false):
		_logs(kit, wide, deep, base, tall, _frames(wide, base, storeys, look, true), _frames(wide, base, storeys, look, false))
	if look.get("barn", false):
		_barn_door(kit, deep, base, inside != "")
	else:
		_openings(kit, wide, deep, base, storeys, look)
	for end in int(look.get("chimneys", 1)):
		var x := (wide * 0.5 + 0.32) * (1.0 if end == 0 else -1.0)
		var top := tall + rise + 1.0
		var stack: Color = look.get("stack", BRICK.darkened(0.12))
		kit.of(MeshKit.RUBBLE if stack == STONE else MeshKit.BRICK)
		kit.box(Vector3(0.65, top * 0.62, 1.5), Vector3(x, top * 0.31, 0), stack)
		kit.box(Vector3(0.6, top + base, 0.85), Vector3(x, (top + base) * 0.5, 0), stack)
		# A wider course and the sooty mouth of the flue on top.
		kit.box(Vector3(0.72, 0.16, 0.97), Vector3(x, top + base - 0.24, 0), MeshKit.snowy(stack.lightened(0.05)))
		kit.of(MeshKit.SMOOTH).box(Vector3(0.36, 0.02, 0.6), Vector3(x, top + base + 0.005, 0), Color(0.05, 0.045, 0.04))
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
		var steps := _way_in(node, wide, deep, look)
		var place := Room.new(self, inside, node, Vector2(wide - 0.4, deep - 0.4), FLOOR)
		place.steps = steps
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


## Sets out one of the everyday things in art/goods, standing on the ground or, if
## [param on] is given, that far up. Nobody can walk through it.
func set_out(what: String, z: float, aside: float, turn := 0.0, on := INF) -> void:
	var at := land.by_road(z, aside)
	if on != INF:
		at.y = on
	var stand := Transform3D(Basis(Vector3.UP, land.heading(z) + PI / 2.0 + turn), at)
	var thing := thing_of(what)
	var room := thing.mesh.get_aabb()
	if on == INF and what not in UPRIGHT:
		stand.basis = _lying(stand, room)
	thing.transform = stand
	add_child(thing)
	var shape := BoxShape3D.new()
	shape.size = room.size
	wall(shape, stand * Transform3D(Basis.IDENTITY, room.get_center()))
	if on == INF:
		world.mow(at, Vector2(room.size.x + 0.3, room.size.z + 0.3), stand.basis.get_euler().y)


## From when the corn is ripe until there is snow to keep things from.
func harvest() -> bool:
	var at_day := Almanac.day_of_year(land.place.day)
	return at_day >= 245 and at_day < 345


## Leans a thing with the ground from one end of it to the other.
func _lying(stand: Transform3D, room: AABB) -> Basis:
	var ends: Array[Vector3] = []
	for out: Vector3 in [Vector3.RIGHT * room.size.x, Vector3.BACK * room.size.z]:
		var a := stand * (out * 0.5)
		var b := stand * (out * -0.5)
		ends.append(land.on_ground(a.x, a.z) - land.on_ground(b.x, b.z))
	var up := ends[1].cross(ends[0]).normalized()
	return Basis(Quaternion(Vector3.UP, up)) * stand.basis


## Several of them at once, each as [method set_out] takes it.
func set_things(things: Array[Array]) -> void:
	for one in things:
		set_out.callv(one)


## A saddled horse that waits at a rail with its head toward the road.
func tie_up(z: float, aside: float, which: int, turn := 0.0) -> void:
	var horse := Beast.new(true, which)
	horse.position = land.by_road(z, aside)
	horse.rotation.y = land.heading(z) + signf(aside) * PI / 2.0 + turn
	horse.wear("saddle")
	horse.wear("bridle")
	add_child(horse)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.7, 1.7, 2.3)
	wall(shape, horse.transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.85, 0)))


static func thing_of(what: String) -> MeshInstance3D:
	var thing := MeshInstance3D.new()
	thing.mesh = load("res://art/goods/%s.res" % what)
	thing.material_override = MeshKit.painted()
	return thing


## What a wall of [param color] is built from.
static func _walls_of(color: Color, look: Dictionary) -> int:
	if look.get("logs", false):
		return MeshKit.PLASTER
	if color == BRICK:
		return MeshKit.BRICK
	if look.get("barn", false):
		return MeshKit.BOARDS
	return MeshKit.SIDING


## [param made_of] is what fills the gable ends. See [MeshKit].
func _gable_roof(kit: MeshKit, at: Vector3, rise: float, wall: Color, roof: Color, made_of := MeshKit.BOARDS) -> void:
	var gable := PrismMesh.new()
	gable.size = Vector3(at.z, rise, at.x)
	kit.of(made_of).add(gable, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0, at.y + rise * 0.5, 0)), wall)
	var slope := Vector2(at.z * 0.5, rise).length()
	var tilt := atan2(rise, at.z * 0.5)
	for side: float in [-1.0, 1.0]:
		# Turned around for the back, so that the shingles lie the right way up.
		var turned := Basis(Vector3.UP, 0.0 if side > 0.0 else PI) * Basis(Vector3.RIGHT, tilt)
		var middle := Vector3(0, at.y + rise * 0.5, side * at.z * 0.25)
		middle += turned.y * 0.08 + turned.z * 0.18
		kit.of(MeshKit.SHINGLE).box(Vector3(at.x + 0.7, 0.10, slope + 0.42), middle, MeshKit.snowy(roof), turned)
		# Boards along the edges, and rafter ends under the eaves.
		kit.of(MeshKit.WOOD)
		for end: float in [-1.0, 1.0]:
			kit.box(Vector3(0.05, 0.19, slope + 0.40), middle + turned * Vector3(end * (at.x * 0.5 + 0.33), -0.07, 0), roof.lightened(0.10), turned)
		for i in int(at.x / 0.75):
			var x := (i + 0.5) * 0.75 - int(at.x / 0.75) * 0.375
			kit.box(Vector3(0.09, 0.13, 0.55), middle + turned * Vector3(x, -0.11, slope * 0.5 - 0.09), roof.lightened(0.14), turned)
	kit.of(MeshKit.WOOD).box(Vector3(at.x + 0.72, 0.07, 0.26), Vector3(0, at.y + rise + 0.17, 0), MeshKit.snowy(roof.lightened(0.04)))
	kit.of(MeshKit.GUESS)


## Painted boards under the eaves, and down the corners unless [param foot] is INF.
func _cornice(kit: MeshKit, wide: float, deep: float, top: float, foot: float, trim: Color) -> void:
	kit.of(MeshKit.SMOOTH)
	for z: float in [-1.0, 1.0]:
		kit.box(Vector3(wide + 0.10, 0.26, 0.12), Vector3(0, top - 0.14, z * (deep * 0.5 + 0.03)), trim)
		if foot == INF:
			continue
		for x: float in [-1.0, 1.0]:
			kit.box(Vector3(0.17, top - foot - 0.02, 0.17), Vector3(x * (wide * 0.5 - 0.06), (top + foot) * 0.5, z * (deep * 0.5 - 0.06)), trim)
	kit.of(MeshKit.GUESS)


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


## Everywhere the logs stop short to make room for a door or a window frame.
func _frames(wide: float, base: float, storeys: int, look: Dictionary, front: bool) -> Array[Rect2]:
	var frames := _holes(wide, base, look, front)
	var bays := _bays(wide)
	for storey in range(1 if look.has("inside") else 0, storeys):
		for i in bays:
			var x := (float(i) - (bays - 1) * 0.5) * wide / bays
			if front and storey == 0 and i == bays / 2:
				frames.append(Rect2(x - 0.66, base - 0.1, 1.32, 2.4))
			else:
				frames.append(Rect2(x - 0.51, base + storey * STOREY + 0.79, 1.02, 1.52))
	return frames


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
	var outer := kit.surface
	var inner := outer if look.get("barn", false) else MeshKit.PLASTER
	for face: float in [1.0, -1.0]:
		var holes := _holes(wide, base, look, face > 0.0)
		_pierced(kit.of(outer), wide, base, face * (deep * 0.5 - 0.06), 0.12, holes, color)
		_pierced(kit.of(inner), wide - 0.3, base, face * (deep * 0.5 - 0.16), 0.08, holes, lining)
		kit.of(outer).box(Vector3(0.12, STOREY, deep), Vector3(face * (wide * 0.5 - 0.06), base + STOREY * 0.5, 0), color)
		kit.of(inner).box(Vector3(0.08, STOREY, deep - 0.3), Vector3(face * (wide * 0.5 - 0.16), base + STOREY * 0.5, 0), lining)
		if not rough:
			kit.of(MeshKit.WOOD).box(Vector3(0.03, 0.18, deep - 0.4), Vector3(face * (wide * 0.5 - 0.21), FLOOR + 0.09, 0), Room.DARK_WOOD)
	if storeys > 1:
		var above := (storeys - 1) * STOREY
		kit.of(outer).box(Vector3(wide, above, deep), Vector3(0, base + STOREY + above * 0.5, 0), color)
	if look.get("logs", false):
		_log_lining(kit, wide, deep, base, look)
	kit.of(MeshKit.WOOD)
	_floor(kit, wide - 0.2, deep - 0.2, FLOOR)
	kit.of(MeshKit.BOARDS).box(Vector3(wide - 0.2, 0.04, deep - 0.2), Vector3(0, base + STOREY - 0.02, 0), BOARD.darkened(0.1))
	kit.of(MeshKit.HEWN)
	for i in int(wide / 1.3):
		kit.box(Vector3(0.14, 0.18, deep - 0.3), Vector3((i + 0.5) * 1.3 - int(wide / 1.3) * 0.65, base + STOREY - 0.13, 0), Room.DARK_WOOD.lightened(0.05))
	kit.of(MeshKit.GUESS)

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
	pane.roughness = 0.2
	var panes := glass.node(pane)
	panes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(panes)


## Floor boards of a few lengths, whose ends do not line up. Something dark lies
## under them, so that no light shows in the joints.
func _floor(kit: MeshKit, wide: float, deep: float, top: float) -> void:
	kit.box(Vector3(wide - 0.04, 0.02, deep - 0.04), Vector3(0, top - 0.02, 0), BOARD.darkened(0.75))
	var planks := int(wide / 0.24)
	for i in planks:
		var x := (i + 0.5) * wide / planks - wide * 0.5
		var from := -deep * 0.5
		var part := i * 5 % 7
		while from < deep * 0.5 - 0.01:
			var to := minf(from + (1.1 + 0.4 * part if from == -deep * 0.5 else 3.2), deep * 0.5)
			if deep * 0.5 - to < 0.5:
				to = deep * 0.5
			kit.box(
				Vector3(wide / planks - 0.006, 0.04, to - from - 0.005), Vector3(x, top - 0.02, (from + to) * 0.5),
				BOARD.darkened(0.05 * ((i * 7 + part) % 4))
			)
			part += 3
			from = to


## The inner faces of the logs, with the clay showing between them.
func _log_lining(kit: MeshKit, wide: float, deep: float, base: float, look: Dictionary) -> void:
	kit.of(MeshKit.HEWN)
	for i in int(STOREY / 0.36):
		var y := base + 0.18 + i * 0.36
		var tone := LOG.lightened(0.05 * (i % 3))
		for s: float in [-1.0, 1.0]:
			for part in _solid_parts(wide - 0.4, y, _holes(wide, base, look, s > 0.0)):
				kit.box(Vector3(part.y - part.x, 0.28, 0.03), Vector3((part.x + part.y) * 0.5, y, s * (deep * 0.5 - 0.205)), tone)
			kit.box(Vector3(0.03, 0.28, deep - 0.4), Vector3(s * (wide * 0.5 - 0.205), y, 0), tone)


## Everything you bump into or walk on, and the steps up to the door. Returns
## how far out the top and the foot of those steps are.
func _way_in(node: Node3D, wide: float, deep: float, look: Dictionary) -> Vector2:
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
		# Each step is a little broader than the one above, so that no two sides meet.
		steps.of(MeshKit.ROCK).box(Vector3(broad + 0.05 * i, 0.8, 0.04 + 0.04 * i + out), Vector3(0, top - 0.4, edge - 0.02 * i + out * 0.5), STONE.lightened(0.04 * i))
	node.add_child(steps.node())
	return Vector2(edge, edge + run)


func _openings(
	kit: MeshKit, wide: float, deep: float, base: float, storeys: int, look: Dictionary
) -> void:
	var shutters: Color = look.get("shutters", GREEN)
	var trim: Color = look.get("trim", WHITE)
	var columns := _bays(wide)
	var enters := look.has("inside")
	# Frames stand proud of the wall they are in, and logs stick out the furthest.
	var proud := 0.06 if look.get("logs", false) else 0.02
	for face: float in [1.0, -1.0]:
		var z := face * (deep * 0.5 + proud)
		for storey in storeys:
			for i in columns:
				var x := (float(i) - (columns - 1) * 0.5) * wide / columns
				if enters and storey == 0:
					_open_bay(kit, x, base, z, face, i == columns / 2 and face > 0.0, trim, shutters, look)
					continue
				kit.of(MeshKit.SMOOTH)
				if storey == 0 and i == columns / 2 and face > 0.0:
					_frame(kit, Vector3(x, base + 1.075, z), Vector2(1.05, 2.15), 0.15, trim)
					kit.box(Vector3(1.09, 2.17, 0.12), Vector3(x, base + 1.075, z - 0.035), shutters)
					_panels(kit, Vector3(x, base + 1.07, z + 0.025), Vector2(1.05, 2.15), shutters)
					kit.of(MeshKit.SMOOTH, 0.5).ball(Vector3.ONE * 0.032, Vector3(x + 0.44, base + 1.0, z + 0.07), Color(0.42, 0.33, 0.18))
					continue
				var y := base + storey * STOREY + 1.55
				_frame(kit, Vector3(x, y, z), WINDOW, 0.10, trim)
				kit.of(MeshKit.SMOOTH, 1.0).box(Vector3(0.89, 1.39, 0.10), Vector3(x, y, z - face * 0.035), GLASS)
				kit.of(MeshKit.SMOOTH)
				_sash(kit, Vector3(x, y, z + face * 0.015), 0.03, trim)
				kit.box(Vector3(1.16, 0.07, 0.17), Vector3(x, y - 0.80, z), trim)
				if look.get("wall") == BRICK:
					kit.of(MeshKit.ROCK).box(Vector3(1.35, 0.20, 0.07), Vector3(x, y + 0.87, z), STONE.lightened(0.15))
					kit.of(MeshKit.SMOOTH)
				if not look.get("logs", false):
					for s: float in [-1.0, 1.0]:
						_shutter(kit, Vector3(x + s * 0.74, y, z), shutters)


## Boards around a door or a window. [param open] is the size of the hole.
func _frame(kit: MeshKit, at: Vector3, open: Vector2, broad: float, trim: Color) -> void:
	for s: float in [-1.0, 1.0]:
		kit.box(Vector3(broad, open.y, 0.10), at + Vector3(s * (open.x + broad) * 0.5, 0, 0), trim)
	for s: float in ([1.0] if open.y > 2.0 else [-1.0, 1.0]):
		kit.box(Vector3(open.x + broad * 2.0, broad, 0.12), at + Vector3(0, s * (open.y + broad) * 0.5, 0), trim)


## The bars between the panes of a window, six over six.
func _sash(kit: MeshKit, at: Vector3, thick: float, trim: Color) -> void:
	kit.box(Vector3(WINDOW.x, 0.05, thick + 0.015), at, trim)
	for i: float in [-1.0, 1.0]:
		kit.box(Vector3(0.022, WINDOW.y, thick), at + Vector3(i * WINDOW.x / 6.0, 0, 0), trim)
		kit.box(Vector3(WINDOW.x, 0.022, thick - 0.006), at + Vector3(0, i * WINDOW.y * 0.25, 0), trim)


func _shutter(kit: MeshKit, at: Vector3, color: Color) -> void:
	kit.box(Vector3(0.36, 1.48, 0.05), at, color.darkened(0.18))
	for x: float in [-1.0, 1.0]:
		kit.box(Vector3(0.06, 1.5, 0.11), at + Vector3(x * 0.16, 0, 0), color)
	for y: float in [-0.71, 0.0, 0.71]:
		kit.box(Vector3(0.26, 0.08, 0.10), at + Vector3(0, y, 0), color)
	# Broad slats, each leaning out over the next.
	var out := 1.0 if at.z > 0.0 else -1.0
	for half: float in [-1.0, 1.0]:
		for i in 7:
			kit.box(
				Vector3(0.26, 0.085, 0.012), at + Vector3(0, half * 0.355 + (i - 3) * 0.085, out * 0.031), color.darkened(0.05),
				Basis(Vector3.RIGHT, -out * 0.16)
			)


## Raised panels on a door, two wide and three tall.
func _panels(kit: MeshKit, at: Vector3, size: Vector2, color: Color) -> void:
	for x: float in [-1.0, 1.0]:
		for part: Vector2 in [Vector2(0.36, 0.14), Vector2(0.09, 0.32), Vector2(-0.27, 0.32)]:
			kit.box(Vector3(size.x * 0.34, size.y * part.y, 0.03), at + Vector3(x * size.x * 0.22, size.y * part.x, 0), color.lightened(0.05))


## The frame of an open doorway or a window you can see through.
func _open_bay(
	kit: MeshKit, x: float, base: float, z: float, face: float, door: bool,
	trim: Color, shutters: Color, look: Dictionary
) -> void:
	var size := DOOR if door else WINDOW
	var y := base + (size.y * 0.5 if door else 1.55)
	var logs: bool = look.get("logs", false)
	var deep := 0.34 if logs else 0.30
	var at := z - face * (0.13 if logs else 0.11)
	kit.of(MeshKit.SMOOTH)
	for s: float in [-1.0, 1.0]:
		kit.box(Vector3(0.10, size.y + 0.1, deep), Vector3(x + s * (size.x * 0.5 + 0.03), y, at), trim)
	kit.box(Vector3(size.x + 0.17, 0.10, deep + 0.02), Vector3(x, y + size.y * 0.5 + 0.03, at), trim)
	if door:
		kit.of(MeshKit.WOOD).box(Vector3(size.x - 0.04, 0.04, 0.30), Vector3(x, FLOOR - 0.012, at), BOARD.darkened(0.3))
		kit.of(MeshKit.SMOOTH)
		# The door stands open against the inside wall.
		var turned := Basis(Vector3.UP, 1.75)
		var hinge := Vector3(x - size.x * 0.5 - 0.02, y, z - 0.28)
		kit.box(Vector3(size.x - 0.06, size.y - 0.06, 0.06), hinge + turned * Vector3(size.x * 0.5, 0, 0), shutters, turned)
		return
	kit.box(Vector3(size.x + 0.16, 0.10, deep + 0.08), Vector3(x, y - size.y * 0.5 - 0.03, at), trim)
	_sash(kit, Vector3(x, y, face * (absf(z) - 0.10 - (0.04 if logs else 0.0))), 0.04, trim)
	if not logs:
		for s: float in [-1.0, 1.0]:
			_shutter(kit, Vector3(x + s * 0.74, y, z), shutters)


func _logs(
	kit: MeshKit, wide: float, deep: float, base: float, tall: float,
	front: Array[Rect2], back: Array[Rect2]
) -> void:
	kit.of(MeshKit.HEWN)
	var rows := int(tall / 0.36)
	for i in rows:
		var y := base + 0.18 + i * 0.36
		var tone := LOG.lightened(0.05 * (i % 3))
		var stick := 0.32 if i % 2 == 0 else 0.26
		for s: float in [-1.0, 1.0]:
			for part in _solid_parts(wide + stick * 2.0, y, front if s > 0.0 else back):
				kit.box(Vector3(part.y - part.x, 0.27, 0.12), Vector3((part.x + part.y) * 0.5, y, s * deep * 0.5), tone)
			# Half a log lower, as the notches at the corners make them lie.
			kit.box(Vector3(0.12, 0.27, deep + 1.16 - stick * 2.0), Vector3(s * wide * 0.5, y - 0.18, 0), tone)
	for s: float in [-1.0, 1.0]:
		kit.box(Vector3(0.12, 0.27, deep - 0.02), Vector3(s * wide * 0.5, base + rows * 0.36, 0), LOG)
	kit.of(MeshKit.GUESS)


func _barn_door(kit: MeshKit, deep: float, base: float, open: bool) -> void:
	var z := deep * 0.5 + 0.04
	if not open:
		kit.of(MeshKit.SMOOTH).box(Vector3(3.4, 2.7, 0.06), Vector3(0, base + 1.3, z), Color(0.10, 0.08, 0.06))
	for s: float in [-1.0, 1.0]:
		var at := Vector3(s * 2.55, base + 1.3, z + 0.06)
		kit.of(MeshKit.BOARDS).box(Vector3(1.65, 2.6, 0.1), at, BOARD.darkened(0.2))
		kit.of(MeshKit.WOOD)
		for tilt: float in [0.99, -0.99]:
			kit.box(Vector3(2.7, 0.14, 0.05 if tilt > 0.0 else 0.08), at + Vector3(0, 0, 0.07), BOARD, Basis(Vector3.BACK, tilt))
	kit.of(MeshKit.SMOOTH).box(Vector3(1.2, 1.1, 0.08), Vector3(0, base + 3.6, z), Color(0.10, 0.08, 0.06))
	kit.of(MeshKit.GUESS)


func _porch(kit: MeshKit, wide: float, deep: float, base: float, storeys: int) -> void:
	var z := deep * 0.5 + 0.95
	var planks := int(wide / 0.24)
	kit.of(MeshKit.WOOD)
	for i in planks:
		var x := (i + 0.5) * wide / planks - wide * 0.5
		kit.box(Vector3(wide / planks - 0.012, 0.08, 1.94), Vector3(x, base - 0.01, z), BOARD.darkened(0.05 * (i * 7 % 4)))
	kit.box(Vector3(wide - 0.05, 0.46, 1.86), Vector3(0, base - 0.27, z), BOARD.darkened(0.25))
	kit.of(MeshKit.SMOOTH)
	for storey in storeys:
		var top := base + (storey + 1) * STOREY - 0.15
		if storey < storeys - 1:
			kit.box(Vector3(wide, 0.16, 1.9), Vector3(0, top + 0.05, z), WHITE)
			kit.box(Vector3(wide, 0.07, 0.09), Vector3(0, top + 1.0, z + 0.86), WHITE)
			kit.box(Vector3(wide, 0.06, 0.06), Vector3(0, top + 0.24, z + 0.86), WHITE)
			var rails := int(wide / 0.17)
			for i in rails:
				kit.box(Vector3(0.03, 0.74, 0.03), Vector3((i + 0.5) * wide / rails - wide * 0.5, top + 0.62, z + 0.86), WHITE)
		# An even number, so that none stands in front of the door.
		# Each stands on the boards, and not down in front of them.
		var lift := 0.18 if storey == 0 else 0.13
		var posts := (maxi(3, int(wide / 2.8)) | 1) + 1
		for i in posts:
			var x := lerpf(-wide * 0.5 + 0.1, wide * 0.5 - 0.1, float(i) / (posts - 1))
			kit.box(Vector3(0.16, STOREY - lift, 0.16), Vector3(x, top - (STOREY - lift) * 0.5, z + 0.85), WHITE)
			kit.box(Vector3(0.24, 0.09, 0.24), Vector3(x, top - 0.10, z + 0.85), WHITE)
			kit.box(Vector3(0.24, 0.14, 0.23), Vector3(x, top - STOREY + lift + 0.07, z + 0.84), WHITE)
	kit.box(Vector3(wide + 0.1, 0.20, 0.12), Vector3(0, base + storeys * STOREY - 0.14, z + 0.85), WHITE)
	kit.of(MeshKit.SHINGLE).box(
		Vector3(wide + 0.4, 0.12, 2.3), Vector3(0, base + storeys * STOREY + 0.08, z), MeshKit.snowy(SHINGLE),
		Basis(Vector3.RIGHT, 0.16)
	)
	kit.of(MeshKit.GUESS)


func _portico(kit: MeshKit, wide: float, deep: float, base: float, tall: float) -> void:
	var z := deep * 0.5 + 1.5
	kit.of(MeshKit.ROCK).box(Vector3(wide * 0.62, 0.5, 3.0), Vector3(0, base - 0.2, z), STONE)
	kit.of(MeshKit.SMOOTH)
	for i in 4:
		var x := lerpf(-wide * 0.27, wide * 0.27, i / 3.0)
		kit.cone(0.32, 0.26, tall, 20, Vector3(x, base + tall * 0.5, z + 1.1), WHITE)
		kit.box(Vector3(0.78, 0.16, 0.78), Vector3(x, base + 0.12, z + 1.1), WHITE)
		kit.box(Vector3(0.70, 0.18, 0.70), Vector3(x, base + tall - 0.12, z + 1.1), WHITE)
	kit.box(Vector3(wide * 0.64, 0.5, 3.1), Vector3(0, base + tall + 0.2, z), WHITE)
	var pediment := PrismMesh.new()
	pediment.size = Vector3(wide * 0.64, 1.5, 3.1)
	kit.add(pediment, Transform3D(Basis.IDENTITY, Vector3(0, base + tall + 1.2, z)), WHITE)
	var top := base + tall + deep * 0.36
	kit.box(Vector3(2.0, 1.8, 2.0), Vector3(0, top + 0.5, 0), WHITE)
	kit.cone(0.95, 0.9, 1.7, 16, Vector3(0, top + 2.2, 0), WHITE)
	kit.of(MeshKit.GUESS).ball(Vector3(1.05, 0.9, 1.05), Vector3(0, top + 3.0, 0), Color(0.30, 0.34, 0.34))
	kit.cone(0.05, 0.02, 1.4, 5, Vector3(0, top + 4.4, 0), SHINGLE)


## A painted board. [param at] is relative to [param holder], facing its front.
func sign_board(holder: Node3D, words: String, at: Vector3) -> void:
	var wide := words.length() * 0.21 + 0.5
	var kit := MeshKit.new()
	kit.of(MeshKit.SMOOTH).box(Vector3(wide, 0.6, 0.07), at, Color(0.17, 0.20, 0.17))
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
				kit.box(Vector3(0.3, 4.4, 0.3), Vector3(x, -2.34, side * 1.2), BOARD.darkened(0.3))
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
	var smoke := Flames.smoke(size)
	smoke.position = at
	holder.add_child(smoke)
	return smoke


## A fire on the ground in a ring of stones, burning and smoking. Free it to put
## it out.
static func campfire(at: Vector3) -> Node3D:
	var node := flames(at, 1.0)
	var luck := RandomNumberGenerator.new()
	luck.seed = hash(at.snapped(Vector3.ONE * 0.1))
	var kit := MeshKit.new()
	kit.surface = MeshKit.ROCK
	for i in 11:
		var turn := i * TAU / 11.0 + luck.randf_range(-0.1, 0.1)
		var size := luck.randf_range(0.10, 0.15)
		kit.ball(Vector3(size, size * 0.75, size * 0.9), Vector3(cos(turn) * 0.52, 0.05, sin(turn) * 0.52),
			STONE.darkened(luck.randf_range(0.1, 0.35)), Basis(Vector3.UP, i * 1.7), 0.12)
	kit.cone(0.50, 0.44, 0.03, 16, Vector3.UP * 0.02, Color(0.09, 0.08, 0.075))
	kit.surface = MeshKit.BARK
	for i in 6:
		# Split sticks that lean together over the coals.
		var lean := Basis(Vector3.UP, i * TAU / 6.0 + luck.randf_range(-0.2, 0.2)) * Basis(Vector3.RIGHT, 0.95)
		kit.cone(0.045, 0.035, 0.62, 8, lean * Vector3(0, -0.24, 0) + Vector3.UP * 0.24, Color(0.13, 0.095, 0.075), lean)
	node.add_child(kit.node())
	node.add_child(Flames.embers(Vector3(0.5, 0.08, 0.5), Vector3.UP * 0.07, luck))
	return node


## Flames, their light and their smoke, [param size] times as big as a campfire's.
static func flames(at: Vector3, size: float) -> Node3D:
	var node := Node3D.new()
	node.position = at
	var fire := Flames.new(0.62 * size, 3.2, 11.0 * sqrt(size))
	fire.position.y = 0.08 * size
	node.add_child(fire)
	_smoke(node, Vector3.UP * 0.9 * size, 0.45 * size)
	return node


## Adds something solid.
func wall(shape: Shape3D, stand: Transform3D) -> void:
	var holder := CollisionShape3D.new()
	holder.shape = shape
	holder.transform = stand
	_solid.add_child(holder)
