extends Node
## Player preferences. Saved to disk so they survive closing the game.

const PATH := "user://settings.cfg"

var look_sensitivity := 1.0
var invert_y := false
var head_bob := true
var fullscreen := true
## How loud the game is, from 0 to 1.
var volume := 0.8


func _ready() -> void:
	# Menus must work on a controller alone, whatever the engine's defaults are.
	_ensure_button("ui_accept", JOY_BUTTON_A)
	_ensure_button("ui_cancel", JOY_BUTTON_B)
	_add_action("crouch", [_button(JOY_BUTTON_B), _key(KEY_C)])
	_add_action("lay_fire", [_button(JOY_BUTTON_DPAD_DOWN), _key(KEY_F)])
	_add_action("aim", [_trigger(JOY_AXIS_TRIGGER_LEFT), _mouse(MOUSE_BUTTON_RIGHT)])
	_add_action("shoot", [_trigger(JOY_AXIS_TRIGGER_RIGHT), _mouse(MOUSE_BUTTON_LEFT)])
	load_from_disk()
	apply_volume()
	# Pressing Play in the editor stays windowed, which is easier to work with.
	if not OS.has_feature("editor"):
		apply_fullscreen()


func load_from_disk() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return
	look_sensitivity = clampf(file.get_value("controls", "look_sensitivity", 1.0), 0.2, 3.0)
	invert_y = file.get_value("controls", "invert_y", false)
	head_bob = file.get_value("comfort", "head_bob", true)
	fullscreen = file.get_value("display", "fullscreen", true)
	volume = clampf(file.get_value("sound", "volume", 0.8), 0.0, 1.0)


func save_to_disk() -> void:
	var file := ConfigFile.new()
	file.set_value("controls", "look_sensitivity", look_sensitivity)
	file.set_value("controls", "invert_y", invert_y)
	file.set_value("comfort", "head_bob", head_bob)
	file.set_value("display", "fullscreen", fullscreen)
	file.set_value("sound", "volume", volume)
	file.save(PATH)


func apply_fullscreen() -> void:
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	)


func apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))


func _add_action(action: StringName, events: Array[InputEvent]) -> void:
	InputMap.add_action(action, 0.4)
	for event in events:
		event.device = -1
		InputMap.action_add_event(action, event)


func _button(which: JoyButton) -> InputEvent:
	var event := InputEventJoypadButton.new()
	event.button_index = which
	return event


func _trigger(which: JoyAxis) -> InputEvent:
	var event := InputEventJoypadMotion.new()
	event.axis = which
	event.axis_value = 1.0
	return event


func _key(which: Key) -> InputEvent:
	var event := InputEventKey.new()
	event.physical_keycode = which
	return event


func _mouse(which: MouseButton) -> InputEvent:
	var event := InputEventMouseButton.new()
	event.button_index = which
	return event


func _ensure_button(action: StringName, button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.device = -1
	event.button_index = button
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)
