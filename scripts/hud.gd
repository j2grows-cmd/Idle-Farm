extends Control
## All on-screen UI: currency bar, seed picker, tab sheets, popups and toasts.
## Built in code so the whole layout lives in one readable place.

const CropArt = preload("res://scripts/crop_art.gd")

const C_BG := Color("fff7ec")
const C_CARD := Color("ffffff")
const C_LINE := Color("eadbc8")
const C_TEXT := Color("5b4636")
const C_SUB := Color("9a8574")
const C_GREEN := Color("7cc46a")
const C_EARTH := Color("e2ad73")
const C_GOLD := Color("f2be3c")
const C_PINK := Color("f29aa8")
const C_SKY := Color("79c3e6")
const C_GREY := Color("cdbfae")
const C_RED := Color("e8786c")
const NAV_H := 84.0

var farm: Node2D
var margin: MarginContainer

var inset_top := 0.0
var inset_bottom := 0.0
var coin_lbl: Label
var rate_lbl: Label
var gem_lbl: Label
var gs_lbl: Label
var gs_box: Control
var boost_chip: PanelContainer
var boost_lbl: Label
var fest_chip: PanelContainer
var fest_lbl: Label
var seed_box: HBoxContainer
var seed_cost_labels := {}
var seed_level_labels := {}
var nav_buttons := {}
var nav_dots := {}
var sheet: PanelContainer
var sheet_title: Label
var sheet_list: VBoxContainer
var sheet_scroll: ScrollContainer
var current_tab := ""
var refreshers: Array = []
var toast_panel: PanelContainer
var toast_lbl: Label
var toast_queue: Array = []
var toast_t := 0.0
var refresh_t := 0.0
var confirm_until := {}
var coin_tex: Texture2D
var gem_tex: Texture2D
var seed_tex: Texture2D


# ================================================================ small drawn icons

class Icon extends Control:
	const CA = preload("res://scripts/crop_art.gd")
	var kind := "coin"

	func _init(k: String = "coin", s: float = 36.0) -> void:
		kind = k
		custom_minimum_size = Vector2(s, s)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _poly(pts: Array, col: Color) -> void:
		draw_colored_polygon(PackedVector2Array(pts), col)

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.45
		match kind:
			"coin":
				draw_circle(c, r, Color("e5a233"))
				draw_circle(c, r * 0.78, Color("f8cf55"))
				draw_rect(Rect2(c - Vector2(r * 0.14, r * 0.42), Vector2(r * 0.28, r * 0.84)), Color("e5a233"))
				draw_circle(c + Vector2(-r * 0.35, -r * 0.35), r * 0.14, Color(1, 1, 1, 0.7))
			"gem":
				_poly([c + Vector2(-r * 0.55, -r * 0.6), c + Vector2(r * 0.55, -r * 0.6), c + Vector2(r, -r * 0.15),
					c + Vector2(0, r), c + Vector2(-r, -r * 0.15)], Color("6cc4ea"))
				_poly([c + Vector2(-r * 0.55, -r * 0.6), c + Vector2(0, -r * 0.6), c + Vector2(-r * 0.3, -r * 0.15),
					c + Vector2(-r, -r * 0.15)], Color("b9e9fa"))
				_poly([c + Vector2(-r * 0.3, -r * 0.15), c + Vector2(r * 0.3, -r * 0.15), c + Vector2(0, r)], Color("93d8f2"))
			"seed":
				var pts := PackedVector2Array()
				for i in 20:
					var a := TAU * i / 20.0
					var rr := r * (0.62 + 0.38 * maxf(0.0, -sin(a)))
					pts.append(c + Vector2(cos(a) * r * 0.62, sin(a) * rr) + Vector2(0, r * 0.1))
				draw_colored_polygon(pts, Color("f2b632"))
				draw_circle(c + Vector2(-r * 0.2, -r * 0.1), r * 0.18, Color(1, 1, 1, 0.65))
				draw_line(c + Vector2(0, -r * 0.6), c + Vector2(r * 0.35, -r * 0.95), Color("86cc6e"), maxf(2.0, r * 0.15))
			"water":
				_poly([c + Vector2(0, -r), c + Vector2(r * 0.62, r * 0.05), c + Vector2(-r * 0.62, r * 0.05)], Color("6cc4ea"))
				draw_circle(c + Vector2(0, r * 0.3), r * 0.62, Color("6cc4ea"))
				draw_circle(c + Vector2(-r * 0.22, r * 0.25), r * 0.18, Color(1, 1, 1, 0.7))
			"bot":
				draw_rect(Rect2(c + Vector2(-r * 0.7, -r * 0.1), Vector2(r * 1.4, r)), Color("f6c56b"))
				draw_rect(Rect2(c + Vector2(-r * 0.55, -r * 0.85), Vector2(r * 1.1, r * 0.75)), Color("ffe1a0"))
				draw_circle(c + Vector2(-r * 0.25, -r * 0.48), r * 0.12, C_TEXT_ICON)
				draw_circle(c + Vector2(r * 0.25, -r * 0.48), r * 0.12, C_TEXT_ICON)
				draw_circle(c + Vector2(0, -r), r * 0.13, Color("f27b7b"))
			"cycle":
				draw_arc(c, r * 0.7, -PI * 0.1, PI * 1.25, 24, Color("7cc46a"), r * 0.25)
				_poly([c + Vector2(r * 0.95, -r * 0.05), c + Vector2(r * 0.45, -r * 0.05), c + Vector2(r * 0.7, -r * 0.55)], Color("7cc46a"))
				draw_circle(c, r * 0.22, Color("f2b632"))
			"bag":
				draw_rect(Rect2(c + Vector2(-r * 0.6, -r * 0.45), Vector2(r * 1.2, r * 1.35)), Color("c9a27e"))
				draw_rect(Rect2(c + Vector2(-r * 0.45, -r * 0.7), Vector2(r * 0.9, r * 0.3)), Color("b58c66"))
				CA.leaf(self, c + Vector2(0, r * 0.4), Vector2(-0.6, -0.8), r * 0.7, r * 0.2, Color("7cc46a"))
				CA.leaf(self, c + Vector2(0, r * 0.4), Vector2(0.6, -0.8), r * 0.7, r * 0.2, Color("62ad58"))
			"clover":
				for a in [-PI * 0.5, PI * 0.5 / 3.0, PI - PI * 0.5 / 3.0]:
					draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.42, r * 0.38, Color("7cc46a"))
				draw_line(c, c + Vector2(r * 0.3, r * 0.95), Color("62ad58"), maxf(2.0, r * 0.14))
			"silo":
				draw_rect(Rect2(c + Vector2(-r * 0.5, -r * 0.3), Vector2(r, r * 1.25)), Color("e8786c"))
				draw_circle(c + Vector2(0, -r * 0.3), r * 0.5, Color("d6d9dd"))
				draw_rect(Rect2(c + Vector2(-r * 0.5, r * 0.1), Vector2(r, r * 0.1)), Color(1, 1, 1, 0.6))
			"land":
				_poly([c + Vector2(0, -r * 0.55), c + Vector2(r, 0), c + Vector2(0, r * 0.55), c + Vector2(-r, 0)], Color("aadc90"))
				_poly([c + Vector2(0, -r * 0.3), c + Vector2(r * 0.55, 0), c + Vector2(0, r * 0.3), c + Vector2(-r * 0.55, 0)], Color("e0b98e"))
			"tv":
				draw_rect(Rect2(c + Vector2(-r, -r * 0.6), Vector2(r * 2, r * 1.3)), Color("c9b6ff"))
				_poly([c + Vector2(-r * 0.25, -r * 0.3), c + Vector2(r * 0.4, 0.05 * r), c + Vector2(-r * 0.25, r * 0.4)], Color.WHITE)
			"bolt":
				_poly([c + Vector2(r * 0.2, -r), c + Vector2(-r * 0.55, r * 0.15), c + Vector2(-r * 0.05, r * 0.15),
					c + Vector2(-r * 0.2, r), c + Vector2(r * 0.55, -r * 0.15), c + Vector2(r * 0.05, -r * 0.15)], Color("f2be3c"))
			"dot":
				draw_circle(c, r, Color("ef5f5f"))
				draw_circle(c, r * 0.45, Color(1, 1, 1, 0.9))
			"music":
				var col := Color("8a7bd8")
				draw_circle(c + Vector2(-r * 0.45, r * 0.55), r * 0.28, col)
				draw_circle(c + Vector2(r * 0.5, r * 0.4), r * 0.28, col)
				var w := maxf(2.0, r * 0.14)
				draw_line(c + Vector2(-r * 0.2, r * 0.55), c + Vector2(-r * 0.2, -r * 0.65), col, w)
				draw_line(c + Vector2(r * 0.75, r * 0.4), c + Vector2(r * 0.75, -r * 0.8), col, w)
				_poly([c + Vector2(-r * 0.2, -r * 0.65), c + Vector2(r * 0.75, -r * 0.8), c + Vector2(r * 0.75, -r * 0.5),
					c + Vector2(-r * 0.2, -r * 0.35)], col)
			"speaker":
				var col := Color("e2ad73")
				_poly([c + Vector2(-r * 0.8, -r * 0.3), c + Vector2(-r * 0.35, -r * 0.3), c + Vector2(r * 0.15, -r * 0.8),
					c + Vector2(r * 0.15, r * 0.8), c + Vector2(-r * 0.35, r * 0.3), c + Vector2(-r * 0.8, r * 0.3)], col)
				draw_arc(c + Vector2(r * 0.1, 0), r * 0.45, -0.9, 0.9, 12, col, maxf(2.0, r * 0.12))
				draw_arc(c + Vector2(r * 0.1, 0), r * 0.8, -0.9, 0.9, 16, col, maxf(2.0, r * 0.12))
			"gift":
				draw_rect(Rect2(c + Vector2(-r * 0.8, -r * 0.2), Vector2(r * 1.6, r * 1.1)), Color("f29aa8"))
				draw_rect(Rect2(c + Vector2(-r * 0.9, -r * 0.5), Vector2(r * 1.8, r * 0.38)), Color("f57f93"))
				draw_rect(Rect2(c + Vector2(-r * 0.13, -r * 0.5), Vector2(r * 0.26, r * 1.4)), Color("ffd84d"))
				draw_circle(c + Vector2(-r * 0.3, -r * 0.65), r * 0.22, Color("ffd84d"))
				draw_circle(c + Vector2(r * 0.3, -r * 0.65), r * 0.22, Color("ffd84d"))
			"ribbon":
				_poly([c + Vector2(-r * 0.45, r * 0.1), c + Vector2(-r * 0.05, r * 0.2), c + Vector2(-r * 0.3, r),
					c + Vector2(-r * 0.45, r * 0.75), c + Vector2(-r * 0.7, r * 0.85)], Color("5aa7d6"))
				_poly([c + Vector2(r * 0.45, r * 0.1), c + Vector2(r * 0.05, r * 0.2), c + Vector2(r * 0.3, r),
					c + Vector2(r * 0.45, r * 0.75), c + Vector2(r * 0.7, r * 0.85)], Color("5aa7d6"))
				for i in 12:
					var a := TAU * i / 12.0
					draw_circle(c + Vector2(0, -r * 0.25) + Vector2(cos(a), sin(a)) * r * 0.5, r * 0.18, Color("f57f93"))
				draw_circle(c + Vector2(0, -r * 0.25), r * 0.5, Color("f57f93"))
				draw_circle(c + Vector2(0, -r * 0.25), r * 0.32, Color("ffd84d"))
			"sun":
				for i in 8:
					var a := TAU * i / 8.0
					draw_line(c + Vector2(cos(a), sin(a)) * r * 0.6, c + Vector2(cos(a), sin(a)) * r, Color("f2be3c"), maxf(2.0, r * 0.14))
				draw_circle(c, r * 0.48, Color("ffd84d"))

	const C_TEXT_ICON := Color("5b4636")


