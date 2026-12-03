class_name LevelGenerator
extends RefCounted
## Level data, generation, solver and difficulty measurement.
##
## Level dictionary:
##   cols:       Array of columns; each column is an Array of crates, index 0 = front.
##               crate = {"colors": Array[int], "lock": int, "mystery": bool,
##                        "frost": int, "link": [col, index] or []}
##               lock:  opens after this many crates have been opened.
##               frost: frozen; thaws after this many trays have been filled.
##               link:  chained to the crate at [col, index]; both open together, so both
##                      must be at the front and the conveyor needs room for both.
##   trays:      Array[int] — order in which tray colors appear.
##   tray_cap:   marbles per tray.     active: trays open at the same time.
##   slots:      conveyor capacity.     min_slots: smallest solvable capacity.
##   difficulty: measured loss rate of simulated players (0 = trivial, 1 = brutal).
##
## Levels 1..N come from the pre-built pack (data/levels.json, made by
## tools/build_levels.gd). The pack builder picks, for every level, the layout
## and conveyor size whose measured difficulty is closest to a smooth rising
## target curve; the whole pack is then sorted so difficulty never drops.
##
## The abstract model ignores timing: every marble on the loop eventually passes
## every tray, so the belt is a multiset of colors.

const TRAY_CAP := 3
const ACTIVE_TRAYS := 3
const MAX_SLOTS := 30
const MIN_SLOTS := 6          # smaller conveyors look odd
const TARGET_TOL := 0.03      # how close a level's difficulty should be to its target
const FINAL_ROLLOUTS := 1000  # precise measurement of the chosen layout
const SHORTLIST := 3          # screened layouts that get a precise measurement
const PACK_PATH := "res://data/levels.json"
const PACK_VERSION := 5
const DAILY_MAX_MIN_SLOTS := 24

## Difficulty curve milestones; values are linearly interpolated between rows.
## [level, colors, trays, max crate size, columns, lock chance, mystery chance, target difficulty,
##  frost chance, link chance]
## Obstacles arrive one by one: locks ~35, mystery ~60, frozen ~90, linked ~140.
const CURVE := [
	[1,   2,  2, 3, 2, 0.00, 0.00, 0.00, 0.00, 0.00],
	[5,   3,  3, 3, 2, 0.00, 0.00, 0.00, 0.00, 0.00],
	[8,   4,  5, 3, 2, 0.00, 0.00, 0.00, 0.00, 0.00],
	[12,  4,  6, 4, 2, 0.00, 0.00, 0.03, 0.00, 0.00],
	[20,  5,  8, 4, 3, 0.00, 0.00, 0.11, 0.00, 0.00],
	[35,  6, 11, 5, 3, 0.12, 0.00, 0.24, 0.00, 0.00],
	[60,  8, 15, 5, 4, 0.18, 0.15, 0.37, 0.00, 0.00],
	[90,  9, 17, 6, 4, 0.20, 0.22, 0.45, 0.00, 0.00],
	[100, 9, 18, 6, 4, 0.20, 0.24, 0.47, 0.10, 0.00],
	[140, 9, 19, 6, 4, 0.21, 0.26, 0.53, 0.12, 0.00],
	[150, 10, 20, 6, 4, 0.21, 0.27, 0.54, 0.12, 0.10],
	[200, 10, 21, 6, 4, 0.22, 0.28, 0.59, 0.14, 0.12],
	[350, 11, 24, 6, 5, 0.24, 0.32, 0.69, 0.16, 0.14],
	[500, 12, 27, 6, 5, 0.26, 0.36, 0.77, 0.18, 0.16],
]

static var _pack: Array = []
static var _pack_loaded := false


# ---------------------------------------------------------------- public API

static func level_count() -> int:
	_load_pack()
	return _pack.size()


static func generate(level: int) -> Dictionary:
	_load_pack()
	if level >= 1 and level <= _pack.size():
		return (_pack[level - 1] as Dictionary).duplicate(true)
	# Past the pack: hardest settings, quick (lighter) selection.
	return build_level(level, 2, 100, 200)


