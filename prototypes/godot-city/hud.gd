extends CanvasLayer

signal order_pressed(id: String)
signal dispatch_pressed
signal expand_pressed
signal skip_pressed
signal language_changed

const GRAPH := preload("res://delivery.gd")
const LANGUAGE := preload("res://game_language.gd")
const STYLE := preload("res://hud_theme.gd")

var language := LANGUAGE.new()
var ui := STYLE.new()
var root: Control
var markers: Control
var marker_buttons: Dictionary = {}
var header: HBoxContainer
var title: Label
var stats: Label
var shift_label: Label
var tray: VBoxContainer
var panel: PanelContainer
var heading: Label
var district_progress: Label
var orders: GridContainer
var status: Label
var expansion_goal: Label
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

	_build_header()
	_build_tray()
	_layout()


func _build_header() -> void:
	header = HBoxContainer.new()
	root.add_child(header)
	header.add_theme_constant_override("separation", 8)
	var badge := ui.panel(STYLE.NAVY, Color("#17323a"), 15, 4)
	header.add_child(badge)
	var brand := HBoxContainer.new()
	brand.add_theme_constant_override("separation", 7)
	_pad(badge, brand, 11, 7)
	brand.add_child(_parcel_icon())
	title = ui.label("Last Parcel", 21, STYLE.CREAM, true)
	brand.add_child(title)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(spacer)

	var stats_plate := ui.panel(STYLE.CREAM, Color("#cebb91"), 13, 4)
	header.add_child(stats_plate)
	var counters := VBoxContainer.new()
	counters.add_theme_constant_override("separation", 0)
	_pad(stats_plate, counters, 10, 4)
	stats = ui.label("", 15, STYLE.INK, true)
	shift_label = ui.label("", 12, STYLE.MUTED)
	for counter in [stats, shift_label]:
		counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		counters.add_child(counter)

	var languages := ui.panel(STYLE.BONE, Color("#cebb91"), 13, 4)
	header.add_child(languages)
	var choices := HBoxContainer.new()
	choices.alignment = BoxContainer.ALIGNMENT_CENTER
	choices.add_theme_constant_override("separation", 4)
	_pad(languages, choices, 4, 4)
	var group := ButtonGroup.new()
	for code in ["en", "vi"]:
		var choice := ui.button(code.to_upper(), STYLE.CREAM, Color("#d7c69f"), STYLE.INK, 8)
		choice.toggle_mode = true
		choice.button_group = group
		choice.button_pressed = code == language.locale
		choice.tooltip_text = "English" if code == "en" else "Tiếng Việt"
		choice.custom_minimum_size = Vector2(40, 36)
		choice.add_theme_stylebox_override("pressed", ui.surface(STYLE.GOLD, Color("#c38537"), 8, 2, 6))
		choice.pressed.connect(func():
			if language.set_locale(code):
				language_changed.emit()
		)
		choices.add_child(choice)


func _build_tray() -> void:
	tray = VBoxContainer.new()
	root.add_child(tray)
	tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tray.add_theme_constant_override("separation", 0)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tray.add_child(spacer)
	panel = ui.panel(STYLE.NAVY, Color("#16343b"), 19, 5)
	tray.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	_pad(panel, content, 12, 10)

	var caption := HBoxContainer.new()
	content.add_child(caption)
	heading = ui.label("", 21, STYLE.CREAM, true)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.add_child(heading)
	var badge := ui.panel(Color("#355960"), Color("#23434b"), 8, 2)
	caption.add_child(badge)
	district_progress = ui.label("", 12, STYLE.CREAM, true)
	_pad(badge, district_progress, 9, 4)

	orders = GridContainer.new()
	orders.add_theme_constant_override("h_separation", 7)
	orders.add_theme_constant_override("v_separation", 6)
	content.add_child(orders)

	var footer_plate := ui.panel(STYLE.BONE, Color("#193740"), 12, 3)
	content.add_child(footer_plate)
	footer = BoxContainer.new()
	footer.add_theme_constant_override("separation", 7)
	_pad(footer_plate, footer, 8, 6)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	details.add_theme_constant_override("separation", 1)
	footer.add_child(details)
	status = ui.label("", 13, STYLE.INK)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_child(status)
	expansion_goal = ui.label("", 13, STYLE.JADE, true)
	expansion_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_child(expansion_goal)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 7)
	footer.add_child(actions)

	expand_button = ui.button("", STYLE.GOLD, Color("#b28137"))
	expand_button.pressed.connect(func(): expand_pressed.emit())
	expand_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(expand_button)
	dispatch_button = ui.button("", STYLE.JADE, Color("#164a43"), STYLE.CREAM)
	dispatch_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dispatch_button.pressed.connect(_dispatch_or_skip)
	actions.add_child(dispatch_button)
	tray.minimum_size_changed.connect(_layout, CONNECT_DEFERRED)


