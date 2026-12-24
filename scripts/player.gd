class_name Player
extends CharacterBody3D
## First-person walking. Every action works on a controller or on keyboard and mouse.

signal reached_edge
signal reached_deep_water

const WALK_SPEED := 2.6
const RUN_SPEED := 5.6
const GROUND_ACCEL := 14.0
const AIR_ACCEL := 3.0
const JUMP_SPEED := 4.4
const GRAVITY := 12.0
const EYE_HEIGHT := 1.62
const LOW_EYE_HEIGHT := 0.95
const CROUCH_SPEED := 1.25
const PITCH_LIMIT := deg_to_rad(85.0)
const WADING_DEPTH := 0.7
const STICK_LOOK_SPEED := Vector2(3.0, 2.1)
const MOUSE_LOOK_SPEED := 0.0022
## Above 1, small stick movements aim gently and full tilt still turns quickly.
const STICK_CURVE := 1.8

var yaw := 0.0
var pitch := 0.0
## The player cannot walk farther than this from the middle of the field.
var edge_radius := INF
## Used to keep the player out of deep water.
var land: Land
## Carried along by something else, such as a floating wagon.
var riding := false
var crouching := false
## From 0 to 1 while looking down the sights. Steadies everything you do.
var aiming := 0.0
## Below 1 while carrying something heavy.
var laden := 1.0

var _carried: Node3D
var _running := false
var _run_latched := false
var _bob_phase := 0.0
var _bob_amount := 0.0
var _eye := EYE_HEIGHT

@onready var camera: Camera3D = $Camera


func spawn(at: Vector3, facing: float) -> void:
	global_position = at
	velocity = Vector3.ZERO
	yaw = facing
	pitch = 0.0
	reset_physics_interpolation()
	_place_camera()


## Shows something held in both arms, or nothing. [param pace] is how fast you
## can walk with it.
func carry(what: Node3D, pace := 1.0) -> void:
	if _carried != null:
		_carried.queue_free()
	_carried = what
	laden = pace if what != null else 1.0
	if what != null:
		what.position = Vector3(0, -0.40, -0.62)
		camera.add_child(what)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var speed := MOUSE_LOOK_SPEED * Settings.look_sensitivity
		_turn(event.screen_relative.x * speed, event.screen_relative.y * speed)
	elif event.is_action_pressed("crouch") and not riding:
		crouching = not crouching


## How loud you are to an animal, from 0 when still to 1 at a run.
func noise() -> float:
	var pace := Vector2(velocity.x, velocity.z).length() / RUN_SPEED
	return clampf(pace * (0.6 if crouching else 1.0) + (0.0 if crouching else 0.12), 0.0, 1.0)


func _process(delta: float) -> void:
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if stick != Vector2.ZERO:
		stick = stick.normalized() * pow(stick.length(), STICK_CURVE)
		var turn := stick * STICK_LOOK_SPEED * Settings.look_sensitivity * delta
		_turn(turn.x, turn.y)
	_eye = lerpf(_eye, LOW_EYE_HEIGHT if crouching else EYE_HEIGHT, 1.0 - exp(-9.0 * delta))

	var ground_speed := Vector2(velocity.x, velocity.z).length()
	_bob_phase = fmod(_bob_phase + ground_speed * delta * 2.4, TAU * 2.0)
	var bob_target := 0.0
	if Settings.head_bob and is_on_floor():
		bob_target = clampf(ground_speed / RUN_SPEED, 0.0, 1.0)
	_bob_amount = lerpf(_bob_amount, bob_target, 1.0 - exp(-8.0 * delta))
	_place_camera()


func _physics_process(delta: float) -> void:
	if riding:
		return
	var stick := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	_update_running(stick)

	var target := Vector3(stick.x, 0.0, stick.y).rotated(Vector3.UP, yaw)
	target *= (CROUCH_SPEED if crouching else (RUN_SPEED if _running else WALK_SPEED)) * lerpf(1.0, 0.5, aiming) * laden
	var accel := GROUND_ACCEL if is_on_floor() else AIR_ACCEL
	var flat := Vector3(velocity.x, 0.0, velocity.z).lerp(target, 1.0 - exp(-accel * delta))
	flat = _stop_at_water(_stop_at_edge(flat))

	velocity.x = flat.x
	velocity.z = flat.z
	if is_on_floor():
		if Input.is_action_just_pressed("jump"):
			if not crouching:
				velocity.y = JUMP_SPEED
			crouching = false
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()


## On a controller, clicking the stick starts a run that lasts until you ease off.
## On a keyboard, running lasts as long as Shift is held.
func _update_running(stick: Vector2) -> void:
	var shift_held := Input.is_physical_key_pressed(KEY_SHIFT)
	if Input.is_action_just_pressed("run") and not shift_held:
		_run_latched = true
	var forward := stick.length() >= 0.5 and stick.y <= 0.3
	if not forward:
		_run_latched = false
	_running = forward and (shift_held or _run_latched)
	if _running and aiming < 0.1:
		crouching = false


func _stop_at_edge(flat: Vector3) -> Vector3:
	var out := Vector3(global_position.x, 0.0, global_position.z)
	if out.length() < edge_radius:
		return flat
	out = out.normalized()
	var outward := flat.dot(out)
	if outward <= 0.0:
		return flat
	if outward > 0.5:
		reached_edge.emit()
	return flat - out * outward


## Lets you wade in to the knee, and always lets you walk back out.
func _stop_at_water(flat: Vector3) -> Vector3:
	if land == null or flat.length_squared() < 0.01:
		return flat
	# On a bridge.
	if global_position.y > land.place.river_level + 0.9:
		return flat
	var next := global_position + flat.normalized() * 0.5
	var depth := land.water_depth(next.x, next.z)
	if depth < WADING_DEPTH or depth <= land.water_depth(global_position.x, global_position.z):
		return flat
	reached_deep_water.emit()
	return Vector3.ZERO


func _turn(right: float, down: float) -> void:
	right *= lerpf(1.0, 0.4, aiming)
	down *= lerpf(1.0, 0.4, aiming)
	yaw = wrapf(yaw - right, -PI, PI)
	var direction := -1.0 if Settings.invert_y else 1.0
	pitch = clampf(pitch - down * direction, -PITCH_LIMIT, PITCH_LIMIT)


## The camera turns every drawn frame and follows the smoothed body position, so
## looking around stays smooth on screens faster than the physics rate.
func _place_camera() -> void:
	var facing := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var bob := Vector3(cos(_bob_phase * 0.5) * 0.022, sin(_bob_phase) * 0.03, 0.0) * _bob_amount
	var feet := get_global_transform_interpolated().origin
	camera.global_transform = Transform3D(
		facing, feet + Vector3.UP * _eye + Basis(Vector3.UP, yaw) * bob
	)
