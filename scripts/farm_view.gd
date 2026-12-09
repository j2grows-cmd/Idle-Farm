extends Node2D
## Draws the isometric farm island and handles taps, drag-to-pan and pinch-to-zoom.

signal ghost_tapped

const CropArt = preload("res://scripts/crop_art.gd")

const TW := 128.0          # tile width in world units
const TH := 64.0           # tile height (2:1 isometric)
const BED_H := 9.0         # raised soil bed thickness
const ISLAND_H := 56.0     # floating island thickness
const BACK := 2.6          # island margin behind the grid (in tiles)
const FRONT := 1.4         # island margin in front of the grid
const MIN_ZOOM := 0.3
const MAX_ZOOM := 2.0
const TAP_SLOP := 14.0

const GRASS := Color("aadc90")
const GRASS_ALT := Color("9fd486")
const GRASS_SIDE := Color("88c271")
const EARTH_L := Color("cfa27a")
const EARTH_R := Color("b98a63")
const SOIL_DRY := Color("e0b98e")
const SOIL_WET := Color("a97b58")
const BED_L := Color("bd9069")
const BED_R := Color("a67a55")
const WATER := Color("7cc6ea")

var cam: Camera2D
var time := 0.0
var floaters: Array = []
var pops := {}
var decor: Array = []
var flowers: Array = []

var _touches := {}
var _pressing := false
var _dragged := false
var _multi := false
var _press_pos := Vector2.ZERO
var _pinch_dist := 0.0
var _last_grid := 0
var _last_decor_key := ""


func _ready() -> void:
	cam = Camera2D.new()
	add_child(cam)
	cam.make_current()
	Game.harvested.connect(_on_harvested)
	Game.planted.connect(func(p: Vector2i) -> void: pops[p] = 0.22)
	Game.state_changed.connect(_on_state_changed)
	_on_state_changed()
	fit_camera(false)
	get_viewport().size_changed.connect(func() -> void: fit_camera(false))


func _on_state_changed() -> void:
	var key := "%d|%s|%s|%s" % [Game.grid_size, Game.has("sprinkler"), Game.has("harvester"), Game.has("replanter")]
	if key != _last_decor_key:
		_last_decor_key = key
		_build_decor()
	if Game.grid_size != _last_grid:
		var first := _last_grid == 0
		_last_grid = Game.grid_size
		if not first:
			fit_camera(true)


# ---------------------------------------------------------------- coordinates

func iso(fx: float, fy: float) -> Vector2:
	return Vector2((fx - fy) * TW * 0.5, (fx + fy) * TH * 0.5)


func screen_to_world(p: Vector2) -> Vector2:
	return cam.position + (p - get_viewport_rect().size * 0.5) / cam.zoom.x


func screen_to_tile(p: Vector2) -> Vector2i:
	var w := screen_to_world(p) + Vector2(0, BED_H)
	var a := w.x / (TW * 0.5)
	var b := w.y / (TH * 0.5)
	return Vector2i(roundi((a + b) * 0.5), roundi((b - a) * 0.5))


func fit_camera(animate: bool) -> void:
	var n := float(Game.grid_size)
	var vp := get_viewport_rect().size
	# Fit the island to the width, and to the height left between the HUD bars
	# (matters on wide screens such as iPads and desktop browsers).
	var fit_w := vp.x * 0.96 / ((n + 2.2) * TW)
	var fit_h := maxf(vp.y - 470.0, 200.0) / ((n + 3.6) * TH + ISLAND_H + 60.0)
	var z := clampf(minf(fit_w, fit_h), MIN_ZOOM, 1.3)
	# The HUD covers more of the bottom than the top, so aim slightly below center.
	var target := iso((n - 1.0) * 0.5, (n - 1.0) * 0.5) + Vector2(0, 80.0 / z)
	if animate:
		var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(cam, "zoom", Vector2(z, z), 0.6)
		tw.tween_property(cam, "position", target, 0.6)
	else:
		cam.zoom = Vector2(z, z)
		cam.position = target


func _zoom_at(factor: float, screen_pos: Vector2) -> void:
	var before := screen_to_world(screen_pos)
	var z := clampf(cam.zoom.x * factor, MIN_ZOOM, MAX_ZOOM)
	cam.zoom = Vector2(z, z)
	cam.position = before - (screen_pos - get_viewport_rect().size * 0.5) / z
	_clamp_cam()


