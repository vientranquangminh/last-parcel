extends RefCounted
## Parametric models for the city and its delivery van. Units match the street graph.

const GRAPH := preload("res://delivery.gd")
const ASPHALT := Color("#526477")
const CURB := Color("#ece0bc")
const CREAM := Color("#fff1cc")
const INK := Color("#294653")
const GLASS := Color("#91d1db")
const GOLD := Color("#ffbf54")

var _materials: Dictionary = {}
var _box := BoxMesh.new()
var _roof := PrismMesh.new()
var _ball := SphereMesh.new()
var _cylinder := CylinderMesh.new()


func _init() -> void:
	_ball.radius = 0.5
	_ball.height = 1
	_ball.radial_segments = 12
	_ball.rings = 5
	_cylinder.top_radius = 0.5
	_cylinder.bottom_radius = 0.5
	_cylinder.height = 1
	_cylinder.radial_segments = 16
	_cylinder.rings = 0


func island(parent: Node3D, origin: Vector2i, theme: int) -> void:
	var center := GRAPH.world(origin + Vector2i.ONE)
	var width := GRAPH.BLOCK * 2.0 + 2.65
	var grass: Color = GRAPH.DISTRICTS[theme].color
	island_base(parent, center, Vector2(width, width), grass)
	for y in 3:
		for x in 3:
			junction(parent, GRAPH.world(origin + Vector2i(x, y)))
	for y in 2:
		for x in 2:
			var block := Vector2i(x, y)
			var tile := GRAPH.world(origin + block) + Vector3(GRAPH.BLOCK / 2, -0.15, GRAPH.BLOCK / 2)
			box(parent, tile, Vector3(3.66, 0.15, 3.66), grass.lightened(0.17))
			lot(parent, tile + Vector3(0, 0.1, 0), theme, block)


func island_base(parent: Node3D, center: Vector3, size: Vector2, grass: Color) -> void:
	box(parent, center + Vector3(0, -0.93, 0), Vector3(size.x - 0.15, 0.62, size.y - 0.15), Color("#628e8b"))
	box(parent, center + Vector3(0, -0.49, 0), Vector3(size.x, 0.38, size.y), grass.darkened(0.25))
	box(parent, center + Vector3(0, -0.22, 0), Vector3(size.x, 0.22, size.y), grass)


func trial_shore(parent: Node3D, center: Vector3, size: Vector2, grass: Color) -> void:
	box(parent, center + Vector3(0, -0.66, 0), Vector3(size.x + 0.30, 0.14, size.y + 0.30),
		grass.lerp(Color("#448d80"), 0.6))
	for side in [-1, 1]:
		for inset in [0.19, 0.36]:
			var bank := center + Vector3(side * (size.x * 0.5 - 0.29), 0, size.y * (0.5 - inset))
			_tree(parent, bank + Vector3(0, -0.08, 0), 0.62, grass.darkened(0.17))


func rough_street(parent: Node3D, a: Vector3, b: Vector3) -> void:
	var length := a.distance_to(b)
	var side := (b - a).normalized().cross(Vector3.UP)
	for idx in maxi(1, floori(length / 1.7)):
		var fraction := (idx + 0.5) / maxi(1, floori(length / 1.7))
		var point := a.lerp(b, fraction) - Vector3.UP * 0.045
		box(parent, point + side * (0.37 if idx % 2 == 1 else -0.37),
			Vector3(0.23, 0.05, 0.31), Color("#684832"))


func trial_walkway(parent: Node3D, curb: Vector3, building: Vector3) -> void:
	var span := Vector3(building.x - curb.x, 0, building.z - curb.z)
	var road_edge := 0.82 if is_zero_approx(span.x) or is_zero_approx(span.z) else 1.16
	const entrance := 1.0
	var length := span.length() - road_edge - entrance
	if length <= 0.0:
		return
	var center := curb + span.normalized() * (road_edge + length * 0.5)
	center.y = 0.03
	var walk := box(parent, center, Vector3(0.46, 0.06, length), Color("#c7ae8e"))
	walk.rotation.y = atan2(span.x, span.z)


func trial_gate(parent: Node3D, a: Vector3, b: Vector3) -> Node3D:
	var anchor := Node3D.new()
	parent.add_child(anchor)
	anchor.position = (a + b) * 0.5
	anchor.rotation.y = atan2(b.x - a.x, b.z - a.z)
	box(anchor, Vector3(-0.70, 0.24, 0), Vector3(0.23, 0.57, 0.24), INK)
	box(anchor, Vector3(-0.70, 0.57, 0), Vector3(0.25, 0.15, 0.25), GOLD)
	var arm := Node3D.new()
	anchor.add_child(arm)
	arm.position = Vector3(-0.70, 0.43, 0)
	for stripe in 7:
		box(arm, Vector3((stripe + 0.5) * 0.20, 0, 0),
			Vector3(0.20, 0.14, 0.16), CREAM if stripe % 2 == 0 else Color("#ce553f"))
	return arm


func junction(parent: Node3D, point: Vector3) -> void:
	box(parent, point + Vector3(0, -0.17, 0), Vector3(1.6, 0.12, 1.6), CURB)
	box(parent, point + Vector3(0, -0.12, 0), Vector3(1.38, 0.12, 1.38), ASPHALT)


func street(parent: Node3D, a: Vector3, b: Vector3, bridge: bool, water_span := Vector2(0, 1), closed := false, condition := "") -> void:
	var anchor := Node3D.new()
	parent.add_child(anchor)
	anchor.position = (a + b) / 2.0 - Vector3.UP * 0.064
	anchor.rotation.y = atan2(b.x - a.x, b.z - a.z)
	var span := maxf(a.distance_to(b) - 1.16, 0.16)
	box(anchor, Vector3(0, -0.095, 0), Vector3(1.62, 0.13, span), CURB)
	var surface := ASPHALT
	if closed:
		surface = ASPHALT.lerp(Color("#9a765d"), 0.64)
	elif condition == "rough":
		surface = ASPHALT.lerp(Color("#a18b71"), 0.48)
	elif condition == "traffic":
		surface = ASPHALT.lerp(Color("#a55b52"), 0.37)
	box(anchor, Vector3(0, -0.086, 0), Vector3(1.38, 0.16, span + 0.04), surface)
	if not closed:
		var lines := maxi(1, floori(span / 0.75))
		for step in lines:
			var z := -span / 2.0 + (step + 0.5) * span / lines
			box(anchor, Vector3(0, 0.005, z), Vector3(0.045, 0.012, minf(0.32, span)), Color("#f1d8a2"))
	if bridge and water_span.y > water_span.x:
		var half := a.distance_to(b) * 0.5
		var start := clampf(lerpf(-half, half, water_span.x), -span / 2, span / 2)
		var end := clampf(lerpf(-half, half, water_span.y), -span / 2, span / 2)
		var deck := maxf(0.0, end - start)
		if deck > 0.01:
			var mid := (start + end) * 0.5
			box(anchor, Vector3(0, -0.24, mid), Vector3(1.68, 0.20, deck), Color("#b1b8aa"))
			for side in [-1, 1]:
				box(anchor, Vector3(side * 0.76, 0.20, mid), Vector3(0.08, 0.085, deck), CREAM)
				for fraction in [0.12, 0.88]:
					box(anchor, Vector3(side * 0.76, 0.08, lerpf(start, end, fraction)),
						Vector3(0.10, 0.26, 0.10), Color("#589993"))
	elif not closed and span > 0.8:
		for idx in 4:
			box(anchor, Vector3(-0.42 + idx * 0.28, 0.004, span / 2 - 0.35),
				Vector3(0.115, 0.01, 0.25), Color("#e9e4cd"))