func update_board(game: GRAPH, selected: Array[String], plan: Array[Dictionary], notice: String) -> void:
	_clear(orders)
	_clear(markers)
	marker_buttons.clear()

	driving = not game.pending.is_empty()
	stats.text = language.message("COINS", [game.coins])
	shift_label.text = language.message("SHIFT", [game.shifts + 1])
	heading.text = language.message("OUT_FOR_DELIVERY" if driving else "PLAN_ROUTE")
	district_progress.text = language.message("DISTRICTS", [game.district_count, GRAPH.DISTRICTS.size()])
	var by_id: Dictionary = {}
	for stop: Dictionary in plan:
		by_id[stop.order.id] = stop
	for order: Dictionary in game.offers():
		var id: String = order.id
		_add_order(order, selected.find(id), by_id.get(id, {}))

	var has_next := game.district_count < GRAPH.DISTRICTS.size()
	expand_button.visible = has_next
	expansion_goal.visible = has_next
	expand_button.disabled = not game.can_expand()
	expand_button.tooltip_text = ""
	if has_next:
		var next: Dictionary = GRAPH.DISTRICTS[game.district_count]
		var district := language.message(next.name)
		var cost: int = next.cost
		expand_button.text = language.message("EXPAND", [cost])
		expansion_goal.text = language.message("EXPANSION_GOAL", [district, mini(game.coins, cost), cost])
		if game.coins < cost:
			expand_button.tooltip_text = language.message("NEED_COINS", [cost - game.coins, district])
	status.text = notice
	dispatch_button.text = language.message("SKIP" if driving else "DISPATCH")
	dispatch_button.disabled = selected.is_empty() and not driving
	_layout()


func _add_order(order: Dictionary, idx: int, stop: Dictionary) -> void:
	var id: String = order.id
	var address := language.message(order.name)
	var pin_text := str(idx + 1) if idx >= 0 else language.message(order.name + "_PIN")
	var detail := language.message("ORDER_DUE", [order.pay, order.deadline])
	var face := STYLE.CREAM
	var edge := Color("#cbba96")
	if idx >= 0:
		face = Color("#d8ead9") if stop.on_time else Color("#ffe0c5")
		edge = Color("#83a588") if stop.on_time else Color("#c7895e")
		detail = language.message("ORDER_ETA", [stop.arrival, stop.pay])

	var tile := ui.button("", face, edge)
	tile.custom_minimum_size.y = 51
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.tooltip_text = "%s\n%s" % [address, detail]
	tile.accessibility_name = address
	tile.disabled = driving
	tile.pressed.connect(func(): order_pressed.emit(id))
	orders.add_child(tile)
	var body := HBoxContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 6)
	tile.add_child(body)
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 6
	body.offset_right = -6
	body.offset_top = 4
	body.offset_bottom = -6

	var token := ui.panel(order.color, order.color.darkened(0.24), 8, 2)
	token.custom_minimum_size = Vector2(31, 30)
	token.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	body.add_child(token)
	var glyph := ui.label(pin_text, 12, STYLE.INK, true)
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	token.add_child(glyph)
	var copy := VBoxContainer.new()
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	copy.add_theme_constant_override("separation", 0)
	body.add_child(copy)
	var name_line := ui.label(address, 14, STYLE.INK, true)
	var detail_line := ui.label(detail, 12, STYLE.MUTED)
	for line in [name_line, detail_line]:
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		copy.add_child(line)

	var pin := ui.button(pin_text, order.color, order.color.darkened(0.28), STYLE.INK)
	pin.custom_minimum_size = Vector2(43, 35)
	pin.accessibility_name = address
	pin.tooltip_text = address
	pin.disabled = driving
	pin.pressed.connect(func(): order_pressed.emit(id))
	markers.add_child(pin)
	marker_buttons[id] = pin


func map_rect() -> Rect2:
	var width := root.size.x
	var margin := 12.0 if width < 650.0 else 24.0
	var top := header.position.y + header.size.y + 7.0
	var bottom := tray.position.y + panel.position.y
	return Rect2(Vector2(margin, top), Vector2(
		maxf(width - margin * 2.0, 1.0), maxf(bottom - top - 10.0, 1.0)))


func _layout() -> void:
	if not is_instance_valid(panel):
		return
	var width := root.size.x
	var narrow := width < 650.0
	var margin := 10.0 if narrow else 18.0
	title.add_theme_font_size_override("font_size", 17 if width < 360.0 else 21)
	header.position = Vector2(margin, margin)
	header.size = Vector2(width - margin * 2.0, header.get_combined_minimum_size().y)
	footer.vertical = narrow
	orders.columns = clampi(orders.get_child_count(), 1, 2 if narrow else (6 if width >= 1140 else 3))
	var panel_width := minf(width - margin * 2.0, 1120.0)
	tray.position = Vector2((width - panel_width) / 2.0, margin)
	tray.size = Vector2(panel_width, root.size.y - margin * 2.0)


func _dispatch_or_skip() -> void:
	if driving:
		skip_pressed.emit()
	else:
		dispatch_pressed.emit()


func _pad(parent: Container, child: Control, x: int, y: int) -> void:
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, x)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, y)
	parent.add_child(margin)
	margin.add_child(child)


func _parcel_icon() -> Control:
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(29, 32)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func():
		icon.draw_colored_polygon(PackedVector2Array([
			Vector2(1, 10), Vector2(14, 4), Vector2(28, 10), Vector2(14, 16),
		]), Color("#ffe09b"))
		icon.draw_colored_polygon(PackedVector2Array([
			Vector2(1, 10), Vector2(14, 16), Vector2(14, 29), Vector2(1, 22),
		]), STYLE.GOLD)
		icon.draw_colored_polygon(PackedVector2Array([
			Vector2(14, 16), Vector2(28, 10), Vector2(28, 22), Vector2(14, 29),
		]), Color("#d89439"))
		icon.draw_polyline(PackedVector2Array([
			Vector2(8, 7), Vector2(21, 13), Vector2(21, 19),
		]), STYLE.CREAM, 2.0, true)
	)
	return icon


func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