func _clamp_cam() -> void:
	var n := float(Game.grid_size)
	var c := iso((n - 1.0) * 0.5, (n - 1.0) * 0.5)
	var ext := Vector2((n + 3.0) * TW * 0.5, (n + 3.0) * TH * 0.5 + 240.0)
	cam.position = cam.position.clamp(c - ext, c + ext)


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
		if _touches.size() >= 2:
			_multi = true
			_pinch_dist = _touch_spread()
	elif event is InputEventScreenDrag:
		_touches[event.index] = event.position
		if _touches.size() >= 2:
			var d := _touch_spread()
			if _pinch_dist > 0.0 and d > 0.0:
				_zoom_at(d / _pinch_dist, _touch_center())
			_pinch_dist = d
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_pressing = true
				_dragged = false
				_press_pos = mb.position
				if _touches.size() <= 1:
					_multi = false
			else:
				if _pressing and not _dragged and not _multi:
					_tap(mb.position)
				_pressing = false
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(1.1, mb.position)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(1.0 / 1.1, mb.position)
	elif event is InputEventMouseMotion and _pressing:
		var mm := event as InputEventMouseMotion
		if _multi or _touches.size() >= 2:
			return
		if not _dragged and mm.position.distance_to(_press_pos) > TAP_SLOP:
			_dragged = true
		if _dragged:
			cam.position -= mm.relative / cam.zoom.x
			_clamp_cam()
	elif event is InputEventMagnifyGesture:
		_zoom_at((event as InputEventMagnifyGesture).factor, event.position)


func _touch_spread() -> float:
	var pts := _touches.values()
	if pts.size() < 2:
		return 0.0
	return (pts[0] as Vector2).distance_to(pts[1])


func _touch_center() -> Vector2:
	var pts := _touches.values()
	return ((pts[0] as Vector2) + (pts[1] as Vector2)) * 0.5


func _tap(screen_pos: Vector2) -> void:
	var t := screen_to_tile(screen_pos)
	var n := Game.grid_size
	if t.x >= 0 and t.y >= 0 and t.x < n and t.y < n:
		var result := Game.tap_tile(t)
		match result:
			"plant":
				Audio.play("plant")
			"water":
				pops[t] = 0.18
				Audio.play("water", -2.0)
			"fail":
				Audio.play("error", -4.0, 1.0, 0.0, 250)
			"growing":
				pops[t] = 0.1
				Audio.play("click", -8.0)
		if result != "fail" and OS.has_feature("mobile"):
			Input.vibrate_handheld(12 if result == "harvest" else 6)
	elif n < Game.MAX_GRID and t.x >= 0 and t.y >= 0 and t.x <= n and t.y <= n:
		Audio.play("open")
		ghost_tapped.emit()


func _on_harvested(p: Vector2i, amount: float, _crop_id: String, lucky: bool, _manual: bool) -> void:
	pops[p] = 0.25
	var text := ("Lucky! +" if lucky else "+") + Game.fmt(amount)
	floaters.append({"pos": iso(p.x, p.y) + Vector2(0, -70), "text": text, "t": 0.0, "lucky": lucky})
	if floaters.size() > 60:
		floaters.pop_front()


# ---------------------------------------------------------------- update

func _process(delta: float) -> void:
	time += delta
	for k in pops.keys():
		pops[k] = float(pops[k]) - delta
		if float(pops[k]) <= 0.0:
			pops.erase(k)
	var i := floaters.size() - 1
	while i >= 0:
		floaters[i]["t"] = float(floaters[i]["t"]) + delta
		if float(floaters[i]["t"]) > 1.2:
			floaters.remove_at(i)
		i -= 1
	queue_redraw()


