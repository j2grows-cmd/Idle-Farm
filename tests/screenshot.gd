extends SceneTree
## Renders the game and saves screenshots (needs a display, e.g. xvfb-run).
##   godot --path . --rendering-driver opengl3 -s tests/screenshot.gd -- <out_dir> <scenario>
## Scenarios: start, mid, late

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://"
	var scenario := args[1] if args.size() > 1 else "start"
	await process_frame
	var g = root.get_node("Game")
	g.reset_progress()
	match scenario:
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
		"shop", "upgrades", "settings":
			g.coins = 2600.0
			g.buy_upgrade("sprinkler")
	change_scene_to_file("res://scenes/main.tscn")
	for i in 40:
		await process_frame
	if scenario in ["shop", "upgrades", "settings"]:
		var hud = current_scene.get_child(2).get_child(0)
		hud.open_tab("shop" if scenario == "settings" else scenario)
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
