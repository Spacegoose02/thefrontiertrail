class_name World
extends Node3D
## Builds one stretch of the Virginia hills in any season: ground, woods, grass,
## a wagon road, sky and light, then whatever its [Place] adds. The land comes from the seed.

## Sent when the player uses one of the [member spots].
signal used(what: String)

## How far from the middle the player can walk.
const WALK_RADIUS := 168.0

## Fine grass close to you, and wider tufts beyond it.
const GRASS_TILES: Array[float] = [34.0, 96.0]
## Tufts of each, at each level of graphics.
const GRASS_COUNTS: Array[Array] = [[11000, 26000, 42000], [13000, 26000, 40000]]
const NEAR_TREES_END := 235.0
const FAR_TREES_END := 540.0
## Size in meters of one dot in the map of places without grass.
const MOWN_DOT := 0.4


var land: Land
var place: Place
## Things the player can use here. Filled by the scenery scripts.
var spots: Array[Spot] = []
## Whatever was built here, if anything.
var scenery: Builder

## Places by the road where people will be met: how far along it, and how far
## to its right. Set before building.
var meetings: Array[Vector2] = []

## Trees that someone planted: [kind, x, z, size].
var planted: Array[Array] = []

## Circles kept free of trees and rocks: x, z and radius.
var _clear: Array[Vector3] = []
var _air: Air
var _grass: Array[MultiMeshInstance3D] = []
var _mown: Image
var _mown_map: ImageTexture
var _mown_changed := false
var _rng := RandomNumberGenerator.new()


## [param sites] is only needed for the valley, which shows them. [param home]
## is your homestead, when it is here.
func build(where: Place, sites: Array[HomeSite] = [], home: Homestead = null) -> void:
	place = where
	land = Land.new(place)
	_rng.seed = place.land_seed
	_air = Air.new(place)
	add_child(_air)
	_add_ground()
	_add_grass()
	if place.river_offset != 0.0 or place.river_crosses:
		_add_river()
	if not place.has_fence:
		keep_clear(spawn_point(), 14.0)
	match place.id:
		"salem":
			scenery = Salem.new(self)
		"valley":
			scenery = Valley.new(self, sites, home)
		"new_river":
			scenery = NewRiver.new(self)
		"alleghany":
			scenery = Alleghany.new(self)
		"clifton_forge":
			scenery = CliftonForge.new(self, home)
		"country":
			scenery = Country.new(self)
	if scenery != null:
		add_child(scenery)
	for one in meetings:
		keep_clear(land.by_road(one.x, one.y), Meeting.ROOM)
	_add_woods()
	_add_rocks()
	if place.has_fence:
		_add_fence()


## Keeps trees and rocks out of a circle. Call before the woods are planted.
func keep_clear(at: Vector3, radius: float) -> void:
	_clear.append(Vector3(at.x, at.z, radius))


## Open sky lights everything evenly, so it is turned down while you are indoors.
func shade(at: Vector3, delta: float) -> void:
	var indoors := scenery != null and scenery.room_at(at) != null
	_air.shade(at, indoors, delta)


## Turns the land to a day of the year. The same for everything outdoors.
static func set_season(day: int, snow := 0.0) -> void:
	var look := Almanac.look(day)
	for key: String in look:
		RenderingServer.global_shader_parameter_set("season_" + key, look[key])
	RenderingServer.global_shader_parameter_set("season_snow", snow)


## Moves the sun, and changes the sky for the weather. [Air] lists the words.
func set_time(day: int, hour: float, weather: String) -> void:
	_air.set_time(day, hour, weather)


## One stroke of lightning, somewhere over the hills.
func lightning() -> void:
	_air.lightning()


