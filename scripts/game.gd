extends Node
## Global game state, economy rules, automation and save/load.
## Registered as the "Game" autoload.
##
## Progression layers, from first minute to long term:
##   1. Tap to plant, water and harvest on a 3x3 plot.
##   2. Buy automation (sprinklers, harvest bot, replanter) so the farm runs itself.
##   3. Crop Mastery: endless per-crop levels. Costs grow faster than income,
##      so every run eventually hits a wall...
##   4. ...which Rebirth breaks: Golden Seeds (from lifetime earnings) multiply
##      all income and buy permanent Seed Vault perks that change the next run.
##   5. Goals: lifetime milestones that pay gems and permanent income bonuses.
##   6. Come-back hooks: a 7-day daily login streak, and Harvest Festivals every
##      few hours that feature one crop (x2 value) with three prize tiers.

signal coins_changed
signal state_changed
signal harvested(tile: Vector2i, amount: float, crop_id: String, lucky: bool, manual: bool)
signal planted(tile: Vector2i)
signal toast(msg: String)
signal goal_ready(goal_id: String)
signal festival_changed
signal festival_prize(tier: int, text: String)

const SAVE_PATH := "user://idle_acres_save.json"
const SAVE_VERSION := 2
const MIN_GRID := 3
const MAX_GRID := 10
const START_COINS := 10.0
const START_GEMS := 20
const UNWATERED_SPEED := 0.25
const BASE_OFFLINE_HOURS := 4.0
const OFFLINE_AD_MULT := 3.0         # watching the "welcome back" ad triples offline earnings
const OFFLINE_AD_MIN_SECS := 1800.0  # the ad is only offered after 30+ minutes away
const AD_COOLDOWN := 180.0

# --- Crop Mastery tuning
const MASTERY_COST_SECS := 35000.0    # first level costs 10 minutes of one plot's income
const MASTERY_STEP := 0.25          # each level adds +25% value (milestones double it)
const MASTERY_GROWTH := 1.3        # each level costs 15% more than the last

# --- Rebirth tuning: total seeds ever = floor(cbrt(lifetime earnings / SEED_DIVISOR))
const SEED_DIVISOR := 90000000.0
const SEED_BONUS := 0.10            # +10% income per Golden Seed owned
const PRESTIGE_MIN := SEED_DIVISOR  # lifetime earnings needed for the first seed

# Cost to grow the farm from NxN to (N+1)x(N+1), starting at 3x3.
const LAND_COSTS := [1500.0, 12000.0, 150000.0, 2500000.0, 40000000.0, 600000000.0, 8000000000.0]

const CROPS := [
	{"id": "wheat", "name": "Wheat", "unlock": 0.0, "seed": 1.0, "time": 20.0, "value": 4.0},
	{"id": "carrot", "name": "Carrot", "unlock": 150.0, "seed": 4.0, "time": 40.0, "value": 14.0},
	{"id": "corn", "name": "Corn", "unlock": 2000.0, "seed": 15.0, "time": 80.0, "value": 55.0},
	{"id": "tomato", "name": "Tomato", "unlock": 30000.0, "seed": 60.0, "time": 160.0, "value": 230.0},
	{"id": "pumpkin", "name": "Pumpkin", "unlock": 600000.0, "seed": 250.0, "time": 300.0, "value": 1000.0},
	{"id": "strawberry", "name": "Strawberry", "unlock": 15000000.0, "seed": 1000.0, "time": 480.0, "value": 4200.0},
	{"id": "sunflower", "name": "Sunflower", "unlock": 300000000.0, "seed": 4500.0, "time": 800.0, "value": 19000.0},
	{"id": "golden_wheat", "name": "Golden Wheat", "unlock": 6000000000.0, "seed": 20000.0, "time": 1280.0, "value": 90000.0},
]

const UPGRADES := [
	{"id": "sprinkler", "name": "Sprinkler System", "icon": "water", "type": "once", "cost": 600.0,
		"desc": "Waters every plot automatically. Dry plots grow at 25% speed."},
	{"id": "harvester", "name": "Harvest Bot", "icon": "bot", "type": "once", "cost": 6000.0,
		"desc": "Harvests ripe crops for you, even while you're away."},
	{"id": "replanter", "name": "Auto-Replanter", "icon": "cycle", "type": "once", "cost": 15000.0,
		"desc": "Replants the same crop after each harvest. Pays the seed cost."},
	{"id": "fertilizer", "name": "Fertilizer", "icon": "bag", "type": "level", "cost": 1000.0, "scale": 2.5, "max": 0,
		"desc": "+20% growth speed per level."},
	{"id": "market", "name": "Market Stall", "icon": "coin", "type": "level", "cost": 2000.0, "scale": 2.8, "max": 0,
		"desc": "+25% crop sell price per level."},
	{"id": "lucky", "name": "Lucky Clover", "icon": "clover", "type": "level", "cost": 5000.0, "scale": 2.8, "max": 15,
		"desc": "+4% chance per level to harvest double."},
	{"id": "silo", "name": "Storage Silo", "icon": "silo", "type": "level", "cost": 1000.0, "scale": 3.0, "max": 4,
		"desc": "+2 hours of offline earnings per level (base 4 hours, up to 12)."},
]

# Clock-change protection. The game asks a web server for the real time (from the
# HTTP "Date" header) at launch and on resume, and uses it instead of the device
# clock when they disagree. Offline it falls back to the device clock, but never
# pays for time before the latest moment it has already seen (see _last_seen).
# Use your own server here if you have one; the web build always asks the site it
# was loaded from. Leave empty to turn the check off.
const TIME_SYNC_URL := "https://www.apple.com/"
const TIME_SYNC_TIMEOUT := 4.0
const TIME_SYNC_IN_EDITOR := false   # editor runs, tests and the simulator skip it

# Daily login rewards: a 7-day cycle. "coins" is seconds of current income
# (at least "min"), "boost" is minutes of 2x earnings. Missing a day restarts at day 1.
const DAILY_REWARDS := [
	{"coins": 600.0, "min": 100.0, "gems": 0, "boost": 0.0},
	{"coins": 0.0, "min": 0.0, "gems": 10, "boost": 0.0},
	{"coins": 1800.0, "min": 300.0, "gems": 0, "boost": 0.0},
	{"coins": 0.0, "min": 0.0, "gems": 0, "boost": 30.0},
	{"coins": 0.0, "min": 0.0, "gems": 20, "boost": 0.0},
	{"coins": 3600.0, "min": 1000.0, "gems": 0, "boost": 0.0},
	{"coins": 0.0, "min": 0.0, "gems": 40, "boost": 60.0},
]