func _build_decor() -> void:
	decor.clear()
	flowers.clear()
	var n := float(Game.grid_size)
	decor.append({"kind": "barn", "fx": -2.4, "fy": -2.4, "depth": -2.4 + 1.5 - 2.4 + 1.2})
	decor.append({"kind": "tree", "fx": -1.7, "fy": n - 0.3, "depth": n - 2.0})
	decor.append({"kind": "tree", "fx": n - 0.2, "fy": -1.8, "depth": n - 2.0})
	decor.append({"kind": "bush", "fx": -1.9, "fy": n * 0.5 + 0.2, "depth": n * 0.5 - 1.7})
	if Game.has("sprinkler"):
		decor.append({"kind": "tower", "fx": n * 0.5 - 0.9, "fy": -1.75, "depth": n * 0.5 - 2.6})
	if Game.has("harvester"):
		decor.append({"kind": "bot", "fx": -1.3, "fy": maxf(0.4, n * 0.5 - 1.2), "depth": n * 0.5 - 2.5})
	if Game.has("replanter"):
		decor.append({"kind": "sacks", "fx": -0.9, "fy": -1.3, "depth": -2.2})
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 + Game.grid_size
	var palette := [Color("fff6fb"), Color("ffd1dc"), Color("ffe58a"), Color("c9b6ff"), Color("ffb3a7")]
	var tries := 0
	while flowers.size() < 18 + Game.grid_size * 3 and tries < 400:
		tries += 1
		var fx := rng.randf_range(-BACK + 0.2, n - 0.5 + FRONT - 0.25)
		var fy := rng.randf_range(-BACK + 0.2, n - 0.5 + FRONT - 0.25)
		if fx > -0.75 and fy > -0.75 and fx < n - 0.25 and fy < n - 0.25:
			continue
		if fx < -0.6 and fy < -0.6 and fx > -2.6 and fy > -2.6:
			continue  # barn yard
		var blocked := false
		for d in decor:
			if Vector2(fx, fy).distance_to(Vector2(d["fx"], d["fy"])) < 0.8:
				blocked = true
				break
		if not blocked:
			flowers.append({"pos": iso(fx, fy), "col": palette[rng.randi() % palette.size()], "s": rng.randf_range(0.8, 1.3)})


# ---------------------------------------------------------------- drawing

func poly(pts: Array, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array(pts), col)


func _draw() -> void:
	var n := Game.grid_size
	_draw_island(n)
	for f in flowers:
		var p: Vector2 = f["pos"]
		var s: float = f["s"]
		draw_line(p, p + Vector2(0, -6) * s, GRASS_SIDE.darkened(0.15), 1.5)
		for j in 4:
			var a := j * TAU / 4.0
			draw_circle(p + Vector2(cos(a), sin(a) * 0.7) * 3.0 * s + Vector2(0, -7) * s, 2.4 * s, f["col"])
		draw_circle(p + Vector2(0, -7) * s, 1.8 * s, Color("ffcf4a"))
	_draw_ghosts(n)

	var items: Array = []
	for y in n:
		for x in n:
			items.append([float(x + y), 0, x, y])
	for d in decor:
		items.append([float(d["depth"]), 1, d])
	items.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for it in items:
		if it[1] == 0:
			_draw_plot(it[2], it[3])
		else:
			_draw_decor(it[2])

	if Game.has("sprinkler"):
		_draw_sprinklers(n)
	_draw_floaters()


func _draw_island(n: int) -> void:
	var a := -BACK
	var b := n - 0.5 + FRONT
	var top := iso(a, a)
	var right := iso(b, a)
	var bottom := iso(b, b)
	var left := iso(a, b)
	var dn := Vector2(0, ISLAND_H)
	# soft shadow below the island
	CropArt.ellipse(self, bottom + Vector2(0, ISLAND_H + 70), Vector2((b - a) * TW * 0.45, 26), Color(0.25, 0.4, 0.45, 0.08), 32)
	poly([left, bottom, bottom + dn, left + dn + Vector2(0, -10)], EARTH_L)
	poly([bottom, right, right + dn + Vector2(0, -10), bottom + dn], EARTH_R)
	# dangling dirt bumps
	for i in 7:
		var k := (i + 0.5) / 7.0
		CropArt.ellipse(self, left.lerp(bottom, k) + dn * (1.0 - absf(k - 1.0) * 0.18), Vector2(16, 9), EARTH_L.darkened(0.04), 12)
		CropArt.ellipse(self, bottom.lerp(right, k) + dn * (1.0 - absf(k) * 0.18), Vector2(16, 9), EARTH_R.darkened(0.04), 12)
	var g := Vector2(0, 13)
	poly([left, bottom, bottom + g, left + g], GRASS_SIDE)
	poly([bottom, right, right + g, bottom + g], GRASS_SIDE.darkened(0.07))
	poly([top, right, bottom, left], GRASS)
	# checker texture
	for i in range(int(ceil(a + 0.5)), int(floor(b - 0.5)) + 1):
		for j in range(int(ceil(a + 0.5)), int(floor(b - 0.5)) + 1):
			if (i + j) % 2 == 0:
				var c := iso(i, j)
				poly([c + Vector2(0, -TH * 0.5), c + Vector2(TW * 0.5, 0), c + Vector2(0, TH * 0.5), c + Vector2(-TW * 0.5, 0)], GRASS_ALT)