func greenway(parent: Node3D, a: Vector3, b: Vector3, start_trim: float, end_trim: float, elevated: bool) -> void:
	var direction := (b - a).normalized()
	var length := a.distance_to(b)
	if length <= start_trim + end_trim:
		return
	var anchor := Node3D.new()
	parent.add_child(anchor)
	var right := Vector3.UP.cross(direction).normalized()
	var up := direction.cross(right)
	var span := length - start_trim - end_trim
	anchor.transform = Transform3D(Basis(right, up, direction),
		a + direction * (start_trim + span / 2.0) - Vector3.UP * 0.064)
	box(anchor, Vector3(0, -0.09, 0), Vector3(1.18, 0.13, span), Color("#a9d18e"))
	box(anchor, Vector3(0, -0.08, 0), Vector3(0.94, 0.16, span), Color("#d9b77c"))
	if elevated:
		for side in [-1, 1]:
			box(anchor, Vector3(side * 0.54, 0.22, 0), Vector3(0.08, 0.09, span), Color("#589993"))
	else:
		var count := maxi(1, floori(span / 1.7))
		for idx in count:
			var z := -span / 2.0 + (idx + 0.5) * span / count
			_tree(anchor, Vector3(-0.78 if idx % 2 == 0 else 0.78, 0, z), 0.42, Color("#4f9a5c"))
			box(anchor, Vector3(0, 0.005, z), Vector3(0.05, 0.012, 0.36), CREAM)


func market_stall(parent: Node3D, at: Vector3, style: int) -> void:
	var canopy := Color("#e88160") if style % 2 == 0 else Color("#5ebbaa")
	box(parent, at + Vector3(0, 0.23, 0), Vector3(1.58, 0.43, 0.87), Color("#b37d50"))
	for x in [-0.72, 0.72]:
		for z in [-0.43, 0.43]:
			box(parent, at + Vector3(x, 0.64, z), Vector3(0.08, 1.28, 0.08), INK)
	for stripe in 7:
		box(parent, at + Vector3((stripe - 3) * 0.26, 1.3, 0),
			Vector3(0.26, 0.10, 1.15), canopy if stripe % 2 == 0 else CREAM)
	for crate in [-1, 0, 1]:
		_parcel(parent, at + Vector3(crate * 0.4, 0.59, 0.18), 0.25)


func closed_plot(parent: Node3D, origin: Vector2i, theme: int) -> void:
	var plot := GRAPH.world(origin)
	var ground := Color("#859f8e")
	var color: Color = GRAPH.DISTRICTS[theme].color
	box(parent, plot + Vector3(1.8, -0.83, 1.8), Vector3(5.1, 0.45, 5.1), ground.darkened(0.25))
	box(parent, plot + Vector3(1.8, -0.55, 1.8), Vector3(5.18, 0.20, 5.18), ground)
	box(parent, plot + Vector3(1.7, -0.43, 1.8), Vector3(2.5, 0.05, 2.3), ground.lightened(0.12))
	_tree(parent, plot + Vector3(3.5, -0.42, 0.1), 0.8, color)
	_tree(parent, plot + Vector3(3.66, -0.42, 2.8), 1.1, color)
	_tree(parent, plot + Vector3(0.02, -0.42, 3.57), 0.92, color)
	var barrier := Node3D.new()
	parent.add_child(barrier)
	barrier.position = plot + Vector3(-0.5, -0.41, 1.7)
	barrier.rotation.y = -PI / 2 if theme == 1 else PI
	_barrier(barrier, Vector3.ZERO)


func depot(parent: Node3D, point: Vector3 = Vector3.INF, supporter := false) -> void:
	var origin := GRAPH.world(GRAPH.DEPOT) if point == Vector3.INF else point
	_depot_building(parent, origin + Vector3(-0.25, -0.24, 2.1), supporter)


func trial_depot(parent: Node3D, curb: Vector3, site: Vector3, supporter: bool) -> void:
	trial_walkway(parent, curb, site)
	var building := Node3D.new()
	parent.add_child(building)
	building.position = site
	building.rotation.y = atan2(curb.x - site.x, curb.z - site.z)
	_depot_building(building, Vector3.ZERO, supporter)


func _depot_building(parent: Node3D, at: Vector3, supporter: bool) -> void:
	box(parent, at + Vector3(0, 0.45, 0), Vector3(1.46, 1.04, 1.38), Color("#f2ca79"))
	box(parent, at + Vector3(0, 1.02, 0), Vector3(1.7, 0.21, 1.56), Color("#dc7158"))
	box(parent, at + Vector3(0, 1.15, 0), Vector3(1.65, 0.13, 1.52), Color("#f79768"))
	box(parent, at + Vector3(0, 0.30, 0.70), Vector3(0.87, 0.69, 0.06), GOLD if supporter else INK)
	for stripe in 4:
		box(parent, at + Vector3(0, 0.11 + stripe * 0.14, 0.738), Vector3(0.8, 0.042, 0.03), CREAM if supporter else Color("#587983"))
	box(parent, at + Vector3(0.75, 0.58, 0.10), Vector3(0.045, 0.45, 0.60), GLASS)
	_parcel(parent, at + Vector3(0.54, 0.14, 0.98), 0.31)
	_parcel(parent, at + Vector3(0.30, 0.10, 1.19), 0.22)


