extends Control
## Title screen.

var _marbles: Array[Marble] = []
var _time := 0.0
var sound_btn: Button
var vib_btn: Button
var sym_btn: Button


func _ready() -> void:
	add_child(UI.background())

	var deco := Node2D.new()
	add_child(deco)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 14:
		var m := Marble.new()
		m.color_id = i % Palette.COLORS.size()
		m.radius = rng.randf_range(18.0, 46.0)
		var y := rng.randf_range(60, 300) if i % 2 == 0 else rng.randf_range(1150, 1250)
		m.position = Vector2(rng.randf_range(40, 680), y)
		m.modulate.a = 0.4
		m.set_meta("phase", rng.randf() * TAU)
		m.set_meta("base", m.position)
		deco.add_child(m)
		m.z_index = 0   # above the background, behind the title and buttons (Marble._ready sets 2)
		_marbles.append(m)

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 34)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)

	var title := UI.label(GameData.GAME_TITLE, 96, UI.ACCENT, 26)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(title)
	box.add_child(UI.label("Fill every tray with its color", 34, Color(1, 1, 1, 0.85)))

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 120)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(spacer)

	if GameData.total_stars() > 0:
		var stars := HBoxContainer.new()
		stars.alignment = BoxContainer.ALIGNMENT_CENTER
		stars.add_theme_constant_override("separation", 10)
		stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var star := StarRow.new()
		star.total = 1
		star.count = 1
		star.star_size = 22.0
		stars.add_child(star)
		stars.add_child(UI.label(str(GameData.total_stars()), 40, Color.WHITE, 8))
		box.add_child(stars)

	var play := UI.button("Play  ·  Level %d" % GameData.level, UI.ACCENT, 52, Vector2(480, 150))
	play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	play.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/game.tscn"))
	box.add_child(play)
	play.pivot_offset = Vector2(240, 75)
	var pulse := create_tween().set_loops()
	pulse.tween_property(play, "scale", Vector2(1.05, 1.05), 0.6).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(play, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_SINE)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	box.add_child(row)
	sound_btn = UI.button("", Color("#4a5bd4"), 32, Vector2(220, 90))
	sound_btn.pressed.connect(func():
		GameData.sound_on = not GameData.sound_on
		GameData.save_data()
		_refresh())
	row.add_child(sound_btn)
	vib_btn = UI.button("", Color("#4a5bd4"), 32, Vector2(220, 90))
	vib_btn.pressed.connect(func():
		GameData.vibration_on = not GameData.vibration_on
		GameData.save_data()
		_refresh())
	row.add_child(vib_btn)
	sym_btn = UI.button("", Color("#4a5bd4"), 32, Vector2(460, 90))
	sym_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sym_btn.pressed.connect(func():
		GameData.symbols_on = not GameData.symbols_on
		GameData.save_data()
		for m in _marbles:
			m.queue_redraw()
		_refresh())
	box.add_child(sym_btn)
	_refresh()


func _refresh() -> void:
	sound_btn.text = "Sound: %s" % ("On" if GameData.sound_on else "Off")
	vib_btn.text = "Vibrate: %s" % ("On" if GameData.vibration_on else "Off")
	sym_btn.text = "Color symbols: %s" % ("On" if GameData.symbols_on else "Off")


func _process(delta: float) -> void:
	_time += delta
	for m in _marbles:
		var base: Vector2 = m.get_meta("base")
		var ph: float = m.get_meta("phase")
		m.position = base + Vector2(sin(_time * 0.6 + ph) * 12.0, cos(_time * 0.8 + ph) * 18.0)
