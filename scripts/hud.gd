class_name Hud
extends CanvasLayer
## Control hints, short messages and an optional frame rate counter.
## Text stays well above Valve's minimum size for the Steam Deck screen.

const PAD_HINT := "Left stick  Walk        Right stick  Look        Click left stick  Run        A  Jump        Menu  Pause"
const KEY_HINT := "WASD  Walk        Mouse  Look        Shift  Run        Space  Jump        Esc  Pause"
const HINT_SECONDS := 14.0

var _hint := Label.new()
var _message := Label.new()
var _fps := Label.new()
var _hint_left := HINT_SECONDS
var _message_left := 0.0


func _ready() -> void:
	_style(_hint, 20, Control.PRESET_BOTTOM_WIDE, -64.0)
	_style(_message, 26, Control.PRESET_BOTTOM_WIDE, -140.0)
	_style(_fps, 20, Control.PRESET_TOP_WIDE, 16.0)
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_fps.offset_left = 20.0
	_fps.visible = false
	_message.modulate.a = 0.0
	_use_pad(not Input.get_connected_joypads().is_empty())


func show_edge_message() -> void:
	_message.text = "The woods are too thick to go on."
	_message_left = 2.5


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
	_hint.text = PAD_HINT if pad else KEY_HINT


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
