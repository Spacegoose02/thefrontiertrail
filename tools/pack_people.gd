extends SceneTree
## Turns the heads from tools/make_people.py into meshes in art/people.
## Run: godot --headless --path . -s res://tools/pack_people.gd -- <scratch folder>


func _init() -> void:
	var from := OS.get_cmdline_user_args()[0]
	for file in DirAccess.get_files_at(from):
		if not file.ends_with(".json"):
			continue
		var shape: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from.path_join(file)))
		var levels := ImporterMesh.new()
		levels.add_blend_shape("blink")
		levels.add_blend_shape("smile")
		levels.set_blend_shape_mode(Mesh.BLEND_SHAPE_MODE_NORMALIZED)
		for part: Dictionary in shape["parts"]:
			levels.add_surface(Mesh.PRIMITIVE_TRIANGLES, _arrays(part), [_changed(part, 1), _changed(part, 2)])
		levels.generate_lods(60.0, 25.0, [])
		var mesh := levels.get_mesh()
		mesh.set_meta("skin", Color(shape["skin"]))
		var to := "res://art/people/%s.res" % shape["name"]
		ResourceSaver.save(mesh, to, ResourceSaver.FLAG_COMPRESS)
		print(to, " ", mesh.get_aabb())
	quit()


func _points(flat: Array) -> PackedVector3Array:
	var points := PackedVector3Array()
	points.resize(flat.size() / 3)
	for i in points.size():
		points[i] = Vector3(flat[i * 3], flat[i * 3 + 1], flat[i * 3 + 2])
	return points


func _arrays(part: Dictionary) -> Array:
	var uvs := PackedVector2Array()
	for i in range(0, part["uv"].size(), 2):
		uvs.append(Vector2(part["uv"][i], part["uv"][i + 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points(part["shapes"][0][0])
	arrays[Mesh.ARRAY_NORMAL] = _points(part["shapes"][0][1])
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	if part.has("color"):
		var colors := PackedColorArray()
		for i in range(0, part["color"].size(), 4):
			colors.append(Color(part["color"][i], part["color"][i + 1], part["color"][i + 2], part["color"][i + 3]))
		arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(part["index"])
	return arrays


func _changed(part: Dictionary, which: int) -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points(part["shapes"][which][0])
	arrays[Mesh.ARRAY_NORMAL] = _points(part["shapes"][which][1])
	return arrays
