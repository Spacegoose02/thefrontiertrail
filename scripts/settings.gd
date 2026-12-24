extends Node
## Player preferences. Saved to disk so they survive closing the game.

## Sent when the player picks another level of graphics.
signal graphics_changed

enum { LOW, MEDIUM, HIGH }

const PATH := "user://settings.cfg"
const GRAPHICS_WORDS: Array[String] = ["Handheld", "Balanced", "Best"]
## How sharp the picture is before it is stretched to the screen.
const SHARPNESS: Array[float] = [0.77, 1.0, 1.0]

var look_sensitivity := 1.0
var invert_y := false
var head_bob := true
var fullscreen := true
var graphics := MEDIUM
## How loud the game is, from 0 to 1.
var volume := 0.8


func _ready() -> void:
	# Menus must work on a controller alone, whatever the engine's defaults are.
	_ensure_button("ui_accept", JOY_BUTTON_A)
	_ensure_button("ui_cancel", JOY_BUTTON_B)
	graphics = _best_guess()
	_add_action("crouch", [_button(JOY_BUTTON_B), _key(KEY_C)])
	_add_action("lay_fire", [_button(JOY_BUTTON_DPAD_DOWN), _key(KEY_F)])
	_add_action("aim", [_trigger(JOY_AXIS_TRIGGER_LEFT), _mouse(MOUSE_BUTTON_RIGHT)])
	_add_action("shoot", [_trigger(JOY_AXIS_TRIGGER_RIGHT), _mouse(MOUSE_BUTTON_LEFT)])
	_add_action("fish", [_button(JOY_BUTTON_DPAD_UP), _key(KEY_R)])
	_add_action("bait", [_button(JOY_BUTTON_DPAD_RIGHT), _key(KEY_Q)])
	load_from_disk()
	apply_graphics()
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
	graphics = clampi(file.get_value("display", "graphics", graphics), LOW, HIGH)
	volume = clampf(file.get_value("sound", "volume", 0.8), 0.0, 1.0)


func save_to_disk() -> void:
	var file := ConfigFile.new()
	file.set_value("controls", "look_sensitivity", look_sensitivity)
	file.set_value("controls", "invert_y", invert_y)
	file.set_value("comfort", "head_bob", head_bob)
	file.set_value("display", "fullscreen", fullscreen)
	file.set_value("display", "graphics", graphics)
	file.set_value("sound", "volume", volume)
	file.save(PATH)


func apply_fullscreen() -> void:
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	)


## A handheld starts light, a graphics card starts at its best, and anything else
## in between.
func _best_guess() -> int:
	if OS.get_environment("SteamDeck") == "1":
		return LOW
	match RenderingServer.get_video_adapter_type():
		RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
			return HIGH
		RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
			return LOW
	return MEDIUM


func apply_graphics() -> void:
	var view := get_viewport()
	view.msaa_3d = Viewport.MSAA_4X if graphics == HIGH else Viewport.MSAA_2X
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if graphics == LOW else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = SHARPNESS[graphics]
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096][graphics], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([
		RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
	][graphics])
	RenderingServer.environment_set_ssao_quality(
		RenderingServer.ENV_SSAO_QUALITY_MEDIUM if graphics == HIGH else RenderingServer.ENV_SSAO_QUALITY_LOW,
		true, 0.5, 2, 50, 300
	)
	graphics_changed.emit()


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
