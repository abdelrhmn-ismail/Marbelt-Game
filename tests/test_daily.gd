extends SceneTree
## Daily challenge:
##   1. streak and reward rules (with made-up dates)
##   2. the generator for many dates and player levels: valid, solvable, conveyor
##      within limits, and the same date + level always gives the same daily
##   3. real play in the game scene (daily mode): a patient solver-guided player
##      wins with 3 stars; the first win of the day pays coins, a second pays nothing
## Run: godot --headless --fixed-fps 60 --path . -s tests/test_daily.gd

var errors: Array[String] = []
var result := ""


func _init() -> void:
	_run.call_deferred()


func _err(msg: String) -> void:
	errors.append(msg)


func _run() -> void:
	await process_frame
	var gd = root.get_node("/root/GameData")
	gd.use_test_save()

	# 1. streak rules
	gd.daily_last = ""
	gd.daily_streak = 0
	var r1: int = gd.complete_daily(3, "2026-01-01", "2025-12-31")
	var r2: int = gd.complete_daily(3, "2026-01-01", "2025-12-31")
	var r3: int = gd.complete_daily(2, "2026-01-02", "2026-01-01")
	var s3: int = gd.daily_streak
	var r4: int = gd.complete_daily(2, "2026-01-05", "2026-01-04")   # missed days
	if r1 != gd.daily_reward(1) or r2 != 0 or r3 != gd.daily_reward(2) or s3 != 2:
		_err("streak/reward: got rewards %d %d %d, streak %d" % [r1, r2, r3, s3])
	if gd.daily_streak != 1 or r4 != gd.daily_reward(1):
		_err("streak should restart after a missed day (streak %d, reward %d)" % [gd.daily_streak, r4])
	if gd.current_streak("2026-01-07", "2026-01-06") != 0:
		_err("current_streak should be 0 two days after the last daily")
	gd.daily_base_key = ""
	gd.level = 40
	var b1: int = gd.daily_base_level("2026-02-01")
	gd.level = 90
	var b2: int = gd.daily_base_level("2026-02-01")
	var b3: int = gd.daily_base_level("2026-02-02")
	if b1 != 40 or b2 != 40 or b3 != 90:
		_err("daily base level should be fixed per day (%d %d %d)" % [b1, b2, b3])
	print("1. streak rules checked")

	# 2. generator
	var made := 0
	var frozen := 0
	var linked := 0
	for day in 60:
		var key := "2027-%02d-%02d" % [1 + day / 28, 1 + day % 28]
		for base in [1, 80, 200, 450, 900]:
			var d := LevelGenerator.daily_level(key, base)
			made += 1
			if d.get("daily", "") != key:
				_err("%s/%d: fell back to a pack level" % [key, base])
				continue
			if d.slots < d.min_slots or d.slots > LevelGenerator.MAX_SLOTS or d.min_slots > LevelGenerator.DAILY_MAX_MIN_SLOTS:
				_err("%s/%d: bad conveyor %d (min %d)" % [key, base, d.slots, d.min_slots])
			if LevelGenerator.solve(d, d.min_slots) == null:
				_err("%s/%d: not solvable with min_slots %d" % [key, base, d.min_slots])
			var again := LevelGenerator.daily_level(key, base)
			if str(again.cols) != str(d.cols) or again.trays != d.trays:
				_err("%s/%d: not deterministic" % [key, base])
			for col in d.cols:
				for cr in col:
					frozen += 1 if cr.frost > 0 else 0
					linked += 1 if not cr.link.is_empty() else 0
	print("2. %d dailies generated (frozen crates %d, linked crates %d)" % [made, frozen, linked])

	# 3. real play
	gd.daily_mode = true
	gd.daily_last = ""
	gd.daily_streak = 0
	gd.daily_base_key = ""
	change_scene_to_file("res://scenes/game.tscn")
	for i in 5:
		await process_frame
	var game = current_scene
	var b = game.board
	b.solved.connect(func(): result = "WIN")
	var coins_before: int = gd.coins
	for run in 2:
		game._start()
		await process_frame
		result = ""
		await _patient_play(b)
		if result != "WIN":
			_err("daily run %d did not win" % run)
		elif game.earned_stars != 3:
			_err("daily run %d got %d stars" % [run, game.earned_stars])
		var expected: int = gd.daily_reward(1) if run == 0 else 0
		if gd.coins - coins_before != expected:
			_err("daily run %d paid %d coins, expected %d" % [run, gd.coins - coins_before, expected])
		coins_before = gd.coins
	if game.level_label.text != "Daily Challenge" or game.next_btn.text != "Back to Menu":
		_err("daily screen labels wrong: %s / %s" % [game.level_label.text, game.next_btn.text])
	print("3. daily played in the game scene")

	for e in errors.slice(0, 30):
		print("  FAIL: ", e)
	print("RESULT: %s (%d problems)" % ["PASS" if errors.is_empty() else "FAIL", errors.size()])
	quit(0 if errors.is_empty() else 1)


func _patient_play(b) -> void:
	var plan = LevelGenerator.solve(b.data, b.data.min_slots)
	var f := 0
	for c in plan:
		while (not b.can_open(c) or not _settled(b)) and result == "" and f < 60 * 600:
			await process_frame
			f += 1
		b.try_open(c)
		await process_frame
	while result == "" and f < 60 * 600:
		await process_frame
		f += 1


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
