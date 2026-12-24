class_name World
extends Node3D
## Builds one stretch of the Virginia hills in any season: ground, woods, grass,
## a wagon road, sky and light, then whatever its [Place] adds. The land comes from the seed.

## Sent when the player uses one of the [member spots].
signal used(what: String)

## How far from the middle the player can walk.
const WALK_RADIUS := 168.0

const GRASS_TILE := 84.0
const GRASS_COUNT := 42000
const NEAR_TREES_END := 235.0
const FAR_TREES_END := 540.0
## Size in meters of one dot in the map of places without grass.
const MOWN_DOT := 0.4

const OAK_LEAVES: Array[Color] = [
	Color("a5532a"), Color("b8742c"), Color("c99a3a"), Color("8c4326"), Color("8f8a3c"),
	Color("7a7a38"), Color("a86a30"),
]
const PINE_NEEDLES: Array[Color] = [Color("3f5a3a"), Color("4a6340"), Color("385238")]

var land: Land
var place: Place
## Things the player can use here. Filled by the scenery scripts.
var spots: Array[Spot] = []
## Whatever was built here, if anything.
var scenery: Builder

## Circles kept free of trees and rocks: x, z and radius.
var _clear: Array[Vector3] = []
var _air: Environment
var _sun: DirectionalLight3D
var _sky: ShaderMaterial
var _falling: GPUParticles3D
var _falling_kind := ""
## How much light the open sky gives, before any roof.
var _daylight := 1.0
## How bright the sky itself is drawn. Storm clouds are dark.
var _sky_light := 1.0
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
	_add_sky_and_sun()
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
	if scenery != null:
		add_child(scenery)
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
	_air.ambient_light_energy = lerpf(
		_air.ambient_light_energy, _daylight * (0.42 if indoors else 1.0), 1.0 - exp(-5.0 * delta)
	)
	if _falling != null:
		_falling.visible = not indoors
		_falling.global_position = at + Vector3.UP * 9.0


## Turns the land to a day of the year. The same for everything outdoors.
static func set_season(day: int, snow := 0.0) -> void:
	var look := Almanac.look(day)
	for key: String in look:
		RenderingServer.global_shader_parameter_set("season_" + key, look[key])
	RenderingServer.global_shader_parameter_set("season_snow", snow)


## Moves the sun, and darkens the sky for the weather. The road runs west, so
## the sun comes up behind someone setting out.
func set_time(day: int, hour: float, weather: String) -> void:
	var half := Almanac.light_hours(day) * 0.5
	var height := maxf(Almanac.noon_height(day), place.sun_height * 0.8) * cos((hour - 12.0) / half * PI * 0.5)
	var gloom: float = {"clear": 0.0, "cloudy": 0.65, "fog": 0.8, "rain": 0.9, "downpour": 1.0, "thunder": 1.0, "snow": 0.85, "blizzard": 0.95}[weather]
	var day_part := smoothstep(-9.0, 5.0, height)
	var turn := deg_to_rad((hour - 12.0) * 15.0)
	var up := deg_to_rad(maxf(height, 2.0))
	if height < -1.0:
		# The moon takes over, high in the south.
		turn = -0.5
		up = 0.9
	var from := Vector3(-cos(turn) * cos(up), sin(up), -sin(turn) * cos(up))
	_sun.basis = Basis.looking_at(-from, Vector3.UP)
	if height < -1.0:
		_sun.light_color = Color(0.62, 0.72, 1.0)
		_sun.light_energy = 0.22 * (1.0 - gloom * 0.8) * smoothstep(-1.0, -8.0, height)
	else:
		_sun.light_color = Color(1.0, 0.58, 0.34).lerp(Color(1.0, 0.90, 0.75), smoothstep(2.0, 34.0, height))
		_sun.light_energy = 1.75 * (1.0 - gloom * 0.85) * smoothstep(-1.0, 10.0, height)
	_sky.set_shader_parameter("gloom", gloom)
	_sky.set_shader_parameter("night", 1.0 - day_part)
	_daylight = lerpf(1.6, 1.0, day_part)
	_air.fog_light_color = Color(0.03, 0.04, 0.07).lerp(Color(0.56, 0.66, 0.80).lerp(Color(0.62, 0.65, 0.69), gloom), day_part)
	_air.fog_density = {"fog": 0.016, "snow": 0.007, "rain": 0.004, "downpour": 0.010, "thunder": 0.006, "blizzard": 0.045}.get(weather, 0.0011)
	var dark: float = {"thunder": 0.5, "downpour": 0.65, "blizzard": 0.8}.get(weather, 1.0)
	if dark != _sky_light:
		_sky_light = dark
		_air.background_energy_multiplier = dark
	_air.fog_light_color *= dark
	_fall(weather)


