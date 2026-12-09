extends RefCounted
## Procedural crop drawings shared by the farm view and the UI icons.
## Every function draws onto `ci` and must be called from inside its _draw().

const LEAF := Color("86cc6e")
const LEAF_DARK := Color("62ad58")
const STEM := Color("74b85f")
const COLORS := {
	"wheat": Color("f2cf63"),
	"carrot": Color("f39a4a"),
	"corn": Color("f7dc5c"),
	"tomato": Color("ef6a5f"),
	"pumpkin": Color("f4a24b"),
	"strawberry": Color("ee5d6c"),
	"sunflower": Color("ffd33d"),
	"golden_wheat": Color("ffc21a"),
}
# Four plants per plot, listed back to front so nearer ones overlap farther ones.
const CLUSTER := [Vector2(0, -11), Vector2(-22, 0), Vector2(22, 0), Vector2(0, 11)]
const TRIO := [Vector2(0, -10), Vector2(-19, 4), Vector2(19, 4)]


static func color_of(id: String) -> Color:
	return COLORS.get(id, Color.WHITE)


static func ellipse(ci: CanvasItem, c: Vector2, r: Vector2, col: Color, seg: int = 16) -> void:
	if r.x < 0.5 or r.y < 0.5:
		return
	var pts := PackedVector2Array()
	for i in seg:
		var a := TAU * i / seg
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	ci.draw_colored_polygon(pts, col)


static func leaf(ci: CanvasItem, base: Vector2, dir: Vector2, length: float, width: float, col: Color) -> void:
	if length < 1.0 or width < 0.5:
		return
	var tip := base + dir * length
	var n := Vector2(-dir.y, dir.x) * width
	var mid := base + dir * length * 0.45
	ci.draw_colored_polygon(PackedVector2Array([base, mid + n, tip, mid - n]), col)


static func sparkle(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	if r < 1.0:
		return
	var q := r * 0.28
	ci.draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -r), c + Vector2(q, -q), c + Vector2(r, 0), c + Vector2(q, q),
		c + Vector2(0, r), c + Vector2(-q, q), c + Vector2(-r, 0), c + Vector2(-q, -q),
	]), col)


## p: growth progress 0..1 (1 = ripe). t: time for gentle swaying. k: scale.
static func draw_crop(ci: CanvasItem, base: Vector2, id: String, p: float, t: float, k: float = 1.0) -> void:
	if p < 0.2:
		_sprout(ci, base, p / 0.2, k)
		return
	var g := clampf((p - 0.2) / 0.8, 0.0, 1.0)
	match id:
		"wheat":
			_wheat(ci, base, g, t, k, COLORS["wheat"])
		"golden_wheat":
			_wheat(ci, base, g, t, k, COLORS["golden_wheat"])
			if g >= 1.0:
				for i in 3:
					var ph := t * 2.0 + i * 2.1
					var a := (sin(ph) + 1.0) * 0.5
					sparkle(ci, base + Vector2((i - 1) * 20.0, -38.0 - i * 6.0) * k, 5.0 * k * a, Color(1, 1, 0.85, a))
		"carrot":
			_carrot(ci, base, g, t, k)
		"corn":
			_corn(ci, base, g, t, k)
		"tomato":
			_tomato(ci, base, g, k)
		"pumpkin":
			_pumpkin(ci, base, g, k)
		"strawberry":
			_strawberry(ci, base, g, k)
		"sunflower":
			_sunflower(ci, base, g, t, k)
		_:
			_sprout(ci, base, 1.0, k)


static func _sprout(ci: CanvasItem, base: Vector2, a: float, k: float) -> void:
	var ln := (5.0 + 6.0 * a) * k
	for o: Vector2 in CLUSTER:
		var b := base + o * k * 0.8
		ci.draw_line(b, b + Vector2(0, -3.0 * k), STEM, 2.0 * k)
		leaf(ci, b + Vector2(0, -3.0 * k), Vector2(-0.75, -0.65), ln, 2.6 * k, LEAF)
		leaf(ci, b + Vector2(0, -3.0 * k), Vector2(0.75, -0.65), ln, 2.6 * k, LEAF_DARK)


