extends Node3D
## A renderer for the campaign snapshot. The Flutter planner owns the game state.

const ART := preload("res://city_art.gd")
const STYLE := preload("res://hud_theme.gd")
const REACTION := preload("res://reaction_bubble.gd")
const NAME_REACH := 2.4
const NAME_SECONDS := 2.5
const CAMERA_OFFSET := Vector3(20.5, 42.0, 31.0)
const PORTRAIT_OFFSET := Vector3(41.0, 44.0, 19.0)
const TRIAL_OFFSET := Vector3(0.0, 25.0, 28.0)
const WATER := Color("#b4dcd1")
const HELPER := Color("#5fc7c0")
const GREENWAY_RAMP := 0.29
const GREENWAY_HEIGHT := 0.95
const TRAIL_FADE_SPAN := 0.18
const MAX_ZOOM := 4.0
const STEP_ZOOM := 1.4
const STEP_TURN := PI / 4.0
const DRAG_SLOP := 12.0
const ROUTE_REVEAL_SECONDS := 0.62
const POSITIONS := {
	"depot": Vector2(-6, 5), "south": Vector2(-1.5, 5), "lane": Vector2(3, 5),
	"market": Vector2(7.5, 5), "flower": Vector2(4.6, 8), "center": Vector2(3, 0.25),
	"bakery": Vector2(3, -4.8), "park": Vector2(-3, -4.8),
	"west": Vector2(-10.5, 5), "square": Vector2(-10.5, 0),
	"north": Vector2(12.8, -4.8), "east": Vector2(12.8, 0.25),
}
const GRASS := [Color("#75ad70"), Color("#68b9a3"), Color("#8fa8ce"), Color("#d8c58a")]
const ISLANDS := [
	{"center": Vector3(0.7, 0.12, 1.25), "size": Vector2(16.9, 16.6), "grass": Color("#75ad70"),
		"lots": [Vector2(-5.8, -4.6), Vector2(-0.1, -2.3), Vector2(6.5, -2.2), Vector2(6.6, 2.65),
			Vector2(-5.5, 1.55), Vector2(0.4, 2.7), Vector2(-2.8, 7.6), Vector2(6.9, 7.4)]},
	{"center": Vector3(-12.1, 0.12, 2.5), "size": Vector2(6.3, 10.3), "grass": Color("#68b9a3"),
		"lots": [Vector2(-13.3, -0.1), Vector2(-13.4, 3.15), Vector2(-13.3, 6.0)]},
	{"center": Vector3(14.6, 0.12, -2), "size": Vector2(7.0, 10.3), "grass": Color("#8fa8ce"),
		"lots": [Vector2(15.8, -5), Vector2(15.8, -1.8), Vector2(15.9, 1.1)]},
]

var art := ART.new()
var ui := STYLE.new()
var land := Node3D.new()
var route := Node3D.new()
var route_key := ""
var route_motion_key := ""
var route_reveal := 1.0
var route_marks: Array[Dictionary] = []
var trail_head: Array[Dictionary] = []
var camera := Camera3D.new()
var marker_layer := CanvasLayer.new()
var bubble_layer := CanvasLayer.new()
var markers: Array[Dictionary] = []
var cargo_pulse := 0.0
var gate_layer := Node3D.new()
var gate_arm: Node3D
var gate_motion: Tween
var gate_key := ""
var gate_closed := false
var trial_run := -1
var trial_delivered := {}
var trial_rough_event := 0
var islands: Array = ISLANDS
var positions: Dictionary = POSITIONS
var landmark_spots: Array[Dictionary] = []
var reactions: Array[Dictionary] = []
var reacted := {}
var last_time := -1.0
var name_chip: Control
var name_age := 0.0
var bounds: Array[Vector3] = []
var vehicle: Node3D
var helper_vehicle: Node3D
var environment := Environment.new()
var sun := DirectionalLight3D.new()
var rain: CPUParticles3D
var atmosphere := ""
var helper_key := ""
var state: Dictionary = {}
var layout_key := ""
var map_shape := ""
var focus := -1
var vehicle_key := ""
var viewport_size := Vector2.ZERO
var camera_offset := CAMERA_OFFSET
var view_zoom := 1.0
var view_yaw := 0.0
var view_pan := Vector2.ZERO
var fit_span := Vector2.ONE
var touches := {}
var press_at := Vector2.ZERO
var gesture_moved := false
var pan_started := false
var progress: Variant
var bridge: JavaScriptObject
var callbacks: Array[JavaScriptObject] = []


func _ready() -> void:
	Engine.max_fps = 30
	add_child(land)
	add_child(route)
	add_child(gate_layer)
	add_child(marker_layer)
	add_child(bubble_layer)
	_light_scene()
	if OS.has_feature("web"):
		bridge = JavaScriptBridge.get_interface("lastParcel")
		if bridge != null:
			callbacks.assign([
				JavaScriptBridge.create_callback(_receive_scene),
				JavaScriptBridge.create_callback(_receive_progress),
				JavaScriptBridge.create_callback(_receive_camera),
			])
			bridge.attach(callbacks[0], callbacks[1], callbacks[2])


func _receive_scene(args: Array) -> void:
	if not args.is_empty():
		var snapshot: Variant = JSON.parse_string(str(args[0]))
		if snapshot is Dictionary:
			set_scene(snapshot)


