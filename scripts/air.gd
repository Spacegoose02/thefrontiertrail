class_name Air
extends Node3D
## The sky, the sun and moon, and the weather, for one stretch of land.

const SKY_WORDS := {
	# Gloom, cloud cover, fog, wet and wind.
	"clear": [0.0, 0.40, 0.00055, 0.0, 0.8],
	"cloudy": [0.62, 0.86, 0.0010, 0.0, 1.1],
	"fog": [0.42, 0.97, 0.017, 0.25, 0.25],
	"rain": [0.88, 1.0, 0.0038, 0.85, 1.4],
	"downpour": [0.97, 1.0, 0.0085, 1.0, 2.4],
	"thunder": [1.0, 1.0, 0.0060, 1.0, 2.6],
	"snow": [0.80, 1.0, 0.0065, 0.0, 0.9],
	"blizzard": [0.94, 1.0, 0.040, 0.0, 4.2],
}
## Seconds for one kind of weather to turn into another.
const WEATHER_TURN := 9.0

var place: Place

var _air := Environment.new()
var _sun := DirectionalLight3D.new()
var _sky := ShaderMaterial.new()
var _falling: GPUParticles3D
var _falling_kind := ""
## How much light the open sky gives, before any roof.
var _daylight := 1.0
## Gloom, cover, fog, wet and wind now, and what they were and will be.
var _now: Array[float] = []
var _before: Array[float] = []
var _next: Array[float] = []
var _turned := 1.0
var _clock := Vector2(-INF, 0.0)
var _drift := Vector2.ZERO
var _bolt_light: DirectionalLight3D
var _flashing := 0.0
var _indoors := false


func _init(where: Place) -> void:
	place = where
	name = "Air"
	_sky.shader = preload("res://shaders/sky.gdshader")
	_sky.set_shader_parameter("clouds", preload("res://art/textures/clouds.png"))
	var sky := Sky.new()
	sky.sky_material = _sky
	_air.background_mode = Environment.BG_SKY
	_air.sky = sky
	_air.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_air.tonemap_mode = Environment.TONE_MAPPER_AGX
	_air.tonemap_exposure = 1.25
	_air.adjustment_enabled = true
	_air.adjustment_contrast = 1.10
	_air.adjustment_saturation = 1.05
	_air.fog_enabled = true
	_air.fog_aerial_perspective = 0.35
	var holder := WorldEnvironment.new()
	holder.environment = _air
	add_child(holder)
	_sun.shadow_enabled = true
	_sun.shadow_normal_bias = 1.4
	_sun.directional_shadow_blend_splits = true
	add_child(_sun)
	_apply_graphics()
	Settings.graphics_changed.connect(_apply_graphics)
	set_time(0, 10.0, "clear")
	_clock.x = -INF


## Turns the costly effects on or off. See [member Settings.graphics].
func _apply_graphics() -> void:
	var level := Settings.graphics
	if level == Settings.HIGH:
		_air.sky.radiance_size = Sky.RADIANCE_SIZE_256
		_air.sky.process_mode = Sky.PROCESS_MODE_REALTIME
	else:
		_air.sky.process_mode = Sky.PROCESS_MODE_QUALITY
		_air.sky.radiance_size = Sky.RADIANCE_SIZE_64
	_air.ssao_enabled = level > Settings.LOW
	_air.ssao_radius = 1.4
	_air.ssao_intensity = 2.2
	_air.ssao_light_affect = 0.12
	_air.ssil_enabled = level == Settings.HIGH
	_air.ssil_intensity = 0.8
	_air.glow_enabled = level > Settings.LOW
	_air.glow_intensity = 0.45
	_air.glow_bloom = 0.02
	_air.glow_hdr_threshold = 1.3
	# A glint of sun on something small must not spread into a ball of light.
	_air.glow_hdr_luminance_cap = 3.0
	_sun.directional_shadow_mode = (
		DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if level == Settings.LOW
		else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	)
	_sun.directional_shadow_max_distance = [70.0, 120.0, 190.0][level]


## Open sky lights everything evenly, so it is turned down while you are indoors.
func shade(at: Vector3, indoors: bool, delta: float) -> void:
	_indoors = indoors
	_air.ambient_light_energy = lerpf(
		_air.ambient_light_energy, _daylight * (0.42 if indoors else 1.0), 1.0 - exp(-5.0 * delta)
	)
	if _falling != null:
		_falling.visible = not indoors
		_falling.global_position = at + Vector3.UP * 7.0


