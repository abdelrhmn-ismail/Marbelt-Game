extends Node
## Global game state: progress + settings. Autoloaded as `GameData`.

const GAME_TITLE := "Marbelt"
const SAVE_PATH := "user://save.cfg"
const TEST_SAVE_PATH := "user://test_save.cfg"
const START_COINS := 50
## Boosters: price in coins, and how many a new player gets for free.
const BOOSTERS := {
	"slots": {"price": 60, "start": 0},
	"magnet": {"price": 90, "start": 1},
	"reveal": {"price": 40, "start": 1},
}

var level: int = 1
var sound_on: bool = true
var music_on: bool = true
var vibration_on: bool = true
var symbols_on: bool = true
var stars := {}            # level -> best stars (1..3)
var coins: int = START_COINS
var inventory := {}        # booster -> count owned
var save_path := SAVE_PATH


## Tests and tools call this first, so they never touch the player's real save.
func use_test_save() -> void:
	save_path = TEST_SAVE_PATH
	level = 1
	stars.clear()
	coins = START_COINS
	_reset_inventory()


func _ready() -> void:
	_reset_inventory()
	load_data()


func _reset_inventory() -> void:
	inventory.clear()
	for k in BOOSTERS:
		inventory[k] = BOOSTERS[k].start


func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK:
		return
	level = maxi(1, int(cfg.get_value("progress", "level", 1)))
	sound_on = bool(cfg.get_value("settings", "sound", true))
	music_on = bool(cfg.get_value("settings", "music", true))
	vibration_on = bool(cfg.get_value("settings", "vibration", true))
	symbols_on = bool(cfg.get_value("settings", "symbols", true))
	coins = maxi(0, int(cfg.get_value("progress", "coins", START_COINS)))
	for k in BOOSTERS:
		inventory[k] = maxi(0, int(cfg.get_value("boosters", k, BOOSTERS[k].start)))
	stars.clear()
	if cfg.has_section("stars"):
		for k in cfg.get_section_keys("stars"):
			stars[int(k)] = clampi(int(cfg.get_value("stars", k, 0)), 0, 3)


func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "level", level)
	cfg.set_value("progress", "coins", coins)
	for k in inventory:
		cfg.set_value("boosters", k, inventory[k])
	cfg.set_value("settings", "sound", sound_on)
	cfg.set_value("settings", "music", music_on)
	cfg.set_value("settings", "vibration", vibration_on)
	cfg.set_value("settings", "symbols", symbols_on)
	for k in stars:
		cfg.set_value("stars", str(k), stars[k])
	cfg.save(save_path)


## Records the result of the current level (keeps the best stars) and moves on.
func complete_level(earned_stars: int) -> void:
	stars[level] = maxi(int(stars.get(level, 0)), earned_stars)
	level += 1
	save_data()


## Coins for winning a level: 10 + 5 per star (15 / 20 / 25).
static func level_reward(earned_stars: int) -> int:
	return 10 + 5 * earned_stars


func add_coins(n: int) -> void:
	coins += n
	save_data()


## Takes one owned booster, or buys one with coins. Returns false if neither is possible.
func take_booster(kind: String) -> bool:
	if int(inventory.get(kind, 0)) > 0:
		inventory[kind] -= 1
	elif coins >= int(BOOSTERS[kind].price):
		coins -= int(BOOSTERS[kind].price)
	else:
		return false
	save_data()
	return true


func can_get_booster(kind: String) -> bool:
	return int(inventory.get(kind, 0)) > 0 or coins >= int(BOOSTERS[kind].price)


func total_stars() -> int:
	var n := 0
	for k in stars:
		n += int(stars[k])
	return n


func vibrate(ms: int = 25) -> void:
	if vibration_on and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)