func _receive_progress(args: Array) -> void:
	progress = null if args.is_empty() else args[0]


func _receive_camera(args: Array) -> void:
	if not args.is_empty():
		camera_command(str(args[0]))


## Applies a camera button from Flutter: in, out, left, right or reset.
func camera_command(command: String) -> void:
	match command:
		"in":
			zoom_by(STEP_ZOOM)
		"out":
			zoom_by(1.0 / STEP_ZOOM)
		"left":
			rotate_by(-STEP_TURN)
		"right":
			rotate_by(STEP_TURN)
		"reset":
			view_zoom = 1.0
			view_yaw = 0.0
			view_pan = Vector2.ZERO
			_fit_camera()


## Zooms by [param factor], keeping the map under [param focus] in place.
func zoom_by(factor: float, focus: Variant = null) -> void:
	var center := get_viewport().get_visible_rect().size / 2.0
	var point: Vector2 = focus if focus is Vector2 else center
	_zoom_between(factor, point, point)


func _zoom_between(factor: float, previous: Vector2, current: Vector2, turn := 0.0) -> void:
	var height := get_viewport().get_visible_rect().size.y
	if height < 1.0:
		return
	var origin := camera.project_ray_origin(previous)
	var ray := camera.project_ray_normal(previous)
	var anchor := origin - ray * (origin.y / ray.y)
	view_zoom = clampf(view_zoom * factor, 1.0, MAX_ZOOM)
	if not state.get("trial", false):
		view_yaw = wrapf(view_yaw + turn, -PI, PI)
	_fit_camera()
	var offset := camera.unproject_position(anchor) - current
	pan_by_world(Vector2(offset.x, -offset.y) * camera.size / height)


## Turns the map by [param angle] radians around its centre.
func rotate_by(angle: float) -> void:
	if state.get("trial", false):
		return
	view_yaw = wrapf(view_yaw + angle, -PI, PI)
	_fit_camera()


## Moves the map with a finger drag of [param pixels].
func pan_by(pixels: Vector2) -> void:
	var extent := get_viewport().get_visible_rect().size
	if extent.y < 1:
		return
	var world := pixels * camera.size / extent.y
	pan_by_world(Vector2(-world.x, world.y))


## Moves the camera by [param shift] along its right and up axes.
func pan_by_world(shift: Vector2) -> void:
	var limit := fit_span * 0.5 * (1.0 - 1.0 / view_zoom)
	view_pan = (view_pan + shift).clamp(-limit, limit)
	_fit_camera()


func _input(event: InputEvent) -> void:
	if bounds.is_empty():
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if touches.is_empty():
				press_at = event.position
				gesture_moved = false
				pan_started = false
			else:
				gesture_moved = true
			touches[event.index] = event.position
		elif touches.has(event.index):
			touches.erase(event.index)
			if touches.size() == 1:
				press_at = touches.values()[0]
				pan_started = false
			elif touches.is_empty() and not gesture_moved and not event.canceled:
				show_name_at(event.position)
	elif event is InputEventScreenDrag and touches.has(event.index):
		var previous: Vector2 = touches[event.index]
		touches[event.index] = event.position
		if touches.size() == 1:
			if pan_started or event.position.distance_to(press_at) > DRAG_SLOP:
				gesture_moved = true
				pan_started = true
				pan_by(event.position - previous)
		else:
			var keys := touches.keys()
			if event.index != keys[0] and event.index != keys[1]:
				return
			var a1: Vector2 = touches[keys[0]]
			var b1: Vector2 = touches[keys[1]]
			var a0 := previous if event.index == keys[0] else a1
			var b0 := previous if event.index == keys[1] else b1
			if a0.distance_to(b0) > 1.0:
				var turn := angle_difference((b0 - a0).angle(), (b1 - a1).angle())
				_zoom_between(a1.distance_to(b1) / a0.distance_to(b0),
					(a0 + b0) / 2.0, (a1 + b1) / 2.0, turn)
	elif event is InputEventMouseButton and event.pressed \
			and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index == MOUSE_BUTTON_LEFT:
			show_name_at(event.position)
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(1.15, event.position)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1.0 / 1.15, event.position)
	elif event is InputEventMagnifyGesture:
		zoom_by(event.factor, event.position)


## Shows the name of the landmark under the screen point [param at], if there is one.
func show_name_at(at: Vector2) -> String:
	var origin := camera.project_ray_origin(at)
	var normal := camera.project_ray_normal(at)
	if absf(normal.y) < 0.001:
		return ""
	var ground := origin + normal * ((0.12 - origin.y) / normal.y)
	var best: Dictionary = {}
	var nearest := NAME_REACH
	for spot in landmark_spots:
		var spot_at: Vector3 = spot.at
		var distance := Vector2(spot_at.x - ground.x, spot_at.z - ground.z).length()
		if distance < nearest:
			nearest = distance
			best = spot
	if best.is_empty():
		return ""
	_show_name(str(best.name), best.at)
	return str(best.name)


func _show_name(text: String, at: Vector3) -> void:
	if is_instance_valid(name_chip):
		name_chip.queue_free()
	name_chip = ui.panel(STYLE.CREAM, STYLE.NAVY, 12, 3)
	var label := ui.label(text, 14, STYLE.INK, true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 4)
	margin.add_child(label)
	name_chip.add_child(margin)
	name_chip.set_meta("at", at + Vector3.UP * 2.6)
	bubble_layer.add_child(name_chip)
	name_age = 0.0


