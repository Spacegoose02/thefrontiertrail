extends SceneTree
## Turns the shapes from tools/grow_trees.mjs into meshes in art/trees.
## Run: godot --headless --path . -s res://tools/pack_trees.gd -- <folder with the shapes>


func _init() -> void:
	var from := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute("res://art/trees")
	for file in DirAccess.get_files_at(from):
		var shape: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from.path_join(file)))
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _wood(shape["branch"]))
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _leaves(shape["leaves"]["at"], int(shape["leaf"])))
		var to := "res://art/trees/%s.res" % file.get_basename()
		ResourceSaver.save(mesh, to, ResourceSaver.FLAG_COMPRESS)
		print(to, " ", mesh.get_aabb())
	quit()


func _points(flat: Array) -> PackedVector3Array:
	var points := PackedVector3Array()
	points.resize(flat.size() / 3)
	for i in points.size():
		points[i] = Vector3(flat[i * 3], flat[i * 3 + 1], flat[i * 3 + 2])
	return points


func _wood(part: Dictionary) -> Array:
	var points := _points(part["at"])
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	for i in points.size():
		var high := points[i].y
		# Around the limb, then up it in meters.
		uvs.append(Vector2(part["uv"][i * 2], high))
		colors.append(Color(clampf(high / 3.0, 0.45, 1.0), 0.0, 0.0, clampf(high / 14.0, 0.0, 1.0)))
	var indices := PackedInt32Array()
	for i in range(0, part["index"].size(), 3):
		# Godot winds its triangles the other way.
		indices.append_array([int(part["index"][i]), int(part["index"][i + 2]), int(part["index"][i + 1])])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = _points(part["normal"])
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


## Cards that carry a sprig of leaves each. The vertex color holds how much sky
## a card sees, its own luck, and how far it swings in the wind.
func _leaves(flat: Array, kind: int) -> Array:
	var points := _points(flat)
	var middle := Vector3.ZERO
	for point in points:
		middle += point / points.size()
	var reach := 0.0
	for point in points:
		reach = maxf(reach, point.distance_to(middle))
	var luck := RandomNumberGenerator.new()
	luck.seed = 7
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for card in points.size() / 4:
		var at := card * 4
		var stem := (points[at + 1] + points[at + 2]) * 0.5
		if card % 2 == 0:
			luck.randf()
		var own := luck.randf()
		for k in 4:
			# Shaded as part of a round crown, which hides that the cards are flat.
			var out := points[at + k] - middle
			normals.append((out.normalized() + Vector3.UP * 0.35).normalized())
			uvs.append([Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)][k])
			uv2s.append(Vector2(kind, 0))
			var open := clampf(out.length() / reach, 0.0, 1.0)
			colors.append(Color(lerpf(0.42, 1.0, open * open), own, 0.0, 1.0 if k == 0 or k == 3 else 0.4))
		indices.append_array([at, at + 2, at + 1, at, at + 3, at + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays
