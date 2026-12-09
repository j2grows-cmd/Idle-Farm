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
	check(absf(p - 0.2) < 0.001, "watered wheat grows 20%% per second (got %.3f)" % p)
	for i in 5:
		g._process(1.0)
	check(g.tap_tile(Vector2i(0, 0)) == "harvest", "ripe crop harvests")
	check(g.coins == 13.0, "harvest pays 4 coins (have %s)" % g.coins)

	g.tap_tile(Vector2i(1, 1))
	g._process(1.0)
	check(absf(float(g.tile(1, 1)["p"]) - 0.05) < 0.001, "dry crops grow at 25% speed")

	g.coins = 1e9
	check(g.buy_upgrade("sprinkler"), "buy sprinkler")
	check(not g.buy_upgrade("sprinkler"), "sprinkler is a one-time purchase")
	check(g.buy_upgrade("harvester") and g.buy_upgrade("replanter"), "buy harvester + replanter")
	check(g.buy_upgrade("fertilizer") and g.lvl("fertilizer") == 1, "fertilizer levels up")
	check(g.fill_empty() == 8, "fill empty plants the remaining 8 plots")
	var before: float = g.coins
	for i in 30:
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

	# save / load round trip
	g.save_game()
	var coins_saved: float = g.coins
	g.coins = 0.0
	g.grid_size = 3
	g.load_game()
	check(absf(g.coins - coins_saved) / coins_saved < 0.01, "load restores coins")
	check(g.grid_size == 4 and g.has("replanter"), "load restores land and upgrades")

	# prestige
	g.run_earned = 4e6
	check(g.prestige_gain() == 4, "4M earned gives 4 golden seeds")
	check(g.do_prestige(), "rebirth works")
	check(g.grid_size == 3 and g.levels.is_empty() and g.golden_seeds == 4, "rebirth resets the farm, keeps seeds")
	check(absf(g.sell_value("wheat") - 4.0 * 1.4) < 0.001, "golden seeds boost income by 10% each")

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
