extends SceneTree
## Validates the level pack (data/levels.json):
##  1. every level is well-formed and solvable with its conveyor size
##  2. stored difficulty matches an independent re-measurement
##  3. difficulty rises gradually: stored value never drops, no big jumps,
##     independent re-measurement never drops beyond noise, block averages rise
##  4. level size (trays) grows: block averages never shrink
## Run: godot --headless --path . -s tests/test_levels.gd

const REMEASURE_ROLLOUTS := 800
const REMEASURE_TOL := 0.07
const BLOCK := 25
const MAX_JUMP := 0.06        # largest allowed difficulty step between neighbours
const FIRST_STEP := 0.08      # step from the last tutorial level (difficulty 0) to the first real one:
                              # even the easiest real level makes a random player lose ~6% of the time
const NOISE_DROP := 0.06      # re-measured drop allowed between neighbours (noise)
const TARGET_GAP := 0.10      # max distance from the target curve

var errors: Array[String] = []

func _err(msg: String) -> void:
	errors.append(msg)
	if errors.size() <= 30:
		print("  FAIL: ", msg)

func _init() -> void:
	var n := LevelGenerator.level_count()
	print("Pack levels: ", n)
	if n < 500:
		_err("pack has only %d levels (expected >= 500)" % n)
	var diffs: Array[float] = []
	var remeasured: Array[float] = []
	var tray_counts: Array[int] = []
	var max_err := 0.0
	var max_target_gap := 0.0
	var kinds := {"frost": 0, "link": 0}
	var first := {}
	for lv in range(1, n + 1):
		var d := LevelGenerator.generate(lv)
		# 1. structure
		if d.level != lv:
			_err("level %d has level field %d" % [lv, d.level])
		var counts := {}
		var crates := 0
		for col in d.cols:
			for cr in col:
				crates += 1
				if cr.colors.size() < 3:
					_err("level %d: crate with %d marbles" % [lv, cr.colors.size()])
				for c in cr.colors:
					counts[c] = counts.get(c, 0) + 1
				if cr.frost > 0:
					kinds.frost += 1
					if cr.frost >= d.trays.size():
						_err("level %d: frozen crate needs %d trays of %d" % [lv, cr.frost, d.trays.size()])
				if not cr.link.is_empty():
					kinds.link += 1
					var lc: int = cr.link[0]
					var li: int = cr.link[1]
					var ci: int = d.cols.find(col)
					if absi(lc - ci) != 1 or li != col.find(cr) or li >= d.cols[lc].size():
						_err("level %d: bad link %s" % [lv, cr.link])
					elif d.cols[lc][li].link != [ci, li]:
						_err("level %d: link %s is not mutual" % [lv, cr.link])
					if cr.lock > 0 or cr.frost > 0 or cr.mystery:
						_err("level %d: linked crate also has another obstacle" % lv)
		var need := {}
		for c in d.trays:
			need[c] = need.get(c, 0) + d.tray_cap
		if counts != need:
			_err("level %d: marbles %s don't match trays %s" % [lv, counts, need])
		if d.slots < d.min_slots or d.slots > LevelGenerator.MAX_SLOTS or d.slots < LevelGenerator.MIN_SLOTS:
			_err("level %d: bad slots %d (min %d)" % [lv, d.slots, d.min_slots])
		if LevelGenerator.solve(d, d.slots) == null:
			_err("level %d: NOT solvable with %d slots" % [lv, d.slots])
		if d.min_slots > 3 and LevelGenerator.solve(d, d.min_slots - 1) != null:
			_err("level %d: min_slots %d is not minimal" % [lv, d.min_slots])
		tray_counts.append(d.trays.size())
		for k in kinds:
			if kinds[k] > 0 and not first.has(k):
				first[k] = lv
		# 2. re-measure with a different seed
		var r := LevelGenerator.difficulty(d, d.slots, REMEASURE_ROLLOUTS, 99991 + lv)
		max_err = maxf(max_err, absf(r - d.difficulty))
		if absf(r - d.difficulty) > REMEASURE_TOL:
			_err("level %d: stored difficulty %.3f but re-measured %.3f" % [lv, d.difficulty, r])
		diffs.append(d.difficulty)
		remeasured.append(r)
		max_target_gap = maxf(max_target_gap, absf(d.difficulty - LevelGenerator.params_for(lv).target))
		if absf(d.difficulty - LevelGenerator.params_for(lv).target) > TARGET_GAP:
			_err("level %d: difficulty %.3f too far from target %.3f" % [lv, d.difficulty, LevelGenerator.params_for(lv).target])
		# 3. gradual: compared with the previous level
		if lv > 1:
			var prev := diffs[lv - 2]
			if d.difficulty < prev:
				_err("level %d: easier than level %d (%.3f < %.3f)" % [lv, lv - 1, d.difficulty, prev])
			if d.difficulty > prev + (FIRST_STEP if prev == 0.0 else MAX_JUMP):
				_err("level %d: difficulty jump %.3f -> %.3f" % [lv, prev, d.difficulty])
			if r < remeasured[lv - 2] - NOISE_DROP:
				_err("level %d: re-measured %.3f is clearly easier than level %d (%.3f)" % [lv, r, lv - 1, remeasured[lv - 2]])

	# 3b. block averages (independent measurement) must strictly increase
	print("Frozen crates: %d (first at level %s), linked crates: %d (first at level %s)" % [kinds.frost, first.get("frost", "-"), kinds.link, first.get("link", "-")])
	for k in kinds:
		if kinds[k] == 0:
			_err("the pack has no %s crates" % k)
	print("\nBlock averages of re-measured difficulty (levels per block = %d):" % BLOCK)
	var prev_avg := -1.0
	var prev_tavg := 0.0
	var line := ""
	for b in range(0, n, BLOCK):
		var s := 0.0
		var cnt := 0
		for i in range(b, mini(b + BLOCK, n)):
			s += remeasured[i]
			cnt += 1
		var avg := s / cnt
		line += "%d-%d: %.3f   " % [b + 1, b + cnt, avg]
		if (b / BLOCK) % 4 == 3:
			print(line)
			line = ""
		if avg <= prev_avg:
			_err("block %d-%d average %.3f is not above previous %.3f" % [b + 1, b + cnt, avg, prev_avg])
		prev_avg = avg
		var tsum := 0
		for i in range(b, mini(b + BLOCK, n)):
			tsum += tray_counts[i]
		var tavg := float(tsum) / cnt
		if tavg < prev_tavg:
			_err("block %d-%d: average trays %.2f smaller than previous block %.2f" % [b + 1, b + cnt, tavg, prev_tavg])
		prev_tavg = tavg
	if line != "":
		print(line)
	print("\nmax |stored - remeasured| = %.3f, max |stored - target| = %.3f" % [max_err, max_target_gap])
	print("RESULT: %s (%d problems)" % ["PASS" if errors.is_empty() else "FAIL", errors.size()])
	quit(0 if errors.is_empty() else 1)
