extends Node
## Global game state: progress + settings. Autoloaded as `GameData`.

const GAME_TITLE := "Marbelt"
const SAVE_PATH := "user://save.cfg"

var level: int = 1
var sound_on: bool = true
var vibration_on: bool = true


func _ready() -> void:
	load_data()


func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	level = maxi(1, int(cfg.get_value("progress", "level", 1)))
	sound_on = bool(cfg.get_value("settings", "sound", true))
	vibration_on = bool(cfg.get_value("settings", "vibration", true))


func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "level", level)
	cfg.set_value("settings", "sound", sound_on)
	cfg.set_value("settings", "vibration", vibration_on)
	cfg.save(SAVE_PATH)


func complete_level() -> void:
	level += 1
	save_data()


func vibrate(ms: int = 25) -> void:
	if vibration_on and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)
