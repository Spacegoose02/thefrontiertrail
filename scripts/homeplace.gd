class_name Homeplace
extends Node3D
## Your own land as you see it: the cabin at every stage, the field strip by
## strip, the woodpile, the trees and rocks you can use, and your family.
## It draws what [Homestead] says and sends the player's wishes to the game.

## The player wants to do a job here, or open one of the screens.
signal asked(what: String, i: int)

const STRIP := 2.0
const FIELD_DEPTH := 11.0
const CABIN := Vector2(7.0, 5.5)
## How much longer the second room makes the cabin.
const GROWTH := 2.6
const BARN := Vector2(8.0, 7.0)
const TREES := 24
const ROCKS := 14
const SOIL := Color(0.25, 0.165, 0.105)

var home: Homestead
var wagon_at := Vector3.ZERO

var _builder: Builder
var _land: Land
var _world: World
var _z: float
var _side: float
var _setback: float
var _field_z: float
var _barn_z: float
var _tree_spots: Array[Vector3] = []
var _rock_spots: Array[Vector3] = []
var _trees := {}
var _rocks := {}
var _spots: Array[Spot] = []
## Everything drawn again whenever something changes.
var _changing: Node3D
var _cabin_up := false
var _barn_up := false
var _fence_up := 0
## You are carrying a full bucket to a fire.
var bucket := false


## [param field_off] and [param barn_off] are how far along the road from the
## cabin those lie.
func _init(builder: Builder, whose: Homestead, z: float, side: float, setback: float, field_off: float, barn_off: float) -> void:
	name = "Homeplace"
	_builder = builder
	_world = builder.world
	_land = builder.land
	home = whose
	_z = z
	_side = side
	_setback = setback
	_field_z = z + field_off
	_barn_z = z + barn_off
	_scatter_things()
	_world.keep_clear(_at(0.0, 2.7), 13.0)
	_world.keep_clear(_field(3.0, 0.5), 12.0)
	_world.keep_clear(_barn_middle(), 8.0)
	_add_outcrop()
	refresh()


## A place [param along] the road from the cabin and [param back] from its front wall.
func _at(along: float, back: float) -> Vector3:
	return _land.by_road(_z + along, _side * (_setback + back))


## The middle of the fire everyone lives around.
func fire_at() -> Vector3:
	if not home.is_built("cabin"):
		return _at(-3.0, -5.0)
	var room := _own_room()
	# The room is missing for a moment while the house is being drawn.
	return house_middle() if room == null else room.spot(room.size.x * 0.5 - 0.7, 0.0)


func in_house(at: Vector3) -> bool:
	var room := _own_room() if home.is_built("cabin") else null
	return room != null and room.holds(at)


## A place in the field: [param row] in strips, and [param across] from 0 to 1.
func _field(row: float, across: float) -> Vector3:
	return _land.by_road(_field_z + row * STRIP, _side * (_setback - 0.5 + across * FIELD_DEPTH))


func _barn_middle() -> Vector3:
	return _land.by_road(_barn_z, _side * (_setback + BARN.y * 0.5))


func door() -> Vector3:
	return _at(_middle(), -3.2)


## How far the middle of the house has moved along the road as it grew. It
## grows at the end away from the chimney.
func _middle() -> float:
	return -_side * GROWTH * 0.5 if home.house_size() > 0 else 0.0


func house_middle() -> Vector3:
	return _at(_middle(), (8.0 if home.house_size() == 2 else CABIN.y) * 0.5)


## A place in the yard. What stood at the end that grows is moved along.
func _yard(along: float, back: float, by := 1.4) -> Vector3:
	return _at(along + signf(along) * by if int(home.built["room"]) > 0 and along * _side < 0.0 else along, back)


func wagon_z() -> float:
	return _z - 1.0


## Where you wake up, and which way you face.
func bedside() -> Array:
	if home.is_built("cabin"):
		var room := _own_room()
		return [room.spot(-1.0, 0.8), room.node.rotation.y + PI]
	var at := _land.on_ground(wagon_at.x + _side * 2.6, wagon_at.z)
	var to := _at(0.0, 0.0) - at
	return [at, atan2(-to.x, -to.z)]


func _own_room() -> Room:
	var middle := house_middle()
	for room in _builder.rooms:
		if Vector2(room.node.position.x - middle.x, room.node.position.z - middle.z).length() < 3.0:
			return room
	return null


## Picks where the loose rocks and the trees around the yard stand. The same
## land always has the same ones.
func _scatter_things() -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = hash([_land.place.land_seed, home.site.title])
	var middle := _at(0.0, 2.7)
	var tries := 0
	while (_tree_spots.size() < TREES or _rock_spots.size() < ROCKS) and tries < 4000:
		tries += 1
		var rock := _tree_spots.size() >= TREES
		var angle := luck.randf() * TAU
		var out := luck.randf_range(9.0, 34.0) if rock else luck.randf_range(14.0, 44.0)
		var at := Vector3(middle.x + cos(angle) * out, 0.0, middle.z + sin(angle) * out)
		if not _is_free(at, 1.5 if rock else 3.0):
			continue
		at = _land.on_ground(at.x, at.z)
		(_rock_spots if rock else _tree_spots).append(at)
	for at in _tree_spots:
		_world.keep_clear(at, 3.2)


func _is_free(at: Vector3, room: float) -> bool:
	var along := at.z
	var beside := (at.x - _land.road_x(along)) * _side
	if absf(beside) < 5.0 + room or Vector2(at.x, at.z).length() > World.WALK_RADIUS - 6.0:
		return false
	if not _world.is_clear(at.x, at.z):
		return false
	var back := beside - _setback
	if absf(along - _z) < 13.0 + room and back > -7.0 and back < 9.0 + room:
		return false
	if along > _field_z - 2.0 - room and along < _field_z + 14.0 + room and back > -3.0 - room and back < FIELD_DEPTH + 2.0 + room:
		return false
	if absf(along - _barn_z) < 6.0 + room and back > -6.0 and back < 9.0 + room:
		return false
	for other: Vector3 in _tree_spots + _rock_spots:
		if Vector2(other.x - at.x, other.z - at.z).length() < 2.0 + room:
			return false
	return true


## Draws everything as it is now, and offers what can be done.
func refresh() -> void:
	if _changing != null:
		remove_child(_changing)
		_changing.queue_free()
	_changing = Node3D.new()
	add_child(_changing)
	for spot in _spots:
		_world.spots.erase(spot)
	_spots.clear()
	_draw_trees()
	_draw_rocks()
	_draw_cabin()
	_draw_growth()
	_draw_yard()
	_draw_field()
	_draw_garden()
	_draw_fence()
	_draw_barn()
	_draw_family()
	_draw_keeping()
	_draw_shelter()
	_draw_blaze()
	_world.spots.append_array(_spots)


func _offer(at: Vector3, words: String, job: String, i := 0, reach := 2.6) -> void:
	_spots.append(Spot.new(at, words, func() -> void: asked.emit(job, i), reach))


func _draw_trees() -> void:
	var kinds: Array[ArrayMesh] = []
	for i in _tree_spots.size():
		if home.felled.has(i):
			if _trees.has(i):
				_fall(i)
			else:
				_stump(_tree_spots[i])
			continue
		if not _trees.has(i):
			if kinds.is_empty():
				kinds = World.oak_kinds()
			_trees[i] = _tree(kinds[i % 3], i)
		_offer(_tree_spots[i], "Fell this tree", "fell", i, 2.4)


