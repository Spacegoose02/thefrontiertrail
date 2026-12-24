extends SceneTree
## The two Godot steps of making the rock at Clifton Forge. How to run them is
## written at the top of tools/make_crags.py. Run it all again after changing the
## shape of that land.

## Meters between the measured heights.
const STEP := 2.0


func _init() -> void:
	var words := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(words[1])
	if words[0] == "land":
		_measure(words[1])
	else:
		_pack(words[1])
	quit()


## Where each rock stands. The spine runs along the ridge across the river, given
## as places along the road and distances from the water.
func _measure(folder: String) -> void:
	var land := Land.new(Place.named("clifton_forge", 1849))
	var side := int(Land.INNER * 2.0 / STEP) + 1
	var heights := PackedFloat32Array()
	for row in side:
		for column in side:
			heights.append(land.height(-Land.INNER + column * STEP, -Land.INNER + row * STEP))
	FileAccess.open(folder + "/land.bin", FileAccess.WRITE).store_buffer(heights.to_byte_array())
	var rocks := []
	for rock: Array in [
		# One tall fin that climbs the ridge, its beds tipped almost on end.
		["fin", 1846, _spine(land, -4.0, -74.0, 24.0, 88.0), 25.0, 6.5, 0.12, [1.05, 0.35], 0.0, 0.42],
		# A cliff in pieces along the slope on either side.
		["north_cliff", 1847, _spine(land, 122.0, 0.0, 58.0, 74.0), 15.0, 6.0, 0.05, [0.12, 0.10], 0.42, 0.5],
		["south_cliff", 1851, _spine(land, -86.0, -180.0, 72.0, 60.0), 14.0, 6.0, 0.05, [0.10, -0.14], 0.42, 0.5],
	]:
		rocks.append({
			"name": rock[0], "seed": rock[1], "spine": rock[2], "tall": rock[3], "thick": rock[4], "lean": rock[5],
			"beds": rock[6], "gaps": rock[7], "grain": rock[8],
		})
	var plan := {"side": side, "step": STEP, "start": -Land.INNER, "rocks": rocks}
	FileAccess.open(folder + "/plan.json", FileAccess.WRITE).store_string(JSON.stringify(plan))


func _spine(land: Land, from_z: float, to_z: float, from_water: float, to_water: float) -> Array:
	var points := []
	for i in 25:
		var part := i / 24.0
		var aside := land.place.river_offset + land.place.river_width * 0.5 + lerpf(from_water, to_water, part)
		var at := land.by_road(lerpf(from_z, to_z, part), aside)
		points.append([at.x, at.y, at.z])
	return points


func _pack(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute("res://art/rocks")
	for name: String in ["fin", "north_cliff", "south_cliff"]:
		var read := func(what: String) -> PackedByteArray:
			return FileAccess.get_file_as_bytes("%s/%s_%s.bin" % [folder, name, what])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _points(read.call("points").to_float32_array())
		arrays[Mesh.ARRAY_NORMAL] = _points(read.call("normals").to_float32_array())
		var kinds := PackedVector2Array()
		var uvs := PackedVector2Array()
		var flat: PackedFloat32Array = read.call("uvs").to_float32_array()
		var tints := PackedColorArray()
		var paint: PackedFloat32Array = read.call("colors").to_float32_array()
		for i in flat.size() / 2:
			uvs.append(Vector2(flat[i * 2], flat[i * 2 + 1]))
			kinds.append(Vector2(MeshKit.ROCK, 0.0))
			tints.append(MeshKit.snowy(Color(paint[i * 3], paint[i * 3 + 1], paint[i * 3 + 2])))
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_TEX_UV2] = kinds
		arrays[Mesh.ARRAY_COLOR] = tints
		arrays[Mesh.ARRAY_INDEX] = read.call("indices").to_int32_array()
		var levels := ImporterMesh.new()
		levels.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
		levels.generate_lods(60.0, 25.0, [])
		ResourceSaver.save(levels.get_mesh(), "res://art/rocks/%s.res" % name, ResourceSaver.FLAG_COMPRESS)
	print("Packed")


func _points(numbers: PackedFloat32Array) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in numbers.size() / 3:
		points.append(Vector3(numbers[i * 3], numbers[i * 3 + 1], numbers[i * 3 + 2]))
	return points
