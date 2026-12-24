extends SceneTree
## Makes a lighter copy of each tree in art/trees for the middle distance, and a
## plain one that casts the shadows. Run after tools/pack_trees.gd:
## godot --headless --path . -s res://tools/thin_trees.gd

## These match the ones in scripts/woods.gd.
const KINDS: Array[String] = ["oak", "maple", "ash", "poplar", "pine"]
## Fewer leaves, each a little larger, fill about the same crown.
const LARGER := 1.6


func _init() -> void:
	for kind in KINDS:
		var whole: ArrayMesh = load("res://art/trees/%s.res" % kind)
		var light := ArrayMesh.new()
		light.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _wood(whole.surface_get_arrays(0)))
		var shade: ArrayMesh = light.duplicate()
		light.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _leaves(whole.surface_get_arrays(1), false))
		shade.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _leaves(whole.surface_get_arrays(1), true))
		ResourceSaver.save(light, "res://art/trees/%s_light.res" % kind, ResourceSaver.FLAG_COMPRESS)
		ResourceSaver.save(shade, "res://art/trees/%s_shade.res" % kind, ResourceSaver.FLAG_COMPRESS)
		print(kind, " ", _triangles(whole), " to ", _triangles(light))
	quit()


func _triangles(mesh: ArrayMesh) -> int:
	return (mesh.surface_get_array_index_len(0) + mesh.surface_get_array_index_len(1)) / 3


## The plainest version that still has a fifth of the triangles.
func _wood(arrays: Array) -> Array:
	var plain := ImporterMesh.new()
	plain.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	plain.generate_lods(60.0, 0.0, [])
	var most: int = arrays[Mesh.ARRAY_INDEX].size()
	var chosen: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in plain.get_surface_lod_count(0):
		var indices := plain.get_surface_lod_indices(0, i)
		if indices.size() >= most * 0.2 and indices.size() < chosen.size():
			chosen = indices
	arrays[Mesh.ARRAY_INDEX] = chosen
	return _tidy(arrays)


## The leaves come as pairs of crossed cards of four points. This keeps one card
## from every other pair. For shadows it is cut to a diamond, about as much as
## the leaves on it cover.
func _leaves(arrays: Array, diamonds: bool) -> Array:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices := PackedInt32Array()
	for card in range(0, points.size() / 4, 4):
		var at := card * 4
		# They grow from the stem, so that end stays where it is.
		var stem := (points[at + 1] + points[at + 2]) * 0.5
		for k in 4:
			points[at + k] = stem + (points[at + k] - stem) * LARGER
		if diamonds:
			var corners := points.slice(at, at + 4)
			for k in 4:
				points[at + k] = (corners[k] + corners[(k + 1) % 4]) * 0.5
		indices.append_array([at, at + 2, at + 1, at, at + 3, at + 2])
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = indices
	return _tidy(arrays)


## Drops the points that no triangle uses.
func _tidy(arrays: Array) -> Array:
	var tool := SurfaceTool.new()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	tool.create_from(mesh, 0)
	tool.deindex()
	tool.index()
	return tool.commit_to_arrays()