func _tree(kind: ArrayMesh, i: int) -> Node3D:
	var luck := RandomNumberGenerator.new()
	luck.seed = i * 91 + 5
	var one := MultiMesh.new()
	one.transform_format = MultiMesh.TRANSFORM_3D
	one.use_custom_data = true
	one.mesh = kind
	one.instance_count = 1
	var size := luck.randf_range(0.72, 0.95)
	one.set_instance_transform(0, Transform3D(Basis(Vector3.UP, luck.randf() * TAU).scaled(Vector3.ONE * size), Vector3.ZERO))
	var leaves: Color = World.OAK_LEAVES[luck.randi() % World.OAK_LEAVES.size()]
	leaves.a = luck.randf()
	one.set_instance_custom_data(0, leaves)
	var node := MultiMeshInstance3D.new()
	node.multimesh = one
	node.position = _tree_spots[i] + Vector3.DOWN * 0.15
	add_child(node)
	var body := StaticBody3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.32
	shape.height = 5.0
	var holder := CollisionShape3D.new()
	holder.shape = shape
	holder.position.y = 2.0
	body.add_child(holder)
	node.add_child(body)
	return node


## The tree goes over, away from the road, and is dragged off.
func _fall(i: int) -> void:
	var tree: Node3D = _trees[i]
	_trees.erase(i)
	tree.get_child(0).queue_free()
	_stump(_tree_spots[i])
	if not is_inside_tree():
		tree.queue_free()
		return
	var tween := tree.create_tween()
	tween.tween_property(tree, "rotation:z", -_side * 1.5, 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_interval(0.9)
	tween.tween_callback(tree.queue_free)


func _stump(at: Vector3) -> void:
	var kit := MeshKit.new()
	kit.cone(0.34, 0.29, 0.6, 8, at + Vector3.UP * 0.12, Color(0.33, 0.26, 0.20))
	kit.cone(0.26, 0.26, 0.03, 8, at + Vector3.UP * 0.43, MeshKit.snowy(Color(0.72, 0.57, 0.38)))
	_changing.add_child(kit.node(MeshKit.weathered()))


func _draw_rocks() -> void:
	for i in _rock_spots.size():
		if home.gathered.has(i):
			if _rocks.has(i):
				_rocks[i].queue_free()
				_rocks.erase(i)
			continue
		if not _rocks.has(i):
			var kit := MeshKit.new()
			var size := 0.34 + 0.06 * (i % 4)
			kit.ball(Vector3(size * 1.2, size * 0.8, size), Vector3.ZERO, MeshKit.snowy(Color(0.50, 0.48, 0.45)), Basis(Vector3.UP, i), 0.06)
			kit.ball(Vector3(size, size * 0.6, size) * 0.5, Vector3(size * 1.3, -size * 0.2, 0.1), MeshKit.snowy(Color(0.45, 0.44, 0.42)), Basis.IDENTITY, 0.04)
			var rock := kit.node(MeshKit.weathered())
			rock.position = _rock_spots[i] + Vector3.UP * size * 0.35
			add_child(rock)
			_world.mow(_rock_spots[i], Vector2(1.6, 1.6))
			_rocks[i] = rock
		_offer(_rock_spots[i], "Gather stone", "rock", i, 2.2)


## A bank of rock that never runs out.
func _add_outcrop() -> void:
	var at := _outcrop()
	var kit := MeshKit.new()
	for i in 5:
		var turn := i * 1.7
		kit.ball(Vector3(1.5 - 0.15 * i, 0.9 + 0.1 * (i % 2), 1.1), at + Vector3(sin(turn) * 1.3, 0.1, cos(turn) * 1.2),
			MeshKit.snowy(Color(0.47, 0.45, 0.42).darkened(0.05 * (i % 3))), Basis(Vector3.UP, turn), 0.13)
	add_child(kit.node(MeshKit.weathered()))
	var shape := SphereShape3D.new()
	shape.radius = 1.7
	_builder.wall(shape, Transform3D(Basis.IDENTITY, at + Vector3.DOWN * 0.5))
	_world.keep_clear(at, 4.0)


func _outcrop() -> Vector3:
	return _at(-6.0, 11.5)


## The cabin as far as it has got.
func _draw_cabin() -> void:
	if home.is_built("cabin"):
		if not _cabin_up:
			_cabin_up = true
			_builder.cabin(_z, _side, _setback, home.house_size())
		var room := _own_room()
		var left := -room.size.x * 0.5
		_offer(room.spot(left + 1.2, -room.size.y * 0.5 + 1.2), "Sleep", "bed", 0, 1.9)
		room.set_fire(home.hearth)
		if _builder.chimney_smoke != null:
			_builder.chimney_smoke.visible = home.hearth
		if home.hearth or home.wood < 1:
			_offer(fire_at(), "See to the family", "hearth", 0, 1.9)
		else:
			_offer(fire_at(), "Light the hearth", "light", 0, 1.9)
		if not home.is_fixed("walls") and home.quality("shelter") < 2:
			_offer(_at(_side * (CABIN.x * 0.5 + 0.8), 2.7), "Seal the walls with clay", "walls", 0, 2.4)
		return
	var stage := int(home.built["cabin"])
	_offer(door() if stage < 5 else _at(0.0, -1.4), home.next_stage("cabin")[0], "cabin", 0, 4.6)
	var node := Node3D.new()
	var middle := _at(0.0, CABIN.y * 0.5)
	var front := _at(0.0, -1.6)
	middle.y = maxf(middle.y, front.y)
	node.position = middle
	node.rotation.y = _land.heading(_z) - _side * PI / 2.0
	_changing.add_child(node)
	var kit := MeshKit.new()
	if stage == 0:
		for x: float in [-1.0, 1.0]:
			for back: float in [-1.0, 1.0]:
				kit.box(Vector3(0.06, 1.2, 0.06), Vector3(x * CABIN.x * 0.5, 0.2, back * CABIN.y * 0.5), Builder.BOARD)
	else:
		for i in 5:
			for back: float in [-1.0, 1.0]:
				var x := (i - 2) * CABIN.x * 0.245
				kit.box(Vector3(0.7, 1.4, 0.5), Vector3(x, -0.45, back * CABIN.y * 0.5), MeshKit.snowy(Builder.STONE.darkened(0.05 * (i % 3))))
		for x: float in [-1.0, 1.0]:
			for i in 3:
				kit.box(Vector3(0.5, 1.4, 0.7), Vector3(x * CABIN.x * 0.5, -0.45, (i - 1) * 1.9), MeshKit.snowy(Builder.STONE.darkened(0.06)))
	var rows: int = [0, 0, 2, 5, 8, 8][stage]
	for i in rows:
		var y := 0.43 + i * 0.36
		var tone := MeshKit.snowy(Builder.LOG.lightened(0.05 * (i % 3)))
		var stick := 0.35 if i % 2 == 0 else 0.1
		var half := CABIN.x * 0.5 + stick
		kit.box(Vector3(half * 2.0, 0.34, 0.3), Vector3(0, y, -CABIN.y * 0.5), tone)
		if i < 7:
			for x: float in [-1.0, 1.0]:
				kit.box(Vector3(half - 0.6, 0.34, 0.3), Vector3(x * (half + 0.6) * 0.5, y, CABIN.y * 0.5), tone)
		else:
			kit.box(Vector3(half * 2.0, 0.34, 0.3), Vector3(0, y, CABIN.y * 0.5), tone)
		for x: float in [-1.0, 1.0]:
			kit.box(Vector3(0.3, 0.34, CABIN.y + 0.9 - stick * 2.0), Vector3(x * CABIN.x * 0.5, y, 0), tone)
	if stage == 5:
		_builder._gable_roof(kit, Vector3(CABIN.x, 0.25 + Builder.STOREY, CABIN.y), CABIN.y * 0.36, Builder.LOG, Builder.SHINGLE)
	elif stage > 1:
		# Skids for rolling up the next log.
		for x: float in [-1.6, 1.6]:
			kit.cone(0.07, 0.07, 3.6, 6, Vector3(x, 0.9, CABIN.y * 0.5 + 1.3), Builder.LOG, Basis(Vector3.RIGHT, -0.85))
	node.add_child(kit.node(MeshKit.weathered()))


## The second room and then the farmhouse, as far as they have got. Both go up
## around the cabin, seen from its middle with the chimney toward positive x.
func _draw_growth() -> void:
	if not home.is_built("cabin") or home.is_built("farmhouse"):
		return
	var what := "farmhouse" if home.is_built("room") else "room"
	var stage := int(home.built[what])
	var end := -CABIN.x * 0.5
	_offer(_at(_side * (end - 1.0 - (GROWTH if what == "farmhouse" or stage > 0 else 0.0)), 2.7), home.next_stage(what)[0], what, 0, 3.2)
	if stage == 0:
		return
	var node := Node3D.new()
	node.position = _at(0.0, CABIN.y * 0.5)
	node.position.y = maxf(node.position.y, _at(0.0, -1.6).y)
	node.rotation.y = _land.heading(_z) - _side * PI / 2.0
	_changing.add_child(node)
	var kit := MeshKit.new()
	var left := end - GROWTH
	var front := CABIN.y * 0.5
	if what == "room":
		for i in 4:
			for back: float in [-1.0, 1.0]:
				kit.box(Vector3(0.7, 1.4, 0.5), Vector3(end - 0.3 - i * 0.66, -0.45, back * front), MeshKit.snowy(Builder.STONE.darkened(0.05 * (i % 3))))
		for i in 6:
			kit.box(Vector3(0.5, 1.4, 0.75), Vector3(left, -0.45, (i - 2.5) * 0.95), MeshKit.snowy(Builder.STONE.darkened(0.04 * (i % 3))))
		for i in (8 if stage > 1 else 0):
			var tone := MeshKit.snowy(Builder.LOG.lightened(0.05 * (i % 3) + 0.06))
			var stick := 0.35 if i % 2 == 0 else 0.1
			for back: float in [-1.0, 1.0]:
				kit.box(Vector3(GROWTH + stick, 0.34, 0.3), Vector3(end - (GROWTH + stick) * 0.5, 0.43 + i * 0.36, back * front), tone)
			kit.box(Vector3(0.3, 0.34, CABIN.y + 0.9 - stick * 2.0), Vector3(left, 0.43 + i * 0.36, 0), tone)
	else:
		_draw_frame(kit, stage, left - 0.4, -end + 0.4, front - 8.0, front + 0.12)
	node.add_child(kit.node(MeshKit.weathered()))


func _draw_frame(kit: MeshKit, stage: int, left: float, right: float, back: float, front: float) -> void:
	var wide := right - left
	var deep := front - back
	var middle := Vector3((left + right) * 0.5, 0, (front + back) * 0.5)
	var tall := Builder.STOREY * 2.0
	for i in 12:
		kit.box(Vector3(wide / 12.0 - 0.04, 1.5, 0.5), Vector3(left + (i + 0.5) * wide / 12.0, -0.5, back), MeshKit.snowy(Builder.STONE.darkened(0.05 * (i % 3))))
	for i in 4:
		kit.box(Vector3(0.5, 1.5, 0.62), Vector3(left, -0.5, back + 0.4 + i * 0.66), MeshKit.snowy(Builder.STONE.darkened(0.04 * (i % 3))))
		kit.box(Vector3(0.5, 1.5, 0.62), Vector3(right, -0.5, back + 0.4 + i * 0.66), MeshKit.snowy(Builder.STONE.darkened(0.04 * (i % 2))))
	if stage < 2:
		return
	var pine := Color(0.66, 0.52, 0.34)
	for i in 6:
		for z: float in [back, front]:
			kit.box(Vector3(0.18, tall, 0.18), Vector3(left + i * wide / 5.0, 0.25 + tall * 0.5, z), pine)
	for i in range(1, 4):
		for x: float in [left, right]:
			kit.box(Vector3(0.18, tall, 0.18), Vector3(x, 0.25 + tall * 0.5, back + i * deep / 4.0), pine)
	for y: float in [0.25 + Builder.STOREY, 0.25 + tall]:
		for z: float in [back, front]:
			kit.box(Vector3(wide + 0.2, 0.2, 0.2), Vector3(middle.x, y, z), MeshKit.snowy(pine.darkened(0.08)))
		for x: float in [left, right]:
			kit.box(Vector3(0.2, 0.2, deep), Vector3(x, y, middle.z), MeshKit.snowy(pine.darkened(0.08)))
	if stage < 3:
		return
	for i in 19:
		var y := 0.42 + i * 0.3
		var tone := Builder.WHITE.darkened(0.05 * (i % 2))
		kit.box(Vector3(wide + 0.3, 0.29, 0.05), Vector3(middle.x, y, back - 0.12), tone)
		for x: float in [left - 0.12, right + 0.12]:
			kit.box(Vector3(0.05, 0.29, deep + 0.25), Vector3(x, y, middle.z), tone)
		if y > Builder.STOREY + 0.5:
			kit.box(Vector3(wide + 0.3, 0.29, 0.05), Vector3(middle.x, y, front + 0.12), tone)
	for i in 5:
		if i != 2:
			kit.box(Vector3(0.85, 1.35, 0.08), Vector3(middle.x + (i - 2) * wide / 5.0, Builder.STOREY + 1.8, front + 0.13), Builder.GLASS)


## Wood, logs, stone, the workbench and what you have made.
func _draw_yard() -> void:
	var kit := MeshKit.new()
	var pile := _yard(6.6, 3.0)
	for i in mini(home.wood, 60):
		var row := i / 12
		var at := pile + Vector3(0, 0.14 + row * 0.25, 0) + _along(((i % 12) - 5.5) * 0.27 + 0.13 * (row % 2))
		kit.cone(0.13, 0.12, 1.1, 6, at, MeshKit.snowy(Builder.LOG.lightened(0.07 * (i % 3))), _crosswise())
	var block := _yard(6.6, 0.6, 0.6)
	kit.cone(0.36, 0.34, 0.62, 9, block + Vector3.UP * 0.25, Color(0.37, 0.29, 0.22))
	kit.cone(0.33, 0.33, 0.03, 9, block + Vector3.UP * 0.57, MeshKit.snowy(Color(0.70, 0.55, 0.37)))
	kit.box(Vector3(0.05, 0.75, 0.05), block + Vector3(0.1, 0.9, 0), Color(0.55, 0.42, 0.28), Basis(Vector3.BACK, -0.5))
	kit.box(Vector3(0.22, 0.13, 0.04), block + Vector3(-0.07, 0.63, 0), Color(0.3, 0.31, 0.33), Basis(Vector3.BACK, -0.5))
	_offer(block, "Split firewood", "chop")

	var logs := _at(8.4, -3.2)
	for i in mini(home.logs, 30):
		var row := i / 6
		kit.cone(0.19, 0.16, 3.4, 8, logs + Vector3(0, 0.18 + row * 0.33, 0) + _away(((i % 6) - 2.5) * 0.37 + 0.18 * (row % 2)),
			MeshKit.snowy(Builder.LOG.lightened(0.05 * (i % 4))), _lengthwise())
	if home.felled.size() >= _tree_spots.size():
		_offer(logs, "Haul logs from the woods", "haul")
	var stones := _at(-9.0, -3.0)
	for i in mini(home.stone, 30):
		var turn := i * 2.4
		var out := 0.13 * sqrt(i * 2.0)
		kit.ball(Vector3(0.24, 0.17, 0.2), stones + Vector3(cos(turn) * out, 0.12 + 0.16 * (i / 9), sin(turn) * out),
			MeshKit.snowy(Color(0.5, 0.48, 0.45).darkened(0.05 * (i % 3))), Basis(Vector3.UP, turn), 0.03)
	_offer(_outcrop(), "Pry stone from the bank", "dig_stone", 0, 4.0)

	var bench := _yard(-6.6, -0.6)
	var turned := Basis(Vector3.UP, _land.heading(_z))
	kit.box(Vector3(0.75, 0.09, 1.9), bench + Vector3.UP * 0.82, MeshKit.snowy(Color(0.58, 0.44, 0.30)), turned)
	for x: float in [-0.28, 0.28]:
		for z: float in [-0.8, 0.8]:
			kit.box(Vector3(0.09, 1.0, 0.09), bench + turned * Vector3(x, 0.35, z), Builder.BOARD.darkened(0.2), turned)
	kit.box(Vector3(0.07, 0.05, 0.5), bench + turned * Vector3(0.1, 0.89, 0.3), Color(0.3, 0.31, 0.33), turned)
	kit.box(Vector3(0.12, 0.10, 0.26), bench + turned * Vector3(-0.15, 0.91, -0.45), Color(0.45, 0.32, 0.2), turned)
	_offer(bench, "Make something at the bench", "bench")
	if home.made.has("sledge"):
		var sledge := _at(8.4, -1.1)
		for x: float in [-0.4, 0.4]:
			kit.box(Vector3(0.1, 0.16, 2.3), sledge + turned * Vector3(x, 0.12, 0), Builder.LOG, turned)
		for z in 5:
			kit.box(Vector3(1.0, 0.06, 0.3), sledge + turned * Vector3(0, 0.24, (z - 2) * 0.42), MeshKit.snowy(Builder.BOARD), turned)
	if home.made.has("rack"):
		var rack := _at(-9.2, 2.6)
		for s: float in [-0.8, 0.8]:
			for lean: float in [-0.35, 0.35]:
				kit.box(Vector3(0.07, 1.9, 0.07), rack + turned * Vector3(lean * 0.8, 0.8, s), Builder.LOG, turned * Basis(Vector3.BACK, lean))
		kit.box(Vector3(0.07, 0.07, 1.9), rack + Vector3.UP * 1.62, Builder.LOG, turned)
		for i in mini(home.journey.count("venison"), 6):
			kit.box(Vector3(0.07, 0.5, 0.2), rack + turned * Vector3(0, 1.32, (i - 2.5) * 0.27), Color(0.38, 0.14, 0.10), turned)
		for i in 7:
			kit.ball(Vector3(0.13, 0.1, 0.13), rack + Vector3(cos(i * 0.9) * 0.42, 0.05, sin(i * 0.9) * 0.42), Builder.STONE)

	_draw_water(kit)
	for i in home.journey.lost.size():
		var grave := _at(-3.0 + i * 1.6, 15.5)
		kit.ball(Vector3(0.45, 0.22, 0.95), grave, SOIL.lightened(0.08), turned)
		kit.box(Vector3(0.09, 1.1, 0.09), grave + turned * Vector3(0, 0.5, -0.9), Builder.BOARD, turned)
		kit.box(Vector3(0.55, 0.09, 0.07), grave + turned * Vector3(0, 0.75, -0.9), Builder.BOARD, turned)
	_changing.add_child(kit.node(MeshKit.weathered()))
	if not home.is_built("cabin"):
		_draw_campfire(fire_at())


func _draw_water(kit: MeshKit) -> void:
	var at := _yard(-6.4, 5.6)
	var dug := home.is_fixed("well")
	for i in 9:
		var angle := i * TAU / 9.0
		var high := 0.75 if dug else 0.2
		kit.box(Vector3(0.62, high, 0.3), at + Vector3(cos(angle) * 0.85, high * 0.5 - 0.05, sin(angle) * 0.85),
			MeshKit.snowy(Builder.STONE.darkened(0.06 * (i % 3))), Basis(Vector3.UP, PI / 2.0 - angle))
	kit.cone(0.75, 0.75, 0.04, 10, at + Vector3.UP * (0.3 if dug else 0.06), Color(0.15, 0.24, 0.27))
	if dug:
		for s: float in [-1.0, 1.0]:
			kit.box(Vector3(0.12, 2.1, 0.12), at + _along(s * 0.95) + Vector3.UP, Builder.BOARD)
		kit.cone(0.09, 0.09, 1.9, 7, at + Vector3.UP * 1.9, Builder.LOG, _lengthwise())
	elif home.site.quality["water"] < 2 and home.ablaze == "":
		_offer(at, "Dig a well", "well")
	if home.site.quality["dry"] < 2 and not home.is_fixed("ditch"):
		_offer(_field(-1.3, 1.0), "Dig a ditch against floods", "ditch", 0, 2.4)
	elif home.is_fixed("ditch"):
		for i in 9:
			kit.box(Vector3(0.7, 0.12, 1.6), _field(-0.9 + i * 0.95, 1.16), SOIL.darkened(0.25), Basis(Vector3.UP, _land.heading(_field_z)))


## The campfire everyone lives around until there is a hearth.
func _draw_campfire(at: Vector3) -> void:
	if home.hearth:
		_changing.add_child(Builder.campfire(at))
		return
	var kit := MeshKit.new()
	for i in 8:
		kit.ball(Vector3(0.16, 0.13, 0.16), at + Vector3(cos(i * 0.785) * 0.5, 0.06, sin(i * 0.785) * 0.5), MeshKit.snowy(Builder.STONE))
	for i in 5:
		kit.cone(0.045, 0.035, 0.8, 6, at + Vector3.UP * (0.12 + 0.03 * i), MeshKit.snowy(Color(0.30, 0.22, 0.16)), Basis(Vector3.UP, i * 1.25) * Basis(Vector3.RIGHT, 1.3))
	_changing.add_child(kit.node(MeshKit.weathered()))
	_offer(at, "Light the fire", "light", 0, 2.4)


## Directions beside the cabin: along the road, and away from it.
func _along(distance: float) -> Vector3:
	return Vector3(0, 0, distance).rotated(Vector3.UP, _land.heading(_z))


func _away(distance: float) -> Vector3:
	return Vector3(distance * _side, 0, 0).rotated(Vector3.UP, _land.heading(_z))


func _crosswise() -> Basis:
	return Basis(Vector3.UP, _land.heading(_z)) * Basis(Vector3.BACK, PI / 2.0)


func _lengthwise() -> Basis:
	return Basis(Vector3.UP, _land.heading(_z)) * Basis(Vector3.RIGHT, PI / 2.0)


const STRIP_WORDS := {
	"plow": "Plow this strip", "plant": "Plant this strip", "hoe": "Hoe the %s", "harvest": "Harvest the %s", "mulch": "Spread straw over this strip",
}


func _draw_field() -> void:
	var soil := MeshKit.new()
	var any := false
	var plants: Array[Transform3D] = []
	var ripe: Array[Transform3D] = []
	var weeds: Array[Transform3D] = []
	var wheat: Array[Transform3D] = []
	var wheat_ripe: Array[Transform3D] = []
	var vines: Array[Transform3D] = []
	var pumpkins: Array[Transform3D] = []
	var straw: Array[Transform3D] = []
	var luck := RandomNumberGenerator.new()
	luck.seed = 77
	var turned := Basis(Vector3.UP, _land.heading(_field_z + 6.0))
	for i in Homestead.STRIPS:
		var strip := home.strips[i]
		var job := home.strip_job(i)
		if job == "" and home.straw > 0 and strip["ground"] == Homestead.Ground.PLANTED and not strip.get("mulched", false):
			job = "mulch"
		if job != "":
			var words: String = STRIP_WORDS[job]
			_offer(_field(i + 0.5, 0.45), words % home.crop_in(i) if words.contains("%") else words, job, i, 3.0)
		if strip["ground"] == Homestead.Ground.SOD:
			continue
		any = true
		_world.mow(_field(i + 0.5, 0.5), Vector2(FIELD_DEPTH, STRIP + 0.1), turned.get_euler().y)
		var stubble: bool = strip["ground"] == Homestead.Ground.STUBBLE
		var tone := SOIL.lightened(0.12) if stubble else SOIL
		for ridge in 3:
			for part in 11:
				var at := _field(i + (ridge + 0.5) / 3.0, (part + 0.5) / 11.0)
				var next := _field(i + (ridge + 0.5) / 3.0, (part + 1.5) / 11.0)
				var facing := Basis.looking_at(next - at, Vector3.UP)
				soil.box(Vector3(0.62, 0.22, 1.12), at, MeshKit.snowy(tone.darkened(0.07 * ((part * 5 + ridge) % 3))), facing)
				soil.box(Vector3(0.28, 0.14, 1.12), at + Vector3.UP * 0.12, MeshKit.snowy(tone.lightened(0.05)), facing)
				if stubble:
					soil.cone(0.025, 0.02, 0.3, 5, at + Vector3.UP * 0.28, Color(0.68, 0.57, 0.34))
		if stubble:
			for shock in 2:
				var at := _field(i + 0.5, 0.25 + shock * 0.5)
				soil.cone(0.55, 0.12, 1.7, 9, at + Vector3.UP * 0.85, MeshKit.snowy(Color(0.66, 0.54, 0.30)))
				soil.cone(0.14, 0.32, 0.35, 9, at + Vector3.UP * 1.8, MeshKit.snowy(Color(0.72, 0.60, 0.35)))
		if strip["ground"] != Homestead.Ground.PLANTED:
			continue
		if strip.get("mulched", false):
			for part in 260:
				straw.append(Transform3D(Basis(Vector3.UP, luck.randf() * TAU), _field(i + luck.randf(), luck.randf()) + Vector3.UP * 0.17))
		var grown: float = strip["grown"]
		if home.crop_in(i) == "wheat":
			# Short and green through winter, then up and gold by early summer.
			var high := 0.2 + 0.8 * smoothstep(0.55, 0.9, grown)
			for part in int(420 * (1.0 - float(strip["harm"]) * 0.8)):
				var at := _field(i + luck.randf(), luck.randf()) + Vector3.UP * 0.08
				(wheat_ripe if grown > 0.93 else wheat).append(Transform3D(Basis(Vector3.UP, luck.randf() * TAU).scaled(
					Vector3(1.0, high * luck.randf_range(0.85, 1.1) * clampf(grown * 12.0, 0.2, 1.0), 1.0)), at))
			continue
		if home.crop_in(i) == "pumpkins":
			for part in int(34 * (1.0 - float(strip["harm"]) * 0.8)):
				var at := _field(i + luck.randf_range(0.1, 0.9), (part + luck.randf()) / 34.0) + Vector3.UP * 0.1
				var size := clampf(grown * 1.6, 0.15, 1.0) * luck.randf_range(0.8, 1.2)
				var stand := Transform3D(Basis(Vector3.UP, luck.randf() * TAU).scaled(Vector3.ONE * size), at)
				vines.append(stand)
				if grown > 0.6 and part % 2 == 0:
					pumpkins.append(stand.scaled_local(Vector3.ONE * smoothstep(0.5, 1.0, grown)))
			continue
		for ridge in 3:
			for part in 17:
				var keep := luck.randf()
				var size := maxf(sqrt(grown), 0.09) * luck.randf_range(0.85, 1.1)
				var at := _field(i + (ridge + 0.5) / 3.0, (part + 0.5) / 17.0) + Vector3.UP * 0.12
				var stand := Transform3D(Basis(Vector3.UP, luck.randf() * TAU).scaled(Vector3.ONE * size), at)
				if keep > float(strip["harm"]) * 0.8:
					(ripe if grown >= 0.95 else plants).append(stand)
		for part in int(float(strip["weeds"]) * 110.0):
			var at := _field(i + luck.randf(), luck.randf())
			weeds.append(Transform3D(Basis(Vector3.UP, luck.randf() * TAU).scaled(Vector3.ONE * luck.randf_range(0.6, 1.3)), at))
	if any:
		_changing.add_child(soil.node(MeshKit.weathered()))
	_crowd(_corn(false), plants)
	_crowd(_corn(true), ripe)
	_crowd(_wheat(Color(0.36, 0.52, 0.20)), wheat)
	_crowd(_wheat(Color(0.83, 0.67, 0.33)), wheat_ripe)
	_crowd(_vine(), vines)
	var pumpkin := MeshKit.new()
	pumpkin.ball(Vector3(0.24, 0.17, 0.24), Vector3(0.22, 0.14, 0.1), Color(0.86, 0.44, 0.12), Basis.IDENTITY, 0.02)
	pumpkin.cone(0.03, 0.02, 0.1, 5, Vector3(0.22, 0.34, 0.1), Color(0.40, 0.42, 0.20))
	_crowd(pumpkin.build(MeshKit.painted()), pumpkins)
	var tuft := MeshKit.new()
	for i in 5:
		var lean := Basis(Vector3.UP, i * 1.26) * Basis(Vector3.RIGHT, 0.5)
		tuft.cone(0.035, 0.0, 0.42, 3, lean.y * 0.2 + Vector3.UP * 0.1, Color(0.32, 0.45, 0.16).darkened(0.08 * (i % 3)), lean)
	_crowd(tuft.build(MeshKit.painted()), weeds)
	var litter := MeshKit.new()
	for i in 9:
		litter.box(Vector3(0.016, 0.014, 0.42), Vector3(cos(i * 2.4) * 0.12, 0.01 * i, sin(i * 2.4) * 0.12), Color(0.80, 0.68, 0.40).darkened(0.07 * (i % 4)),
			Basis(Vector3.UP, i * 1.9) * Basis(Vector3.RIGHT, 0.12 * (i % 3 - 1)))
	_crowd(litter.build(MeshKit.painted()), straw)


func _crowd(mesh: Mesh, stands: Array[Transform3D]) -> void:
	if stands.is_empty():
		return
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = mesh
	group.instance_count = stands.size()
	for i in stands.size():
		group.set_instance_transform(i, stands[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = group
	_changing.add_child(node)


## A tuft of wheat, a meter tall.
static func _wheat(tone: Color) -> ArrayMesh:
	var kit := MeshKit.new()
	for i in 5:
		var lean := Basis(Vector3.UP, i * 1.26) * Basis(Vector3.RIGHT, 0.10 + 0.04 * (i % 3))
		var foot := Vector3(cos(i * 1.26), 0, sin(i * 1.26)) * 0.07
		kit.cone(0.014, 0.008, 0.9, 3, foot + lean.y * 0.45, tone.darkened(0.12), lean)
		kit.cone(0.024, 0.012, 0.17, 4, foot + lean.y * 0.95, tone.lightened(0.06 * (i % 2)), lean)
	return kit.build(MeshKit.painted())


static func _vine() -> ArrayMesh:
	var kit := MeshKit.new()
	for i in 6:
		var turn := i * 1.05
		kit.ball(Vector3(0.19, 0.025, 0.17), Vector3(cos(turn) * 0.32, 0.14 + 0.05 * (i % 3), sin(turn) * 0.32),
			Color(0.27, 0.43, 0.16).lightened(0.05 * (i % 3)), Basis(Vector3.UP, turn) * Basis(Vector3.BACK, 0.25), 0.02)
	return kit.build(MeshKit.painted())


## One corn plant, two meters tall and a little more.
static func _corn(ripe: bool) -> ArrayMesh:
	var kit := MeshKit.new()
	var green := Color(0.72, 0.60, 0.33) if ripe else Color(0.30, 0.48, 0.17)
	kit.cone(0.032, 0.014, 2.1, 5, Vector3(0, 1.05, 0), green.darkened(0.1))
	for i in 8:
		var turn := i * 2.5
		var y := 0.3 + i * 0.21
		var out := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, 0.7 if not ripe else 0.95)
		var rise := out.y * 0.42
		var tone := green.lightened(0.05 * (i % 3))
		kit.box(Vector3(0.085, 0.85, 0.008), Vector3(0, y, 0) + rise, tone, out)
		var droop := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, 1.9 if not ripe else 2.5)
		kit.box(Vector3(0.06, 0.45, 0.008), Vector3(0, y, 0) + out.y * 0.84 + droop.y * 0.2, tone.lightened(0.05), droop)
	for i in 5:
		var lean := Basis(Vector3.UP, i * 1.26) * Basis(Vector3.RIGHT, 0.4)
		kit.cone(0.012, 0.004, 0.36, 3, Vector3(0, 2.05, 0) + lean.y * 0.18, Color(0.78, 0.66, 0.36), lean)
	for side: float in [-1.0, 1.0]:
		var lean := Basis(Vector3.BACK, side * 0.45)
		kit.cone(0.05, 0.02, 0.3, 6, Vector3(-side * 0.07, 1.05 + 0.12 * side, 0) + lean.y * 0.1,
			Color(0.86, 0.68, 0.28) if ripe else Color(0.45, 0.58, 0.24), lean)
	return kit.build(MeshKit.painted())


func _draw_garden() -> void:
	var middle := _at(-11.5, 4.0)
	var job := home.garden_job()
	if job != "" and (home.garden >= 0 or home.why_not("garden") == ""
			or Almanac.season(home.journey.day) in ["Spring", "Summer"]):
		_offer(middle, "Dig the potatoes" if job == "dig_garden" else "Plant the garden", job, 0, 3.2)
	if home.garden < 0:
		return
	var kit := MeshKit.new()
	_world.mow(middle, Vector2(4.6, 4.2), _land.heading(_z))
	var grown := clampf(home.garden / 9.0, 0.12, 1.0)
	for row in 4:
		for i in 7:
			var at := _at(-13.2 + row * 1.1, 2.3 + i * 0.58)
			kit.box(Vector3(0.62, 0.2, 0.62), at, SOIL.darkened(0.05 * ((i + row) % 3)), Basis(Vector3.UP, _land.heading(_z)))
			if row == 3:
				kit.box(Vector3(0.04, 1.5, 0.04), at + Vector3.UP * 0.7, Builder.BOARD)
				for leaf in int(6.0 * grown):
					kit.ball(Vector3(0.13, 0.12, 0.13), at + Vector3(sin(leaf * 2.0) * 0.1, 0.25 + leaf * 0.22, cos(leaf * 2.0) * 0.1), Color(0.28, 0.45, 0.17), Basis.IDENTITY, 0.02)
			else:
				var tone: Color = [Color(0.42, 0.56, 0.36), Color(0.26, 0.42, 0.16), Color(0.36, 0.50, 0.20)][row]
				kit.ball(Vector3(0.27, 0.2, 0.27) * grown, at + Vector3.UP * (0.1 + 0.12 * grown), tone, Basis(Vector3.UP, i), 0.03)
	_changing.add_child(kit.node())


## A rail fence that zigzags around the field, with a gap at the front corner.
func _draw_fence() -> void:
	var stage := int(home.built["fence"])
	if stage < 3:
		_offer(_field(-0.8, 0.0), home.next_stage("fence")[0], "fence", 0, 3.0)
	if stage <= _fence_up:
		return
	# From the gap, back along the near side, across the far end, and home again.
	var corners: Array[Vector2] = [Vector2(-0.7, 0.0), Vector2(-0.7, 1.1), Vector2(6.7, 1.1), Vector2(6.7, -0.12), Vector2(1.0, -0.12)]
	var kit := MeshKit.new()
	for leg in corners.size() - 1:
		# The first two legs are the first stage, then one leg each.
		var at_stage := maxi(leg, 1)
		if at_stage <= _fence_up or at_stage > stage:
			continue
		var from := corners[leg]
		var to := corners[leg + 1]
		var long := _field(from.x, from.y).distance_to(_field(to.x, to.y))
		var panels := maxi(2, int(long / 2.5))
		for panel in panels:
			var ends: Array[Vector3] = []
			for end in 2:
				var part := from.lerp(to, float(panel + end) / panels)
				var shift := 0.35 if (panel + end) % 2 == 1 else -0.35
				var at := _field(part.x, part.y)
				at += _along(shift) if absf(from.x - to.x) < 0.1 else _away(shift)
				ends.append(_land.on_ground(at.x, at.z))
			var facing := Basis.looking_at(ends[1] - ends[0], Vector3.UP)
			var reach := ends[0].distance_to(ends[1]) + 0.4
			var middle := (ends[0] + ends[1]) * 0.5
			for rail in 5:
				kit.box(Vector3(0.11, 0.11, reach), middle + Vector3.UP * (0.12 + rail * 0.23 + 0.11 * (panel % 2)),
					MeshKit.snowy(Color(0.47, 0.41, 0.34).lightened(0.05 * ((rail + panel) % 3))), facing)
			var shape := BoxShape3D.new()
			shape.size = Vector3(0.2, 1.4, reach)
			_builder.wall(shape, Transform3D(facing, middle + Vector3.UP * 0.6))
	add_child(kit.node(MeshKit.weathered()))
	_fence_up = stage


func _draw_barn() -> void:
	if home.is_built("barn"):
		if not _barn_up:
			_barn_up = true
			_builder.house(_barn_z, _side, _setback, BARN, {
				"wall": Builder.BOARD, "barn": true, "chimneys": 0, "inside": "barn", "rise": 3.0,
			})
		return
	if not home.is_built("cabin"):
		return
	var stage := int(home.built["barn"])
	_offer(_land.by_road(_barn_z, _side * (_setback - 1.6)), home.next_stage("barn")[0], "barn", 0, 4.2)
	var node := Node3D.new()
	node.position = _barn_middle()
	node.position.y = maxf(node.position.y, _land.by_road(_barn_z, _side * (_setback - 1.6)).y)
	node.rotation.y = _land.heading(_barn_z) - _side * PI / 2.0
	_changing.add_child(node)
	var kit := MeshKit.new()
	for i in 4:
		for back: float in [-1.0, 1.0]:
			var x := (i - 1.5) / 3.0 * (BARN.x - 0.3)
			if stage == 0:
				if i == 0 or i == 3:
					kit.box(Vector3(0.06, 1.2, 0.06), Vector3(x, 0.2, back * BARN.y * 0.5), Builder.BOARD)
			else:
				kit.box(Vector3(0.24, 4.0, 0.24), Vector3(x, 1.15, back * (BARN.y * 0.5 - 0.15)), Builder.LOG)
	if stage > 0:
		for back: float in [-1.0, 1.0]:
			kit.box(Vector3(BARN.x, 0.22, 0.22), Vector3(0, 3.15, back * (BARN.y * 0.5 - 0.15)), MeshKit.snowy(Builder.LOG))
			kit.box(Vector3(0.22, 0.22, BARN.y), Vector3(back * (BARN.x * 0.5 - 0.15), 3.15, 0), MeshKit.snowy(Builder.LOG))
	if stage > 1:
		for i in 26:
			var tone := Builder.BOARD.darkened(0.06 * (i * 7 % 4))
			var x := (i + 0.5) / 26.0 * BARN.x - BARN.x * 0.5
			kit.box(Vector3(0.28, 3.0, 0.06), Vector3(x, 1.6, -BARN.y * 0.5), tone)
			if absf(x) > 1.8:
				kit.box(Vector3(0.28, 3.0, 0.06), Vector3(x, 1.6, BARN.y * 0.5), tone)
		for i in 22:
			var z := (i + 0.5) / 22.0 * BARN.y - BARN.y * 0.5
			for side: float in [-1.0, 1.0]:
				kit.box(Vector3(0.06, 3.0, 0.29), Vector3(side * BARN.x * 0.5, 1.6, z), Builder.BOARD.darkened(0.06 * (i * 5 % 4)))
	node.add_child(kit.node(MeshKit.weathered()))


## The smokehouse and the root cellar, and the places to build them.
func _draw_keeping() -> void:
	if not home.is_built("cabin"):
		return
	var turned := Basis(Vector3.UP, _land.heading(_z))
	var kit := MeshKit.new()
	var shed := _at(8.3, 7.2)
	var stage := int(home.built["smokehouse"])
	if stage < 2:
		_offer(shed, home.next_stage("smokehouse")[0], "smokehouse", 0, 3.0)
	else:
		_offer(shed, "Put food by", "keep", 0, 3.0)
	if stage > 0:
		_world.mow(shed, Vector2(3.6, 3.6), _land.heading(_z))
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 0.0, 1.0]:
				kit.box(Vector3(0.5, 0.6, 0.5), shed + turned * Vector3(x, 0.0, z), MeshKit.snowy(Builder.STONE.darkened(0.05 * absf(z))), turned)
		for i in 7:
			var tone := MeshKit.snowy(Builder.LOG.darkened(0.12 - 0.04 * (i % 3)))
			var y := 0.4 + i * 0.25
			var long := 2.6 if i % 2 == 0 else 2.2
			for x: float in [-1.0, 1.0]:
				# The door is in the wall that faces the road.
				if x == -_side and i < 6:
					for z: float in [-0.78, 0.78]:
						kit.box(Vector3(0.22, 0.24, 0.62), shed + turned * Vector3(x, y, z), tone, turned)
				else:
					kit.box(Vector3(0.22, 0.24, long), shed + turned * Vector3(x, y, 0), tone, turned)
				kit.box(Vector3(4.8 - long, 0.24, 0.22), shed + turned * Vector3(0, y, x), tone, turned)
		kit.box(Vector3(0.06, 1.45, 0.95), shed + turned * Vector3(-_side * 1.03, 1.0, 0), Builder.BOARD.darkened(0.25), turned)
	if stage > 1:
		for s: float in [-1.0, 1.0]:
			kit.box(Vector3(1.75, 0.07, 3.0), shed + turned * Vector3(s * 0.72, 2.45, 0), MeshKit.snowy(Builder.SHINGLE), turned * Basis(Vector3.BACK, -s * 0.72))
			for i in 4:
				kit.box(Vector3(1.9 - i * 0.48, 0.26, 0.14), shed + turned * Vector3(0, 2.16 + i * 0.24, s * 1.05), Builder.LOG.darkened(0.1), turned)
		if home.journey.count("cured") > 0 and home.hearth:
			Builder._smoke(_changing, shed + Vector3.UP * 2.9, 0.25)
	var mound := _at(-9.6, 8.0)
	stage = int(home.built["cellar"])
	if stage < 2:
		_offer(mound, home.next_stage("cellar")[0], "cellar", 0, 3.0)
	if stage > 0:
		_world.mow(mound, Vector2(5.0, 5.0), _land.heading(_z))
		var front := -_side
		if stage == 1:
			kit.box(Vector3(2.4, 0.1, 1.8), mound + Vector3.UP * 0.04, Color(0.10, 0.07, 0.05), turned)
			for i in 9:
				kit.ball(Vector3(0.7, 0.42, 0.6), mound + turned * Vector3(-front * 1.5 + 0.3 * (i % 3 - 1), 0.12, (i - 4) * 0.36), SOIL.lightened(0.05 * (i % 3)), Basis(Vector3.UP, i), 0.06)
		else:
			kit.ball(Vector3(2.3, 1.45, 2.0), mound + turned * Vector3(-front * 0.4, -0.05, 0), MeshKit.snowy(Color(0.34, 0.36, 0.20)), turned, 0.1)
			for z: float in [-0.75, 0.75]:
				for i in 5:
					kit.box(Vector3(0.7, 0.3, 0.45), mound + turned * Vector3(front * 1.6, 0.1 + i * 0.3, z), MeshKit.snowy(Builder.STONE.darkened(0.06 * ((i + int(z > 0.0)) % 3))), turned)
			kit.box(Vector3(0.8, 0.2, 2.1), mound + turned * Vector3(front * 1.6, 1.62, 0), MeshKit.snowy(Builder.LOG), turned)
			kit.box(Vector3(0.08, 1.5, 1.08), mound + turned * Vector3(front * 1.72, 0.75, 0), Builder.BOARD.darkened(0.1), turned)
	var barrel := _yard(-6.6, -2.4)
	if home.made.has("barrel"):
		kit.cone(0.27, 0.31, 0.45, 12, barrel + Vector3.UP * 0.2, Room.WOOD)
		kit.cone(0.31, 0.27, 0.45, 12, barrel + Vector3.UP * 0.65, MeshKit.snowy(Room.WOOD))
		for y: float in [0.15, 0.72]:
			kit.cone(0.315, 0.315, 0.05, 12, barrel + Vector3.UP * y, Room.IRON)
	if home.made.has("rack"):
		_offer(_at(-9.2, 2.6), "Put food by", "keep", 0, 2.4)
	if home.made.has("barrel") or int(home.built["smokehouse"]) + int(home.built["cellar"]) > 0:
		_changing.add_child(kit.node(MeshKit.weathered()))