static func _wheat(ci: CanvasItem, base: Vector2, g: float, t: float, k: float, gold: Color) -> void:
	var sc := (0.45 + 0.55 * g) * k
	var head := LEAF.lerp(gold, g)
	var stalk := STEM.lerp(gold.darkened(0.25), g)
	for o: Vector2 in CLUSTER:
		var b := base + o * k
		for j in 3:
			var dx := (j - 1) * 6.0 * k
			var sway := sin(t * 2.0 + o.x * 0.1 + j) * 2.5 * k
			var tip := b + Vector2(dx + sway, -34.0 * sc)
			ci.draw_line(b + Vector2(dx * 0.4, 0), tip, stalk, 2.0 * k)
			ellipse(ci, tip + Vector2(0, -5.0 * sc), Vector2(3.4, 8.5) * sc, head, 12)
			ellipse(ci, tip + Vector2(-1.0, -7.0) * sc, Vector2(1.2, 3.5) * sc, head.lightened(0.3), 8)


static func _carrot(ci: CanvasItem, base: Vector2, g: float, t: float, k: float) -> void:
	var sc := (0.5 + 0.5 * g) * k
	var orange: Color = COLORS["carrot"]
	for o: Vector2 in CLUSTER:
		var b := base + o * k
		if g > 0.3:
			ellipse(ci, b + Vector2(0, -1.0 * k), Vector2(7.0, 4.5) * k * g, orange)
			ellipse(ci, b + Vector2(-2.0, -2.0) * k, Vector2(2.5, 1.5) * k * g, orange.lightened(0.3))
		for j in 3:
			var ang := -PI * 0.5 + (j - 1) * 0.5 + sin(t * 1.7 + o.y) * 0.08
			var col := LEAF_DARK if j == 1 else LEAF
			leaf(ci, b + Vector2(0, -3.0 * k), Vector2(cos(ang), sin(ang)), 22.0 * sc, 4.5 * sc, col)


static func _corn(ci: CanvasItem, base: Vector2, g: float, t: float, k: float) -> void:
	var sc := (0.4 + 0.6 * g) * k
	for o: Vector2 in TRIO:
		var b := base + o * k
		var h := 60.0 * sc
		var sway := sin(t * 1.5 + o.x) * 1.5 * k
		var top := b + Vector2(sway, -h)
		ci.draw_line(b, top, STEM, 4.0 * k)
		leaf(ci, b + Vector2(0, -h * 0.25), Vector2(-0.85, -0.5), 22.0 * sc, 4.5 * sc, LEAF)
		leaf(ci, b + Vector2(0, -h * 0.5), Vector2(0.85, -0.55), 22.0 * sc, 4.5 * sc, LEAF_DARK)
		leaf(ci, b + Vector2(0, -h * 0.72), Vector2(-0.8, -0.6), 16.0 * sc, 3.5 * sc, LEAF)
		if g > 0.35:
			var cob := LEAF.lerp(COLORS["corn"], g)
			ellipse(ci, b + Vector2(6.0 * k, -h * 0.52), Vector2(4.8, 11.0) * sc, cob)
			leaf(ci, b + Vector2(3.0 * k, -h * 0.36), Vector2(0.35, -0.94), 14.0 * sc, 3.8 * sc, LEAF_DARK)
		var tassel := STEM.lerp(Color("e3c27a"), g)
		for j in 3:
			ci.draw_line(top, top + Vector2((j - 1) * 5.0, -7.0) * sc, tassel, 2.0 * k)


static func _tomato(ci: CanvasItem, base: Vector2, g: float, k: float) -> void:
	var sc := (0.5 + 0.5 * g) * k
	var red: Color = COLORS["tomato"]
	for o: Vector2 in [Vector2(-15, -3), Vector2(15, 4)]:
		var b := base + o * k
		ci.draw_line(b, b + Vector2(0, -42.0 * sc), Color("b08968"), 2.5 * k)
		ellipse(ci, b + Vector2(0, -22.0 * sc), Vector2(17, 16) * sc, LEAF_DARK)
		ellipse(ci, b + Vector2(-5.0, -29.0) * sc, Vector2(11, 9) * sc, LEAF)
		ellipse(ci, b + Vector2(6.0, -16.0) * sc, Vector2(9, 7) * sc, LEAF)
		if g > 0.3:
			var col := LEAF.lerp(red, g)
			for q: Vector2 in [Vector2(-8, -15), Vector2(7, -24), Vector2(2, -11), Vector2(-3, -30)]:
				var r := 5.0 * sc * (0.6 + 0.4 * g)
				ellipse(ci, b + q * sc, Vector2(r, r), col, 12)
				ellipse(ci, b + q * sc + Vector2(-1.5, -1.5) * sc, Vector2(r, r) * 0.35, col.lightened(0.4), 8)


