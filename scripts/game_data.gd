extends Node
## Global game state: progress + settings. Autoloaded as `GameData`.

const GAME_TITLE := "Marbelt"
const SAVE_PATH := "user://save.cfg"

var level: int = 1
var sound_on: bool = true
var vibration_on: bool = true
var symbols_on: bool = true
var stars := {}            # level -> best stars (1..3)


func _ready() -> void:
	load_data()


func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	level = maxi(1, int(cfg.get_value("progress", "level", 1)))
	sound_on = bool(cfg.get_value("settings", "sound", true))
	vibration_on = bool(cfg.get_value("settings", "vibration", true))
	symbols_on = bool(cfg.get_value("settings", "symbols", true))
	stars.clear()
	if cfg.has_section("stars"):
		for k in cfg.get_section_keys("stars"):
			stars[int(k)] = clampi(int(cfg.get_value("stars", k, 0)), 0, 3)


func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "level", level)
	cfg.set_value("settings", "sound", sound_on)
	cfg.set_value("settings", "vibration", vibration_on)
	cfg.set_value("settings", "symbols", symbols_on)
	for k in stars:
		cfg.set_value("stars", str(k), stars[k])
	cfg.save(SAVE_PATH)


## Records the result of the current level (keeps the best stars) and moves on.
func complete_level(earned_stars: int) -> void:
	stars[level] = maxi(int(stars.get(level, 0)), earned_stars)
	level += 1
	save_data()


func total_stars() -> int:
	var n := 0
	for k in stars:
		n += int(stars[k])
	return n


func vibrate(ms: int = 25) -> void:
	if vibration_on and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)
