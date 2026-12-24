class_name Woods
extends Node3D
## Every tree in one stretch of land. Those close to you are whole, and pictures
## of the same trees stand in for them further off.

## The trees in art/trees, in the order of their pictures in far_trees.png.
const KINDS: Array[String] = ["oak", "maple", "ash", "poplar", "pine"]
const PINE := 4
const BARK_LAYERS: Array[int] = [0, 0, 1, 1, 2]
## The height and width of the square each tree was pictured in, in meters.
const PICTURE_SIZE := 17.0
## Fall colors of each kind. Pines keep theirs all year.
const FALL: Array[Array] = [
	[Color("7a4a2a"), Color("8a5a30"), Color("6e4028"), Color("93683a"), Color("6f6335")],
	[Color("a03a20"), Color("b4562a"), Color("c07a34"), Color("8c2f20"), Color("a8652e")],
	[Color("b08a3a"), Color("8f7a3c"), Color("7c4a42"), Color("a0883e")],
	[Color("c89a35"), Color("b98a30"), Color("a58c3c"), Color("cfa844")],
	[Color("3a4a30"), Color("435238"), Color("33442c")],
]
## How far every leaf is drawn at each level of graphics, and how far the lighter
## trees go on past that before pictures take over.
const FULL: Array[float] = [14.0, 24.0, 42.0]
const REACH: Array[float] = [34.0, 62.0, 95.0]
## How far off the pictures of trees near the road are still drawn, in a long
## stretch of country. The ones on the hills are always there.
const PICTURES_END: Array[float] = [420.0, 650.0, 900.0]
## Trees are drawn in squares this wide, so the ones behind you are skipped.
const CELL := 32.0
## Wider in a long stretch of country, where so many more are in view.
const LONG_CELL := 48.0
const FAR_CELL := 220.0

static var _meshes: Array[ArrayMesh] = []
static var _light: Array[ArrayMesh] = []
static var _shade: Array[ArrayMesh] = []
static var _cards: Array[Mesh] = []

var _land: Land
var _rng: RandomNumberGenerator
var _queue := {}
## The full, light, shadow and pictured copies of the same trees.
var _pairs: Array[Array] = []


func _init(land: Land, luck: RandomNumberGenerator) -> void:
	_land = land
	_rng = luck
	name = "Woods"
	Settings.graphics_changed.connect(func() -> void:
		for pair in _pairs:
			_set_reach(pair))


## One whole tree. The kinds are listed in [constant KINDS].
static func whole(kind: int) -> ArrayMesh:
	if _meshes.is_empty():
		for i in KINDS.size():
			var bark := ShaderMaterial.new()
			bark.shader = preload("res://shaders/bark.gdshader")
			bark.set_shader_parameter("colors", preload("res://art/textures/bark_color.jpg"))
			bark.set_shader_parameter("slopes", preload("res://art/textures/bark_normal.jpg"))
			bark.set_shader_parameter("layer", float(BARK_LAYERS[i]))
			var leaves := ShaderMaterial.new()
			leaves.shader = preload("res://shaders/leaves.gdshader")
			leaves.set_shader_parameter("sprigs", preload("res://art/textures/leaves.png"))
			leaves.set_shader_parameter("evergreen", i == PINE)
			var shade := ShaderMaterial.new()
			shade.shader = preload("res://shaders/tree_shade.gdshader")
			shade.set_shader_parameter("evergreen", i == PINE)
			for copy: Array in [["", _meshes, leaves], ["_light", _light, leaves], ["_shade", _shade, shade]]:
				var mesh: ArrayMesh = load("res://art/trees/%s%s.res" % [KINDS[i], copy[0]])
				mesh.surface_set_material(0, bark)
				mesh.surface_set_material(1, copy[2])
				copy[1].append(mesh)
	return _meshes[kind]