## The whole sky flashes, twice in quick succession.
func lightning() -> void:
	var flash := create_tween()
	for strength: float in [3.4, _sky_light, 2.6, _sky_light]:
		flash.tween_property(_air, "background_energy_multiplier", strength, 0.05 if strength > 1.0 else 0.16)


## Rain or snow around the player.
func _fall(weather: String) -> void:
	var kind := weather
	if kind == _falling_kind:
		return
	_falling_kind = kind
	if _falling != null:
		_falling.queue_free()
		_falling = null
	if not Almanac.is_wet(kind) and kind != "snow" and kind != "blizzard":
		return
	var snow := kind == "snow" or kind == "blizzard"
	var hard := kind == "blizzard" or kind == "downpour" or kind == "thunder"
	var moves := ParticleProcessMaterial.new()
	moves.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	moves.emission_box_extents = Vector3(15, 1.5, 15)
	moves.direction = Vector3(2.2, -1.0, 0.9) if kind == "blizzard" else Vector3(0.18, -1.0, 0.08)
	moves.spread = 14.0 if snow else 1.5
	moves.gravity = Vector3.ZERO
	var fast := 5.0 if kind == "blizzard" else 1.0
	moves.initial_velocity_min = 1.3 * fast if snow else 15.0
	moves.initial_velocity_max = 2.1 * fast if snow else 18.0
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	paint.albedo_color = Color(0.95, 0.97, 1.0, 0.9) if snow else Color(0.75, 0.82, 0.92, 0.28)
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var drop := BoxMesh.new()
	drop.size = Vector3(0.035, 0.035, 0.035) if snow else Vector3(0.012, 0.5, 0.012)
	drop.material = paint
	_falling = GPUParticles3D.new()
	_falling.process_material = moves
	_falling.draw_pass_1 = drop
	_falling.amount = (2200 if snow else 1100) * (2 if hard else 1)
	_falling.lifetime = (3.0 if hard else 7.0) if snow else 0.75
	_falling.preprocess = _falling.lifetime
	_falling.local_coords = false
	_falling.visibility_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40))
	_falling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_falling)


## Keeps grass out of a rectangle, turned by [param turn] around the vertical.
func mow(middle: Vector3, size: Vector2, turn := 0.0) -> void:
	var reach := size.length() * 0.5
	var side := _mown.get_width()
	var from := Vector2i(((Vector2(middle.x, middle.z) + Vector2.ONE * (Land.INNER - reach)) / MOWN_DOT).floor())
	var dots := int(ceilf(reach * 2.0 / MOWN_DOT)) + 1
	for row in range(maxi(from.y, 0), mini(from.y + dots, side)):
		for column in range(maxi(from.x, 0), mini(from.x + dots, side)):
			var x := (column + 0.5) * MOWN_DOT - Land.INNER - middle.x
			var z := (row + 0.5) * MOWN_DOT - Land.INNER - middle.z
			var inside := Vector3(x, 0.0, z).rotated(Vector3.UP, -turn)
			if absf(inside.x) <= size.x * 0.5 and absf(inside.z) <= size.y * 0.5:
				_mown.set_pixel(column, row, Color.WHITE)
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