func set_scene(snapshot: Dictionary) -> void:
	if snapshot.get("reducedMotion", false) or not snapshot.has("cargoLabel"):
		cargo_pulse = 0.0
	elif snapshot.get("cargoLabel") != state.get("cargoLabel"):
		cargo_pulse = 0.28
	state = snapshot
	var shape := JSON.stringify([state.get("layout"), state.get("trial", false)])
	if shape != map_shape:
		map_shape = shape
		touches.clear()
		view_zoom = 1.0
		view_yaw = 0.0
		view_pan = Vector2.ZERO
		_read_layout(state.get("layout"))
	var route_roads := {}
	var transit_zones := {}
	for segment: Dictionary in state.segments + _helper_segments():
		route_roads[_road_key(segment.from, segment.to)] = true
		transit_zones[int(state.nodes[segment.from].district)] = true
		transit_zones[int(state.nodes[segment.to].district)] = true
	var roads: Array[Dictionary] = []
	for road: Dictionary in state.roads:
		if (_is_open(road.from) and _is_open(road.to)) \
				or route_roads.has(_road_key(road.from, road.to)):
			roads.append(road)
	focus = int(state.get("focus", -1))
	var key := JSON.stringify([state.district, state.nodes, roads, state.depotSkin,
		state.get("layout"), focus, state.get("event", "")])
	if key != layout_key:
		layout_key = key
		_build_land(roads, transit_zones)
	_set_weather(str(state.get("event", "")), int(state.get("day", 0)))
	_sync_trial_gate(roads)
	_build_route()
	_build_markers(roads)
	_fit_camera()
	var next_vehicle := "%s_%s" % [state.van, state.scooterSkin]
	if next_vehicle != vehicle_key:
		vehicle_key = next_vehicle
		if is_instance_valid(vehicle):
			vehicle.queue_free()
		vehicle = art.courier(state.van, state.scooterSkin)
		add_child(vehicle)
	var next_helper := "" if not state.has("helper") else "%s_%s" % [state.helper.van, state.scooterSkin]
	if next_helper != helper_key:
		helper_key = next_helper
		if is_instance_valid(helper_vehicle):
			helper_vehicle.queue_free()
		helper_vehicle = null
		if next_helper != "":
			helper_vehicle = art.courier(state.helper.van, state.scooterSkin)
			add_child(helper_vehicle)
	_move_vehicle()
	_trial_feedback()


func _process(delta: float) -> void:
	if bounds.is_empty():
		return
	if get_viewport().get_visible_rect().size != viewport_size:
		_fit_camera()
	if route_reveal < 1.0:
		route_reveal = minf(1.0, route_reveal + delta / ROUTE_REVEAL_SECONDS)
		_update_route_reveal()
	elif not trail_head.is_empty():
		_update_route_reveal()
	_move_vehicle()
	_react()
	cargo_pulse = maxf(0.0, cargo_pulse - delta)
	for marker in markers:
		var control: Control = marker.control
		var at: Vector3 = marker.at
		if marker.get("cargo", false) and is_instance_valid(vehicle):
			at = vehicle.position + Vector3.UP * 1.65
			control.pivot_offset = control.size / 2.0
			control.scale = Vector2.ONE * (1.0 + 0.18 * cargo_pulse / 0.28)
		if marker.get("reload", false) and not state.get("reducedMotion", false):
			at.y += 0.20 * sin(Time.get_ticks_msec() / 170.0)
		control.position = camera.unproject_position(at) - control.size / 2.0
	reactions = reactions.filter(func(reaction: Dictionary) -> bool:
		return is_instance_valid(reaction.control) and not reaction.control.is_queued_for_deletion())
	for reaction in reactions:
		var bubble: Control = reaction.control
		var offset := Vector2(bubble.size.x / 2.0, bubble.size.y + bubble.rise()) * bubble.scale
		var at: Vector3 = reaction.at
		if reaction.get("follow_vehicle", false) and is_instance_valid(vehicle):
			at = vehicle.position + Vector3.UP * 1.6
		var position := camera.unproject_position(at) - offset
		if state.get("trial", false):
			var inset := Vector2(7, 7) * bubble.scale
			var limit := (viewport_size - bubble.size * bubble.scale - inset).max(inset)
			position = position.clamp(inset, limit)
		bubble.position = position
	if is_instance_valid(name_chip):
		name_age += delta
		name_chip.modulate.a = clampf((NAME_SECONDS - name_age) / 0.4, 0.0, 1.0)
		name_chip.position = camera.unproject_position(name_chip.get_meta("at")) - Vector2(name_chip.size.x / 2.0, name_chip.size.y)
		if name_age >= NAME_SECONDS:
			name_chip.queue_free()


## Pops a customer reaction over each stop the couriers have reached since the last frame.
func _react() -> void:
	if progress == null:
		reacted.clear()
		last_time = -1.0
		return
	var share := clampf(float(progress), 0.0, 1.0)
	if share < last_time:
		reacted.clear()
	last_time = share
	for order: Dictionary in state.get("orders", []):
		if not order.has("arrive") or reacted.has(order.id):
			continue
		var minutes := float(state.helper.minutes) if order.get("helper", false) and state.has("helper") else float(state.minutes)
		if share * minutes + 0.001 < float(order.arrive):
			continue
		reacted[order.id] = true
		react(str(order.get("mood", "satisfied")), int(order.get("earned", 0)), _point(order.at))


