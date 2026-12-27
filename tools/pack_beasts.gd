extends SceneTree
## Turns the animals from tools/make_beasts.py into meshes in art/beasts, with
## lighter copies for far off. How to run it is written at the top of that file.


func _init() -> void:
	var from := OS.get_cmdline_user_args()[0]
	for name: String in ["horse", "ox"]:
		var about: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [from, name]))
		var levels := ImporterMesh.new()
		for part: String in about["parts"]:
			levels.add_surface(Mesh.PRIMITIVE_TRIANGLES, _arrays("%s/%s_%s" % [from, name, part]), [], {}, null, part)
		var skin := Skin.new()
		var joints := _joints(about["bones"])
		var rests := []
		for joint: Array in joints:
			skin.add_named_bind(joint[0], Transform3D(Basis.IDENTITY, -(joint[2] as Vector3)))
			rests.append(Transform3D(Basis.IDENTITY, joint[2]))
		levels.generate_lods(60.0, 25.0, rests)
		var mesh := levels.get_mesh()
		mesh.set_meta("joints", joints)
		mesh.set_meta("skin", skin)
		var to := "res://art/beasts/%s.res" % name
		ResourceSaver.save(mesh, to, ResourceSaver.FLAG_COMPRESS)
		print(to, " ", mesh.get_aabb())
		for part: String in ["saddle", "bridle", "blanket", "harness"]:
			var path := "%s/%s_%s" % [from, name, part]
			if FileAccess.file_exists(path + "_points.bin"):
				var gear := ArrayMesh.new()
				gear.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(path, false))
				ResourceSaver.save(gear, "res://art/beasts/%s_%s.res" % [name, part], ResourceSaver.FLAG_COMPRESS)
	quit()


## Each is [name, which one carries it, where it turns]. The legs are given for one
## side and made for both.
func _joints(bones: Array) -> Array:
	var joints := []
	for bone: Array in bones.slice(0, 6):
		joints.append([bone[0], int(bone[1]), _place(bone[2], 1.0)])
	for pair in 2:
		for side: float in [-1.0, 1.0]:
			for i in 3:
				var bone: Array = bones[6 + pair * 3 + i]
				var carrier := 0 if i == 0 else joints.size() - 1
				joints.append(["%s_%s" % [bone[0], "left" if side < 0.0 else "right"], carrier, _place(bone[2], side)])
	return joints


func _place(at: Array, side: float) -> Vector3:
	return Vector3(float(at[0]) * side, at[1], at[2])


func _arrays(path: String, has_bones := true) -> Array:
	var read := func(what: String) -> PackedByteArray: return FileAccess.get_file_as_bytes("%s_%s.bin" % [path, what])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points: PackedFloat32Array = read.call("points").to_float32_array()
	var normals: PackedFloat32Array = read.call("normals").to_float32_array()
	var uvs: PackedFloat32Array = read.call("uvs").to_float32_array()
	var rest: PackedFloat32Array = read.call("rest").to_float32_array()
	var colors: PackedFloat32Array = read.call("colors").to_float32_array()
	var weights := PackedFloat32Array()
	var bones := PackedInt32Array()
	if has_bones:
		weights = read.call("weights").to_float32_array()
		bones = read.call("bones").to_int32_array()
	for i in points.size() / 3:
		tool.set_normal(Vector3(normals[i * 3], normals[i * 3 + 1], normals[i * 3 + 2]))
		tool.set_uv(Vector2(uvs[i * 2], uvs[i * 2 + 1]))
		tool.set_uv2(Vector2(rest[i * 2], rest[i * 2 + 1]))
		tool.set_color(Color(colors[i * 4], colors[i * 4 + 1], colors[i * 4 + 2], colors[i * 4 + 3]))
		if has_bones:
			tool.set_bones(bones.slice(i * 4, i * 4 + 4))
			tool.set_weights(weights.slice(i * 4, i * 4 + 4))
		tool.add_vertex(Vector3(points[i * 3], points[i * 3 + 1], points[i * 3 + 2]))
	for i: int in read.call("faces").to_int32_array():
		tool.add_index(i)
	if path.ends_with("skin"):
		tool.generate_tangents()
	return tool.commit_to_arrays()
