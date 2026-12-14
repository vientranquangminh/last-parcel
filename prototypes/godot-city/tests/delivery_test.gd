extends SceneTree

const GRAPH := preload("res://delivery.gd")
const CITY := preload("res://city.tscn")

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var city := CITY.instantiate()
	root.add_child(city)
	await process_frame
	var game: GRAPH = city.game
	_expect(game.roads.size() == 12, "Only the residential grid is built at startup.")
	_expect(game.offers().size() == 2, "Only residential addresses are offered.")
	_expect(not game.expand(), "Expansion requires coins.")
	_expect(game.shortest_path(GRAPH.DEPOT, Vector2i(3, 1)).is_empty(), "Locked areas are unreachable.")
	_expect(game.plan(["market"]).is_empty(), "Locked deliveries cannot be selected.")
	_expect(game.plan(["home", "home"]).is_empty(), "A delivery cannot appear twice in a route.")
	_expect(game.plan(["home", "bakery"])[1].pay == 7, "A late delivery pays half.")
	_expect(game.plan(["bakery", "home"])[0].pay == 14, "Changing stop order can meet the deadline.")

	city.hud.marker_buttons["bakery"].pressed.emit()
	city.hud.marker_buttons["home"].pressed.emit()
	city.hud.dispatch_button.pressed.emit()
	_expect(game.pending.size() == 2, "The scene dispatches the selected order.")
	_expect(not game.dispatch(["home"]), "A second dispatch cannot override a trip underway.")
	city.hud.dispatch_button.pressed.emit()
	_expect(game.coins == 26 and game.delivered == 2, "The skip button settles the trip once.")
	_expect(game.finish() == 0 and game.coins == 26, "Settlement cannot pay out twice.")

	city.hud.expand_button.pressed.emit()
	_expect(game.district_count == 2 and game.coins == 6, "Commercial expansion charges 20 coins.")
	_expect(game.roads.size() == 25, "Commercial expansion adds its streets and bridge.")
	_expect(game.shortest_path(GRAPH.DEPOT, Vector2i(3, 1)).size() == 4, "The commercial bridge connects to the depot.")
	_expect(game.shortest_path(GRAPH.DEPOT, Vector2i(5, 5)).is_empty(), "Industrial streets remain locked.")

	city.hud.marker_buttons["market"].pressed.emit()
	city.hud.marker_buttons["cafe"].pressed.emit()
	city.hud.dispatch_button.pressed.emit()
	city.hud.dispatch_button.pressed.emit()
	_expect(game.coins == 50, "The new commercial jobs fund the next district.")
	city.hud.expand_button.pressed.emit()
	_expect(game.district_count == 3 and game.coins == 0, "Industrial expansion charges 50 coins.")
	_expect(game.roads.size() == 38, "Industrial expansion adds its streets and bridge.")
	_expect(not game.can_expand(), "There are three districts.")
	_expect(not game.plan(["workshop", "warehouse"]).is_empty(), "Industrial offers are routable.")

	city.hud.marker_buttons["workshop"].pressed.emit()
	city.hud.dispatch_button.pressed.emit()
	city.ride.set_speed_scale(100)
	await create_timer(0.5).timeout
	_expect(game.pending.is_empty() and game.delivered == 5, "Driving the full route returns and settles automatically.")
	print("Delivery prototype checks finished with %d failures." % failures)
	quit(1 if failures else 0)


func _expect(passed: bool, description: String) -> void:
	if not passed:
		failures += 1
		push_error(description)
