extends SceneTree
## Boosters in the real game scene (Magnet, Reveal, +5 Slots / Continue, coins).
## For each level: random play that also fires the Magnet and the Reveal at random
## moments and buys Continues. Checks:
##   - colors stay balanced (marbles left == what the trays still need) at all times
##   - Reveal leaves no hidden crate; Magnet frees conveyor space or fills a tray
##   - the level always ends in WIN or JAM (never stuck); a win after boosters = 1 star
##   - with no coins and no boosters, buying fails and changes nothing
## The player's real coins and boosters are restored at the end.
## Run: godot --headless --fixed-fps 60 --path . -s tests/test_boosters.gd -- [from] [to] [step]

const FRAME_CAP := 60 * 60 * 6

var result := ""
var errors: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var from := int(a[0]) if a.size() > 0 else 1
	var to := int(a[1]) if a.size() > 1 else 500
	var step := int(a[2]) if a.size() > 2 else 10
	root.get_node("/root/GameData").use_test_save()
	change_scene_to_file("res://scenes/game.tscn")
	for i in 5:
		await process_frame
	var gd = root.get_node("/root/GameData")
	var saved := [gd.coins, gd.inventory.duplicate(), gd.level]
	var game = current_scene
	var b = game.board
	b.solved.connect(func(): result = "WIN")
	b.failed.connect(func(): result = "JAM")
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var stats := {"levels": 0, "magnets": 0, "reveals": 0, "continues": 0, "wins": 0, "jams": 0, "broke_refused": 0}

	for lv in range(from, to + 1, step):
		stats.levels += 1
		gd.level = lv
		gd.coins = 100000
		game._load_level()
		await process_frame
		result = ""
		var f := 0
		var conts := 0
		var used := false
		while f < FRAME_CAP and result != "WIN":
			if result == "JAM":
				if conts >= 3:
					break
				conts += 1
				stats.continues += 1
				result = ""
				game._on_continue()
				used = true
			var opts: Array = []
			for c in b.cols.size():
				if b.can_open(c):
					opts.append(c)
			if not opts.is_empty() and rng.randf() < 0.08:
				b.try_open(opts[rng.randi() % opts.size()])
			if b.running and rng.randf() < 0.006:
				var before: int = b.belt_marbles.size() - b.free_slots()
				var queue_before: int = b.tray_queue.size()
				if game._use_booster("magnet"):
					stats.magnets += 1
					used = true
					var after: int = b.belt_marbles.size() - b.free_slots()
					if after >= before and b.tray_queue.size() == queue_before and before > 0:
						errors.append("level %d: magnet did nothing (belt %d -> %d)" % [lv, before, after])
			if b.running and b.has_hidden_crates() and rng.randf() < 0.01:
				if game._use_booster("reveal"):
					stats.reveals += 1
					used = true
					if b.has_hidden_crates():
						errors.append("level %d: reveal left hidden crates" % lv)
			if f % 10 == 0 and not b.color_balance_ok():
				errors.append("level %d: colors out of balance at frame %d" % [lv, f])
				break
			await process_frame
			f += 1
		match result:
			"WIN":
				stats.wins += 1
				if used and game.earned_stars != 1:
					errors.append("level %d: won after boosters with %d stars" % [lv, game.earned_stars])
			"JAM":
				stats.jams += 1
			_:
				errors.append("level %d: stuck (no win, no jam) after %d frames" % [lv, f])

		# no coins, no boosters: buying must fail and change nothing
		gd.coins = 0
		for k in gd.inventory:
			gd.inventory[k] = 0
		game._start()
		await process_frame
		var slots_before: int = b.belt_marbles.size()
		game.slots_booster_left = 0
		if game._use_booster("slots") or game._use_booster("magnet") or b.belt_marbles.size() != slots_before or gd.coins != 0:
			errors.append("level %d: booster worked without coins" % lv)
		else:
			stats.broke_refused += 1
		if lv % 50 == 0 or lv + step > to:
			print("level %d done  %s  (%d problems)" % [lv, stats, errors.size()])

	gd.coins = saved[0]
	gd.inventory = saved[1]
	gd.level = saved[2]
	gd.save_data()
	for e in errors.slice(0, 30):
		print("  FAIL: ", e)
	print("RESULT: %s (%d problems)" % ["PASS" if errors.is_empty() else "FAIL", errors.size()])
	quit(0 if errors.is_empty() else 1)