## Shows a [param mood] bubble paying [param coins] above [param at].
func react(mood: String, coins: int, at: Vector3, follow_vehicle := false) -> Control:
	var bubble: Control = REACTION.new()
	if state.get("trial", false):
		bubble.scale = Vector2.ONE * _trial_ui_scale()
	bubble.mood = mood
	bubble.coins = coins
	bubble.font = STYLE.BOLD
	bubble_layer.add_child(bubble)
	reactions.append({"control": bubble, "at": at + Vector3.UP * 1.6, "follow_vehicle": follow_vehicle})
	return bubble


func _is_open(id: String) -> bool:
	return int(state.nodes[id].district) <= int(state.district)


func _road_key(from: String, to: String) -> Array:
	return [from, to] if from < to else [to, from]


func _point(id: String) -> Vector3:
	var node: Dictionary = state.nodes[id]
	var fallback := Vector2((node.x - 0.5) * 16.0, (node.y - 0.5) * 16.0)
	var at: Vector2 = positions.get(id, fallback)
	return Vector3(at.x, 0.12, at.y)


func _build_land(roads: Array[Dictionary], transit_zones: Dictionary) -> void:
	_clear(land)
	bounds.clear()
	landmark_spots.clear()
	var places := _place_landmarks()
	var market_day: bool = state.get("event", "") == "marketDay"
	var trial: bool = state.get("trial", false)
	for index in mini(int(state.district) + 1, islands.size()):
		var island: Dictionary = islands[index]
		var center: Vector3 = island.center
		var size: Vector2 = island.size
		var grass: Color = island.grass
		if index == focus:
			grass = grass.lightened(0.12)
		art.island_base(land, center, size, grass)
		if trial:
			art.trial_shore(land, center, size, grass)
		_bound_island(center, size, 2.5 if trial else 2.2)
		for lot_index in island.lots.size():
			var place: Vector2 = island.lots[lot_index]
			var at := Vector3(place.x, 0.04, place.y)
			art.box(land, at - Vector3.UP * 0.065, Vector3(3.0, 0.12, 2.85), island.grass.lightened(0.18))
			var taker: Variant = places.get(Vector2i(index, lot_index))
			if taker == null:
				if market_day and (index == focus or (focus == -1 and index == 0)):
					art.market_stall(land, at, lot_index)
				else:
					art.lot(land, at, int(island.get("theme", index)), Vector2i(lot_index % 2, floori(lot_index / 2.0) % 2))
				continue
			var node: Dictionary = state.nodes[taker]
			art.landmark(land, str(node.landmark), at, _point(taker))
			landmark_spots.append({"id": taker, "name": str(node.get("name", taker)), "at": at})
	if trial:
		for id: String in state.nodes:
			var node: Dictionary = state.nodes[id]
			if not node.has("site") or not node.has("landmark"):
				continue
			var at := _trial_site(id)
			art.trial_walkway(land, _point(id), at)
			art.landmark(land, str(node.landmark), at, _point(id))
			landmark_spots.append({"id": id, "name": str(node.get("name", id)), "at": at})
	var next_zone := int(state.district) + 1
	for index in range(next_zone, islands.size()):
		if index != next_zone and not transit_zones.has(index):
			continue
		var next: Dictionary = islands[index]
		var at: Vector3 = next.center
		var used := transit_zones.has(index)
		var locked_base: Vector2 = next.size if used else Vector2(4.0, 4.4)
		var level := at if used else at - Vector3.UP * 0.25
		art.island_base(land, level, locked_base, next.grass.lerp(WATER, 0.5))
		_bound_island(at, locked_base, 0)

	var junctions := {}
	for road in roads:
		var a := _point(road.from)
		var b := _point(road.to)
		if _is_overpass(road.from, road.to):
			var ramp_a := _travel_point(road.from, road.to, GREENWAY_RAMP)
			var ramp_b := _travel_point(road.from, road.to, 1.0 - GREENWAY_RAMP)
			art.greenway(land, a, ramp_a, 0.58, 0.0, true)
			art.greenway(land, ramp_a, ramp_b, 0.0, 0.0, true)
			art.greenway(land, ramp_b, b, 0.0, 0.58, true)
			for ramp: Vector3 in [ramp_a, ramp_b]:
				art.box(land, ramp - Vector3.UP * 0.48, Vector3(0.32, 0.90, 0.32), ART.INK)
				bounds.append(ramp + Vector3.UP * 0.36)
		elif road.get("project", false):
			art.greenway(land, a, b, 0.58, 0.58, false)
		else:
			var from_district := int(state.nodes[road.from].district)
			var to_district := int(state.nodes[road.to].district)
			var bridge_road := from_district != to_district
			var wet_span := Vector2(0, 1)
			if bridge_road:
				wet_span = Vector2(_bank_exit(a, b, from_district),
					1.0 - _bank_exit(b, a, to_district))
			art.street(land, a, b, bridge_road, wet_span, road.closed,
				str(road.get("surface", "")))
			if trial and road.get("surface", "") == "rough":
				art.rough_street(land, a, b)
		if road.closed and not (trial and road.get("gate", false)):
			var barrier := art.box(land, (a + b) / 2.0 + Vector3.UP * 0.17,
				Vector3(1.52, 0.35, 0.18), Color("#e3796a"))
			barrier.rotation.y = atan2(b.x - a.x, b.z - a.z)
		junctions[road.from] = a
		junctions[road.to] = b
	for point: Vector3 in junctions.values():
		art.junction(land, point)
		_bound_island(point, Vector2(1.8, 1.8), 1.1)
	var depot_curb := _point(state.depot)
	if trial and state.nodes[state.depot].has("site"):
		art.trial_depot(land, depot_curb, _trial_site(state.depot), state.depotSkin)
	else:
		art.depot(land, depot_curb, state.depotSkin)


