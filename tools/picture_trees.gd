extends SceneTree
## Photographs the trees in art/trees for shaders/far_tree.gdshader.
## Run: xvfb-run godot --path . -s res://tools/picture_trees.gd

## These match the ones in scripts/woods.gd.
const KINDS: Array[String] = ["oak", "maple", "ash", "poplar", "pine"]
const PICTURE_SIZE := 17.0
const CELL := 256
const PAINT := "
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D sprigs : filter_linear_mipmap;
uniform bool leaf;
varying float near;
void vertex() {
	near = VERTEX.z / 14.0 + 0.5;
	if (leaf) UV = (UV * 0.985 + 0.0075 + vec2(mod(UV2.x, 2.0), floor(UV2.x * 0.5))) * 0.5;
}
void fragment() {
	vec3 lit = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float light = 0.80 + 0.20 * lit.y;
	if (leaf) {
		vec4 sprig = texture(sprigs, UV);
		if (sprig.a < 0.42) discard;
		ALBEDO = vec3(sprig.r * COLOR.r * light, sprig.g * 0.8, near);
	} else {
		ALBEDO = vec3(0.42 * light * COLOR.r, 1.0, near);
	}
}
"


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var sheet := Image.create_empty(CELL * KINDS.size(), CELL * 2, false, Image.FORMAT_RGBA8)
	var view := SubViewport.new()
	view.size = Vector2i(CELL, CELL) * 4
	view.transparent_bg = true
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = PICTURE_SIZE
	eye.position = Vector3(0, PICTURE_SIZE * 0.5, 30)
	view.add_child(eye)
	var shader := Shader.new()
	shader.code = PAINT
	for i in KINDS.size():
		var tree := MeshInstance3D.new()
		tree.mesh = load("res://art/trees/%s.res" % KINDS[i])
		for part in 2:
			var paint := ShaderMaterial.new()
			paint.shader = shader
			paint.set_shader_parameter("leaf", part == 1)
			paint.set_shader_parameter("sprigs", load("res://art/textures/leaves.png"))
			tree.set_surface_override_material(part, paint)
		view.add_child(tree)
		for bare in 2:
			if bare == 1:
				var nothing := ShaderMaterial.new()
				nothing.shader = Shader.new()
				nothing.shader.code = "shader_type spatial; void fragment() { discard; }"
				tree.set_surface_override_material(1, nothing)
			for frame in 4:
				await RenderingServer.frame_post_draw
			var picture := view.get_texture().get_image()
			picture.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(_shade(_shrink(picture), bare == 1), Rect2i(0, 0, CELL, CELL), Vector2i(i, bare) * CELL)
		tree.free()
	sheet.save_png("res://art/textures/far_trees.png")
	print("Saved ", sheet.get_size())
	quit()


## Darkens the hollows between the boughs and lights their tops. Blue comes in as
## how near each dot is, and goes out as which way it faces, left or right.
func _shade(tree: Image, bare: bool) -> Image:
	var depth := PackedFloat32Array()
	var full := PackedFloat32Array()
	for y in CELL:
		for x in CELL:
			var dot := tree.get_pixel(x, y)
			depth.append(dot.b * dot.a)
			full.append(dot.a)
	var small := _smooth(depth, full, 3)
	var large := _smooth(depth, full, 14)
	for y in CELL:
		for x in CELL:
			var dot := tree.get_pixel(x, y)
			var at := y * CELL + x
			if dot.a == 0.0 or bare:
				tree.set_pixel(x, y, Color(dot.r, dot.g, 0.5, dot.a))
				continue
			var hollow := (small[at] - large[at]) * 14.0
			var fine := (dot.b - small[at]) * 14.0
			var above := small[maxi(y - 3, 0) * CELL + x]
			var below := small[mini(y + 3, CELL - 1) * CELL + x]
			var left := small[y * CELL + maxi(x - 3, 0)]
			var right := small[y * CELL + mini(x + 3, CELL - 1)]
			var light := 1.0 + clampf(hollow * 0.30, -0.45, 0.25) + clampf(fine * 0.22, -0.35, 0.2)
			light += clampf((below - above) * 14.0 * 0.35, -0.3, 0.3)
			var turned := clampf(0.5 + (left - right) * 14.0 * 0.4, 0.0, 1.0)
			tree.set_pixel(x, y, Color(clampf(dot.r * light, 0.0, 1.0), dot.g, turned, dot.a))
	return tree


## The mean of the filled dots around each one.
func _smooth(values: PackedFloat32Array, full: PackedFloat32Array, reach: int) -> PackedFloat32Array:
	var sums := PackedFloat64Array()
	var counts := PackedFloat64Array()
	sums.resize((CELL + 1) * (CELL + 1))
	counts.resize((CELL + 1) * (CELL + 1))
	var wide := CELL + 1
	for y in CELL:
		for x in CELL:
			var at := (y + 1) * wide + x + 1
			sums[at] = values[y * CELL + x] + sums[at - 1] + sums[at - wide] - sums[at - wide - 1]
			counts[at] = full[y * CELL + x] + counts[at - 1] + counts[at - wide] - counts[at - wide - 1]
	var result := PackedFloat32Array()
	for y in CELL:
		for x in CELL:
			var a := maxi(x - reach, 0)
			var b := mini(x + reach + 1, CELL)
			var c := maxi(y - reach, 0) * wide
			var d := mini(y + reach + 1, CELL) * wide
			var count := counts[d + b] - counts[d + a] - counts[c + b] + counts[c + a]
			var sum := sums[d + b] - sums[d + a] - sums[c + b] + sums[c + a]
			result.append(sum / count if count > 0.01 else 0.5)
	return result


## A quarter of the size, counting only the dots that hold some tree, and with
## the colors spread past the edges.
func _shrink(from: Image) -> Image:
	var to := Image.create_empty(CELL, CELL, false, Image.FORMAT_RGBA8)
	for y in CELL:
		for x in CELL:
			var total := Vector3.ZERO
			var full := 0.0
			for k in 16:
				var dot := from.get_pixel(x * 4 + k % 4, y * 4 + k / 4)
				if dot.a > 0.5:
					# The view shows brighter values than it was given.
					var plain := dot.srgb_to_linear()
					total += Vector3(plain.r, plain.g, plain.b)
					full += 1.0
			if full > 0.0:
				total /= full
				to.set_pixel(x, y, Color(total.x, total.y, total.z, full / 16.0))
			else:
				to.set_pixel(x, y, Color(0.35, 0.0, 0.0, 0.0))
	return to