static func params_for(level: int) -> Dictionary:
	var lv := clampi(level, CURVE[0][0], CURVE[-1][0])
	var i := 0
	while i < CURVE.size() - 2 and lv > CURVE[i + 1][0]:
		i += 1
	var a: Array = CURVE[i]
	var b: Array = CURVE[i + 1]
	var t := float(lv - a[0]) / float(b[0] - a[0])
	return {
		"colors": int(floor(lerpf(a[1], b[1], t) + 1e-6)),
		"trays": int(floor(lerpf(a[2], b[2], t) + 1e-6)),
		"crate_max": int(floor(lerpf(a[3], b[3], t) + 1e-6)),
		"cols": int(floor(lerpf(a[4], b[4], t) + 1e-6)),
		"lock_p": lerpf(a[5], b[5], t),
		"mystery_p": lerpf(a[6], b[6], t),
		"target": lerpf(a[7], b[7], t),
		"frost_p": lerpf(a[8], b[8], t),
		"link_p": lerpf(a[9], b[9], t),
	}


## Builds one level aimed at the target difficulty of its level number:
##  1. screening: `candidates` layouts x useful conveyor sizes, measured quickly;
##  2. the best few are re-measured precisely (`final_rollouts`) and the one
##     closest to the target wins. More rounds are tried until it is within
##     TARGET_TOL of the target (or rounds run out).
## Levels are independent of each other; the pack builder then sorts the whole
## pack by measured difficulty, so difficulty never goes down between levels.
static func build_level(level: int, candidates: int, rollouts: int, final_rollouts: int = FINAL_ROLLOUTS) -> Dictionary:
	var p := params_for(level)
	var target: float = p.target
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("marble-pack-v%d-%d" % [PACK_VERSION, level])
	var best := {}
	var best_err := INF
	for round_i in 3:
		var screened: Array = []   # [error, layout, slots, min_slots]
		var made := 0
		var tries := 0
		while made < candidates and tries < candidates * 4:
			tries += 1
			var d := _make(level, p, rng)
			var min_s := min_slots(d)
			if min_s == -1:
				continue
			made += 1
			for s in range(maxi(min_s, MIN_SLOTS), MAX_SLOTS + 1):
				var diff := difficulty(d, s, rollouts, level * 7919 + s + round_i * 31)
				screened.append([absf(diff - target), d, s, min_s])
				if diff <= target:
					break  # more slots only make it easier
		screened.sort_custom(func(x, y): return x[0] < y[0])
		for k in mini(SHORTLIST, screened.size()):
			var e: Array = screened[k]
			var precise := difficulty(e[1], e[2], final_rollouts, 7 + level * 104729 + e[2])
			if absf(precise - target) < best_err:
				best_err = absf(precise - target)
				best = (e[1] as Dictionary).duplicate(true)
				best.slots = e[2]
				best.min_slots = e[3]
				best.difficulty = precise
		if best_err <= TARGET_TOL:
			break
	best.level = level
	return best


## Daily challenge: a fresh level for a date key like "2026-12-03", sized for the
## player's progress (`base_level`). Same date + same base = same level.
## It is generated on the phone, so it skips the slow difficulty measurement:
## the solver only proves it solvable and finds the smallest conveyor; the real
## conveyor gets 3 spare slots.
static func daily_level(date_key: String, base_level: int) -> Dictionary:
	var lvl := clampi(base_level + 20, 30, 320)
	var p := params_for(lvl)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("marbelt-daily-%s-%d" % [date_key, lvl])
	for i in 30:
		var d := _make(lvl, p, rng)
		var ms := min_slots(d)
		if ms == -1 or ms > DAILY_MAX_MIN_SLOTS:
			continue   # unsolvable, or needs a very long conveyor
		d.min_slots = ms
		d.slots = clampi(ms + 3, MIN_SLOTS, MAX_SLOTS)
		d.difficulty = -1.0
		d.level = 0
		d.daily = date_key
		return d
	return generate(lvl)   # practically never: fall back to a pack level


# ---------------------------------------------------------------- generation

static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


