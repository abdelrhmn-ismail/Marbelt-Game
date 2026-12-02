class_name Marble
extends Node2D
## A single glossy marble, drawn procedurally.

var color_id: int = 0
var radius: float = 20.0:
	set(v):
		radius = v
		queue_redraw()


func _ready() -> void:
	z_index = 2


func _draw() -> void:
	paint(self, Vector2.ZERO, radius, Palette.get_color(color_id), color_id)


## Shared drawing routine so crates can draw marbles without creating nodes.
## `id` >= 0 also draws the color's symbol (when symbols are on in the settings).
static func paint(ci: CanvasItem, p: Vector2, r: float, c: Color, id: int = -1) -> void:
	ci.draw_circle(p + Vector2(0, r * 0.14), r, Color(0, 0, 0, 0.28))
	ci.draw_circle(p, r, c.darkened(0.38))
	ci.draw_circle(p + Vector2(-r * 0.05, -r * 0.06), r * 0.9, c)
	ci.draw_circle(p + Vector2(-r * 0.16, -r * 0.2), r * 0.6, c.lightened(0.18))
	ci.draw_arc(p + Vector2(r * 0.05, r * 0.05), r * 0.55, PI * 0.1, PI * 0.9, 16, c.darkened(0.2), r * 0.16, true)
	ci.draw_circle(p + Vector2(-r * 0.36, -r * 0.4), r * 0.22, Color(1, 1, 1, 0.85))
	ci.draw_circle(p + Vector2(r * 0.42, r * 0.38), r * 0.08, Color(1, 1, 1, 0.45))
	if id >= 0 and r >= 7.0 and GameData.symbols_on:
		Palette.draw_symbol(ci, p + Vector2(r * 0.04, r * 0.08), r * 0.36, id, Palette.symbol_ink(c))


## Smoothly chase a (possibly moving) target; snaps when close enough.
func follow(target: Vector2, delta: float, k: float = 16.0, snap: float = 2.0) -> void:
	if position.distance_to(target) <= snap:
		position = target
	else:
		position = position.lerp(target, 1.0 - exp(-k * delta))


func pop_in(delay: float) -> void:
	scale = Vector2.ZERO
	var t := create_tween()
	t.tween_interval(delay)
	t.tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func pop_out() -> void:
	var t := create_tween()
	t.tween_property(self, "scale", Vector2(1.3, 1.3), 0.08)
	t.tween_property(self, "scale", Vector2.ZERO, 0.15)
	t.tween_callback(queue_free)
