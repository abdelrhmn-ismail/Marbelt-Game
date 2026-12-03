extends SceneTree
## Builds the level pack. Deterministic: same input -> same pack.
##
## Whole pack in one go:
##   godot --headless --path . -s tools/build_levels.gd -- build 1 500
## In parallel (one process per range), then merge:
##   godot --headless --path . -s tools/build_levels.gd -- build 1 120     (etc.)
##   godot --headless --path . -s tools/build_levels.gd -- merge
## `build` writes data/parts/<from>_<to>.json; `merge` joins all parts into
## data/levels.json sorted by measured difficulty.
## Re-measure and re-sort an existing data/levels.json (no rebuild):
##   godot --headless --path . -s tools/build_levels.gd -- resort
##
## Why the fresh measurement: the builder keeps the candidate whose measured
## difficulty is closest to the target, so that number is biased by noise (the
## "winner's curse"). Each chosen level is measured again with new seeds, and that
## unbiased value is stored and used for sorting.

const CANDIDATES := 12
const ROLLOUTS := 120
const FRESH_ROLLOUTS := 2000
const PARTS_DIR := "res://data/parts"

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var mode := a[0] if a.size() > 0 else "build"
	if mode == "merge":
		_merge()
	elif mode == "resort":
		_resort()
	else:
		var from := int(a[1]) if a.size() > 1 else 1
		var to := int(a[2]) if a.size() > 2 else 500
		_build(from, to)
	quit()

func _build(from: int, to: int) -> void:
	DirAccess.make_dir_recursive_absolute(PARTS_DIR)
	var levels: Array = []
	var t0 := Time.get_ticks_msec()
	for lv in range(from, to + 1):
		var d := LevelGenerator.build_level(lv, CANDIDATES, ROLLOUTS)
		if d.is_empty() or LevelGenerator.solve(d, d.slots) == null:
			push_error("Level %d could not be built" % lv)
			return
		_fresh_measure(d)
		levels.append(d)
		if lv % 10 == 0:
			print("[%d-%d] built %d  difficulty %.3f (target %.3f)  %ds" % [from, to, lv, d.difficulty, LevelGenerator.params_for(lv).target, (Time.get_ticks_msec() - t0) / 1000])
	_write("%s/%d_%d.json" % [PARTS_DIR, from, to], levels)
	print("[%d-%d] DONE in %ds" % [from, to, (Time.get_ticks_msec() - t0) / 1000])

## Joins all parts, sorts by measured difficulty (stable, so equal-difficulty
## tutorial levels keep their growing size order) and renumbers the levels.
func _merge() -> void:
	var parts: Array = []
	for f in DirAccess.get_files_at(PARTS_DIR):
		if f.ends_with(".json"):
			parts.append(f)
	parts.sort_custom(func(x, y): return int(x.split("_")[0]) < int(y.split("_")[0]))
	var levels: Array = []
	for f in parts:
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(PARTS_DIR + "/" + f))
		for lv in parsed.levels:
			levels.append(LevelGenerator._from_json(lv))
	for i in levels.size():
		if levels[i].level != i + 1:
			push_error("Missing level %d (found %d)" % [i + 1, levels[i].level])
			return
	_sort_and_write(levels)


## Re-measures every level of the current pack with fresh seeds and re-sorts it.
func _resort() -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels.json"))
	var levels: Array = []
	for lv in parsed.levels:
		var d := LevelGenerator._from_json(lv)
		_fresh_measure(d)
		levels.append(d)
	_sort_and_write(levels)


## Stores an unbiased difficulty: a new measurement whose seed depends only on the
## layout. Tutorial levels (difficulty 0) are left alone so they keep their order.
func _fresh_measure(d: Dictionary) -> void:
	if d.difficulty > 0.0:
		var seed := hash("fresh-%s-%d" % [str(d.cols), d.slots])
		d.difficulty = LevelGenerator.difficulty(d, d.slots, FRESH_ROLLOUTS, seed)


func _sort_and_write(levels: Array) -> void:
	levels.sort_custom(func(x, y):
		if x.difficulty != y.difficulty:
			return x.difficulty < y.difficulty
		return x.level < y.level)
	var moved := 0
	for i in levels.size():
		moved = maxi(moved, absi(levels[i].level - (i + 1)))
		levels[i].level = i + 1
	_write("res://data/levels.json", levels)
	print("MERGED %d levels (largest move when sorting: %d places)" % [levels.size(), moved])

func _write(path: String, levels: Array) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": LevelGenerator.PACK_VERSION, "levels": levels}))
	f.close()