func _bank_exit(a: Vector3, b: Vector3, district: int) -> float:
	if district >= islands.size():
		return 0.0
	var island: Dictionary = islands[district]
	var center: Vector3 = island.center
	var half: Vector2 = island.size * 0.5
	var direction := b - a
	var fraction := 1.0
	if absf(direction.x) > 0.001:
		fraction = minf(fraction, (center.x + signf(direction.x) * half.x - a.x) / direction.x)
	if absf(direction.z) > 0.001:
		fraction = minf(fraction, (center.z + signf(direction.z) * half.y - a.z) / direction.z)
	return clampf(fraction, 0.0, 1.0)


func _is_overpass(from: String, to: String) -> bool:
	return _road_key(from, to) == ["park", "south"]


func _travel_point(from: String, to: String, fraction: float) -> Vector3:
	var at := _point(from).lerp(_point(to), fraction)
	if _is_overpass(from, to):
		at.y += GREENWAY_HEIGHT * minf(1.0, minf(fraction, 1.0 - fraction) / GREENWAY_RAMP)
	return at


## Returns which landmark node takes each open lot, keyed by island and lot index.
func _place_landmarks() -> Dictionary:
	var pairs: Array = []
	for id: String in state.nodes:
		var node: Dictionary = state.nodes[id]
		if not node.has("landmark") or node.has("site") or not _is_open(id):
			continue
		var at := _point(id)
		for index in mini(int(state.district) + 1, islands.size()):
			var lots: Array = islands[index].lots
			for lot_index in lots.size():
				var place: Vector2 = lots[lot_index]
				pairs.append([Vector2(at.x, at.z).distance_to(place), id, Vector2i(index, lot_index)])
	pairs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and str(a[1]) < str(b[1])))
	var places := {}
	var placed := {}
	for pair in pairs:
		if placed.has(pair[1]) or places.has(pair[2]):
			continue
		places[pair[2]] = pair[1]
		placed[pair[1]] = true
	return places


## Uses the map's own islands and addresses, or the home town when it has none.
func _read_layout(layout: Variant) -> void:
	if not layout is Dictionary:
		islands = ISLANDS
		positions = POSITIONS
		return
	positions = {}
	for id: String in layout.positions:
		var at: Array = layout.positions[id]
		positions[id] = Vector2(at[0], at[1])
	islands = []
	for island: Dictionary in layout.islands:
		var lots: Array = []
		for lot: Array in island.lots:
			lots.append(Vector2(lot[0], lot[1]))
		islands.append({
			"center": Vector3(island.center[0], 0.12, island.center[1]),
			"size": Vector2(island.size[0], island.size[1]),
			"grass": GRASS[int(island.get("grass", 0)) % GRASS.size()],
			"theme": int(island.get("theme", 0)),
			"lots": lots,
		})


func _bound_island(center: Vector3, size: Vector2, height: float) -> void:
	for x in [-0.5, 0.5]:
		for z in [-0.5, 0.5]:
			bounds.append(center + Vector3(x * size.x, -1.18, z * size.y))
			bounds.append(center + Vector3(x * size.x, height, z * size.y))


func _helper_segments() -> Array:
	return state.helper.segments if state.has("helper") else []


func _segment_point(segment: Dictionary, fraction: float) -> Vector3:
	var stroke: Array = segment.get("stroke", [])
	if stroke.is_empty():
		return _travel_point(segment.from, segment.to, fraction)
	var target := clampf(fraction, 0.0, 1.0)
	for i in range(1, stroke.size()):
		var step: Array = stroke[i]
		if target <= float(step[2]):
			var previous: Array = stroke[i - 1]
			var share := inverse_lerp(float(previous[2]), float(step[2]), target)
			return Vector3(
				lerpf(float(previous[0]), float(step[0]), share),
				0.12,
				lerpf(float(previous[1]), float(step[1]), share))
	return Vector3(float(stroke.back()[0]), 0.12, float(stroke.back()[1]))


func _segment_length(segment: Dictionary) -> float:
	return float(segment.strokeLength) if segment.has("strokeLength") \
		else _point(segment.from).distance_to(_point(segment.to))


