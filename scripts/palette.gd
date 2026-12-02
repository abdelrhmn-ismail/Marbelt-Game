class_name Palette
extends RefCounted
## Marble colors. Index = color id used by the level data.
## Every color also has its own symbol, so colors that look alike
## (red/pink, sky/blue/teal, green/lime) are easy to tell apart.

const COLORS: Array[Color] = [
	Color("#ff4d5e"),  # red     - heart
	Color("#ffb020"),  # orange  - triangle
	Color("#ffe14d"),  # yellow  - star
	Color("#3ddc84"),  # green   - square
	Color("#2ec5f0"),  # sky     - ring
	Color("#3f63ff"),  # blue    - diamond
	Color("#a259ff"),  # purple  - plus
	Color("#ff6fcf"),  # pink    - dot
	Color("#b5f23d"),  # lime    - cross
	Color("#a0612f"),  # brown   - hexagon
	Color("#f2f2f7"),  # white   - down triangle
	Color("#178f8a"),  # teal    - bars
]


static func get_color(id: int) -> Color:
	return COLORS[id % COLORS.size()]


## Symbol color that reads well on top of marble color `c`.
static func symbol_ink(c: Color) -> Color:
	if c.get_luminance() > 0.5:
		return Color(c.darkened(0.62), 0.8)
	return Color(1, 1, 1, 0.78)


## Draws the symbol of color `id`, centered at `p`, about `s` pixels in radius.
static func draw_symbol(ci: CanvasItem, p: Vector2, s: float, id: int, ink: Color) -> void:
	match id % COLORS.size():
		0:
			ci.draw_colored_polygon(_heart(p, s), ink)
		1:
			ci.draw_colored_polygon(_regular(p, s, 3, -PI / 2.0), ink)
		2:
			ci.draw_colored_polygon(star_points(p, s * 1.1, s * 0.48), ink)
		3:
			ci.draw_colored_polygon(_regular(p, s * 1.05, 4, PI / 4.0), ink)
		4:
			ci.draw_arc(p, s * 0.72, 0.0, TAU, 24, ink, s * 0.42, true)
		5:
			ci.draw_colored_polygon(_regular(p, s * 1.1, 4, 0.0), ink)
		6:
			_bar(ci, p, s * 1.9, s * 0.62, 0.0, ink)
			_bar(ci, p, s * 1.9, s * 0.62, PI / 2.0, ink)
		7:
			ci.draw_circle(p, s * 0.62, ink)
		8:
			_bar(ci, p, s * 2.0, s * 0.56, PI / 4.0, ink)
			_bar(ci, p, s * 2.0, s * 0.56, -PI / 4.0, ink)
		9:
			ci.draw_colored_polygon(_regular(p, s * 0.95, 6, 0.0), ink)
		10:
			ci.draw_colored_polygon(_regular(p, s, 3, PI / 2.0), ink)
		11:
			_bar(ci, p + Vector2(0, -s * 0.42), s * 1.8, s * 0.48, 0.0, ink)
			_bar(ci, p + Vector2(0, s * 0.42), s * 1.8, s * 0.48, 0.0, ink)


static func star_points(p: Vector2, r_out: float, r_in: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		var r := r_out if i % 2 == 0 else r_in
		pts.append(p + Vector2(cos(a), sin(a)) * r)
	return pts


static func _regular(p: Vector2, r: float, n: int, rot: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := rot + i * TAU / n
		pts.append(p + Vector2(cos(a), sin(a)) * r)
	return pts


static func _heart(p: Vector2, s: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 28:
		var t := i * TAU / 28.0
		var x := 16.0 * pow(sin(t), 3)
		var y := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
		pts.append(p + Vector2(x, -y - 2.0) * (s / 15.0))
	return pts


static func _bar(ci: CanvasItem, p: Vector2, length: float, width: float, rot: float, ink: Color) -> void:
	var d := Vector2(cos(rot), sin(rot)) * length / 2.0
	var n := Vector2(-d.y, d.x).normalized() * width / 2.0
	ci.draw_colored_polygon(PackedVector2Array([p - d - n, p + d - n, p + d + n, p - d + n]), ink)
