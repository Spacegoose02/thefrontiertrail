extends Node
## Player preferences. Saved to disk so they survive closing the game.

const PATH := "user://settings.cfg"

var look_sensitivity := 1.0
var invert_y := false
var head_bob := true
var fullscreen := true


func _ready() -> void:
	# Menus must work on a controller alone, whatever the engine's defaults are.
	_ensure_button("ui_accept", JOY_BUTTON_A)
	_ensure_button("ui_cancel", JOY_BUTTON_B)
	load_from_disk()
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


func save_to_disk() -> void:
	var file := ConfigFile.new()
	file.set_value("controls", "look_sensitivity", look_sensitivity)
	file.set_value("controls", "invert_y", invert_y)
	file.set_value("comfort", "head_bob", head_bob)
	file.set_value("display", "fullscreen", fullscreen)
	file.save(PATH)


func apply_fullscreen() -> void:
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	)


func _ensure_button(action: StringName, button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.device = -1
	event.button_index = button
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)
