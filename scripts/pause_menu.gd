class_name PauseMenu
extends CanvasLayer
## Pause and settings. Works with a controller alone.

signal opened
signal closed
## The player is leaving the game.
signal quitting

var _first: Button
## Another screen was already holding the game still when this one opened.
var _over_screen := false


func _ready() -> void:
	visible = false
	_build()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func open() -> void:
	if visible:
		return
	visible = true
	_over_screen = get_tree().paused
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	opened.emit()
	_first.grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	if not _over_screen:
		get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Settings.save_to_disk()
	closed.emit()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		open()


func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	if not connected:
		open()


func _build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.08, 0.06, 0.04, 0.62)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var list := VBoxContainer.new()
	list.custom_minimum_size.x = 460.0
	list.add_theme_constant_override("separation", 14)
	list.theme = Look.theme()
	center.add_child(list)

	var title := Label.new()
	title.text = "The Frontier Trail"
	title.add_theme_font_size_override("font_size", 42)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(title)

	_first = _button(list, "Back to the game", close)
	_slider(list, "Look speed", 0.2, 3.0, 0.1, Settings.look_sensitivity, func(value: float) -> void:
		Settings.look_sensitivity = value)
	_slider(list, "Sound", 0.0, 1.0, 0.05, Settings.volume, func(value: float) -> void:
		Settings.volume = value
		Settings.apply_volume())
	_toggle(list, "Look up and down reversed", Settings.invert_y, func(on: bool) -> void:
		Settings.invert_y = on)
	_toggle(list, "Head movement while walking", Settings.head_bob, func(on: bool) -> void:
		Settings.head_bob = on)
	_toggle(list, "Full screen", Settings.fullscreen, func(on: bool) -> void:
		Settings.fullscreen = on
		Settings.apply_fullscreen())
	var picture := _button(list, _graphics_words(), func() -> void: pass)
	picture.tooltip_text = "Handheld runs fastest. Best looks finest."
	picture.pressed.connect(func() -> void:
		Settings.graphics = (Settings.graphics + 1) % Settings.GRAPHICS_WORDS.size()
		Settings.apply_graphics()
		picture.text = _graphics_words())
	_button(list, "Save and quit", func() -> void:
		Settings.save_to_disk()
		quitting.emit()
		get_tree().quit())


func _graphics_words() -> String:
	return "Graphics: %s" % Settings.GRAPHICS_WORDS[Settings.graphics]


func _button(list: Control, text: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 52.0
	button.pressed.connect(pressed)
	list.add_child(button)
	return button


func _toggle(list: Control, text: String, value: bool, changed: Callable) -> void:
	var toggle := CheckButton.new()
	toggle.text = text
	toggle.button_pressed = value
	toggle.toggled.connect(changed)
	list.add_child(toggle)


func _slider(list: Control, words: String, least: float, most: float, step: float, value: float, changed: Callable) -> void:
	var label := Label.new()
	label.text = words
	list.add_child(label)
	var slider := HSlider.new()
	slider.min_value = least
	slider.max_value = most
	slider.step = step
	slider.value = value
	slider.custom_minimum_size.y = 32.0
	slider.value_changed.connect(changed)
	list.add_child(slider)