# Harvest Festivals run on a fixed real-time schedule (every 4 hours, for 1 hour).
# Each one features a random unlocked crop that sells for FESTIVAL_VALUE x, and
# harvesting it fills three prize tiers.
const FESTIVAL_PERIOD := 4.0 * 3600.0
const FESTIVAL_DURATION := 3600.0
const FESTIVAL_VALUE := 2.0
const FESTIVAL_TIERS := [0.15, 0.4, 0.75]   # share of the most harvests the farm could make
const FESTIVAL_MIN := [5, 15, 30]
const FESTIVAL_PRIZES := [
	{"coins": 0.0, "min": 0.0, "gems": 10, "boost": 0.0},
	{"coins": 900.0, "min": 200.0, "gems": 15, "boost": 0.0},
	{"coins": 0.0, "min": 0.0, "gems": 30, "boost": 30.0},
]

# Permanent perks bought with Golden Seeds. They survive every Rebirth.
const PERKS := [
	{"id": "head_start", "name": "Head Start", "icon": "water", "cost": 2.0, "scale": 1.0, "max": 1,
		"desc": "Begin every run with the Sprinkler System and Harvest Bot."},
	{"id": "keep_replanter", "name": "Seed Drill", "icon": "cycle", "cost": 6.0, "scale": 1.0, "max": 1,
		"desc": "Begin every run with the Auto-Replanter."},
	{"id": "green_thumb", "name": "Green Thumb", "icon": "sun", "cost": 1.0, "scale": 1.6, "max": 0,
		"desc": "+25% growth speed per level, forever."},
	{"id": "surveyor", "name": "Surveyor", "icon": "land", "cost": 4.0, "scale": 3.0, "max": 3,
		"desc": "Begin every run with a bigger farm (+1 row and column per level)."},
	{"id": "seed_catalog", "name": "Seed Catalog", "icon": "seed", "cost": 15.0, "scale": 1.0, "max": 1,
		"desc": "Keep your unlocked crops when you rebirth."},
	{"id": "auto_mastery", "name": "Farm Manager", "icon": "bot", "cost": 25.0, "scale": 1.0, "max": 1,
		"desc": "Automatically buys Crop Mastery for the crops on your farm."},
	{"id": "long_nap", "name": "Long Nap", "icon": "silo", "cost": 3.0, "scale": 2.0, "max": 3,
		"desc": "+4 hours of offline earnings per level (up to 24 hours)."},
	{"id": "nest_egg", "name": "Nest Egg", "icon": "coin", "cost": 5.0, "scale": 3.0, "max": 6,
		"desc": "Start each run with more coins (x10 per level)."},
]

# Lifetime goals. "stat" names a value from goal_value(); "bonus" is permanent extra income.
const GOALS := [
	{"id": "harvest_10", "stat": "harvests", "target": 10, "gems": 5, "bonus": 0.01, "text": "Harvest 10 crops"},
	{"id": "harvest_100", "stat": "harvests", "target": 100, "gems": 10, "bonus": 0.02, "text": "Harvest 100 crops"},
	{"id": "harvest_1k", "stat": "harvests", "target": 1000, "gems": 15, "bonus": 0.03, "text": "Harvest 1,000 crops"},
	{"id": "harvest_10k", "stat": "harvests", "target": 10000, "gems": 25, "bonus": 0.05, "text": "Harvest 10,000 crops"},
	{"id": "harvest_100k", "stat": "harvests", "target": 100000, "gems": 50, "bonus": 0.1, "text": "Harvest 100,000 crops"},
	{"id": "harvest_1m", "stat": "harvests", "target": 1000000, "gems": 100, "bonus": 0.2, "text": "Harvest 1,000,000 crops"},
	{"id": "auto_1", "stat": "automation", "target": 1, "gems": 5, "bonus": 0.02, "text": "Install the Sprinkler System"},
	{"id": "auto_2", "stat": "automation", "target": 2, "gems": 10, "bonus": 0.03, "text": "Own 2 automation upgrades"},
	{"id": "auto_3", "stat": "automation", "target": 3, "gems": 15, "bonus": 0.05, "text": "Fully automate your farm"},
	{"id": "land_4", "stat": "land", "target": 4, "gems": 5, "bonus": 0.02, "text": "Grow your farm to 4x4"},
	{"id": "land_6", "stat": "land", "target": 6, "gems": 10, "bonus": 0.03, "text": "Grow your farm to 6x6"},
	{"id": "land_8", "stat": "land", "target": 8, "gems": 20, "bonus": 0.05, "text": "Grow your farm to 8x8"},
	{"id": "land_10", "stat": "land", "target": 10, "gems": 40, "bonus": 0.1, "text": "Grow your farm to 10x10"},
	{"id": "crops_3", "stat": "crops", "target": 3, "gems": 5, "bonus": 0.02, "text": "Unlock 3 crops"},
	{"id": "crops_5", "stat": "crops", "target": 5, "gems": 15, "bonus": 0.04, "text": "Unlock 5 crops"},
	{"id": "crops_8", "stat": "crops", "target": 8, "gems": 40, "bonus": 0.1, "text": "Unlock Golden Wheat"},
	{"id": "mastery_10", "stat": "mastery", "target": 10, "gems": 5, "bonus": 0.02, "text": "Reach Mastery 10 on any crop"},
	{"id": "mastery_25", "stat": "mastery", "target": 25, "gems": 10, "bonus": 0.03, "text": "Reach Mastery 25 on any crop"},
	{"id": "mastery_50", "stat": "mastery", "target": 50, "gems": 20, "bonus": 0.05, "text": "Reach Mastery 50 on any crop"},
	{"id": "mastery_100", "stat": "mastery", "target": 100, "gems": 40, "bonus": 0.1, "text": "Reach Mastery 100 on any crop"},
	{"id": "mastery_200", "stat": "mastery", "target": 200, "gems": 80, "bonus": 0.2, "text": "Reach Mastery 200 on any crop"},
	{"id": "earn_10k", "stat": "earned", "target": 1e4, "gems": 5, "bonus": 0.02, "text": "Earn 10K coins in total"},
	{"id": "earn_1m", "stat": "earned", "target": 1e6, "gems": 10, "bonus": 0.03, "text": "Earn 1M coins in total"},
	{"id": "earn_1b", "stat": "earned", "target": 1e9, "gems": 25, "bonus": 0.05, "text": "Earn 1B coins in total"},
	{"id": "earn_1t", "stat": "earned", "target": 1e12, "gems": 50, "bonus": 0.1, "text": "Earn 1T coins in total"},
	{"id": "earn_1qa", "stat": "earned", "target": 1e15, "gems": 100, "bonus": 0.2, "text": "Earn 1Qa coins in total"},
	{"id": "lucky_10", "stat": "lucky", "target": 10, "gems": 5, "bonus": 0.02, "text": "Get 10 lucky harvests"},
	{"id": "lucky_500", "stat": "lucky", "target": 500, "gems": 20, "bonus": 0.05, "text": "Get 500 lucky harvests"},
	{"id": "rebirth_1", "stat": "rebirths", "target": 1, "gems": 20, "bonus": 0.05, "text": "Rebirth for the first time"},
	{"id": "rebirth_5", "stat": "rebirths", "target": 5, "gems": 40, "bonus": 0.1, "text": "Rebirth 5 times"},
	{"id": "rebirth_20", "stat": "rebirths", "target": 20, "gems": 100, "bonus": 0.25, "text": "Rebirth 20 times"},
	{"id": "streak_3", "stat": "streak", "target": 3, "gems": 5, "bonus": 0.02, "text": "Log in 3 days in a row"},
	{"id": "streak_7", "stat": "streak", "target": 7, "gems": 15, "bonus": 0.05, "text": "Log in 7 days in a row"},
	{"id": "prizes_1", "stat": "prizes", "target": 1, "gems": 5, "bonus": 0.02, "text": "Win a festival prize"},
	{"id": "prizes_10", "stat": "prizes", "target": 10, "gems": 15, "bonus": 0.05, "text": "Win 10 festival prizes"},
	{"id": "prizes_50", "stat": "prizes", "target": 50, "gems": 50, "bonus": 0.1, "text": "Win 50 festival prizes"},
	{"id": "seeds_100", "stat": "seeds", "target": 100, "gems": 50, "bonus": 0.1, "text": "Own 100 Golden Seeds"},
	{"id": "seeds_1k", "stat": "seeds", "target": 1000, "gems": 100, "bonus": 0.25, "text": "Own 1,000 Golden Seeds"},
]

