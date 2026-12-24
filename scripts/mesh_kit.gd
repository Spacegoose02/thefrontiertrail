class_name MeshKit
extends RefCounted
## Joins simple shapes into one faceted low-poly mesh.
## Vertex color is the surface color; its alpha marks leaves, which the tree
## shader tints per tree and moves in the wind.

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()


func add(shape: PrimitiveMesh, place: Transform3D, color: Color, roughen := 0.0) -> void:
	var arrays := shape.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, indices.size(), 3):
		var a := place * _nudge(points[indices[i]], roughen)
		var b := place * _nudge(points[indices[i + 1]], roughen)
		var c := place * _nudge(points[indices[i + 2]], roughen)
		var normal := (c - a).cross(b - a)
		if normal.length_squared() < 1e-10:
			continue
		normal = normal.normalized()
		_vertices.append_array([a, b, c])
		_normals.append_array([normal, normal, normal])
		_colors.append_array([color, color, color])


func box(size: Vector3, at: Vector3, color: Color, turned := Basis.IDENTITY) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	add(shape, Transform3D(turned, at), color)


func cone(
	bottom: float, top: float, tall: float, sides: int, at: Vector3, color: Color,
	turned := Basis.IDENTITY
) -> void:
	var shape := CylinderMesh.new()
	shape.bottom_radius = bottom
	shape.top_radius = top
	shape.height = tall
	shape.radial_segments = sides
	shape.rings = 0
	add(shape, Transform3D(turned, at), color)


func ball(
	size: Vector3, at: Vector3, color: Color, turned := Basis.IDENTITY, roughen := 0.0
) -> void:
	var shape := SphereMesh.new()
	shape.radius = 1.0
	shape.height = 2.0
	shape.radial_segments = 8
	shape.rings = 5
	add(shape, Transform3D(turned * Basis.from_scale(size), at), color, roughen)


## A ring standing upright, facing along x like a wheel.
func ring(
	inner: float, outer: float, at: Vector3, color: Color, parts := 16, roughen := 0.0
) -> void:
	var shape := TorusMesh.new()
	shape.inner_radius = inner
	shape.outer_radius = outer
	shape.rings = parts
	shape.ring_segments = 5
	add(shape, Transform3D(Basis(Vector3.BACK, PI / 2.0), at), color, roughen)


func node(material: Material = painted()) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = build(material)
	return instance


## The plain matte material that shows the kit's own colors.
static func painted() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.95
	return material


func build(material: Material) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	return mesh


## Depends only on the position, so corners shared by two faces stay joined.
func _nudge(p: Vector3, amount: float) -> Vector3:
	if amount == 0.0:
		return p
	var q := p.snapped(Vector3.ONE * 0.001)
	return p + Vector3(
		sin(q.x * 12.9 + q.y * 78.2 + q.z * 37.7),
		sin(q.x * 39.3 + q.y * 11.1 + q.z * 83.1),
		sin(q.x * 73.1 + q.y * 52.2 + q.z * 9.1)
	) * amount
