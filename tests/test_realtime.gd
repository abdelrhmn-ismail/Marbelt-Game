extends SceneTree
## Plays levels through the REAL game scene (conveyor timing, taps, trays).
## For each level:
##   a) "smart" run: follows the solver's plan for the SMALLEST conveyor and
##      waits for the conveyor to settle before each tap -> must WIN with
##      3 stars, and the conveyor peak must stay within min_slots (proves the
##      3-star limit is reachable and the real game matches the solver).
##   b) "random" run: opens random openable crates      -> must end in WIN or JAM
##      (never stuck); on JAM it uses Continue (+slots) once and keeps playing.
##      Stars must be 1 after a Continue, 2 or 3 otherwise.
## Run: godot --headless --fixed-fps 60 --path . -s tests/test_realtime.gd -- [from] [to] [step]

const FRAME_CAP := 60 * 60 * 6   # 6 game-minutes per run

var result := ""
var errors: Array[String] = []

func _init() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var from := int(a[0]) if a.size() > 0 else 1
	var to := int(a[1]) if a.size() > 1 else LevelGenerator.level_count()
	var step := int(a[2]) if a.size() > 2 else 1
	root.get_node("/root/GameData").use_test_save()
	change_scene_to_file("res://scenes/game.tscn")
	await _frames(5)
	var game = current_scene
	var b = game.board
	b.solved.connect(func(): result = "WIN")
	b.failed.connect(func(): result = "JAM")
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var stats := {"smart_win": 0, "rand_win": 0, "rand_jam": 0, "continue_win": 0,
		"rand_3star": 0, "rand_2star": 0}
	var frames_total := 0
	for lv in range(from, to + 1, step):
		root.get_node("/root/GameData").level = lv
		game._load_level()
		await _frames(2)
		# a) smart run
		result = ""
		var plan = LevelGenerator.solve(b.data, b.data.min_slots)
		var f := 0
		if plan == null:
			errors.append("level %d: no plan for min_slots %d" % [lv, b.data.min_slots])
			plan = []
		for c in plan:
			while (not b.can_open(c) or not _settled(b)) and result == "" and f < FRAME_CAP:
				await process_frame
				f += 1
			if not b.try_open(c):
				errors.append("level %d: smart run could not open column %d" % [lv, c])
				break
			await process_frame
			f += 1
		while result == "" and f < FRAME_CAP:
			await process_frame
			f += 1
		frames_total += f
		if result != "WIN":
			errors.append("level %d: smart run ended with '%s' after %d frames" % [lv, result, f])
		else:
			stats.smart_win += 1
			if game.earned_stars != 3:
				errors.append("level %d: smart run got %d stars (peak %d, limit %d)" % [lv, game.earned_stars, b.peak, b.star_limit])
			if b.peak > b.data.min_slots:
				errors.append("level %d: smart run peak %d > min_slots %d" % [lv, b.peak, b.data.min_slots])
		# b) random run
		game._start()
		await _frames(2)
		result = ""
		var continued := false
		f = 0
		while f < FRAME_CAP:
			if result == "JAM":
				_check_really_jammed(b, lv)
				if continued:
					break
				continued = true
				result = ""
				game._on_continue()
			if result == "WIN":
				break
			var opts: Array = []
			for c in b.cols.size():
				if b.can_open(c):
					opts.append(c)
			if not opts.is_empty() and rng.randf() < 0.08:
				b.try_open(opts[rng.randi() % opts.size()])
			await process_frame
			f += 1
		frames_total += f
		match result:
			"WIN":
				if continued:
					stats.continue_win += 1
					if game.earned_stars != 1:
						errors.append("level %d: won after Continue but got %d stars" % [lv, game.earned_stars])
				else:
					stats.rand_win += 1
					if game.earned_stars == 3:
						stats.rand_3star += 1
					elif game.earned_stars == 2:
						stats.rand_2star += 1
					else:
						errors.append("level %d: won without booster but got %d stars" % [lv, game.earned_stars])
			"JAM":
				stats.rand_jam += 1
			_:
				errors.append("level %d: random run got stuck (no win, no jam) after %d frames" % [lv, f])
		if lv % 25 == 0 or lv == to:
			print("level %d done  %s  (%d problems)" % [lv, stats, errors.size()])
	for e in errors.slice(0, 30):
		print("  FAIL: ", e)
	print("simulated %.1f game-minutes" % (frames_total / 3600.0))
	print("RESULT: %s (%d problems)" % ["PASS" if errors.is_empty() else "FAIL", errors.size()])
	quit(0 if errors.is_empty() else 1)

## Nothing on the conveyor can still drop into a tray, and no tray is closing.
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

## On JAM the board must really be stuck: no openable crate and nothing on the
## conveyor that an open tray accepts.
func _check_really_jammed(b, lv: int) -> void:
	for c in b.cols.size():
		if b.can_open(c):
			errors.append("level %d: JAM reported but column %d can be opened" % [lv, c])
	var need := {}
	for tr in b.trays:
		if tr.room() > 0:
			need[tr.color_id] = true
	for m in b.belt_marbles:
		if m and need.has(m.color_id):
			errors.append("level %d: JAM reported but a %d marble fits a tray" % [lv, m.color_id])