func van() -> Node3D:
	# The local forward axis is +Z.
	var car := Node3D.new()
	box(car, Vector3(0, 0.31, 0), Vector3(0.73, 0.35, 1.27), Color("#ed9f38"))
	box(car, Vector3(0, 0.69, -0.23), Vector3(0.76, 0.55, 0.74), Color("#ffcb62"))
	box(car, Vector3(0, 0.965, -0.23), Vector3(0.71, 0.08, 0.71), Color("#ffe19a"))
	box(car, Vector3(0, 0.62, 0.31), Vector3(0.67, 0.40, 0.39), Color("#ffdb75"))
	box(car, Vector3(0, 0.67, 0.516), Vector3(0.56, 0.20, 0.035), Color("#375d6f"))
	box(car, Vector3(0, 0.39, 0.626), Vector3(0.68, 0.15, 0.16), GOLD)
	for side in [-1, 1]:
		box(car, Vector3(0.342 * side, 0.67, 0.32), Vector3(0.035, 0.21, 0.32), Color("#4b7582"))
		box(car, Vector3(0.23 * side, 0.41, 0.711), Vector3(0.135, 0.095, 0.027), CREAM)
		box(car, Vector3(0.383 * side, 0.70, -0.25), Vector3(0.025, 0.22, 0.26), Color("#f6eace"))
		for axle in [-0.42, 0.41]:
			var tire := shape(car, _cylinder, Vector3(0.363 * side, 0.185, axle),
				Vector3(0.32, 0.15, 0.32), INK)
			tire.rotation.z = PI / 2
			var hub := shape(car, _cylinder, Vector3(0.448 * side, 0.185, axle),
				Vector3(0.15, 0.03, 0.15), CREAM)
			hub.rotation.z = PI / 2
	return car


func courier(vehicle: String, scooter_skin: bool) -> Node3D:
	var model: Node3D
	match vehicle:
		"carrot":
			model = _animated_courier(vehicle, _carrot_courier())
			_exhaust(model, Vector3(0.0, 0.23, -0.60))
		"frog":
			model = _animated_courier(vehicle, _frog_courier())
		"toaster":
			model = _animated_courier(vehicle, _toaster_courier())
		"van":
			model = van()
			_exhaust(model, Vector3(0.22, 0.22, -0.68))
		"truck":
			model = truck()
			_exhaust(model, Vector3(0.28, 0.26, -1.02))
		_:
			model = _two_wheeler(vehicle, scooter_skin)
			_exhaust(model, Vector3(0.0, 0.26, -0.55))
	return model


func _carrot_courier() -> Node3D:
	var root := Node3D.new()
	var orange := Color("#ec842c")
	box(root, Vector3(0, 0.20, 0), Vector3(0.73, 0.14, 1.32), INK)
	var taper := CylinderMesh.new()
	taper.top_radius = 0.11
	taper.bottom_radius = 0.44
	taper.height = 1.65
	var body := shape(root, taper, Vector3(0, 0.50, 0.05), Vector3.ONE, orange)
	body.rotation.x = PI * 0.5
	box(root, Vector3(0, 0.89, -0.26), Vector3(0.46, 0.12, 0.44), Color("#527c78"))
	var greens := Node3D.new()
	greens.name = "Greens"
	greens.position = Vector3(0, 0.51, -0.79)
	root.add_child(greens)
	for leaf in [-1, 0, 1]:
		var stalk := shape(greens, _ball, Vector3(leaf * 0.18, 0.22, -0.06),
			Vector3(0.19, 0.67, 0.22), Color("#70aa47"))
		stalk.rotation.z = leaf * 0.52
	for side in [-1, 1]:
		for axle in [-0.55, 0.44]:
			var tire := shape(root, _cylinder, Vector3(side * 0.36, 0.22, axle),
				Vector3(0.34, 0.14, 0.34), INK)
			tire.rotation.z = PI * 0.5
	return root


func _animated_courier(look: String, visual: Node3D) -> Node3D:
	var root := Node3D.new()
	root.set_meta("look", look)
	visual.name = "Look"
	root.add_child(visual)
	return root


func _frog_courier() -> Node3D:
	var root := Node3D.new()
	var green := Color("#65b34f")
	var dark_green := Color("#468554")
	_novelty_wheels(root, 0.50, 0.52)
	shape(root, _ball, Vector3(0, 0.46, -0.05), Vector3(1.28, 0.72, 1.65), green)
	shape(root, _ball, Vector3(0, 0.43, 0.56), Vector3(1.04, 0.47, 0.58), Color("#c3db6b"))
	box(root, Vector3(0, 0.80, -0.47), Vector3(0.58, 0.37, 0.54), Color("#ffbf54"))
	box(root, Vector3(0, 0.995, -0.47), Vector3(0.14, 0.025, 0.53), CREAM)
	var eyes := Node3D.new()
	eyes.name = "Eyes"
	eyes.position = Vector3(0, 0.86, 0.51)
	root.add_child(eyes)
	for side in [-1, 1]:
		shape(root, _ball, Vector3(side * 0.36, 0.81, 0.51),
			Vector3(0.46, 0.48, 0.44), green)
		shape(eyes, _ball, Vector3(side * 0.36, 0.035, 0.13),
			Vector3(0.30, 0.35, 0.25), CREAM)
		shape(eyes, _ball, Vector3(side * 0.36, 0.051, 0.24),
			Vector3(0.13, 0.18, 0.11), INK)
		shape(root, _ball, Vector3(side * 0.50, 0.39, 0.57),
			Vector3(0.18, 0.09, 0.14), dark_green)
	shape(root, _ball, Vector3(0, 0.43, 0.842), Vector3(0.47, 0.065, 0.045), dark_green)
	var tongue := shape(root, _ball, Vector3(0, 0.41, 0.83),
		Vector3(0.23, 0.055, 0.35), Color("#ff8da1"))
	tongue.name = "Tongue"
	tongue.hide()
	return root


