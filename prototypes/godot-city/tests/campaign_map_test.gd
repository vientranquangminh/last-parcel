extends SceneTree

const MAP := preload("res://campaign_map.tscn")

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var map_view := MAP.instantiate()
	root.add_child(map_view)
	var snapshot := {
		"district": 0, "depot": "depot", "depotLabel": "Depot", "van": "bicycle",
		"depotSkin": false, "scooterSkin": false, "interactive": true, "minutes": 20.0,
		"nodes": {
			"depot": {"x": 0.16, "y": 0.76, "district": 0},
			"center": {"x": 0.66, "y": 0.48, "district": 0},
			"square": {"x": 0.38, "y": 0.48, "district": 1},
		},
		"roads": [
			{"from": "depot", "to": "center", "closed": false, "label": ""},
			{"from": "center", "to": "square", "closed": false, "label": ""},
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

	var initial_bounds: Array = map_view.bounds.duplicate()
	var initial_route_count: int = map_view.route.get_child_count()
	snapshot.segments.append({"from": "center", "to": "square", "start": 20.0, "end": 28.0})
	map_view.set_scene(snapshot)
	await process_frame
	_expect(map_view.land.get_child_count() == initial_meshes and map_view.bounds == initial_bounds,
		"A selection cannot expand the planning map into an unopened district.")
	_expect(map_view.route.get_child_count() == initial_route_count,
		"A stale segment through a locked district is not drawn in planning.")

	snapshot.interactive = false
	map_view.set_scene(snapshot)
	await process_frame
	_expect(map_view.land.get_child_count() > initial_meshes and map_view.bounds != initial_bounds,
		"A legacy dispatched route gets terrain under its saved roads.")

	snapshot.interactive = true
	snapshot.district = 1
	snapshot.orders.append({"id": "delivery-2", "at": "square", "label": "Market", "number": 2, "late": true})
	map_view.set_scene(snapshot)
	await process_frame
	_expect(map_view.land.get_child_count() > initial_meshes, "Unlocking a district adds geometry.")
	_expect(map_view.markers.size() == 3, "The new offer has a map marker.")
	_expect(map_view.markers[2].control.text == "2", "The new stop retains the campaign order.")
	print("Campaign map checks finished with %d failures." % failures)
	quit(1 if failures else 0)


func _expect(passed: bool, description: String) -> void:
	if not passed:
		failures += 1
		push_error(description)
