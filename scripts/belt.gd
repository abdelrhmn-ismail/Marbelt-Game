class_name Belt
extends Node2D
## The conveyor loop (a stadium shape), moving clockwise.
## Positions along the loop are measured as distance `s` from the top-left
## end of the top straight.

var center := Vector2(360, 800)
var straight := 380.0
var radius := 120.0
var slots := 20
var offset := 0.0
var speed := 260.0
var marble_r := 20.0
var entry_s := 0.0
var pickup_s: Array[float] = []
var pickup_colors: Array[int] = []
var used := 0
var peak := 0
var star_limit := 0
var flash := 0.0


func length() -> float:
	return 2.0 * straight + TAU * radius


func spacing() -> float:
	return length() / slots


func slot_s(i: int) -> float:
	return fposmod(offset + i * spacing(), length())


func point_at(s: float) -> Vector2:
	s = fposmod(s, length())
	var x0 := center.x - straight / 2.0
	var x1 := center.x + straight / 2.0
	if s < straight:
		return Vector2(x0 + s, center.y - radius)
	s -= straight
	var arc := PI * radius
	if s < arc:
		var a := -PI / 2.0 + s / radius
		return Vector2(x1, center.y) + Vector2(cos(a), sin(a)) * radius
	s -= arc
	if s < straight:
		return Vector2(x1 - s, center.y + radius)
	s -= straight
	var a2 := PI / 2.0 + s / radius
	return Vector2(x0, center.y) + Vector2(cos(a2), sin(a2)) * radius


## `s` of a point on the bottom straight with the given x.
func bottom_s(x: float) -> float:
	return straight + PI * radius + (center.x + straight / 2.0 - x)


func _process(delta: float) -> void:
	flash = maxf(0.0, flash - delta * 2.5)
	queue_redraw()


func _draw() -> void:
	var w := marble_r * 2.0 + 16.0
	var x0 := center.x - straight / 2.0
	var x1 := center.x + straight / 2.0
	var edge := Color("#7f8bd8").lerp(Color("#ff4d5e"), flash)
	var track := Color("#252c5e")
	for pass_i in 2:
		var col := edge if pass_i == 0 else track
		var ww := w + 10.0 if pass_i == 0 else w
		draw_line(Vector2(x0, center.y - radius), Vector2(x1, center.y - radius), col, ww)
		draw_line(Vector2(x0, center.y + radius), Vector2(x1, center.y + radius), col, ww)
		draw_arc(Vector2(x1, center.y), radius, -PI / 2.0, PI / 2.0, 48, col, ww, true)
		draw_arc(Vector2(x0, center.y), radius, PI / 2.0, PI * 1.5, 48, col, ww, true)

	# slot cups, so the player can see the free capacity
	for i in slots:
		draw_circle(point_at(slot_s(i)), marble_r * 1.08, Color(0, 0, 0, 0.35))
	# rolling dashes for a sense of motion
	var dash_gap := 36.0
	var n := int(length() / dash_gap)
	for i in n:
		var p := point_at(offset * 1.0 + i * length() / n + spacing() * 0.5)
		draw_circle(p, 2.5, Color(1, 1, 1, 0.12))

	# entry chute marker
	var e := point_at(entry_s) + Vector2(0, -w / 2.0 - 8.0)
	draw_colored_polygon(PackedVector2Array([e + Vector2(-14, -12), e + Vector2(14, -12), e + Vector2(0, 4)]), Color(1, 1, 1, 0.6))

	# pickup markers, tinted with the tray color they feed
	for k in pickup_s.size():
		var p := point_at(pickup_s[k]) + Vector2(0, w / 2.0 + 8.0)
		var c := Color(1, 1, 1, 0.25) if pickup_colors[k] < 0 else Palette.get_color(pickup_colors[k])
		draw_colored_polygon(PackedVector2Array([p + Vector2(-14, -4), p + Vector2(14, -4), p + Vector2(0, 12)]), c)

	# capacity readout in the middle of the loop
	var font := ThemeDB.fallback_font
	var txt := "%d / %d" % [used, slots]
	var fs := 40
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var col_txt := Color(1, 1, 1, 0.85).lerp(Color("#ff4d5e"), clampf(float(used) / slots * 1.6 - 0.6, 0.0, 1.0))
	draw_string(font, center + Vector2(-tw / 2.0, fs * 0.35), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col_txt)
	# 3-star hint: a small star + "max N"; turns grey once the peak went over it
	var ok := peak <= star_limit
	var sub := "max %d" % star_limit
	var sw := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var sc := StarRow.GOLD if ok else Color(1, 1, 1, 0.3)
	var x := center.x - (sw + 30.0) / 2.0
	draw_colored_polygon(Palette.star_points(Vector2(x + 11.0, center.y + 38.0), 12.0, 5.5), sc)
	draw_string(font, Vector2(x + 30.0, center.y + 46.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(sc, 0.9 if ok else 0.45))
