class_name MeshKit
extends RefCounted
## Joins simple shapes into one mesh and wraps them in real materials.
## Vertex color is the surface color, and [member surface] says what it is made
## of. The pictures come from art/textures, in the same order as these names.

enum {
	WOOD, HEWN, SIDING, PAINTED, BRICK, RUBBLE, SHINGLE, BOARDS, PLASTER, CLOTH, STRAW, BARK, ROCK, SMOOTH, EARTH,
	GUESS = -1,
}

## How many meters one picture covers.
const SPAN: Array[float] = [1.3, 2.4, 1.15, 1.15, 1.6, 1.9, 1.5, 2.6, 2.4, 0.22, 0.9, 1.3, 1.8, 0.7, 1.1]

## What the next shapes are made of. When left to guess, brown is wood, grey is
## stone, and any other color is smooth, such as paint or iron.
var surface := GUESS
## How polished the next shapes are, from 0 for as they come to 1 for glass.
var shine := 0.0

var _uvs := PackedVector2Array()
var _kinds := PackedVector2Array()
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _skin_span := Vector2.ONE
var _skin_kind := Vector2.ZERO
static var _shared: ShaderMaterial


## Says what the next shapes are made of.
func of(what: int, polish := 0.0) -> MeshKit:
	surface = what
	shine = polish
	return self


func add(shape: PrimitiveMesh, place: Transform3D, color: Color, roughen := 0.0) -> void:
	var arrays := shape.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var made_of := surface if surface != GUESS else _guess(color)
	var kind := Vector2(made_of, shine)
	var directions: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	if roughen > 0.0:
		directions = _lumpy(points, indices, roughen)
	var facing := place.basis.inverse().transposed()
	var stretch := place.basis.get_scale()
	var size := shape.get_aabb().size * stretch
	# Wood grain runs along a thing. Bricks and boards lie level instead.
	var along := size.max_axis_index() if made_of in [WOOD, HEWN, BARK, STRAW, CLOTH] else -1
	var round_about := shape is CylinderMesh
	# So that no two boards show the same knots.
	var shift := Vector2(place.origin.x * 3.7 + place.origin.y * 5.1, place.origin.z * 4.3 + place.origin.y * 2.9)
	var corner := Vector3.ZERO
	if made_of in [SIDING, PAINTED, BRICK, RUBBLE, SHINGLE, BOARDS, PLASTER]:
		# These carry on from one part of a wall to the next.
		shift = Vector2.ZERO
		corner = place.basis.orthonormalized().inverse() * place.origin
		if round_about:
			corner = Vector3(0.0, corner.y, 0.0)
	for i in range(0, indices.size(), 3):
		var p := _nudge(points[indices[i]], roughen)
		var q := _nudge(points[indices[i + 1]], roughen)
		var r := _nudge(points[indices[i + 2]], roughen)
		var a := place * p
		var b := place * q
		var c := place * r
		var normal := (c - a).cross(b - a)
		if normal.length_squared() < 1e-10:
			continue
		_vertices.append_array([a, b, c])
		for k in 3:
			_normals.append((facing * directions[indices[i + k]]).normalized())
		_colors.append_array([color, color, color])
		_kinds.append_array([kind, kind, kind])
		p *= stretch
		q *= stretch
		r *= stretch
		var out := (r - p).cross(q - p).abs()
		p += corner
		q += corner
		r += corner
		var span := SPAN[made_of]
		_uvs.append_array([
			_flat(p, out, along, round_about) / span + shift, _flat(q, out, along, round_about) / span + shift,
			_flat(r, out, along, round_about) / span + shift,
		])


## The directions the points of a roughened shape face, so that a stone looks worn
## and not cut.
func _lumpy(points: PackedVector3Array, indices: PackedInt32Array, roughen: float) -> PackedVector3Array:
	var total := {}
	for i in range(0, indices.size(), 3):
		var p := _nudge(points[indices[i]], roughen)
		var q := _nudge(points[indices[i + 1]], roughen)
		var r := _nudge(points[indices[i + 2]], roughen)
		var normal := (r - p).cross(q - p)
		for k in 3:
			var key := points[indices[i + k]].snapped(Vector3.ONE * 0.001)
			total[key] = total.get(key, Vector3.ZERO) + normal
	var directions := PackedVector3Array()
	for point in points:
		directions.append(total.get(point.snapped(Vector3.ONE * 0.001), Vector3.UP).normalized())
	return directions


## Where a point of a shape falls on the picture, in meters, for a face that
## looks toward [param out].
static func _flat(p: Vector3, out: Vector3, along: int, round_about: bool) -> Vector2:
	if round_about and out.y < maxf(out.x, out.z):
		var around := atan2(p.x, p.z) * Vector2(p.x, p.z).length()
		return Vector2(p.y, around) if along == Vector3.AXIS_Y else Vector2(around, -p.y)
	var face := out.max_axis_index()
	var u := Vector3.AXIS_X
	var v := Vector3.AXIS_Y
	if face == Vector3.AXIS_X:
		u = Vector3.AXIS_Z
	elif face == Vector3.AXIS_Y:
		v = Vector3.AXIS_Z
	if along == v:
		return Vector2(p[v], p[u])
	return Vector2(p[u], p[v] if v == Vector3.AXIS_Z else -p[v])


