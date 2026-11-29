class_name Palette
extends RefCounted
## Marble colors. Index = color id used by the level data.

const COLORS: Array[Color] = [
	Color("#ff4d5e"),  # red
	Color("#ffb020"),  # orange
	Color("#ffe14d"),  # yellow
	Color("#3ddc84"),  # green
	Color("#2ec5f0"),  # sky
	Color("#3f63ff"),  # blue
	Color("#a259ff"),  # purple
	Color("#ff6fcf"),  # pink
	Color("#b5f23d"),  # lime
	Color("#a0612f"),  # brown
	Color("#f2f2f7"),  # white
	Color("#178f8a"),  # teal
]


static func get_color(id: int) -> Color:
	return COLORS[id % COLORS.size()]
