extends Control
## Feature graphic layout (1024x500). Rendered by tools/make_store_art.gd.

const OUT := "res://docs/store/feature_graphic.png"
const SIZE := Vector2i(1024, 500)


class Deco extends Node2D:
	func _draw() -> void:
		# a short conveyor strip with marbles riding it, along the bottom
		var y := 418.0
		draw_line(Vector2(430, y), Vector2(1060, y), Color("#7f8bd8"), 64.0)
		draw_line(Vector2(430, y), Vector2(1060, y), Color("#252c5e"), 54.0)
		for i in 15:
			draw_circle(Vector2(452 + i * 44, y), 2.5, Color(1, 1, 1, 0.15))
		var ids := [0, 5, 3, 2, 6, 1, 4, 7, 8, 9, 10, 11]
		for i in 9:
			Marble.paint(self, Vector2(470 + i * 66, y), 22.0, Palette.get_color(ids[i]), ids[i])
		# floating marbles in the background
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		for i in 10:
			var id: int = ids[i % ids.size()]
			var p := Vector2(rng.randf_range(420, 1000), rng.randf_range(20, 330))
			if p.x > 440 and p.x < 980 and p.y > 110 and p.y < 300:
				continue   # keep the title area clear
			var c := Palette.get_color(id)
			c.a = 0.35
			Marble.paint(self, p, rng.randf_range(10, 22), c)


func build() -> void:
	var ui := self
	ui.size = Vector2(SIZE)
	var bg := UI.background()
	ui.add_child(bg)
	bg.size = Vector2(SIZE)
	ui.add_child(Deco.new())

	var logo := TextureRect.new()
	logo.texture = load("res://assets/icon/icon_512.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.position = Vector2(48, 70)
	logo.size = Vector2(340, 340)
	ui.add_child(logo)

	var title := UI.label("Marbelt", 128, UI.ACCENT, 30)
	title.position = Vector2(420, 96)
	title.size = Vector2(580, 150)
	ui.add_child(title)
	var sub := UI.label("Sort the marbles on the conveyor!", 31, Color.WHITE, 10)
	sub.position = Vector2(420, 240)
	sub.size = Vector2(580, 60)
	ui.add_child(sub)

