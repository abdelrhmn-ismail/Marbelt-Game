extends SceneTree
## Renders the Google Play feature graphic (1024x500) to docs/store/feature_graphic.png.
## Needs a display (not --headless):
##   godot --path . --resolution 1024x500 -s tools/make_store_art.gd
## The layout lives in tools/store_art.gd (loaded at runtime so it can use the autoloads).

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var art = load("res://tools/store_art.gd").new()
	root.size = art.SIZE
	root.add_child(art)
	art.build()
	for i in 8:
		await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/store"))
	var img := root.get_texture().get_image()
	img.save_png(art.OUT)
	print("wrote ", art.OUT, " ", img.get_size())
	quit()
