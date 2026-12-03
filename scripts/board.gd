class_name Board
extends Node2D
## Runs one level: crates -> conveyor -> trays.
## Tap the front crate of a column to dump its marbles onto the conveyor.
## A marble drops into a tray when it passes the tray's pickup point and the
## colors match. You lose when the conveyor is jammed.

signal solved
signal failed
signal crate_opened

const VISIBLE_DEPTH := 3

var data: Dictionary
var area := Rect2(0, 170, 720, 900)
var running := false

var belt: Belt
var cols: Array = []                 # Array[Array[Crate]], index 0 = front
var trays: Array[Tray] = []
var tray_queue: Array = []           # tray colors in order (own copy: the magnet removes entries)
var tray_next := 0
var belt_marbles: Array = []         # Marble or null per slot
var pending: Array[Marble] = []      # dumped, waiting to enter the conveyor
var opened := 0
var trays_done := 0                  # trays filled so far (frozen crates thaw on this)
var crate_step := 130.0
var peak := 0                        # most marbles the conveyor has held (incl. waiting ones)
var star_limit := 0                  # peak at or under this (and no booster) = 3 stars
var _hint_plan: Array = []
var _gen := 0


func setup(level_data: Dictionary, play_area: Rect2) -> void:
	_gen += 1
	for c in get_children():
		c.queue_free()
	data = level_data
	area = play_area
	cols.clear()
	trays.clear()
	pending.clear()
	opened = 0
	trays_done = 0
	peak = 0
	star_limit = star_limit_for(data)
	_hint_plan = []

	belt = Belt.new()
	add_child(belt)
	belt.slots = data.slots
	belt.star_limit = star_limit
	belt_marbles.resize(data.slots)
	belt_marbles.fill(null)

	for col_data in data.cols:
		var col: Array = []
		for cd in col_data:
			var cr := Crate.new()
			cr.colors = cd.colors.duplicate()
			cr.lock = cd.lock
			cr.mystery = cd.mystery
			cr.frost = cd.get("frost", 0)
			add_child(cr)
			col.append(cr)
		cols.append(col)
	for c in cols.size():
		for i in cols[c].size():
			var link: Array = data.cols[c][i].get("link", [])
			if not link.is_empty():
				cols[c][i].link_partner = cols[link[0]][link[1]]

	tray_queue = data.trays.duplicate()
	for t in data.active:
		var tr := Tray.new()
		tr.cap = data.tray_cap
		tr.color_id = tray_queue[t]
		add_child(tr)
		trays.append(tr)
	tray_next = data.active

	_layout(false)
	_refresh_crates()
	_sync_belt_info()
	running = true


## 3-star limit: the solver's minimum conveyor plus half of the spare slots.
## A player who never overfills the conveyor can always reach it.
static func star_limit_for(d: Dictionary) -> int:
	var lo: int = d.get("min_slots", d.slots)
	return lo + ceili((d.slots - lo) / 2.0)


## Column the tutorial hand points at: the next openable step of a solution, or -1.
func hint_column() -> int:
	if not running or not pending.is_empty():
		return -1
	if _hint_plan.is_empty():
		var plan = LevelGenerator.solve(data, data.slots)
		_hint_plan = plan if plan != null else []
	for k in range(mini(opened, _hint_plan.size()), _hint_plan.size()):
		if can_open(_hint_plan[k]):
			return _hint_plan[k]
	for c in cols.size():
		if can_open(c):
			return c
	return -1


func front_crate_pos(c: int) -> Vector2:
	var cr: Crate = cols[c][0]
	return cr.position + Vector2(cr.size * 0.1, cr.size * 0.42)


func set_area(play_area: Rect2) -> void:
	area = play_area
	_layout(false)


# ---------------------------------------------------------------- layout

