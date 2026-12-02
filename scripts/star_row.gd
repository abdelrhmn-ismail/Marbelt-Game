class_name StarRow
extends Control
## Draws `total` stars in a row; the first `count` are gold, the rest dim.
## `shown` (0..total, fractional) is used to pop stars in one by one.

const GOLD := Color("#ffc93c")

var total := 3:
	set(v):
		total = v
		_resize()
var count := 3:
	set(v):
		count = v
		queue_redraw()
var shown := 3.0:
	set(v):
		shown = v
		queue_redraw()
var star_size := 30.0:
	set(v):
		star_size = v
		_resize()
var gap := 8.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resize()


func _resize() -> void:
	custom_minimum_size = Vector2(total * star_size * 2.0 + (total - 1) * gap, star_size * 2.0)
	queue_redraw()


func _draw() -> void:
	var w := total * star_size * 2.0 + (total - 1) * gap
	var x := (size.x - w) / 2.0 + star_size
	var y := size.y / 2.0
	for i in total:
		var c := Vector2(x + i * (star_size * 2.0 + gap), y)
		var grow := clampf(shown - i, 0.0, 1.0)   # 0 = not popped yet, 1 = full size
		draw_colored_polygon(Palette.star_points(c + Vector2(0, star_size * 0.1), star_size, star_size * 0.48), Color(0, 0, 0, 0.3))
		draw_colored_polygon(Palette.star_points(c, star_size, star_size * 0.48), Color(1, 1, 1, 0.14))
		if i < count and grow > 0.05:
			var s := star_size * (grow if grow < 1.0 else 1.0)
			draw_colored_polygon(Palette.star_points(c, s, s * 0.48), GOLD)
			draw_colored_polygon(Palette.star_points(c + Vector2(-s * 0.12, -s * 0.14), s * 0.45, s * 0.22), Color(1, 1, 1, 0.45))