var coins := START_COINS
var gems := START_GEMS
var golden_seeds := 0          # total seeds ever earned: each gives SEED_BONUS income
var seeds_spent := 0           # seeds spent on perks (spending does not reduce the bonus)
var grid_size := MIN_GRID
var tiles: Array = []
var unlocked := {"wheat": true}
var levels := {}               # run upgrades: id -> level
var perks := {}                # permanent perks: id -> level
var mastery := {}              # crop id -> mastery level (1 = base)
var goals_claimed := {}        # goal id -> true
var stats := {"harvests": 0, "lucky": 0, "land": MIN_GRID, "crops": 1, "mastery": 1, "prizes": 0, "streak": 0}
var daily_day := -1            # local calendar day of the last daily claim
var daily_streak := 0
var festival := {}             # current/last festival: i, crop, start, end, n, won, goals
## Set >= 0 to drive festivals, daily rewards and boosts from a fake clock (tests, simulator).
var time_override := -1.0
var selected_crop := "wheat"
var run_earned := 0.0
var total_earned := 0.0
var prestige_count := 0
var boost_left := 0.0           # seconds of 2x boost left; counts down only while playing
var ad_cooldown_until := 0.0
## Set on load when the farm worked while the app was closed: {"secs": float, "earned": float}.
var pending_offline := {}

var _recent: Array = []
var _save_timer := 0.0
var _tick_timer := 0.0
var _paused_at := 0.0
var time_offset := 0.0         # trusted time minus device time, once synced
var time_trusted := false      # true after a successful sync this session
var _last_seen := 0.0          # latest clock() ever saved: offline time is counted from here
var _offline_from := -1.0      # clock() when the game stopped, waiting to be settled
var _offline_device_now := 0.0 # device time when the game came back
var _sync: HTTPRequest
var _sync_started := 0
var _crop_by_id := {}
var _goal_bonus := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	for c in CROPS:
		_crop_by_id[c["id"]] = c
	_rng.randomize()
	_reset_tiles()
	load_game()
	_recalc_goal_bonus()
	_sync = HTTPRequest.new()
	_sync.timeout = TIME_SYNC_TIMEOUT
	_sync.request_completed.connect(_on_time_sync)
	add_child(_sync)
	_sync_then_settle()


# ---------------------------------------------------------------- helpers

static func now() -> float:
	return Time.get_unix_time_from_system()


## The game's clock: device time corrected by the last trusted sync.
## (Tests and the simulator can drive it with time_override.)
func clock() -> float:
	return time_override if time_override >= 0.0 else now() + time_offset