static func _guess(color: Color) -> int:
	var most := maxf(color.r, maxf(color.g, color.b))
	var tint := (most - minf(color.r, minf(color.g, color.b))) / maxf(most, 0.01)
	if color.r >= color.g and color.g >= color.b:
		if tint > 0.2 and tint < 0.62:
			return WOOD
		if most > 0.3 and most < 0.62 and tint > 0.03:
			return ROCK
	return SMOOTH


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
	shape.radial_segments = 14
	shape.rings = 8
	add(shape, Transform3D(turned * Basis.from_scale(size), at), color, roughen)


## A ring standing upright, facing along x like a wheel.
func ring(
	inner: float, outer: float, at: Vector3, color: Color, parts := 16, roughen := 0.0
) -> void:
	var shape := TorusMesh.new()
	shape.inner_radius = inner
	shape.outer_radius = outer
	shape.rings = parts
	shape.ring_segments = 8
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
	var made_of := surface if surface != GUESS else SMOOTH
	_skin_kind = Vector2(made_of, shine)
	_skin_span = _measure(rows, around, closed) / SPAN[made_of]
	for r in rows.size() - 1:
		for i in columns:
			var j := (i + 1) % around
			_corners(rows, smooth, [Vector2i(r, i), Vector2i(r, j), Vector2i(r + 1, j)], color, 1.0, paint)
			_corners(rows, smooth, [Vector2i(r, i), Vector2i(r + 1, j), Vector2i(r + 1, i)], color, 1.0, paint)
			if both_sides:
				_corners(rows, smooth, [Vector2i(r, i), Vector2i(r + 1, j), Vector2i(r, j)], color, -1.0, paint)
				_corners(rows, smooth, [Vector2i(r, i), Vector2i(r + 1, i), Vector2i(r + 1, j)], color, -1.0, paint)


## How far apart the points of a skin lie, across and up.
func _measure(rows: Array[PackedVector3Array], around: int, closed: bool) -> Vector2:
	var widest := 0.0
	var tall := 0.0
	for r in rows.size():
		var long := 0.0
		for i in (around if closed else around - 1):
			long += rows[r][i].distance_to(rows[r][(i + 1) % around])
		widest = maxf(widest, long)
		if r > 0:
			tall += rows[r][0].distance_to(rows[r - 1][0])
	return Vector2(widest / around, tall / maxi(rows.size() - 1, 1))


func _corners(
	rows: Array[PackedVector3Array], smooth: Array[PackedVector3Array], which: Array[Vector2i],
	color: Color, way: float, paint: Callable
) -> void:
	var a := rows[which[0].x][which[0].y]
	var b := rows[which[1].x][which[1].y]
	var c := rows[which[2].x][which[2].y]
	if (c - a).cross(b - a).length_squared() < 1e-16:
		return
	# The last strip closes the loop, so its far side is one step further on.
	var wraps := which[0].y == rows[0].size() - 1
	for corner in which:
		var at := rows[corner.x][corner.y]
		var across := rows[0].size() if wraps and corner.y == 0 else corner.y
		_uvs.append(Vector2(across, corner.x) * _skin_span)
		_kinds.append(_skin_kind)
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


## A rounded body through [param points], which all lie in a plane facing sideways,
## as an animal does. Each size is half its width, then half its height.
func body(points: Array[Vector3], sizes: Array[Vector2], color: Color, sides := 14, paint := Callable()) -> void:
	var rows: Array[PackedVector3Array] = []
	var last := points.size() - 1
	for i in last + 1:
		var along := (points[mini(i + 1, last)] - points[maxi(i - 1, 0)]).normalized()
		var up := along.cross(Vector3.RIGHT)
		var size := sizes[i]
		if i == 0:
			rows.append(_circle(points[0] - along * size.y * 0.4, Vector3.ZERO, Vector3.ZERO, sides))
			rows.append(_circle(points[0] - along * size.y * 0.28, up * size.y * 0.65, Vector3.RIGHT * size.x * 0.65, sides))
		rows.append(_circle(points[i], up * size.y, Vector3.RIGHT * size.x, sides))
		if i == last:
			rows.append(_circle(points[i] + along * size.y * 0.28, up * size.y * 0.65, Vector3.RIGHT * size.x * 0.65, sides))
			rows.append(_circle(points[i] + along * size.y * 0.4, Vector3.ZERO, Vector3.ZERO, sides))
	skin(rows, color, true, false, paint)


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


## The one material that shows everything a kit makes. Colors with an alpha below
## 1 mark what snow can settle on, and [method snowy] makes one.
static func painted() -> ShaderMaterial:
	if _shared == null:
		_shared = ShaderMaterial.new()
		_shared.shader = preload("res://shaders/surface.gdshader")
		_shared.set_shader_parameter("colors", preload("res://art/textures/surfaces_color.jpg"))
		_shared.set_shader_parameter("details", preload("res://art/textures/surfaces_detail.jpg"))
	return _shared


static func weathered() -> ShaderMaterial:
	return painted()


static func snowy(color: Color) -> Color:
	return Color(color, 0.5)


func build(material: Material) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _kinds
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