func _toaster_courier() -> Node3D:
	var root := Node3D.new()
	_novelty_wheels(root, 0.47, 0.51)
	var body := Color("#e97665")
	box(root, Vector3(0, 0.54, 0), Vector3(0.93, 0.62, 1.42), body)
	box(root, Vector3(0, 0.87, 0), Vector3(0.94, 0.12, 1.40), Color("#b2d0ca"))
	for side in [-1, 1]:
		box(root, Vector3(side * 0.19, 0.935, 0), Vector3(0.15, 0.02, 0.86), INK)
	box(root, Vector3(0.50, 0.64, -0.26), Vector3(0.15, 0.13, 0.34), GOLD)
	var toast := Node3D.new()
	toast.name = "Toast"
	toast.position.y = 0.84
	root.add_child(toast)
	for side in [-1, 1]:
		box(toast, Vector3(side * 0.19, 0.13, 0), Vector3(0.115, 0.45, 0.76), Color("#b46a32"))
		box(toast, Vector3(side * 0.25, 0.15, 0), Vector3(0.019, 0.32, 0.63), CREAM)
		shape(toast, _ball, Vector3(side * 0.19, 0.32, 0.04),
			Vector3(0.12, 0.32, 0.78), Color("#dea267"))
	return root


func _novelty_wheels(root: Node3D, width: float, axle: float) -> void:
	box(root, Vector3(0, 0.22, 0), Vector3(width * 1.9, 0.11, 1.3), INK)
	for side in [-1, 1]:
		for end in [-1, 1]:
			var wheel := shape(root, _cylinder, Vector3(side * width, 0.22, end * axle),
				Vector3(0.36, 0.16, 0.36), INK)
			wheel.rotation.z = PI * 0.5


func animate_courier(courier: Node3D, moving: bool, clock: int, reduce_motion: bool) -> void:
	if not courier.has_meta("look"):
		return
	var visual := courier.get_node("Look") as Node3D
	var seconds := clock / 1000.0
	var rhythm := sin(seconds * TAU * 2.4) if moving and not reduce_motion else 0.0
	var age := (clock - int(courier.get_meta("delivered_at", -1000))) / 650.0
	var pop := sin(clampf(age, 0.0, 1.0) * PI) if not reduce_motion else 0.0
	match str(courier.get_meta("look")):
		"carrot":
			visual.rotation.z = rhythm * 0.07
			visual.position.y = pop * 0.18
			var greens := visual.get_node("Greens") as Node3D
			greens.rotation.x = rhythm * 0.26 - pop * 0.32
		"frog":
			var hop := maxf(0.0, rhythm) * 0.19
			visual.position.y = hop + pop * 0.32
			visual.scale = Vector3(1.0 - rhythm * 0.055, 1.0 + rhythm * 0.13, 1.0)
			var eyes := visual.get_node("Eyes") as Node3D
			var blink := not reduce_motion and not moving and fposmod(seconds, 2.4) < 0.14
			eyes.scale.y = 0.12 if blink else 1.0
			var tongue := visual.get_node("Tongue") as MeshInstance3D
			tongue.visible = pop > 0.12
			tongue.position.z = 0.83 + pop * 0.31
			tongue.scale.z = 0.35 + pop * 0.55
		"toaster":
			visual.rotation.z = rhythm * 0.08
			var toast := visual.get_node("Toast") as Node3D
			toast.position.y = 0.84 + absf(rhythm) * 0.13 + pop * 0.64
			toast.rotation.z = pop * 0.2


func truck() -> Node3D:
	# The local forward axis is +Z.
	var car := Node3D.new()
	box(car, Vector3(0, 0.30, 0), Vector3(0.82, 0.22, 2.0), INK)
	box(car, Vector3(0, 0.80, -0.30), Vector3(0.86, 0.86, 1.32), Color("#f6eace"))
	box(car, Vector3(0, 1.245, -0.30), Vector3(0.80, 0.05, 1.26), Color("#ffe19a"))
	box(car, Vector3(0.435, 0.84, -0.30), Vector3(0.02, 0.30, 0.9), Color("#ed9f38"))
	box(car, Vector3(-0.435, 0.84, -0.30), Vector3(0.02, 0.30, 0.9), Color("#ed9f38"))
	box(car, Vector3(0, 0.66, 0.66), Vector3(0.80, 0.62, 0.56), Color("#ed9f38"))
	box(car, Vector3(0, 0.99, 0.66), Vector3(0.74, 0.06, 0.50), Color("#ffcb62"))
	box(car, Vector3(0, 0.80, 0.945), Vector3(0.64, 0.24, 0.03), Color("#375d6f"))
	box(car, Vector3(0, 0.42, 0.97), Vector3(0.78, 0.15, 0.08), GOLD)
	for side in [-1, 1]:
		box(car, Vector3(0.25 * side, 0.45, 1.0), Vector3(0.14, 0.09, 0.03), CREAM)
		for axle in [-0.70, -0.25, 0.66]:
			var tire := shape(car, _cylinder, Vector3(0.40 * side, 0.20, axle),
				Vector3(0.36, 0.16, 0.36), INK)
			tire.rotation.z = PI / 2
			var hub := shape(car, _cylinder, Vector3(0.49 * side, 0.20, axle),
				Vector3(0.17, 0.03, 0.17), CREAM)
			hub.rotation.z = PI / 2
	return car


func _exhaust(model: Node3D, at: Vector3) -> void:
	var puffs := CPUParticles3D.new()
	puffs.name = "Exhaust"
	puffs.position = at
	puffs.local_coords = false
	puffs.amount = 16
	puffs.lifetime = 1.2
	puffs.emitting = false
	puffs.direction = Vector3(0, 0.6, -1)
	puffs.spread = 18.0
	puffs.initial_velocity_min = 0.35
	puffs.initial_velocity_max = 0.6
	puffs.gravity = Vector3(0, 0.6, 0)
	puffs.damping_min = 0.6
	puffs.damping_max = 1.0
	puffs.scale_amount_min = 1.0
	puffs.scale_amount_max = 1.6
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(0.5, 1.0))
	grow.add_point(Vector2(1, 0.0))
	puffs.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 0.99, 0.94, 0.9))
	fade.set_color(1, Color(1, 0.99, 0.94, 0.0))
	puffs.color_ramp = fade
	var mesh := SphereMesh.new()
	mesh.radius = 0.2
	mesh.height = 0.4
	mesh.radial_segments = 10
	mesh.rings = 5
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = material
	puffs.mesh = mesh
	model.add_child(puffs)


