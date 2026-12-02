class_name TutorialHand
extends Node2D
## A pointing hand that taps on `target` (fingertip = target), with a ripple.
## Drawn in code. Used on the first levels to show where to tap.

const SKIN := Color("#fff4e6")
const LINE := Color("#1b2a6b")
const CUFF := Color("#4a5bd4")
const PERIOD := 1.1

var target := Vector2.ZERO
var _t := 0.0


func _ready() -> void:
	z_index = 8


func _process(delta: float) -> void:
	_t += delta
	position = position.lerp(target, 1.0 - exp(-10.0 * delta)) if visible else target
	queue_redraw()


func _draw() -> void:
	var phase := fmod(_t, PERIOD) / PERIOD
	var lift := 28.0 * (0.5 + 0.5 * cos(phase * TAU))   # 0 at the tap moment
	# ripple right after the tap
	var since := fmod(_t + PERIOD * 0.5, PERIOD) / PERIOD
	draw_arc(Vector2.ZERO, 12.0 + since * 42.0, 0.0, TAU, 32, Color(1, 1, 1, 0.7 * (1.0 - since)), 5.0, true)

	draw_set_transform(Vector2(6.0, lift + 4.0), deg_to_rad(-18.0), Vector2.ONE)
	_part(Rect2(-10, 66, 54, 26), 8, CUFF)        # sleeve cuff
	_part(Rect2(-12, 40, 56, 34), 16, SKIN)       # palm
	_part(Rect2(-31, 46, 24, 18), 9, SKIN)        # thumb
	_part(Rect2(10, 32, 18, 26), 9, SKIN)         # folded fingers
	_part(Rect2(24, 36, 17, 24), 8, SKIN)
	_part(Rect2(-9, 0, 20, 58), 10, SKIN)         # pointing finger
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _part(r: Rect2, radius: int, fill: Color) -> void:
	var outline := StyleBoxFlat.new()
	outline.bg_color = LINE
	outline.set_corner_radius_all(radius + 4)
	outline.anti_aliasing = true
	draw_style_box(outline, r.grow(4))
	var body := StyleBoxFlat.new()
	body.bg_color = fill
	body.set_corner_radius_all(radius)
	body.anti_aliasing = true
	draw_style_box(body, r)