class CropIcon extends Control:
	const CA = preload("res://scripts/crop_art.gd")
	var crop_id := "wheat"

	func _init(id: String, s: Vector2) -> void:
		crop_id = id
		custom_minimum_size = s
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.8)
		var hw := size.x * 0.42
		var hh := hw * 0.5
		draw_colored_polygon(PackedVector2Array([c + Vector2(-hw, 0), c + Vector2(0, hh), c + Vector2(0, hh + 5),
			c + Vector2(-hw, 5)]), Color("bd9069"))
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, hh), c + Vector2(hw, 0), c + Vector2(hw, 5),
			c + Vector2(0, hh + 5)]), Color("a67a55"))
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -hh), c + Vector2(hw, 0), c + Vector2(0, hh),
			c + Vector2(-hw, 0)]), Color("e0b98e"))
		CA.draw_crop(self, c, crop_id, 1.0, 0.0, size.x / 120.0)


# ================================================================ setup

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = _make_theme()
	coin_tex = _make_tex("coin", 28)
	gem_tex = _make_tex("gem", 28)
	seed_tex = _make_tex("seed", 28)
	_compute_insets()
	_build_layout()
	_build_sheet()
	_build_toast()
	_fit_width()
	get_viewport().size_changed.connect(_fit_width)
	Game.state_changed.connect(_on_state_changed)
	Game.toast.connect(show_toast)
	Game.goal_ready.connect(func(gid: String) -> void:
		for g in Game.GOALS:
			if g["id"] == gid:
				show_toast("Goal complete: %s! Claim it in Goals." % g["text"])
				Audio.play("unlock", -3.0))
	Game.festival_prize.connect(func(tier: int, text: String) -> void:
		show_toast("Festival prize %d of 3! %s" % [tier + 1, text])
		Audio.play("reward"))
	Game.festival_changed.connect(func() -> void:
		Audio.play("unlock", -3.0)
		if sheet.visible and current_tab == "goals":
			_rebuild_sheet())
	Monetization.ad_requested.connect(_on_ad_requested)
	_rebuild_seed_bar()
	_refresh()
	if not Game.pending_offline.is_empty():
		_show_offline.call_deferred()
	if Game.daily_available():
		_show_daily.call_deferred()


## Keeps the UI phone-width and centered on wide screens (iPad, desktop browser).
func _fit_width() -> void:
	var side := maxf(12.0, (get_viewport_rect().size.x - 760.0) * 0.5)
	margin.add_theme_constant_override("margin_left", int(side))
	margin.add_theme_constant_override("margin_right", int(side))
	sheet.offset_left = side
	sheet.offset_right = -side


func _compute_insets() -> void:
	if not OS.has_feature("mobile"):
		return
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	if win.y <= 0:
		return
	var k := get_viewport_rect().size.y / float(win.y)
	inset_top = safe.position.y * k
	inset_bottom = maxf(0.0, (win.y - safe.end.y) * k)