func _draw_ghosts(n: int) -> void:
	if n >= Game.MAX_GRID:
		return
	var affordable := Game.coins >= Game.expansion_cost()
	var alpha := 0.35 + (0.3 * (sin(time * 3.0) + 1.0) * 0.5 if affordable else 0.0)
	var col := Color(1, 1, 1, alpha)
	var ghosts: Array[Vector2i] = [Vector2i(n, n)]
	for i in n:
		ghosts.append(Vector2i(n, i))
		ghosts.append(Vector2i(i, n))
	for p in ghosts:
		var c := iso(p.x, p.y)
		var f := 0.82
		var pts := PackedVector2Array([
			c + Vector2(0, -TH * 0.5 * f), c + Vector2(TW * 0.5 * f, 0),
			c + Vector2(0, TH * 0.5 * f), c + Vector2(-TW * 0.5 * f, 0), c + Vector2(0, -TH * 0.5 * f)])
		draw_polyline(pts, col, 3.0, true)
		draw_line(c + Vector2(-8, 0), c + Vector2(8, 0), col, 3.0)
		draw_line(c + Vector2(0, -6), c + Vector2(0, 6), col, 3.0)


func _draw_plot(x: int, y: int) -> void:
	var t := Game.tile(x, y)
	var c := iso(x, y) - Vector2(0, BED_H)
	var f := 0.86
	var hw := TW * 0.5 * f
	var hh := TH * 0.5 * f
	var top := c + Vector2(0, -hh)
	var right := c + Vector2(hw, 0)
	var bottom := c + Vector2(0, hh)
	var left := c + Vector2(-hw, 0)
	var dn := Vector2(0, BED_H)
	var cid: String = t["c"]
	var wet: bool = t["w"] and cid != ""
	poly([left, bottom, bottom + dn, left + dn], BED_L.darkened(0.15) if wet else BED_L)
	poly([bottom, right, right + dn, bottom + dn], BED_R.darkened(0.15) if wet else BED_R)
	var soil := SOIL_WET if wet else SOIL_DRY
	poly([top, right, bottom, left], soil)
	var furrow := soil.darkened(0.1)
	for i in range(1, 4):
		var k := i / 4.0
		var a := top.lerp(left, k)
		var b := right.lerp(bottom, k)
		draw_line(a.lerp(b, 0.1), a.lerp(b, 0.9), furrow, 2.0)
	if wet:
		CropArt.ellipse(self, c + Vector2(-hw * 0.35, hh * 0.1), Vector2(10, 3), Color(1, 1, 1, 0.18), 10)

	if cid == "":
		return
	var p: float = t["p"]
	var s := 1.0
	var key := Vector2i(x, y)
	if pops.has(key):
		s = 1.0 + float(pops[key]) * 0.9
	draw_set_transform(c, 0.0, Vector2(s, s))
	CropArt.draw_crop(self, Vector2.ZERO, cid, p, time + x * 0.7 + y * 1.3, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var bob := sin(time * 3.0 + x + y) * 4.0
	if p >= 1.0:
		CropArt.sparkle(self, c + Vector2(24, -58 + bob), 9.0, Color(1, 1, 1, 0.95))
		CropArt.sparkle(self, c + Vector2(-20, -44 - bob), 5.0, Color(1, 0.95, 0.7, 0.9))
	else:
		if not t["w"]:
			var d := c + Vector2(0, -58 + bob)
			draw_colored_polygon(PackedVector2Array([d + Vector2(0, -12), d + Vector2(6, -2), d + Vector2(-6, -2)]), WATER)
			draw_circle(d + Vector2(0, 0), 6.5, WATER)
			draw_circle(d + Vector2(-2, -1), 2.0, Color(1, 1, 1, 0.7))
		var bar := Rect2(bottom + Vector2(-22, 2), Vector2(44, 5))
		draw_rect(bar, Color(0.3, 0.2, 0.1, 0.35))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * p, bar.size.y)), Color("8be07a") if t["w"] else Color("f2d27a"))


