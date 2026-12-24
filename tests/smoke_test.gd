extends Node
## Plays the game with a pretend controller and checks that it responds.
## Run: godot --headless --path . res://tests/smoke_test.tscn

var _failures := 0


func _ready() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	var player: Player = main.get_node("Player")
	var menu: PauseMenu = main.get_node("PauseMenu")
	# This scene keeps running while paused, so the game under it must not inherit that.
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	menu.close()
	await _wait(1.0)

	_check(player.is_on_floor(), "player stands on the ground")
	_check(absf(player.position.y - _ground(main, player)) < 0.3, "feet are at ground height")

	var start := player.position
	_stick(JOY_AXIS_LEFT_Y, -1.0)
	await _wait(1.5)
	var walked := _flat_distance(start, player.position)
	_check(walked > 2.5 and walked < 4.5, "left stick walks (%.1f m)" % walked)
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, player.yaw)
	_check((player.position - start).normalized().dot(ahead) > 0.9, "forward is where you look")

	start = player.position
	_button(JOY_BUTTON_LEFT_STICK, true)
	await _wait(0.1)
	_button(JOY_BUTTON_LEFT_STICK, false)
	await _wait(1.4)
	var ran := _flat_distance(start, player.position)
	_check(ran > walked * 1.5, "clicking the left stick runs (%.1f m)" % ran)
	_stick(JOY_AXIS_LEFT_Y, 0.0)
	await _wait(0.8)
	_check(player.velocity.length() < 0.2, "letting go stops")

	var yaw := player.yaw
	_stick(JOY_AXIS_RIGHT_X, 1.0)
	await _wait(0.4)
	_stick(JOY_AXIS_RIGHT_X, 0.0)
	_check(wrapf(player.yaw - yaw, -PI, PI) < -0.5, "right stick turns right")
	_stick(JOY_AXIS_RIGHT_Y, -1.0)
	await _wait(0.3)
	_stick(JOY_AXIS_RIGHT_Y, 0.0)
	_check(player.pitch > 0.2, "right stick looks up")

	var ground := player.position.y
	_button(JOY_BUTTON_A, true)
	await _wait(0.3)
	_button(JOY_BUTTON_A, false)
	_check(player.position.y > ground + 0.4, "A jumps")
	await _wait(1.0)
	_check(player.is_on_floor(), "player lands again")

	_button(JOY_BUTTON_START, true)
	await _wait(0.1)
	_button(JOY_BUTTON_START, false)
	_check(menu.visible and get_tree().paused, "Menu pauses")
	var first := get_viewport().gui_get_focus_owner()
	_button(JOY_BUTTON_DPAD_DOWN, true)
	await _wait(0.1)
	_button(JOY_BUTTON_DPAD_DOWN, false)
	var second := get_viewport().gui_get_focus_owner()
	_check(first != null and second != null and first != second, "D-pad moves through the menu")
	_button(JOY_BUTTON_DPAD_UP, true)
	await _wait(0.1)
	_button(JOY_BUTTON_DPAD_UP, false)
	_button(JOY_BUTTON_A, true)
	await _wait(0.1)
	_button(JOY_BUTTON_A, false)
	await _wait(0.1)
	_check(not menu.visible and not get_tree().paused, "A on Keep walking resumes")

	# Walk straight out from the middle until the woods stop you.
	for direction in 4:
		var facing := direction * PI / 2.0
		var out := Vector3.FORWARD.rotated(Vector3.UP, facing) * (World.WALK_RADIUS - 1.0)
		player.spawn(main.world.land.on_ground(out.x, out.z) + Vector3.UP * 0.3, facing)
		_stick(JOY_AXIS_LEFT_Y, -1.0)
		await _wait(1.5)
		_stick(JOY_AXIS_LEFT_Y, 0.0)
		var away := Vector2(player.position.x, player.position.z).length()
		var above := player.position.y - _ground(main, player)
		_check(away < World.WALK_RADIUS + 0.5 and above > -0.3, "edge %d holds (%.1f m)" % [direction, away])

	var same := Land.new(1849)
	var other := Land.new(1850)
	_check(same.height(40.0, 90.0) == main.world.land.height(40.0, 90.0), "same seed, same land")
	_check(other.height(40.0, 90.0) != same.height(40.0, 90.0), "new seed, new land")

	print("SMOKE TEST: ", "all passed" if _failures == 0 else "%d failed" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(ok: bool, what: String) -> void:
	print("  ok    " if ok else "  FAIL  ", what)
	if not ok:
		_failures += 1


func _ground(main: Node3D, player: Player) -> float:
	return main.world.land.height(player.position.x, player.position.z)


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _stick(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)


func _button(button: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)