func _sb(col: Color, radius: int = 18, edge: Color = Color.TRANSPARENT, pad: float = 12.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad * 0.6
	sb.content_margin_bottom = pad * 0.6
	if edge.a > 0.0:
		sb.border_width_bottom = 5
		sb.border_color = edge
	sb.anti_aliasing = true
	return sb


func _make_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 22
	th.set_color("font_color", "Label", C_TEXT)
	th.set_stylebox("panel", "PanelContainer", _sb(C_BG, 24, C_LINE, 16))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		th.set_color(state, "Button", Color.WHITE)
	th.set_color("font_disabled_color", "Button", Color("a39382"))
	th.set_constant("outline_size", "Button", 0)
	th.set_constant("h_separation", "Button", 6)
	var bg := _sb(Color("efe3d3"), 8)
	bg.content_margin_top = 0
	bg.content_margin_bottom = 0
	th.set_stylebox("background", "ProgressBar", bg)
	var fill := _sb(C_GOLD, 8)
	fill.content_margin_top = 0
	fill.content_margin_bottom = 0
	th.set_stylebox("fill", "ProgressBar", fill)
	th.set_color("font_color", "ProgressBar", C_TEXT)
	return th


func _style_button(b: Button, col: Color, font_size: int = 22) -> void:
	b.add_theme_stylebox_override("normal", _sb(col, 18, col.darkened(0.2)))
	b.add_theme_stylebox_override("hover", _sb(col.lightened(0.06), 18, col.darkened(0.2)))
	var pressed := _sb(col.darkened(0.08), 18)
	pressed.content_margin_top += 3
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_stylebox_override("disabled", _sb(Color("efe5d8"), 18, Color("e0d2c0")))
	b.add_theme_font_size_override("font_size", font_size)
	b.focus_mode = Control.FOCUS_NONE


func _button(text: String, col: Color, font_size: int = 22) -> Button:
	var b := Button.new()
	b.text = text
	_style_button(b, col, font_size)
	return b


func _label(text: String, font_size: int = 22, col: Color = C_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _make_tex(kind: String, s: int) -> Texture2D:
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var c := Vector2(s, s) * 0.5
	var r := s * 0.46
	for y in s:
		for x in s:
			var p := Vector2(x + 0.5, y + 0.5) - c
			var col := Color(0, 0, 0, 0)
			if kind == "coin":
				var d := p.length()
				var a := clampf(r - d + 0.5, 0.0, 1.0)
				col = Color("e5a233") if d > r * 0.74 else Color("f8cf55")
				if absf(p.x) < r * 0.13 and absf(p.y) < r * 0.42:
					col = Color("e5a233")
				col.a = a
			elif kind == "seed":
				var e := Vector2(p.x / (r * 0.62), (p.y - r * 0.1) / (r * (0.62 if p.y > r * 0.1 else 1.0)))
				var a := clampf((1.0 - e.length()) * r * 0.6, 0.0, 1.0)
				# darker body so it reads on the gold perk buttons
				col = Color("ffe08a") if p.x < -r * 0.15 and p.y < 0.0 else Color("a8661a")
				col.a = a
			else:
				var q := absf(p.x) / (r * 0.95) + absf(p.y + r * 0.1) / (r * 0.95)
				var a := clampf((1.0 - q) * r, 0.0, 1.0)
				col = Color("e9f9ff") if p.x < 0 else Color("2f86b3")
				if q > 0.8:
					col = Color.WHITE
				col.a = a
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


# ================================================================ layout

func _build_layout() -> void:
	margin = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", int(inset_top) + 10)
	margin.add_theme_constant_override("margin_bottom", int(inset_bottom) + 12)
	add_child(margin)

	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 8)
	margin.add_child(col)

	col.add_child(_build_top_bar())

	boost_chip = PanelContainer.new()
	boost_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boost_chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	boost_chip.add_theme_stylebox_override("panel", _sb(Color("fff1c7"), 16, Color("f2d27a"), 12))
	var bh := HBoxContainer.new()
	bh.add_child(Icon.new("bolt", 26))
	boost_lbl = _label("", 20, Color("a8741a"))
	bh.add_child(boost_lbl)
	boost_chip.add_child(bh)
	boost_chip.visible = false
	var chips := HBoxContainer.new()
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("separation", 8)
	chips.add_child(boost_chip)

	fest_chip = PanelContainer.new()
	fest_chip.mouse_filter = Control.MOUSE_FILTER_STOP
	fest_chip.add_theme_stylebox_override("panel", _sb(Color("ffe3ea"), 16, Color("f5a3b5"), 12))
	var fh := HBoxContainer.new()
	fh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fh.add_child(Icon.new("ribbon", 26))
	fest_lbl = _label("", 20, Color("b04a64"))
	fh.add_child(fest_lbl)
	fest_chip.add_child(fh)
	fest_chip.visible = false
	fest_chip.gui_input.connect(func(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
			Audio.play("click", -4.0)
			open_tab("goals"))
	chips.add_child(fest_chip)
	col.add_child(chips)

	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)

	col.add_child(_build_seed_panel())
	col.add_child(_build_nav())


func _build_top_bar() -> Control:
	var bar := PanelContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	bar.add_theme_stylebox_override("panel", _sb(Color(1, 1, 1, 0.93), 24, C_LINE, 16))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	bar.add_child(hb)

	hb.add_child(Icon.new("coin", 46))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", -4)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coin_lbl = _label("0", 36, C_TEXT)
	rate_lbl = _label("", 18, C_SUB)
	vb.add_child(coin_lbl)
	vb.add_child(rate_lbl)
	hb.add_child(vb)

	gs_box = HBoxContainer.new()
	gs_box.add_child(Icon.new("seed", 32))
	gs_lbl = _label("0", 24, Color("b07d14"))
	gs_box.add_child(gs_lbl)
	hb.add_child(gs_box)

	var gb := HBoxContainer.new()
	gb.add_child(Icon.new("gem", 32))
	gem_lbl = _label("0", 24, Color("3d93bd"))
	gb.add_child(gem_lbl)
	hb.add_child(gb)
	return bar


func _build_seed_panel() -> Control:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", _sb(Color(1, 1, 1, 0.93), 24, C_LINE, 10))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	panel.add_child(hb)

	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	var fill := _button("Fill\nEmpty", C_SKY, 17)
	fill.custom_minimum_size = Vector2(88, 62)
	fill.pressed.connect(func() -> void: Audio.play("plant" if Game.fill_empty() > 0 else "error"))
	var swap := _button("Swap\nAll", C_PINK, 17)
	swap.custom_minimum_size = Vector2(88, 62)
	swap.pressed.connect(_on_swap_pressed.bind(swap))
	actions.add_child(fill)
	actions.add_child(swap)
	hb.add_child(actions)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 136)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	seed_box = HBoxContainer.new()
	seed_box.add_theme_constant_override("separation", 8)
	seed_box.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(seed_box)
	hb.add_child(scroll)
	return panel


