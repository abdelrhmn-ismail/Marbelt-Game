class_name Crate
extends Node2D
## A crate full of marbles. Origin = center.

var colors: Array = []
var lock := 0
var mystery := false
var size := 120.0:
	set(v):
		size = v
		queue_redraw()
var is_front := false:
	set(v):
		is_front = v
		queue_redraw()
var locked_remaining := 0:
	set(v):
		locked_remaining = v
		queue_redraw()


func marble_radius() -> float:
	return size * 0.13


func marble_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var n := colors.size()
	var per_row := 3
	var rows := ceili(n / float(per_row))
	var cell := size * 0.28
	for i in n:
		var r := i / per_row
		var in_row := mini(per_row, n - r * per_row)
		var c := i % per_row
		out.append(Vector2((c - (in_row - 1) / 2.0) * cell, (r - (rows - 1) / 2.0) * cell))
	return out


func _draw() -> void:
	var s := size
	var rect := Rect2(-s / 2, -s / 2, s, s)
	var wood := Color("#e0a15a") if is_front else Color("#8a6a4c")
	var body := StyleBoxFlat.new()
	body.bg_color = wood.darkened(0.25)
	body.set_corner_radius_all(int(s * 0.16))
	body.border_color = wood.darkened(0.5)
	body.set_border_width_all(maxi(3, int(s * 0.04)))
	body.anti_aliasing = true
	draw_style_box(body, rect)
	var inner := StyleBoxFlat.new()
	inner.bg_color = wood.darkened(0.55)
	inner.set_corner_radius_all(int(s * 0.1))
	draw_style_box(inner, rect.grow(-s * 0.1))
	# rim highlight
	draw_line(Vector2(-s * 0.36, -s * 0.44), Vector2(s * 0.36, -s * 0.44), Color(1, 1, 1, 0.25), maxf(2.0, s * 0.025), true)

	var hidden := mystery and not is_front
	var pos := marble_positions()
	var r := marble_radius()
	for i in colors.size():
		if hidden:
			draw_circle(pos[i], r, Color("#5b5f7a"))
		else:
			var c := Palette.get_color(colors[i])
			if not is_front:
				c = c.darkened(0.35)
			Marble.paint(self, pos[i], r, c, colors[i])
	if hidden:
		_text("?", Vector2.ZERO, int(s * 0.45), Color.WHITE)

	if locked_remaining > 0:
		var shade := StyleBoxFlat.new()
		shade.bg_color = Color(0.05, 0.05, 0.12, 0.6)
		shade.set_corner_radius_all(int(s * 0.16))
		draw_style_box(shade, rect)
		var lw := s * 0.36
		draw_arc(Vector2(0, -s * 0.08), lw * 0.32, PI, TAU, 20, Color("#ffd84d"), s * 0.05, true)
		var lock_rect := Rect2(-lw / 2, -s * 0.08, lw, lw * 0.8)
		var lb := StyleBoxFlat.new()
		lb.bg_color = Color("#ffd84d")
		lb.set_corner_radius_all(int(s * 0.04))
		draw_style_box(lb, lock_rect)
		_text(str(locked_remaining), Vector2(0, -s * 0.08 + lw * 0.4), int(s * 0.22), Color("#3a2a00"))


func _text(t: String, center: Vector2, fs: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, center + Vector2(-w / 2, fs * 0.35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


func shake() -> void:
	var x := position.x
	var t := create_tween()
	for i in 4:
		t.tween_property(self, "position:x", x + (8.0 if i % 2 == 0 else -8.0), 0.04)
	t.tween_property(self, "position:x", x, 0.04)
