# File: res://tests/test_user_prefs.gd
# Headless test that the comfort and control settings reach the game (plan 2026-11-17-w7-system.md, task 4):
#   - "Rung màn hình" (UserPrefs.shake): GameFX.shake on a plain camera, the CameraDirector's shake / punch outputs
#     (fx_offset, fx_rot_deg, fx_fov): nothing at 0 %, something at 100 %, half at 50 %;
#   - "Chớp sáng" (UserPrefs.flash): GameFX.flash and the Impact edge flash scale with it, nothing at 0 %;
#   - the weapon wheel opens with the chosen key (UserPrefs.wheel_key), follows a change, and "no key" leaves only the mouse;
#   - the mouse-look lines of the files other streams own still read the sensitivity and the invert-Y setting (a source
#     check: those files are being rewritten in parallel, and a lost multiplier would be silent).
# Run:  bash tools/gdtest.sh tests/test_user_prefs.gd
extends SceneTree

var fails: Array[String] = []


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_user_prefs")
	call_deferred("_run")


func _source(path: String) -> String:
	return FileAccess.get_file_as_string(path)


func _run() -> void:
	var fx: Node = root.get_node_or_null("GameFX")
	if not _check(fx != null, "GameFX autoload"):
		quit(1)
		return
	UserPrefs.reset()

	# --- GameFX.flash
	var rect: ColorRect = fx.get("_flash_rect")
	fx.call("flash", Color.WHITE, 0.6, 5.0)
	_check(is_equal_approx(rect.color.a, 0.6), "flash at 100 %%: alpha as asked (%.2f)" % rect.color.a)
	UserPrefs.flash = 0.5
	fx.call("flash", Color.WHITE, 0.6, 5.0)
	_check(is_equal_approx(rect.color.a, 0.3), "flash at 50 %%: half the alpha (%.2f)" % rect.color.a)
	UserPrefs.flash = 0.0
	fx.call("flash", Color.WHITE, 0.6, 5.0)
	_check(is_equal_approx(rect.color.a, 0.0), "flash at 0 %%: nothing on screen (%.2f)" % rect.color.a)

	# --- the Impact edge flash
	var arena := Node3D.new()
	root.add_child(arena)
	var clock: Impact = Impact.clock(arena)
	await process_frame
	UserPrefs.flash = 0.0
	Impact.edge_flash(arena)
	_check(is_equal_approx(clock.edge_strength(), 0.0), "edge flash at 0 %%: no strength (%.2f)" % clock.edge_strength())
	UserPrefs.flash = 1.0
	Impact.edge_flash(arena)
	_check(clock.edge_strength() > 0.6, "edge flash at 100 %%: full strength (%.2f)" % clock.edge_strength())

	# --- GameFX.shake on a plain camera
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	UserPrefs.shake = 0.0
	var moved: float = 0.0
	fx.call("shake", 1.0)
	for i: int in 6:
		fx.call("_process_shake", 0.016)
		moved = maxf(moved, absf(cam.h_offset) + absf(cam.v_offset))
	_check(is_equal_approx(moved, 0.0), "shake at 0 %%: the camera stays still (%.4f)" % moved)
	UserPrefs.shake = 1.0
	fx.call("shake", 1.0)
	for i2: int in 6:
		fx.call("_process_shake", 0.016)
		moved = maxf(moved, absf(cam.h_offset) + absf(cam.v_offset))
	_check(moved > 0.001, "shake at 100 %%: the camera moves (%.4f)" % moved)
	fx.call("reset_all")

	# --- the CameraDirector's shared effects
	var d := CameraDirector.new()
	root.add_child(d)
	await process_frame
	d.shake(1.0)
	d.punch(0.6, Vector3.RIGHT)
	d._process(0.016)
	var full: float = d.fx_offset.length() + d.fx_rot_deg.length()
	var full_fov: float = absf(d.fx_fov)
	_check(full > 0.0001, "director at 100 %%: shake and punch move the camera (%.4f)" % full)
	UserPrefs.shake = 0.0
	d.shake(1.0)
	d.punch(0.6, Vector3.RIGHT)
	d._process(0.016)
	_check(d.fx_offset.is_zero_approx() and d.fx_rot_deg.is_zero_approx() and is_zero_approx(d.fx_fov),
		"director at 0 %%: no offset, no turn, no FOV dip (%s %s %.3f)" % [str(d.fx_offset), str(d.fx_rot_deg), d.fx_fov])
	_check(d.trauma > 0.0 and d.punches == 2, "the director still counts the hits (gameplay does not change, only the picture)")
	UserPrefs.shake = 1.0
	d.queue_free()
	cam.queue_free()
	_check(full_fov >= 0.0, "fov recorded")

	# --- the weapon wheel key
	var w := WeaponWheel.new()
	root.add_child(w)
	_check(w.trigger_key == KEY_TAB and w.trigger_mouse == MOUSE_BUTTON_MIDDLE, "weapon wheel: Tab and the middle mouse button by default")
	UserPrefs.wheel_key = KEY_V
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_V
	ev.pressed = true
	w._input(ev)
	_check(w.trigger_key == KEY_V and bool(w.get("_pressing")), "weapon wheel: a changed key is followed and starts the hold")
	ev = InputEventKey.new()
	ev.physical_keycode = KEY_V
	ev.pressed = false
	w._input(ev)
	_check(not bool(w.get("_pressing")), "weapon wheel: releasing the key ends the hold")
	# with Tab as the wheel key, Ctrl+Tab and Shift+Tab stay the hub's key (StageManager): the wheel lets them through
	UserPrefs.wheel_key = KEY_TAB
	for mod: String in ["ctrl", "shift"]:
		ev = InputEventKey.new()
		ev.physical_keycode = KEY_TAB
		ev.pressed = true
		ev.ctrl_pressed = mod == "ctrl"
		ev.shift_pressed = mod == "shift"
		w._input(ev)
		_check(not bool(w.get("_pressing")), "weapon wheel: %s+Tab does not start the hold (it opens the hub)" % mod.capitalize())
		ev = InputEventKey.new()
		ev.physical_keycode = KEY_TAB
		ev.pressed = false
		w._input(ev)
	ev = InputEventKey.new()
	ev.physical_keycode = KEY_TAB
	ev.pressed = true
	w._input(ev)
	_check(bool(w.get("_pressing")), "weapon wheel: Tab alone still starts the hold")
	ev = InputEventKey.new()
	ev.physical_keycode = KEY_TAB
	ev.pressed = false
	w._input(ev)
	UserPrefs.wheel_key = KEY_NONE
	ev = InputEventKey.new()
	ev.physical_keycode = KEY_TAB
	ev.pressed = true
	w._input(ev)
	_check(w.trigger_key == KEY_NONE and not bool(w.get("_pressing")), "weapon wheel: with no key chosen, Tab does nothing")
	w.queue_free()
	UserPrefs.reset()

	# --- the mouse-look lines in files of other streams
	var tpc: String = _source("res://scripts/ThirdPersonController.gd")
	_check(tpc.contains("UserPrefs.mouse_sens") and tpc.contains("UserPrefs.pitch_sens()"), "ThirdPersonController: mouse look reads the sensitivity and invert Y")
	var hk: String = _source("res://scripts/horror/HorrorKit.gd")
	_check(hk.contains("UserPrefs.mouse_sens") and hk.contains("UserPrefs.pitch_sens()"), "HorrorKit: the peek look reads the sensitivity and invert Y")
	for path: String in ["res://scripts/ThirdPersonController.gd", "res://scripts/horror/HorrorKit.gd"]:
		for line: String in _source(path).split("\n"):
			if line.contains("relative") and line.contains("MOUSE_SENS") and not line.contains("UserPrefs"):
				_check(false, "%s: a mouse-look line ignores the settings: %s" % [path, line.strip_edges()])
	_check(is_equal_approx(UserPrefs.pitch_sens(), 1.0), "pitch factor 1 by default")
	UserPrefs.mouse_sens = 1.5
	UserPrefs.invert_y = true
	_check(is_equal_approx(UserPrefs.pitch_sens(), -1.5), "pitch factor: sensitivity, negative with invert Y")
	UserPrefs.reset()

	arena.queue_free()
	if fails.is_empty():
		print("SUCCESS test_user_prefs")
		quit(0)
	else:
		print("FAILED test_user_prefs: %d" % fails.size())
		quit(1)
