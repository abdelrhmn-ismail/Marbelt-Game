extends SceneTree
## Plays a level automatically (solver order) in real time and saves
## screenshots to user:// (or $SHOT_DIR). Run WITH a display:
##   godot --path . -s tests/screenshots.gd -- 12

var out_dir := "user://"
var result := "running"

func _snap(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))

func _init() -> void:
	if OS.get_environment("SHOT_DIR") != "":
		out_dir = OS.get_environment("SHOT_DIR")
	_run.call_deferred()

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var level := int(args[0]) if args.size() > 0 else 12
	root.get_node("/root/GameData").use_test_save()
	change_scene_to_file("res://scenes/menu.tscn")
	await _wait(30)
	_snap("menu")
	root.get_node("/root/GameData").level = level
	change_scene_to_file("res://scenes/game.tscn")
	await _wait(30)
	var game = current_scene
	var b = game.board
	b.solved.connect(func(): result = "WIN")
	b.failed.connect(func(): result = "JAM")
	await _wait(20)
	_snap("game_start")
	# patient play on the smallest-conveyor plan, so the level ends with 3 stars
	var plan = LevelGenerator.solve(b.data, b.data.min_slots)
	print("plan: ", plan)
	var shot_mid := false
	for c in plan:
		var waited := 0
		while (not b.can_open(c) or not _settled(b)) and result == "running" and waited < 3600:
			await process_frame
			waited += 1
		b.try_open(c)
		await _wait(20)
		if not shot_mid and b.opened >= plan.size() / 2:
			await _wait(25)
			_snap("game_mid")
			shot_mid = true
	var t := 0
	while result == "running" and t < 3000:
		await process_frame
		t += 1
	await _wait(50)
	_snap("game_end")
	print("RESULT level %d: %s" % [level, result])
	quit()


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