func _build_route() -> void:
	var trail: Array = state.get("trail", state.segments)
	var alternate: Array = state.get("alternateTrail", [])
	var helper := _helper_segments()
	var next_key := JSON.stringify([layout_key, trail, alternate, helper])
	var next_motion_key := JSON.stringify([state.get("trialRun"), state.get("routeRevision"), not alternate.is_empty()])
	var animate: bool = state.get("trial", false) and not state.get("reducedMotion", false)
	if not animate:
		route_reveal = 1.0
	elif next_motion_key != route_motion_key:
		route_reveal = 0.0
	route_motion_key = next_motion_key
	if next_key == route_key:
		_update_route_reveal()
		return
	route_key = next_key
	_clear(route)
	route_marks.clear()
	trail_head.clear()
	_draw_dashes(trail, ART.GOLD, 0.0, true)
	_draw_dashes(alternate, Color("#97e5c4"), 0.12)
	_draw_dashes(helper, HELPER, 0.12)
	_update_route_reveal()


func _update_route_reveal() -> void:
	var head := 1.0 - pow(1.0 - route_reveal, 2.4)
	var passed := trail_passed()
	for mark in route_marks:
		var dash: Node3D = mark.dash
		var amount := 1.0 if route_reveal >= 1.0 else clampf((head - float(mark.at)) * 12.0 + 0.15, 0.0, 1.0)
		dash.visible = amount > 0.0
		dash.scale = Vector3(float(mark.width) * amount, dash.scale.y, float(mark.length) * amount)
	for mark in trail_head:
		var dash: Node3D = mark.dash
		var fade := trail_fade(float(mark.fraction), passed)
		var shown := fade * (dash.scale.z / float(mark.length) if route_reveal < 1.0 else 1.0)
		dash.visible = shown > 0.01
		dash.scale = Vector3(float(mark.width) * shown, dash.scale.y, float(mark.length) * shown)
		dash.position.y = float(mark.y) - (1.0 - fade) * 0.03


## Returns how much of the route's first street the courier has already driven.
func trail_passed() -> float:
	var trail: Array = state.get("trail", state.segments)
	if progress == null or trail.is_empty() or state.segments.is_empty():
		return 0.0
	var first: Dictionary = trail[0]
	var active: Dictionary = state.segments[0]
	if first.from != active.from or first.to != active.to:
		return 0.0
	return clampf(float(progress), 0.0, 1.0)


## Returns how visible a dash at [param fraction] of its street is once [param passed] of it was driven.
func trail_fade(fraction: float, passed: float) -> float:
	if passed <= 0.0:
		return 1.0
	return clampf((fraction - passed + TRAIL_FADE_SPAN) / TRAIL_FADE_SPAN, 0.0, 1.0)


func _draw_dashes(segments: Array, color: Color, shift: float, fades := false) -> void:
	var drawn := {}
	var span := 0.0
	for segment: Dictionary in segments:
		span += _segment_length(segment)
	var covered := 0.0
	var trial: bool = state.get("trial", false)
	for segment: Dictionary in segments:
		var from: String = segment.from
		var to: String = segment.to
		var key := _road_key(from, to)
		var direction := _point(to) - _point(from)
		var length := _segment_length(segment)
		if length <= 0.0:
			continue
		if not segment.has("stroke") and drawn.has(key):
			covered += length
			continue
		if not segment.has("stroke"):
			drawn[key] = true
		var count := maxi(1, roundi(length / 0.58))
		var side := Vector3(direction.z, 0, -direction.x).normalized() * shift * 2.0 * (1.0 if from < to else -1.0)
		for step in count:
			var fraction := (step + 0.5) / count
			var at := _segment_point(segment, fraction) + side
			var tangent := direction
			if segment.has("stroke"):
				tangent = _segment_point(segment, fraction + 0.01) - _segment_point(segment, fraction - 0.01)
			at.y -= 0.045 - shift * 0.1
			var arrow := trial and step % 3 == 0
			var width := 0.35 if arrow else 0.21
			var dash_length := 0.42 if arrow else 0.33
			var dash := art.box(route, at, Vector3(width, 0.025, dash_length),
				color.lightened(0.26) if arrow else color)
			dash.rotation.y = atan2(tangent.x, tangent.z)
			dash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if trial:
				route_marks.append({"dash": dash, "at": (covered + fraction * length) / span,
					"width": width, "length": dash_length})
			if fades and covered == 0.0:
				trail_head.append({"dash": dash, "fraction": fraction, "width": width,
					"length": dash_length, "y": at.y})
		covered += length