static func _pumpkin(ci: CanvasItem, base: Vector2, g: float, k: float) -> void:
	var sc := (0.35 + 0.65 * g) * k
	ellipse(ci, base + Vector2(-24, 6) * k, Vector2(13, 7) * k, LEAF_DARK)
	ellipse(ci, base + Vector2(24, 2) * k, Vector2(12, 7) * k, LEAF_DARK)
	ellipse(ci, base + Vector2(-6, 14) * k, Vector2(10, 5) * k, LEAF)
	var col := LEAF.lerp(COLORS["pumpkin"], g)
	var c := base + Vector2(0, -12.0 * sc)
	ellipse(ci, c, Vector2(28, 18) * sc, col.darkened(0.12), 20)
	ellipse(ci, c, Vector2(19, 17) * sc, col, 20)
	ellipse(ci, c, Vector2(8, 16) * sc, col.lightened(0.12), 16)
	ellipse(ci, c + Vector2(-9, -8) * sc, Vector2(4, 2.5) * sc, col.lightened(0.35), 10)
	ci.draw_line(c + Vector2(0, -15) * sc, c + Vector2(4, -24) * sc, Color("7a9a4a"), 4.0 * k)


static func _strawberry(ci: CanvasItem, base: Vector2, g: float, k: float) -> void:
	var sc := (0.5 + 0.5 * g) * k
	var red: Color = COLORS["strawberry"]
	for o: Vector2 in CLUSTER:
		var b := base + o * k
		ellipse(ci, b + Vector2(0, -5) * sc, Vector2(12, 6.5) * sc, LEAF_DARK)
		leaf(ci, b + Vector2(0, -4) * sc, Vector2(-0.8, -0.6), 12.0 * sc, 4.0 * sc, LEAF)
		leaf(ci, b + Vector2(0, -4) * sc, Vector2(0.8, -0.6), 12.0 * sc, 4.0 * sc, LEAF)
		if g > 0.3:
			var col := Color("f4f1d0").lerp(red, g)
			var bb := b + Vector2(5, -3) * sc
			ci.draw_colored_polygon(PackedVector2Array([
				bb + Vector2(-5, -5) * sc, bb + Vector2(5, -5) * sc, bb + Vector2(0, 5) * sc]), col)
			ellipse(ci, bb + Vector2(0, -5) * sc, Vector2(5, 2.5) * sc, col, 10)
			ellipse(ci, bb + Vector2(0, -7) * sc, Vector2(3.5, 1.6) * sc, LEAF, 8)
			ci.draw_circle(bb + Vector2(-1.5, -2) * sc, 0.8 * sc, Color("ffe9a0"))
			ci.draw_circle(bb + Vector2(1.5, 0) * sc, 0.8 * sc, Color("ffe9a0"))


static func _sunflower(ci: CanvasItem, base: Vector2, g: float, t: float, k: float) -> void:
	var sc := (0.4 + 0.6 * g) * k
	var yellow: Color = COLORS["sunflower"]
	for o: Vector2 in TRIO:
		var b := base + o * k
		var h := 66.0 * sc
		var c := b + Vector2(sin(t * 1.2 + o.x) * 1.5 * k, -h)
		ci.draw_line(b, c, STEM, 3.5 * k)
		leaf(ci, b + Vector2(0, -h * 0.35), Vector2(-0.85, -0.45), 18.0 * sc, 6.0 * sc, LEAF)
		leaf(ci, b + Vector2(0, -h * 0.55), Vector2(0.85, -0.45), 18.0 * sc, 6.0 * sc, LEAF_DARK)
		if g < 0.5:
			ellipse(ci, c, Vector2(6, 7) * sc, LEAF_DARK, 12)
		else:
			var open := (g - 0.5) * 2.0
			for i in 12:
				var ang := i * TAU / 12.0
				leaf(ci, c, Vector2(cos(ang), sin(ang) * 0.85), 15.0 * sc * open, 4.2 * sc, yellow)
			ci.draw_circle(c, 7.0 * sc, Color("8a5a3c"))
			ci.draw_circle(c + Vector2(-2, -2) * sc, 2.5 * sc, Color("a8774f"))
