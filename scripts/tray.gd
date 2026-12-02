class_name Tray
extends Node2D
## A tray that asks for `cap` marbles of one color. Origin = center.

var color_id := -1:
	set(v):
		color_id = v
		queue_redraw()
var cap := 3
var size := Vector2(190, 90):
	set(v):
		size = v
		queue_redraw()
var filled: Array = []   # Marble nodes (may still be flying in)
var closing := false


func room() -> int:
	if closing or color_id < 0:
		return 0
	return cap - filled.size()


func slot_pos(i: int) -> Vector2:
	var cell := size.x / cap
	return position + Vector2(-size.x / 2.0 + cell * (i + 0.5), 0)


func _draw() -> void:
	var rect := Rect2(-size / 2.0, size)
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(int(size.y * 0.3))
	sb.anti_aliasing = true
	sb.set_border_width_all(4)
	if color_id < 0:
		sb.bg_color = Color(1, 1, 1, 0.05)
		sb.border_color = Color(1, 1, 1, 0.15)
		draw_style_box(sb, rect)
		return
	var c := Palette.get_color(color_id)
	sb.bg_color = c.darkened(0.55)
	sb.border_color = c.lightened(0.15)
	sb.border_width_bottom = 9
	draw_style_box(sb, rect)
	var cell := size.x / cap
	for i in cap:
		var p := Vector2(-size.x / 2.0 + cell * (i + 0.5), 0)
		draw_circle(p, minf(cell, size.y) * 0.34, c.darkened(0.75))
		draw_arc(p, minf(cell, size.y) * 0.34, 0, TAU, 24, Color(c, 0.5), 2.0, true)
		if GameData.symbols_on:
			Palette.draw_symbol(self, p, minf(cell, size.y) * 0.15, color_id, Color(c, 0.45))