func _build_markers(roads: Array[Dictionary]) -> void:
	_clear(marker_layer)
	markers.clear()
	var trial: bool = state.get("trial", false)
	var depot_text := str(state.depotLabel) if trial else str(state.depotLabel).left(1)
	var depot_at := _point(state.depot) + (Vector3(-0.25, 1.7, 2.1) if trial else Vector3.UP * 1.25)
	if trial and state.nodes[state.depot].has("site"):
		depot_at = _trial_site(state.depot) + Vector3.UP * 1.7
	_marker(depot_text, state.depotLabel, depot_at,
		STYLE.NAVY, STYLE.CREAM, trial)
	for road in roads:
		if road.label != "":
			var midpoint := (_point(road.from) + _point(road.to)) * 0.5
			_marker("!", road.label, midpoint + Vector3.UP * 0.68, STYLE.GOLD, STYLE.INK)
	for order: Dictionary in state.orders:
		var done: bool = order.get("done", false)
		if done and not trial:
			continue
		var number := int(order.number)
		var auto := int(order.get("auto", 0))
		var fill := Color("#f0a799") if order.late else (STYLE.GOLD if number > 0 else (HELPER if auto > 0 else STYLE.CREAM))
		var text := str(number) if number > 0 else ("A%d" % auto if auto > 0 else "+")
		if trial:
			if done:
				fill = Color("#a9d7bd") if order.get("onTime", false) else Color("#edb09d")
			text = str(order.label)
		var at := _trial_site(order.at) + Vector3.UP * 2.35 if trial else _point(order.at) + Vector3.UP * 1.28
		var marker := _marker(text, order.label, at, fill, STYLE.INK, trial)
		var enabled: bool = state.interactive and order.get("enabled", true)
		marker.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
		marker.pressed.connect(func():
			if enabled and bridge != null and not gesture_moved:
				bridge.toggle(order.id)
		)

	if state.has("cargoLabel"):
		var cargo_label := str(state.cargoLabel)
		_marker(cargo_label, cargo_label, _point(state.depot), STYLE.NAVY, STYLE.CREAM, true)
		markers.back()["cargo"] = true
	if state.has("reloadLabel"):
		var reload_label := str(state.reloadLabel)
		_marker(reload_label, reload_label, _point(state.depot) + Vector3.UP * 2.8,
			STYLE.GOLD, STYLE.INK, true)
		markers.back()["reload"] = true


func _marker(text: String, label: String, at: Vector3, fill: Color, ink: Color, named := false) -> Button:
	var marker := ui.button(text, fill, fill.darkened(0.28), ink, 11)
	marker.accessibility_name = label
	marker.tooltip_text = label
	marker.custom_minimum_size = Vector2(34, 27) if named else Vector2(34, 34)
	if named:
		var ui_scale := _trial_ui_scale()
		marker.custom_minimum_size = Vector2(38, 32) * ui_scale
		marker.add_theme_font_size_override("font_size", roundi(13.0 * ui_scale))
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker_layer.add_child(marker)
	markers.append({"control": marker, "at": at})
	return marker


func _move_vehicle() -> void:
	if is_instance_valid(vehicle):
		_drive(vehicle, state.segments, float(state.minutes), Vector3.ZERO)
	if is_instance_valid(helper_vehicle) and state.has("helper"):
		_drive(helper_vehicle, state.helper.segments, float(state.helper.minutes), Vector3(0.45, 0, 0.45))


func _drive(courier: Node3D, segments: Array, minutes: float, parked: Vector3) -> void:
	var at := _point(str(state.get("parked", state.depot))) + parked
	var angle := PI / 2.0
	if state.get("strokeParked") is Array:
		var point: Array = state.strokeParked
		at = Vector3(float(point[0]), 0.12, float(point[1])) + parked
	if progress != null:
		var time := clampf(float(progress), 0.0, 1.0) * minutes
		for segment: Dictionary in segments:
			if time < segment.start:
				break
			var fraction := clampf(inverse_lerp(segment.start, segment.end, time), 0.0, 1.0)
			at = _segment_point(segment, fraction)
			var tangent := _point(segment.to) - _point(segment.from)
			if segment.has("stroke"):
				tangent = _segment_point(segment, fraction + 0.01) - _segment_point(segment, fraction - 0.01)
			angle = atan2(tangent.x, tangent.z)
			if time <= segment.end:
				break
	var shake := 0.0
	if state.get("trial", false) and progress != null and not segments.is_empty() and segments[0].get("rough", false):
		shake = sin(float(progress) * TAU * 5.0)
		at.y += absf(shake) * 0.15
	var clock := Time.get_ticks_msec()
	if courier.position.distance_to(at) > 0.001:
		courier.set_meta("moved_at", clock)
	var moving: bool = clock - int(courier.get_meta("moved_at", -1000)) < 300
	courier.position = at
	courier.rotation = Vector3(0, angle, shake * 0.10)
	var exhaust := courier.get_node_or_null("Exhaust") as CPUParticles3D
	if exhaust != null and exhaust.emitting != moving:
		exhaust.emitting = moving
	art.animate_courier(courier, moving and state.get("interactive", true),
		clock, state.get("reducedMotion", false))


func _trial_site(id: String) -> Vector3:
	var site: Array = state.nodes[id].get("site", [])
	return Vector3(site[0], 0.04, site[1]) if site.size() == 2 else _point(id)


func _trial_ui_scale() -> float:
	if OS.has_feature("web"):
		var window := JavaScriptBridge.get_interface("window")
		if window != null:
			return clampf(float(window.devicePixelRatio), 1.0, 3.5)
	return 1.0


func _sync_trial_gate(roads: Array[Dictionary]) -> void:
	var gate: Dictionary = {}
	if state.get("trial", false):
		for road in roads:
			if road.get("gate", false):
				gate = road
				break
	var key := "" if gate.is_empty() else "%s_%s_%s" % [map_shape, gate.from, gate.to]
	if key != gate_key:
		gate_key = key
		if is_instance_valid(gate_motion):
			gate_motion.kill()
		_clear(gate_layer)
		gate_arm = null
		if not gate.is_empty():
			gate_closed = gate.closed
			gate_arm = art.trial_gate(gate_layer, _point(gate.from), _point(gate.to))
			gate_arm.rotation.z = 0.0 if gate_closed else PI * 0.48
	elif is_instance_valid(gate_arm) and gate_closed != gate.closed:
		gate_closed = gate.closed
		if is_instance_valid(gate_motion):
			gate_motion.kill()
		gate_motion = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		gate_motion.tween_property(gate_arm, "rotation:z", 0.0 if gate_closed else PI * 0.48, 0.48)


