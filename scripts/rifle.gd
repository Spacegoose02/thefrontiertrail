class_name Rifle
extends Node3D
## A muzzle-loading rifle held in front of you. It fires once, then takes a
## while to load again. It has sights and no crosshair.

signal fired(from: Vector3, toward: Vector3)
signal snapped

const HIP := Vector3(0.20, -0.21, -0.42)
const AIMED := Vector3(0.0, -0.083, -0.30)
const LOAD_SECONDS := 8.0
const ZOOM := 34.0

var player: Player
var journey: Journey
var sounds: Sounds
var sky := "clear"
var loading := 0.0
## From 0 at the hip to 1 at the shoulder.
var aim := 0.0

var _time := 0.0
var _kick := 0.0
var _body := Node3D.new()
var _wide := 75.0
var _luck := RandomNumberGenerator.new()


func _ready() -> void:
	add_child(_body)
	var kit := MeshKit.new()
	var walnut := Color(0.33, 0.20, 0.12)
	var iron := Color(0.23, 0.23, 0.25)
	kit.cone(0.013, 0.011, 1.02, 8, Vector3(0, 0.045, -0.50), iron, Basis(Vector3.RIGHT, -PI / 2.0))
	kit.limb([Vector3(0, 0.022, -0.86), Vector3(0, 0.018, -0.4), Vector3(0, 0.008, 0.0), Vector3(0, -0.02, 0.10)] as Array[Vector3], [0.015, 0.018, 0.023, 0.022] as Array[float], walnut, 8)
	kit.limb([Vector3(0, -0.02, 0.09), Vector3(0, -0.055, 0.22), Vector3(0, -0.085, 0.42)] as Array[Vector3], [0.021, 0.029, 0.045] as Array[float], walnut, 8, 1.35)
	kit.box(Vector3(0.008, 0.028, 0.10), Vector3(0.025, 0.018, 0.0), iron)
	kit.box(Vector3(0.009, 0.034, 0.012), Vector3(0.030, 0.036, 0.035), iron.lightened(0.1), Basis(Vector3.RIGHT, -0.4))
	kit.box(Vector3(0.006, 0.035, 0.008), Vector3(0, -0.045, 0.03), iron)
	kit.box(Vector3(0.006, 0.007, 0.09), Vector3(0, -0.062, 0.035), iron)
	# The front blade sits in the notch of the rear sight when it is held true.
	kit.box(Vector3(0.0035, 0.017, 0.012), Vector3(0, 0.064, -0.985), Color(0.72, 0.62, 0.36))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.009, 0.014, 0.008), Vector3(side * 0.0085, 0.065, -0.22), iron)
	kit.box(Vector3(0.026, 0.006, 0.008), Vector3(0, 0.0575, -0.22), iron)
	var sleeve := Color(0.75, 0.70, 0.60)
	kit.limb([Vector3(0.05, -0.27, 0.34), Vector3(0.035, -0.12, 0.17), Vector3(0.022, -0.05, 0.10)] as Array[Vector3], [0.055, 0.042, 0.034] as Array[float], sleeve, 9)
	kit.ball(Vector3(0.034, 0.038, 0.045), Vector3(0.012, -0.032, 0.075), People.SKIN)
	kit.limb([Vector3(-0.22, -0.30, 0.10), Vector3(-0.09, -0.12, -0.20), Vector3(-0.03, -0.04, -0.33)] as Array[Vector3], [0.055, 0.042, 0.032] as Array[float], sleeve, 9)
	kit.ball(Vector3(0.040, 0.030, 0.050), Vector3(-0.004, -0.006, -0.36), People.SKIN)
	var gun := kit.node()
	gun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(gun)
	_wide = player.camera.fov
	_body.position = HIP


func _exit_tree() -> void:
	if is_instance_valid(player):
		player.camera.fov = _wide
		player.aiming = 0.0


func ready_words() -> String:
	if loading > 0.0:
		return "Loading"
	return "Loaded.  %d shots left" % journey.powder_shots() if journey.powder_shots() > 0 else "Out of powder"


func _process(delta: float) -> void:
	_time += delta
	var up := Input.is_action_pressed("aim") and (loading <= 0.0 or loading > LOAD_SECONDS - 0.6)
	aim = move_toward(aim, 1.0 if up else 0.0, delta * 4.0)
	var eased := smoothstep(0.0, 1.0, aim)
	player.aiming = eased
	player.camera.fov = lerpf(_wide, ZOOM, eased)
	loading = maxf(loading - delta, 0.0)
	_kick = move_toward(_kick, 0.0, delta * 2.5)
	# Breath, tired legs and shivering all move the muzzle.
	var pace := Vector2(player.velocity.x, player.velocity.z).length()
	var shake := (0.0045 + 0.012 * pace / Player.WALK_SPEED) * (0.55 if player.crouching else 1.0)
	shake += 0.012 * clampf((0.5 - journey.heat) * 2.0, 0.0, 1.0)
	var sway := Vector2(sin(_time * 1.1) + 0.5 * sin(_time * 2.7), cos(_time * 0.9) + 0.4 * sin(_time * 3.3)) * shake
	var low := 0.5 * (1.0 - aim) if loading > 0.0 else 0.0
	_body.position = HIP.lerp(AIMED, eased) + Vector3(0, -0.16 * low, 0.10 * _kick)
	_body.rotation = Vector3(sway.y + 0.25 * _kick - 0.7 * low, sway.x + 0.05 * (1.0 - eased), 0.5 * low)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("shoot") and not get_tree().paused:
		get_viewport().set_input_as_handled()
		pull()


func pull() -> void:
	if loading > 0.0:
		return
	if journey.powder_shots() < 1:
		sounds.play("snap", 0.4)
		return
	journey.take_shot()
	loading = LOAD_SECONDS
	if Almanac.is_wet(sky) and _luck.randf() < (0.3 if sky == "downpour" else 0.12):
		loading = 3.0
		sounds.play("snap", 0.6)
		snapped.emit()
		return
	_kick = 1.0
	sounds.play("rifle")
	var out := -_body.global_basis.z
	if aim < 0.9:
		out = (out + Vector3(_luck.randf_range(-1, 1), _luck.randf_range(-1, 1), _luck.randf_range(-1, 1)) * 0.05).normalized()
	_puff()
	fired.emit(player.camera.global_position, out)


func _puff() -> void:
	var puff := SphereMesh.new()
	puff.radius = 0.14
	puff.height = 0.28
	puff.radial_segments = 8
	puff.rings = 4
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.88, 0.87, 0.84, 0.35)
	white.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	white.vertex_color_use_as_albedo = true
	puff.material = white
	var smoke := CPUParticles3D.new()
	smoke.mesh = puff
	smoke.amount = 22
	smoke.lifetime = 2.6
	smoke.one_shot = true
	smoke.explosiveness = 0.95
	smoke.direction = Vector3.FORWARD
	smoke.spread = 16.0
	smoke.gravity = Vector3(0.1, 0.25, 0.0)
	smoke.initial_velocity_min = 0.6
	smoke.initial_velocity_max = 3.0
	smoke.damping_min = 1.5
	smoke.damping_max = 2.5
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	smoke.color_ramp = fade
	smoke.top_level = true
	add_child(smoke)
	smoke.global_transform = _body.global_transform.translated_local(Vector3(0, 0.045, -1.05))
	smoke.emitting = true
	smoke.finished.connect(smoke.queue_free)