func _add_sky_and_sun() -> void:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = preload("res://shaders/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	_sky = sky_material

	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 1.0
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_white = 4.0
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.56, 0.66, 0.80)
	environment.fog_density = 0.0011
	environment.fog_sky_affect = 0.0
	environment.fog_sun_scatter = 0.12
	var holder := WorldEnvironment.new()
	holder.environment = environment
	_air = environment
	add_child(holder)

	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-place.sun_height), deg_to_rad(-52.0), 0.0)
	sun.light_color = Color(1.0, 0.86, 0.66)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	sun.shadow_blur = 1.3
	sun.directional_shadow_max_distance = 110.0
	add_child(sun)
	_sun = sun


func _add_ground() -> void:
	var lines := _grid_lines()
	var side := lines.size()
	var heights := PackedFloat32Array()
	heights.resize(side * side)
	var vertices := PackedVector3Array()
	vertices.resize(side * side)
	for row in side:
		for column in side:
			var i := row * side + column
			heights[i] = land.height(lines[column], lines[row])
			vertices[i] = Vector3(lines[column], heights[i], lines[row])

	var normals := PackedVector3Array()
	normals.resize(side * side)
	for row in side:
		var up := maxi(row - 1, 0)
		var down := mini(row + 1, side - 1)
		for column in side:
			var left := maxi(column - 1, 0)
			var right := mini(column + 1, side - 1)
			var across := vertices[row * side + right] - vertices[row * side + left]
			var along := vertices[down * side + column] - vertices[up * side + column]
			normals[row * side + column] = along.cross(across).normalized()

	var indices := PackedInt32Array()
	var walls := PackedVector3Array()
	var solid := WALK_RADIUS + 10.0
	for row in side - 1:
		for column in side - 1:
			var a := row * side + column
			var b := a + 1
			var c := a + side
			var d := c + 1
			indices.append_array([a, b, d, a, d, c])
			if absf(lines[column]) <= solid and absf(lines[row]) <= solid:
				walls.append_array([
					vertices[a], vertices[b], vertices[d], vertices[a], vertices[d], vertices[c],
				])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _land_material(preload("res://shaders/ground.gdshader")))
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = mesh
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)

	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(walls)
	_add_solid(shape, Transform3D.IDENTITY, _new_body("GroundBody"))


## Even spacing where the player walks, then wider and wider out to the ridges.
func _grid_lines() -> PackedFloat32Array:
	var outer := PackedFloat32Array()
	var at := Land.INNER
	var step := Land.STEP
	while at < 1500.0:
		step *= 1.09
		at += step
		outer.append(at)
	var lines := PackedFloat32Array()
	for i in range(outer.size() - 1, -1, -1):
		lines.append(-outer[i])
	for i in int(Land.INNER * 2.0 / Land.STEP) + 1:
		lines.append(-Land.INNER + i * Land.STEP)
	lines.append_array(outer)
	return lines