## Keeps grass out of a rectangle, turned by [param turn] around the vertical.
## With [param much] below 1 it is only cut short.
func mow(middle: Vector3, size: Vector2, turn := 0.0, much := 1.0) -> void:
	var reach := size.length() * 0.5
	var inner := place.inner()
	var from := Vector2i(((Vector2(middle.x, middle.z) + inner - Vector2.ONE * reach) / MOWN_DOT).floor())
	var dots := int(ceilf(reach * 2.0 / MOWN_DOT)) + 1
	for row in range(maxi(from.y, 0), mini(from.y + dots, _mown.get_height())):
		for column in range(maxi(from.x, 0), mini(from.x + dots, _mown.get_width())):
			var x := (column + 0.5) * MOWN_DOT - inner.x - middle.x
			var z := (row + 0.5) * MOWN_DOT - inner.y - middle.z
			var inside := Vector3(x, 0.0, z).rotated(Vector3.UP, -turn)
			if absf(inside.x) <= size.x * 0.5 and absf(inside.z) <= size.y * 0.5:
				_mown.set_pixel(column, row, Color(maxf(much, _mown.get_pixel(column, row).r), 0.0, 0.0))
	if not _mown_changed:
		_mown_changed = true
		_show_mown.call_deferred()


func _show_mown() -> void:
	_mown_changed = false
	_mown_map.update(_mown)


## True on the wooded slopes of a valley, however near the middle they come.
func _on_ridge(x: float, z: float) -> bool:
	if place.near_ridge == 0.0:
		return false
	return (
		land.road_x(z) - x > place.ridge_start + 6.0
		or x - land.river_x(z) > place.river_width * 0.5 + Land.BENCH + 4.0
	)


func is_clear(x: float, z: float) -> bool:
	for circle in _clear:
		if Vector2(x - circle.x, z - circle.y).length_squared() < circle.z * circle.z:
			return false
	if place.river_crosses:
		return absf(z - land.river_z(x)) > place.river_width * 0.5 + 5.0
	if place.river_offset != 0.0:
		return absf(x - land.river_x(z)) > place.river_width * 0.5 + 4.0
	return true


func spawn_point() -> Vector3:
	var z := place.start_z
	return land.on_ground(land.road_x(z), z) + Vector3.UP * 0.1


## Facing up the road.
func spawn_yaw() -> float:
	var z := place.start_z
	var from := Vector2(land.road_x(z), z)
	var to := Vector2(land.road_x(z - 27.0), z - 27.0)
	return atan2(from.x - to.x, from.y - to.y)


func _add_ground() -> void:
	var lines := _grid_lines(place.inner().x)
	var rows := _grid_lines(place.inner().y)
	var side := lines.size()
	var vertices := PackedVector3Array()
	vertices.resize(side * rows.size())
	for row in rows.size():
		for column in side:
			vertices[row * side + column] = Vector3(lines[column], land.height(lines[column], rows[row]), rows[row])

	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	for row in rows.size():
		var up := maxi(row - 1, 0)
		var down := mini(row + 1, rows.size() - 1)
		for column in side:
			var left := maxi(column - 1, 0)
			var right := mini(column + 1, side - 1)
			var across := vertices[row * side + right] - vertices[row * side + left]
			var along := vertices[down * side + column] - vertices[up * side + column]
			normals[row * side + column] = along.cross(across).normalized()

	# A long stretch is drawn in pieces, so that those behind you are skipped.
	var material := _land_material(preload("res://shaders/ground.gdshader"))
	var walls := PackedVector3Array()
	var solid := Vector2(WALK_RADIUS, WALK_RADIUS) + Vector2.ONE * 10.0
	if place.long > 0.0:
		solid = Vector2(Land.ROAM + 45.0, place.long + 20.0)
	var piece := rows.size() if place.long == 0.0 else 90
	for first in range(0, rows.size() - 1, piece):
		var last := mini(first + piece, rows.size() - 1)
		var indices := PackedInt32Array()
		for row in range(first, last):
			for column in side - 1:
				var a := row * side + column
				var b := a + 1
				var c := a + side
				var d := c + 1
				var from := first * side
				indices.append_array([a - from, b - from, d - from, a - from, d - from, c - from])
				if absf(lines[column]) <= solid.x and absf(rows[row]) <= solid.y:
					walls.append_array([
						vertices[a], vertices[b], vertices[d], vertices[a], vertices[d], vertices[c],
					])
		_add_ground_piece(vertices.slice(first * side, (last + 1) * side), normals.slice(first * side, (last + 1) * side), indices, material)

	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(walls)
	_add_solid(shape, Transform3D.IDENTITY, _new_body("GroundBody"))


