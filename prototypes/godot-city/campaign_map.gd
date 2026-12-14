extends Node3D
## A renderer for the campaign snapshot. The Flutter planner owns the game state.

const ART := preload("res://city_art.gd")
const STYLE := preload("res://hud_theme.gd")
const CAMERA_OFFSET := Vector3(20.5, 42.0, 31.0)
const WATER := Color("#b4dcd1")
const POSITIONS := {
	"depot": Vector2(-6, 5), "south": Vector2(-1.5, 5), "lane": Vector2(3, 5),
	"market": Vector2(7.5, 5), "flower": Vector2(4.6, 8), "center": Vector2(3, 0.25),
	"bakery": Vector2(3, -4.8), "park": Vector2(-3, -4.8),
	"west": Vector2(-10.5, 5), "square": Vector2(-10.5, 0),
	"north": Vector2(12.8, -4.8), "east": Vector2(12.8, 0.25),
}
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
var camera := Camera3D.new()
var marker_layer := CanvasLayer.new()
var markers: Array[Dictionary] = []
var bounds: Array[Vector3] = []
var vehicle: Node3D
var state: Dictionary = {}
var layout_key := ""
var vehicle_key := ""
var visible_district := 0
var progress: Variant
var bridge: JavaScriptObject
var callbacks: Array[JavaScriptObject] = []


func _ready() -> void:
	Engine.max_fps = 30
	add_child(land)
	add_child(route)
	add_child(marker_layer)
	_light_scene()
	if OS.has_feature("web"):
		bridge = JavaScriptBridge.get_interface("lastParcel")
		if bridge != null:
			callbacks.assign([
				JavaScriptBridge.create_callback(_receive_scene),
				JavaScriptBridge.create_callback(_receive_progress),
			])
			bridge.attach(callbacks[0], callbacks[1])


func _receive_scene(args: Array) -> void:
	if not args.is_empty():
		var snapshot: Variant = JSON.parse_string(str(args[0]))
		if snapshot is Dictionary:
			set_scene(snapshot)


func _receive_progress(args: Array) -> void:
	progress = null if args.is_empty() else args[0]


func set_scene(snapshot: Dictionary) -> void:
	state = snapshot
	visible_district = int(state.district)
	# Earlier builds allowed transit through locked districts. Show their
	# terrain for a saved trip without moving the planning map as stops change.
	if not state.interactive:
		for segment: Dictionary in state.segments:
			visible_district = maxi(visible_district, int(state.nodes[segment.from].district))
			visible_district = maxi(visible_district, int(state.nodes[segment.to].district))
	var roads: Array[Dictionary] = []
	for road: Dictionary in state.roads:
		if _is_visible(road.from) and _is_visible(road.to):
			roads.append(road)
	var key := JSON.stringify([visible_district, state.nodes, roads, state.depotSkin])
	if key != layout_key:
		layout_key = key
		_build_land(roads)
	_build_route()
	_build_markers(roads)
	var next_vehicle := "%s_%s" % [state.van, state.scooterSkin]
	if next_vehicle != vehicle_key:
		vehicle_key = next_vehicle
		if is_instance_valid(vehicle):
			vehicle.queue_free()
		vehicle = art.courier(state.van, state.scooterSkin)
		add_child(vehicle)
	_move_vehicle()


func _process(delta: float) -> void:
	if bounds.is_empty():
		return
	_fit_camera(1.0 - exp(-12.0 * delta))
	_move_vehicle()
	for marker in markers:
		var control: Control = marker.control
		control.position = camera.unproject_position(marker.at) - control.size / 2.0


func _is_visible(id: String) -> bool:
	return int(state.nodes[id].district) <= visible_district


func _point(id: String) -> Vector3:
	var node: Dictionary = state.nodes[id]
	var fallback := Vector2((node.x - 0.5) * 16.0, (node.y - 0.5) * 16.0)
	var at: Vector2 = POSITIONS.get(id, fallback)
	return Vector3(at.x, 0.12, at.y)


func _build_land(roads: Array[Dictionary]) -> void:
	_clear(land)
	bounds.clear()
	for index in visible_district + 1:
		var island: Dictionary = ISLANDS[index]
		var center: Vector3 = island.center
		var size: Vector2 = island.size
		art.island_base(land, center, size, island.grass)
		_bound_island(center, size, 2.2)
		for lot_index in island.lots.size():
			var place: Vector2 = island.lots[lot_index]
			var at := Vector3(place.x, 0.04, place.y)
			art.box(land, at - Vector3.UP * 0.065, Vector3(3.0, 0.12, 2.85), island.grass.lightened(0.18))
			art.lot(land, at, index, Vector2i(lot_index % 2, floori(lot_index / 2.0) % 2))
	var next_zone := visible_district + 1
	if next_zone < ISLANDS.size():
		var next: Dictionary = ISLANDS[next_zone]
		var at: Vector3 = next.center
		var locked_base := Vector2(4.0, 4.4)
		art.island_base(land, at - Vector3.UP * 0.25, locked_base, next.grass.lerp(WATER, 0.5))
		_bound_island(at, locked_base, 0)

	var junctions := {}
	for road in roads:
		var a := _point(road.from)
		var b := _point(road.to)
		art.street(land, a, b, state.nodes[road.from].district != state.nodes[road.to].district)
		if road.closed:
			var barrier := art.box(land, (a + b) / 2.0 + Vector3.UP * 0.17,
				Vector3(1.52, 0.35, 0.18), Color("#e3796a"))
			barrier.rotation.y = atan2(b.x - a.x, b.z - a.z)
		junctions[road.from] = a
		junctions[road.to] = b
	for point: Vector3 in junctions.values():
		art.junction(land, point)
		bounds.append(point)
	art.depot(land, _point(state.depot), state.depotSkin)
	_fit_camera(1)