## One patch of grass that the shader keeps wrapped around the camera, so the
## field looks endless for the cost of a single draw.
func _add_grass() -> void:
	var side := int(Land.INNER * 2.0 / Land.STEP) + 1
	var heights := Image.create_empty(side, side, false, Image.FORMAT_RF)
	for row in side:
		for column in side:
			var x := -Land.INNER + column * Land.STEP
			var z := -Land.INNER + row * Land.STEP
			heights.set_pixel(column, row, Color(land.height(x, z), 0.0, 0.0))

	var material := _land_material(preload("res://shaders/grass.gdshader"))
	material.set_shader_parameter("ground_height", ImageTexture.create_from_image(heights))
	material.set_shader_parameter("inner", Land.INNER)
	material.set_shader_parameter("step_size", Land.STEP)
	material.set_shader_parameter("tile", GRASS_TILE)
	var dots := int(Land.INNER * 2.0 / MOWN_DOT)
	_mown = Image.create_empty(dots, dots, false, Image.FORMAT_R8)
	_mown_map = ImageTexture.create_from_image(_mown)
	material.set_shader_parameter("mown", _mown_map)

	var patch := MultiMesh.new()
	patch.transform_format = MultiMesh.TRANSFORM_3D
	patch.use_custom_data = true
	patch.mesh = _grass_tuft(material)
	patch.instance_count = GRASS_COUNT
	for i in GRASS_COUNT:
		var size := _rng.randf_range(0.65, 1.25)
		var turned := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * size)
		var at := Vector3(_rng.randf(), 0.0, _rng.randf()) * GRASS_TILE
		patch.set_instance_transform(i, Transform3D(turned, at))
		patch.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), 0.0, 0.0))

	var grass := MultiMeshInstance3D.new()
	grass.name = "Grass"
	grass.multimesh = patch
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader moves the blades, so the engine cannot work out where they are.
	grass.custom_aabb = AABB(Vector3(-1000, -200, -1000), Vector3(2000, 600, 2000))
	add_child(grass)


## A ribbon of water that follows the bed. The banks hide its edges.
func _add_river() -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var half := place.river_width * 0.5 + 6.0
	var rows := 240
	for row in rows + 1:
		var along := lerpf(-720.0, 720.0, float(row) / rows)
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
	material.set_shader_parameter("half_width", place.river_width * 0.5)
	material.set_shader_parameter("creek", place.river_depth < 1.0)
	if place.river_crosses:
		material.set_shader_parameter("ford_at", Land.FORD)
		material.set_shader_parameter("ford_strength", 1.0 - place.ford_depth * 0.6)
	mesh.surface_set_material(0, material)
	var water := MeshInstance3D.new()
	water.name = "River"
	water.mesh = mesh
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


func _grass_tuft(material: Material) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	for blade in 4:
		var angle := blade * TAU / 4.0 + 0.4 * blade
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-out.z, 0.0, out.x) * 0.022
		var root := out * 0.07
		var middle := root + out * 0.05 + Vector3.UP * 0.26
		var tip := root + out * (0.14 + 0.03 * blade) + Vector3.UP * (0.46 + 0.05 * blade)
		vertices.append_array([
			root - side, root + side, middle + side * 0.8,
			root - side, middle + side * 0.8, middle - side * 0.8,
			middle - side * 0.8, middle + side * 0.8, tip,
		])
		for y: float in [0.0, 0.0, 0.5, 0.0, 0.5, 0.5, 0.5, 0.5, 1.0]:
			uvs.append(Vector2(0.5, y))
			normals.append(Vector3.UP)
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
	var needles := _tree_material("evergreen")
	var oaks := oak_kinds()
	var pine := _pine(needles, 5)
	var far_oak := _far_oak(_tree_material("far"))
	var far_pine := _pine(needles, 2)
	var trunks := _new_body("TreeTrunks")
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.36
	trunk.height = 5.0

	var groups := {}
	var clearing := FastNoiseLite.new()
	clearing.seed = place.land_seed + 9
	clearing.frequency = 0.012

	_scatter(6.4, NEAR_TREES_END, func(x: float, z: float, away: float) -> void:
		var edge := place.forest_start + clearing.get_noise_2d(x, z) * 34.0
		var alone := away < edge and not _on_ridge(x, z)
		if alone and (_rng.randf() > 0.012 or away < 25.0):
			return
		if absf(x - land.road_x(z)) < 5.5 * place.road_spread or not is_clear(x, z):
			return
		var is_pine := _rng.randf() < 0.22 and not alone
		var kind: ArrayMesh = pine if is_pine else oaks[_rng.randi() % oaks.size()]
		var size := _rng.randf_range(0.8, 1.3) * (1.15 if alone else 1.0)
		_queue_tree(groups, kind, x, z, size, is_pine, 80.0, 0.15)
		if away < WALK_RADIUS + 6.0:
			_add_solid(trunk, Transform3D(Basis.IDENTITY, land.on_ground(x, z) + Vector3.UP * 2.0), trunks)
	)
	_scatter(11.5, FAR_TREES_END, func(x: float, z: float, away: float) -> void:
		if away < NEAR_TREES_END or absf(x - land.road_x(z)) < 6.0 or not is_clear(x, z):
			return
		var is_pine := _rng.randf() < 0.25
		var kind := far_pine if is_pine else far_oak
		_queue_tree(groups, kind, x, z, _rng.randf_range(1.0, 1.6), is_pine, 220.0, 1.2)
	)
	for key: Array in groups:
		_plant(key[0], groups[key])