func _add_ground_piece(vertices: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array, material: Material) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = mesh
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)


## Even spacing out to [param inner], where the player walks, then wider and
## wider out to the ridges.
func _grid_lines(inner: float) -> PackedFloat32Array:
	var outer := PackedFloat32Array()
	var at := inner
	var step := Land.STEP
	while at < inner + 1260.0:
		step *= 1.09
		at += step
		outer.append(at)
	var lines := PackedFloat32Array()
	for i in range(outer.size() - 1, -1, -1):
		lines.append(-outer[i])
	for i in int(inner * 2.0 / Land.STEP) + 1:
		lines.append(-inner + i * Land.STEP)
	lines.append_array(outer)
	return lines


## One patch of grass that the shader keeps wrapped around the camera, so the
## field looks endless for the cost of a single draw.
func _add_grass() -> void:
	var inner := place.inner()
	var side := Vector2i(inner * 2.0 / Land.STEP) + Vector2i.ONE
	var heights := Image.create_empty(side.x, side.y, false, Image.FORMAT_RF)
	for row in side.y:
		for column in side.x:
			var x := -inner.x + column * Land.STEP
			var z := -inner.y + row * Land.STEP
			heights.set_pixel(column, row, Color(land.height(x, z), 0.0, 0.0))

	var height_map := ImageTexture.create_from_image(heights)
	var dots := Vector2i(inner * 2.0 / MOWN_DOT)
	_mown = Image.create_empty(dots.x, dots.y, false, Image.FORMAT_R8)
	_mown_map = ImageTexture.create_from_image(_mown)
	for i in 2:
		var tile := GRASS_TILES[i]
		var material := _land_material(preload("res://shaders/grass.gdshader"))
		material.set_shader_parameter("ground_height", height_map)
		material.set_shader_parameter("inner", inner)
		material.set_shader_parameter("step_size", Land.STEP)
		material.set_shader_parameter("tile", tile)
		material.set_shader_parameter("mown", _mown_map)
		material.set_shader_parameter("from_reach", GRASS_TILES[0] * 0.44 * i)
		var patch := MultiMesh.new()
		patch.transform_format = MultiMesh.TRANSFORM_3D
		patch.use_custom_data = true
		patch.mesh = _grass_tuft(material, i == 1)
		patch.instance_count = GRASS_COUNTS[i][Settings.HIGH]
		for k in patch.instance_count:
			var size := _rng.randf_range(0.55, 1.25)
			var turned := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * size)
			var at := Vector3(_rng.randf(), 0.0, _rng.randf()) * tile
			patch.set_instance_transform(k, Transform3D(turned, at))
			patch.set_instance_custom_data(k, Color(_rng.randf(), _rng.randf(), 0.0, 0.0))
		var grass := MultiMeshInstance3D.new()
		grass.name = "Grass%d" % i
		grass.multimesh = patch
		grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The shader moves the blades, so the engine cannot work out where they are.
		grass.custom_aabb = AABB(Vector3(-1000, -200, -1000), Vector3(2000, 600, 2000))
		add_child(grass)
		_grass.append(grass)
	_thin_grass()
	Settings.graphics_changed.connect(_thin_grass)


func _thin_grass() -> void:
	for i in _grass.size():
		_grass[i].multimesh.visible_instance_count = GRASS_COUNTS[i][Settings.graphics]


