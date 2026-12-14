extends Node3D

const GRAPH := preload("res://delivery.gd")
const ART := preload("res://city_art.gd")
const HUD := preload("res://hud.gd")
const CAMERA_OFFSET := Vector3(22.0, 38.0, 34.0)
const PORTRAIT_OFFSET := Vector3(43.0, 38.0, 14.0)
const WATER := Color("#b4dcd1")

var game := GRAPH.new()
var art := ART.new()
var selected: Array[String] = []
var hud := HUD.new()
var city := Node3D.new()
var route := Node3D.new()
var camera := Camera3D.new()
var camera_offset := CAMERA_OFFSET
var car: Node3D
var ride: Tween
var notice_key := "PLAN_HINT"
var notice_args: Array = []


func _ready() -> void:
	_light_scene()
	add_child(city)
	add_child(route)
	add_child(hud)
	car = art.van()
	add_child(car)
	_park_van()

	hud.order_pressed.connect(_toggle_order)
	hud.dispatch_pressed.connect(_dispatch)
	hud.expand_pressed.connect(_expand)
	hud.skip_pressed.connect(_finish)
	hud.language_changed.connect(_refresh)
	_build_city()
	_refresh()
	_fit_camera(1)


func _process(delta: float) -> void:
	_fit_camera(1.0 - exp(-9.0 * delta))
	for order: Dictionary in game.offers():
		if not hud.marker_buttons.has(order.id):
			continue
		var pin: Button = hud.marker_buttons[order.id]
		var origin: Vector2i = GRAPH.DISTRICTS[order.district].origin
		var block: Vector2i = order.block
		var at := GRAPH.world(origin + block) + Vector3(GRAPH.BLOCK / 2.0, 2.3, GRAPH.BLOCK / 2.0)
		pin.position = camera.unproject_position(at) - pin.size / 2.0


func _light_scene() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = WATER
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#edf7ff")
	environment.ambient_light_energy = 0.43
	var sky := WorldEnvironment.new()
	sky.environment = environment
	add_child(sky)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-57, -28, 0)
	sun.light_color = Color("#fff3de")
	sun.light_energy = 0.74
	sun.shadow_enabled = true
	sun.shadow_blur = 2.0
	sun.directional_shadow_max_distance = 99.0
	add_child(sun)

	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	add_child(camera)
	camera.position = CAMERA_OFFSET
	camera.look_at(Vector3.ZERO)

	var rng := RandomNumberGenerator.new()
	rng.seed = 208
	for i in 72:
		var x := rng.randf_range(-16, 40)
		var z := rng.randf_range(-12, 40)
		var length := rng.randf_range(0.23, 1.05)
		var ripple := art.box(self, Vector3(x, -1.31, z), Vector3(length, 0.011, 0.048), WATER.lightened(0.13))
		ripple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_city() -> void:
	_clear(city)
	for index in game.district_count:
		art.island(city, GRAPH.DISTRICTS[index].origin, index)
	if game.district_count < GRAPH.DISTRICTS.size():
		var next: Vector2i = GRAPH.DISTRICTS[game.district_count].origin
		art.closed_plot(city, next, game.district_count)
	for edge: Vector4i in game.roads:
		var a := Vector2i(edge.x, edge.y)
		var b := Vector2i(edge.z, edge.w)
		var bridge := (a == Vector2i(2, 1) and b == Vector2i(3, 1)) \
			or (a == Vector2i(4, 2) and b == Vector2i(4, 3))
		art.street(city, GRAPH.world(a), GRAPH.world(b), bridge)
	art.depot(city)


