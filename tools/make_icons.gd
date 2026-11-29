extends SceneTree
## Rasterizes the logo SVGs into the PNGs used by the Android export.
## Usage: godot --headless --path . -s tools/make_icons.gd

const JOBS := [
	["res://icon.svg", "res://assets/icon/icon_192.png", 192],
	["res://icon.svg", "res://assets/icon/icon_512.png", 512],
	["res://assets/icon/icon_foreground.svg", "res://assets/icon/icon_foreground_432.png", 432],
	["res://assets/icon/icon_background.svg", "res://assets/icon/icon_background_432.png", 432],
]


func _init() -> void:
	for job in JOBS:
		var svg := FileAccess.get_file_as_string(job[0])
		var img := Image.new()
		var err := img.load_svg_from_string(svg, float(job[2]) / 512.0)
		if err != OK:
			push_error("failed: %s" % job[0])
			continue
		img.save_png(job[1])
		print("wrote ", job[1], " ", img.get_size())
	quit()
