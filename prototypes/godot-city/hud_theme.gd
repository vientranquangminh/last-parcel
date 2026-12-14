extends RefCounted

const INK := Color("#233e46")
const MUTED := Color("#4f696c")
const BONE := Color("#fff6df")
const CREAM := Color("#fffcf0")
const JADE := Color("#27675c")
const NAVY := Color("#28464d")
const GOLD := Color("#f4bd58")
const FOCUS := Color("#216a89")
const REGULAR := preload("res://fonts/Nunito-SemiBold.ttf")
const BOLD := preload("res://fonts/Nunito-ExtraBold.ttf")


func label(value: String, font_size: int, color: Color, strong := false) -> Label:
	var node := Label.new()
	node.text = value
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_font_override("font", BOLD if strong else REGULAR)
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	return node


func panel(fill: Color, edge: Color, radius: int, depth: int = 0) -> PanelContainer:
	var node := PanelContainer.new()
	node.add_theme_stylebox_override("panel", surface(fill, edge, radius, depth))
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


func button(value: String, fill: Color, edge: Color, ink: Color = INK, radius: int = 10) -> Button:
	var node := Button.new()
	node.text = value
	node.custom_minimum_size.y = 42
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.add_theme_font_override("font", BOLD)
	node.add_theme_font_size_override("font_size", 14)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		node.add_theme_color_override(state, ink)
	node.add_theme_color_override("font_disabled_color", MUTED)
	node.add_theme_stylebox_override("normal", surface(fill, edge, radius, 3, 9))
	node.add_theme_stylebox_override("hover", surface(fill.lightened(0.09), edge, radius, 3, 9))
	node.add_theme_stylebox_override("pressed", surface(fill.darkened(0.12), edge, radius, 1, 9))
	node.add_theme_stylebox_override("disabled", surface(fill.lerp(BONE, 0.72), edge.lerp(BONE, 0.72), radius, 0, 9))
	var focus := surface(Color.TRANSPARENT, FOCUS, radius)
	focus.set_border_width_all(2)
	node.add_theme_stylebox_override("focus", focus)
	return node


func surface(fill: Color, edge: Color, radius: int, depth: int = 0, pad: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.border_color = edge
	style.set_border_width_all(1)
	style.border_width_bottom = maxi(depth, 1)
	style.content_margin_left = pad
	style.content_margin_right = pad
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	if depth >= 4:
		style.shadow_size = 6
		style.shadow_color = Color(0.08, 0.28, 0.27, 0.17)
		style.shadow_offset = Vector2(0, 4)
	return style
