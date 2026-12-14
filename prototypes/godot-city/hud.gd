extends CanvasLayer

signal order_pressed(id: String)
signal dispatch_pressed
signal expand_pressed
signal skip_pressed

const INK := Color("#24474d")
const MUTED := Color("#4e7069")
const PAPER := Color("#fff8e6")
const TEAL := Color("#176456")
const GRAPH := preload("res://delivery.gd")

var root: Control
var markers: Control
var marker_buttons: Dictionary = {}
var header: HBoxContainer
var stats: Label
var tray: VBoxContainer
var panel: PanelContainer
var heading: Label
var orders: GridContainer
var status: Label
var expand_button: Button
var dispatch_button: Button
var footer: BoxContainer
var driving := false


func _ready() -> void:
	root = Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.resized.connect(_layout)

	markers = Control.new()
	root.add_child(markers)
	markers.mouse_filter = Control.MOUSE_FILTER_IGNORE

	header = HBoxContainer.new()
	root.add_child(header)
	header.add_theme_constant_override("separation", 14)
	var title_box := _panel(PAPER, 16)
	header.add_child(title_box)
	var title := _content(title_box, 13, 8)
	var name_line := _label("LAST PARCEL", 12, TEAL)
	title.add_child(name_line)
	title.add_child(_label("Thành phố giao hàng", 20, INK))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(spacer)
	var stats_box := _panel(Color("#285b54"), 16)
	header.add_child(stats_box)
	var stats_content := _content(stats_box, 13, 10)
	stats = _label("", 16, PAPER)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_content.add_child(stats)

	tray = VBoxContainer.new()
	root.add_child(tray)
	tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tray.add_theme_constant_override("separation", 0)
	var tray_spacer := Control.new()
	tray_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tray_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tray.add_child(tray_spacer)
	panel = _panel(PAPER, 22)
	tray.add_child(panel)
	var content := _content(panel, 16, 12)
	content.add_theme_constant_override("separation", 8)
	heading = _label("Lập tuyến giao", 21, INK)
	content.add_child(heading)

	orders = GridContainer.new()
	orders.add_theme_constant_override("h_separation", 8)
	orders.add_theme_constant_override("v_separation", 6)
	content.add_child(orders)

	footer = BoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	content.add_child(footer)
	status = _label("", 14, MUTED)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(status)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	footer.add_child(actions)

	expand_button = _button("", Color("#e5a845"), INK, 14)
	expand_button.pressed.connect(func(): expand_pressed.emit())
	expand_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(expand_button)
	dispatch_button = _button("Xuất phát", TEAL, PAPER, 15)
	dispatch_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dispatch_button.pressed.connect(_dispatch_or_skip)
	actions.add_child(dispatch_button)

	tray.minimum_size_changed.connect(_layout, CONNECT_DEFERRED)
	_layout()


func update_board(game: RefCounted, selected: Array[String], plan: Array[Dictionary], notice: String) -> void:
	for child in orders.get_children():
		orders.remove_child(child)
		child.queue_free()
	for child in markers.get_children():
		markers.remove_child(child)
		child.queue_free()
	marker_buttons.clear()

	driving = not game.pending.is_empty()
	stats.text = "%s xu\nCa %02d" % [game.coins, game.shifts + 1]
	heading.text = "Xe đang giao hàng" if driving else "Lập tuyến giao"
	var by_id: Dictionary = {}
	for stop: Dictionary in plan:
		by_id[stop.order.id] = stop
	for order: Dictionary in game.offers():
		var id: String = order.id
		var idx := selected.find(id)
		var detail := "%d xu  ·  Hạn %d phút" % [order.pay, order.deadline]
		var bg := Color("#ececda")
		if idx >= 0:
			var stop: Dictionary = by_id[id]
			bg = Color("#d3e8cf") if stop.on_time else Color("#f4d8c4")
			detail = "Phút %d  ·  %d xu" % [stop.arrival, stop.pay]
		var label: String = order.name if idx < 0 else "%d. %s" % [idx + 1, order.name]
		var tile := _button("%s\n%s" % [label, detail], bg, INK, 14)
		tile.custom_minimum_size.y = 54
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.disabled = driving
		tile.pressed.connect(func(): order_pressed.emit(id))
		orders.add_child(tile)

		var pin := _button("%d" % (idx + 1) if idx >= 0 else _pin_name(id), order.color, INK, 14)
		pin.custom_minimum_size = Vector2(46, 33)
		pin.tooltip_text = order.name
		pin.disabled = driving
		pin.pressed.connect(func(): order_pressed.emit(id))
		markers.add_child(pin)
		marker_buttons[id] = pin

	expand_button.visible = game.district_count < GRAPH.DISTRICTS.size()
	expand_button.disabled = not game.can_expand()
	if expand_button.visible:
		var next: Dictionary = GRAPH.DISTRICTS[game.district_count]
		expand_button.text = "Mở khu · %d xu" % next.cost
		var goal := "%s · %d/%d xu" % [next.name, mini(game.coins, next.cost), next.cost]
		if notice.is_empty():
			status.text = goal
		else:
			status.text = "%s\n%s" % [notice, goal]
	else:
		status.text = notice if not notice.is_empty() else "Đã mở đủ 3 khu · %d đơn đã giao" % game.delivered
	dispatch_button.text = "Đến kết quả" if driving else "Xuất phát"
	dispatch_button.disabled = selected.is_empty() and not driving
	_layout()