## What stands between the field and the weather, and the crows.
func _draw_shelter() -> void:
	var kit := MeshKit.new()
	if home.made.has("scarecrow"):
		var at := _field(3.0, 0.5)
		var facing := Basis(Vector3.UP, _land.heading(_field_z) - _side * PI / 2.0)
		var cloth := MeshKit.snowy(Color(0.34, 0.36, 0.42))
		kit.box(Vector3(0.08, 2.5, 0.08), at + Vector3.UP * 1.1, Builder.LOG)
		kit.box(Vector3(1.7, 0.07, 0.07), at + Vector3.UP * 1.75, Builder.LOG, facing)
		kit.limb([at + Vector3.UP * 1.05, at + Vector3.UP * 1.45, at + Vector3.UP * 1.85] as Array[Vector3], [0.27, 0.20, 0.17] as Array[float], cloth, 9)
		for x: float in [-1.0, 1.0]:
			kit.limb([at + facing * Vector3(x * 0.12, 1.78, 0), at + facing * Vector3(x * 0.72, 1.70, 0)] as Array[Vector3], [0.10, 0.12] as Array[float], cloth, 7)
			for i in 4:
				kit.cone(0.012, 0.005, 0.26, 4, at + facing * Vector3(x * 0.86, 1.68 - 0.03 * i, 0.03 * (i - 1.5)), Color(0.78, 0.66, 0.38), facing * Basis(Vector3.BACK, -x * (1.3 + 0.16 * i)))
		kit.ball(Vector3(0.14, 0.17, 0.14), at + Vector3.UP * 2.08, Color(0.72, 0.62, 0.44), Basis.IDENTITY, 0.01)
		kit.cone(0.29, 0.27, 0.03, 12, at + Vector3.UP * 2.2, MeshKit.snowy(Color(0.40, 0.31, 0.20)), Basis(Vector3.BACK, 0.1))
		kit.cone(0.15, 0.12, 0.17, 10, at + Vector3.UP * 2.29, MeshKit.snowy(Color(0.40, 0.31, 0.20)), Basis(Vector3.BACK, 0.1))
	if home.is_built("windbreak"):
		var luck := RandomNumberGenerator.new()
		luck.seed = 31
		for i in 60:
			var at := _field(-0.8 + i * 0.128, 1.34)
			if i % 5 == 0:
				kit.box(Vector3(0.1, 2.3, 0.1), at + Vector3.UP * 0.9, Builder.LOG)
			for layer in 3:
				var lean := Basis(Vector3.UP, luck.randf() * TAU) * Basis(Vector3.RIGHT, luck.randf_range(0.5, 1.1))
				kit.cone(0.24, 0.02, luck.randf_range(0.8, 1.2), 5, at + Vector3.UP * (0.3 + layer * 0.5) + Vector3(luck.randf_range(-0.12, 0.12), 0, 0),
					MeshKit.snowy(Color(0.19, 0.28, 0.16).lightened(luck.randf() * 0.1)), lean)
	elif home.is_built("cabin"):
		_offer(_field(3.0, 1.34), home.next_stage("windbreak")[0], "windbreak", 0, 3.2)
	if home.made.has("scarecrow") or home.is_built("windbreak"):
		_changing.add_child(kit.node(MeshKit.weathered()))


