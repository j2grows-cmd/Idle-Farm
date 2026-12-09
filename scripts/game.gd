extends Node
## Global game state, economy rules, automation and save/load.
## Registered as the "Game" autoload.

signal coins_changed
signal state_changed
signal harvested(tile: Vector2i, amount: float, crop_id: String, lucky: bool, manual: bool)
signal planted(tile: Vector2i)
signal toast(msg: String)

const SAVE_PATH := "user://idle_acres_save.json"
const SAVE_VERSION := 1
const MIN_GRID := 3
const MAX_GRID := 10
const START_COINS := 10.0
const START_GEMS := 20
const UNWATERED_SPEED := 0.25
const BASE_OFFLINE_HOURS := 2.0
const PRESTIGE_MIN := 1_000_000.0
const AD_COOLDOWN := 180.0

# Cost to grow the farm from NxN to (N+1)x(N+1), starting at 3x3.
const LAND_COSTS := [250.0, 1500.0, 8000.0, 40000.0, 200000.0, 1000000.0, 5000000.0]

const CROPS := [
	{"id": "wheat", "name": "Wheat", "unlock": 0.0, "seed": 1.0, "time": 5.0, "value": 4.0},
	{"id": "carrot", "name": "Carrot", "unlock": 60.0, "seed": 4.0, "time": 10.0, "value": 14.0},
	{"id": "corn", "name": "Corn", "unlock": 400.0, "seed": 15.0, "time": 20.0, "value": 55.0},
	{"id": "tomato", "name": "Tomato", "unlock": 2500.0, "seed": 60.0, "time": 40.0, "value": 230.0},
	{"id": "pumpkin", "name": "Pumpkin", "unlock": 15000.0, "seed": 250.0, "time": 75.0, "value": 1000.0},
	{"id": "strawberry", "name": "Strawberry", "unlock": 90000.0, "seed": 1000.0, "time": 120.0, "value": 4200.0},
	{"id": "sunflower", "name": "Sunflower", "unlock": 600000.0, "seed": 4500.0, "time": 200.0, "value": 19000.0},
	{"id": "golden_wheat", "name": "Golden Wheat", "unlock": 4000000.0, "seed": 20000.0, "time": 320.0, "value": 90000.0},
]

const UPGRADES := [
	{"id": "sprinkler", "name": "Sprinkler System", "icon": "water", "type": "once", "cost": 150.0,
		"desc": "Waters every plot automatically. Dry plots grow at 25% speed."},
	{"id": "harvester", "name": "Harvest Bot", "icon": "bot", "type": "once", "cost": 800.0,
		"desc": "Harvests ripe crops for you, even while you're away."},
	{"id": "replanter", "name": "Auto-Replanter", "icon": "cycle", "type": "once", "cost": 2500.0,
		"desc": "Replants the same crop after each harvest. Pays the seed cost."},
	{"id": "fertilizer", "name": "Fertilizer", "icon": "bag", "type": "level", "cost": 200.0, "scale": 2.1, "max": 25,
		"desc": "+20% growth speed per level."},
	{"id": "market", "name": "Market Stall", "icon": "coin", "type": "level", "cost": 500.0, "scale": 2.3, "max": 30,
		"desc": "+25% crop sell price per level."},
	{"id": "lucky", "name": "Lucky Clover", "icon": "clover", "type": "level", "cost": 1200.0, "scale": 2.6, "max": 15,
		"desc": "+4% chance per level to harvest double."},
	{"id": "silo", "name": "Storage Silo", "icon": "silo", "type": "level", "cost": 1000.0, "scale": 3.0, "max": 11,
		"desc": "+2 hours of offline earnings per level (base 2 hours)."},
]

var coins := START_COINS
var gems := START_GEMS
var golden_seeds := 0
var grid_size := MIN_GRID
var tiles: Array = []
var unlocked := {"wheat": true}
var levels := {}
var selected_crop := "wheat"
var run_earned := 0.0
var total_earned := 0.0
var prestige_count := 0
var boost_until := 0.0
var ad_cooldown_until := 0.0
## Set on load when the farm worked while the app was closed: {"secs": float, "earned": float}.
var pending_offline := {}