func map_rect() -> Rect2:
	var width := root.size.x
	var margin := 12.0 if width < 650.0 else 24.0
	var top := header.position.y + header.size.y + 4.0
	var bottom := tray.position.y + panel.position.y
	return Rect2(Vector2(margin, top), Vector2(
		maxf(width - margin * 2.0, 1.0), maxf(bottom - top - 6.0, 1.0)))


func _layout() -> void:
	if not is_instance_valid(panel):
		return
	var width := root.size.x
	var narrow := width < 650.0
	var margin := 10.0 if narrow else 20.0
	header.position = Vector2(margin, margin)
	header.size = Vector2(width - margin * 2.0, header.get_combined_minimum_size().y)
	footer.vertical = narrow
	orders.columns = clampi(orders.get_child_count(), 1, 2 if narrow else (6 if width >= 1080 else 3))
	var panel_width := minf(width - margin * 2.0, 1100.0)
	tray.position = Vector2((width - panel_width) / 2.0, margin)
	tray.size = Vector2(panel_width, root.size.y - margin * 2.0)


func _dispatch_or_skip() -> void:
	if driving:
		skip_pressed.emit()
	else:
		dispatch_pressed.emit()


func _pin_name(id: String) -> String:
	match id:
		"home": return "NH"
		"bakery": return "TB"
		"market": return "CS"
		"cafe": return "CF"
		"workshop": return "XR"
		_: return "KV"


func _panel(color: Color, radius: int) -> PanelContainer:
	var node := PanelContainer.new()
	node.add_theme_stylebox_override("panel", _style(color, radius, true))
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


func _content(parent: Container, x: int, y: int) -> VBoxContainer:
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, x)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, y)
	parent.add_child(margin)
	var inner := VBoxContainer.new()
	margin.add_child(inner)
	return inner


func _label(value: String, font_size: int, color: Color) -> Label:
	var node := Label.new()
	node.text = value
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	return node


func _button(value: String, color: Color, text_color: Color, font_size: int) -> Button:
	var node := Button.new()
	node.text = value
	node.custom_minimum_size.y = 40
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.add_theme_font_size_override("font_size", font_size)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, text_color)
	node.add_theme_color_override("font_disabled_color", Color("#596c64"))
	node.add_theme_stylebox_override("normal", _style(color, 10))
	node.add_theme_stylebox_override("hover", _style(color.lightened(0.13), 10))
	node.add_theme_stylebox_override("pressed", _style(color.darkened(0.12), 10))
	node.add_theme_stylebox_override("disabled", _style(Color("#e4e5d7"), 10))
	var focus := _style(Color.TRANSPARENT, 10)
	focus.border_color = Color("#247f6b")
	focus.set_border_width_all(2)
	node.add_theme_stylebox_override("focus", focus)
	return node


func _style(color: Color, radius: int, shadow: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	if shadow:
		style.shadow_size = 4
		style.shadow_color = Color(0.10, 0.25, 0.22, 0.13)
		style.shadow_offset = Vector2(0, 3)
		style.content_margin_left = 0
		style.content_margin_right = 0
	return style