func _build_nav() -> Control:
	var nav := HBoxContainer.new()
	nav.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nav.add_theme_constant_override("separation", 8)
	var tabs := [["crops", "Crops", C_GREEN], ["farm", "Farm", C_EARTH], ["goals", "Goals", C_SKY],
		["rebirth", "Rebirth", C_GOLD], ["shop", "Shop", C_PINK]]
	for t in tabs:
		var id: String = t[0]
		var b := _button(t[1], t[2], 20)
		b.custom_minimum_size = Vector2(0, NAV_H)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void: toggle_tab(id))
		var dot := Icon.new("dot", 22)
		dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		dot.offset_left = -30
		dot.offset_right = -8
		dot.offset_top = 6
		dot.offset_bottom = 28
		dot.visible = false
		b.add_child(dot)
		nav.add_child(b)
		nav_buttons[id] = b
		nav_dots[id] = dot
	return nav


func _build_sheet() -> void:
	sheet = PanelContainer.new()
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	sheet.add_theme_stylebox_override("panel", _sb(C_BG, 28, C_LINE, 18))
	sheet.anchor_left = 0.0
	sheet.anchor_right = 1.0
	sheet.anchor_top = 0.3
	sheet.anchor_bottom = 1.0
	sheet.offset_left = 12
	sheet.offset_right = -12
	sheet.offset_top = 0
	sheet.offset_bottom = -(inset_bottom + 12.0 + NAV_H + 8.0)
	sheet.visible = false
	add_child(sheet)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	sheet.add_child(vb)
	var header := HBoxContainer.new()
	sheet_title = _label("", 32, C_TEXT)
	sheet_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(sheet_title)
	var close := _button("Close", C_GREY, 20)
	close.custom_minimum_size = Vector2(110, 54)
	close.pressed.connect(func() -> void:
		Audio.play("close")
		close_sheet())
	header.add_child(close)
	vb.add_child(header)

	sheet_scroll = ScrollContainer.new()
	sheet_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sheet_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	sheet_list = VBoxContainer.new()
	sheet_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet_list.add_theme_constant_override("separation", 10)
	sheet_list.mouse_filter = Control.MOUSE_FILTER_PASS
	sheet_scroll.add_child(sheet_list)
	vb.add_child(sheet_scroll)


func _build_toast() -> void:
	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	holder.offset_top = inset_top + 132.0
	add_child(holder)
	toast_panel = PanelContainer.new()
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.add_theme_stylebox_override("panel", _sb(Color(0.36, 0.27, 0.21, 0.88), 20, Color.TRANSPARENT, 18))
	toast_lbl = _label("", 21, Color.WHITE)
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_panel.add_child(toast_lbl)
	toast_panel.visible = false
	holder.add_child(toast_panel)


# ================================================================ seed bar

func _rebuild_seed_bar() -> void:
	for ch in seed_box.get_children():
		ch.queue_free()
	seed_cost_labels.clear()
	seed_level_labels.clear()
	var shown_locked := false
	for c in Game.CROPS:
		var id: String = c["id"]
		var is_unlocked := Game.unlocked.has(id)
		if not is_unlocked:
			if shown_locked:
				break
			shown_locked = true
		seed_box.add_child(_seed_card(c, is_unlocked))


func _seed_card(c: Dictionary, is_unlocked: bool) -> Button:
	var id: String = c["id"]
	var selected := is_unlocked and Game.selected_crop == id
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(118, 132)
	btn.mouse_filter = Control.MOUSE_FILTER_PASS
	btn.focus_mode = Control.FOCUS_NONE
	var sb := _sb(Color("f1fbe9") if selected else Color("fbf5ec"), 18)
	sb.set_border_width_all(4 if selected else 2)
	sb.border_color = C_GREEN if selected else C_LINE
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		btn.add_theme_stylebox_override(st, sb)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 0)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	btn.add_child(vb)
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)

	var icon := CropIcon.new(id, Vector2(96, 66))
	if not is_unlocked:
		icon.modulate = Color(0.4, 0.4, 0.4, 0.5)
	vb.add_child(icon)
	var name_lbl := _label(c["name"], 17, C_TEXT)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(name_lbl)
	var info: String
	if is_unlocked:
		info = "Lv %d  ·  %ss" % [Game.mastery_level(id), _short_time(Game.grow_time(id))]
	else:
		info = "Unlock " + Game.fmt(c["unlock"])
	var cost_lbl := _label(info, 15, C_SUB)
	cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(cost_lbl)
	if not is_unlocked:
		seed_cost_labels[id] = cost_lbl
	else:
		seed_level_labels[id] = cost_lbl
	btn.pressed.connect(_on_seed_pressed.bind(id))
	return btn


func _short_time(s: float) -> String:
	if s >= 10.0:
		return str(int(round(s)))
	return "%.1f" % s


func _on_seed_pressed(id: String) -> void:
	if Game.unlocked.has(id):
		Game.selected_crop = id
		Audio.play("click")
		_rebuild_seed_bar()
	elif Game.unlock_crop(id):
		Audio.play("unlock")
	else:
		Audio.play("error")


func _on_swap_pressed(btn: Button) -> void:
	if _confirm("swap", btn, "Sure?"):
		Audio.play("plant" if Game.swap_all() > 0 else "error")
		btn.text = "Swap\nAll"
	else:
		Audio.play("click")


## Two-tap confirmation for destructive buttons. Returns true on the second tap.
func _confirm(key: String, btn: Button, prompt: String) -> bool:
	var t := Time.get_ticks_msec()
	if confirm_until.get(key, 0) > t:
		confirm_until.erase(key)
		return true
	confirm_until[key] = t + 2500
	var original := btn.text
	btn.text = prompt
	get_tree().create_timer(2.5).timeout.connect(func() -> void:
		if is_instance_valid(btn) and btn.text == prompt:
			btn.text = original)
	return false


# ================================================================ sheets

func toggle_tab(tab: String) -> void:
	if sheet.visible and current_tab == tab:
		Audio.play("close")
		close_sheet()
	else:
		Audio.play("open")
		open_tab(tab)


func open_tab(tab: String) -> void:
	current_tab = tab
	sheet.visible = true
	_rebuild_sheet()
	sheet_scroll.scroll_vertical = 0


func close_sheet() -> void:
	sheet.visible = false
	current_tab = ""
	refreshers.clear()


func _rebuild_sheet() -> void:
	for ch in sheet_list.get_children():
		ch.queue_free()
	refreshers.clear()
	match current_tab:
		"crops":
			sheet_title.text = "Crops"
			_build_crops()
		"farm":
			sheet_title.text = "Farm"
			_build_farm()
		"goals":
			sheet_title.text = "Goals"
			_build_goals()
		"rebirth":
			sheet_title.text = "Rebirth"
			_build_rebirth()
		"shop":
			sheet_title.text = "Shop"
			_build_shop()
	_refresh()


func _row(icon_kind: String, title: String, desc: String, btn_color: Color = C_GREEN) -> Dictionary:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_theme_stylebox_override("panel", _sb(C_CARD, 20, C_LINE, 14))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	panel.add_child(hb)
	if icon_kind.begins_with("crop:"):
		hb.add_child(CropIcon.new(icon_kind.substr(5), Vector2(64, 54)))
	elif icon_kind != "":
		hb.add_child(Icon.new(icon_kind, 54))
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	var t := _label(title, 22, C_TEXT)
	var d := _label(desc, 16, C_SUB)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(t)
	vb.add_child(d)
	hb.add_child(vb)
	var btn := _button("", btn_color, 21)
	btn.custom_minimum_size = Vector2(150, 64)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.mouse_filter = Control.MOUSE_FILTER_PASS
	hb.add_child(btn)
	sheet_list.add_child(panel)
	return {"panel": panel, "title": t, "desc": d, "btn": btn}