## A ribbon of water that follows the bed. The banks hide its edges.
func _add_river() -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var half := place.river_width * 0.5 + 6.0
	var reach := 720.0 + (0.0 if place.river_crosses else place.long)
	var rows := int(reach / 3.0)
	for row in rows + 1:
		var along := lerpf(-reach, reach, float(row) / rows)
		for side: float in [-1.0, 1.0]:
			if place.river_crosses:
				vertices.append(Vector3(along, place.river_level, land.river_z(along) - side * half))
			else:
				vertices.append(Vector3(land.river_x(along) + side * half, place.river_level, along))
			normals.append(Vector3.UP)
			uvs.append(Vector2(side * half, along))
		if row < rows:
			var a := row * 2
			indices.append_array([a, a + 1, a + 3, a, a + 3, a + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/water.gdshader")
	material.set_shader_parameter("ripples", preload("res://art/textures/water.png"))
	material.set_shader_parameter("half_width", place.river_width * 0.5)
	material.set_shader_parameter("creek", place.river_depth < 1.0)
	if place.river_crosses and not place.bridged:
		material.set_shader_parameter("ford_at", land.road_x(place.river_at))
		material.set_shader_parameter("ford_strength", 0.8)
	elif place.river_crosses:
		material.set_shader_parameter("ford_at", Land.FORD)
		material.set_shader_parameter("ford_strength", 1.0 - place.ford_depth * 0.6)
	mesh.surface_set_material(0, material)
	var water := MeshInstance3D.new()
	water.name = "River"
	water.mesh = mesh
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


## Blades that bend outward. The far tuft has fewer and wider ones.
func _grass_tuft(material: Material, far: bool) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var luck := RandomNumberGenerator.new()
	luck.seed = 3
	var blades := 5 if far else 7
	for blade in blades:
		var angle := blade * TAU / blades + luck.randf_range(-0.4, 0.4)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var wide := (0.020 if far else 0.0085) * luck.randf_range(0.8, 1.3)
		var side := Vector3(-out.z, 0.0, out.x).rotated(Vector3.UP, luck.randf_range(-0.7, 0.7)) * wide
		var root := out * luck.randf_range(0.01, 0.15 if far else 0.09)
		var tall := luck.randf_range(0.26, 0.56)
		var lean := luck.randf_range(0.05, 0.24)
		var middle := root + out * lean * 0.32 + Vector3.UP * tall * 0.58
		var tip := root + out * lean + Vector3.UP * tall
		vertices.append_array([
			root - side, root + side, middle + side * 0.75,
			root - side, middle + side * 0.75, middle - side * 0.75,
			middle - side * 0.75, middle + side * 0.75, tip,
		])
		for y: float in [0.0, 0.0, 0.58, 0.0, 0.58, 0.58, 0.58, 0.58, 1.0]:
			uvs.append(Vector2(blade / float(blades), y))
			normals.append(out)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	return mesh


func _add_woods() -> void:
	var woods := Woods.new(land, _rng)
	add_child(woods)
	var trunks := _new_body("TreeTrunks")
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.36
	trunk.height = 5.0

	var clearing := FastNoiseLite.new()
	clearing.seed = place.land_seed + 9
	clearing.frequency = 0.012
	var stands := FastNoiseLite.new()
	stands.seed = place.land_seed + 10
	stands.frequency = 0.02

	var way := -1.0 if place.turned else 1.0
	for one in planted:
		woods.add(one[0], one[1], one[2], one[3])
		_add_solid(trunk, Transform3D(Basis.IDENTITY, land.on_ground(one[1], one[2]) + Vector3.UP * 2.0), trunks)
	# Only pictures of trees can be seen past here.
	var near := NEAR_TREES_END if place.long == 0.0 else 150.0
	_scatter(6.4, near, func(x: float, z: float, away: float) -> void:
		var edge := land.forest_edge(z) + clearing.get_noise_2d(x * way, z * way) * 34.0
		var alone := away < edge and not _on_ridge(x, z)
		if alone and (_rng.randf() > (0.012 if place.long == 0.0 else 0.035) or away < (25.0 if place.long == 0.0 else 9.0)):
			return
		if absf(x - land.road_x(z)) < 5.5 * place.road_spread or not is_clear(x, z):
			return
		var kind := woods.pick(stands.get_noise_2d(x, z), 0.0 if alone else 0.22)
		# A wood holds young trees as well as old ones.
		var size := _rng.randf_range(0.85, 1.05) if alone else _rng.randf_range(0.62, 1.05)
		if not alone and _rng.randf() < 0.16:
			size *= 0.55
		woods.add(kind, x, z, size)
		if land.outside(x, z) < 6.0:
			_add_solid(trunk, Transform3D(Basis.IDENTITY, land.on_ground(x, z) + Vector3.UP * 2.0), trunks)
	)
	# Young trees fill the gaps you see between the others on a steep slope.
	_scatter(7.6, NEAR_TREES_END, func(x: float, z: float, _away: float) -> void:
		if _on_ridge(x, z) and is_clear(x, z):
			woods.add(woods.pick(stands.get_noise_2d(x, z), 0.15), x, z, _rng.randf_range(0.36, 0.58))
	)
	_scatter(10.5, FAR_TREES_END if place.long == 0.0 else 420.0, func(x: float, z: float, away: float) -> void:
		if away < near or absf(x - land.road_x(z)) < 6.0 or not is_clear(x, z):
			return
		woods.add(woods.pick(stands.get_noise_2d(x, z), 0.25), x, z, _rng.randf_range(0.8, 1.25), true)
	)
	woods.plant()


## Three broad-leaved trees, for those that stand alone.
static func oak_kinds() -> Array[ArrayMesh]:
	return [Woods.whole(0), Woods.whole(1), Woods.whole(2)]


## Calls [param plant] with one random spot in each square of a grid, as far as
## [param radius] from the middle or the road.
func _scatter(spacing: float, radius: float, plant: Callable) -> void:
	var count := int(radius / spacing)
	var rows := int((radius + place.long) / spacing)
	var way := -1.0 if place.turned else 1.0
	for row in range(-rows, rows + 1):
		for column in range(-count, count + 1):
			var x := (column + _rng.randf_range(-0.45, 0.45)) * spacing * way
			var z := (row + _rng.randf_range(-0.45, 0.45)) * spacing * way
			var away := land.away(x, z)
			if away <= radius:
				plant.call(x, z, away)


static func _ball(sides: int, rings: int) -> SphereMesh:
	var shape := SphereMesh.new()
	shape.radius = 1.0
	shape.height = 2.0
	shape.radial_segments = sides
	shape.rings = rings
	return shape


func _add_rocks() -> void:
	var kit := MeshKit.new()
	kit.surface = MeshKit.ROCK
	kit.add(
		_ball(14, 9), Transform3D(Basis.from_scale(Vector3(1.0, 0.7, 0.85)), Vector3.ZERO),
		MeshKit.snowy(Color(0.47, 0.46, 0.43)), 0.075
	)
	var mesh := kit.build(MeshKit.painted())
	var shape := mesh.create_convex_shape()
	var body := _new_body("Rocks")
	var placed := 0
	var way := -1.0 if place.turned else 1.0
	var reach := Vector2(150.0, 150.0) if place.long == 0.0 else Vector2(100.0, place.long)
	while placed < (26 if place.long == 0.0 else 60):
		var x := _rng.randf_range(-reach.x, reach.x) * way
		var z := _rng.randf_range(-reach.y, reach.y) * way
		if absf(x - land.road_x(z)) < 9.0 or not is_clear(x, z):
			continue
		var size := _rng.randf_range(0.35, 1.3)
		var turned := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * size)
		var rest := Transform3D(turned, land.on_ground(x, z) + Vector3.UP * size * 0.15)
		var rock := MeshInstance3D.new()
		rock.mesh = mesh
		rock.transform = rest
		add_child(rock)
		_add_solid(shape, rest, body)
		placed += 1


## A zigzag "worm" fence of split rails, stacked without posts or nails. These
## were the usual farm fence in Virginia at the time.
func _add_fence() -> void:
	var panels: Array[PackedVector3Array] = []
	for i in 46:
		if i in [17, 18]:
			continue  # A gap to walk through.
		panels.append(PackedVector3Array([_fence_corner(i, 2.7), _fence_corner(i + 1, 2.7)]))
	stack_rails(panels)


## Six rails between the two ends of each panel.
func stack_rails(panels: Array[PackedVector3Array]) -> void:
	var rails: Array[Transform3D] = []
	var body := _new_body("Fence")
	for i in panels.size():
		var from := panels[i][0]
		var to := panels[i][1]
		var facing := Basis.looking_at(to - from, Vector3.UP)
		var long := from.distance_to(to) + 0.45
		for rail in 6:
			var lift := 0.1 + rail * 0.21 + (0.1 if i % 2 == 1 else 0.0)
			var wobble := Basis(Vector3.UP, _rng.randf_range(-0.02, 0.02))
			var thick := _rng.randf_range(0.09, 0.13)
			rails.append(Transform3D(
				facing * wobble * Basis.from_scale(Vector3(thick, thick, long)),
				(from + to) * 0.5 + Vector3.UP * lift
			))
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.2, 1.5, long)
		_add_solid(shape, Transform3D(facing, (from + to) * 0.5 + Vector3.UP * 0.6), body)

	var kit := MeshKit.new()
	kit.add(BoxMesh.new(), Transform3D.IDENTITY, Color(0.47, 0.41, 0.34))
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = kit.build(MeshKit.painted())
	group.instance_count = rails.size()
	for i in rails.size():
		group.set_instance_transform(i, rails[i])
	var node := MultiMeshInstance3D.new()
	node.name = "Rails"
	node.multimesh = group
	node.visibility_range_end = 0.0 if place.long == 0.0 else 260.0
	add_child(node)


