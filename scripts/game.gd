extends Control
## Gameplay screen: top bar, board, booster bar, win / fail popups.

const TOP_BAR_H := 170.0
const BOTTOM_BAR_H := 190.0
const EXTRA_SLOTS := 5
const TUTORIAL_LEVELS := 3
## Shown once, the first time a level has each kind of obstacle.
const INTROS := {
	"lock": ["Locked crate", "Opens after you open the number of crates shown on the lock."],
	"mystery": ["Mystery crate", "Its colors stay hidden until it reaches the front."],
	"frost": ["Frozen crate", "Thaws after you fill the number of trays shown on the ice."],
	"link": ["Linked crates", "Chained crates open together. Both must be at the front, and the conveyor needs room for both."],
}
const TIPS := [
	"Tap the crate to drop its marbles on the conveyor!",
	"Each marble drops into the tray of its color.",
	"Don't overfill the conveyor: if nothing fits, it jams!",
]

var board: Board
var level_data: Dictionary
var level_label: Label
var tip_label: Label
var bg: TextureRect
var booster_btns := {}      # kind -> Button
var coin_label: Label
var area_label: Label
var area_banner: PanelContainer
var reward_label: Label
var win_layer: Control
var fail_layer: Control
var fail_continue_btn: Button
var slots_booster_left := 0
var booster_used := false
var star_row: StarRow
var win_stars: StarRow
var earned_stars := 0
var hand: TutorialHand
var next_btn: Button
var intro_layer: Control
var intro_holder: Control


func _ready() -> void:
	bg = UI.background(GameData.level)
	add_child(bg)
	board = Board.new()
	add_child(board)
	board.solved.connect(_on_solved)
	board.failed.connect(_on_failed)
	board.crate_opened.connect(_refresh_tools)
	_build_top_bar()
	_build_bottom_bar()
	win_layer = _build_popup("Level Complete!", UI.ACCENT, [["Next Level", UI.ACCENT, _on_next]])
	fail_layer = _build_popup("Conveyor Jammed!", Color("#ff6b6b"), [
		["Continue  +%d slots" % EXTRA_SLOTS, Color("#3ddc84"), _on_continue],
		["Retry", Color("#4a5bd4"), _start],
	])
	fail_continue_btn = fail_layer.get_node("Box").get_child(2) as Button
	win_stars = StarRow.new()
	win_stars.star_size = 56.0
	win_stars.gap = 18.0
	var win_box := win_layer.get_node("Box")
	win_box.add_child(win_stars)
	win_box.move_child(win_stars, 1)
	var reward := HBoxContainer.new()
	reward.alignment = BoxContainer.ALIGNMENT_CENTER
	reward.add_theme_constant_override("separation", 10)
	var coin := TextureRect.new()
	coin.texture = UI.coin_texture(44)
	coin.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	reward.add_child(coin)
	reward_label = UI.label("+0", 40, UI.ACCENT, 8)
	reward.add_child(reward_label)
	win_box.add_child(reward)
	win_box.move_child(reward, 3)
	area_banner = PanelContainer.new()
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.03, 0.05, 0.15, 0.82)
	panel.set_corner_radius_all(30)
	panel.content_margin_left = 40
	panel.content_margin_right = 40
	panel.content_margin_top = 14
	panel.content_margin_bottom = 14
	area_banner.add_theme_stylebox_override("panel", panel)
	area_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	area_banner.offset_top = 190
	area_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	area_banner.z_index = 9
	area_banner.modulate.a = 0.0
	add_child(area_banner)
	area_label = UI.label("", 42, UI.ACCENT, 10)
	area_banner.add_child(area_label)
	next_btn = win_box.get_child(win_box.get_child_count() - 1) as Button
	intro_layer = _build_popup("New!", UI.ACCENT, [["Got it", UI.ACCENT, func(): intro_layer.visible = false]])
	intro_holder = Control.new()
	intro_holder.custom_minimum_size = Vector2(600, 190)
	intro_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var intro_box := intro_layer.get_node("Box")
	intro_box.add_child(intro_holder)
	intro_box.move_child(intro_holder, 1)
	hand = TutorialHand.new()
	hand.visible = false
	add_child(hand)
	get_viewport().size_changed.connect(func(): board.set_area(_board_area()))
	_load_level()


