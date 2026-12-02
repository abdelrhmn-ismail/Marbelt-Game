extends Control
## Gameplay screen: top bar, board, booster bar, win / fail popups.

const TOP_BAR_H := 170.0
const BOTTOM_BAR_H := 190.0
const EXTRA_SLOTS := 5
const TUTORIAL_LEVELS := 3
const TIPS := [
	"Tap the crate to drop its marbles on the conveyor!",
	"Each marble drops into the tray of its color.",
	"Don't overfill the conveyor: if nothing fits, it jams!",
]

var board: Board
var level_data: Dictionary
var level_label: Label
var tip_label: Label
var slots_btn: Button
var win_layer: Control
var fail_layer: Control
var fail_continue_btn: Button
var slots_booster_left := 0
var booster_used := false
var star_row: StarRow
var win_stars: StarRow
var earned_stars := 0
var hand: TutorialHand


func _ready() -> void:
	add_child(UI.background())
	board = Board.new()
	add_child(board)
	board.solved.connect(_on_solved)
	board.failed.connect(_on_failed)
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
	hand = TutorialHand.new()
	hand.visible = false
	add_child(hand)
	get_viewport().size_changed.connect(func(): board.set_area(_board_area()))
	_load_level()


func _board_area() -> Rect2:
	var s := get_viewport_rect().size
	return Rect2(0, TOP_BAR_H, s.x, s.y - TOP_BAR_H - BOTTOM_BAR_H)


func _load_level() -> void:
	level_data = LevelGenerator.generate(GameData.level)
	_start()


func _start() -> void:
	win_layer.visible = false
	fail_layer.visible = false
	slots_booster_left = 1
	booster_used = false
	level_label.text = "Level %d" % GameData.level
	var tutorial := GameData.level <= TUTORIAL_LEVELS
	tip_label.visible = tutorial
	if tutorial:
		tip_label.text = TIPS[GameData.level - 1]
	board.setup(level_data, _board_area())
	_refresh_tools()


## Stars for the run so far: 1 if a booster/continue was used, otherwise
## 3 while the conveyor peak stayed within the limit, else 2.
func current_stars() -> int:
	if booster_used:
		return 1
	return 3 if board.peak <= board.star_limit else 2


func _process(_delta: float) -> void:
	if board.running:
		star_row.count = current_stars()
	var col := -1
	if GameData.level <= TUTORIAL_LEVELS and not win_layer.visible and not fail_layer.visible:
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
	home.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/menu.tscn"))
	bar.add_child(home)

	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 0)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_child(mid)
	level_label = UI.label("Level 1", 50, Color.WHITE, 12)
	mid.add_child(level_label)
	star_row = StarRow.new()
	star_row.star_size = 15.0
	star_row.gap = 6.0
	mid.add_child(star_row)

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
	add_child(bar)
	slots_btn = UI.button("", Color("#3ddc84"), 34, Vector2(320, 110))
	slots_btn.pressed.connect(_on_slots_booster)
	bar.add_child(slots_btn)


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


func _refresh_tools() -> void:
	slots_btn.text = "+%d Slots  (%d)" % [EXTRA_SLOTS, slots_booster_left]
	slots_btn.disabled = slots_booster_left <= 0


func _on_slots_booster() -> void:
	if slots_booster_left <= 0:
		return
	slots_booster_left -= 1
	booster_used = true
	board.add_slots(EXTRA_SLOTS)
	_refresh_tools()


func _on_failed() -> void:
	Sfx.play("fail")
	GameData.vibrate(80)
	fail_continue_btn.visible = slots_booster_left > 0
	_show_popup(fail_layer, "No marble on the belt can go anywhere.")


func _on_continue() -> void:
	fail_layer.visible = false
	_on_slots_booster()


func _on_solved() -> void:
	Sfx.play("win")
	GameData.vibrate(60)
	_confetti()
	earned_stars = current_stars()
	star_row.count = earned_stars
	var msg := "Perfect! Max %d on the conveyor." % board.star_limit
	if earned_stars == 2:
		msg = "Max %d on the conveyor = 3 stars." % board.star_limit
	elif earned_stars == 1:
		msg = "Win without +Slots for more stars."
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