func _section(text: String) -> void:
	var l := _label(text, 19, C_SUB)
	sheet_list.add_child(l)


func _info_card(lines: Array) -> void:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_theme_stylebox_override("panel", _sb(Color("fff1c7"), 20, Color("f2d27a"), 16))
	var vb := VBoxContainer.new()
	panel.add_child(vb)
	for line in lines:
		var l := _label(line[0], line[1], line[2] if line.size() > 2 else C_TEXT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(l)
	sheet_list.add_child(panel)


func _price(btn: Button, amount: float, gems: bool = false) -> void:
	btn.icon = gem_tex if gems else coin_tex
	btn.text = str(int(amount)) if gems else Game.fmt(amount)


var buy_amount := 1  # 1, 10 or -1 for "Max"


func _build_crops() -> void:
	_info_card([["Crop Mastery", 22],
		["Each level adds +25% to that crop's value. Levels 10, 25, 50, 100, 150... double it. Costs rise 15% per level, so when progress slows down, it's time to Rebirth.", 16, C_SUB]])
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	var amt_buttons := []
	for spec in [[1, "Buy x1"], [10, "Buy x10"], [-1, "Buy Max"]]:
		var amount: int = spec[0]
		var b := _button(spec[1], C_GREY, 19)
		b.custom_minimum_size = Vector2(0, 52)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.pressed.connect(func() -> void:
			buy_amount = amount
			Audio.play("click")
			_refresh())
		bar.add_child(b)
		amt_buttons.append([amount, b])
	sheet_list.add_child(bar)
	refreshers.append(func() -> void:
		for pair in amt_buttons:
			var b: Button = pair[1]
			var on: bool = pair[0] == buy_amount
			if b.get_meta("on", null) != on:
				b.set_meta("on", on)
				_style_button(b, C_GREEN if on else C_GREY, 19))

	for c in Game.CROPS:
		var id: String = c["id"]
		if not Game.unlocked.has(id):
			var lock := _row("crop:" + id, "Unlock " + str(c["name"]),
				"Sells for %s and grows in %ss." % [Game.fmt(float(c["value"]) * Game.base_income_mult()), _short_time(Game.grow_time(id))], C_EARTH)
			var lb: Button = lock["btn"]
			lb.pressed.connect(func() -> void: _on_seed_pressed(id))
			var unlock_cost: float = c["unlock"]
			refreshers.append(func() -> void:
				_price(lb, unlock_cost)
				lb.disabled = Game.coins < unlock_cost)
			break
		var r := _row("crop:" + id, "", "")
		var btn: Button = r["btn"]
		var title: Label = r["title"]
		var desc: Label = r["desc"]
		btn.pressed.connect(func() -> void:
			var want := buy_amount if buy_amount > 0 else 100000
			var got := Game.buy_mastery(id, want)
			if got > 0:
				Audio.play("coin")
				_pop(btn)
			else:
				Audio.play("error"))
		refreshers.append(func() -> void:
			var lv := Game.mastery_level(id)
			title.text = "%s  ·  Lv %d" % [Game.crop(id)["name"], lv]
			desc.text = "Sells for %s  ·  x2 at Lv %d" % [Game.fmt(Game.base_value(id)), Game.next_milestone(lv)]
			var n := buy_amount
			if n < 0:
				n = maxi(1, Game.mastery_affordable(id))
			var cost := Game.mastery_cost(id, n)
			_price(btn, cost)
			if buy_amount != 1:
				btn.text += "  x%d" % n
			btn.disabled = Game.coins < cost)


func _build_farm() -> void:
	_build_land()
	_section("Upgrades")
	_build_upgrades()


func _build_upgrades() -> void:
	for u in Game.UPGRADES:
		var r := _row(u["icon"], u["name"], u["desc"])
		var btn: Button = r["btn"]
		var title: Label = r["title"]
		var uid: String = u["id"]
		var def: Dictionary = u
		btn.pressed.connect(func() -> void:
			if Game.buy_upgrade(uid):
				Audio.play("unlock" if def["type"] == "once" else "coin")
				_pop(btn))
		var refresh := func() -> void:
			var maxed := Game.upgrade_maxed(def)
			if def["type"] == "level":
				title.text = "%s  Lv %d" % [def["name"], Game.lvl(uid)]
			if maxed:
				btn.icon = null
				btn.text = "Owned" if def["type"] == "once" else "Max"
				btn.disabled = true
			else:
				var cost := Game.upgrade_cost(def)
				_price(btn, cost)
				btn.disabled = Game.coins < cost
		refreshers.append(refresh)


func _build_land() -> void:
	var n := Game.grid_size
	if n >= Game.MAX_GRID:
		_info_card([["Your farm is %dx%d, the biggest it gets!" % [n, n], 22],
			["Keep growing with Crop Mastery and Rebirth.", 17, C_SUB]])
		return
	var r := _row("land", "Expand to %dx%d" % [n + 1, n + 1],
		"Your farm is %dx%d. Adds %d new plots; you can also tap the glowing outline next to your farm." % [n, n, 2 * n + 1], C_EARTH)
	var btn: Button = r["btn"]
	btn.pressed.connect(func() -> void: Audio.play("expand" if Game.expand_land() else "error"))
	refreshers.append(func() -> void:
		var cost := Game.expansion_cost()
		_price(btn, cost)
		btn.disabled = Game.coins < cost)


const GOAL_ICONS := {"harvests": "crop:wheat", "automation": "bot", "land": "land", "crops": "crop:carrot",
	"mastery": "bolt", "earned": "coin", "lucky": "clover", "rebirths": "cycle", "seeds": "seed",
	"prizes": "ribbon", "streak": "gift"}


func _build_daily_card() -> void:
	var r := _row("gift", "Daily Reward", "", C_PINK)
	var btn: Button = r["btn"]
	var title: Label = r["title"]
	var desc: Label = r["desc"]
	btn.pressed.connect(func() -> void:
		var got := Game.claim_daily()
		if got != "":
			Audio.play("reward")
			show_toast("Daily reward: " + got)
		else:
			Audio.play("error"))
	refreshers.append(func() -> void:
		var streak := Game.daily_next_streak()
		var slot := Game.daily_slot(streak)
		if Game.daily_available():
			title.text = "Daily Reward  ·  Day %d" % (slot + 1)
			desc.text = "%s. Come back every day: day 7 is the best." % Game.reward_text(Game.DAILY_REWARDS[slot])
			btn.text = "Claim"
			btn.disabled = false
		else:
			var nxt: Dictionary = Game.DAILY_REWARDS[Game.daily_slot(streak + 1)]
			title.text = "Daily Reward  ·  %d-day streak" % maxi(streak, 1)
			desc.text = "Claimed today. Tomorrow: %s." % Game.reward_text(nxt)
			btn.text = "Tomorrow"
			btn.disabled = true)


func _build_festival_card() -> void:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_theme_stylebox_override("panel", _sb(Color("ffe9ee"), 20, Color("f5a3b5"), 16))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)
	sheet_list.add_child(panel)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	vb.add_child(hb)
	var active := Game.festival_active()
	if active:
		hb.add_child(CropIcon.new(Game.festival["crop"], Vector2(64, 54)))
	else:
		hb.add_child(Icon.new("ribbon", 54))
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 2)
	var title := _label("", 22, Color("b04a64"))
	var desc := _label("", 16, C_SUB)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(title)
	tv.add_child(desc)
	hb.add_child(tv)
	if not active:
		refreshers.append(func() -> void:
			title.text = "Harvest Festival"
			desc.text = "Next festival in %s. Every 4 hours, one crop sells for x2 for an hour, and harvesting it wins prizes." % Game.fmt_time(Game.next_festival_at() - Game.clock()))
		return
	var cid: String = Game.festival["crop"]
	var cname: String = Game.crop(cid)["name"]
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 20)
	bar.show_percentage = false
	vb.add_child(bar)
	var tiers: Array = []
	for i in 3:
		var tl := _label("", 17, C_TEXT)
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(tl)
		tiers.append(tl)
	var swap: Button = null
	if Game.unlocked.has(cid):
		swap = _button("Plant %s everywhere" % cname, C_PINK, 20)
		swap.custom_minimum_size = Vector2(0, 58)
		swap.mouse_filter = Control.MOUSE_FILTER_PASS
		swap.pressed.connect(func() -> void:
			Game.selected_crop = cid
			var n := Game.swap_all()
			Audio.play("plant" if n > 0 else "error")
			if n > 0:
				show_toast("Planted %d %s plots" % [n, cname])
			Game.state_changed.emit())
		vb.add_child(swap)
	refreshers.append(func() -> void:
		if not Game.festival_active():
			if sheet.visible and current_tab == "goals":
				_rebuild_sheet.call_deferred()
			return
		var f: Dictionary = Game.festival
		var won := int(f["won"])
		var n := float(f["n"])
		title.text = "%s Festival  ·  %s left" % [cname, Game.fmt_time(Game.festival_time_left())]
		desc.text = "%s sells for x2. Harvest it to win prizes (harvests while you're away count too)." % cname
		var goal: float = float(f["goals"][mini(won, 2)])
		var prev: float = 0.0 if won == 0 else float(f["goals"][mini(won, 3) - 1])
		bar.value = 100.0 if won >= 3 else clampf((n - prev) / maxf(goal - prev, 1.0) * 100.0, 0.0, 100.0)
		for i in 3:
			var mark := "Won" if i < won else "%s / %s" % [Game.fmt(minf(n, float(f["goals"][i]))), Game.fmt(float(f["goals"][i]))]
			(tiers[i] as Label).text = "Prize %d  (%s):  %s" % [i + 1, mark, Game.reward_text(Game.FESTIVAL_PRIZES[i])]
			(tiers[i] as Label).add_theme_color_override("font_color", C_GREEN.darkened(0.2) if i < won else C_TEXT)
		if swap:
			swap.visible = Game.plots_without(cid) > 0)