func _draw_box(fx: float, fy: float, w: float, d: float, h: float, top_c: Color, left_c: Color, right_c: Color) -> void:
	var pt := iso(fx, fy)
	var pr := iso(fx + w, fy)
	var pb := iso(fx + w, fy + d)
	var pl := iso(fx, fy + d)
	var up := Vector2(0, -h)
	poly([pl, pb, pb + up, pl + up], left_c)
	poly([pb, pr, pr + up, pb + up], right_c)
	poly([pt + up, pr + up, pb + up, pl + up], top_c)


func _draw_decor(d: Dictionary) -> void:
	var fx: float = d["fx"]
	var fy: float = d["fy"]
	var p := iso(fx, fy)
	match d["kind"]:
		"barn":
			_draw_barn(fx, fy)
		"tree":
			CropArt.ellipse(self, p + Vector2(0, 2), Vector2(26, 11), Color(0, 0.2, 0, 0.12))
			draw_rect(Rect2(p + Vector2(-5, -30), Vector2(10, 30)), Color("a77b5a"))
			draw_circle(p + Vector2(-15, -40), 19, Color("7fc56c"))
			draw_circle(p + Vector2(15, -42), 20, Color("76bb64"))
			draw_circle(p + Vector2(0, -58), 25, Color("8fd47a"))
			draw_circle(p + Vector2(-8, -64), 9, Color("a8e293"))
			draw_circle(p + Vector2(10, -44), 3.5, Color("ff8c8c"))
			draw_circle(p + Vector2(-12, -52), 3.5, Color("ff8c8c"))
		"bush":
			CropArt.ellipse(self, p + Vector2(0, 2), Vector2(22, 9), Color(0, 0.2, 0, 0.12))
			draw_circle(p + Vector2(-10, -10), 13, Color("7fc56c"))
			draw_circle(p + Vector2(10, -11), 13, Color("76bb64"))
			draw_circle(p + Vector2(0, -18), 14, Color("8fd47a"))
		"tower":
			var top := p + Vector2(0, -70)
			for o: Vector2 in [Vector2(-16, 0), Vector2(16, 0), Vector2(0, 8)]:
				draw_line(p + o, top + o * 0.6 + Vector2(0, 14), Color("b08968"), 4.0)
			draw_rect(Rect2(top + Vector2(-22, -10), Vector2(44, 30)), Color("8fd0ea"))
			CropArt.ellipse(self, top + Vector2(0, 20), Vector2(22, 7), Color("7bbfdc"))
			CropArt.ellipse(self, top + Vector2(0, -10), Vector2(22, 7), Color("b5e3f3"))
			poly([top + Vector2(-25, -10), top + Vector2(25, -10), top + Vector2(0, -34)], Color("f29e9e"))
			draw_rect(Rect2(top + Vector2(-14, -2), Vector2(6, 16)), Color(1, 1, 1, 0.45))
		"bot":
			var bob := sin(time * 4.0) * 3.0
			var b := p + Vector2(0, bob)
			CropArt.ellipse(self, p + Vector2(0, 2), Vector2(18, 7), Color(0, 0.2, 0, 0.15))
			draw_rect(Rect2(b + Vector2(-14, -34), Vector2(28, 26)), Color("f6c56b"))
			draw_rect(Rect2(b + Vector2(-11, -52), Vector2(22, 18)), Color("ffe1a0"))
			draw_circle(b + Vector2(-5, -44), 3.0, Color("5b4636"))
			draw_circle(b + Vector2(5, -44), 3.0, Color("5b4636"))
			draw_line(b + Vector2(0, -52), b + Vector2(0, -60), Color("5b4636"), 2.0)
			var blink := 0.5 + 0.5 * sin(time * 6.0)
			draw_circle(b + Vector2(0, -62), 3.5, Color(1.0, 0.45, 0.45, 0.5 + 0.5 * blink))
			draw_rect(Rect2(b + Vector2(-8, -28), Vector2(16, 6)), Color("e0a94e"))
			draw_line(b + Vector2(14, -26), b + Vector2(24, -16 - bob), Color("b08968"), 3.0)
			draw_line(b + Vector2(24, -16 - bob), b + Vector2(30, -26 - bob), Color("c7ccd1"), 3.0)
		"sacks":
			for o: Vector2 in [Vector2(-12, 0), Vector2(12, 2), Vector2(0, -12)]:
				CropArt.ellipse(self, p + o + Vector2(0, -8), Vector2(11, 12), Color("e9d3a8"))
				CropArt.ellipse(self, p + o + Vector2(0, -19), Vector2(5, 3), Color("c9ad7c"))
			draw_circle(p + Vector2(-12, -8), 3, Color("8be07a"))