static func _make(level: int, p: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var colors: int = p.colors
	var total: int = maxi(p.trays, colors)
	var per: Array = []
	per.resize(colors)
	per.fill(1)
	for i in total - colors:
		per[rng.randi() % colors] += 1
	var marbles: Array = []
	var trays: Array = []
	for c in colors:
		for i in per[c]:
			trays.append(c)
		for i in per[c] * TRAY_CAP:
			marbles.append(c)
	_shuffle(marbles, rng)
	_shuffle(trays, rng)

	var crates: Array = []
	var i := 0
	while i < marbles.size():
		var n := rng.randi_range(3, p.crate_max)
		if marbles.size() - (i + n) < 3:
			n = marbles.size() - i
		crates.append({"colors": marbles.slice(i, i + n), "lock": 0, "mystery": false, "frost": 0, "link": []})
		i += n

	var ncols := mini(p.cols, crates.size())
	var cols: Array = []
	for c in ncols:
		cols.append([])
	for idx in crates.size():
		cols[idx % ncols].append(crates[idx])

	for col in cols:
		for depth in range(1, col.size()):
			var cr: Dictionary = col[depth]
			if rng.randf() < p.lock_p:
				cr.lock = mini(rng.randi_range(2, 3 + level / 60), crates.size() - 1)
			elif rng.randf() < p.frost_p:
				cr.frost = mini(rng.randi_range(1, 2 + level / 150), trays.size() - 1)
			if rng.randf() < p.mystery_p:
				cr.mystery = true

	# linked pairs: same depth in neighbouring columns, both plain crates
	for c in range(ncols - 1):
		var depth_n := mini(cols[c].size(), cols[c + 1].size())
		for depth in depth_n:
			var a: Dictionary = cols[c][depth]
			var b: Dictionary = cols[c + 1][depth]
			if not a.link.is_empty() or not b.link.is_empty():
				continue
			if _plain(a) and _plain(b) and rng.randf() < p.link_p:
				a.link = [c + 1, depth]
				b.link = [c, depth]

	return {
		"level": level,
		"cols": cols,
		"trays": trays,
		"tray_cap": TRAY_CAP,
		"active": mini(ACTIVE_TRAYS, trays.size()),
	}


static func _plain(cr: Dictionary) -> bool:
	return cr.lock == 0 and cr.frost == 0 and not cr.mystery and cr.link.is_empty()


# ---------------------------------------------------------------- abstract model
# state = [front: Array[int], belt: Array[int] (count per color),
#          active: Array[[color, filled] or null], next tray index, crates opened]

static func initial_state(d: Dictionary) -> Array:
	var ncolors := 0
	for c in d.trays:
		ncolors = maxi(ncolors, c + 1)
	var belt: Array = []
	belt.resize(ncolors)
	belt.fill(0)
	var front: Array = []
	front.resize(d.cols.size())
	front.fill(0)
	var active: Array = []
	for t in d.active:
		active.append([d.trays[t], 0])
	var st := [front, belt, active, d.active, 0]
	_resolve(st, d)
	return st


static func is_done(st: Array) -> bool:
	for tr in st[2]:
		if tr != null:
			return false
	return true


## Trays filled so far: every filled tray either made room for the next one
## (next index +1) or left an empty slot (null) when the queue ran out.
static func trays_done(st: Array, d: Dictionary) -> int:
	var n: int = st[3] - d.active
	for tr in st[2]:
		if tr == null:
			n += 1
	return n


## Columns whose front crate can be opened now. A linked pair is listed once,
## under its lower column.
static func options(st: Array, d: Dictionary, slots: int) -> Array:
	var used := 0
	for n in st[1]:
		used += n
	var done := -1
	var out: Array = []
	for c in d.cols.size():
		var col: Array = d.cols[c]
		var f: int = st[0][c]
		if f >= col.size():
			continue
		var cr: Dictionary = col[f]
		if st[4] < cr.lock:
			continue
		if cr.get("frost", 0) > 0:
			if done == -1:
				done = trays_done(st, d)
			if done < cr.frost:
				continue
		var size: int = cr.colors.size()
		var link: Array = cr.get("link", [])
		if not link.is_empty():
			if link[0] < c or st[0][link[0]] != link[1]:
				continue
			size += d.cols[link[0]][link[1]].colors.size()
		if used + size <= slots:
			out.append(c)
	return out


static func apply(st: Array, d: Dictionary, c: int) -> void:
	var cr: Dictionary = d.cols[c][st[0][c]]
	st[0][c] += 1
	st[4] += 1
	for color in cr.colors:
		st[1][color] += 1
	var link: Array = cr.get("link", [])
	if not link.is_empty():
		var partner: Dictionary = d.cols[link[0]][link[1]]
		st[0][link[0]] += 1
		st[4] += 1
		for color in partner.colors:
			st[1][color] += 1
	_resolve(st, d)


## Delivers belt marbles to trays. Rule (same as the real game, see
## Board.tray_for): a marble goes to the MOST-FILLED open tray of its color
## (ties: lowest index), so a color never spreads over two half-full trays.
static func _resolve(st: Array, d: Dictionary) -> void:
	var cap: int = d.tray_cap
	var changed := true
	while changed:
		changed = false
		for color in st[1].size():
			while st[1][color] > 0:
				var best := -1
				for t in st[2].size():
					var tr = st[2][t]
					if tr != null and tr[0] == color and tr[1] < cap:
						if best == -1 or tr[1] > st[2][best][1]:
							best = t
				if best == -1:
					break
				st[2][best][1] += 1
				st[1][color] -= 1
				changed = true
		for t in st[2].size():
			var tr = st[2][t]
			if tr != null and tr[1] == cap:
				if st[3] < d.trays.size():
					st[2][t] = [d.trays[st[3]], 0]
					st[3] += 1
				else:
					st[2][t] = null
				changed = true


static func _belt_used(st: Array) -> int:
	var used := 0
	for n in st[1]:
		used += n
	return used


# ---------------------------------------------------------------- solver

## Smallest conveyor capacity for which the level is solvable, or -1.
static func min_slots(d: Dictionary) -> int:
	var biggest := 0
	for col in d.cols:
		for cr in col:
			biggest = maxi(biggest, cr.colors.size())
	for s in range(biggest, MAX_SLOTS + 1):
		if solve(d, s) != null:
			return s
	return -1


## Returns a list of column indices to open, in order, or null if unsolvable.
static func solve(d: Dictionary, slots: int) -> Variant:
	var path: Array = []
	if _dfs(initial_state(d), d, slots, {}, path):
		return path
	return null


static func _dfs(st: Array, d: Dictionary, slots: int, memo: Dictionary, path: Array) -> bool:
	if is_done(st):
		return true
	var key := str(st)
	if memo.has(key):
		return false
	memo[key] = true
	for c in options(st, d, slots):
		var ns: Array = st.duplicate(true)
		apply(ns, d, c)
		path.append(c)
		if _dfs(ns, d, slots, memo, path):
			return true
		path.pop_back()
	return false


# ---------------------------------------------------------------- difficulty

## Average loss rate of two simulated players over `rollouts` games each:
## a random player and a "decent but careless" player (best move 70% of the time).
static func difficulty(d: Dictionary, slots: int, rollouts: int, seed: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var base := initial_state(d)
	var losses := 0.0
	for r in rollouts:
		losses += _rollout(base, d, slots, rng, 0.0)
		losses += _rollout(base, d, slots, rng, 0.7)
	return losses / (2.0 * rollouts)


static func _rollout(base: Array, d: Dictionary, slots: int, rng: RandomNumberGenerator, skill: float) -> float:
	var st: Array = base.duplicate(true)
	while not is_done(st):
		var opts := options(st, d, slots)
		if opts.is_empty():
			return 1.0
		var pick: int = opts[rng.randi() % opts.size()]
		if opts.size() > 1 and rng.randf() < skill:
			var best_score := -INF
			for c in opts:
				var ns: Array = st.duplicate(true)
				apply(ns, d, c)
				var score := -float(_belt_used(ns)) + rng.randf() * 0.5
				if score > best_score:
					best_score = score
					pick = c
		apply(st, d, pick)
	return 0.0


# ---------------------------------------------------------------- pack I/O

static func _load_pack() -> void:
	if _pack_loaded:
		return
	_pack_loaded = true
	if not FileAccess.file_exists(PACK_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PACK_PATH))
	if not parsed is Dictionary or not parsed.has("levels"):
		push_error("Level pack is invalid: " + PACK_PATH)
		return
	for lv in parsed.levels:
		_pack.append(_from_json(lv))


## JSON numbers come back as floats; convert to the types the game expects.
static func _from_json(lv: Dictionary) -> Dictionary:
	var cols: Array = []
	for col in lv.cols:
		var c: Array = []
		for cr in col:
			var colors: Array = []
			for x in cr.colors:
				colors.append(int(x))
			var link: Array = []
			for x in cr.get("link", []):
				link.append(int(x))
			c.append({"colors": colors, "lock": int(cr.lock), "mystery": bool(cr.mystery),
				"frost": int(cr.get("frost", 0)), "link": link})
		cols.append(c)
	var trays: Array = []
	for x in lv.trays:
		trays.append(int(x))
	return {
		"level": int(lv.level),
		"cols": cols,
		"trays": trays,
		"tray_cap": int(lv.tray_cap),
		"active": int(lv.active),
		"slots": int(lv.slots),
		"min_slots": int(lv.min_slots),
		"difficulty": float(lv.difficulty),
	}
