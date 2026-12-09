extends SceneTree
## Headless logic test. Run from the project folder:
##   godot --headless --path . -s tests/smoke_test.gd

var failures := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok   ", msg)
	else:
		failures += 1
		printerr("  FAIL ", msg)


func _initialize() -> void:
	await process_frame
	var g = root.get_node("Game")
	g.reset_progress()
	print("Idle Acres smoke test")

	check(g.grid_size == 3, "starts with a 3x3 farm")
	check(g.coins == 10.0, "starts with 10 coins")

	check(g.tap_tile(Vector2i(0, 0)) == "plant", "tap on empty soil plants wheat")
	check(g.coins == 9.0, "planting wheat costs 1 coin")
	check(g.tap_tile(Vector2i(0, 0)) == "water", "second tap waters")
	g._process(1.0)
	var p: float = g.tile(0, 0)["p"]
	check(absf(p - 0.05) < 0.001, "watered wheat grows 5%% per second (got %.3f)" % p)
	for i in 20:
		g._process(1.0)
	check(g.tap_tile(Vector2i(0, 0)) == "harvest", "ripe crop harvests")
	check(g.coins == 13.0, "harvest pays 4 coins (have %s)" % g.coins)

	g.tap_tile(Vector2i(1, 1))
	g._process(1.0)
	check(absf(float(g.tile(1, 1)["p"]) - 0.0125) < 0.001, "dry crops grow at 25% speed")

	g.coins = 1e9
	check(g.buy_upgrade("sprinkler"), "buy sprinkler")
	check(not g.buy_upgrade("sprinkler"), "sprinkler is a one-time purchase")
	check(g.buy_upgrade("harvester") and g.buy_upgrade("replanter"), "buy harvester + replanter")
	check(g.buy_upgrade("fertilizer") and g.lvl("fertilizer") == 1, "fertilizer levels up")
	check(g.fill_empty() == 8, "fill empty plants the remaining 8 plots")
	var before: float = g.coins
	for i in 120:
		g._process(0.5)
	check(g.coins > before, "automation earns coins on its own")
	check(g.tile(2, 2)["c"] == "wheat", "replanter keeps plots planted")

	check(g.expand_land() and g.grid_size == 4, "expand to 4x4")
	check(g.unlock_crop("carrot") and g.selected_crop == "carrot", "unlock carrot selects it")
	check(g.swap_all() == 16, "swap all replants 16 plots with carrots")

	# offline progress
	g.save_game()
	var c0: float = g.coins
	var earned: float = g.apply_offline(3600.0)
	check(earned > 0.0 and g.coins > c0, "automated farm earns offline (%s)" % g.fmt(earned))
	var capped: float = g.apply_offline(1e7)
	check(capped <= g.automated_rate() * g.offline_cap_seconds() * 1.2 + 1.0, "offline earnings are capped")
	check(g.offline_cap_seconds() == 4.0 * 3600.0, "offline cap starts at 4 hours")
	var silo_lv: int = g.lvl("silo")
	var nap_lv: int = g.perk("long_nap")
	g.levels["silo"] = 4
	g.perks["long_nap"] = 3
	check(g.offline_cap_seconds() == 24.0 * 3600.0 and g.upgrade_maxed(g.upgrade_def("silo")) and g.perk_maxed(g.perk_def("long_nap")), "Silo + Long Nap max out at 24 hours")
	g.levels["silo"] = silo_lv
	g.perks["long_nap"] = nap_lv

	# save / load round trip
	g.save_game()
	var coins_saved: float = g.coins
	g.coins = 0.0
	g.grid_size = 3
	g.load_game()
	check(absf(g.coins - coins_saved) / coins_saved < 0.01, "load restores coins")
	check(g.grid_size == 4 and g.has("replanter"), "load restores land and upgrades")

	# crop mastery
	check(g.mastery_level("wheat") == 1 and absf(g.mastery_mult("wheat") - 1.0) < 1e-6, "mastery starts at level 1 (x1)")
	check(g.milestones_at(9) == 0 and g.milestones_at(10) == 1 and g.milestones_at(25) == 2 and g.milestones_at(100) == 4, "mastery milestones at 10, 25, then every 50")
	var c1: float = g.mastery_cost("wheat", 1)
	check(absf(g.mastery_cost("wheat", 2) - c1 * (1.0 + g.MASTERY_GROWTH)) < 0.01, "mastery levels get more expensive")
	g.coins = g.mastery_cost("wheat", 9)
	check(g.mastery_affordable("wheat") == 9, "mastery_affordable matches mastery_cost")
	check(g.buy_mastery("wheat", 100) == 9 and g.mastery_level("wheat") == 10, "buy max mastery stops at what you can afford")
	check(absf(g.mastery_mult("wheat") - (1.0 + 0.25 * 9) * 2.0) < 1e-6, "level 10 hits the first x2 milestone")
	check(g.coins < 1.0, "mastery spends the coins")

	# goals
	check(g.goals_ready() > 0, "early goals are ready to claim")
	var gems0: int = g.gems
	var mult0: float = g.goal_mult()
	check(g.claim_goal("land_4") and g.gems == gems0 + 5, "claiming a goal pays gems")
	check(g.goal_mult() > mult0, "claimed goals add permanent income")
	check(not g.claim_goal("land_4"), "a goal can only be claimed once")
	check(not g.claim_goal("land_10"), "unfinished goals cannot be claimed")

	# rebirth: cube-root Golden Seeds from lifetime earnings
	var D: float = g.SEED_DIVISOR
	check(g.seeds_for(D * 0.999) == 0 and g.seeds_for(D) == 1 and g.seeds_for(8.0 * D) == 2 and g.seeds_for(1000.0 * D) == 10, "seeds grow with the cube root of lifetime earnings")
	g.total_earned = 27.0 * D
	check(g.prestige_gain() == 3, "27x the seed divisor in lifetime earnings gives 3 golden seeds")
	check(absf(g.next_seed_at() - 64.0 * D) < 1.0, "next seed at 64x the divisor")
	check(g.do_prestige(), "rebirth works")
	check(g.grid_size == 3 and g.levels.is_empty() and g.mastery.is_empty() and g.golden_seeds == 3, "rebirth resets the farm and mastery, keeps seeds")
	check(g.prestige_gain() == 0, "no new seeds until lifetime earnings grow")
	check(g.selected_crop == "wheat" and g.unlocked.size() == 1, "rebirth resets crops to wheat")
	check(absf(g.seed_mult() - 1.3) < 1e-6, "golden seeds boost income by 10% each")
	check(absf(g.sell_value("wheat") - 4.0 * 1.3 * g.goal_mult()) < 0.001, "sell value includes seed and goal bonuses")

	# seed vault perks
	check(g.buy_perk("head_start") and g.has("sprinkler") and g.has("harvester"), "Head Start grants sprinkler + harvester now")
	check(g.seeds_available() == 1 and g.golden_seeds == 3, "spending seeds keeps their income bonus")
	check(not g.buy_perk("head_start"), "Head Start is one-time")
	check(not g.buy_perk("seed_catalog"), "cannot afford perks without seeds")
	check(g.buy_perk("green_thumb") and absf(g.speed_mult() - 1.25) < 1e-6, "Green Thumb speeds up growth")
	g.golden_seeds = 100
	check(g.buy_perk("surveyor") and g.grid_size == 4, "Surveyor grows the farm right away")
	check(g.buy_perk("seed_catalog") and g.buy_perk("nest_egg"), "buy Seed Catalog + Nest Egg")
	g.coins = 1e6
	g.unlock_crop("carrot")
	g.unlock_crop("corn")
	g.total_earned = 1e9 * D
	check(g.do_prestige(), "second rebirth")
	check(g.unlocked.has("corn") and g.grid_size == 4 and g.has("sprinkler"), "perks carry over into the new run")
	check(g.coins == 100.0, "Nest Egg starts the run with 100 coins")
	check(g.selected_crop == "carrot", "after rebirth the best crop you can afford to fill the farm is selected (%s)" % g.selected_crop)

	# Farm Manager buys mastery on its own
	g.golden_seeds += 60
	check(g.buy_perk("auto_mastery"), "buy Farm Manager")
	g.fill_empty()
	g.coins = 1e7
	g.step(1.0)
	check(g.mastery_level("carrot") > 1 and g.coins >= 0.4e7, "Farm Manager spends up to half the coins on mastery")

	# daily login rewards (driven by a fake clock)
	g.time_override = 2_000_000_000.0
	g.daily_day = -1
	g.daily_streak = 0
	check(g.daily_available() and g.daily_next_streak() == 1, "daily reward is ready on day one")
	var gem_d: int = g.gems
	check(g.claim_daily() != "" and not g.daily_available(), "claim the daily reward once per day")
	check(g.claim_daily() == "", "cannot claim twice in one day")
	g.time_override += 86400.0
	check(g.daily_next_streak() == 2 and g.claim_daily().contains("10 gems") and g.gems == gem_d + 10, "day 2 continues the streak and pays 10 gems")
	g.time_override += 3.0 * 86400.0
	check(g.daily_next_streak() == 1, "missing a day restarts the streak")
	check(int(g.stats["streak"]) == 2, "best streak is tracked for goals")

	# harvest festivals
	g.time_override = 1000.0 * g.FESTIVAL_PERIOD + 60.0
	g.festival = {}
	g.step(1.0)
	check(g.festival_active() and g.unlocked.has(g.festival["crop"]), "a festival starts on schedule with an unlocked crop")
	var fc: String = g.festival["crop"]
	check(absf(g.base_value(fc) / g.festival_mult(fc) * 2.0 - g.base_value(fc)) < 1e-6 and g.festival_mult(fc) == 2.0, "the festival crop sells for x2")
	var gem_f: int = g.gems
	var p0: int = int(g.stats["prizes"])
	g._festival_add(float(g.festival["goals"][1]))
	check(int(g.festival["won"]) == 2 and int(g.stats["prizes"]) == p0 + 2 and g.gems == gem_f + 25, "reaching festival targets awards prizes")
	g.time_override = 1000.0 * g.FESTIVAL_PERIOD + g.FESTIVAL_DURATION + 5.0
	check(not g.festival_active() and g.festival_mult(fc) == 1.0, "festival ends after an hour")
	check(absf(g.next_festival_at() - 1001.0 * g.FESTIVAL_PERIOD) < 1.0, "next festival 4 hours after the last")
	g.save_game()
	g.festival = {}
	g.load_game()
	check(g.festival.get("crop", "") == fc and int(g.festival["won"]) == 2, "festival progress is saved")
	g.time_override = -1.0

	# clock-change protection
	var d_unix: float = Time.get_unix_time_from_datetime_string("2026-12-09T05:50:07")
	check(g.parse_http_date("Wed, 09 Dec 2026 05:50:07 GMT") == d_unix, "parses the server's Date header")
	check(g.parse_http_date("garbage") == 0.0, "ignores a bad Date header")
	g.pending_offline = {}
	g._last_seen = 0.0   # earlier tests ran on a fake clock years ahead
	g.save_game()
	var seen: float = g._last_seen
	g._offline_from = seen + 86400.0    # the clock was pushed a day ahead last time
	g._offline_device_now = g.now()
	g._settle_offline()
	check(g.pending_offline.is_empty(), "setting the clock back pays no offline earnings")
	g._offline_from = seen - 3600.0
	g._settle_offline()
	check(not g.pending_offline.is_empty() and float(g.pending_offline["secs"]) > 3500.0, "real time away is still paid")
	g.pending_offline = {}
	g._last_seen = seen + 86400.0
	g.save_game()
	check(g._last_seen == seen + 86400.0, "the save time never moves backwards")
	g._last_seen = seen
	g.boost_left = 0.0
	g.add_boost(1.0)
	g.time_override = 1e9
	check(g.boost_active(), "boosts don't depend on the clock")
	g.time_override = -1.0
	for i in 61:
		g.step(1.0)
	check(not g.boost_active(), "boosts count down with play time")

	check(g.fmt(1234.0) == "1.23K" and g.fmt(5.6e9) == "5.60B", "number formatting")

	# audio
	var au = root.get_node("Audio")
	check(au.SFX.size() == 13, "13 sound effects loaded")
	var was: bool = au.sfx_enabled
	au.set_sfx_enabled(false)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "sound effects can be muted")
	au.set_sfx_enabled(was)
	au.play("harvest")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")) != was, "sound effects restore their setting")

	g.reset_progress()
	print("FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