func _draw_barn(fx: float, fy: float) -> void:
	var w := 1.5
	var d := 1.2
	var h := 58.0
	var pt := iso(fx, fy)
	var pr := iso(fx + w, fy)
	var pb := iso(fx + w, fy + d)
	var pl := iso(fx, fy + d)
	var up := Vector2(0, -h)
	var wall_l := Color("ec8d80")
	var wall_r := Color("d6766b")
	CropArt.ellipse(self, pb + Vector2(-20, 0), Vector2(90, 22), Color(0, 0.2, 0, 0.1), 24)
	poly([pl, pb, pb + up, pl + up], wall_l)
	poly([pb, pr, pr + up, pb + up], wall_r)
	# door
	var d0 := pl.lerp(pb, 0.32)
	var d1 := pl.lerp(pb, 0.68)
	var dh := Vector2(0, -h * 0.66)
	poly([d0, d1, d1 + dh, d0 + dh], Color("fff3e3"))
	var i0 := d0.lerp(d1, 0.1) + Vector2(0, -3)
	var i1 := d0.lerp(d1, 0.9) + Vector2(0, -3)
	var ih := dh * 0.88
	poly([i0, i1, i1 + ih, i0 + ih], Color("c9655c"))
	draw_line(i0, i1 + ih, Color("fff3e3"), 3.0)
	draw_line(i1, i0 + ih, Color("fff3e3"), 3.0)
	# window on the side
	var wc := pb.lerp(pr, 0.5) + Vector2(0, -h * 0.55)
	poly([wc + Vector2(-9, 4), wc + Vector2(9, -5), wc + Vector2(9, 9), wc + Vector2(-9, 18)], Color("fff3e3"))
	poly([wc + Vector2(-6, 6), wc + Vector2(6, 0), wc + Vector2(6, 9), wc + Vector2(-6, 15)], Color("8fd0ea"))
	# roof
	var rh := Vector2(0, -h - 36)
	var rs := iso(fx, fy + d * 0.5) + rh
	var re := iso(fx + w, fy + d * 0.5) + rh
	poly([pt + up, pr + up, re, rs], Color("8f5a52"))
	poly([pb + up, pr + up, re], wall_r)
	poly([pl + up + Vector2(-4, 4), pb + up + Vector2(4, 4), re, rs], Color("b2675e"))
	draw_line(rs, re, Color("fff3e3"), 3.0)
	draw_line(pb + up + Vector2(4, 4), re, Color("fff3e3"), 3.0)
	draw_line(pl + up + Vector2(-4, 4), pb + up + Vector2(4, 4), Color("fff3e3"), 3.0)


func _draw_sprinklers(n: int) -> void:
	for i in range(0, max(n - 1, 1), 2):
		for j in range(0, max(n - 1, 1), 2):
			var h := iso(i + 0.5, j + 0.5) - Vector2(0, BED_H)
			draw_line(h, h + Vector2(0, -10), Color("9aa5ad"), 3.0)
			draw_circle(h + Vector2(0, -11), 3.5, Color("6fb4d6"))
			for k in 10:
				var ang := time * 2.2 + k * TAU / 10.0
				var lift := 10.0 + 12.0 * absf(sin(time * 3.0 + k))
				var r := TW * 0.42 * fmod(time * 0.8 + k * 0.1, 1.0)
				var pos := h + Vector2(cos(ang) * r, sin(ang) * r * 0.5 - lift)
				draw_circle(pos, 2.4, Color(0.55, 0.82, 0.96, 0.75))


func _draw_floaters() -> void:
	var font := ThemeDB.fallback_font
	for f in floaters:
		var t: float = f["t"]
		var a := clampf(1.4 - t * 1.2, 0.0, 1.0)
		var pos: Vector2 = f["pos"] + Vector2(0, -60.0 * t)
		var lucky: bool = f["lucky"]
		var size := 30 if lucky else 26
		var col := Color("ff7fa8") if lucky else Color("ffd84d")
		col.a = a
		var text: String = f["text"]
		var w := 300.0
		draw_string_outline(font, pos + Vector2(-w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_CENTER, w, size, 6, Color(0.36, 0.25, 0.18, a))
		draw_string(font, pos + Vector2(-w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_CENTER, w, size, col)