func _board_area() -> Rect2:
	var s := get_viewport_rect().size
	return Rect2(0, TOP_BAR_H, s.x, s.y - TOP_BAR_H - BOTTOM_BAR_H)


func _load_level() -> void:
	if GameData.daily_mode:
		level_data = LevelGenerator.daily_level(GameData.date_key(), GameData.daily_base_level())
	else:
		level_data = LevelGenerator.generate(GameData.level)
	_start()


func _tutorial() -> bool:
	return not GameData.daily_mode and GameData.level <= TUTORIAL_LEVELS


func _start() -> void:
	win_layer.visible = false
	fail_layer.visible = false
	slots_booster_left = 1
	booster_used = false
	intro_layer.visible = false
	if GameData.daily_mode:
		UI.set_area(bg, 1 + (absi(hash(GameData.date_key())) % UI.AREAS.size()) * UI.AREA_LEVELS)
		level_label.text = "Daily Challenge"
		next_btn.text = "Back to Menu"
	else:
		UI.set_area(bg, GameData.level)
		level_label.text = "Level %d" % GameData.level
		next_btn.text = "Next Level"
	var tutorial := _tutorial()
	tip_label.visible = tutorial
	if tutorial:
		tip_label.text = TIPS[GameData.level - 1]
	board.setup(level_data, _board_area())
	_refresh_tools()
	if not GameData.daily_mode and GameData.level > 1 and (GameData.level - 1) % UI.AREA_LEVELS == 0:
		_show_area_banner()
	_maybe_show_intro()


## First time a level has a kind of obstacle: explain it, with an example crate.
func _maybe_show_intro() -> void:
	var kinds := {}
	for col in level_data.cols:
		for cr in col:
			if cr.lock > 0:
				kinds["lock"] = true
			if cr.mystery:
				kinds["mystery"] = true
			if cr.get("frost", 0) > 0:
				kinds["frost"] = true
			if not cr.get("link", []).is_empty():
				kinds["link"] = true
	for kind in ["lock", "mystery", "frost", "link"]:
		if kinds.has(kind) and not GameData.seen_intros.has(kind):
			GameData.mark_intro_seen(kind)
			_show_intro(kind)
			return


func _show_intro(kind: String) -> void:
	for c in intro_holder.get_children():
		c.queue_free()
	var examples: Array[Crate] = []
	for i in (2 if kind == "link" else 1):
		var cr := Crate.new()
		cr.size = 150.0
		cr.colors = [0, 5, 3] if i == 0 else [2, 7, 4]
		cr.is_front = kind != "mystery"
		match kind:
			"lock":
				cr.lock = 3
				cr.locked_remaining = 3
			"mystery":
				cr.mystery = true
			"frost":
				cr.frost = 2
				cr.frost_remaining = 2
		intro_holder.add_child(cr)
		examples.append(cr)
	if kind == "link":
		examples[0].link_partner = examples[1]
		examples[1].link_partner = examples[0]
		examples[0].position = Vector2(300 - 95, 95)
		examples[1].position = Vector2(300 + 95, 95)
	else:
		examples[0].position = Vector2(300, 95)
	(intro_layer.get_node("Box").get_child(0) as Label).text = INTROS[kind][0]
	_show_popup(intro_layer, INTROS[kind][1])


func _show_area_banner() -> void:
	area_label.text = "New area: %s" % UI.area_name(GameData.level)
	var t := create_tween()
	t.tween_property(area_banner, "modulate:a", 1.0, 0.4)
	t.tween_interval(2.2)
	t.tween_property(area_banner, "modulate:a", 0.0, 0.6)


## Stars for the run so far: 1 if any booster/continue was used, otherwise
## 3 while the conveyor peak stayed within the limit, else 2.
func current_stars() -> int:
	if booster_used:
		return 1
	return 3 if board.peak <= board.star_limit else 2


func _process(_delta: float) -> void:
	if board.running:
		star_row.count = current_stars()
	var col := -1
	if _tutorial() and not win_layer.visible and not fail_layer.visible:
		col = board.hint_column()
	if col >= 0:
		hand.target = board.front_crate_pos(col)
		if not hand.visible:
			hand.position = hand.target
		hand.visible = true
	else:
		hand.visible = false