func _process(delta: float) -> void:
	_drift += Vector2(0.0006, 0.00022) * (0.5 + _now[4]) * delta
	if Settings.graphics == Settings.HIGH:
		_sky.set_shader_parameter("drift", _drift)
	if _turned < 1.0:
		_turned = minf(_turned + delta / WEATHER_TURN, 1.0)
		for i in _now.size():
			_now[i] = lerpf(_before[i], _next[i], smoothstep(0.0, 1.0, _turned))
		_light_the_land()


## Moves the sun, and changes the sky for the weather. When only the weather is
## new, it turns slowly. Waking up on another day, or hours later, does not wait.
func set_time(day: int, hour: float, weather: String) -> void:
	var words: Array = SKY_WORDS.get(weather, SKY_WORDS["cloudy"])
	if day != int(_clock.x) or absf(hour - _clock.y) > 1.0:
		_now.assign(words)
		_next.assign(words)
		_turned = 1.0
		_drift = Vector2(fmod(day * 0.173 + hour * 0.011, 1.0), fmod(day * 0.317, 1.0))
		_sky.set_shader_parameter("drift", _drift)
	elif Array(_next) != words.map(func(one: float) -> float: return one):
		_before.assign(_now)
		_next.assign(words)
		_turned = 0.0
	_clock = Vector2(day, hour)
	_light_the_land()
	_fall(weather)


func _light_the_land() -> void:
	var day := int(_clock.x)
	var hour := _clock.y
	var gloom := _now[0]
	var half := Almanac.light_hours(day) * 0.5
	var height := maxf(Almanac.noon_height(day), place.sun_height * 0.8) * cos((hour - 12.0) / half * PI * 0.5)
	var day_part := smoothstep(-9.0, 5.0, height)
	var turn := deg_to_rad((hour - 12.0) * 15.0)
	var up := deg_to_rad(height)
	_sky.set_shader_parameter("sun_at", Vector3(-cos(turn) * cos(up), sin(up), -sin(turn) * cos(up)))
	up = maxf(up, deg_to_rad(2.0))
	if height < -1.0:
		# The moon takes over, high in the south.
		turn = -0.5
		up = 0.9
	var from := Vector3(-cos(turn) * cos(up), sin(up), -sin(turn) * cos(up))
	_sun.basis = Basis.looking_at(-from, Vector3.UP)
	if height < -1.0:
		_sun.light_color = Color(0.60, 0.72, 1.0)
		_sun.light_energy = 0.20 * (1.0 - gloom * 0.8) * smoothstep(-1.0, -8.0, height)
	else:
		_sun.light_color = Color(1.0, 0.50, 0.24).lerp(Color(1.0, 0.93, 0.82), smoothstep(1.0, 32.0, height))
		_sun.light_energy = 2.9 * (1.0 - gloom * 0.93) * smoothstep(-1.0, 12.0, height)
	# Light through cloud comes from everywhere, so shadows soften.
	_sun.light_angular_distance = lerpf(0.5, 4.0, gloom)
	_sun.shadow_opacity = lerpf(1.0, 0.55, gloom)
	_sky.set_shader_parameter("gloom", gloom)
	_sky.set_shader_parameter("cover", _now[1])
	_sky.set_shader_parameter("night", 1.0 - day_part)
	_daylight = lerpf(2.2, 1.0 + 0.25 * gloom, day_part)
	var low := 1.0 - smoothstep(2.0, 26.0, height)
	var haze := Color(0.47, 0.57, 0.70).lerp(Color(0.66, 0.52, 0.42), low * 0.7).lerp(Color(0.50, 0.54, 0.58), gloom)
	_air.fog_light_color = Color(0.012, 0.017, 0.032).lerp(haze, day_part)
	_air.fog_density = _now[2]
	_air.fog_sun_scatter = lerpf(0.16, 0.0, gloom)
	_air.fog_sky_affect = clampf(_now[2] * 50.0 - 0.12, 0.0, 0.95)
	RenderingServer.global_shader_parameter_set("season_wet", _now[3])
	RenderingServer.global_shader_parameter_set("season_wind", Vector2(0.93, 0.36) * _now[4])


## One stroke of lightning, somewhere over the hills.
func lightning() -> void:
	var luck := RandomNumberGenerator.new()
	var angle := luck.randf() * TAU
	var way := Vector3(sin(angle), 0.0, cos(angle))
	var eye := get_viewport().get_camera_3d()
	var far := luck.randf_range(320.0, 650.0)
	var bolt := MeshInstance3D.new()
	bolt.mesh = _bolt(luck, far)
	bolt.position = (eye.global_position if eye != null else Vector3.ZERO) + way * far
	bolt.rotation.y = angle
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bolt)
	if _bolt_light == null:
		_bolt_light = DirectionalLight3D.new()
		_bolt_light.light_color = Color(0.74, 0.82, 1.0)
		_bolt_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		add_child(_bolt_light)
	_bolt_light.basis = Basis.looking_at(-(way + Vector3.UP * 0.9), Vector3.UP)
	_sky.set_shader_parameter("flash_at", way + Vector3.UP * 0.25)
	_flash(1.0)
	# It flickers two or three times before it goes dark.
	var tween := create_tween()
	for one: Array in [[0.25, 0.09], [0.85, 0.04], [0.15, 0.09], [0.55, 0.04], [0.0, 0.45]]:
		tween.tween_method(_flash, _flashing, float(one[0]), float(one[1]))
		_flashing = one[0]
	tween.tween_callback(bolt.queue_free)
	get_tree().create_timer(0.35).timeout.connect(bolt.hide)