## Three shapes of broad-leaved tree.
static func oak_kinds() -> Array[ArrayMesh]:
	var material := _tree_material()
	return [_oak(material, 1), _oak(material, 2), _oak(material, 3)]


static func _tree_material(trait_name := "") -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/tree.gdshader")
	if trait_name != "":
		material.set_shader_parameter(trait_name, true)
	return material


## Calls [param plant] with one random spot in each square of a grid.
func _scatter(spacing: float, radius: float, plant: Callable) -> void:
	var count := int(radius / spacing)
	for row in range(-count, count + 1):
		for column in range(-count, count + 1):
			var x := (column + _rng.randf_range(-0.45, 0.45)) * spacing
			var z := (row + _rng.randf_range(-0.45, 0.45)) * spacing
			var away := sqrt(x * x + z * z)
			if away <= radius:
				plant.call(x, z, away)


## Trees are grouped by area so the ones behind you are never drawn.
func _queue_tree(
	groups: Dictionary, kind: ArrayMesh, x: float, z: float, size: float, is_pine: bool,
	area: float, sink: float
) -> void:
	var colors := PINE_NEEDLES if is_pine else OAK_LEAVES
	var leaves := colors[_rng.randi() % colors.size()].lerp(
		colors[_rng.randi() % colors.size()], _rng.randf()
	)
	leaves.a = _rng.randf()
	var turned := Basis(Vector3.UP, _rng.randf() * TAU).scaled(
		Vector3(size, size * _rng.randf_range(0.9, 1.15), size)
	)
	var stand := Transform3D(turned, land.on_ground(x, z) + Vector3.DOWN * sink)
	var key := [kind, floori(x / area), floori(z / area)]
	if not groups.has(key):
		groups[key] = []
	groups[key].append([stand, leaves])


func _plant(kind: ArrayMesh, trees: Array) -> void:
	# Placed at the middle of its trees, so its bounds and sorting are sensible.
	var middle: Vector3 = trees[0][0].origin
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.use_custom_data = true
	group.mesh = kind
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


