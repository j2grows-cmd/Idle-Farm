extends SceneTree
## Plays the game with a simple "reasonable player" strategy and fast-forwards
## time, to check the pacing of the progression. Run from the project folder:
##   godot --headless --path . -s tests/balance_sim.gd -- [hours] [taps_per_sec]
## Prints when each milestone happens and how each Rebirth run went.
## Env: SIM_LIVE=1 prints events as they happen; SIM_RUNS=n stops after n rebirths.

var g
var t := 0.0
var events: Array = []
var taps_per_sec := 3
var peak_rate := 0.0      # best automated income this run (plans don't dip right after a switch)
var last_switch := -1e9


func log_event(text: String) -> void:
	events.append("%9s  %s" % [g.fmt_time(t), text])
	if OS.has_environment("SIM_LIVE"):
		print(events[-1])


## What a crop would earn per second after ~15 minutes of saving up for its mastery.
func crop_rate(id: String) -> float:
	var budget: float = g.coins + peak_rate * 900.0 if g.is_automated() else g.coins * 0.5
	var lv: int = g.mastery_level(id) + g.mastery_affordable(id, budget)
	var mult: float = (1.0 + g.MASTERY_STEP * (lv - 1)) * pow(2.0, g.milestones_at(lv))
	var c: Dictionary = g.crop(id)
	return (float(c["value"]) * mult * g.base_income_mult() - float(c["seed"])) / g.grow_time(id)


## The best unlocked crop, but only switch when it is clearly (25%) better.
func best_crop() -> String:
	var cur := current_crop()
	if t - last_switch < 600.0 and g.unlocked.has(cur):
		return cur
	if g.festival_active() and g.festival["crop"] == cur:
		return cur
	var best := cur if g.unlocked.has(cur) else "wheat"
	var best_rate := crop_rate(best) * 1.25
	for c in g.CROPS:
		var id: String = c["id"]
		if g.unlocked.has(id) and id != best:
			var r := crop_rate(id)
			if r > best_rate:
				best_rate = r
				best = id
	return best


func current_crop() -> String:
	var t0 = g.tile(0, 0)
	return t0["c"] if t0["c"] != "" else (t0["l"] if t0["l"] != "" else g.selected_crop)


func tap_some() -> void:
	# An active player taps a few plots per second, most urgent first.
	var n: int = g.grid_size
	var done := 0
	for pass_i in 3:
		for y in n:
			for x in n:
				if done >= taps_per_sec:
					return
				var tl = g.tile(x, y)
				var ripe: bool = tl["c"] != "" and float(tl["p"]) >= 1.0
				var dry: bool = tl["c"] != "" and not tl["w"]
				var empty: bool = tl["c"] == ""
				if (pass_i == 0 and ripe) or (pass_i == 1 and dry) or (pass_i == 2 and empty):
					g.tap_tile(Vector2i(x, y))
					done += 1


func shop() -> void:
	for i in 40:
		# automation first
		var bought := false
		for id in ["sprinkler", "harvester", "replanter"]:
			if not g.has(id) and g.coins >= g.upgrade_cost(g.upgrade_def(id)):
				g.buy_upgrade(id)
				log_event("bought " + id)
				bought = true
		if bought:
			continue
		# otherwise the cheapest affordable useful thing
		var options: Array = []
		var cur := current_crop()
		# saving up to switch crops: put mastery into the crop we're switching to
		var target := best_crop()
		if target == cur or not g.is_automated():
			options.append(["mastery", g.mastery_cost(cur, 1)])
		var nxt: Dictionary = g.next_locked_crop()
		if not nxt.is_empty():
			options.append(["unlock", float(nxt["unlock"])])
		if g.grid_size < g.MAX_GRID:
			options.append(["land", g.expansion_cost()])
		for id in ["market", "fertilizer", "lucky"]:
			var u: Dictionary = g.upgrade_def(id)
			if not g.upgrade_maxed(u):
				options.append([id, g.upgrade_cost(u)])
		if options.is_empty():
			break
		options.sort_custom(func(a, b): return a[1] < b[1])
		var choice = options[0]
		if g.coins < float(choice[1]):
			break
		match choice[0]:
			"mastery":
				g.buy_mastery(cur, 1)
			"unlock":
				g.unlock_crop(nxt["id"])
				log_event("unlocked %s" % nxt["name"])
			"land":
				g.expand_land()
				log_event("land %dx%d" % [g.grid_size, g.grid_size])
			_:
				g.buy_upgrade(choice[0])
	# join a running festival by planting its crop everywhere (if seeds are affordable)
	if g.festival_active() and int(g.festival["won"]) < 3 and g.unlocked.has(g.festival["crop"]):
		var fc: String = g.festival["crop"]
		if current_crop() != fc and g.coins >= float(g.crop(fc)["seed"]) * g.grid_size * g.grid_size:
			g.selected_crop = fc
			g.swap_all()
			last_switch = t
			log_event("festival: planted %s" % fc)
		return
	# switch the farm to the best crop when we can afford to replant
	var best := best_crop()
	if best != current_crop():
		var cost: float = float(g.crop(best)["seed"]) * g.grid_size * g.grid_size
		if g.coins >= cost:
			g.selected_crop = best
			g.swap_all()
			g.fill_empty()
			last_switch = t
	elif not g.has("replanter"):
		g.selected_crop = best
	# never leave plots empty because the selected seed is too expensive
	if g.coins < float(g.crop(g.selected_crop)["seed"]):
		g.selected_crop = g.best_affordable_crop()