func _layout(animate: bool) -> void:
	var w := area.size.x
	var x0 := area.position.x
	var h := area.size.y
	var y := area.position.y
	var crate_zone := Rect2(x0, y + 10.0, w, h * 0.36)
	var belt_zone := Rect2(x0, y + h * 0.44, w, h * 0.33)
	var tray_zone := Rect2(x0, y + h * 0.78, w, h * 0.22)

	# conveyor
	var total_w := minf(w - 50.0, 660.0)
	belt.radius = minf(belt_zone.size.y * 0.42, 140.0)
	belt.straight = total_w - 2.0 * belt.radius
	belt.center = belt_zone.get_center()
	belt.entry_s = belt.straight / 2.0
	_fit_marbles()

	# trays + pickup points (spread along the bottom straight)
	var k := trays.size()
	var tw := minf(200.0, (w - 60.0) / maxf(k, 1) - 20.0)
	belt.pickup_s.clear()
	for t in k:
		var tr := trays[t]
		tr.size = Vector2(tw, tw * 0.46)
		var frac := (t + 0.5) / k
		tr.position = Vector2(x0 + 30.0 + (w - 60.0) * frac, tray_zone.position.y + tray_zone.size.y * 0.42)
		var px := belt.center.x - belt.straight * 0.4 + belt.straight * 0.8 * frac
		belt.pickup_s.append(belt.bottom_s(px))
	_sync_belt_info()

	# crates
	var n := maxi(cols.size(), 1)
	crate_step = minf((crate_zone.size.y - 10.0) / VISIBLE_DEPTH, (w - 40.0) / n)
	var cs := minf(crate_step - 14.0, 150.0)
	var col_gap := minf((w - 40.0) / n, cs + 40.0)
	for c in cols.size():
		var cx := x0 + w / 2.0 + (c - (n - 1) / 2.0) * col_gap
		for d in cols[c].size():
			var cr: Crate = cols[c][d]
			cr.size = cs
			var target := Vector2(cx, crate_zone.end.y - cs / 2.0 - d * crate_step)
			cr.visible = d < VISIBLE_DEPTH
			if animate:
				create_tween().tween_property(cr, "position", target, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			else:
				cr.position = target
	queue_redraw()


func _fit_marbles() -> void:
	belt.slots = belt_marbles.size()
	belt.marble_r = minf(22.0, belt.spacing() * 0.42)
	for m in belt_marbles:
		if m:
			m.radius = belt.marble_r
	for m in pending:
		m.radius = belt.marble_r


func _crate_rect(c: int) -> Rect2:
	var cr: Crate = cols[c][0]
	return Rect2(cr.position - Vector2.ONE * cr.size / 2.0, Vector2.ONE * cr.size).grow(10)


func _draw() -> void:
	# chains between linked crates (drawn under the crates)
	for c in cols.size():
		for d in mini(cols[c].size(), VISIBLE_DEPTH):
			var cr: Crate = cols[c][d]
			var p := cr.link_partner
			if p and p.visible and cr.position.x < p.position.x:
				_draw_chain(cr.position, p.position, cr.size)
	# "+N" badges for columns that hide crates behind the visible ones
	var font := ThemeDB.fallback_font
	for c in cols.size():
		var hidden_n: int = cols[c].size() - VISIBLE_DEPTH
		if hidden_n > 0:
			var top: Crate = cols[c][VISIBLE_DEPTH - 1]
			var p := top.position + Vector2(0, -top.size / 2.0 - 14.0)
			var t := "+%d" % hidden_n
			var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
			draw_string(font, p + Vector2(-tw / 2.0, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 1, 0.7))
	# upcoming trays preview
	if trays.is_empty():
		return
	var remaining: Array = tray_queue.slice(tray_next, tray_next + 8)
	var y := trays[0].position.y + trays[0].size.y / 2.0 + 34.0
	var label := "Next:" if not remaining.is_empty() else "Last trays!"
	var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var r := 11.0
	var total := lw + 12.0 + remaining.size() * (r * 2.0 + 8.0)
	var x := area.position.x + (area.size.x - total) / 2.0
	draw_string(font, Vector2(x, y + 8.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 1, 1, 0.6))
	x += lw + 12.0 + r
	for c in remaining:
		Marble.paint(self, Vector2(x, y), r, Palette.get_color(c), c)
		x += r * 2.0 + 8.0


func _draw_chain(a: Vector2, b: Vector2, size: float) -> void:
	var dir := (b - a).normalized()
	var start := a + dir * size * 0.5
	var stop := b - dir * size * 0.5
	var link_len := size * 0.16
	var n := maxi(2, int(start.distance_to(stop) / link_len))
	for i in n:
		var p := start.lerp(stop, (i + 0.5) / n)
		var horizontal := i % 2 == 0
		var w := maxf(2.0, size * 0.03)
		draw_set_transform(p, 0.0, Vector2(1.0, 0.55) if horizontal else Vector2(1.0, 0.25))
		draw_arc(Vector2.ZERO, link_len * 0.62, 0.0, TAU, 16, Color("#2b3550"), w * 2.2, true)
		draw_arc(Vector2.ZERO, link_len * 0.62, 0.0, TAU, 16, Color("#d7deea"), w, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if not running:
		return
	if event is InputEventScreenTouch and event.pressed:
		var p := to_local(event.position)
		for c in cols.size():
			if not cols[c].is_empty() and _crate_rect(c).has_point(p):
				get_viewport().set_input_as_handled()
				try_open(c)
				return


func free_slots() -> int:
	var used := pending.size()
	for m in belt_marbles:
		if m:
			used += 1
	return belt_marbles.size() - used


func can_open(c: int) -> bool:
	if cols[c].is_empty():
		return false
	var cr: Crate = cols[c][0]
	if not _ready_to_open(cr):
		return false
	var need := cr.colors.size()
	if cr.link_partner:
		if not _is_front(cr.link_partner) or not _ready_to_open(cr.link_partner):
			return false
		need += cr.link_partner.colors.size()
	return free_slots() >= need


func _ready_to_open(cr: Crate) -> bool:
	return opened >= cr.lock and trays_done >= cr.frost


func _is_front(cr: Crate) -> bool:
	for col in cols:
		if not col.is_empty() and col[0] == cr:
			return true
	return false


func try_open(c: int) -> bool:
	if not running or cols[c].is_empty():
		return false
	var cr: Crate = cols[c][0]
	if not can_open(c):
		_reject(cr)
		if cr.link_partner:
			cr.link_partner.shake()
		if _ready_to_open(cr) and (cr.link_partner == null or _is_front(cr.link_partner)):
			belt.flash = 1.0   # the only problem is space on the conveyor
		return false
	var partner := cr.link_partner
	_open_crate(c)
	if partner:
		for pc in cols.size():
			if not cols[pc].is_empty() and cols[pc][0] == partner:
				_open_crate(pc)
	peak = maxi(peak, belt_marbles.size() - free_slots())
	belt.peak = peak
	_layout(true)
	_refresh_crates()
	Sfx.play("pick")
	GameData.vibrate(15)
	crate_opened.emit()
	return true


func _open_crate(c: int) -> void:
	var cr: Crate = cols[c][0]
	opened += 1
	var pos := cr.marble_positions()
	for j in cr.colors.size():
		var m := Marble.new()
		m.color_id = cr.colors[j]
		m.radius = belt.marble_r
		m.position = cr.position + pos[j]
		add_child(m)
		pending.append(m)
	cols[c].pop_front()
	var t := create_tween()
	t.tween_property(cr, "scale", Vector2(1.15, 0.0), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_callback(cr.queue_free)


func _reject(cr: Crate) -> void:
	cr.shake()
	Sfx.play("error")
	GameData.vibrate(40)


func _refresh_crates() -> void:
	var thawed := false
	for col in cols:
		for d in col.size():
			var cr: Crate = col[d]
			cr.is_front = d == 0
			cr.locked_remaining = maxi(0, cr.lock - opened)
			var fr := maxi(0, cr.frost - trays_done)
			if cr.frost_remaining > 0 and fr == 0:
				thawed = true
				_burst(cr.position, 4)   # sky-blue ice shards
			cr.frost_remaining = fr
	if thawed:
		Sfx.play("complete", 1.35)
	queue_redraw()


func _sync_belt_info() -> void:
	belt.pickup_colors.clear()
	for tr in trays:
		belt.pickup_colors.append(tr.color_id if not tr.closing else -1)
	belt.used = belt_marbles.size() - free_slots() - pending.size()


# ---------------------------------------------------------------- simulation

func _process(delta: float) -> void:
	if belt == null:
		return
	queue_redraw()
	var L := belt.length()
	var sp := belt.spacing()
	var ds := belt.speed * delta
	var old := belt.offset
	belt.offset = fposmod(old + ds, L)
	for i in belt_marbles.size():
		var s_old := fposmod(old + i * sp, L)
		if belt_marbles[i] == null and not pending.is_empty() and _crossed(s_old, ds, belt.entry_s, L):
			belt_marbles[i] = pending.pop_front()
		var m: Marble = belt_marbles[i]
		if m == null:
			continue
		var t := tray_for(m.color_id)
		if t != -1 and _crossed(s_old, ds, belt.pickup_s[t], L):
			var tr := trays[t]
			belt_marbles[i] = null
			tr.filled.append(m)
			m.z_index = 3
			Sfx.play("drop", randf_range(0.95, 1.12))
			if tr.room() == 0:
				_close_tray(t)

	for i in belt_marbles.size():
		var m: Marble = belt_marbles[i]
		if m:
			m.follow(belt.point_at(belt.slot_s(i)), delta, 26.0, 18.0)
	for k in pending.size():
		pending[k].follow(_hopper_pos(k), delta, 12.0)
	for tr in trays:
		for j in tr.filled.size():
			(tr.filled[j] as Marble).follow(tr.slot_pos(j), delta, 14.0)
	_sync_belt_info()
	if running:
		_check_jam()


## The tray a marble of `color` may drop into: the most-filled open tray of
## that color (ties: lowest index). Same rule as LevelGenerator._resolve.
func tray_for(color: int) -> int:
	var best := -1
	for t in trays.size():
		var tr := trays[t]
		if tr.color_id == color and tr.room() > 0:
			if best == -1 or tr.filled.size() > trays[best].filled.size():
				best = t
	return best


static func _crossed(s_old: float, ds: float, p: float, L: float) -> bool:
	return fposmod(p - s_old, L) < ds


func _hopper_pos(k: int) -> Vector2:
	var d := belt.marble_r * 2.1
	var e := belt.point_at(belt.entry_s)
	return e + Vector2((k % 4 - 1.5) * d, -d * (1 + k / 4))


func _close_tray(t: int) -> void:
	var g := _gen
	var tr := trays[t]
	tr.closing = true
	trays_done += 1
	_refresh_crates()
	await get_tree().create_timer(0.4).timeout
	if g != _gen:
		return
	Sfx.play("complete")
	GameData.vibrate(30)
	_burst(tr.position, tr.color_id)
	for m in tr.filled:
		(m as Marble).pop_out()
	tr.filled.clear()
	var tw := create_tween()
	tw.tween_property(tr, "scale", Vector2(1.15, 0.0), 0.15)
	await tw.finished
	if g != _gen:
		return
	if tray_next < tray_queue.size():
		tr.color_id = tray_queue[tray_next]
		tray_next += 1
	else:
		tr.color_id = -1
	tr.closing = false
	queue_redraw()
	var tw2 := create_tween()
	tw2.tween_property(tr, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _all_done():
		running = false
		await get_tree().create_timer(0.5).timeout
		if g == _gen:
			solved.emit()


func _all_done() -> bool:
	for tr in trays:
		if tr.color_id >= 0 or tr.closing:
			return false
	return tray_next >= tray_queue.size()


## Jammed = nothing on the conveyor can go anywhere and no crate can be opened.
func _check_jam() -> void:
	if not pending.is_empty():
		return
	var need := {}
	for tr in trays:
		if tr.closing:
			return
		if tr.room() > 0:
			need[tr.color_id] = true
	for m in belt_marbles:
		if m and need.has((m as Marble).color_id):
			return
	for c in cols.size():
		if can_open(c):
			return
	if _all_done():
		return
	running = false
	belt.flash = 1.0
	failed.emit()


## Booster / continue: make the conveyor longer by `n` slots.
func add_slots(n: int) -> void:
	var on_belt: Array = []
	for m in belt_marbles:
		if m:
			on_belt.append(m)
	var new_size := belt_marbles.size() + n
	belt_marbles.resize(new_size)
	belt_marbles.fill(null)
	for k in on_belt.size():
		belt_marbles[int(k * new_size / float(on_belt.size()))] = on_belt[k]
	_fit_marbles()
	running = true


func _burst(at: Vector2, color: int) -> void:
	var p := CPUParticles2D.new()
	p.position = at
	p.z_index = 5
	p.one_shot = true
	p.amount = 26
	p.lifetime = 0.8
	p.explosiveness = 0.95
	p.direction = Vector2.UP
	p.spread = 80.0
	p.initial_velocity_min = 220.0
	p.initial_velocity_max = 480.0
	p.gravity = Vector2(0, 900)
	p.scale_amount_min = 4.0
	p.scale_amount_max = 9.0
	p.color = Palette.get_color(color).lightened(0.2)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)


# ---------------------------------------------------------------- boosters

func has_hidden_crates() -> bool:
	for col in cols:
		for cr in col:
			if (cr as Crate).mystery and not cr.is_front:
				return true
	return false


## Reveal booster: shows the colors of every mystery crate.
func reveal() -> bool:
	if not running or not has_hidden_crates():
		return false
	for col in cols:
		for cr in col:
			if cr.mystery:
				cr.mystery = false
				cr.queue_redraw()
				_burst(cr.position, 10)
	Sfx.play("complete", 1.2)
	return true


## Magnet booster: picks the color with the most marbles on the conveyor and
## completes one tray of that color with marbles from the conveyor first, then
## from the crates. Frees conveyor space without breaking the color counts.
func magnet() -> bool:
	if not running:
		return false
	var counts := {}
	for m in belt_marbles + pending:
		if m:
			counts[m.color_id] = int(counts.get(m.color_id, 0)) + 1
	var best := -1
	for c in counts:
		if best == -1 or counts[c] > counts[best]:
			best = c
	if best == -1:   # empty conveyor: help the fullest open tray instead
		for tr in trays:
			if tr.room() > 0 and (best == -1 or tr.filled.size() > 0):
				best = tr.color_id
	if best == -1:
		return false
	return _magnet_color(best)


func _magnet_color(color: int) -> bool:
	var target := tray_for(color)
	var need := 0
	if target != -1:
		need = trays[target].room()
	else:
		var k := tray_queue.find(color, tray_next)
		if k == -1:
			return false
		tray_queue.remove_at(k)
		need = data.tray_cap
		trays_done += 1
	var taken: Array[Marble] = []
	for i in belt_marbles.size():
		if taken.size() < need and belt_marbles[i] and belt_marbles[i].color_id == color:
			taken.append(belt_marbles[i])
			belt_marbles[i] = null
	for m in pending.duplicate():
		if taken.size() < need and m.color_id == color:
			pending.erase(m)
			taken.append(m)
	for col in cols:
		for cr in col.duplicate():
			while taken.size() < need and cr.colors.has(color):
				var j: int = cr.colors.find(color)
				var m := Marble.new()
				m.color_id = color
				m.radius = belt.marble_r
				m.position = cr.position + cr.marble_positions()[j]
				add_child(m)
				cr.colors.remove_at(j)
				taken.append(m)
			if cr.colors.is_empty():
				col.erase(cr)
				if cr.link_partner:
					cr.link_partner.link_partner = null
				cr.queue_free()
			else:
				cr.queue_redraw()
	if target != -1:
		var tr := trays[target]
		for m in taken:
			tr.filled.append(m)
			m.z_index = 3
		if tr.room() == 0:
			_close_tray(target)
	else:
		for m in taken:
			_burst(m.position, color)
			m.pop_out()
	_layout(true)
	_refresh_crates()
	Sfx.play("complete", 0.9)
	GameData.vibrate(30)
	_finish_if_done.call_deferred()
	return true


## The magnet can remove the last queued tray; end the level if nothing is left.
func _finish_if_done() -> void:
	var g := _gen
	if running and _all_done():
		running = false
		await get_tree().create_timer(0.5).timeout
		if g == _gen:
			solved.emit()


## True when the marbles left in play match exactly what the trays still need,
## color by color (used by the tests).
func color_balance_ok() -> bool:
	var have := {}
	var need := {}
	for m in belt_marbles + pending:
		if m:
			have[m.color_id] = int(have.get(m.color_id, 0)) + 1
	for col in cols:
		for cr in col:
			for c in cr.colors:
				have[c] = int(have.get(c, 0)) + 1
	for tr in trays:
		if tr.closing or tr.color_id < 0:
			continue
		need[tr.color_id] = int(need.get(tr.color_id, 0)) + tr.room()
	for k in range(tray_next, tray_queue.size()):
		need[tray_queue[k]] = int(need.get(tray_queue[k], 0)) + data.tray_cap
	for c in have:
		if int(need.get(c, 0)) != have[c]:
			return false
	for c in need:
		if int(have.get(c, 0)) != need[c]:
			return false
	return true