static func _oak(material: Material, variant: int) -> ArrayMesh:
	var shape_rng := RandomNumberGenerator.new()
	shape_rng.seed = variant * 77
	var kit := MeshKit.new()
	var bark := Color(0.33, 0.26, 0.20, 0.0)
	kit.add(_cone(0.34, 0.20, 4.4, 7), Transform3D(Basis.IDENTITY, Vector3(0, 2.0, 0)), bark)
	for i in 3:
		var angle := i * TAU / 3.0 + shape_rng.randf()
		var lean := Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, 0.75)
		kit.add(_cone(0.13, 0.06, 2.6, 5), Transform3D(lean, Vector3(0, 3.7, 0) + lean.y * 1.2), bark)
	var ball := _ball(8, 5)
	for i in 6:
		var angle := i * TAU / 5.0 + shape_rng.randf_range(-0.3, 0.3)
		var out := 0.0 if i == 5 else shape_rng.randf_range(1.2, 1.9)
		var high := 7.4 if i == 5 else shape_rng.randf_range(4.9, 6.4)
		var size := shape_rng.randf_range(1.5, 2.1)
		var at := Vector3(cos(angle) * out, high, sin(angle) * out)
		var shade := remap(high, 4.8, 7.4, 0.78, 1.12)
		kit.add(
			ball,
			Transform3D(Basis(Vector3.UP, angle).scaled(Vector3(size, size * 0.8, size)), at),
			Color(shade, shade, shade, 1.0),
			0.11
		)
	# Twigs, hidden by the leaves until they fall.
	for i in 11:
		var turn := i * 2.4 + shape_rng.randf_range(-0.3, 0.3)
		var lean := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, shape_rng.randf_range(0.25, 0.95))
		var from := Vector3(0, 3.9 + 0.09 * i, 0) + lean.y * (0.5 if i > 5 else 1.7)
		var long := shape_rng.randf_range(2.0, 3.1)
		kit.add(_cone(0.055, 0.012, long, 3), Transform3D(lean, from + lean.y * long * 0.45), bark)
	return kit.build(material)


func _far_oak(material: Material) -> ArrayMesh:
	var kit := MeshKit.new()
	kit.add(
		_ball(6, 3),
		Transform3D(Basis.from_scale(Vector3(3.3, 3.4, 3.3)), Vector3(0, 5.2, 0)),
		Color.WHITE,
		0.13
	)
	return kit.build(material)


func _pine(material: Material, tiers: int) -> ArrayMesh:
	var kit := MeshKit.new()
	kit.add(
		_cone(0.26, 0.12, 4.0, 6),
		Transform3D(Basis.IDENTITY, Vector3(0, 1.8, 0)),
		Color(0.30, 0.22, 0.17, 0.0)
	)
	for i in tiers:
		var t := float(i) / tiers
		var tall := 9.5 / tiers + 1.1
		var wide := lerpf(2.3, 0.7, t)
		var shade := lerpf(0.8, 1.15, t)
		kit.add(
			_cone(wide, 0.0, tall, 7),
			Transform3D(Basis(Vector3.UP, i * 1.1), Vector3(0, 2.0 + 9.5 * t + tall * 0.5, 0)),
			Color(shade, shade, shade, 1.0),
			0.07
		)
	return kit.build(material)


static func _cone(bottom: float, top: float, tall: float, sides: int) -> CylinderMesh:
	var shape := CylinderMesh.new()
	shape.bottom_radius = bottom
	shape.top_radius = top
	shape.height = tall
	shape.radial_segments = sides
	shape.rings = 0
	return shape


static func _ball(sides: int, rings: int) -> SphereMesh:
	var shape := SphereMesh.new()
	shape.radius = 1.0
	shape.height = 2.0
	shape.radial_segments = sides
	shape.rings = rings
	return shape


func _add_rocks() -> void:
	var kit := MeshKit.new()
	kit.add(
		_ball(7, 4), Transform3D(Basis.from_scale(Vector3(1.0, 0.7, 0.85)), Vector3.ZERO),
		Color(0.47, 0.46, 0.43), 0.14
	)
	var mesh := kit.build(MeshKit.painted())
	var shape := mesh.create_convex_shape()
	var body := _new_body("Rocks")
	var placed := 0
	while placed < 26:
		var x := _rng.randf_range(-150.0, 150.0)
		var z := _rng.randf_range(-150.0, 150.0)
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
	var rails: Array[Transform3D] = []
	var body := _new_body("Fence")
	var panel := 2.7
	for i in 46:
		if i in [17, 18]:
			continue  # A gap to walk through.
		var from := _fence_corner(i, panel)
		var to := _fence_corner(i + 1, panel)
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
	material.set_shader_parameter("bare", place.bare)
	material.set_shader_parameter("ridge_start", place.ridge_start if place.near_ridge > 0.0 else 0.0)
	material.set_shader_parameter("bench", Land.BENCH)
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
