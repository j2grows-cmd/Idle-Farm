extends Node
## Builds the scene: sky background, farm view and HUD.

const SkyView = preload("res://scripts/sky.gd")
const FarmView = preload("res://scripts/farm_view.gd")
const Hud = preload("res://scripts/hud.gd")


func _ready() -> void:
	# Rounded system font on iOS; falls back to Godot's default font elsewhere.
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["SF Pro Rounded", "Arial Rounded MT Bold", "Avenir Next", "Nunito", "Helvetica Neue"])
	font.font_weight = 700
	ThemeDB.fallback_font = font

	var bg := CanvasLayer.new()
	bg.layer = -10
	add_child(bg)
	bg.add_child(SkyView.new())

	var farm := FarmView.new()
	add_child(farm)

	var ui := CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	var hud := Hud.new()
	hud.farm = farm
	ui.add_child(hud)
	farm.ghost_tapped.connect(func() -> void: hud.open_tab("farm"))