func _fit_camera(blend: float) -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.y <= 0:
		return

	var view_offset := PORTRAIT_OFFSET if viewport_size.x < viewport_size.y else CAMERA_OFFSET
	if view_offset != camera_offset:
		camera_offset = view_offset
		camera.look_at(camera.position - camera_offset)
		blend = 1.0
	var right := camera.basis.x
	var up := camera.basis.y
	var lower := Vector2(INF, INF)
	var upper := Vector2(-INF, -INF)
	for index in mini(game.district_count + 1, GRAPH.DISTRICTS.size()):
		var origin := GRAPH.world(GRAPH.DISTRICTS[index].origin)
		var far_edge := GRAPH.BLOCK * 2 + 1.32 if index < game.district_count else 4.55
		for x in [-1.35, far_edge]:
			for z in [-1.35, far_edge]:
				for y in [-1.25, 2.60]:
					var point := Vector3(origin.x + x, y, origin.z + z)
					var screen_space := Vector2(right.dot(point), up.dot(point))
					lower = lower.min(screen_space)
					upper = upper.max(screen_space)

	var area := hud.map_rect()
	if area.size.y < 40.0:
		return
	var span := upper - lower
	var units_per_pixel := maxf(span.x / area.size.x, span.y / area.size.y)
	var center := (upper + lower) / 2.0
	var offset := area.get_center() - viewport_size / 2.0
	var dest := right * (center.x - offset.x * units_per_pixel) \
		+ up * (center.y + offset.y * units_per_pixel) + camera_offset
	camera.size = lerpf(camera.size, units_per_pixel * viewport_size.y, blend)
	camera.position = camera.position.lerp(dest, blend)


func _toggle_order(id: String) -> void:
	if not game.pending.is_empty():
		return
	if selected.has(id):
		selected.erase(id)
	else:
		selected.append(id)
	var stops := game.plan(selected)
	notice_key = "PLAN_HINT"
	notice_args.clear()
	if not stops.is_empty():
		var income := 0
		var late := 0
		for stop: Dictionary in stops:
			income += stop.pay
			if not stop.on_time:
				late += 1
		notice_key = "PLAN_LATE" if late > 0 else "PLAN_TOTAL"
		notice_args = [income, late] if late > 0 else [income]
	_refresh()


func _expand() -> void:
	if game.expand():
		var district: Dictionary = GRAPH.DISTRICTS[game.district_count - 1]
		notice_key = "UNLOCKED"
		notice_args = [district.name]
		_build_city()
		_refresh()


func _dispatch() -> void:
	if not game.dispatch(selected):
		return
	notice_key = "DRIVING"
	notice_args.clear()
	_refresh()
	ride = create_tween()
	for stop: Dictionary in game.pending:
		_animate_path(stop.path)
		ride.tween_interval(0.48)
	var last: Dictionary = game.pending.back()
	_animate_path(game.shortest_path(last.order.stop, GRAPH.DEPOT))
	ride.tween_callback(_finish)


func _animate_path(path: Array[Vector2i]) -> void:
	for index in range(1, path.size()):
		var from := GRAPH.world(path[index - 1])
		var to := GRAPH.world(path[index])
		var facing := atan2(to.x - from.x, to.z - from.z)
		ride.tween_callback(func(): car.rotation.y = facing)
		ride.tween_property(car, "position", to, from.distance_to(to) / 10.0)


func _finish() -> void:
	if game.pending.is_empty():
		return
	if is_instance_valid(ride) and ride.is_running():
		ride.kill()
	var count := game.pending.size()
	var income := game.finish()
	selected.clear()
	_park_van()
	notice_key = "SETTLED"
	notice_args = [count, income]
	_refresh()


func _park_van() -> void:
	car.position = GRAPH.world(GRAPH.DEPOT)
	car.rotation.y = PI / 2


func _refresh() -> void:
	var plan := game.plan(selected)
	var args := notice_args
	if notice_key == "UNLOCKED":
		args = [hud.language.message(notice_args[0])]
	hud.update_board(game, selected, plan, hud.language.message(notice_key, args))
	_clear(route)
	var visited := {}
	for stop: Dictionary in plan:
		var path: Array[Vector2i] = stop.path
		for index in range(1, path.size()):
			var a := path[index - 1]
			var b := path[index]
			var segment := Vector4i(a.x, a.y, b.x, b.y)
			var reverse := Vector4i(b.x, b.y, a.x, a.y)
			if visited.has(segment) or visited.has(reverse):
				continue
			visited[segment] = true
			_draw_segment(GRAPH.world(a), GRAPH.world(b))


func _draw_segment(from: Vector3, to: Vector3) -> void:
	var size := Vector3(0.20, 0.014, 0.39) if from.x == to.x else Vector3(0.39, 0.014, 0.20)
	for step in 9:
		var point := from.lerp(to, (step + 0.5) / 9.0)
		point.y = 0.065
		var dash := art.box(route, point, size, Color("#f9c95a"))
		dash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _clear(parent: Node3D) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
