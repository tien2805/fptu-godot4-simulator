# File: res://tests/test_settings.gd
# Headless test of the Wave 7 settings in GameFX (plan 2026-11-17-w7-system.md, task 2):
#   - defaults: frame cap 60, V-Sync on, render scale 100 %, aspect keep, sensitivity 1.0, no invert, wheel key Tab,
#     shake and flash 100 %;
#   - a settings.cfg from before Wave 7 (only the old keys) loads its old values and the defaults for the new ones;
#   - every option: set_option -> get_option, saved, read back by load_settings; out-of-range values are made safe;
#   - display_plan() (frame cap, V-Sync, render scale + mode, aspect) and quality_plan() (the lowest tier is cheaper on
#     every axis); nothing is applied headless (Engine.max_fps stays);
#   - a damaged settings.cfg does not break loading;
#   - headless, the real settings.cfg is neither read nor written;
#   - UserPrefs.look (sensitivity, invert Y);
#   - the Music duck: the bus is the slider plus the deepest duck, and a slider move during a duck is kept.
# The settings file is a temp file outside user://.
# Run:  bash tools/gdtest.sh tests/test_settings.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")

var fails: Array[String] = []


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_settings")
	call_deferred("_run")


func _write(path: String, text: String) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _run() -> void:
	var fx: Node = root.get_node_or_null("GameFX")
	if not _check(fx != null, "GameFX autoload"):
		quit(1)
		return
	var fps0: int = Engine.max_fps
	var easy0: bool = Difficulty.easy

	# --- headless: the real settings.cfg is never written (and was not read: the defaults below)
	var real: String = String(fx.get("SETTINGS_PATH"))
	_check(String(fx.get("settings_path")) == real, "settings_path starts as the real path")
	var had: bool = FileAccess.file_exists(real)
	var mtime: int = FileAccess.get_modified_time(real) if had else 0
	fx.call("save_settings")
	_check(FileAccess.file_exists(real) == had and (not had or FileAccess.get_modified_time(real) == mtime), "headless: save_settings does not write the real settings.cfg")

	# --- defaults
	_check(int(fx.get("frame_cap")) == 60 and bool(fx.get("vsync")) and is_equal_approx(float(fx.get("render_scale")), 1.0) and not bool(fx.get("aspect_expand")),
		"defaults: frame cap 60, V-Sync on, render scale 100 %%, aspect keep (%s %s %s %s)" % [str(fx.get("frame_cap")), str(fx.get("vsync")), str(fx.get("render_scale")), str(fx.get("aspect_expand"))])
	_check(is_equal_approx(UserPrefs.mouse_sens, 1.0) and not UserPrefs.invert_y and UserPrefs.wheel_key == KEY_TAB and is_equal_approx(UserPrefs.shake, 1.0) and is_equal_approx(UserPrefs.flash, 1.0),
		"defaults: sensitivity 1, no invert, wheel key Tab, shake and flash 100 %")
	for name: String in (fx.get("OPTIONS") as Dictionary).keys():
		var o: Array = (fx.get("OPTIONS") as Dictionary)[name]
		_check(fx.call("get_option", name) == o[2], "default of %s is %s (got %s)" % [name, str(o[2]), str(fx.call("get_option", name))])

	# --- an old file (before Wave 7): old values kept, new options at their defaults
	var path: String = TmpUser.file("settings.cfg")
	fx.set("settings_path", path)
	_write(path, "[video]\n\nquality=1\nfullscreen=false\nart_style=\"vice\"\ntrails=false\nrim_light=false\n\n[story]\n\nreduce_scares=true\nrandom_scares=false\n\n[gameplay]\n\ndifficulty=\"easy\"\n\n[audio]\n\nvol_master=0.5\nvol_music=0.35\nvol_sfx=0.9\nvol_ui=0.2\n")
	fx.call("set_option", "frame_cap", 144, false)   # must come back to the default when the file has no such key
	fx.call("load_settings")
	_check(int(fx.get("visual_quality")) == 1 and not bool(fx.get("rim_light")) and bool(fx.get("reduce_scares")) and not bool(fx.get("random_scares")) and Difficulty.easy,
		"old file: quality, rim light, the scare options and Dễ are loaded")
	_check(is_equal_approx(float(fx.call("get_volume", "Music")), 0.35) and is_equal_approx(float(fx.call("get_volume", "UI")), 0.2), "old file: the volumes are loaded")
	_check(int(fx.get("frame_cap")) == 60 and bool(fx.get("vsync")) and is_equal_approx(UserPrefs.mouse_sens, 1.0), "old file: the new options take their defaults")
	fx.call("save_settings")
	var cfg := ConfigFile.new()
	_check(cfg.load(path) == OK and int(cfg.get_value("video", "quality", -1)) == 1 and int(cfg.get_value("video", "frame_cap", -1)) == 60 and cfg.has_section_key("video", "trails"),
		"saving keeps the old keys and adds the new ones")

	# --- every option round-trips through the file
	var want: Dictionary = {"frame_cap": 120, "vsync": false, "render_scale": 0.75, "aspect_expand": true, "mouse_sens": 1.6,
		"invert_y": true, "wheel_key": KEY_V, "shake": 0.25, "flash": 0.0}
	var seen: Array[String] = []
	var on_changed: Callable = func(n: String) -> void: seen.append(n)
	fx.connect("option_changed", on_changed)
	for name2: String in want.keys():
		fx.call("set_option", name2, want[name2])
	fx.disconnect("option_changed", on_changed)
	_check(seen.size() == want.size(), "option_changed fires once per set_option (%d)" % seen.size())
	for name3: String in want.keys():
		fx.call("set_option", name3, (fx.get("OPTIONS") as Dictionary)[name3][2], false)   # back to defaults in memory only
	fx.call("load_settings")
	for name4: String in want.keys():
		var got: Variant = fx.call("get_option", name4)
		var same: bool = is_equal_approx(float(got), float(want[name4])) if want[name4] is float else got == want[name4]
		_check(same, "%s is saved and loaded (%s, wanted %s)" % [name4, str(got), str(want[name4])])
	_check(int(UserPrefs.wheel_key) == KEY_V and UserPrefs.invert_y and is_equal_approx(UserPrefs.shake, 0.25) and is_equal_approx(UserPrefs.flash, 0.0),
		"the control and comfort options land in UserPrefs")

	# --- the plan of what would be applied; nothing is applied headless
	var plan: Dictionary = fx.call("display_plan")
	_check(int(plan["max_fps"]) == 120 and int(plan["vsync"]) == DisplayServer.VSYNC_DISABLED and is_equal_approx(float(plan["scale"]), 0.75)
		and int(plan["scale_mode"]) == Viewport.SCALING_3D_MODE_FSR and int(plan["aspect"]) == Window.CONTENT_SCALE_ASPECT_EXPAND,
		"display_plan: cap 120, V-Sync off, 75 %% with FSR, expand (%s)" % str(plan))
	fx.call("set_option", "frame_cap", 0, false)
	fx.call("set_option", "render_scale", 1.0, false)
	fx.call("set_option", "vsync", true, false)
	fx.call("set_option", "aspect_expand", false, false)
	plan = fx.call("display_plan")
	_check(int(plan["max_fps"]) == 0 and int(plan["vsync"]) == DisplayServer.VSYNC_ENABLED and int(plan["scale_mode"]) == Viewport.SCALING_3D_MODE_BILINEAR
		and int(plan["aspect"]) == Window.CONTENT_SCALE_ASPECT_KEEP, "display_plan: unlimited, V-Sync on, 100 %% bilinear, keep (%s)" % str(plan))
	_check(Engine.max_fps == fps0, "headless: the frame cap is not applied to the engine (max_fps %d, was %d)" % [Engine.max_fps, fps0])

	# --- unsafe values
	fx.call("set_option", "frame_cap", 77, false)
	fx.call("set_option", "render_scale", 0.1, false)
	fx.call("set_option", "mouse_sens", 99.0, false)
	fx.call("set_option", "wheel_key", 12345, false)
	fx.call("set_option", "shake", -3.0, false)
	fx.call("set_option", "flash", 7.0, false)
	fx.call("set_option", "no_such_option", 1, false)
	_check(int(fx.get("frame_cap")) == 60 and is_equal_approx(float(fx.get("render_scale")), 0.5) and is_equal_approx(UserPrefs.mouse_sens, UserPrefs.SENS_MAX)
		and UserPrefs.wheel_key == KEY_TAB and is_equal_approx(UserPrefs.shake, 0.0) and is_equal_approx(UserPrefs.flash, 1.0), "out-of-range values are made safe")
	_check(fx.call("get_option", "no_such_option") == null, "an unknown option reads null")

	# --- the lowest tier is cheaper on every axis
	var q0: Dictionary = fx.call("quality_plan", 0)
	var q1: Dictionary = fx.call("quality_plan", 1)
	var q2: Dictionary = fx.call("quality_plan", 2)
	for key: String in ["msaa", "sun_atlas", "sun_soft", "lamp_atlas", "lamp_soft", "aniso"]:
		_check(int(q0[key]) < int(q2[key]) and int(q0[key]) <= int(q1[key]) and int(q1[key]) <= int(q2[key]), "quality_plan: %s rises with the tier (%s, %s, %s)" % [key, str(q0[key]), str(q1[key]), str(q2[key])])
	_check(not bool(q0["debanding"]) and bool(q2["debanding"]) and float(q0["lod"]) > float(q2["lod"]), "quality_plan: tier 0 drops debanding and lowers mesh detail sooner")
	_check(int(q2["sun_atlas"]) == int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size"))
		and int(q2["sun_soft"]) == int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality"))
		and int(q2["lamp_soft"]) == int(ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/soft_shadow_filter_quality"))
		and int(q2["lamp_atlas"]) == int(ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/atlas_size")), "quality_plan: tier 2 is what project.godot sets")
	var caps: PackedStringArray = fx.call("quality_caption", 0, "vice")
	_check(caps.size() == 2 and caps[0] == "THẤP" and caps[1] != "", "the lowest tier has a caption")

	# --- a damaged file: loading does not fail and keeps what is in memory
	_write(path, "[video\nquality=\"@@ not a config")
	fx.call("set_option", "frame_cap", 144, false)
	fx.call("load_settings")
	_check(int(fx.get("frame_cap")) in (fx.get("FRAME_CAPS") as Array), "a damaged settings.cfg does not break loading (cap %d)" % int(fx.get("frame_cap")))

	# --- UserPrefs.look
	UserPrefs.reset()
	var d: Vector2 = UserPrefs.look(Vector2(10.0, 4.0), 0.002)
	_check(is_equal_approx(d.x, 0.02) and is_equal_approx(d.y, 0.008), "look: base sensitivity at 1.0 (%s)" % str(d))
	UserPrefs.mouse_sens = 2.0
	UserPrefs.invert_y = true
	d = UserPrefs.look(Vector2(10.0, 4.0), 0.002)
	_check(is_equal_approx(d.x, 0.04) and is_equal_approx(d.y, -0.016), "look: sensitivity 2.0 doubles, invert Y flips the pitch only (%s)" % str(d))
	_check(UserPrefs.wheel_key_label(KEY_TAB) == "Tab" and UserPrefs.wheel_key_valid(KEY_NONE) and not UserPrefs.wheel_key_valid(KEY_W) and not UserPrefs.wheel_key_valid(KEY_X),
		"wheel keys: Tab, none allowed; W and X (a mission key) refused")
	UserPrefs.reset()

	# --- the frame cap hint follows the screen (words only: the default cap stays 60)
	var h60: String = SettingsPanel.FRAME_CAP_HINT
	_check(SettingsPanel.frame_cap_hint(60.0, 60) == h60 and SettingsPanel.frame_cap_hint(59.94, 60) == h60 and SettingsPanel.frame_cap_hint(120.0, 60) == h60
		and SettingsPanel.frame_cap_hint(144.0, 144) == h60 and SettingsPanel.frame_cap_hint(-1.0, 60) == h60 and SettingsPanel.frame_cap_hint(144.0, 0) == h60,
		"frame cap hint: the default when the cap divides the screen evenly, is unlimited, or the screen is not known")
	var h144: String = SettingsPanel.frame_cap_hint(144.0, 60)
	_check(h144 == "Màn 144 Hz: 60 có thể hơi không đều. Thử 144, hoặc đặt màn hình về 120 Hz", "frame cap hint on 144 Hz at 60: %s" % h144)
	var h165: String = SettingsPanel.frame_cap_hint(165.0, 60)
	_check(h165.contains("165 Hz") and h165.contains("Không giới hạn") and h165.contains("120 Hz"), "frame cap hint on 165 Hz at 60: %s" % h165)
	var h_over: String = SettingsPanel.frame_cap_hint(60.0, 144)
	_check(h_over.contains("60 Hz") and h_over.contains("thử 60"), "frame cap hint: a cap above the screen says what the screen shows (%s)" % h_over)
	for t: String in [h144, h165, h_over]:
		_check(not t.contains("…") and not t.contains("!"), "frame cap hint: plain text (%s)" % t)
	print("  frame cap hint on this screen (%.0f Hz, cap %d): %s" % [SettingsPanel.screen_hz(), int(fx.get("frame_cap")), SettingsPanel.frame_cap_hint(SettingsPanel.screen_hz(), int(fx.get("frame_cap")))])

	# --- the Music duck never overwrites the slider
	var mb: int = AudioServer.get_bus_index("Music")
	fx.call("set_volume", "Music", 0.8)
	var base: float = AudioServer.get_bus_volume_db(mb)
	_check(is_equal_approx(base, linear_to_db(0.8)), "Music bus = the slider")
	fx.call("set_music_duck", "a", -10.0)
	_check(is_equal_approx(AudioServer.get_bus_volume_db(mb), base - 10.0), "a duck lowers the bus under the slider")
	fx.call("set_music_duck", "b", -4.0)
	_check(is_equal_approx(AudioServer.get_bus_volume_db(mb), base - 10.0) and is_equal_approx(float(fx.call("music_duck_db")), -10.0), "two ducks: the deepest wins")
	fx.call("set_volume", "Music", 0.5)   # the player moves the slider during the duck
	_check(is_equal_approx(AudioServer.get_bus_volume_db(mb), linear_to_db(0.5) - 10.0), "a slider move during a duck applies at once")
	fx.call("set_music_duck", "a", 0.0)
	_check(is_equal_approx(AudioServer.get_bus_volume_db(mb), linear_to_db(0.5) - 4.0), "releasing one duck leaves the other")
	fx.call("set_music_duck", "b", 0.0)
	_check(is_equal_approx(AudioServer.get_bus_volume_db(mb), linear_to_db(0.5)) and is_equal_approx(float(fx.call("get_volume", "Music")), 0.5), "after the duck the bus is the player's new volume, not the old one")
	fx.call("set_volume", "Music", 0.8)

	# restore
	fx.set("settings_path", real)
	Difficulty.set_easy(easy0)
	for name5: String in (fx.get("OPTIONS") as Dictionary).keys():
		fx.call("set_option", name5, (fx.get("OPTIONS") as Dictionary)[name5][2], false)
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS test_settings")
		quit(0)
	else:
		print("FAILED test_settings: %d" % fails.size())
		quit(1)