func _build_goals() -> void:
	_build_daily_card()
	_build_festival_card()
	_section("Goals")
	var claimed := Game.goals_claimed.size()
	_info_card([["%d of %d goals complete" % [claimed, Game.GOALS.size()], 22],
		["Claimed goals give gems and a permanent income bonus that survives Rebirth. Current bonus: +%d%%." % int(round((Game.goal_mult() - 1.0) * 100.0)), 16, C_SUB]])
	# ready to claim first, then in progress, then done
	var ordered: Array = []
	for g in Game.GOALS:
		var rank := 1
		if Game.goals_claimed.has(g["id"]):
			rank = 2
		elif Game.goal_complete(g):
			rank = 0
		ordered.append([rank, ordered.size(), g])
	ordered.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var shown_in_progress := {}
	for item in ordered:
		var g: Dictionary = item[2]
		var rank: int = item[0]
		# only the next goal of each kind is shown while in progress
		if rank == 1:
			if shown_in_progress.has(g["stat"]):
				continue
			shown_in_progress[g["stat"]] = true
		var reward := "+%d gems  ·  +%d%% income" % [g["gems"], int(round(float(g["bonus"]) * 100.0))]
		var r := _row(GOAL_ICONS.get(g["stat"], "sun"), g["text"], reward, C_SKY)
		var btn: Button = r["btn"]
		var desc: Label = r["desc"]
		var gid: String = g["id"]
		if rank == 2:
			btn.text = "Done"
			btn.disabled = true
			(r["panel"] as Control).modulate = Color(1, 1, 1, 0.6)
			continue
		btn.text = "Claim"
		btn.disabled = rank != 0
		btn.pressed.connect(func() -> void:
			if Game.claim_goal(gid):
				Audio.play("reward")
				show_toast("+%d gems!" % g["gems"]))
		if rank == 1:
			var target: float = g["target"]
			refreshers.append(func() -> void:
				var v := minf(Game.goal_value(g["stat"]), target)
				desc.text = "%s / %s  ·  %s" % [Game.fmt(v), Game.fmt(target), reward])


func _build_rebirth() -> void:
	var head := PanelContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_PASS
	head.add_theme_stylebox_override("panel", _sb(Color("fff1c7"), 20, Color("f2d27a"), 16))
	var hv := VBoxContainer.new()
	head.add_child(hv)
	var owned := _label("", 26, Color("a8741a"))
	var bonus := _label("", 17, C_TEXT)
	bonus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(owned)
	hv.add_child(bonus)
	sheet_list.add_child(head)

	var r := _row("seed", "Sell the Farm", "", C_GOLD)
	var btn: Button = r["btn"]
	var desc: Label = r["desc"]
	btn.text = "Rebirth"
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 22)
	bar.show_percentage = false
	sheet_list.add_child(bar)
	btn.pressed.connect(func() -> void:
		if Game.prestige_gain() > 0 and _confirm("rebirth", btn, "Confirm?"):
			Game.do_prestige()
			Audio.play("rebirth")
			close_sheet()
		else:
			Audio.play("click"))
	refreshers.append(func() -> void:
		var gs := Game.golden_seeds
		var gain := Game.prestige_gain()
		owned.text = "%s Golden Seeds" % Game.fmt(gs)
		bonus.text = "Income x%s from seeds (+10%% each). %s ready to spend in the Seed Vault." % [Game.fmt(Game.seed_mult()), Game.fmt(Game.seeds_available())]
		var prev := pow(float(gs + gain), 3.0) * Game.SEED_DIVISOR
		var nxt := Game.next_seed_at()
		bar.value = clampf((Game.total_earned - prev) / maxf(nxt - prev, 1.0) * 100.0, 0.0, 100.0)
		if gain > 0:
			var tip := " That doubles your seeds!" if gain >= maxi(gs, 1) else " Tip: waiting until this doubles your seeds is usually worth it."
			desc.text = "Rebirth now for +%s Golden Seeds (income x%s).%s" % [Game.fmt(gain), Game.fmt(1.0 + Game.SEED_BONUS * (gs + gain)), tip]
		else:
			desc.text = "Seeds come from lifetime earnings. Next seed at %s earned (now %s)." % [Game.fmt(nxt), Game.fmt(Game.total_earned)]
		btn.disabled = gain == 0)
	_info_card([["Rebirth resets coins, land, crops, upgrades and Mastery. You keep Golden Seeds, Seed Vault perks, goals and gems.", 16, C_SUB]])

	_section("Seed Vault (permanent perks)")
	for p in Game.PERKS:
		var pr := _row(p["icon"], p["name"], p["desc"], C_GOLD)
		var pb: Button = pr["btn"]
		var pt: Label = pr["title"]
		var pid: String = p["id"]
		var def: Dictionary = p
		pb.pressed.connect(func() -> void:
			if Game.buy_perk(pid):
				Audio.play("unlock")
				_pop(pb)
			else:
				Audio.play("error"))
		refreshers.append(func() -> void:
			var lv := Game.perk(pid)
			pt.text = str(def["name"]) + ("  Lv %d" % lv if int(def["max"]) != 1 and lv > 0 else "")
			if Game.perk_maxed(def):
				pb.icon = null
				pb.text = "Owned" if int(def["max"]) == 1 else "Max"
				pb.disabled = true
			else:
				var cost := Game.perk_cost(def)
				pb.icon = seed_tex
				pb.text = Game.fmt(cost)
				pb.disabled = Game.seeds_available() < cost)


