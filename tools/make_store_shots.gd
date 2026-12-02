extends SceneTree
## Renders Google Play phone screenshots (1080x1920) into docs/store/screenshots/.
## The game runs inside an off-screen viewport, so the window size doesn't matter.
## Needs a display (not --headless):
##   godot --path . --resolution 540x960 -s tools/make_store_shots.gd

const OUT_DIR := "res://docs/store/screenshots"
const SHOT := Vector2i(1080, 1920)
const BASE := Vector2i(720, 1280)   # the game's design resolution

var vp: SubViewport
var result := ""


func _init() -> void:
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(OUT_DIR.path_join(name + ".png"))
	print("wrote ", name)


func _run() -> void:
	await process_frame
	root.get_node("/root/GameData").use_test_save()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	vp = SubViewport.new()
	vp.size = SHOT
	vp.size_2d_override = BASE
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var data = root.get_node("/root/GameData")
	data.symbols_on = true

	# 1) first level with the tutorial hand
	var game = await _open_level(1)
	await _wait(40)
	await _snap("1_tutorial")
	game.queue_free()

	# 2) a mid level being played
	game = await _open_level(40)
	await _play(game, 0.5)
	await _snap("2_level_40")
	game.queue_free()

	# 3) a harder level with mystery crates, then 4) its 3-star finish
	game = await _open_level(150)
	await _play(game, 0.4)
	await _snap("3_level_150")
	await _play(game, 1.0)
	await _wait(150)
	await _snap("4_three_stars")
	game.queue_free()

	# 5) the menu
	var menu = load("res://scenes/menu.tscn").instantiate()
	vp.add_child(menu)
	await _wait(30)
	await _snap("5_menu")
	quit()


func _open_level(level: int):
	root.get_node("/root/GameData").level = level
	var game = load("res://scenes/game.tscn").instantiate()
	vp.add_child(game)
	await _wait(10)
	result = ""
	game.board.solved.connect(func(): result = "WIN")
	return game


## Plays patiently on the smallest-conveyor plan (= 3 stars) until `until` of
## the plan is done (1.0 = to the end of the level).
func _play(game, until: float) -> void:
	var b = game.board
	var plan = LevelGenerator.solve(b.data, b.data.min_slots)
	var stop := int(plan.size() * until)
	while b.opened < stop and result == "":
		var c = plan[b.opened]
		var waited := 0
		while (not b.can_open(c) or not _settled(b)) and waited < 3600:
			await process_frame
			waited += 1
		b.try_open(c)
		await _wait(20)
	if until >= 1.0:
		while result == "":
			await process_frame
	else:
		await _wait(45)


func _settled(b) -> bool:
	if not b.pending.is_empty():
		return false
	for tr in b.trays:
		if tr.closing:
			return false
	for m in b.belt_marbles:
		if m and b.tray_for(m.color_id) != -1:
			return false
	return true