## The barn on fire, and what you can do about it.
func _draw_blaze() -> void:
	if home.ablaze != "barn":
		return
	var heading := _land.heading(_barn_z)
	var left := Homestead.BUCKETS - home.doused
	for i in 2 + left * 2:
		var x := (i % 4 - 1.5) * 1.7
		var at := _barn_middle() + Vector3(-_side * (BARN.y * 0.5 - 0.2 - 2.2 * (i / 4)), 2.9 + 0.8 * (i / 4), x).rotated(Vector3.UP, heading)
		_changing.add_child(Builder.flames(at, 2.6 - 0.3 * (i % 3)))
	if bucket:
		_offer(_land.by_road(_barn_z, _side * (_setback - 1.6)), "Throw the water on the fire", "douse", 0, 6.0)
	else:
		_offer(_yard(-6.4, 5.6), "Fill the bucket", "bucket", 0, 3.6)


## Your family, out in the yard in fair weather and by the fire otherwise.
## Anyone sick is in bed or in the wagon, and babies are in the cradle.
func _draw_family() -> void:
	var journey := home.journey
	var sky := home.weather()
	var out := home.warmth() > 5.0 and sky in ["clear", "cloudy", "fog"]
	var room := _own_room() if home.is_built("cabin") else null
	var yard: Array[Vector3] = [
		_yard(-8.2, -1.2), _yard(-10.2, 0.8, 0.8), _at(5.0, -2.6), _at(2.4, -5.4), _at(-5.0, -5.2), _at(7.0, -5.0), _at(-11.5, -2.4),
		_at(-0.8, -5.8), _at(10.6, -4.8), _at(-8.0, -4.6), _at(4.2, -4.2), _at(-2.8, -4.3), _at(12.0, -3.4),
	]
	if home.garden >= 0:
		yard[1] = _at(-9.8, 4.6)
	var indoors: Array[Vector2] = [
		Vector2(1.3, 0.9), Vector2(-0.4, 1.4), Vector2(0.6, 1.6), Vector2(-1.4, 1.7), Vector2(1.6, 1.8), Vector2(-0.7, 0.5),
		Vector2(0.5, 0.4), Vector2(2.0, -0.9), Vector2(-1.9, 0.6), Vector2(1.2, -0.2), Vector2(-1.7, -0.3), Vector2(0.1, 2.0), Vector2(1.0, 2.1),
	]
	var babies := 0
	for who in range(1, journey.names.size()):
		if journey.lost.has(who) or home.ill[who] != "":
			continue
		if journey.age(who) < 1:
			if room != null:
				_cradle(room.spot(room.size.x * 0.5 - 1.5, 1.45 + 0.7 * babies), room.node.rotation.y)
				babies += 1
			continue
		var place := (who - 1) % yard.size()
		var body := People.figure(_looks(who))
		if out or room == null:
			body.position = yard[place] if out else _at(-3.0, -5.0) + Vector3(cos(who * 2.1), 0, sin(who * 2.1)) * 1.4
			body.position.y = _land.height(body.position.x, body.position.z)
			var to := (_at(-3.0, -5.0) if room == null else door()) - body.position
			body.rotation.y = atan2(-to.x, -to.z)
		else:
			var inside := indoors[place]
			body.position = room.spot(inside.x, inside.y)
			body.rotation.y = room.node.rotation.y + PI + 0.5 * (who % 4 - 2)
		_changing.add_child(body)