static func fmt(n: float) -> String:
	var units := ["", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"]
	var v := n
	var i := 0
	while absf(v) >= 1000.0 and i < 400:
		v /= 1000.0
		i += 1
	var suffix := ""
	if i < units.size():
		suffix = units[i]
	else:
		# beyond Decillion: aa, ab, ac ... zz
		var k := i - units.size()
		suffix = char(97 + (k / 26) % 26) + char(97 + k % 26)
	if i == 0:
		if absf(v) < 10.0 and v != floorf(v):
			return "%.1f" % v
		return str(int(floorf(v)))
	var pattern := "%.2f" if absf(v) < 10.0 else ("%.1f" if absf(v) < 100.0 else "%.0f")
	return (pattern % v) + suffix


static func fmt_time(secs: float) -> String:
	var s := int(secs)
	if s < 60:
		return "%ds" % s
	if s < 3600:
		return "%dm %ds" % [s / 60, s % 60]
	if s < 86400:
		return "%dh %dm" % [s / 3600, (s % 3600) / 60]
	return "%dd %dh" % [s / 86400, (s % 86400) / 3600]


func crop(id: String) -> Dictionary:
	return _crop_by_id.get(id, {})


func idx(x: int, y: int) -> int:
	return x + y * MAX_GRID


func tile(x: int, y: int) -> Dictionary:
	return tiles[idx(x, y)]


func _new_tile() -> Dictionary:
	return {"c": "", "p": 0.0, "w": false, "l": ""}


func _reset_tiles() -> void:
	tiles = []
	for i in MAX_GRID * MAX_GRID:
		tiles.append(_new_tile())


func lvl(id: String) -> int:
	return int(levels.get(id, 0))


func has(id: String) -> bool:
	return lvl(id) > 0


func perk(id: String) -> int:
	return int(perks.get(id, 0))


func boost_active() -> bool:
	return boost_left > 0.0


func is_automated() -> bool:
	return has("sprinkler") and has("harvester") and has("replanter")


func speed_mult() -> float:
	return (1.0 + 0.2 * lvl("fertilizer")) * (1.0 + 0.25 * perk("green_thumb"))


func seed_mult() -> float:
	return 1.0 + SEED_BONUS * golden_seeds


func goal_mult() -> float:
	return 1.0 + _goal_bonus


func base_income_mult() -> float:
	return (1.0 + 0.25 * lvl("market")) * seed_mult() * goal_mult()


func income_mult() -> float:
	return base_income_mult() * (2.0 if boost_active() else 1.0)


func lucky_chance() -> float:
	return 0.04 * lvl("lucky")


func offline_cap_seconds() -> float:
	# clamped, since older saves could have more levels than today's maximums
	var silo := mini(lvl("silo"), int(upgrade_def("silo")["max"]))
	var nap := mini(perk("long_nap"), int(perk_def("long_nap")["max"]))
	return (BASE_OFFLINE_HOURS + 2.0 * silo + 4.0 * nap) * 3600.0


func grow_time(id: String) -> float:
	return float(crop(id).get("time", 1.0)) / speed_mult()


## Coins per harvest of one plot, before the temporary 2x boost.
func base_value(id: String) -> float:
	return float(crop(id).get("value", 0.0)) * mastery_mult(id) * base_income_mult() * festival_mult(id)


func sell_value(id: String) -> float:
	return base_value(id) * (2.0 if boost_active() else 1.0)


## Average coins per second: the steady automated rate when the farm runs itself,
## otherwise what was actually earned over the last 20 seconds.
func income_per_sec() -> float:
	if is_automated():
		return automated_rate() * (2.0 if boost_active() else 1.0)
	var total := 0.0
	for e in _recent:
		total += float(e[1])
	return total / 20.0


## Steady-state income for a fully automated farm (no boost).
func automated_rate() -> float:
	var r := 0.0
	var luck := 1.0 + lucky_chance()
	for y in grid_size:
		for x in grid_size:
			var t := tile(x, y)
			var id: String = t["c"] if t["c"] != "" else t["l"]
			if id == "":
				continue
			r += (base_value(id) * luck - float(crop(id)["seed"])) / grow_time(id)
	return maxf(r, 0.0)


# ---------------------------------------------------------------- crop mastery

func mastery_level(id: String) -> int:
	return int(mastery.get(id, 1))


## Number of x2 milestones reached: at levels 10, 25, then every 50.
static func milestones_at(level: int) -> int:
	return int(level >= 10) + int(level >= 25) + level / 50


static func next_milestone(level: int) -> int:
	if level < 10:
		return 10
	if level < 25:
		return 25
	return (level / 50 + 1) * 50


func mastery_mult(id: String) -> float:
	var l := mastery_level(id)
	return (1.0 + MASTERY_STEP * (l - 1)) * pow(2.0, milestones_at(l))


## Priced by the crop's income per second (not its sale price), so moving up to a
## better crop is always worth it: its levels cost the same relative to what it earns.
func mastery_base_cost(id: String) -> float:
	var c := crop(id)
	return float(c.get("value", 1.0)) / float(c.get("time", 1.0)) * MASTERY_COST_SECS


## Cost to buy `n` more mastery levels for a crop.
func mastery_cost(id: String, n: int = 1) -> float:
	var r := MASTERY_GROWTH
	var first := mastery_base_cost(id) * pow(r, mastery_level(id) - 1)
	return first * (pow(r, n) - 1.0) / (r - 1.0)


## How many levels the current coins can buy (at least 0).
func mastery_affordable(id: String, budget: float = -1.0) -> int:
	if budget < 0.0:
		budget = coins
	var r := MASTERY_GROWTH
	var first := mastery_base_cost(id) * pow(r, mastery_level(id) - 1)
	if budget < first:
		return 0
	return int(floor(log(budget * (r - 1.0) / first + 1.0) / log(r)))


func buy_mastery(id: String, n: int) -> int:
	if not unlocked.has(id) or n <= 0:
		return 0
	n = mini(n, mastery_affordable(id))
	if n <= 0:
		return 0
	var cost := mastery_cost(id, n)
	if not spend(cost):
		return 0
	var before := milestones_at(mastery_level(id))
	mastery[id] = mastery_level(id) + n
	stats["mastery"] = maxi(int(stats["mastery"]), mastery_level(id))
	if milestones_at(mastery_level(id)) > before:
		toast.emit("%s milestone! Value x2." % crop(id)["name"])
	_check_goals()
	return n


# ---------------------------------------------------------------- coins & gems

func add_coins(amount: float, earned: bool = true) -> void:
	coins += amount
	if earned:
		run_earned += amount
		total_earned += amount
		_recent.append([clock(), amount])
	coins_changed.emit()


func spend(amount: float) -> bool:
	if coins < amount:
		return false
	coins -= amount
	coins_changed.emit()
	return true


func grant_gems(n: int) -> void:
	gems += n
	coins_changed.emit()
	save_game()


func spend_gems(n: int) -> bool:
	if gems < n:
		toast.emit("You need %d gems for that." % n)
		return false
	gems -= n
	coins_changed.emit()
	save_game()
	return true


func add_boost(minutes: float) -> void:
	boost_left += minutes * 60.0
	state_changed.emit()
	save_game()


func instant_grow() -> void:
	for y in grid_size:
		for x in grid_size:
			var t := tile(x, y)
			if t["c"] != "":
				t["p"] = 1.0
				t["w"] = true


# ---------------------------------------------------------------- farming actions

## Smart tap: plant on empty soil, water dry crops, harvest ripe ones.
func tap_tile(p: Vector2i) -> String:
	var t := tile(p.x, p.y)
	if t["c"] == "":
		return "plant" if plant(p, selected_crop) else "fail"
	if float(t["p"]) >= 1.0:
		harvest(p, true)
		return "harvest"
	if not t["w"]:
		t["w"] = true
		return "water"
	return "growing"


func plant(p: Vector2i, id: String, silent: bool = false) -> bool:
	if not unlocked.has(id):
		return false
	var c := crop(id)
	var cost: float = c["seed"]
	if coins < cost:
		if not silent:
			toast.emit("Not enough coins for %s seeds." % c["name"])
		return false
	coins -= cost
	coins_changed.emit()
	var t := tile(p.x, p.y)
	t["c"] = id
	t["p"] = 0.0
	t["w"] = has("sprinkler")
	t["l"] = id
	planted.emit(p)
	return true


func harvest(p: Vector2i, manual: bool = false) -> void:
	var t := tile(p.x, p.y)
	var id: String = t["c"]
	if id == "":
		return
	var amount := sell_value(id)
	var lucky := _rng.randf() < lucky_chance()
	if lucky:
		amount *= 2.0
		stats["lucky"] = int(stats["lucky"]) + 1
	stats["harvests"] = int(stats["harvests"]) + 1
	if festival_active() and festival["crop"] == id:
		_festival_add(1.0)
	t["l"] = id
	t["c"] = ""
	t["p"] = 0.0
	t["w"] = false
	add_coins(amount)
	harvested.emit(p, amount, id, lucky, manual)
	if has("replanter"):
		plant(p, id, true)


## Plants the selected crop on every empty plot. Returns how many were planted.
func fill_empty() -> int:
	var n := 0
	for y in grid_size:
		for x in grid_size:
			if tile(x, y)["c"] == "":
				if not plant(Vector2i(x, y), selected_crop, true):
					if n == 0:
						toast.emit("Not enough coins to plant.")
					return n
				n += 1
	if n == 0:
		toast.emit("No empty plots.")
	return n


## Replaces every crop that is not the selected one. Progress on those plots is lost.
func swap_all() -> int:
	var n := 0
	for y in grid_size:
		for x in grid_size:
			var t := tile(x, y)
			if t["c"] != selected_crop:
				if not plant(Vector2i(x, y), selected_crop, true):
					if n == 0:
						toast.emit("Not enough coins to replant.")
					return n
				n += 1
	if n == 0:
		toast.emit("Every plot already grows that crop.")
	return n


func unlock_crop(id: String) -> bool:
	if unlocked.has(id):
		return true
	var cost: float = crop(id)["unlock"]
	if not spend(cost):
		toast.emit("Not enough coins to unlock %s." % crop(id)["name"])
		return false
	unlocked[id] = true
	selected_crop = id
	stats["crops"] = maxi(int(stats["crops"]), unlocked.size())
	toast.emit("%s unlocked!" % crop(id)["name"])
	_check_goals()
	state_changed.emit()
	save_game()
	return true


## The most valuable unlocked crop whose seeds could fill the whole farm right now.
## Plots that are not growing (or set to replant) the given crop.
func plots_without(id: String) -> int:
	var n := 0
	for y in grid_size:
		for x in grid_size:
			var t := tile(x, y)
			if (t["c"] if t["c"] != "" else t["l"]) != id:
				n += 1
	return n


func best_affordable_crop() -> String:
	var best := "wheat"
	for c in CROPS:
		if unlocked.has(c["id"]) and float(c["seed"]) * grid_size * grid_size <= coins:
			best = c["id"]
	return best


func next_locked_crop() -> Dictionary:
	for c in CROPS:
		if not unlocked.has(c["id"]):
			return c
	return {}


func upgrade_def(id: String) -> Dictionary:
	for u in UPGRADES:
		if u["id"] == id:
			return u
	return {}


func upgrade_cost(u: Dictionary) -> float:
	if u["type"] == "once":
		return u["cost"]
	return float(u["cost"]) * pow(float(u["scale"]), lvl(u["id"]))


func upgrade_maxed(u: Dictionary) -> bool:
	if u["type"] == "once":
		return lvl(u["id"]) >= 1
	return int(u["max"]) > 0 and lvl(u["id"]) >= int(u["max"])


func buy_upgrade(id: String) -> bool:
	var u := upgrade_def(id)
	if u.is_empty() or upgrade_maxed(u):
		return false
	if not spend(upgrade_cost(u)):
		return false
	levels[id] = lvl(id) + 1
	if id == "sprinkler":
		for t in tiles:
			if t["c"] != "":
				t["w"] = true
	_check_goals()
	state_changed.emit()
	save_game()
	return true


func expansion_cost() -> float:
	if grid_size >= MAX_GRID:
		return INF
	return LAND_COSTS[grid_size - MIN_GRID]


func expand_land() -> bool:
	if grid_size >= MAX_GRID:
		return false
	if not spend(expansion_cost()):
		toast.emit("Not enough coins to expand.")
		return false
	grid_size += 1
	stats["land"] = maxi(int(stats["land"]), grid_size)
	toast.emit("Your farm is now %dx%d!" % [grid_size, grid_size])
	_check_goals()
	state_changed.emit()
	save_game()
	return true


# ---------------------------------------------------------------- rebirth & perks

static func seeds_for(lifetime: float) -> int:
	# Cube root: doubling your seeds takes 8x the lifetime earnings, which keeps
	# the seed -> income -> seed loop from running away.
	return int(floor(pow(maxf(lifetime, 0.0) / SEED_DIVISOR, 1.0 / 3.0) + 1e-9))


## Golden Seeds you would receive by rebirthing right now.
func prestige_gain() -> int:
	return maxi(0, seeds_for(total_earned) - golden_seeds)


## Lifetime earnings needed for the next Golden Seed.
func next_seed_at() -> float:
	var target := maxi(seeds_for(total_earned), golden_seeds) + 1
	return pow(float(target), 3.0) * SEED_DIVISOR


func seeds_available() -> int:
	return golden_seeds - seeds_spent


func perk_def(id: String) -> Dictionary:
	for p in PERKS:
		if p["id"] == id:
			return p
	return {}


func perk_cost(p: Dictionary) -> int:
	return int(round(float(p["cost"]) * pow(float(p["scale"]), perk(p["id"]))))


func perk_maxed(p: Dictionary) -> bool:
	return int(p["max"]) > 0 and perk(p["id"]) >= int(p["max"])


func buy_perk(id: String) -> bool:
	var p := perk_def(id)
	if p.is_empty() or perk_maxed(p):
		return false
	var cost := perk_cost(p)
	if seeds_available() < cost:
		return false
	seeds_spent += cost
	perks[id] = perk(id) + 1
	# Perks that grant run upgrades apply right away, too.
	if id == "head_start":
		levels["sprinkler"] = maxi(lvl("sprinkler"), 1)
		levels["harvester"] = maxi(lvl("harvester"), 1)
	elif id == "keep_replanter":
		levels["replanter"] = maxi(lvl("replanter"), 1)
	elif id == "surveyor":
		grid_size = maxi(grid_size, MIN_GRID + perk("surveyor"))
	state_changed.emit()
	save_game()
	return true


func start_coins() -> float:
	return START_COINS * pow(10.0, perk("nest_egg"))


func do_prestige() -> bool:
	var g := prestige_gain()
	if g <= 0:
		return false
	golden_seeds += g
	prestige_count += 1
	coins = start_coins()
	grid_size = MIN_GRID + perk("surveyor")
	_reset_tiles()
	if perk("seed_catalog") == 0:
		unlocked = {"wheat": true}
	selected_crop = best_affordable_crop()
	levels = {}
	if perk("head_start") > 0:
		levels["sprinkler"] = 1
		levels["harvester"] = 1
	if perk("keep_replanter") > 0:
		levels["replanter"] = 1
	mastery = {}
	run_earned = 0.0
	_recent.clear()
	toast.emit("Reborn with %s Golden Seeds! Income x%s." % [fmt(golden_seeds), fmt(seed_mult())])
	_check_goals()
	state_changed.emit()
	coins_changed.emit()
	save_game()
	return true


# ---------------------------------------------------------------- daily rewards

## Local calendar day number (days since 1970 in the player's time zone).
func day_index() -> int:
	var bias := float(Time.get_time_zone_from_system().get("bias", 0)) * 60.0
	return int(floor((clock() + bias) / 86400.0))


func daily_available() -> bool:
	return day_index() > daily_day


## The streak count today's claim would give (or the current one if already claimed).
func daily_next_streak() -> int:
	if not daily_available():
		return daily_streak
	return daily_streak + 1 if daily_day == day_index() - 1 else 1


## Index (0-6) into DAILY_REWARDS for a streak count.
func daily_slot(streak: int) -> int:
	return (maxi(streak, 1) - 1) % DAILY_REWARDS.size()


## Coins a reward pays: seconds of current income, with a floor.
func reward_coins(r: Dictionary) -> float:
	if float(r["coins"]) <= 0.0:
		return 0.0
	var rate := automated_rate() if is_automated() else income_per_sec()
	return maxf(float(r["min"]), rate * float(r["coins"]))


## Short description of a reward, such as "+1.2K coins" or "30 min 2x boost".
func reward_text(r: Dictionary) -> String:
	var parts: Array = []
	var c := reward_coins(r)
	if c > 0.0:
		parts.append("+%s coins" % fmt(c))
	if int(r["gems"]) > 0:
		parts.append("+%d gems" % int(r["gems"]))
	if float(r["boost"]) > 0.0:
		parts.append("%d min 2x boost" % int(r["boost"]))
	return ", ".join(parts)


func _grant(r: Dictionary) -> void:
	var c := reward_coins(r)
	if c > 0.0:
		add_coins(c, false)
	gems += int(r["gems"])
	if float(r["boost"]) > 0.0:
		boost_left += float(r["boost"]) * 60.0
	coins_changed.emit()


## Claims today's reward. Returns its description, or "" if already claimed today.
func claim_daily() -> String:
	if not daily_available():
		return ""
	daily_streak = daily_next_streak()
	daily_day = day_index()
	stats["streak"] = maxi(int(stats["streak"]), daily_streak)
	var r: Dictionary = DAILY_REWARDS[daily_slot(daily_streak)]
	var text := reward_text(r)
	_grant(r)
	_check_goals()
	state_changed.emit()
	save_game()
	return text


# ---------------------------------------------------------------- harvest festivals

func festival_active() -> bool:
	return not festival.is_empty() and clock() < float(festival["end"]) and clock() >= float(festival["start"])


func festival_mult(id: String) -> float:
	return FESTIVAL_VALUE if festival_active() and festival["crop"] == id else 1.0


func festival_time_left() -> float:
	return maxf(0.0, float(festival.get("end", 0.0)) - clock()) if festival_active() else 0.0


func next_festival_at() -> float:
	return (floorf(clock() / FESTIVAL_PERIOD) + 1.0) * FESTIVAL_PERIOD


## Starts the festival for the current time slot, if one is running and not started yet.
func _update_festival() -> void:
	var t := clock()
	var idx := int(floorf(t / FESTIVAL_PERIOD))
	var start := idx * FESTIVAL_PERIOD
	if t - start >= FESTIVAL_DURATION:
		return
	if not festival.is_empty() and int(festival["i"]) == idx:
		return
	var pool: Array = []
	for c in CROPS:
		if unlocked.has(c["id"]):
			pool.append(c["id"])
	var rng := RandomNumberGenerator.new()
	rng.seed = idx
	var id: String = pool[rng.randi() % pool.size()]
	# Tier targets scale with how many of this crop the farm could harvest in the hour.
	var cap := float(grid_size * grid_size) * FESTIVAL_DURATION * speed_mult() / float(crop(id)["time"])
	if not is_automated():
		cap *= 0.25
	var goals: Array = []
	for i in 3:
		goals.append(maxi(int(FESTIVAL_MIN[i]), int(ceil(cap * float(FESTIVAL_TIERS[i])))))
	festival = {"i": idx, "crop": id, "start": start, "end": start + FESTIVAL_DURATION, "n": 0.0, "won": 0, "goals": goals}
	toast.emit("%s Festival! %s sells for x2 for the next hour." % [crop(id)["name"], crop(id)["name"]])
	festival_changed.emit()


func _festival_add(n: float) -> void:
	festival["n"] = float(festival["n"]) + n
	while int(festival["won"]) < 3 and float(festival["n"]) >= float(festival["goals"][int(festival["won"])]):
		var tier := int(festival["won"])
		var prize: Dictionary = FESTIVAL_PRIZES[tier]
		var text := reward_text(prize)
		_grant(prize)
		festival["won"] = tier + 1
		stats["prizes"] = int(stats["prizes"]) + 1
		festival_prize.emit(tier, text)
		_check_goals()


# ---------------------------------------------------------------- goals

func goal_value(stat: String) -> float:
	match stat:
		"harvests", "lucky", "land", "crops", "mastery", "prizes", "streak":
			return float(stats.get(stat, 0))
		"automation":
			return float(int(has("sprinkler")) + int(has("harvester")) + int(has("replanter")))
		"earned":
			return total_earned
		"rebirths":
			return float(prestige_count)
		"seeds":
			return float(golden_seeds)
	return 0.0


func goal_complete(g: Dictionary) -> bool:
	return goal_value(g["stat"]) >= float(g["target"])


func goals_ready() -> int:
	var n := 0
	for g in GOALS:
		if not goals_claimed.has(g["id"]) and goal_complete(g):
			n += 1
	return n


func claim_goal(id: String) -> bool:
	for g in GOALS:
		if g["id"] == id and not goals_claimed.has(id) and goal_complete(g):
			goals_claimed[id] = true
			gems += int(g["gems"])
			_recalc_goal_bonus()
			state_changed.emit()
			coins_changed.emit()
			save_game()
			return true
	return false


func _recalc_goal_bonus() -> void:
	_goal_bonus = 0.0
	for g in GOALS:
		if goals_claimed.has(g["id"]):
			_goal_bonus += float(g["bonus"])


var _announced := {}

func _check_goals() -> void:
	for g in GOALS:
		var id: String = g["id"]
		if not goals_claimed.has(id) and not _announced.has(id) and goal_complete(g):
			_announced[id] = true
			goal_ready.emit(id)


# ---------------------------------------------------------------- simulation

func _process(delta: float) -> void:
	step(minf(delta, 1.0))
	_save_timer += delta
	if _save_timer >= 10.0:
		_save_timer = 0.0
		save_game()


## Advances the farm by `delta` seconds. Split out from _process so tests and
## the balance simulator can fast-forward time.
func step(delta: float) -> void:
	if boost_left > 0.0:
		boost_left = maxf(0.0, boost_left - delta)
	var sprink := has("sprinkler")
	var harv := has("harvester")
	var sm := speed_mult()
	_tick_timer += delta
	var tick := _tick_timer >= 1.0
	if tick:
		_tick_timer = 0.0
	var retry_replant := tick and has("replanter")
	for y in grid_size:
		for x in grid_size:
			var t: Dictionary = tiles[x + y * MAX_GRID]
			var id: String = t["c"]
			if id == "":
				if retry_replant and t["l"] != "":
					plant(Vector2i(x, y), t["l"], true)
				continue
			if sprink:
				t["w"] = true
			var p: float = t["p"]
			if p < 1.0:
				var rate := sm / float(_crop_by_id[id]["time"])
				if not t["w"]:
					rate *= UNWATERED_SPEED
				t["p"] = minf(1.0, p + delta * rate)
			if float(t["p"]) >= 1.0 and harv:
				harvest(Vector2i(x, y))
	if tick:
		_update_festival()
		if perk("auto_mastery") > 0:
			_auto_buy_mastery()
		_check_goals()
	var cutoff := clock() - 20.0
	while not _recent.is_empty() and float(_recent[0][0]) < cutoff:
		_recent.pop_front()


## Farm Manager perk: levels up the crops in use, spending up to half the coins.
func _auto_buy_mastery() -> void:
	var in_use := {}
	for y in grid_size:
		for x in grid_size:
			var t := tile(x, y)
			var id: String = t["c"] if t["c"] != "" else t["l"]
			if id != "":
				in_use[id] = true
	for id in in_use:
		var n := mastery_affordable(id, coins * 0.5)
		if n > 0:
			var cost := mastery_cost(id, n)
			coins -= cost
			mastery[id] = mastery_level(id) + n
			stats["mastery"] = maxi(int(stats["mastery"]), mastery_level(id))
			coins_changed.emit()


## Advances the farm by `seconds` of real time while the game was closed.
## Returns coins earned. Only automated farms earn money offline.
func apply_offline(seconds: float) -> float:
	var secs := minf(seconds, offline_cap_seconds())
	var sprink := has("sprinkler")
	var harv := has("harvester")
	var repl := has("replanter")
	var sm := speed_mult()
	var luck := 1.0 + lucky_chance()
	var earned := 0.0
	var harvests := 0.0
	var fest_harvests := 0.0
	var fest_crop: String = festival.get("crop", "")
	for y in grid_size:
		for x in grid_size:
			var t := tile(x, y)
			var id: String = t["c"]
			if id == "":
				continue
			var c := crop(id)
			if sprink:
				t["w"] = true
			var rate := sm / float(c["time"]) * (1.0 if t["w"] else UNWATERED_SPEED)
			var to_finish := (1.0 - float(t["p"])) / rate
			if secs < to_finish:
				t["p"] = float(t["p"]) + secs * rate
				continue
			if not harv:
				t["p"] = 1.0
				continue
			var remaining := secs - to_finish
			var val := base_value(id) * luck
			earned += val
			harvests += 1.0
			if not repl:
				t["c"] = ""
				t["p"] = 0.0
				t["w"] = false
				continue
			var cycle := float(c["time"]) / sm / (1.0 if sprink else UNWATERED_SPEED)
			var cycles := floorf(remaining / cycle)
			earned += cycles * val - (cycles + 1.0) * float(c["seed"])
			harvests += cycles
			if id == fest_crop:
				fest_harvests += cycles + 1.0
			t["p"] = (remaining - cycles * cycle) / cycle
			t["w"] = sprink
	earned = maxf(earned, 0.0)
	stats["harvests"] = int(stats["harvests"]) + int(harvests)
	# festival harvests count for the part of the time away that overlapped the festival
	if fest_harvests > 0.0 and int(festival.get("won", 3)) < 3:
		var away_start := clock() - seconds
		var overlap := minf(away_start + secs, float(festival["end"])) - maxf(away_start, float(festival["start"]))
		if overlap > 0.0:
			_festival_add(floorf(fest_harvests * overlap / secs))
	if earned > 0.0:
		coins += earned
		run_earned += earned
		total_earned += earned
		coins_changed.emit()
	_check_goals()
	return earned


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT:
			save_game()
		NOTIFICATION_APPLICATION_PAUSED:
			save_game()
			_paused_at = _last_seen
		NOTIFICATION_APPLICATION_RESUMED:
			if _paused_at > 0.0:
				_offline_from = _paused_at
				_paused_at = 0.0
				_sync_then_settle()


# ---------------------------------------------------------------- trusted time

## Works out how long the game was away, after checking the time online.
func _sync_then_settle() -> void:
	_offline_device_now = now()
	var url := TIME_SYNC_URL
	if OS.has_feature("web"):
		url = str(JavaScriptBridge.eval("location.origin + location.pathname", true))
	if url == "" or (OS.has_feature("editor") and not TIME_SYNC_IN_EDITOR) or _sync.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_settle_offline()
		return
	_sync_started = Time.get_ticks_msec()
	if _sync.request(url, ["Cache-Control: no-cache"], HTTPClient.METHOD_HEAD) != OK:
		_settle_offline()


func _on_time_sync(result: int, _code: int, headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS:
		for h in headers:
			if h.to_lower().begins_with("date:"):
				var server := parse_http_date(h.substr(5).strip_edges())
				if server > 0.0:
					# the header was sent about half a round trip ago
					var rtt := (Time.get_ticks_msec() - _sync_started) / 1000.0
					var device_now := now()
					time_offset = server + rtt * 0.5 - device_now
					if absf(time_offset) < 5.0:
						time_offset = 0.0
					elif absf(time_offset) > 300.0:
						toast.emit("Your device clock is off, so the farm is using internet time.")
					time_trusted = true
				break
	_settle_offline()


## Parses an HTTP date such as "Tue, 09 Dec 2026 05:50:00 GMT" into Unix time (0 if invalid).
static func parse_http_date(text: String) -> float:
	var parts := text.split(" ", false)
	if parts.size() < 5:
		return 0.0
	var month := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"].find(parts[2]) + 1
	var hms := parts[4].split(":")
	if month <= 0 or hms.size() != 3:
		return 0.0
	return float(Time.get_unix_time_from_datetime_dict({"year": int(parts[3]), "month": month, "day": int(parts[1]),
		"hour": int(hms[0]), "minute": int(hms[1]), "second": int(hms[2])}))


## Pays offline earnings for the time since the game last ran. Time is counted
## from the latest moment ever seen, so setting the clock back pays nothing and
## setting it forward and back again can't be repeated.
func _settle_offline() -> void:
	_update_festival()
	if _offline_from < 0.0:
		return
	var back := _offline_device_now + time_offset
	var away := back - _offline_from
	_offline_from = -1.0
	if away > 30.0:
		var earned := apply_offline(away)
		pending_offline = {"secs": away, "earned": earned}
		state_changed.emit()


# ---------------------------------------------------------------- save / load

func save_game() -> void:
	var data := {
		"v": SAVE_VERSION,
		"coins": coins,
		"gems": gems,
		"gs": golden_seeds,
		"gs_spent": seeds_spent,
		"grid": grid_size,
		"tiles": tiles,
		"unlocked": unlocked.keys(),
		"levels": levels,
		"perks": perks,
		"mastery": mastery,
		"goals": goals_claimed.keys(),
		"stats": stats,
		"sel": selected_crop,
		"run": run_earned,
		"total": total_earned,
		"pc": prestige_count,
		"boost_left": boost_left,
		"adcd": ad_cooldown_until,
		"daily_day": daily_day,
		"daily_streak": daily_streak,
		"fest": festival,
		"time": _remember_time(),
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


## The save's timestamp only ever moves forward.
func _remember_time() -> float:
	_last_seen = maxf(_last_seen, clock())
	return _last_seen


static func _int_dict(v) -> Dictionary:
	var out := {}
	if typeof(v) == TYPE_DICTIONARY:
		for k in v:
			out[str(k)] = int(v[k])
	return out


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(d) != TYPE_DICTIONARY:
		return
	coins = float(d.get("coins", START_COINS))
	gems = int(d.get("gems", START_GEMS))
	golden_seeds = int(d.get("gs", 0))
	seeds_spent = clampi(int(d.get("gs_spent", 0)), 0, golden_seeds)
	grid_size = clampi(int(d.get("grid", MIN_GRID)), MIN_GRID, MAX_GRID)
	run_earned = float(d.get("run", 0.0))
	total_earned = float(d.get("total", 0.0))
	prestige_count = int(d.get("pc", 0))
	# older saves stored when the boost ends
	boost_left = float(d.get("boost_left", maxf(0.0, float(d.get("boost", 0.0)) - now())))
	ad_cooldown_until = float(d.get("adcd", 0.0))
	daily_day = int(d.get("daily_day", -1))
	daily_streak = int(d.get("daily_streak", 0))
	festival = {}
	var fe = d.get("fest", {})
	if typeof(fe) == TYPE_DICTIONARY and fe.has("crop") and _crop_by_id.has(str(fe["crop"])) and typeof(fe.get("goals")) == TYPE_ARRAY:
		festival = {"i": int(fe.get("i", 0)), "crop": str(fe["crop"]), "start": float(fe.get("start", 0.0)),
			"end": float(fe.get("end", 0.0)), "n": float(fe.get("n", 0.0)), "won": int(fe.get("won", 0)),
			"goals": [int(fe["goals"][0]), int(fe["goals"][1]), int(fe["goals"][2])]}
	unlocked = {"wheat": true}
	for id in d.get("unlocked", []):
		if _crop_by_id.has(str(id)):
			unlocked[str(id)] = true
	levels = _int_dict(d.get("levels", {}))
	perks = _int_dict(d.get("perks", {}))
	mastery = _int_dict(d.get("mastery", {}))
	goals_claimed = {}
	for id in d.get("goals", []):
		goals_claimed[str(id)] = true
	var st = d.get("stats", {})
	if typeof(st) == TYPE_DICTIONARY:
		for k in stats.keys():
			stats[k] = int(st.get(k, stats[k]))
	stats["land"] = maxi(int(stats["land"]), grid_size)
	stats["crops"] = maxi(int(stats["crops"]), unlocked.size())
	var sel := str(d.get("sel", "wheat"))
	selected_crop = sel if unlocked.has(sel) else "wheat"
	_reset_tiles()
	var saved = d.get("tiles", [])
	if typeof(saved) == TYPE_ARRAY:
		for i in mini(saved.size(), tiles.size()):
			var s = saved[i]
			if typeof(s) != TYPE_DICTIONARY:
				continue
			var cid := str(s.get("c", ""))
			var last := str(s.get("l", ""))
			tiles[i] = {
				"c": cid if _crop_by_id.has(cid) else "",
				"p": clampf(float(s.get("p", 0.0)), 0.0, 1.0),
				"w": bool(s.get("w", false)),
				"l": last if _crop_by_id.has(last) else "",
			}
	_recalc_goal_bonus()
	# offline earnings are settled once the time has been checked (_settle_offline)
	_last_seen = float(d.get("time", 0.0))
	_offline_from = _last_seen if _last_seen > 0.0 else -1.0


func reset_progress() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	coins = START_COINS
	gems = START_GEMS
	golden_seeds = 0
	seeds_spent = 0
	grid_size = MIN_GRID
	_reset_tiles()
	unlocked = {"wheat": true}
	levels = {}
	perks = {}
	mastery = {}
	goals_claimed = {}
	_announced = {}
	stats = {"harvests": 0, "lucky": 0, "land": MIN_GRID, "crops": 1, "mastery": 1, "prizes": 0, "streak": 0}
	daily_day = -1
	daily_streak = 0
	festival = {}
	_goal_bonus = 0.0
	selected_crop = "wheat"
	run_earned = 0.0
	total_earned = 0.0
	prestige_count = 0
	boost_left = 0.0
	_last_seen = 0.0
	_offline_from = -1.0
	ad_cooldown_until = 0.0
	_recent.clear()
	state_changed.emit()
	coins_changed.emit()
	save_game()