func _two_wheeler(vehicle: String, scooter_skin: bool) -> Node3D:
	var bike := Node3D.new()
	var scooter := vehicle == "scooter" or vehicle == "rented"
	var frame := Color("#b7ab95") if vehicle == "rented" \
		else Color("#65b7d7") if scooter and scooter_skin else Color("#f0aa49")
	for axle in [-0.38, 0.39]:
		var wheel := shape(bike, _cylinder, Vector3(0, 0.18, axle),
			Vector3(0.35, 0.12, 0.35), INK)
		wheel.rotation.z = PI / 2
		var hub := shape(bike, _cylinder, Vector3(0, 0.18, axle),
			Vector3(0.23, 0.135, 0.23), CREAM)
		hub.rotation.z = PI / 2
	box(bike, Vector3(0, 0.34, 0), Vector3(0.26 if scooter else 0.11, 0.15, 0.84), frame)
	box(bike, Vector3(0, 0.51, 0.30), Vector3(0.15, 0.48, 0.12), frame).rotation.x = -0.22
	box(bike, Vector3(0, 0.76, 0.25), Vector3(0.42, 0.085, 0.12), INK)
	shape(bike, _ball, Vector3(0, 0.64, -0.12), Vector3(0.28, 0.52, 0.25), Color("#5bb6a0"))
	shape(bike, _ball, Vector3(0, 0.94, -0.06), Vector3(0.29, 0.30, 0.29), GOLD)
	_parcel(bike, Vector3(0, 0.45, -0.45), 0.30)
	return bike


