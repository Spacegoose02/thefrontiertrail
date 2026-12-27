extends SceneTree
## Turns the hands from tools/make_hands.py into meshes in art/people/hands. How to run
## it is written at the top of that file.


func _init() -> void:
	var from := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute("res://art/people/hands")
	for file in DirAccess.get_files_at(from):
		if not file.ends_with("_faces.bin"):
			continue
		var name := file.trim_suffix("_faces.bin")
		var read := func(what: String) -> PackedByteArray: return FileAccess.get_file_as_bytes("%s/%s_%s.bin" % [from, name, what])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = read.call("points").to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL] = read.call("normals").to_vector3_array()
		arrays[Mesh.ARRAY_TEX_UV] = read.call("uvs").to_vector2_array()
		arrays[Mesh.ARRAY_INDEX] = read.call("faces").to_int32_array()
		var mesh := ArrayMesh.new()
		if name == "sleeve":
			arrays[Mesh.ARRAY_TEX_UV2] = read.call("rest").to_vector2_array()
			arrays[Mesh.ARRAY_COLOR] = read.call("colors").to_color_array()
		else:
			var colors := PackedColorArray()
			for open: float in read.call("open").to_float32_array():
				colors.append(Color(open, open, open))
			arrays[Mesh.ARRAY_COLOR] = colors
			var about: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [from, name]))
			var at: Array = about["wrist"]
			mesh.set_meta("wrist", Vector3(at[0], at[1], at[2]))
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var to := "res://art/people/hands/%s.res" % name
		ResourceSaver.save(mesh, to, ResourceSaver.FLAG_COMPRESS)
		print(to, " ", mesh.get_aabb())
	quit()
