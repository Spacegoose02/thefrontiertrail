extends SceneTree
## Turns the clothes from tools/make_clothes.py into meshes in art/people, with
## lighter copies for far off. How to run it is written at the top of that file.

## What is dyed alike. scripts/outfit.gd gives each of these a color.
const DYES := {
	"coat": 0, "shirt": 0, "cuffs": 0, "bodice": 0, "skirt": 0, "placket": 0, "vest": 1, "legs": 2, "band": 2, "linen": 3,
	"tie": 4, "leather": 5, "brass": 6, "buttons": 4, "braces": 7, "apron": 8, "shawl": 9,
}
## Worn by some and not by others, so each is a mesh of its own.
const EXTRAS: Array[String] = ["apron", "shawl"]


func _init() -> void:
	var from := OS.get_cmdline_user_args()[0]
	for name: String in ["coat", "shirt", "dress"]:
		var about: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [from, name]))
		var joints := {}
		for joint: String in about["joints"]:
			var at: Array = about["joints"][joint]
			joints[joint] = Vector3(at[0], at[1], at[2])
		var cloth := _begin()
		var skin := _begin()
		var sizes := [0, 0]
		for part: String in about["parts"]:
			var path := "%s/%s_%s" % [from, name, part]
			if part in EXTRAS:
				var extra := _begin()
				_add(extra, path, DYES[part], 0)
				_save({"cloth": extra}, joints, "%s_%s" % [name, part])
			elif part == "skin":
				sizes[1] = _add(skin, path, 0, sizes[1])
			else:
				sizes[0] = _add(cloth, path, DYES[part], sizes[0])
		_save({"cloth": cloth, "skin": skin}, joints, name)
	quit()


func _begin() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


func _save(surfaces: Dictionary, joints: Dictionary, name: String) -> void:
	var levels := ImporterMesh.new()
	for which: String in surfaces:
		var tool: SurfaceTool = surfaces[which]
		tool.generate_tangents()
		levels.add_surface(Mesh.PRIMITIVE_TRIANGLES, tool.commit_to_arrays(), [], {}, null, which)
	var rests := []
	for bone in Outfit.BONES:
		rests.append(Transform3D(Basis.IDENTITY, Outfit.place(bone, joints)))
	levels.generate_lods(60.0, 25.0, rests)
	var mesh := levels.get_mesh()
	mesh.set_meta("joints", joints)
	var to := "res://art/people/%s.res" % name
	ResourceSaver.save(mesh, to, ResourceSaver.FLAG_COMPRESS)
	print(to, " ", mesh.get_aabb(), " ", mesh.surface_get_array_len(0))


## Adds one part after [param before] other points. Gives how many there are then.
func _add(tool: SurfaceTool, path: String, dye: int, before: int) -> int:
	var read := func(what: String) -> PackedByteArray: return FileAccess.get_file_as_bytes("%s_%s.bin" % [path, what])
	var points: PackedVector3Array = read.call("points").to_vector3_array()
	var normals: PackedVector3Array = read.call("normals").to_vector3_array()
	var uvs: PackedVector2Array = read.call("uvs").to_vector2_array()
	var weights: PackedFloat32Array = read.call("weights").to_float32_array()
	var bones: PackedInt32Array = read.call("bones").to_int32_array()
	var faces: PackedInt32Array = read.call("faces").to_int32_array()
	# How many meters the picture spans here, so that every weave is as fine.
	var real := 0.0
	var pictured := 0.0
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		real += (points[b] - points[a]).cross(points[c] - points[a]).length()
		pictured += absf((uvs[b] - uvs[a]).cross(uvs[c] - uvs[a]))
	var span := sqrt(real / maxf(pictured, 1e-9))
	for i in points.size():
		tool.set_normal(normals[i])
		tool.set_uv(uvs[i])
		tool.set_uv2(Vector2(dye, span))
		tool.set_bones(bones.slice(i * 4, i * 4 + 4))
		tool.set_weights(weights.slice(i * 4, i * 4 + 4))
		tool.add_vertex(points[i])
	for i in faces:
		tool.add_index(before + i)
	return before + points.size()