func buy_perks() -> void:
	var order := ["head_start", "keep_replanter", "auto_mastery", "seed_catalog", "surveyor", "green_thumb", "nest_egg", "long_nap"]
	var progress := true
	while progress:
		progress = false
		for id in order:
			var p: Dictionary = g.perk_def(id)
			if not g.perk_maxed(p) and g.seeds_available() >= g.perk_cost(p):
				g.buy_perk(id)
				log_event("  perk " + id)
				progress = true
				break


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var hours := float(args[0]) if args.size() > 0 else 8.0
	taps_per_sec = int(args[1]) if args.size() > 1 else 3
	g = root.get_node("Game")
	g.reset_progress()
	# a fake clock (starting 9am UTC) drives festivals, daily rewards and boosts
	var clock0 := 1_800_000_000.0 - fmod(1_800_000_000.0, 86400.0) + 9.0 * 3600.0
	var milestones := [1e3, 1e4, 1e5, 1e6, 1e7, 1e8, 1e9, 1e10, 1e11, 1e12, 1e13, 1e14, 1e15]
	var mi := 0
	var last_fest := -1
	var fest_reported := false
	var run_start := 0.0
	var next_report := 0.0
	while t < hours * 3600.0:
		if not g.has("harvester"):
			tap_some()
		elif g.fill_empty() > 0:
			pass
		g.time_override = clock0 + t
		if g.daily_available():
			log_event("daily reward day %d: %s" % [g.daily_slot(g.daily_next_streak()) + 1, g.claim_daily()])
		if g.is_automated():
			peak_rate = maxf(peak_rate, g.automated_rate())
		shop()
		g.step(1.0)
		t += 1.0
		if last_fest >= 0 and not g.festival_active() and not fest_reported:
			fest_reported = true
			log_event("festival over: %d harvests, %d prizes" % [int(g.festival["n"]), int(g.festival["won"])])
		if int(g.festival.get("i", -1)) != last_fest and g.festival_active():
			fest_reported = false
			last_fest = int(g.festival["i"])
			log_event("festival %s, goals %s" % [g.festival["crop"], str(g.festival["goals"])])
		while mi < milestones.size() and g.total_earned >= milestones[mi]:
			log_event("lifetime %s" % g.fmt(milestones[mi]))
			mi += 1
		if t >= next_report:
			next_report += 1800.0
			log_event("[status] %s/s  mastery %s Lv%d  seeds +%d (own %d)" % [g.fmt(g.income_per_sec()), current_crop(), g.mastery_level(current_crop()), g.prestige_gain(), g.golden_seeds])
		# Rebirth rule of thumb: when it would at least double your seeds (min 4),
		# and the run has lasted at least 10 minutes.
		var gain: int = g.prestige_gain()
		if gain >= maxi(4, g.golden_seeds) and t - run_start >= 600.0:
			log_event("REBIRTH #%d after %s: +%d seeds (total %d)" % [g.prestige_count + 1, g.fmt_time(t - run_start), gain, g.golden_seeds + gain])
			g.do_prestige()
			run_start = t
			peak_rate = 0.0
			buy_perks()
			if OS.has_environment("SIM_RUNS") and g.prestige_count >= int(OS.get_environment("SIM_RUNS")):
				break
	for e in events:
		print(e)
	print("final: lifetime %s, seeds %d, goals ready %d, festival prizes %d" % [g.fmt(g.total_earned), g.golden_seeds, g.goals_ready(), int(g.stats["prizes"])])
	g.reset_progress()
	quit()
