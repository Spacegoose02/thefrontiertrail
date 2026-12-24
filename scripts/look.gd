class_name Look
extends RefCounted
## Shared colors and text sizes for every menu.

const INK := Color(0.97, 0.92, 0.82)
const FAINT := Color(0.79, 0.72, 0.60)
const GOLD := Color(0.93, 0.74, 0.38)


static func theme() -> Theme:
	var look := Theme.new()
	look.default_font_size = 24
	look.set_color("font_color", "Label", INK)
	for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		look.set_color(state, "Button", INK)
	look.set_stylebox("normal", "Button", _box(Color(0.24, 0.17, 0.11, 0.95), Color(0.40, 0.29, 0.18)))
	look.set_stylebox("hover", "Button", _box(Color(0.31, 0.22, 0.14), Color(0.52, 0.38, 0.23)))
	look.set_stylebox("pressed", "Button", _box(Color(0.42, 0.29, 0.16), GOLD))
	look.set_stylebox("disabled", "Button", _box(Color(0.18, 0.14, 0.10, 0.8), Color(0.25, 0.19, 0.13)))
	var focus := _box(Color(0, 0, 0, 0), GOLD)
	focus.set_border_width_all(3)
	look.set_stylebox("focus", "Button", focus)
	return look


static func panel() -> StyleBoxFlat:
	var box := _box(Color(0.12, 0.085, 0.055, 0.93), Color(0.45, 0.33, 0.20))
	box.set_content_margin_all(30.0)
	return box


static func _box(fill: Color, edge: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(5)
	box.content_margin_left = 16.0
	box.content_margin_right = 16.0
	box.content_margin_top = 7.0
	box.content_margin_bottom = 7.0
	return box
