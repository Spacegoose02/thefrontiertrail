extends SceneTree
## Turns the hair and beards from tools/make_hair.py into meshes in art/people. The one
## for close by is saved, and it carries the one for farther off as "far".
## Run: godot --headless --path . -s res://tools/pack_hair.gd -- <scratch folder>


func _init() -> void:
	var from := OS.get_cmdline_user_args()[0]
	for file in DirAccess.get_files_at(from):
		if not file.ends_with(".locks"):
			continue
		var both: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from.path_join(file)))
		var mesh := _mesh(both["near"])
		mesh.set_meta("far", _mesh(both["far"]))
		var to := "res://art/people/%s.res" % file.get_basename()
		ResourceSaver.save(mesh, to, ResourceSaver.FLAG_COMPRESS)
		print(to, " ", mesh.get_aabb())
	quit()


func _mesh(part: Dictionary) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	for i in part["points"].size() / 3:
		points.append(Vector3(part["points"][i * 3], part["points"][i * 3 + 1], part["points"][i * 3 + 2]))
		normals.append(Vector3(part["normals"][i * 3], part["normals"][i * 3 + 1], part["normals"][i * 3 + 2]))
		uvs.append(Vector2(part["uv"][i * 2], part["uv"][i * 2 + 1]))
		colors.append(Color(part["color"][i * 4], part["color"][i * 4 + 1], part["color"][i * 4 + 2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = PackedFloat32Array(part["tangents"])
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(part["index"])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	return mesh