## Everyone's clothes and hair, the same each time. Children grow year by year.
func _looks(who: int) -> Dictionary:
	var journey := home.journey
	var woman := journey.is_woman(who)
	var years := journey.age(who)
	var look := {}
	if who == 1:
		look = {"woman": true, "coat": Color("5a6a7a"), "apron": Color("d8d0bc")}
		if journey.plays_woman:
			look = {"coat": Color("56483a"), "sleeves": true, "hair": Color("5a3a22"), "beard": true}
	elif who == 2:
		look = {"woman": true, "coat": Color("7a5a4c"), "hair": Color("7a4a26"), "apron": Color("cfc6b0")}
	elif who == 3:
		look = {"coat": Color("6a6248"), "sleeves": true, "hair": Color("6b4526")}
	else:
		var luck := RandomNumberGenerator.new()
		luck.seed = int(journey.kin[who]["looks"])
		var coats := ["5a6a7a", "7a5a4c", "6b5a74", "4f6a58", "8a6a44", "6a6248", "74504c", "4c5670"]
		var hairs := ["5a3a22", "7a4a26", "3a2618", "9a6a38", "6b4526", "241a14"]
		look = {"coat": Color(coats[luck.randi() % coats.size()]), "hair": Color(hairs[luck.randi() % hairs.size()])}
		if woman:
			look["woman"] = true
			if luck.randf() < 0.6:
				look["apron"] = Color("d3cab4")
		else:
			look["sleeves"] = true
			if years >= 20 and luck.randf() < 0.5:
				look["beard"] = true
	if years < 18:
		look["tall"] = lerpf(0.42, 0.95 if woman else 1.0, pow(clampf(years / 17.0, 0.0, 1.0), 0.8))
		look["head"] = lerpf(1.45, 1.0, clampf(years / 15.0, 0.0, 1.0))
	return look


func _cradle(at: Vector3, turn: float) -> void:
	var kit := MeshKit.new()
	var turned := Basis(Vector3.UP, turn)
	kit.box(Vector3(0.42, 0.06, 0.8), at + Vector3.UP * 0.16, Room.WOOD, turned)
	for x: float in [-0.22, 0.22]:
		kit.box(Vector3(0.04, 0.26, 0.8), at + turned * Vector3(x, 0.27, 0), Room.WOOD, turned)
	for z: float in [-0.4, 0.4]:
		kit.box(Vector3(0.46, 0.42 if z < 0.0 else 0.28, 0.04), at + turned * Vector3(0, 0.33 if z < 0.0 else 0.27, z), Room.WOOD.darkened(0.1), turned)
		kit.box(Vector3(0.6, 0.06, 0.05), at + turned * Vector3(0, 0.05, z * 0.7), Room.DARK_WOOD, turned)
	kit.ball(Vector3(0.17, 0.09, 0.3), at + turned * Vector3(0, 0.27, 0.06), Color("d8d2c0"), turned)
	kit.ball(Vector3(0.075, 0.075, 0.08), at + turned * Vector3(0, 0.32, -0.24), People.SKIN, turned)
	_changing.add_child(kit.node())
