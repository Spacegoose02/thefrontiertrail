extends SceneTree
## Turns the things from tools/make_goods.py into meshes in art/goods, with lighter
## copies for far off. How to run it is written at the top of that file.


func _init() -> void:
	var from := OS.get_cmdline_user_args()[0]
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
		arrays[Mesh.ARRAY_TEX_UV2] = read.call("rest").to_vector2_array()
		arrays[Mesh.ARRAY_COLOR] = read.call("colors").to_color_array()
		arrays[Mesh.ARRAY_INDEX] = read.call("faces").to_int32_array()
		var levels := ImporterMesh.new()
		levels.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
		levels.generate_lods(60.0, 25.0, [])
		var to := "res://art/goods/%s.res" % name
		ResourceSaver.save(levels.get_mesh(), to, ResourceSaver.FLAG_COMPRESS)
		print(to, " ", levels.get_mesh().get_aabb())
	quit()