var _recent: Array = []
var _save_timer := 0.0
var _replant_timer := 0.0
var _paused_at := 0.0
var _crop_by_id := {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	for c in CROPS:
		_crop_by_id[c["id"]] = c
	_rng.randomize()
	_reset_tiles()
	load_game()


# ---------------------------------------------------------------- helpers

static func now() -> float:
	return Time.get_unix_time_from_system()


static func fmt(n: float) -> String:
	var units := ["", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"]
	var v := n
	var i := 0
	while absf(v) >= 1000.0 and i < units.size() - 1:
		v /= 1000.0
		i += 1
	if i == 0:
		if absf(v) < 10.0 and v != floorf(v):
			return "%.1f" % v
		return str(int(floorf(v)))
	var pattern := "%.2f" if absf(v) < 10.0 else ("%.1f" if absf(v) < 100.0 else "%.0f")
	return (pattern % v) + units[i]


static func fmt_time(secs: float) -> String:
	var s := int(secs)
	if s < 60:
		return "%ds" % s
	if s < 3600:
		return "%dm %ds" % [s / 60, s % 60]
	return "%dh %dm" % [s / 3600, (s % 3600) / 60]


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


func boost_active() -> bool:
	return now() < boost_until


func speed_mult() -> float:
	return 1.0 + 0.2 * lvl("fertilizer")


func base_income_mult() -> float:
	return (1.0 + 0.25 * lvl("market")) * (1.0 + 0.1 * golden_seeds)


func income_mult() -> float:
	return base_income_mult() * (2.0 if boost_active() else 1.0)


func sell_value(id: String) -> float:
	return float(crop(id).get("value", 0.0)) * income_mult()


func lucky_chance() -> float:
	return 0.04 * lvl("lucky")


func offline_cap_seconds() -> float:
	return (BASE_OFFLINE_HOURS + 2.0 * lvl("silo")) * 3600.0


func grow_time(id: String) -> float:
	return float(crop(id).get("time", 1.0)) / speed_mult()


## Average coins per second over the last 20 seconds of play.
func income_per_sec() -> float:
	var total := 0.0
	for e in _recent:
		total += float(e[1])
	return total / 20.0


## Steady-state income for a fully automated farm (used for the shop's coin sack).
func automated_rate() -> float:
	var r := 0.0
	for y in grid_size:
		for x in grid_size:
			var t := tile(x, y)
			var id: String = t["c"] if t["c"] != "" else t["l"]
			if id == "":
				continue
			var c := crop(id)
			r += (float(c["value"]) * base_income_mult() - float(c["seed"])) / grow_time(id)
	return maxf(r, 0.0)


# ---------------------------------------------------------------- coins & gems

func add_coins(amount: float, earned: bool = true) -> void:
	coins += amount
	if earned:
		run_earned += amount
		total_earned += amount
		_recent.append([now(), amount])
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
	boost_until = maxf(boost_until, now()) + minutes * 60.0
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
	toast.emit("%s unlocked!" % crop(id)["name"])
	state_changed.emit()
	save_game()
	return true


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
	var cap: int = 1 if u["type"] == "once" else int(u["max"])
	return lvl(u["id"]) >= cap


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
	toast.emit("Your farm is now %dx%d!" % [grid_size, grid_size])
	state_changed.emit()
	save_game()
	return true


# ---------------------------------------------------------------- prestige

func prestige_gain() -> int:
	if run_earned < PRESTIGE_MIN:
		return 0
	return int(floor(2.0 * sqrt(run_earned / PRESTIGE_MIN)))


func do_prestige() -> bool:
	var g := prestige_gain()
	if g <= 0:
		return false
	golden_seeds += g
	prestige_count += 1
	coins = START_COINS
	grid_size = MIN_GRID
	_reset_tiles()
	unlocked = {"wheat": true}
	levels = {}
	selected_crop = "wheat"
	run_earned = 0.0
	_recent.clear()
	toast.emit("Reborn with %d Golden Seeds! All income +%d%%." % [golden_seeds, golden_seeds * 10])
	state_changed.emit()
	coins_changed.emit()
	save_game()
	return true


# ---------------------------------------------------------------- simulation

func _process(delta: float) -> void:
	delta = minf(delta, 1.0)
	var sprink := has("sprinkler")
	var harv := has("harvester")
	var sm := speed_mult()
	_replant_timer += delta
	var retry_replant := has("replanter") and _replant_timer >= 1.0
	if retry_replant:
		_replant_timer = 0.0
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

	var cutoff := now() - 20.0
	while not _recent.is_empty() and float(_recent[0][0]) < cutoff:
		_recent.pop_front()

	_save_timer += delta
	if _save_timer >= 10.0:
		_save_timer = 0.0
		save_game()


## Advances the farm by `seconds` of real time while the game was closed.
## Returns coins earned. Only automated farms earn money offline.
func apply_offline(seconds: float) -> float:
	var secs := minf(seconds, offline_cap_seconds())
	var sprink := has("sprinkler")
	var harv := has("harvester")
	var repl := has("replanter")
	var sm := speed_mult()
	var mult := base_income_mult() * (1.0 + lucky_chance())
	var earned := 0.0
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
			var val := float(c["value"]) * mult
			earned += val
			if not repl:
				t["c"] = ""
				t["p"] = 0.0
				t["w"] = false
				continue
			var cycle := float(c["time"]) / sm / (1.0 if sprink else UNWATERED_SPEED)
			var cycles := floorf(remaining / cycle)
			earned += cycles * val - (cycles + 1.0) * float(c["seed"])
			t["p"] = (remaining - cycles * cycle) / cycle
			t["w"] = sprink
	earned = maxf(earned, 0.0)
	if earned > 0.0:
		coins += earned
		run_earned += earned
		total_earned += earned
		coins_changed.emit()
	return earned


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT:
			save_game()
		NOTIFICATION_APPLICATION_PAUSED:
			_paused_at = now()
			save_game()
		NOTIFICATION_APPLICATION_RESUMED:
			if _paused_at > 0.0:
				var away := now() - _paused_at
				_paused_at = 0.0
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
		"grid": grid_size,
		"tiles": tiles,
		"unlocked": unlocked.keys(),
		"levels": levels,
		"sel": selected_crop,
		"run": run_earned,
		"total": total_earned,
		"pc": prestige_count,
		"boost": boost_until,
		"adcd": ad_cooldown_until,
		"time": now(),
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(d) != TYPE_DICTIONARY:
		return
	coins = float(d.get("coins", START_COINS))
	gems = int(d.get("gems", START_GEMS))
	golden_seeds = int(d.get("gs", 0))
	grid_size = clampi(int(d.get("grid", MIN_GRID)), MIN_GRID, MAX_GRID)
	run_earned = float(d.get("run", 0.0))
	total_earned = float(d.get("total", 0.0))
	prestige_count = int(d.get("pc", 0))
	boost_until = float(d.get("boost", 0.0))
	ad_cooldown_until = float(d.get("adcd", 0.0))
	unlocked = {"wheat": true}
	for id in d.get("unlocked", []):
		if _crop_by_id.has(str(id)):
			unlocked[str(id)] = true
	levels = {}
	var lv = d.get("levels", {})
	if typeof(lv) == TYPE_DICTIONARY:
		for k in lv:
			levels[str(k)] = int(lv[k])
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
	var away := now() - float(d.get("time", now()))
	if away > 30.0:
		var earned := apply_offline(away)
		pending_offline = {"secs": away, "earned": earned}


func reset_progress() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	coins = START_COINS
	gems = START_GEMS
	golden_seeds = 0
	grid_size = MIN_GRID
	_reset_tiles()
	unlocked = {"wheat": true}
	levels = {}
	selected_crop = "wheat"
	run_earned = 0.0
	total_earned = 0.0
	prestige_count = 0
	boost_until = 0.0
	ad_cooldown_until = 0.0
	_recent.clear()
	state_changed.emit()
	coins_changed.emit()
	save_game()
