extends SceneTree
## Renders the game and saves screenshots (needs a display, e.g. xvfb-run).
##   godot --path . --rendering-driver opengl3 -s tests/screenshot.gd -- <out_dir> <scenario>
## Scenarios: start, mid, late, offline, crops, farm, goals, rebirth, shop, settings, daily, festival

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://"
	var scenario := args[1] if args.size() > 1 else "start"
	await process_frame
	var g = root.get_node("Game")
	g.reset_progress()
	g.daily_day = g.day_index()  # no daily popup unless asked for
	match scenario:
		"daily":
			g.coins = 2400.0
			g.daily_day = g.day_index() - 1
			g.daily_streak = 2
		"start":
			g.coins = 40.0
			g.tap_tile(Vector2i(0, 0))
			g.tap_tile(Vector2i(0, 0))
			g.tap_tile(Vector2i(1, 0))
			g.tap_tile(Vector2i(0, 1))
			g.tap_tile(Vector2i(0, 1))
			g.tap_tile(Vector2i(2, 2))
			g.tile(0, 0)["p"] = 1.0
			g.tile(1, 0)["p"] = 0.5
			g.tile(0, 1)["p"] = 0.75
		"mid":
			g.coins = 1e6
			for id in ["sprinkler", "harvester"]:
				g.buy_upgrade(id)
			for i in 3:
				g.expand_land()
			for id in ["carrot", "corn", "tomato", "pumpkin"]:
				g.unlock_crop(id)
			var ids := ["wheat", "carrot", "corn", "tomato", "pumpkin"]
			for y in g.grid_size:
				for x in g.grid_size:
					g.selected_crop = ids[(x + y * 2) % ids.size()]
					g.plant(Vector2i(x, y), g.selected_crop, true)
					g.tile(x, y)["p"] = fmod((x * 0.37 + y * 0.21), 0.99)
			g.coins = 18450.0
			g.levels["harvester"] = 0
		"late":
			g.coins = 1e12
			for id in ["sprinkler", "harvester", "replanter"]:
				g.buy_upgrade(id)
			while g.grid_size < g.MAX_GRID:
				g.expand_land()
			for c in g.CROPS:
				g.unlock_crop(c["id"])
			var ids := ["strawberry", "sunflower", "golden_wheat", "pumpkin"]
			for y in g.grid_size:
				for x in g.grid_size:
					g.plant(Vector2i(x, y), ids[(x / 3 + y / 3) % ids.size()], true)
					g.tile(x, y)["p"] = 0.3 + fmod(x * 0.17 + y * 0.29, 0.69)
			g.golden_seeds = 12
			g.coins = 3.2e9
			g.add_boost(12)
		"offline":
			g.coins = 5000.0
			g.pending_offline = {"secs": 3.0 * 3600.0 + 640.0, "earned": 48250.0}
		"crops", "goals", "festival":
			g.coins = 1e6
			for id in ["sprinkler", "harvester"]:
				g.buy_upgrade(id)
			g.expand_land()
			for id in ["carrot", "corn", "tomato"]:
				g.unlock_crop(id)
			g.fill_empty()
			g.mastery = {"wheat": 23, "carrot": 12, "corn": 4}
			g.stats["mastery"] = 23
			g.stats["harvests"] = 640
			g.claim_goal("harvest_10")
			g.claim_goal("auto_1")
			g.coins = 9800.0
			if scenario == "festival":
				for id in ["replanter"]:
					g.levels[id] = 1
				g.time_override = 1000.0 * g.FESTIVAL_PERIOD + 1210.0
				g.festival = {}
				g._update_festival()
				g._festival_add(float(g.festival["goals"][0]) + 7.0)
		"rebirth":
			g.coins = 1e7
			for id in ["sprinkler", "harvester", "replanter"]:
				g.buy_upgrade(id)
			g.golden_seeds = 14
			g.seeds_spent = 6
			g.perks = {"head_start": 1, "green_thumb": 2}
			g.total_earned = 5.2e9
			g.prestige_count = 3
			g.coins = 2.4e6
		"shop", "farm", "settings":
			g.coins = 2600.0
			g.buy_upgrade("sprinkler")
	change_scene_to_file("res://scenes/main.tscn")
	for i in 40:
		await process_frame
	if scenario in ["shop", "farm", "settings", "crops", "goals", "rebirth", "festival"]:
		var hud = current_scene.get_child(2).get_child(0)
		hud.open_tab({"settings": "shop", "festival": "goals"}.get(scenario, scenario))
		for i in 20:
			await process_frame
		if scenario == "settings":
			hud.sheet_scroll.scroll_vertical = 100000
			for i in 10:
				await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out.path_join("shot_%s.png" % scenario))
	print("saved ", scenario, " ", img.get_size())
	g.reset_progress()
	quit()
