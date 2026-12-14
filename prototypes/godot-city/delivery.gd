extends RefCounted
## One graph for rendering streets, offering deliveries, and routing the van.

const BLOCK := 5.4
const DISTRICTS := [
	{"name": "Khu dân cư", "origin": Vector2i(0, 0), "cost": 0, "color": Color("#80ba72")},
	{"name": "Phố thương mại", "origin": Vector2i(3, 0), "cost": 20, "color": Color("#68b9a3")},
	{"name": "Khu công nghiệp", "origin": Vector2i(3, 3), "cost": 50, "color": Color("#8fa8ce")},
]
const DEPOT := Vector2i(0, 1)
const ORDERS := [
	{"id": "home", "district": 0, "block": Vector2i(0, 0), "stop": Vector2i(1, 1),
		"name": "Nhà Hồng", "deadline": 8, "pay": 12, "color": Color("#e3796a")},
	{"id": "bakery", "district": 0, "block": Vector2i(1, 1), "stop": Vector2i(2, 2),
		"name": "Tiệm Bánh", "deadline": 3, "pay": 14, "color": Color("#e8ac4f")},
	{"id": "market", "district": 1, "block": Vector2i(0, 0), "stop": Vector2i(3, 1),
		"name": "Chợ Sáng", "deadline": 6, "pay": 20, "color": Color("#49af97")},
	{"id": "cafe", "district": 1, "block": Vector2i(1, 1), "stop": Vector2i(5, 2),
		"name": "Quán Cà Phê", "deadline": 11, "pay": 24, "color": Color("#e69265")},
	{"id": "workshop", "district": 2, "block": Vector2i(0, 0), "stop": Vector2i(3, 3),
		"name": "Xưởng Lắp Ráp", "deadline": 9, "pay": 28, "color": Color("#8a83c4")},
	{"id": "warehouse", "district": 2, "block": Vector2i(1, 1), "stop": Vector2i(5, 5),
		"name": "Kho Vận", "deadline": 15, "pay": 32, "color": Color("#639bc6")},
]

var district_count := 1
var coins := 0
var delivered := 0
var shifts := 0
var pending: Array[Dictionary] = []
var _served: Dictionary = {}
var roads: Array[Vector4i] = []
var _neighbors: Dictionary = {}


func _init() -> void:
	_build_graph()


static func world(node: Vector2i) -> Vector3:
	return Vector3(node.x * BLOCK, 0.12, node.y * BLOCK)


func offers() -> Array[Dictionary]:
	var available: Array[Dictionary] = []
	for order: Dictionary in ORDERS:
		if order.district < district_count and not _served.has(order.id):
			available.append(order)
	return available


func can_expand() -> bool:
	return pending.is_empty() and district_count < DISTRICTS.size() \
		and coins >= DISTRICTS[district_count].cost


func expand() -> bool:
	if not can_expand():
		return false
	coins -= DISTRICTS[district_count].cost
	district_count += 1
	_build_graph()
	return true


func shortest_path(start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	if not _neighbors.has(start) or not _neighbors.has(goal):
		return []
	var queue: Array[Vector2i] = [start]
	var previous: Dictionary = {start: start}
	var index := 0
	while index < queue.size():
		var current := queue[index]
		index += 1
		if current == goal:
			var path: Array[Vector2i] = [current]
			while current != start:
				current = previous[current]
				path.push_front(current)
			return path
		for next: Vector2i in _neighbors[current]:
			if not previous.has(next):
				previous[next] = current
				queue.append(next)
	return []


func plan(ids: Array[String]) -> Array[Dictionary]:
	var available := {}
	for order: Dictionary in offers():
		available[order.id] = order
	var stops: Array[Dictionary] = []
	var start := DEPOT
	var arrival := 0
	for id in ids:
		if not available.has(id):
			return []
		var order: Dictionary = available[id]
		var path := shortest_path(start, order.stop)
		if path.is_empty():
			return []
		arrival += path.size() - 1
		var on_time: bool = arrival <= order.deadline
		@warning_ignore("integer_division")
		var pay: int = order.pay if on_time else order.pay / 2
		stops.append({"order": order, "path": path, "arrival": arrival, "pay": pay, "on_time": on_time})
		available.erase(id)
		start = order.stop
		arrival += 1
	return stops


func dispatch(ids: Array[String]) -> bool:
	if not pending.is_empty():
		return false
	pending = plan(ids)
	return not pending.is_empty()


func finish() -> int:
	if pending.is_empty():
		return 0
	var earned := 0
	for stop: Dictionary in pending:
		earned += stop.pay
		_served[stop.order.id] = true
	delivered += pending.size()
	shifts += 1
	coins += earned
	pending.clear()
	# Once every address has been served, start a fresh rotation of offers.
	if offers().is_empty():
		_served.clear()
	return earned


func _build_graph() -> void:
	roads.clear()
	_neighbors.clear()
	for district in district_count:
		var origin: Vector2i = DISTRICTS[district].origin
		for y in 3:
			for x in 3:
				var from := origin + Vector2i(x, y)
				if x < 2:
					_link(from, from + Vector2i.RIGHT)
				if y < 2:
					_link(from, from + Vector2i.DOWN)
	if district_count >= 2:
		_link(Vector2i(2, 1), Vector2i(3, 1))
	if district_count >= 3:
		_link(Vector2i(4, 2), Vector2i(4, 3))


func _link(a: Vector2i, b: Vector2i) -> void:
	roads.append(Vector4i(a.x, a.y, b.x, b.y))
	if not _neighbors.has(a):
		_neighbors[a] = []
	if not _neighbors.has(b):
		_neighbors[b] = []
	_neighbors[a].append(b)
	_neighbors[b].append(a)
