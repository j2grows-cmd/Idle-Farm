extends Control
## Pastel sky gradient with slowly drifting clouds, drawn behind the farm.

const TOP := Color("b9e3f2")
const BOTTOM := Color("e8f6e6")

var t := 0.0
var clouds: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 7:
		clouds.append({
			"x": rng.randf_range(0.0, 900.0),
			"y": rng.randf_range(0.05, 0.85),
			"s": rng.randf_range(0.6, 1.25),
			"v": rng.randf_range(5.0, 14.0),
		})


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([TOP, TOP, BOTTOM, BOTTOM]))
	for c in clouds:
		var s: float = c["s"]
		var x: float = fmod(float(c["x"]) + t * float(c["v"]), w + 320.0) - 160.0
		var y: float = float(c["y"]) * h
		var col := Color(1, 1, 1, 0.75)
		draw_circle(Vector2(x, y), 34.0 * s, col)
		draw_circle(Vector2(x + 36.0 * s, y + 8.0 * s), 26.0 * s, col)
		draw_circle(Vector2(x - 36.0 * s, y + 10.0 * s), 24.0 * s, col)
		draw_rect(Rect2(x - 36.0 * s, y + 8.0 * s, 72.0 * s, 26.0 * s), col)