static func _picture(kind: int) -> Mesh:
	if _cards.is_empty():
		for i in KINDS.size():
			var paint := ShaderMaterial.new()
			paint.shader = preload("res://shaders/far_tree.gdshader")
			paint.set_shader_parameter("pictures", load("res://art/textures/far_trees.png"))
			paint.set_shader_parameter("kind", float(i))
			paint.set_shader_parameter("evergreen", i == PINE)
			var card := QuadMesh.new()
			card.size = Vector2.ONE * PICTURE_SIZE
			card.center_offset = Vector3.UP * PICTURE_SIZE * 0.5
			card.material = paint
			_cards.append(card)
	return _cards[kind]


## Picks a kind of tree. [param stand] runs from about -0.5 to 0.5 and changes
## slowly over the land, so the same kinds keep company.
func pick(stand: float, pines: float) -> int:
	if _rng.randf() < pines:
		return PINE
	return clampi(int((stand * 1.4 + 0.5 + _rng.randf_range(-0.35, 0.35)) * 4.0), 0, 3)


## Remembers a tree until [method plant]. Far ones are only ever pictures.
func add(kind: int, x: float, z: float, size: float, far := false) -> void:
	var colors: Array = FALL[kind]
	var leaves: Color = colors[_rng.randi() % colors.size()].lerp(colors[_rng.randi() % colors.size()], _rng.randf())
	leaves.a = _rng.randf()
	var turned := Basis(Vector3.UP, _rng.randf() * TAU).scaled(
		Vector3(size, size * _rng.randf_range(0.9, 1.15), size)
	)
	var stand := Transform3D(turned, _land.on_ground(x, z) + Vector3.DOWN * (1.2 if far else 0.15))
	var area := FAR_CELL if far else (CELL if _land.place.long == 0.0 else LONG_CELL)
	var key := [kind, far, floori(x / area), floori(z / area)]
	if not _queue.has(key):
		_queue[key] = []
	_queue[key].append([stand, leaves])


func plant() -> void:
	for key: Array in _queue:
		var trees: Array = _queue[key]
		# Placed at the middle of its trees, so its bounds and sorting are sensible.
		var middle := Vector3.ZERO
		for tree: Array in trees:
			middle += tree[0].origin / trees.size()
		var pictured := _group(_picture(key[0]), trees, middle)
		# The card turns to face you, so it needs room on every side.
		pictured.custom_aabb = pictured.get_aabb().grow(6.0)
		# When the sun is low their shadows are slow to draw, and too far off to miss.
		pictured.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if key[1] or _land.outside(middle.x, middle.z) > REACH[Settings.HIGH] + CELL:
			continue
		var near := _group(whole(key[0]), trees, middle)
		var light := _group(_light[key[0]], trees, middle)
		# Plainer trees cast the shadows for both.
		near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shade := _group(_shade[key[0]], trees, middle)
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		var copies := [near, light, shade, pictured]
		_pairs.append(copies)
		_set_reach(copies)
	_queue.clear()


func _set_reach(copies: Array) -> void:
	var full := FULL[Settings.graphics]
	var reach := REACH[Settings.graphics]
	copies[0].visibility_range_end = full
	copies[1].visibility_range_begin = full
	copies[1].visibility_range_end = reach
	copies[2].visibility_range_end = reach * 1.4
	copies[3].visibility_range_begin = reach
	if _land.place.long > 0.0:
		copies[3].visibility_range_end = PICTURES_END[Settings.graphics]


func _group(mesh: Mesh, trees: Array, middle: Vector3) -> MultiMeshInstance3D:
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.use_custom_data = true
	group.mesh = mesh
	group.instance_count = trees.size()
	for i in trees.size():
		var stand: Transform3D = trees[i][0]
		stand.origin -= middle
		group.set_instance_transform(i, stand)
		group.set_instance_custom_data(i, trees[i][1])
	var node := MultiMeshInstance3D.new()
	node.multimesh = group
	node.position = middle
	add_child(node)
	return node