func _build_top_bar() -> void:
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_top = 50
	bar.offset_bottom = 150
	bar.offset_left = 24
	bar.offset_right = -24
	bar.add_theme_constant_override("separation", 16)
	add_child(bar)

	var home := UI.button("⌂", Color("#4a5bd4"), 48, Vector2(100, 100))
	home.pressed.connect(func():
		GameData.daily_mode = false
		get_tree().change_scene_to_file("res://scenes/menu.tscn"))
	bar.add_child(home)

	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 0)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_child(mid)
	level_label = UI.label("Level 1", 50, Color.WHITE, 12)
	mid.add_child(level_label)
	var info := HBoxContainer.new()
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 8)
	mid.add_child(info)
	star_row = StarRow.new()
	star_row.star_size = 15.0
	star_row.gap = 6.0
	info.add_child(star_row)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(14, 0)
	info.add_child(gap)
	var coin := TextureRect.new()
	coin.texture = UI.coin_texture(28)
	coin.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	info.add_child(coin)
	coin_label = UI.label("0", 26, Color.WHITE, 6)
	info.add_child(coin_label)

	var restart := UI.button("↻", Color("#4a5bd4"), 48, Vector2(100, 100))
	restart.pressed.connect(_start)
	bar.add_child(restart)

	tip_label = UI.label("", 26, Color(1, 1, 1, 0.9))
	tip_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	tip_label.offset_top = 158
	tip_label.offset_bottom = 198
	add_child(tip_label)


func _build_bottom_bar() -> void:
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -160
	bar.offset_bottom = -40
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 16)
	add_child(bar)
	for b in [["slots", Color("#3ddc84")], ["magnet", Color("#ff7a59")], ["reveal", Color("#8f6bff")]]:
		var btn := UI.button("", b[1], 26, Vector2(205, 116))
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(_use_booster.bind(b[0]))
		bar.add_child(btn)
		booster_btns[b[0]] = btn


func _build_popup(title: String, title_color: Color, buttons: Array) -> Control:
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.z_index = 10
	add_child(layer)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.12, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)

	var box := VBoxContainer.new()
	box.name = "Box"
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.offset_left = -300
	box.offset_right = 300
	box.offset_top = -260
	box.offset_bottom = 260
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 28)
	layer.add_child(box)

	box.add_child(UI.label(title, 62, title_color, 16))
	var sub := UI.label("", 32, Color.WHITE)
	sub.name = "Sub"
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD
	sub.custom_minimum_size = Vector2(600, 0)
	box.add_child(sub)
	for b in buttons:
		var btn := UI.button(b[0], b[1], 42, Vector2(440, 120))
		btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		btn.pressed.connect(b[2])
		box.add_child(btn)
	layer.visible = false
	return layer