func _flash(much: float) -> void:
	_sky.set_shader_parameter("flash", 0.0 if _indoors else much)
	_bolt_light.light_energy = much * 2.2
	_bolt_light.visible = much > 0.001


## A jagged ribbon from the clouds to the ground, with a few forks.
func _bolt(luck: RandomNumberGenerator, far: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wide := far * 0.0022
	# Each branch: where it starts, how low it goes and how thick it is.
	var starts: Array[Array] = [[Vector3(luck.randf_range(-40, 40), 520, 0), -60.0, wide]]
	while not starts.is_empty():
		var one: Array = starts.pop_back()
		var at: Vector3 = one[0]
		var thick: float = one[2]
		var main := thick == wide
		while at.y > float(one[1]) and thick > wide * 0.12:
			var to := at + Vector3(luck.randf_range(-15, 15), -luck.randf_range(8, 24), 0)
			var side := Vector3(thick, 0, 0)
			for corner: Vector3 in [at - side, at + side, to + side, at - side, to + side, to - side]:
				surface.add_vertex(corner)
			if main and luck.randf() < 0.22:
				starts.append([to, to.y - luck.randf_range(60, 130), wide * 0.45])
			if not main:
				thick *= 0.88
			at = to
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(9.0, 10.0, 14.0)
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.disable_fog = true
	surface.set_material(glow)
	return surface.commit()


## Rain or snow around the player.
func _fall(weather: String) -> void:
	var kind: String = {"thunder": "downpour"}.get(weather, weather)
	if kind == _falling_kind:
		return
	_falling_kind = kind
	if _falling != null:
		_falling.queue_free()
		_falling = null
	if kind not in ["rain", "downpour", "snow", "blizzard"]:
		return
	var snow := kind in ["snow", "blizzard"]
	var hard := kind in ["downpour", "blizzard"]
	var moves := ParticleProcessMaterial.new()
	moves.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	moves.emission_box_extents = Vector3(14, 2, 14)
	moves.direction = Vector3(0.30, -1.0, 0.12) if hard else Vector3(0.10, -1.0, 0.04)
	moves.spread = 1.5
	moves.gravity = Vector3.ZERO
	moves.initial_velocity_min = 15.0
	moves.initial_velocity_max = 19.0
	if snow:
		moves.spread = 12.0 if hard else 20.0
		moves.direction = Vector3(1.0, -0.42, 0.4) if hard else Vector3(0.25, -1.0, 0.1)
		moves.initial_velocity_min = 9.0 if hard else 1.0
		moves.initial_velocity_max = 15.0 if hard else 1.9
		moves.turbulence_enabled = true
		moves.turbulence_noise_strength = 2.2 if hard else 0.6
		moves.turbulence_noise_scale = 3.0
		moves.scale_min = 0.5
		moves.scale_max = 1.5
		if hard:
			# It blows in from upwind, so it is thick where you stand.
			moves.emission_shape_offset = Vector3(-9.0, -2.0, -3.6)
			moves.emission_box_extents = Vector3(14, 6, 14)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/falling.gdshader")
	paint.set_shader_parameter("snow", snow)
	var drop := QuadMesh.new()
	drop.size = Vector2(0.045, 0.045) if snow else Vector2(0.014, 0.75 if hard else 0.55)
	drop.material = paint
	_falling = GPUParticles3D.new()
	_falling.process_material = moves
	_falling.draw_pass_1 = drop
	_falling.amount = {"rain": 2200, "downpour": 6500, "snow": 5000, "blizzard": 9000}[kind]
	if Settings.graphics == Settings.LOW:
		_falling.amount /= 2
	_falling.lifetime = 0.62 if not snow else (1.5 if hard else 6.0)
	_falling.preprocess = _falling.lifetime
	if not snow:
		_falling.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	_falling.local_coords = false
	_falling.visibility_aabb = AABB(Vector3(-30, -25, -30), Vector3(60, 50, 60))
	_falling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_falling)
