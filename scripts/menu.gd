extends Control
## Title screen.

var _marbles: Array[Marble] = []
var _time := 0.0
var sound_btn: Button
var vib_btn: Button
var sym_btn: Button
var music_btn: Button


func _ready() -> void:
	add_child(UI.background(GameData.level))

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
	spacer.custom_minimum_size = Vector2(0, 60)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(spacer)

	# stars and coins
	var stats := HBoxContainer.new()
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", 10)
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var star := StarRow.new()
	star.total = 1
	star.count = 1
	star.star_size = 22.0
	stats.add_child(star)
	stats.add_child(UI.label(str(GameData.total_stars()), 40, Color.WHITE, 8))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(36, 0)
	stats.add_child(gap)
	var coin := TextureRect.new()
	coin.texture = UI.coin_texture(42)
	coin.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	stats.add_child(coin)
	stats.add_child(UI.label(str(GameData.coins), 40, Color.WHITE, 8))
	box.add_child(stats)
	box.add_child(UI.label("Area: %s" % UI.area_name(GameData.level), 28, Color(1, 1, 1, 0.7)))

	var play := UI.button("Play  ·  Level %d" % GameData.level, UI.ACCENT, 52, Vector2(480, 150))
	play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	play.pressed.connect(func():
		GameData.daily_mode = false
		get_tree().change_scene_to_file("res://scenes/game.tscn"))
	box.add_child(play)
	play.pivot_offset = Vector2(240, 75)
	var pulse := create_tween().set_loops()
	pulse.tween_property(play, "scale", Vector2(1.05, 1.05), 0.6).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(play, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_SINE)

	var streak := GameData.current_streak()
	var daily_text := "Daily Challenge"
	if GameData.daily_done_today():
		daily_text = "Daily: done  ·  Streak %d" % streak
	elif streak > 0:
		daily_text = "Daily Challenge  ·  Streak %d" % streak
	var daily := UI.button(daily_text, Color("#ff8a3d"), 34, Vector2(520, 100))
	daily.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	daily.pressed.connect(func():
		GameData.daily_mode = true
		get_tree().change_scene_to_file("res://scenes/game.tscn"))
	box.add_child(daily)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 18)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(grid)
	sound_btn = _toggle(grid, func(): GameData.sound_on = not GameData.sound_on)
	music_btn = _toggle(grid, func():
		GameData.music_on = not GameData.music_on
		Sfx.update_music())
	vib_btn = _toggle(grid, func(): GameData.vibration_on = not GameData.vibration_on)
	sym_btn = _toggle(grid, func():
		GameData.symbols_on = not GameData.symbols_on
		for m in _marbles:
			m.queue_redraw())
	_refresh()


func _toggle(parent: Control, flip: Callable) -> Button:
	var b := UI.button("", Color("#4a5bd4"), 30, Vector2(250, 86))
	b.pressed.connect(func():
		flip.call()
		GameData.save_data()
		_refresh())
	parent.add_child(b)
	return b


func _refresh() -> void:
	sound_btn.text = "Sound: %s" % _on_off(GameData.sound_on)
	music_btn.text = "Music: %s" % _on_off(GameData.music_on)
	vib_btn.text = "Vibrate: %s" % _on_off(GameData.vibration_on)
	sym_btn.text = "Symbols: %s" % _on_off(GameData.symbols_on)


static func _on_off(v: bool) -> String:
	return "On" if v else "Off"


func _process(delta: float) -> void:
	_time += delta
	for m in _marbles:
		var base: Vector2 = m.get_meta("base")
		var ph: float = m.get_meta("phase")
		m.position = base + Vector2(sin(_time * 0.6 + ph) * 12.0, cos(_time * 0.8 + ph) * 18.0)