func _show_popup(layer: Control, subtitle: String) -> void:
	(layer.get_node("Box/Sub") as Label).text = subtitle
	layer.visible = true
	layer.modulate.a = 0.0
	var box := layer.get_node("Box") as Control
	box.pivot_offset = box.size / 2.0
	box.scale = Vector2(0.6, 0.6)
	var t := create_tween().set_parallel(true)
	t.tween_property(layer, "modulate:a", 1.0, 0.25)
	t.tween_property(box, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


const BOOSTER_NAMES := {"slots": "+5 Slots", "magnet": "Magnet", "reveal": "Reveal"}


func _refresh_tools() -> void:
	coin_label.text = str(GameData.coins)
	for kind in booster_btns:
		var btn: Button = booster_btns[kind]
		var owned := int(GameData.inventory.get(kind, 0))
		var second := ""
		btn.icon = null
		if kind == "slots" and slots_booster_left > 0:
			second = "Free"
		elif owned > 0:
			second = "x%d" % owned
		else:
			second = str(GameData.BOOSTERS[kind].price)
			btn.icon = UI.coin_texture(30)
		btn.text = "%s\n%s" % [BOOSTER_NAMES[kind], second]
		var usable := board.running
		if kind == "reveal":
			usable = usable and board.has_hidden_crates()
		btn.disabled = not usable


## Uses a booster: the free +5 Slots of this level first, then owned ones,
## then buys one with coins. Any booster limits the level to 1 star.
func _use_booster(kind: String) -> bool:
	if not board.running:
		return false
	if kind == "reveal" and not board.has_hidden_crates():
		return false
	var free := kind == "slots" and slots_booster_left > 0
	if not free and not GameData.can_get_booster(kind):
		_not_enough_coins(booster_btns[kind])
		return false
	var ok := false
	match kind:
		"slots":
			board.add_slots(EXTRA_SLOTS)
			ok = true
		"magnet":
			ok = board.magnet()
		"reveal":
			ok = board.reveal()
	if ok:
		if free:
			slots_booster_left -= 1
		else:
			GameData.take_booster(kind)
		booster_used = true
	_refresh_tools()
	return ok


func _not_enough_coins(btn: Control) -> void:
	Sfx.play("error")
	GameData.vibrate(40)
	var x := btn.position.x
	var t := create_tween()
	for i in 4:
		t.tween_property(btn, "position:x", x + (8.0 if i % 2 == 0 else -8.0), 0.04)
	t.tween_property(btn, "position:x", x, 0.04)
	coin_label.add_theme_color_override("font_color", Color("#ff6b6b"))
	get_tree().create_timer(0.6).timeout.connect(func(): coin_label.add_theme_color_override("font_color", Color.WHITE))


func _on_failed() -> void:
	Sfx.play("fail")
	GameData.vibrate(80)
	var owned := int(GameData.inventory.get("slots", 0))
	var price: int = GameData.BOOSTERS.slots.price
	fail_continue_btn.icon = null
	if slots_booster_left > 0:
		fail_continue_btn.text = "Continue  +%d slots" % EXTRA_SLOTS
	elif owned > 0:
		fail_continue_btn.text = "Continue  +%d (x%d)" % [EXTRA_SLOTS, owned]
	else:
		fail_continue_btn.text = "Continue  +%d   %d" % [EXTRA_SLOTS, price]
		fail_continue_btn.icon = UI.coin_texture(36)
	fail_continue_btn.visible = slots_booster_left > 0 or GameData.can_get_booster("slots")
	_show_popup(fail_layer, "No marble on the belt can go anywhere.")


func _on_continue() -> void:
	fail_layer.visible = false
	board.running = true   # add_slots also restarts it; needed so _use_booster accepts
	if not _use_booster("slots"):
		board.running = false
		_on_failed()


func _on_solved() -> void:
	Sfx.play("win")
	GameData.vibrate(60)
	_confetti()
	earned_stars = current_stars()
	star_row.count = earned_stars
	var reward := 0
	if GameData.daily_mode:
		reward = GameData.complete_daily(earned_stars)
	else:
		reward = GameData.level_reward(earned_stars)
		GameData.add_coins(reward)
	reward_label.text = "+%d" % reward
	reward_label.get_parent().visible = reward > 0
	_refresh_tools()
	var msg := "Perfect! Max %d on the conveyor." % board.star_limit
	if earned_stars == 2:
		msg = "Max %d on the conveyor = 3 stars." % board.star_limit
	elif earned_stars == 1:
		msg = "Win without boosters for more stars."
	if GameData.daily_mode:
		msg = ("Daily solved! Streak: %d day%s." % [GameData.daily_streak, "" if GameData.daily_streak == 1 else "s"]) if reward > 0 else "Already solved today. Come back tomorrow!"
	_show_popup(win_layer, msg)
	win_stars.count = earned_stars
	win_stars.shown = 0.0
	var t := create_tween()
	t.tween_interval(0.35)
	for i in earned_stars:
		t.tween_property(win_stars, "shown", i + 1.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_callback(Sfx.play.bind("drop", 1.0 + i * 0.18))
	t.tween_callback(func(): win_stars.shown = 3.0)


func _on_next() -> void:
	if GameData.daily_mode:
		GameData.daily_mode = false
		get_tree().change_scene_to_file("res://scenes/menu.tscn")
		return
	GameData.complete_level(earned_stars)
	_load_level()


func _confetti() -> void:
	var s := get_viewport_rect().size
	for i in 6:
		var p := CPUParticles2D.new()
		p.position = Vector2(s.x * (i + 0.5) / 6.0, -20)
		p.z_index = 5
		p.one_shot = true
		p.amount = 40
		p.lifetime = 2.6
		p.explosiveness = 0.85
		p.direction = Vector2.DOWN
		p.spread = 35.0
		p.initial_velocity_min = 150.0
		p.initial_velocity_max = 420.0
		p.gravity = Vector2(0, 420)
		p.scale_amount_min = 6.0
		p.scale_amount_max = 12.0
		p.color = Palette.get_color(i * 2)
		add_child(p)
		p.emitting = true
		get_tree().create_timer(3.0).timeout.connect(p.queue_free)