func _bound_island(center: Vector3, size: Vector2, height: float) -> void:
	for x in [-0.5, 0.5]:
		for z in [-0.5, 0.5]:
			bounds.append(center + Vector3(x * size.x, -1.18, z * size.y))
			bounds.append(center + Vector3(x * size.x, height, z * size.y))


func _build_route() -> void:
	_clear(route)
	var drawn := {}
	for segment: Dictionary in state.segments:
		var from: String = segment.from
		var to: String = segment.to
		if not _is_visible(from) or not _is_visible(to):
			continue
		var key := [from, to] if from < to else [to, from]
		if drawn.has(key):
			continue
		drawn[key] = true
		var a := _point(from)
		var b := _point(to)
		var direction := b - a
		var count := maxi(1, roundi(direction.length() / 0.58))
		for step in count:
			var at := a.lerp(b, (step + 0.5) / count)
			at.y = 0.075
			var dash := art.box(route, at, Vector3(0.21, 0.018, 0.33), ART.GOLD)
			dash.rotation.y = atan2(direction.x, direction.z)
			dash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_markers(roads: Array[Dictionary]) -> void:
	_clear(marker_layer)
	markers.clear()
	_marker(state.depotLabel.left(1), state.depotLabel, _point(state.depot) + Vector3.UP * 1.10,
		STYLE.NAVY, STYLE.CREAM)
	for road in roads:
		if road.label != "":
			var midpoint := (_point(road.from) + _point(road.to)) * 0.5
			_marker("!", road.label, midpoint + Vector3.UP * 0.68, STYLE.GOLD, STYLE.INK)
	for order: Dictionary in state.orders:
		var number := int(order.number)
		var fill := Color("#f0a799") if order.late else (STYLE.GOLD if number > 0 else STYLE.CREAM)
		var marker := _marker(str(number) if number > 0 else "+", order.label,
			_point(order.at) + Vector3.UP * 1.28, fill, STYLE.INK)
		marker.mouse_filter = Control.MOUSE_FILTER_STOP if state.interactive else Control.MOUSE_FILTER_IGNORE
		marker.pressed.connect(func():
			if state.interactive and bridge != null:
				bridge.toggle(order.id)
		)


func _marker(text: String, label: String, at: Vector3, fill: Color, ink: Color) -> Button:
	var marker := ui.button(text, fill, fill.darkened(0.28), ink, 11)
	marker.accessibility_name = label
	marker.tooltip_text = label
	marker.custom_minimum_size = Vector2(34, 34)
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker_layer.add_child(marker)
	markers.append({"control": marker, "at": at})
	return marker


func _move_vehicle() -> void:
	if not is_instance_valid(vehicle):
		return
	var at := _point(state.depot)
	var angle := PI / 2.0
	if progress != null:
		var time := clampf(float(progress), 0.0, 1.0) * float(state.minutes)
		for segment: Dictionary in state.segments:
			if time < segment.start:
				break
			var a := _point(segment.from)
			var b := _point(segment.to)
			at = a.lerp(b, clampf(inverse_lerp(segment.start, segment.end, time), 0.0, 1.0))
			angle = atan2(b.x - a.x, b.z - a.z)
			if time <= segment.end:
				break
	vehicle.position = at
	vehicle.rotation.y = angle


func _fit_camera(weight: float) -> void:
	var extent := get_viewport().get_visible_rect().size
	if extent.x < 1 or extent.y < 1:
		return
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
	var target := right * center.x + up * center.y + CAMERA_OFFSET
	var size := maxf(span.y, span.x * extent.y / extent.x) * 1.10
	camera.size = lerpf(camera.size, size, weight)
	camera.position = camera.position.lerp(target, weight)


func _light_scene() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = WATER
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#edf7ff")
	environment.ambient_light_energy = 0.43
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-57, -28, 0)
	sun.light_energy = 0.74
	sun.light_color = Color("#fff3de")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 94
	add_child(sun)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position = CAMERA_OFFSET
	add_child(camera)
	camera.look_at(Vector3.ZERO)


func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
