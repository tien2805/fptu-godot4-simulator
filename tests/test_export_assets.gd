# File: res://tests/test_export_assets.gd
# The packed game reads assets/textures/*.png, assets/audio/*.wav and assets/data/*.json as raw files (export_presets.cfg
# include_filter). A PNG imported as a texture is left out of the package and is then missing on every other PC, while
# everything looks fine here: every PNG there must have importer="keep". New texture: write its .import like the others.
extends SceneTree


func _initialize() -> void:
	var bad: Array[String] = []
	var n: int = 0
	for f: String in DirAccess.get_files_at("res://assets/textures"):
		if f.get_extension() != "png":
			continue
		n += 1
		var imp: String = FileAccess.get_file_as_string("res://assets/textures/%s.import" % f)
		if not imp.contains("importer=\"keep\""):
			bad.append(f)
	var preset: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	var filtered: bool = preset.contains("assets/textures/*.png") and preset.contains("assets/audio/*.wav") and preset.contains("assets/data/*.json")
	if n > 200 and bad.is_empty() and filtered:
		print("SUCCESS: EXPORT ASSETS (%d textures packed as raw files)" % n)
		quit(0)
	else:
		print("FAIL: %d textures, not packed: %s, filter %s" % [n, str(bad), filtered])
		quit(1)