func _fence_corner(i: int, panel: float) -> Vector3:
	var z := 66.0 - i * panel
	return land.on_ground(land.road_x(z) + 6.5 + (0.9 if i % 2 == 1 else 0.0), z)


func _land_material(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("road_waves", place.road_waves)
	material.set_shader_parameter("road_spread", place.road_spread)
	material.set_shader_parameter("road_end", Land.ROAD_END)
	material.set_shader_parameter("forest_start", place.forest_start)
	material.set_shader_parameter("river_offset", place.river_offset)
	material.set_shader_parameter("river_width", place.river_width)
	material.set_shader_parameter("river_crosses", place.river_crosses)
	material.set_shader_parameter("river_at", place.river_at)
	material.set_shader_parameter("place_long", place.long)
	material.set_shader_parameter("glades", place.glades)
	material.set_shader_parameter("bare", place.bare)
	material.set_shader_parameter("ridge_start", place.ridge_start if place.near_ridge > 0.0 else 0.0)
	material.set_shader_parameter("bench", Land.BENCH)
	if shader == preload("res://shaders/ground.gdshader"):
		material.set_shader_parameter("colors", preload("res://art/textures/ground_color.jpg"))
		material.set_shader_parameter("details", preload("res://art/textures/ground_detail.jpg"))
	return material


func _new_body(title: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title
	add_child(body)
	return body


func _add_solid(shape: Shape3D, place: Transform3D, body: StaticBody3D) -> void:
	var holder := CollisionShape3D.new()
	holder.shape = shape
	holder.transform = place
	body.add_child(holder)
