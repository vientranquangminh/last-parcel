extends Control
## A customer's reaction that pops up where a parcel was delivered.

const LIFETIME := 2.2
const FACES := {
	"happy": Color("#ffd166"),
	"satisfied": Color("#a8e6a1"),
	"angry": Color("#ff7b6b"),
	"thumb": Color("#a8e6a1"),
	"damaged": Color("#ffad82"),
}
const INK := Color("#294653")
const CONFETTI := [Color("#ff6f91"), Color("#4fb3d9"), Color("#ffbf54"), Color("#8bc34a")]

var mood := "satisfied"
var coins := 0
var age := 0.0
var font: Font


func _init() -> void:
	custom_minimum_size = Vector2(76, 92)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	age += delta
	if age >= LIFETIME:
		queue_free()
		return
	modulate.a = clampf((LIFETIME - age) / 0.5, 0.0, 1.0)
	queue_redraw()


## Returns how far the bubble has risen, in pixels.
func rise() -> float:
	return minf(age, 1.2) * 22.0


func _draw() -> void:
	var pop := minf(age / 0.25, 1.0)
	var bounce := 1.0 + 0.25 * sin(minf(age / 0.35, 1.0) * PI)
	var radius := 20.0 * pop * bounce
	var center := Vector2(size.x / 2.0, 34.0)
	if mood in ["happy", "thumb"]:
		for index in 10:
			var angle := TAU * index / 10.0 + age
			var reach := 26.0 + age * 30.0
			var spot := center + Vector2(cos(angle), sin(angle)) * reach
			draw_rect(Rect2(spot, Vector2(5, 5)), CONFETTI[index % CONFETTI.size()])
	elif mood == "angry":
		for side in [-1.0, 1.0]:
			var base := center + Vector2(side * 14.0, -radius - 2.0)
			var wave := sin(age * 12.0) * 3.0
			draw_line(base, base + Vector2(wave, -10), Color("#d0d6db"), 3.0)
			draw_line(base + Vector2(wave, -10), base + Vector2(-wave, -18), Color("#d0d6db"), 3.0)
	draw_circle(center, radius + 2.5, INK)
	draw_circle(center, radius, FACES.get(mood, FACES.satisfied))
	if pop < 1.0:
		return
	if mood == "thumb":
		var thumb := PackedVector2Array()
		for point in [Vector2(-6, -2), Vector2(-1, -5), Vector2(2, -13), Vector2(6, -13),
				Vector2(7, -10), Vector2(5, -4), Vector2(13, -4), Vector2(14, 0),
				Vector2(10, 9), Vector2(-6, 9)]:
			thumb.append(center + point)
		draw_colored_polygon(thumb, INK)
		draw_rect(Rect2(center + Vector2(-12, -2), Vector2(4, 11)), INK)
		return
	if mood == "damaged":
		draw_rect(Rect2(center - Vector2(11, 9), Vector2(22, 18)), INK, false, 2.6)
		draw_polyline(PackedVector2Array([center + Vector2(2, -9), center + Vector2(-3, -1),
			center + Vector2(3, 2), center + Vector2(-1, 9)]), INK, 2.6)
		return
	var eye := radius * 0.32
	for side in [-1.0, 1.0]:
		draw_circle(center + Vector2(side * eye, -radius * 0.18), radius * 0.1, INK)
		if mood == "angry":
			var brow := center + Vector2(side * eye, -radius * 0.42)
			draw_line(brow + Vector2(-side * 5, -3), brow + Vector2(side * 5, 2), INK, 2.5)
	var mouth := center + Vector2(0, radius * 0.22)
	match mood:
		"happy":
			draw_arc(mouth - Vector2(0, radius * 0.12), radius * 0.42, 0.25, PI - 0.25, 12, INK, 3.0)
		"angry":
			draw_arc(mouth + Vector2(0, radius * 0.3), radius * 0.36, PI + 0.4, TAU - 0.4, 12, INK, 3.0)
		_:
			draw_line(mouth + Vector2(-radius * 0.3, 0), mouth + Vector2(radius * 0.3, 0), INK, 3.0)
	if font != null and coins != 0:
		var text := ("+%d" % coins) if coins > 0 else str(coins)
		var color := Color("#2e7d32") if coins > 0 else Color("#c62828")
		draw_string_outline(font, Vector2(0, 84), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, 5, Color.WHITE)
		draw_string(font, Vector2(0, 84), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, color)