func box(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	return shape(parent, _box, at, size, color)


func shape(parent: Node3D, mesh: Mesh, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.position = at
	item.scale = size
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.86
		_materials[color] = material
	item.material_override = _materials[color]
	parent.add_child(item)
	return item


func lot(parent: Node3D, center: Vector3, theme: int, block: Vector2i) -> void:
	var lot := Node3D.new()
	parent.add_child(lot)
	lot.position = center
	lot.rotation.y = PI / 2 if block == Vector2i(1, 0) else 0.0
	match theme:
		0:
			if block == Vector2i(1, 0):
				_park(lot)
			elif block == Vector2i(1, 1):
				_shop(lot, Color("#f3b87a"), Color("#e78952"), 1.35)
			else:
				_house(lot, Color("#f2b48e") if block.x == block.y else Color("#f2e29e"),
					Color("#d66d6b") if block.x == block.y else Color("#64a8a4"))
		1:
			var wall := Color("#8cd3bd") if block.x == block.y else Color("#f3ce87")
			_shop(lot, wall, Color("#429d90") if block.y == 0 else Color("#e68569"),
				1.54 if block.x == block.y else 2.20)
		2:
			_factory(lot, Color("#aaaad4") if block.x == block.y else Color("#a6c1d8"),
				Color("#757dac") if block.y == 0 else Color("#689ba9"))
	if not (theme == 0 and block == Vector2i(1, 0)):
		_tree(lot, Vector3(-1.24, 0, 1.26), 0.80, Color("#159b77"))
		_tree(lot, Vector3(1.22, 0, -1.04), 0.66, Color("#69a953"))


func _house(lot: Node3D, wall: Color, roof: Color) -> void:
	box(lot, Vector3(0, 0.57, -0.17), Vector3(1.85, 1.16, 1.63), wall)
	shape(lot, _roof, Vector3(0, 1.48, -0.17), Vector3(2.15, 0.82, 1.96), roof)
	box(lot, Vector3(-0.55, 1.69, -0.45), Vector3(0.25, 0.48, 0.27), roof.darkened(0.27))
	box(lot, Vector3(0.08, 0.35, 0.65), Vector3(0.34, 0.68, 0.062), roof.darkened(0.42))
	for x in [-0.57, 0.58]:
		_window(lot, Vector3(x, 0.72, 0.663), 0.46, 0.40)
	_window(lot, Vector3(0.93, 0.70, -0.24), 0.46, 0.40).rotation.y = PI / 2
	box(lot, Vector3(0.08, 0.04, 1.10), Vector3(0.46, 0.08, 0.88), CURB)
	_parcel(lot, Vector3(0.60, 0.15, 1.29), 0.29)


func _shop(lot: Node3D, wall: Color, trim: Color, height: float) -> void:
	box(lot, Vector3(0, height / 2, -0.15), Vector3(2.29, height, 1.68), wall)
	box(lot, Vector3(0, height + 0.05, -0.15), Vector3(2.47, 0.20, 1.84), trim)
	box(lot, Vector3(0, height + 0.16, -0.15), Vector3(2.2, 0.07, 1.58), trim.lightened(0.24))
	for stripe in 8:
		box(lot, Vector3(-1.02 + stripe * 0.29, 0.94, 0.90),
			Vector3(0.29, 0.11, 0.58), trim if stripe % 2 == 0 else CREAM).rotation.x = 0.19
	_window(lot, Vector3(-0.49, 0.50, 0.70), 0.88, 0.51)
	box(lot, Vector3(0.62, 0.37, 0.70), Vector3(0.45, 0.73, 0.055), INK)
	box(lot, Vector3(1.156, 0.67, -0.20), Vector3(0.035, 0.47, 1.05), INK)
	box(lot, Vector3(1.18, 0.67, -0.20), Vector3(0.03, 0.35, 0.90), GLASS)
	box(lot, Vector3(0, 1.24, 0.70), Vector3(1.15, 0.27, 0.072), trim.darkened(0.26))
	box(lot, Vector3(0, 1.24, 0.744), Vector3(0.56, 0.057, 0.013), CREAM)
	if height > 2:
		for x in [-0.54, 0.54]:
			_window(lot, Vector3(x, 1.73, 0.70), 0.62, 0.42)
	_parcel(lot, Vector3(0.99, 0.14, 1.14), 0.28)


func _factory(lot: Node3D, wall: Color, roof: Color) -> void:
	box(lot, Vector3(0, 0.52, -0.15), Vector3(2.60, 1.05, 1.82), wall)
	for bay in [-0.66, 0.66]:
		shape(lot, _roof, Vector3(bay, 1.26, -0.13), Vector3(1.33, 0.46, 2.02), roof)
		_window(lot, Vector3(bay, 0.83, 0.78), 0.87, 0.23)
		box(lot, Vector3(bay, 0.32, 0.78), Vector3(0.90, 0.59, 0.042), roof.darkened(0.39))
		for stripe in 3:
			box(lot, Vector3(bay, 0.18 + stripe * 0.14, 0.81), Vector3(0.82, 0.035, 0.03), roof)
	shape(lot, _cylinder, Vector3(-0.92, 1.47, -0.71), Vector3(0.35, 1.03, 0.35), Color("#ccd4d6"))
	shape(lot, _cylinder, Vector3(-0.92, 1.99, -0.71), Vector3(0.42, 0.12, 0.42), roof)
	_parcel(lot, Vector3(0.24, 0.20, 1.26), 0.40)
	_parcel(lot, Vector3(0.59, 0.13, 1.50), 0.25)


func _park(lot: Node3D) -> void:
	shape(lot, _cylinder, Vector3(0.09, 0.08, 0.06), Vector3(1.72, 0.16, 1.72), CURB)
	shape(lot, _cylinder, Vector3(0.09, 0.17, 0.06), Vector3(1.49, 0.09, 1.49), GLASS)
	shape(lot, _cylinder, Vector3(0.09, 0.31, 0.06), Vector3(0.22, 0.25, 0.22), CREAM)
	for place in [Vector3(-1.19, 0, -1.13), Vector3(1.17, 0, -1.08), Vector3(-1.13, 0, 1.13)]:
		_tree(lot, place, 1.05, Color("#5da757"))
	box(lot, Vector3(0.99, 0.29, 1.01), Vector3(0.80, 0.10, 0.30), Color("#c48557"))
	box(lot, Vector3(0.99, 0.42, 0.88), Vector3(0.80, 0.25, 0.07), Color("#c48557"))
	for x in [0.71, 1.28]:
		box(lot, Vector3(x, 0.13, 1.01), Vector3(0.09, 0.26, 0.22), INK)


func _window(lot: Node3D, at: Vector3, width: float, height: float) -> Node3D:
	var panel := Node3D.new()
	lot.add_child(panel)
	panel.position = at
	box(panel, Vector3.ZERO, Vector3(width, height, 0.065), CREAM)
	box(panel, Vector3(0, 0, 0.038), Vector3(width - 0.08, height - 0.08, 0.026), INK)
	box(panel, Vector3(0.03, 0.02, 0.057), Vector3(width - 0.16, height - 0.14, 0.014), GLASS)
	return panel


func _tree(parent: Node3D, at: Vector3, size: float, leaf: Color) -> void:
	shape(parent, _cylinder, at + Vector3(0, 0.28, 0) * size, Vector3(0.16, 0.58, 0.16) * size, Color("#9c7454"))
	shape(parent, _ball, at + Vector3(0, 0.85, 0) * size, Vector3(0.90, 1, 0.88) * size, leaf)
	shape(parent, _ball, at + Vector3(0.26, 0.64, 0.04) * size, Vector3(0.59, 0.63, 0.57) * size, leaf.lightened(0.20))
	shape(parent, _ball, at + Vector3(-0.24, 0.71, 0.11) * size, Vector3(0.63, 0.67, 0.63) * size, leaf.darkened(0.1))


func _parcel(parent: Node3D, at: Vector3, size: float) -> void:
	box(parent, at, Vector3.ONE * size, GOLD)
	box(parent, at + Vector3(0, size / 2, 0), Vector3(0.23, 0.027, 1.0) * size, CREAM)


func _barrier(parent: Node3D, at: Vector3) -> void:
	for side in [-1, 1]:
		box(parent, at + Vector3(side * 0.56, 0.30, 0), Vector3(0.14, 0.65, 0.15), Color("#809887"))
	box(parent, at + Vector3(0, 0.47, 0), Vector3(1.31, 0.23, 0.13), CREAM)
	for stripe in [-1, 0, 1]:
		box(parent, at + Vector3(0.39 * stripe, 0.47, 0.067), Vector3(0.20, 0.19, 0.02), Color("#ecb361"))


## Builds the landmark of [param kind] on a lot at [param center], its front facing [param toward].
func landmark(parent: Node3D, kind: String, center: Vector3, toward: Vector3) -> void:
	var lot := Node3D.new()
	parent.add_child(lot)
	lot.position = center
	lot.rotation.y = snappedf(atan2(toward.x - center.x, toward.z - center.z), PI / 2.0)
	match kind:
		"park":
			_playground(lot)
		"florist":
			_florist(lot)
		"bakery":
			_bakery(lot)
		"cafe":
			_cafe(lot)
		"market":
			_market(lot)
		"plaza":
			_plaza(lot)
		"mansion":
			_mansion(lot)
		"warehouse":
			_warehouse(lot)
		"pier":
			_pier(lot)
		"lighthouse":
			_lighthouse(lot)
		"school":
			_school(lot)
		"clinic":
			_clinic(lot)
		"factory":
			_factory(lot, Color("#aaaad4"), Color("#757dac"))
			for puff in 3:
				shape(lot, _ball, Vector3(-0.92 + puff * 0.18, 2.35 + puff * 0.32, -0.71),
					Vector3.ONE * (0.34 + puff * 0.1), Color("#e9edf0"))
		_:
			_house(lot, Color("#f2e29e"), Color("#64a8a4"))


func _playground(lot: Node3D) -> void:
	box(lot, Vector3(0, 0.02, 0), Vector3(2.9, 0.05, 2.7), Color("#8fcb6e"))
	shape(lot, _cylinder, Vector3(-0.75, 0.06, 0.55), Vector3(1.15, 0.06, 1.15), Color("#f1d9a0"))
	box(lot, Vector3(0.55, 0.5, -0.55), Vector3(0.55, 1.0, 0.55), Color("#e7724f"))
	box(lot, Vector3(0.55, 1.03, -0.55), Vector3(0.65, 0.07, 0.65), Color("#ffbf54"))
	box(lot, Vector3(0.55, 0.55, 0.15), Vector3(0.36, 0.06, 1.2), Color("#4fb3d9")).rotation.x = 0.72
	for x in [-1.05, -0.35]:
		box(lot, Vector3(x, 0.55, -0.75), Vector3(0.07, 1.1, 0.07), INK)
	box(lot, Vector3(-0.7, 1.1, -0.75), Vector3(0.85, 0.07, 0.07), INK)
	for x in [-0.88, -0.52]:
		box(lot, Vector3(x, 0.72, -0.75), Vector3(0.02, 0.7, 0.02), CREAM)
		box(lot, Vector3(x, 0.36, -0.75), Vector3(0.22, 0.04, 0.14), Color("#e7724f"))
	_tree(lot, Vector3(1.15, 0, 1.0), 0.85, Color("#5da757"))
	_tree(lot, Vector3(-1.2, 0, -1.15), 0.75, Color("#159b77"))
	box(lot, Vector3(0.6, 0.18, 1.05), Vector3(0.75, 0.08, 0.26), Color("#c48557"))


func _florist(lot: Node3D) -> void:
	_shop(lot, Color("#f7c6d9"), Color("#d9668f"), 1.35)
	var petals := [Color("#ff6f91"), Color("#ffd166"), Color("#c77dff"), Color("#ff9f1c")]
	for index in 7:
		var at := Vector3(-1.05 + index * 0.35, 0, 1.18)
		box(lot, at + Vector3(0, 0.11, 0), Vector3(0.24, 0.22, 0.24), Color("#b36a45"))
		shape(lot, _ball, at + Vector3(0, 0.33, 0), Vector3(0.26, 0.2, 0.26), Color("#4f9d5a"))
		shape(lot, _ball, at + Vector3(0, 0.45, 0), Vector3.ONE * 0.15, petals[index % petals.size()])
	for side in [-1.35, 1.35]:
		for row in 3:
			shape(lot, _ball, Vector3(side, 0.18, -0.8 + row * 0.55), Vector3.ONE * 0.22,
				petals[(row + 1) % petals.size()])


func _bakery(lot: Node3D) -> void:
	_shop(lot, Color("#f3d9b1"), Color("#a8643c"), 1.35)
	box(lot, Vector3(0.7, 1.75, -0.55), Vector3(0.3, 0.75, 0.3), Color("#9b5b3a"))
	shape(lot, _ball, Vector3(0.7, 2.25, -0.55), Vector3.ONE * 0.28, Color("#eef0f2"))
	var bread := shape(lot, _ball, Vector3(0, 1.72, 0.62), Vector3(0.85, 0.36, 0.32), Color("#d9913f"))
	bread.rotation.z = 0.1
	for x in [-0.22, 0.0, 0.22]:
		box(lot, Vector3(x, 1.86, 0.62), Vector3(0.05, 0.05, 0.34), Color("#f6d49a"))


func _cafe(lot: Node3D) -> void:
	_shop(lot, Color("#8cd3bd"), Color("#429d90"), 1.35)
	for x in [-0.75, 0.75]:
		var at := Vector3(x, 0, 1.15)
		shape(lot, _cylinder, at + Vector3(0, 0.28, 0), Vector3(0.44, 0.04, 0.44), CREAM)
		shape(lot, _cylinder, at + Vector3(0, 0.14, 0), Vector3(0.06, 0.28, 0.06), INK)
		shape(lot, _cylinder, at + Vector3(0, 0.62, 0), Vector3(0.035, 0.62, 0.035), INK)
		var umbrella := shape(lot, _roof, at + Vector3(0, 0.98, 0), Vector3(0.95, 0.3, 0.95), Color("#e7724f"))
		umbrella.rotation.y = PI / 4
		for side in [-0.3, 0.3]:
			box(lot, at + Vector3(side, 0.14, 0), Vector3(0.16, 0.28, 0.16), Color("#c48557"))


func _market(lot: Node3D) -> void:
	box(lot, Vector3(0, 0.02, 0), Vector3(2.8, 0.05, 2.6), Color("#e8d6ad"))
	var canopies := [Color("#e7724f"), Color("#4fb3d9"), Color("#ffbf54")]
	var produce := [Color("#ff6f61"), Color("#8bc34a"), Color("#ffb347")]
	for index in 3:
		var at := Vector3(-0.9 + index * 0.9, 0, 0.1 - (index % 2) * 0.5)
		box(lot, at + Vector3(0, 0.3, 0), Vector3(0.72, 0.6, 0.5), Color("#b58157"))
		for x in [-0.32, 0.32]:
			box(lot, at + Vector3(x, 0.65, 0), Vector3(0.05, 1.3, 0.05), INK)
		var roof := shape(lot, _roof, at + Vector3(0, 1.38, 0), Vector3(0.86, 0.28, 0.7), canopies[index])
		roof.rotation.y = PI / 2
		for item in 3:
			shape(lot, _ball, at + Vector3(-0.22 + item * 0.22, 0.66, 0.1), Vector3.ONE * 0.18, produce[(index + item) % 3])
	for crate in 3:
		_parcel(lot, Vector3(1.05, 0.12 + crate * 0.22, 1.0), 0.22)


func _plaza(lot: Node3D) -> void:
	box(lot, Vector3(0, 0.02, 0), Vector3(2.9, 0.05, 2.7), Color("#ddd3c0"))
	shape(lot, _cylinder, Vector3(0, 0.15, 0), Vector3(1.4, 0.24, 1.4), CURB)
	shape(lot, _cylinder, Vector3(0, 0.26, 0), Vector3(1.2, 0.06, 1.2), GLASS)
	shape(lot, _cylinder, Vector3(0, 0.55, 0), Vector3(0.18, 0.6, 0.18), CREAM)
	shape(lot, _ball, Vector3(0, 0.95, 0), Vector3(0.5, 0.3, 0.5), GLASS.lightened(0.3))
	for corner in [Vector3(-1.15, 0, -1.05), Vector3(1.15, 0, -1.05), Vector3(-1.15, 0, 1.05), Vector3(1.15, 0, 1.05)]:
		shape(lot, _cylinder, corner + Vector3(0, 0.6, 0), Vector3(0.06, 1.2, 0.06), INK)
		shape(lot, _ball, corner + Vector3(0, 1.25, 0), Vector3.ONE * 0.2, GOLD)
	for x in [-0.75, 0.75]:
		box(lot, Vector3(x, 0.2, 1.05), Vector3(0.7, 0.08, 0.24), Color("#c48557"))


func _mansion(lot: Node3D) -> void:
	box(lot, Vector3(0, 0.75, -0.25), Vector3(2.5, 1.5, 1.6), Color("#f6f1e4"))
	shape(lot, _roof, Vector3(0, 1.82, -0.25), Vector3(2.75, 0.65, 1.85), Color("#5c6fa8"))
	box(lot, Vector3(0, 1.05, 0.68), Vector3(1.4, 0.12, 0.42), CREAM)
	for x in [-0.55, -0.18, 0.18, 0.55]:
		shape(lot, _cylinder, Vector3(x, 0.5, 0.78), Vector3(0.14, 1.0, 0.14), CREAM)
	box(lot, Vector3(0, 0.38, 0.56), Vector3(0.42, 0.76, 0.05), GOLD.darkened(0.2))
	for x in [-0.95, 0.95]:
		_window(lot, Vector3(x, 0.95, 0.56), 0.4, 0.5)
	box(lot, Vector3(0, 0.03, 1.15), Vector3(0.6, 0.06, 0.8), Color("#c94f5d"))
	_tree(lot, Vector3(-1.25, 0, 1.1), 0.6, Color("#159b77"))
	_tree(lot, Vector3(1.25, 0, 1.1), 0.6, Color("#159b77"))


func _warehouse(lot: Node3D) -> void:
	box(lot, Vector3(0, 0.7, -0.25), Vector3(2.7, 1.4, 1.8), Color("#a6c1d8"))
	shape(lot, _cylinder, Vector3(0, 1.4, -0.25), Vector3(1.8, 2.7, 1.0), Color("#689ba9")).rotation.z = PI / 2
	for x in [-0.65, 0.65]:
		box(lot, Vector3(x, 0.5, 0.66), Vector3(0.95, 1.0, 0.05), Color("#e9edf0"))
		for stripe in 5:
			box(lot, Vector3(x, 0.12 + stripe * 0.19, 0.69), Vector3(0.9, 0.03, 0.02), Color("#9aa8b5"))
	for at in [Vector3(-0.9, 0, 1.2), Vector3(0.2, 0, 1.25), Vector3(1.0, 0, 1.1)]:
		box(lot, at + Vector3(0, 0.05, 0), Vector3(0.6, 0.1, 0.6), Color("#c48557"))
		_parcel(lot, at + Vector3(-0.12, 0.25, 0), 0.28)
		_parcel(lot, at + Vector3(0.15, 0.22, 0.08), 0.22)


func _pier(lot: Node3D) -> void:
	box(lot, Vector3(0, 0.02, 0), Vector3(2.9, 0.05, 2.7), Color("#c9b48a"))
	for x in [-0.9, 0.9]:
		box(lot, Vector3(x, 0.12, -0.2), Vector3(0.7, 0.14, 2.2), Color("#a8794f"))
		for z in [-1.1, 0.0, 1.0]:
			shape(lot, _cylinder, Vector3(x, 0.2, z - 0.2), Vector3(0.12, 0.4, 0.12), Color("#7a5537"))
	var hull := shape(lot, _ball, Vector3(0, 0.22, -0.4), Vector3(0.7, 0.32, 1.6), Color("#e7724f"))
	hull.rotation.x = 0.05
	box(lot, Vector3(0, 0.46, -0.25), Vector3(0.48, 0.32, 0.6), CREAM)
	shape(lot, _cylinder, Vector3(0, 0.85, -0.25), Vector3(0.1, 0.5, 0.1), INK)
	box(lot, Vector3(-0.9, 0.55, 1.05), Vector3(0.55, 0.6, 0.4), Color("#4fb3d9"))
	_parcel(lot, Vector3(0.9, 0.3, 0.9), 0.26)
	_parcel(lot, Vector3(0.9, 0.52, 0.9), 0.2)


func _lighthouse(lot: Node3D) -> void:
	box(lot, Vector3(0, 0.02, 0), Vector3(2.9, 0.05, 2.7), Color("#d8c58a"))
	for ring in 4:
		var color := Color("#f4f1ea") if ring % 2 == 0 else Color("#d9534f")
		shape(lot, _cylinder, Vector3(0, 0.35 + ring * 0.55, -0.2), Vector3(0.95 - ring * 0.1, 0.56, 0.95 - ring * 0.1), color)
	shape(lot, _cylinder, Vector3(0, 2.62, -0.2), Vector3(0.62, 0.42, 0.62), GLASS.lightened(0.2))
	shape(lot, _ball, Vector3(0, 2.62, -0.2), Vector3.ONE * 0.32, GOLD)
	shape(lot, _roof, Vector3(0, 3.0, -0.2), Vector3(0.8, 0.4, 0.8), Color("#294653"))
	box(lot, Vector3(0.95, 0.3, 0.85), Vector3(0.8, 0.6, 0.7), CREAM)
	shape(lot, _roof, Vector3(0.95, 0.75, 0.85), Vector3(0.95, 0.3, 0.8), Color("#d9534f"))
	for rock in 3:
		shape(lot, _ball, Vector3(-1.0 + rock * 0.35, 0.1, 1.0), Vector3(0.4, 0.22, 0.32), Color("#9aa3a8"))


func _school(lot: Node3D) -> void:
	box(lot, Vector3(0, 0.62, -0.45), Vector3(2.6, 1.24, 1.2), Color("#f2c46d"))
	shape(lot, _roof, Vector3(0, 1.48, -0.45), Vector3(2.8, 0.48, 1.4), Color("#c0504d"))
	box(lot, Vector3(0, 1.55, 0.2), Vector3(0.5, 0.5, 0.12), CREAM)
	shape(lot, _cylinder, Vector3(0, 1.55, 0.27), Vector3(0.32, 0.04, 0.32), INK).rotation.x = PI / 2
	for x in [-0.9, -0.45, 0.45, 0.9]:
		_window(lot, Vector3(x, 0.72, 0.16), 0.3, 0.36)
	box(lot, Vector3(0, 0.36, 0.17), Vector3(0.36, 0.72, 0.05), INK)
	box(lot, Vector3(0, 0.02, 0.95), Vector3(2.6, 0.05, 0.9), Color("#d26a4c"))
	shape(lot, _cylinder, Vector3(1.15, 0.75, 1.0), Vector3(0.05, 1.5, 0.05), INK)
	box(lot, Vector3(1.38, 1.32, 1.0), Vector3(0.42, 0.28, 0.03), Color("#4fb3d9"))
	shape(lot, _ball, Vector3(-0.8, 0.14, 0.95), Vector3.ONE * 0.26, CREAM)


func _clinic(lot: Node3D) -> void:
	box(lot, Vector3(0, 0.85, -0.3), Vector3(2.4, 1.7, 1.5), Color("#f4f7f8"))
	box(lot, Vector3(0, 1.74, -0.3), Vector3(2.5, 0.1, 1.6), Color("#9fc9d6"))
	for x in [-0.75, 0.75]:
		_window(lot, Vector3(x, 1.15, 0.46), 0.42, 0.42)
	box(lot, Vector3(0, 0.42, 0.47), Vector3(0.6, 0.84, 0.05), GLASS)
	box(lot, Vector3(0, 1.3, 0.5), Vector3(0.5, 0.16, 0.05), Color("#d9534f"))
	box(lot, Vector3(0, 1.3, 0.5), Vector3(0.16, 0.5, 0.05), Color("#d9534f"))
	box(lot, Vector3(0, 0.03, 1.05), Vector3(0.8, 0.06, 0.9), CURB)
	_tree(lot, Vector3(-1.15, 0, 1.05), 0.55, Color("#5da757"))
	_tree(lot, Vector3(1.15, 0, 1.05), 0.55, Color("#5da757"))
