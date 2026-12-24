class_name Hud
extends CanvasLayer
## Control hints, short messages and an optional frame rate counter.
## Text stays well above Valve's minimum size for the Steam Deck screen.

const PAD_HINT := "Left stick  Walk        Right stick  Look        Click left stick  Run        X  Use        Y  Journal        Menu  Pause"
const KEY_HINT := "WASD  Walk        Mouse  Look        Shift  Run        E  Use        Tab  Journal        Esc  Pause"
const PAD_HUNT := "Left trigger  Aim        Right trigger  Fire        B  Crouch        D-pad down  Lay a fire        X  Use"
const KEY_HUNT := "Right mouse  Aim        Left mouse  Fire        C  Crouch        F  Lay a fire        E  Use"
const PAD_RIDE := "Left stick  Ride        Click left stick  Run        A  Jump        B  Get down        X  Use        Y  Journal"
const KEY_RIDE := "WASD  Ride        Shift  Run        Space  Jump        C  Get down        E  Use        Tab  Journal"
const HINT_SECONDS := 14.0
## What each action is called on a controller and on a keyboard.
const BUTTONS := {"lay_fire": ["D-pad down", "F"], "crouch": ["B", "C"], "interact": ["X", "E"]}

var _hint := Label.new()
var _message := Label.new()
var _fps := Label.new()
var _prompt := Label.new()
var _status := Label.new()
var _cold := Label.new()
var _rifle := Label.new()
## White that closes in from the edges as you freeze.
var _frost := TextureRect.new()
var _hunting := false
var _riding := false
var _pad := false
var _prompt_words := ""
var _hint_left := HINT_SECONDS
var _message_left := 0.0


func _ready() -> void:
	_add_frost()
	_style(_hint, 20, Control.PRESET_BOTTOM_WIDE, -64.0)
	_style(_message, 26, Control.PRESET_BOTTOM_WIDE, -140.0)
	_style(_fps, 20, Control.PRESET_TOP_WIDE, 16.0)
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_fps.offset_left = 20.0
	_fps.visible = false
	_style(_prompt, 26, Control.PRESET_BOTTOM_WIDE, -200.0)
	_style(_status, 22, Control.PRESET_TOP_WIDE, 18.0)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status.offset_right = -24.0
	_style(_cold, 24, Control.PRESET_BOTTOM_LEFT, -112.0)
	_cold.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_cold.offset_left = 28.0
	_cold.add_theme_color_override("font_color", Color(0.80, 0.90, 1.0))
	_style(_rifle, 24, Control.PRESET_BOTTOM_WIDE, -112.0)
	_rifle.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rifle.offset_right = -28.0
	_status.offset_bottom = 150.0
	# Long messages grow upward, clear of the prompt.
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_message.offset_left = 180.0
	_message.offset_right = -180.0
	_message.offset_top = -340.0
	_message.offset_bottom = -215.0
	_message.modulate.a = 0.0
	_use_pad(not Input.get_connected_joypads().is_empty())


func _add_frost() -> void:
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(0.86, 0.93, 1.0, 0.85))
	fade.set_offset(0, 0.55)
	var ring := GradientTexture2D.new()
	ring.gradient = fade
	ring.fill = GradientTexture2D.FILL_RADIAL
	ring.fill_from = Vector2(0.5, 0.5)
	ring.fill_to = Vector2(1.0, 0.95)
	_frost.texture = ring
	_frost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_frost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frost.modulate.a = 0.0
	_frost.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_frost)


## The button for something, on whatever the player is holding.
func button(action: String) -> String:
	return BUTTONS[action][0 if _pad else 1]


## How cold and wet you are, in words, and how far you have frozen, from 0 to 1.
func show_cold(words: String, frozen: float) -> void:
	_cold.text = words
	_frost.modulate.a = frozen


## The state of the rifle, while hunting. Empty puts it away.
func show_rifle(words: String) -> void:
	_rifle.text = words
	if _hunting != (words != ""):
		_hunting = words != ""
		_hint_left = HINT_SECONDS
		_use_pad(_pad)


## Changes the hints to the ones for riding, or back.
func show_riding(up: bool) -> void:
	if _riding != up:
		_riding = up
		_hint_left = HINT_SECONDS
		_use_pad(_pad)


func show_message(words: String, seconds := 2.5) -> void:
	_message.text = words
	_message_left = seconds


## What the "use" button would do right now. Empty hides it.
func show_prompt(words: String) -> void:
	_prompt_words = words
	_prompt.text = "" if words == "" else "%s   %s" % ["X" if _pad else "E", words]


## The lines in the top right corner: date, money and what to do next.
func show_status(words: String) -> void:
	_status.text = words


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fps"):
		_fps.visible = not _fps.visible
	if event is InputEventJoypadButton:
		_use_pad(true)
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.4:
		_use_pad(true)
	elif event is InputEventKey or event is InputEventMouseButton:
		_use_pad(false)


func _process(delta: float) -> void:
	_hint_left -= delta
	_hint.modulate.a = clampf(_hint_left, 0.0, 1.0)
	_message_left -= delta
	_message.modulate.a = clampf(_message_left, 0.0, 1.0)
	if _fps.visible:
		_fps.text = "%d frames a second" % Engine.get_frames_per_second()


func _use_pad(pad: bool) -> void:
	_pad = pad
	_hint.text = PAD_HINT if pad else KEY_HINT
	if _riding:
		_hint.text = PAD_RIDE if pad else KEY_RIDE
	elif _hunting:
		_hint.text = PAD_HUNT if pad else KEY_HUNT
	show_prompt(_prompt_words)


func _style(label: Label, size: int, preset: Control.LayoutPreset, top: float) -> void:
	add_child(label)
	label.set_anchors_and_offsets_preset(preset)
	label.offset_top = top
	label.offset_bottom = top + size * 1.6
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color(1.0, 0.97, 0.90))
	label.add_theme_color_override("font_outline_color", Color(0.10, 0.07, 0.04, 0.85))
	label.add_theme_constant_override("outline_size", 7)
