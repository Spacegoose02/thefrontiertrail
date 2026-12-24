class_name Flames
extends Node3D
## A small fire: flames, embers and a light that flickers.

const GLOW := Color(1.0, 0.55, 0.26)

var _light := OmniLight3D.new()
var _bright: float
var _time := randf() * 20.0


## [param size] is how wide the flames are, in meters. [param reach] is how far
## its light carries.
func _init(size: float, bright: float, reach: float) -> void:
	_bright = bright
	for i in 3:
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/flame.gdshader")
		paint.set_shader_parameter("ripples", preload("res://art/textures/water.png"))
		paint.set_shader_parameter("luck", i * 0.37)
		paint.set_shader_parameter("strength", 0.65)
		var card := QuadMesh.new()
		card.size = Vector2(1.0, 1.25) * size * (1.0 - 0.18 * i)
		card.center_offset = Vector3.UP * card.size.y * 0.5
		card.material = paint
		var flame := MeshInstance3D.new()
		flame.mesh = card
		flame.position = Vector3(0.12 * (i - 1), 0.0, 0.10 * (i % 2) - 0.05) * size
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The shader turns the card, so its bounds must cover every side.
		flame.custom_aabb = AABB(Vector3(-size, 0, -size), Vector3(2, 1.4, 2) * size)
		add_child(flame)
	_light.position = Vector3.UP * size * 0.9
	_light.light_color = GLOW
	_light.light_energy = bright
	_light.omni_range = reach
	_light.omni_attenuation = 1.1
	add_child(_light)


## Moves the light away from walls that would swallow it.
func light_from(at: Vector3) -> Flames:
	_light.position = at
	return self


func _process(delta: float) -> void:
	_time += delta
	_light.light_energy = _bright * (0.88 + 0.08 * sin(_time * 9.1) + 0.06 * sin(_time * 15.7 + 1.3) + 0.05 * sin(_time * 4.3))


## Glowing coals under the flames, inside [param across].
static func embers(across: Vector3, at: Vector3, luck: RandomNumberGenerator) -> MeshInstance3D:
	var kit := MeshKit.new()
	kit.surface = MeshKit.ROCK
	for i in 16:
		var spot := at + Vector3(luck.randf_range(-0.5, 0.5), luck.randf_range(-0.2, 0.5), luck.randf_range(-0.5, 0.5)) * across
		kit.ball(Vector3(0.045, 0.030, 0.04) * luck.randf_range(0.7, 1.4), spot, Color.WHITE, Basis(Vector3.UP, i), 0.12)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.10, 0.06, 0.05)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.26, 0.05)
	glow.emission_energy_multiplier = 1.8
	glow.emission_texture = preload("res://art/textures/water.png")
	glow.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	var coals := kit.node(glow)
	coals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return coals


## Soft smoke that rises and drifts with the wind.
static func smoke(size: float, amount := 26) -> CPUParticles3D:
	var soft := GradientTexture2D.new()
	soft.gradient = Gradient.new()
	soft.gradient.set_color(0, Color(1, 1, 1, 0.55))
	soft.gradient.set_color(1, Color(1, 1, 1, 0))
	soft.gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.width = 64
	soft.height = 64
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.52, 0.51, 0.50, 0.55)
	grey.albedo_texture = soft
	grey.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grey.vertex_color_use_as_albedo = true
	grey.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	grey.billboard_keep_scale = true
	grey.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	grey.roughness = 1.0
	grey.backlight_enabled = true
	grey.backlight = Color(0.4, 0.4, 0.4)
	var puff := QuadMesh.new()
	puff.size = Vector2(1.6, 1.6)
	puff.material = grey
	var rising := CPUParticles3D.new()
	rising.mesh = puff
	rising.amount = amount
	rising.lifetime = 9.0
	rising.preprocess = 9.0
	rising.direction = Vector3(0.25, 1.0, 0.1)
	rising.spread = 9.0
	rising.gravity = Vector3(0.12, 0.05, 0.04)
	rising.initial_velocity_min = 1.0
	rising.initial_velocity_max = 1.7
	rising.angle_max = 360.0
	rising.angular_velocity_max = 14.0
	rising.scale_amount_min = size
	rising.scale_amount_max = size * 1.8
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.30))
	grow.add_point(Vector2(1.0, 1.0))
	rising.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.add_point(0.08, Color(1, 1, 1, 1))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	rising.color_ramp = fade
	rising.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return rising
