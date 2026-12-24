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
void vertex() {
	if (leaf) UV = (UV * 0.985 + 0.0075 + vec2(mod(UV2.x, 2.0), floor(UV2.x * 0.5))) * 0.5;
}
void fragment() {
	vec3 lit = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float light = 0.80 + 0.20 * lit.y;
	if (leaf) {
		vec4 sprig = texture(sprigs, UV);
		if (sprig.a < 0.42) discard;
		ALBEDO = vec3(sprig.r * COLOR.r * light, sprig.g * 0.8, 0.0);
	} else {
		ALBEDO = vec3(0.42 * light * COLOR.r, 1.0, 0.0);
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
			sheet.blit_rect(_shrink(picture), Rect2i(0, 0, CELL, CELL), Vector2i(i, bare) * CELL)
		tree.free()
	sheet.save_png("res://art/textures/far_trees.png")
	print("Saved ", sheet.get_size())
	quit()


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
					total += Vector3(plain.r, plain.g, 0.0)
					full += 1.0
			if full > 0.0:
				total /= full
				to.set_pixel(x, y, Color(total.x, total.y, 0.0, full / 16.0))
			else:
				to.set_pixel(x, y, Color(0.35, 0.0, 0.0, 0.0))
	return to