func _build_shop() -> void:
	_section("Boosts")
	var r1 := _row("bolt", "2x Earnings for 15 min", "Doubles every crop sale. Stacks with more time.", C_SKY)
	var b1: Button = r1["btn"]
	_price(b1, 25, true)
	b1.pressed.connect(func() -> void:
		if Game.spend_gems(25):
			Game.add_boost(15)
			Audio.play("reward")
			show_toast("2x Earnings active!")
		else:
			Audio.play("error"))

	var r2 := _row("sun", "Instant Harvest", "Ripens every crop on your farm right now.", C_SKY)
	var b2: Button = r2["btn"]
	_price(b2, 10, true)
	b2.pressed.connect(func() -> void:
		if Game.spend_gems(10):
			Game.instant_grow()
			Audio.play("reward")
		else:
			Audio.play("error"))

	var r3 := _row("coin", "Sack of Coins", "", C_SKY)
	var b3: Button = r3["btn"]
	var d3: Label = r3["desc"]
	_price(b3, 15, true)
	b3.pressed.connect(func() -> void:
		var amount := _sack_amount()
		if Game.spend_gems(15):
			Game.add_coins(amount, false)
			Audio.play("reward")
			show_toast("+%s coins!" % Game.fmt(amount))
		else:
			Audio.play("error"))
	refreshers.append(func() -> void:
		d3.text = "Get %s coins instantly (about 10 minutes of farming)." % Game.fmt(_sack_amount()))

	_section("Free rewards (placeholder ads)")
	var r4 := _row("tv", "Watch an Ad: +5 Gems", "Simulated rewarded ad. Available every 3 minutes.", C_PINK)
	var b4: Button = r4["btn"]
	b4.pressed.connect(_watch_ad.bind("gems"))
	var r5 := _row("tv", "Watch an Ad: 2x for 5 min", "Simulated rewarded ad. Shares the 3 minute cooldown.", C_PINK)
	var b5: Button = r5["btn"]
	b5.pressed.connect(_watch_ad.bind("boost"))
	refreshers.append(func() -> void:
		var left := Game.ad_cooldown_until - Game.now()
		for b: Button in [b4, b5]:
			b.disabled = left > 0.0
			b.text = Game.fmt_time(left) if left > 0.0 else "Watch")

	_section("Gem packs (placeholder store)")
	for p in Monetization.PRODUCTS:
		var gems: int = p["gems"]
		var desc := "%d gems" % gems if gems > 0 else "Removes ads and doubles ad rewards."
		var r := _row("gem", p["name"], desc, C_GREEN)
		var b: Button = r["btn"]
		b.text = p["price"]
		var pid: String = p["id"]
		b.pressed.connect(func() -> void:
			Audio.play("click")
			Monetization.purchase(pid))

	_section("Settings")
	var rm := _row("music", "Music", "Cozy background tunes.", C_GREEN)
	var bm: Button = rm["btn"]
	bm.pressed.connect(func() -> void:
		Audio.set_music_enabled(not Audio.music_enabled)
		Audio.play("click"))
	var rs := _row("speaker", "Sound Effects", "Taps, harvests and coins.", C_GREEN)
	var bs: Button = rs["btn"]
	bs.pressed.connect(func() -> void:
		Audio.set_sfx_enabled(not Audio.sfx_enabled)
		Audio.play("click"))
	refreshers.append(func() -> void:
		_toggle_look(bm, Audio.music_enabled)
		_toggle_look(bs, Audio.sfx_enabled))
	var r6 := _row("", "Reset Progress", "Erase this farm and start again from a 3x3 plot.", C_RED)
	var b6: Button = r6["btn"]
	b6.text = "Reset"
	b6.pressed.connect(func() -> void:
		if _confirm("reset", b6, "Sure?"):
			Game.reset_progress()
			Audio.play("close")
			close_sheet()
		else:
			Audio.play("click"))
	var stats := _label("Lifetime coins earned: %s" % Game.fmt(Game.total_earned), 16, C_SUB)
	sheet_list.add_child(stats)


func _toggle_look(btn: Button, on: bool) -> void:
	if btn.get_meta("on", null) == on:
		return
	btn.set_meta("on", on)
	btn.text = "On" if on else "Off"
	_style_button(btn, C_GREEN if on else C_GREY, 21)


func _watch_ad(kind: String) -> void:
	Monetization.show_rewarded_ad(kind, _ad_reward.bind(kind))


func _ad_reward(kind: String) -> void:
	Game.ad_cooldown_until = Game.now() + Game.AD_COOLDOWN
	Audio.play("reward")
	if kind == "gems":
		Game.grant_gems(5)
		show_toast("+5 gems!")
	else:
		Game.add_boost(5)
		show_toast("2x Earnings active!")


func _sack_amount() -> float:
	return maxf(100.0, maxf(Game.automated_rate(), Game.income_per_sec()) * 600.0)


# ================================================================ popups

