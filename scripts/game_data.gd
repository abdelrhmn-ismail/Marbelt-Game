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
var seen_intros: Array = []  # obstacle kinds already explained to the player

# daily challenge
var daily_mode := false       # the game screen plays today's daily instead of `level`
var daily_last := ""          # date of the last solved daily ("2026-12-03")
var daily_streak := 0         # days in a row
var daily_best := 0           # stars on the last solved daily
var daily_base_key := ""      # the date `daily_base` was fixed for
var daily_base := 1           # player level the daily is sized for (fixed per day)


## Tests and tools call this first, so they never touch the player's real save.
func use_test_save() -> void:
	save_path = TEST_SAVE_PATH
	level = 1
	stars.clear()
	coins = START_COINS
	_reset_inventory()
	seen_intros.clear()
	daily_mode = false
	daily_last = ""
	daily_streak = 0
	daily_best = 0
	daily_base_key = ""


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
	seen_intros = Array(str(cfg.get_value("progress", "seen_intros", "")).split(",", false))
	daily_last = str(cfg.get_value("daily", "last", ""))
	daily_streak = int(cfg.get_value("daily", "streak", 0))
	daily_best = int(cfg.get_value("daily", "best", 0))
	daily_base_key = str(cfg.get_value("daily", "base_key", ""))
	daily_base = int(cfg.get_value("daily", "base", 1))
	stars.clear()
	if cfg.has_section("stars"):
		for k in cfg.get_section_keys("stars"):
			stars[int(k)] = clampi(int(cfg.get_value("stars", k, 0)), 0, 3)


func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "level", level)
	cfg.set_value("progress", "coins", coins)
	cfg.set_value("progress", "seen_intros", ",".join(PackedStringArray(seen_intros)))
	cfg.set_value("daily", "last", daily_last)
	cfg.set_value("daily", "streak", daily_streak)
	cfg.set_value("daily", "best", daily_best)
	cfg.set_value("daily", "base_key", daily_base_key)
	cfg.set_value("daily", "base", daily_base)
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


# ---------------------------------------------------------------- daily challenge

## Local date as "YYYY-MM-DD", `days_ago` days back.
static func date_key(days_ago: int = 0) -> String:
	var bias: int = int(Time.get_time_zone_from_system().get("bias", 0))
	var t := int(Time.get_unix_time_from_system()) + bias * 60 - days_ago * 86400
	return Time.get_date_string_from_unix_time(t)


## The player level today's daily is sized for. Fixed the first time it is asked
## for on a given day, so the daily doesn't change while the player progresses.
func daily_base_level(today: String = "") -> int:
	if today == "":
		today = date_key()
	if daily_base_key != today:
		daily_base_key = today
		daily_base = level
		save_data()
	return daily_base


func daily_done_today() -> bool:
	return daily_last == date_key()


## Current streak; 0 if the player missed a day.
func current_streak(today: String = "", yesterday: String = "") -> int:
	if today == "":
		today = date_key()
		yesterday = date_key(1)
	return daily_streak if daily_last == today or daily_last == yesterday else 0


## Coins for solving a daily on streak day `streak`: 50, 60, ... up to 110.
static func daily_reward(streak: int) -> int:
	return 40 + 10 * mini(streak, 7)


## Records a solved daily. Returns the coins earned (0 when already solved today).
func complete_daily(earned_stars: int, today: String = "", yesterday: String = "") -> int:
	if today == "":
		today = date_key()
		yesterday = date_key(1)
	if daily_last == today:
		daily_best = maxi(daily_best, earned_stars)
		save_data()
		return 0
	daily_streak = daily_streak + 1 if daily_last == yesterday else 1
	daily_last = today
	daily_best = earned_stars
	var reward := daily_reward(daily_streak)
	coins += reward
	save_data()
	return reward


func mark_intro_seen(kind: String) -> void:
	if not seen_intros.has(kind):
		seen_intros.append(kind)
		save_data()
