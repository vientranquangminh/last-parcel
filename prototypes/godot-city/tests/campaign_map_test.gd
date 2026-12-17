extends SceneTree

const MAP := preload("res://campaign_map.tscn")

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var preview := SubViewport.new()
	preview.size = Vector2i(360, 290)
	root.add_child(preview)
	var map_view := MAP.instantiate()
	preview.add_child(map_view)
	var snapshot := {
		"district": 0, "depot": "depot", "depotLabel": "Depot", "van": "bicycle",
		"depotSkin": false, "scooterSkin": false, "interactive": true, "minutes": 20.0,
		"nodes": {
			"depot": {"x": 0.16, "y": 0.76, "district": 0},
			"center": {"x": 0.66, "y": 0.48, "district": 0},
			"park": {"x": 0.47, "y": 0.30, "district": 0},
			"south": {"x": 0.47, "y": 0.76, "district": 0},
			"square": {"x": 0.38, "y": 0.48, "district": 1},
			"west": {"x": 0.16, "y": 0.48, "district": 1},
		},
		"roads": [
			{"from": "depot", "to": "center", "closed": false, "label": ""},
			{"from": "center", "to": "square", "closed": false, "label": ""},
			{"from": "depot", "to": "west", "closed": false, "label": ""},
			{"from": "square", "to": "west", "closed": false, "label": ""},
		],
		"orders": [
			{"id": "delivery-1", "at": "center", "label": "Bakery", "number": 1, "late": false},
		],
		"segments": [
			{"from": "depot", "to": "center", "start": 0.0, "end": 8.0},
			{"from": "center", "to": "depot", "start": 12.0, "end": 20.0},
		],
	}
	map_view.set_scene(snapshot)
	await process_frame
	var initial_meshes: int = map_view.land.get_child_count()
	_expect(map_view.markers.size() == 2, "The depot and the campaign order have markers.")
	_expect(map_view.markers[1].control.text == "1", "The campaign controls the stop order.")
	_expect(map_view.route.get_child_count() > 0, "The planned route is drawn.")
	map_view.progress = 0.5
	await process_frame
	await process_frame
	_expect(map_view.vehicle.position.is_equal_approx(map_view._point("center")),
		"The vehicle stays at the address during service time.")

	snapshot.van = "carrot"
	snapshot.cargoLabel = "2/2"
	snapshot.reloadLabel = "Reload here"
	map_view.set_scene(snapshot)
	await process_frame
	_expect(map_view.vehicle.find_children("*", "MeshInstance3D", true, false).any(func(part):
		return part.mesh is CylinderMesh and is_equal_approx(part.mesh.top_radius, 0.11)),
		"The Carrot Courier has its tapered body.")
	_expect(map_view.markers.any(func(marker): return marker.get("cargo", false) and marker.control.text == "2/2"), "The cargo counter is attached to the courier.")
	_expect(map_view.markers.any(func(marker): return marker.get("reload", false) and marker.control.text == "Reload here"), "The depot shows the reload cue.")
	snapshot.cargoLabel = "0/2"
	snapshot.erase("reloadLabel")
	snapshot.van = "bicycle"
	map_view.set_scene(snapshot)
	await process_frame
	_expect(map_view.markers.any(func(marker): return marker.get("cargo", false) and marker.control.text == "0/2"), "Empty cargo is shown before reloading.")
	snapshot.erase("cargoLabel")

	var frog: Node3D = map_view.art.courier("frog", false)
	var frog_body := frog.get_node("Look") as Node3D
	map_view.art.animate_courier(frog, true, 120, false)
	_expect(frog_body.position.y > 0.1, "The frog hops while driving.")
	map_view.art.animate_courier(frog, false, 2420, false)
	var eyes := frog_body.get_node("Eyes") as Node3D
	_expect(eyes.scale.y < 0.2, "The frog blinks at a stop.")
	frog.set_meta("delivered_at", 2000)
	map_view.art.animate_courier(frog, false, 2300, false)
	var tongue := frog_body.get_node("Tongue") as MeshInstance3D
	_expect(tongue.visible, "The frog flicks its tongue after delivery.")
	map_view.art.animate_courier(frog, true, 2300, true)
	_expect(not tongue.visible and frog_body.position.is_zero_approx()
		and eyes.scale.is_equal_approx(Vector3.ONE), "Reduced motion leaves the frog still.")
	frog.free()
	var toaster: Node3D = map_view.art.courier("toaster", false)
	toaster.set_meta("delivered_at", 2000)
	map_view.art.animate_courier(toaster, false, 2300, false)
	var toast := toaster.get_node("Look/Toast") as Node3D
	_expect(toast.position.y > 1.4, "Toast pops up after a delivery.")
	toaster.free()

	snapshot.district = 1
	snapshot.orders.append({"id": "delivery-2", "at": "square", "label": "Market", "number": 2, "late": true})
	map_view.set_scene(snapshot)
	await process_frame
	_expect(map_view.land.get_child_count() > initial_meshes, "Unlocking a district adds geometry.")
	_expect(map_view.markers.size() == 3, "The new offer has a map marker.")
	_expect(map_view.markers[2].control.text == "2", "The new stop retains the campaign order.")

	snapshot.district = 0
	snapshot.orders.pop_back()
	snapshot.segments = [
		{"from": "depot", "to": "center", "start": 0.0, "end": 4.0},
		{"from": "center", "to": "square", "start": 4.0, "end": 7.0},
		{"from": "square", "to": "center", "start": 7.0, "end": 10.0},
		{"from": "center", "to": "depot", "start": 10.0, "end": 13.0},
		{"from": "depot", "to": "west", "start": 13.0, "end": 16.0},
		{"from": "west", "to": "depot", "start": 16.0, "end": 20.0},
	]
	map_view.set_scene(snapshot)
	var rendered_roads: Array = JSON.parse_string(map_view.layout_key)[2]
	_expect(rendered_roads.size() == 3, "Locked transit shows only the streets used by the route.")
	_expect(map_view.land.get_child_count() > initial_meshes,
		"Locked transit has an island base and connected bridge geometry.")
	var single_route: int = map_view.route.get_child_count()
	snapshot.helper = {"van": "scooter", "minutes": 16.0, "segments": [
		{"from": "depot", "to": "west", "start": 0.0, "end": 8.0},
		{"from": "west", "to": "depot", "start": 8.0, "end": 16.0},
	]}
	snapshot.orders.append({"id": "delivery-3", "at": "west", "label": "Cafe", "number": 0, "auto": 1, "late": false})
	map_view.set_scene(snapshot)
	await process_frame
	_expect(is_instance_valid(map_view.helper_vehicle), "An auto-dispatched vehicle is drawn.")
	_expect(map_view.route.get_child_count() > single_route, "The auto route is drawn beside the manual route.")
	_expect(map_view.markers.any(func(marker): return marker.control.text == "A1"),
		"Auto-dispatched stops are labelled.")
	map_view.progress = 0.5
	await process_frame
	_expect(map_view.helper_vehicle.position.is_equal_approx(map_view._point("west")),
		"The auto vehicle follows its own timeline.")
	map_view.progress = null
	snapshot.erase("helper")
	snapshot.orders.pop_back()
	map_view.set_scene(snapshot)
	await process_frame
	_expect(not is_instance_valid(map_view.helper_vehicle), "Removing the rule removes the auto vehicle.")
	snapshot.event = "rain"
	map_view.set_scene(snapshot)
	_expect(is_instance_valid(map_view.rain), "Rainy days show rain.")
	_expect(map_view.environment.background_color != map_view.WATER, "Rainy days darken the scene.")
	snapshot.event = ""
	map_view.set_scene(snapshot)
	_expect(map_view.rain == null, "Clear days stop the rain.")
	for model in ["rented", "scooter", "van", "truck"]:
		snapshot.van = model
		map_view.set_scene(snapshot)
		_expect(map_view.vehicle.get_node_or_null("Exhaust") is CPUParticles3D,
			"The %s puffs exhaust while it drives." % model)
	snapshot.van = "van"
	map_view.set_scene(snapshot)
	var plain := _descendants(map_view.land)
	snapshot.roads[0].project = true
	map_view.set_scene(snapshot)
	_expect(_descendants(map_view.land) > plain, "A built shortcut is drawn as a tree-lined greenway.")
	_expect(map_view.route.get_child_count() > 0, "The route stays drawn over a built shortcut.")
	var crossing_height: float = map_view._travel_point("park", "south", 0.49).y
	_expect(crossing_height > map_view._travel_point("center", "square", 0.5).y + 0.8,
		"The park shortcut clears the street below it.")
	_expect(map_view._travel_point("south", "park", 0.51).is_equal_approx(
		map_view._travel_point("park", "south", 0.49)), "Both travel directions share the overpass.")
	_expect(map_view._travel_point("park", "south", 0.0).is_equal_approx(map_view._point("park")),
		"The overpass begins at street level.")
	var home_bank: float = map_view._bank_exit(map_view._point("center"), map_view._point("square"), 0)
	var canal_bank: float = 1.0 - map_view._bank_exit(map_view._point("square"), map_view._point("center"), 1)
	_expect(home_bank > 0.0 and home_bank < canal_bank and canal_bank < 1.0,
		"Bridge rails occupy only the open water between the island banks.")
	for size in [Vector2i(320, 520), Vector2i(390, 290)]:
		preview.size = size
		await process_frame
		await process_frame
		var limits := Rect2(Vector2.ZERO, Vector2(size))
		for point: Vector3 in map_view.bounds:
			_expect(limits.has_point(map_view.camera.unproject_position(point)),
				"Route and land bounds stay inside the map after resizing.")
	var fit_size: float = map_view.camera.size
	var fit_position: Vector3 = map_view.camera.position
	map_view.pan_by(Vector2(80, 0))
	_expect(map_view.camera.position.is_equal_approx(fit_position), "The whole map cannot be dragged away.")
	map_view.camera_command("in")
	_expect(map_view.camera.size < fit_size, "Zooming in shows the map larger.")
	var zoomed: Vector3 = map_view.camera.position
	map_view.pan_by(Vector2(40, 0))
	_expect(not map_view.camera.position.is_equal_approx(zoomed), "A zoomed map can be dragged.")
	for step in 10:
		map_view.camera_command("in")
	_expect(is_equal_approx(map_view.view_zoom, map_view.MAX_ZOOM), "Zoom stops at the closest view.")
	map_view.camera_command("reset")
	var before_turn: Vector2 = map_view.camera.unproject_position(map_view._point("center")) \
		- map_view.camera.unproject_position(map_view._point("depot"))
	map_view.rotate_by(0.3)
	var after_turn: Vector2 = map_view.camera.unproject_position(map_view._point("center")) \
		- map_view.camera.unproject_position(map_view._point("depot"))
	_expect(angle_difference(before_turn.angle(), after_turn.angle()) > 0.05,
		"Twisting clockwise turns the map clockwise.")
	map_view.camera_command("reset")
	_expect(is_equal_approx(map_view.camera.size, fit_size) and map_view.camera.position.is_equal_approx(fit_position),
		"Reset returns to the fitted view.")
	preview.push_input(_touch(0, Vector2(150, 150), true))
	preview.push_input(_touch(1, Vector2(250, 150), true))
	preview.push_input(_drag(1, Vector2(330, 150), Vector2(80, 0)))
	_expect(map_view.view_zoom > 1.5, "Pinching out zooms in.")
	_expect(map_view.gesture_moved, "A pinch does not count as a marker tap.")
	var release_pose: Vector3 = map_view.camera.position
	var release_size: float = map_view.camera.size
	preview.push_input(_touch(1, Vector2(330, 150), false))
	preview.push_input(_drag(0, Vector2(151, 150), Vector2(-120, 0)))
	preview.push_input(_touch(0, Vector2(151, 150), false))
	_expect(map_view.camera.position.is_equal_approx(release_pose)
		and is_equal_approx(map_view.camera.size, release_size),
		"Lifting a finger ignores a leftover relative drag and holds the camera.")
	preview.push_input(_touch(0, Vector2(150, 150), true))
	_expect(not map_view.gesture_moved, "A new touch can tap a marker again.")
	preview.push_input(_touch(0, Vector2(150, 150), false))
	map_view.camera_command("reset")
	map_view.camera_command("in")
	map_view.camera_command("in")
	var middle := Vector2(preview.size) * 0.5 + Vector2(11, 8)
	var origin: Vector3 = map_view.camera.project_ray_origin(middle)
	var ray: Vector3 = map_view.camera.project_ray_normal(middle)
	var anchor := origin - ray * (origin.y / ray.y)
	preview.push_input(_touch(0, middle - Vector2(48, 0), true))
	preview.push_input(_touch(1, middle + Vector2(48, 0), true))
	preview.push_input(_drag(1, middle + Vector2(30, 0), Vector2(-18, 0)))
	var zoom_out_pose: Vector3 = map_view.camera.position
	preview.push_input(_touch(0, middle - Vector2(48, 0), false))
	preview.push_input(_touch(1, middle + Vector2(30, 0), false))
	_expect(map_view.camera.unproject_position(anchor).distance_to(middle - Vector2(9, 0)) < 0.5,
		"An off-centre zoom-out pinch follows the new midpoint.")
	_expect(map_view.camera.position.is_equal_approx(zoom_out_pose),
		"Releasing a zoom-out pinch keeps the camera in place.")
	map_view.camera_command("reset")
	var generic := _descendants(map_view.land)
	snapshot.nodes.center.landmark = "florist"
	snapshot.nodes.center.name = "Flower shop"
	map_view.set_scene(snapshot)
	await process_frame
	_expect(map_view.landmark_spots.size() == 1, "A named address gets its own landmark lot.")
	_expect(_descendants(map_view.land) != generic, "The landmark replaces a generic building.")
	var spot: Vector3 = map_view.landmark_spots[0].at
	_expect(map_view.show_name_at(map_view.camera.unproject_position(spot)) == "Flower shop",
		"Tapping a landmark shows its name.")
	_expect(is_instance_valid(map_view.name_chip), "The name appears as a chip on the map.")
	_expect(map_view.show_name_at(Vector2(2, 2)) == "", "Tapping open water names nothing.")
	snapshot.orders[0].arrive = 8.0
	snapshot.orders[0].mood = "happy"
	snapshot.orders[0].earned = 30
	map_view.set_scene(snapshot)
	map_view.progress = 0.1
	await process_frame
	_expect(map_view.reactions.is_empty(), "No reaction before the parcel arrives.")
	map_view.progress = 0.5
	await process_frame
	await process_frame
	_expect(map_view.reactions.size() == 1, "The customer reacts when the parcel arrives.")
	_expect(map_view.reactions[0].control.mood == "happy", "An early parcel makes the customer happy.")
	await process_frame
	_expect(map_view.reactions.size() == 1, "Each customer reacts once per journey.")
	map_view.progress = null
	await process_frame
	_expect(map_view.reacted.is_empty(), "A new journey can show the reactions again.")
	var angry: Control = map_view.react("angry", -6, spot)
	_expect(angry.coins == -6 and angry.mood == "angry", "A late parcel shows an angry customer and the refund.")
	snapshot.parked = "west"
	snapshot.segments = []
	snapshot.orders = [{"id": "done-1", "at": "center", "label": "", "number": 0, "late": false,
		"done": true, "arrive": 3.0, "mood": "satisfied", "earned": 20}]
	map_view.progress = 0.3
	map_view.set_scene(snapshot)
	await process_frame
	await process_frame
	_expect(map_view.vehicle.position.is_equal_approx(map_view._point("west")),
		"A courier between trips waits where it stopped.")
	_expect(map_view.markers.size() == 1, "A delivered order has no marker.")
	_expect(map_view.reactions.any(func(reaction): return reaction.control.mood == "satisfied"),
		"A delivered order still shows its customer's reaction.")
	snapshot.layout = {
		"positions": {"depot": [-4, 4], "center": [4, 4], "square": [4, -4], "west": [-4, -4]},
		"islands": [{"center": [0, 0], "size": [12, 12], "theme": 1, "grass": 3,
			"lots": [[0, 0], [0, 6.5]]}],
	}
	snapshot.nodes.west.landmark = "lighthouse"
	snapshot.nodes.west.name = "Lighthouse"
	snapshot.district = 1
	map_view.set_scene(snapshot)
	await process_frame
	_expect(map_view.islands.size() == 1, "A map with its own layout draws its own islands.")
	_expect(map_view._point("center").is_equal_approx(Vector3(4, 0.12, 4)),
		"Addresses sit where the map's layout puts them.")
	_expect(map_view.landmark_spots.size() == 2, "Each landmark of the new map gets a lot.")
	_expect(map_view.landmark_spots.any(func(spot): return spot.name == "Lighthouse"),
		"New landmark kinds are drawn and named.")

	preview.size = Vector2i(620, 320)
	snapshot.trial = true
	snapshot.trialRun = 12
	snapshot.nodes.center.site = [5, 4]
	snapshot.nodes.depot.site = [-4, 6]
	snapshot.roads[0].gate = true
	snapshot.minutes = 1.0
	snapshot.parked = "depot"
	snapshot.segments = []
	snapshot.trail = [{"from": "depot", "to": "center"}, {"from": "center", "to": "square"}]
	snapshot.orders = [{"id": "delivery-1", "at": "center", "label": "Bakery", "number": 0,
		"late": false}]
	map_view.progress = null
	map_view.set_scene(snapshot)
	await process_frame
	await process_frame
	var depot_screen: Vector2 = map_view.camera.unproject_position(map_view._point("depot"))
	var center_screen: Vector2 = map_view.camera.unproject_position(map_view._point("center"))
	var square_screen: Vector2 = map_view.camera.unproject_position(map_view._point("square"))
	_expect(is_equal_approx(depot_screen.y, center_screen.y) and is_equal_approx(center_screen.x, square_screen.x),
		"The landscape trial camera projects horizontal and vertical streets as a right angle.")
	map_view.camera_command("right")
	_expect(is_zero_approx(map_view.view_yaw), "Turning cannot skew the trial map.")
	_expect(map_view.markers[1].control.text == "Bakery", "Trial markers show the destination name.")
	_expect(is_equal_approx(map_view.markers[1].at.x, 5.0) and not is_equal_approx(map_view._point("center").x, 5.0),
		"The sign sits above the building while the courier still uses the curb.")
	_expect(map_view.markers[1].control.get_theme_font_size("font_size") == 13,
		"Named signs use the compact Trials size.")
	var paths := Node3D.new()
	map_view.add_child(paths)
	map_view.art.trial_walkway(paths, Vector3.ZERO, Vector3(3, 0, 0))
	map_view.art.trial_walkway(paths, Vector3.ZERO, Vector3(0, 0, 3))
	var horizontal: MeshInstance3D = paths.get_child(0)
	var vertical: MeshInstance3D = paths.get_child(1)
	_expect(is_equal_approx(horizontal.rotation.y, PI / 2.0) and is_zero_approx(vertical.rotation.y),
		"Walkways follow each building's curb direction.")
	_expect(horizontal.position.x - horizontal.scale.z * 0.5 >= 0.8,
		"The walkway starts outside the driving lane.")
	paths.queue_free()
	_expect(map_view.route.get_child_count() > 0, "The selected trial route appears before departure.")
	_expect(map_view.route_marks.size() > 2 and not map_view.route_marks.back().dash.visible,
		"Choosing a route starts revealing dashes from the depot.")
	map_view._process(0.26)
	var revealed: float = map_view.route_reveal
	map_view.set_scene(snapshot)
	_expect(is_equal_approx(map_view.route_reveal, revealed),
		"Repeated snapshots do not restart the drawing animation.")
	map_view._process(0.62)
	_expect(map_view.route_marks.back().dash.visible, "The last dash appears when the route finishes drawing.")
	snapshot.routeRevision = 1
	map_view.set_scene(snapshot)
	_expect(is_zero_approx(map_view.route_reveal), "A new selection redraws the route.")
	snapshot.reducedMotion = true
	map_view.set_scene(snapshot)
	_expect(is_equal_approx(map_view.route_reveal, 1.0), "Reduced motion displays the complete route immediately.")
	_expect(map_view.vehicle.position.is_equal_approx(map_view._point("depot")),
		"Previewing a trial route does not move the van.")
	_expect(map_view.markers[0].at.is_equal_approx(Vector3(-4, 1.74, 6)),
		"The depot sign follows its lot while the van uses the existing curb.")
	snapshot.segments = [{"from": "depot", "to": "center", "start": 0.0, "end": 1.0}]
	map_view.set_scene(snapshot)
	map_view.progress = 0.5
	await process_frame
	_expect(map_view.vehicle.position.is_equal_approx(map_view._point("depot").lerp(map_view._point("center"), 0.5)),
		"The live van position follows the active street, independently of the route preview.")
	_expect(not map_view.trail_head.is_empty(), "The street the van drives on can fade behind it.")
	var behind: Array = map_view.trail_head.filter(func(mark): return float(mark.fraction) < 0.3)
	var ahead: Array = map_view.trail_head.filter(func(mark): return float(mark.fraction) > 0.55)
	_expect(not behind.is_empty() and behind.all(func(mark): return not mark.dash.visible),
		"Dashes the van has passed disappear.")
	_expect(not ahead.is_empty() and ahead.all(func(mark): return mark.dash.visible),
		"Dashes ahead of the van stay on the road.")
	_expect(map_view.trail_fade(0.45, 0.5) > 0.0 and map_view.trail_fade(0.45, 0.5) < 1.0,
		"Dashes just behind the van fade out gradually.")

	var straight_segment: Dictionary = snapshot.segments[0]
	var preview_trail: Array = snapshot.trail
	var hand_segment := straight_segment.duplicate()
	hand_segment["stroke"] = [[-4.0, 6.0, 0.0], [0.0, 6.45, 0.5], [4.0, 6.0, 1.0]]
	hand_segment["strokeLength"] = 8.05
	snapshot.segments = [hand_segment]
	snapshot.trail = [hand_segment]
	map_view.set_scene(snapshot)
	map_view.progress = 0.5
	await process_frame
	_expect(map_view.vehicle.position.is_equal_approx(Vector3(0.0, 0.12, 6.45)),
		"The 3D courier follows the drawn bend instead of the road centerline.")
	snapshot.strokeParked = [0.0, 6.45]
	snapshot.segments = []
	map_view.progress = null
	map_view.set_scene(snapshot)
	_expect(map_view.vehicle.position.is_equal_approx(Vector3(0.0, 0.12, 6.45)),
		"A drawn-route wait keeps the courier at the exact stroke position.")
	snapshot.erase("strokeParked")
	snapshot.trail = preview_trail
	snapshot.segments = [straight_segment]
	map_view.progress = 0.5

	snapshot.orders[0].outcome = "early"
	snapshot.orders[0].done = true
	snapshot.roads[0].closed = true
	map_view.set_scene(snapshot)
	map_view.set_scene(snapshot)
	_expect(map_view.reactions.size() == 1 and map_view.reactions[0].control.mood == "thumb",
		"An early delivery displays a single thumbs-up animation across repeated snapshots.")
	_expect(is_instance_valid(map_view.gate_motion) and map_view.gate_closed,
		"Closing the marked trial road animates its existing gate.")
	snapshot.roughEvent = 1
	snapshot.roughDamage = true
	map_view.set_scene(snapshot)
	_expect(map_view.reactions.size() == 2 and map_view.reactions[1].control.mood == "damaged",
		"A rough-road damage event plays the broken crate animation.")
	_expect(map_view.reactions[1].follow_vehicle, "The damaged crate feedback follows the courier.")
	var edge_reaction: Control = map_view.react("thumb", 0, Vector3(100, 100, 0))
	await process_frame
	await process_frame
	var card := Rect2(edge_reaction.position, edge_reaction.size * edge_reaction.scale)
	_expect(Rect2(Vector2.ZERO, Vector2(preview.size)).encloses(card),
		"Trial reactions stay inside the map even when an address is at the edge.")
	snapshot.erase("trial")
	snapshot.nodes.depot.erase("site")
	snapshot.nodes.center.erase("site")
	snapshot.erase("layout")
	snapshot.district = 0
	map_view.set_scene(snapshot)
	_expect(map_view.islands == map_view.ISLANDS, "Maps without a layout keep the home town.")
	print("Campaign map checks finished with %d failures." % failures)
	quit(1 if failures else 0)


func _touch(index: int, at: Vector2, pressed: bool) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = pressed
	return event


func _drag(index: int, at: Vector2, relative: Vector2) -> InputEventScreenDrag:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = at
	event.relative = relative
	return event


func _descendants(node: Node) -> int:
	var total := node.get_child_count()
	for child in node.get_children():
		total += _descendants(child)
	return total


func _expect(passed: bool, description: String) -> void:
	if not passed:
		failures += 1
		push_error(description)