func _modal(title: String, body: String, buttons: Array) -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.25, 0.18, 0.12, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	panel.add_theme_stylebox_override("panel", _sb(C_BG, 30, C_LINE, 28))
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)
	var t := _label(title, 34, C_TEXT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var b := _label(body, 21, C_SUB)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(500, 0)
	vb.add_child(b)
	for spec in buttons:
		var col: Color = spec[2] if spec.size() > 2 else C_GREEN
		var btn := _button(spec[0], col, 22)
		btn.custom_minimum_size = Vector2(0, 72)
		var cb: Callable = spec[1]
		btn.pressed.connect(func() -> void:
			Audio.play("click", -4.0)
			root.queue_free()
			if cb.is_valid():
				cb.call())
		vb.add_child(btn)
	panel.pivot_offset = Vector2(280, 150)
	panel.scale = Vector2(0.85, 0.85)
	create_tween().tween_property(panel, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return root


func _show_offline() -> void:
	var info := Game.pending_offline
	Game.pending_offline = {}
	if info.is_empty():
		return
	var secs: float = info["secs"]
	var earned: float = info["earned"]
	if earned <= 0.0:
		if secs > 120.0 and not Game.has("harvester"):
			show_toast("Welcome back! Buy the Harvest Bot to earn while you're away.")
		return
	var body := "You were away for %s.\nYour farm earned %s coins." % [Game.fmt_time(secs), Game.fmt(earned)]
	if secs > Game.offline_cap_seconds():
		var how := ""
		if not Game.upgrade_maxed(Game.upgrade_def("silo")):
			how = " Upgrade the Storage Silo to keep earning longer."
		elif not Game.perk_maxed(Game.perk_def("long_nap")):
			how = " The Long Nap perk in the Seed Vault adds more."
		body += "\n\nOffline earnings stop after %s.%s" % [Game.fmt_time(Game.offline_cap_seconds()), how]
	var buttons: Array = [["Collect", func() -> void: Audio.play("reward")]]
	if secs >= Game.OFFLINE_AD_MIN_SECS:
		var bonus := earned * (Game.OFFLINE_AD_MULT - 1.0)
		buttons.append(["Watch Ad: Triple It (+%s)" % Game.fmt(bonus), _watch_offline_ad.bind(bonus), C_PINK])
	_modal("Welcome back!", body, buttons)


## "42:10" style countdown for the festival chip.
func _short_clock(secs: float) -> String:
	var s := int(ceil(secs))
	return "%d:%02d" % [s / 60, s % 60]


func _show_daily() -> void:
	if not Game.daily_available():
		return
	var streak := Game.daily_next_streak()
	var today := Game.daily_slot(streak)
	var body := "Day %d of 7. Log in every day for bigger rewards.\nMissing a day starts the streak over." % (today + 1)
	var root := _modal("Daily Reward", body, [
		["Claim: " + Game.reward_text(Game.DAILY_REWARDS[today]), _claim_daily_popup, C_PINK],
	])
	var vb: VBoxContainer = root.get_child(1).get_child(0).get_child(0)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	for i in Game.DAILY_REWARDS.size():
		row.add_child(_day_chip(i, today))
	vb.add_child(row)
	vb.move_child(row, 2)


func _day_chip(i: int, today: int) -> Control:
	var r: Dictionary = Game.DAILY_REWARDS[i]
	var p := PanelContainer.new()
	var col := Color("ffe3ea") if i == today else (Color("eef7e9") if i < today else C_CARD)
	var edge := Color("f57f93") if i == today else C_LINE
	p.add_theme_stylebox_override("panel", _sb(col, 14, edge, 6))
	p.custom_minimum_size = Vector2(64, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	var d := _label("Day %d" % (i + 1), 15, C_SUB)
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(d)
	var kind := "coin" if float(r["coins"]) > 0.0 else ("gem" if int(r["gems"]) > 0 else "bolt")
	var ic := Icon.new(kind, 34)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var amount := ""
	if kind == "coin":
		amount = Game.fmt(Game.reward_coins(r))
	elif kind == "gem":
		amount = str(int(r["gems"]))
	else:
		amount = "%dm" % int(r["boost"])
	if i == 6:
		amount = "%d+%dm" % [int(r["gems"]), int(r["boost"])]
	var a := _label("Done" if i < today else amount, 15, C_TEXT)
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(a)
	if i < today:
		p.modulate = Color(1, 1, 1, 0.7)
	return p


func _claim_daily_popup() -> void:
	var got := Game.claim_daily()
	if got != "":
		Audio.play("reward")
		show_toast("Daily reward: " + got)


func _watch_offline_ad(bonus: float) -> void:
	Monetization.show_rewarded_ad("offline", _offline_reward.bind(bonus))


## Pays the extra coins on top of what was already collected.
func _offline_reward(bonus: float) -> void:
	Game.add_coins(bonus)
	Audio.play("reward")
	show_toast("Tripled! +%s coins" % Game.fmt(bonus))


func _on_ad_requested(_placement: String, on_reward: Callable) -> void:
	_modal("Ad Placeholder", "A rewarded video ad would play here.\nNo ad network is connected yet.", [
		["Finish Ad & Claim Reward", on_reward, C_PINK],
		["Cancel", Callable(), C_GREY],
	])


func show_toast(msg: String) -> void:
	if toast_queue.size() < 4 and not toast_queue.has(msg) and not (toast_panel.visible and toast_lbl.text == msg):
		toast_queue.append(msg)


func _pop(c: Control) -> void:
	c.pivot_offset = c.size * 0.5
	var tw := create_tween()
	tw.tween_property(c, "scale", Vector2(1.12, 1.12), 0.08)
	tw.tween_property(c, "scale", Vector2.ONE, 0.12)


# ================================================================ update loop

func _on_state_changed() -> void:
	_rebuild_seed_bar()
	if sheet.visible:
		_rebuild_sheet()
	if not Game.pending_offline.is_empty():
		_show_offline()
	_refresh()


func _process(delta: float) -> void:
	refresh_t += delta
	if refresh_t >= 0.2:
		refresh_t = 0.0
		_refresh()
	if toast_t > 0.0:
		toast_t -= delta
		toast_panel.modulate.a = clampf(toast_t * 3.0, 0.0, 1.0)
		if toast_t <= 0.0:
			toast_panel.visible = false
	elif not toast_queue.is_empty():
		toast_lbl.text = toast_queue.pop_front()
		toast_panel.visible = true
		toast_panel.modulate.a = 1.0
		toast_t = 2.4


func _refresh() -> void:
	coin_lbl.text = Game.fmt(Game.coins)
	var rate := Game.income_per_sec()
	rate_lbl.text = ("+%s / sec" % Game.fmt(rate)) if rate > 0.0 else "Tap soil to plant"
	gem_lbl.text = str(Game.gems)
	gs_lbl.text = str(Game.golden_seeds)
	gs_box.visible = Game.golden_seeds > 0 or Game.prestige_gain() > 0
	var boost_left := Game.boost_left
	boost_chip.visible = boost_left > 0.0
	if boost_left > 0.0:
		boost_lbl.text = "2x Earnings  " + Game.fmt_time(boost_left)
	fest_chip.visible = Game.festival_active()
	if fest_chip.visible:
		var f: Dictionary = Game.festival
		var won := int(f["won"])
		var prog := "All prizes won!" if won >= 3 else "%s/%s" % [Game.fmt(float(f["n"])), Game.fmt(float(f["goals"][won]))]
		fest_lbl.text = "%s Festival  %s  ·  %s" % [Game.crop(f["crop"])["name"], _short_clock(Game.festival_time_left()), prog]

	for id in seed_level_labels:
		(seed_level_labels[id] as Label).text = "Lv %d  ·  %ss" % [Game.mastery_level(id), _short_time(Game.grow_time(id))]
	for id in seed_cost_labels:
		var l: Label = seed_cost_labels[id]
		var afford := Game.coins >= float(Game.crop(id)["unlock"])
		l.add_theme_color_override("font_color", C_GREEN.darkened(0.15) if afford else C_SUB)

	var farm_dot := Game.grid_size < Game.MAX_GRID and Game.coins >= Game.expansion_cost()
	for u in Game.UPGRADES:
		if not farm_dot and not Game.upgrade_maxed(u) and Game.coins >= Game.upgrade_cost(u):
			farm_dot = true
	var nxt := Game.next_locked_crop()
	var crops_dot := not nxt.is_empty() and Game.coins >= float(nxt["unlock"])
	if not crops_dot and Game.coins >= Game.mastery_cost(Game.selected_crop) * 5.0:
		crops_dot = true
	var perk_dot := false
	for p in Game.PERKS:
		if not Game.perk_maxed(p) and Game.seeds_available() >= Game.perk_cost(p):
			perk_dot = true
			break
	nav_dots["crops"].visible = crops_dot
	nav_dots["farm"].visible = farm_dot
	nav_dots["goals"].visible = Game.goals_ready() > 0 or Game.daily_available()
	nav_dots["rebirth"].visible = perk_dot or Game.prestige_gain() >= maxi(1, Game.golden_seeds)
	nav_dots["shop"].visible = Game.ad_cooldown_until <= Game.now()

	for f in refreshers:
		(f as Callable).call()
