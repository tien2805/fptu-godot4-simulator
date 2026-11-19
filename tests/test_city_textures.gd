# File: res://tests/test_city_textures.gd
# Headless check that every code-drawn city texture (generate_city_textures.py) loads through the
# project's own loader (FileAccess + load_png_from_buffer, i.e. the importer="keep" path) and is 512 px wide (the W8
# shophouse atlas 2048, its emission map 1024).
# Run:  godot --headless --path . --script tests/test_city_textures.gd
extends SceneTree

const FILES: Array[String] = [
	"city_tower_facade.png", "city_tower_facade_n.png",
	"city_beverly_facade.png", "city_beverly_facade_n.png",
	"city_mall_facade.png", "city_shophouse_facade.png", "city_industrial_facade.png",
	"city_canal_water.png", "city_road_overlay.png", "city_roof_flat.png",
	# W8 city: the night emission maps (spec 14.2), read by ViceStyle.window_emission_texture
	"city_tower_facade_e.png", "city_beverly_facade_e.png", "city_mall_facade_e.png", "city_shophouse_facade_e.png",
	"city_industrial_facade_e.png", "city_shophouse_facade_shut.png", "city_ground_vice.png",
]

const WIDTHS: Dictionary = {"city_shophouse_facade.png": 2048, "city_shophouse_facade_e.png": 1024, "city_shophouse_facade_shut.png": 2048}


func _initialize() -> void:
	var problems: int = 0
	for f in FILES:
		var tex: Texture2D = FPTUCampusBuilder.load_texture(f)
		if tex == null:
			push_error("city texture missing or unreadable: " + f)
			problems += 1
			continue
		var want_w: int = int(WIDTHS.get(f, 512))
		if tex.get_width() != want_w or tex.get_height() < 128:
			push_error("city texture %s has size %d x %d, expected %d px wide" % [f, tex.get_width(), tex.get_height(), want_w])
			problems += 1
	if problems > 0:
		print("FAILED: %d city texture problem(s)" % problems)
		quit(1)
		return
	print("✅ SUCCESS: CITY TEXTURES OK n=%d" % FILES.size())
	quit(0)