func _trial_feedback() -> void:
	if not state.get("trial", false):
		return
	var run_id := int(state.get("trialRun", -1))
	if run_id != trial_run:
		trial_run = run_id
		trial_delivered.clear()
		trial_rough_event = int(state.get("roughEvent", 0))
		_clear(bubble_layer)
		reactions.clear()
		for order: Dictionary in state.orders:
			if order.has("outcome"):
				trial_delivered[order.id] = true
		return
	for order: Dictionary in state.orders:
		if not order.has("outcome") or trial_delivered.has(order.id):
			continue
		trial_delivered[order.id] = true
		if is_instance_valid(vehicle):
			vehicle.set_meta("delivered_at", Time.get_ticks_msec())
		var mood := {"early": "thumb", "onTime": "happy", "late": "angry", "damaged": "damaged"}
		react(mood.get(order.outcome, "satisfied"), 0, _trial_site(order.at) + Vector3.UP * 0.9)
	var rough_event := int(state.get("roughEvent", 0))
	if rough_event != trial_rough_event:
		trial_rough_event = rough_event
		if state.get("roughDamage", false):
			react("damaged", 0, _point(state.get("parked", state.depot)), true)


func _fit_camera() -> void:
	var extent := get_viewport().get_visible_rect().size
	if extent.x < 1 or extent.y < 1:
		return
	viewport_size = extent
	var base := PORTRAIT_OFFSET if extent.x < extent.y else CAMERA_OFFSET
	if state.get("trial", false):
		base = TRIAL_OFFSET
	var view_offset := base.rotated(Vector3.UP, view_yaw)
	if not view_offset.is_equal_approx(camera_offset):
		camera_offset = view_offset
		camera.look_at(camera.position - camera_offset)
	var right := camera.basis.x
	var up := camera.basis.y
	var minimum := Vector2(INF, INF)
	var maximum := Vector2(-INF, -INF)
	for point in bounds:
		var projected := Vector2(right.dot(point), up.dot(point))
		minimum = minimum.min(projected)
		maximum = maximum.max(projected)
	var center := (minimum + maximum) * 0.5
	var span := maximum - minimum
	var target := right * center.x + up * center.y + camera_offset
	var size := maxf(span.y, span.x * extent.y / extent.x) * 1.06
	for marker in markers:
		var at: Vector3 = marker.at
		var control: Control = marker.control
		var offset := Vector2(right.dot(at), up.dot(at)) - center
		var size_hint := control.get_combined_minimum_size()
		var room := (extent - size_hint - Vector2(8, 8)).max(Vector2.ONE)
		size = maxf(size, 2.0 * absf(offset.x) * extent.y / room.x)
		size = maxf(size, 2.0 * absf(offset.y) * extent.y / room.y)
	fit_span = span
	camera.size = size / view_zoom
	camera.position = target + right * view_pan.x + up * view_pan.y


func _light_scene() -> void:
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = WATER
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#edf7ff")
	environment.ambient_light_energy = 0.43
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	sun.rotation_degrees = Vector3(-57, -28, 0)
	sun.light_energy = 0.74
	sun.light_color = Color("#fff3de")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 94
	add_child(sun)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.position = CAMERA_OFFSET
	add_child(camera)
	camera.look_at(Vector3.ZERO)


func _set_weather(event: String, day: int) -> void:
	var trial: bool = state.get("trial", false)
	var key := "%s_%d_%s" % [event, day % 3, trial]
	if atmosphere == key:
		return
	atmosphere = key
	var wet := event == "rain"
	var late := day > 0 and day % 3 == 2
	if trial:
		environment.background_color = Color("#91cbbf")
		environment.ambient_light_energy = 0.33
		sun.light_color = Color("#fff0d4")
		sun.light_energy = 0.96
	elif wet:
		environment.background_color = WATER.darkened(0.28)
		environment.ambient_light_energy = 0.34
		sun.light_color = Color("#d9ecff")
		sun.light_energy = 0.50
	elif late:
		environment.background_color = Color("#acc4ca")
		environment.ambient_light_energy = 0.40
		sun.light_color = Color("#ffd4a1")
		sun.light_energy = 0.69
	else:
		environment.background_color = WATER
		environment.ambient_light_energy = 0.43
		sun.light_color = Color("#fff3de")
		sun.light_energy = 0.74
	if is_instance_valid(rain):
		rain.queue_free()
	rain = null
	if wet:
		rain = CPUParticles3D.new()
		rain.amount = 260
		rain.lifetime = 1.2
		rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		rain.emission_box_extents = Vector3(22, 0.5, 16)
		rain.position = Vector3(1, 14, 1)
		rain.direction = Vector3(0.15, -1, 0)
		rain.spread = 4
		rain.gravity = Vector3(0, -30, 0)
		rain.initial_velocity_min = 8
		rain.initial_velocity_max = 11
		var drop := BoxMesh.new()
		drop.size = Vector3(0.03, 0.42, 0.03)
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.86, 0.93, 1.0, 0.55)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		drop.material = material
		rain.mesh = drop
		add_child(rain)


func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
