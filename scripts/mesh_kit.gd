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


## A skin stretched over rows of points. Rows run from bottom to top, and the
## points of each run around it, from the front to the right. Unlike the other
## shapes it is shaded smoothly. [param paint] can give each point its own color.
func skin(
	rows: Array[PackedVector3Array], color: Color, closed := true, both_sides := false,
	paint := Callable()
) -> void:
	var around := rows[0].size()
	var columns := around if closed else around - 1
	var smooth: Array[PackedVector3Array] = []
	for row in rows:
		var empty := PackedVector3Array()
		empty.resize(around)
		smooth.append(empty)
	for r in rows.size() - 1:
		for i in columns:
			var j := (i + 1) % around
			var normal := (rows[r + 1][j] - rows[r][i]).cross(rows[r][j] - rows[r + 1][i])
			for corner: Vector2i in [Vector2i(r, i), Vector2i(r, j), Vector2i(r + 1, i), Vector2i(r + 1, j)]:
				smooth[corner.x][corner.y] += normal
	for r in rows.size() - 1:
		for i in columns:
			var j := (i + 1) % around
			_corners(rows, smooth, [Vector2i(r, i), Vector2i(r, j), Vector2i(r + 1, j)], color, 1.0, paint)
			_corners(rows, smooth, [Vector2i(r, i), Vector2i(r + 1, j), Vector2i(r + 1, i)], color, 1.0, paint)
			if both_sides:
				_corners(rows, smooth, [Vector2i(r, i), Vector2i(r + 1, j), Vector2i(r, j)], color, -1.0, paint)
				_corners(rows, smooth, [Vector2i(r, i), Vector2i(r + 1, i), Vector2i(r + 1, j)], color, -1.0, paint)


func _corners(
	rows: Array[PackedVector3Array], smooth: Array[PackedVector3Array], which: Array[Vector2i],
	color: Color, way: float, paint: Callable
) -> void:
	var a := rows[which[0].x][which[0].y]
	var b := rows[which[1].x][which[1].y]
	var c := rows[which[2].x][which[2].y]
	if (c - a).cross(b - a).length_squared() < 1e-16:
		return
	for corner in which:
		var at := rows[corner.x][corner.y]
		_vertices.append(at)
		_normals.append(smooth[corner.x][corner.y].normalized() * way)
		_colors.append(paint.call(at) if paint.is_valid() else color)


## A rounded tube through [param points], as thick as [param sizes] at each of
## them. [param flat] squeezes it from front to back.
func limb(points: Array[Vector3], sizes: Array[float], color: Color, sides := 9, flat := 1.0) -> void:
	var rows: Array[PackedVector3Array] = []
	var last := points.size() - 1
	for i in last + 1:
		var along := (points[mini(i + 1, last)] - points[maxi(i - 1, 0)]).normalized()
		var front := Vector3.FORWARD if absf(along.z) < 0.9 else Vector3.UP
		front = (front - along * front.dot(along)).normalized()
		var right := front.cross(along)
		if i == 0:
			rows.append(_circle(points[i], Vector3.ZERO, Vector3.ZERO, sides))
			rows.append(_circle(points[i] - along * sizes[i] * 0.35, front * sizes[i] * 0.7 * flat, right * sizes[i] * 0.7, sides))
		rows.append(_circle(points[i], front * sizes[i] * flat, right * sizes[i], sides))
		if i == last:
			rows.append(_circle(points[i] + along * sizes[i] * 0.35, front * sizes[i] * 0.7 * flat, right * sizes[i] * 0.7, sides))
			rows.append(_circle(points[i] + along * sizes[i] * 0.5, Vector3.ZERO, Vector3.ZERO, sides))
	rows[0] = _circle(points[0] - (points[1] - points[0]).normalized() * sizes[0] * 0.5, Vector3.ZERO, Vector3.ZERO, sides)
	skin(rows, color)


static func _circle(at: Vector3, front: Vector3, right: Vector3, sides: int) -> PackedVector3Array:
	var row := PackedVector3Array()
	for i in sides:
		var angle := i * TAU / sides
		row.append(at + front * cos(angle) + right * sin(angle))
	return row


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


## For things outdoors that snow can settle on. Colors with an alpha below 1
## mark where, and [method snowy] makes one.
static func weathered() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/weathered.gdshader")
	return material


static func snowy(color: Color) -> Color:
	return Color(color, 0.5)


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
