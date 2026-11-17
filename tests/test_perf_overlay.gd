# File: res://tests/test_perf_overlay.gd
# Headless test of the F3 frame-time overlay and the hitch log (plan 2026-11-17-w7-system.md, task 8):
#   - GameFX owns one PerfOverlay; it is hidden, and headless it does not even process (cheap when off);
#   - stats(): the average, the FPS, the 1 % low (the FPS of the slowest 1 % of frames) and the worst frame; the ring
#     keeps the last RING frames;
#   - [F3] shows and hides it; the text carries FPS, the frame time, the 1 % low, the physics time and the scene; the
#     label only refreshes while shown;
#   - a frame over 33 ms is counted and, with logging on, written to the log with the time, the scene and what was
#     loading: a PerfOverlay.mark() text while it is fresh, "scene load" in the first seconds of a scene, else "-";
#     nothing is written while the window has no focus; the log rotates past its size limit;
#   - StageManager marks its scene changes.
# The log is a temp file outside user://.
# Run:  bash tools/gdtest.sh tests/test_perf_overlay.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")

var fails: Array[String] = []


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_perf_overlay")
	call_deferred("_run")


func _lines(path: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if FileAccess.file_exists(path):
		for l: String in FileAccess.get_file_as_string(path).split("\n"):
			if l.strip_edges() != "":
				out.append(l)
	return out


func _f3() -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_F3
	ev.keycode = KEY_F3
	ev.pressed = true
	return ev


func _run() -> void:
	var fx: Node = root.get_node_or_null("GameFX")
	var o: PerfOverlay = fx.get("perf") as PerfOverlay if fx else null
	if not _check(o != null and o.is_inside_tree(), "GameFX owns the PerfOverlay"):
		quit(1)
		return
	_check(not o.shown and not (o.get_node("Panel") as Control).visible, "hidden by default")
	_check(not o.is_processing() and not o.logging, "headless: it does not process and does not log (cheap when off)")
	_check(o.mouse_filter == Control.MOUSE_FILTER_IGNORE, "it never takes the mouse")

	# --- stats
	_check(int(o.stats()["frames"]) == 0, "no frames yet")
	for i: int in 99:
		o.feed(10.0)
	o.feed(100.0)
	var s: Dictionary = o.stats()
	_check(int(s["frames"]) == 100 and is_equal_approx(float(s["avg_ms"]), 10.9) and is_equal_approx(float(s["worst_ms"]), 100.0), "average 10.9 ms, worst 100 ms (%s)" % str(s))
	_check(absf(float(s["fps"]) - 1000.0 / 10.9) < 0.01 and is_equal_approx(float(s["low1_fps"]), 10.0), "FPS %.1f, 1 %% low 10 FPS: the hitch the average hides (%s)" % [1000.0 / 10.9, str(s["low1_fps"])])
	_check(o.hitches == 1 and o.lines_written == 0, "a frame over 33 ms is counted; nothing written with logging off")
	_check(is_equal_approx(o.frame_ms(0), 100.0) and is_equal_approx(o.frame_ms(1), 10.0), "the graph reads the newest frame first")
	for i2: int in PerfOverlay.RING + 50:
		o.feed(5.0)
	s = o.stats()
	_check(int(s["frames"]) == PerfOverlay.RING and is_equal_approx(float(s["worst_ms"]), 5.0) and is_equal_approx(float(s["low1_fps"]), 200.0), "the ring keeps the last %d frames (the old hitch is gone)" % PerfOverlay.RING)

	var h0: int = o.hitches
	o.feed(4200.0)   # a blocking load
	s = o.stats()
	_check(o.hitches == h0 + 1 and is_equal_approx(float(s["worst_ms"]), 5.0) and int(s["frames"]) == PerfOverlay.RING, "a load frame (over 1 s) counts as a hitch but stays out of the overlay's numbers")

	# --- F3
	var before: int = o.refreshes
	o.feed(10.0)
	_check(o.refreshes == before, "hidden: the label is not refreshed")
	o._unhandled_key_input(_f3())
	var text: String = (o.get("_label") as Label).text
	_check(o.shown and (o.get_node("Panel") as Control).visible and o.refreshes == before + 1, "[F3] shows the overlay")
	for word: String in ["FPS", "khung hình", "1% thấp", "vật lý", "cảnh", "giật", "giới hạn", "[F3]"]:
		_check(text.contains(word), "the overlay text has '%s': %s" % [word, text.replace("\n", " | ")])
	_check(not text.contains("…"), "no ellipsis character")
	o._unhandled_key_input(_f3())
	_check(not o.shown and not (o.get_node("Panel") as Control).visible, "[F3] hides it again")
	o.set_process(false)

	# --- the hitch log
	var log: String = TmpUser.file("hitches.log")
	o.log_path = log
	o.logging = true
	var scene := Node3D.new()
	scene.name = "FakeRoam"
	root.add_child(scene)
	current_scene = scene
	var now: int = Time.get_ticks_usec()
	o.feed(20.0, now)
	_check(_lines(log).is_empty(), "a 20 ms frame is not a hitch")
	o.feed(84.3, now)
	var lines: PackedStringArray = _lines(log)
	_check(lines.size() == 2 and lines[0].begins_with("=== session") and lines[0].contains("frames over 33 ms"), "the first hitch writes a session header (%d lines)" % lines.size())
	_check(lines.size() == 2 and lines[1].contains("84.3 ms") and lines[1].contains("scene FakeRoam") and lines[1].contains("loading: scene load"),
		"the hitch line has the frame time, the scene, and 'scene load' right after a scene change: %s" % (lines[1] if lines.size() > 1 else ""))
	PerfOverlay.mark("free roam: build world")
	o.feed(120.0, Time.get_ticks_usec())
	lines = _lines(log)
	_check(lines.size() == 3 and lines[2].contains("loading: free roam: build world") and lines[2].contains("120.0 ms"), "a marked hitch names what was loading: %s" % (lines[2] if lines.size() > 2 else ""))
	var later: int = Time.get_ticks_usec() + int((PerfOverlay.SCENE_LOAD_S + PerfOverlay.MARK_S + 1.0) * 1e6)
	_check(o.loading_at(later, 0) == "-" and o.loading_at(later, 640) == "built 640 nodes", "an old mark expires: '-' or the nodes built that frame")
	o.feed(50.0, later)
	lines = _lines(log)
	_check(lines.size() == 4 and lines[3].contains("loading: -"), "a later hitch with nothing loading: %s" % (lines[3] if lines.size() > 3 else ""))
	# no focus: not the game's stutter
	o.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	o.feed(500.0, later)
	_check(_lines(log).size() == 4, "nothing is logged while the window has no focus")
	o.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	o.feed(500.0, Time.get_ticks_usec())
	_check(_lines(log).size() == 4, "nor in the first second after it comes back")
	o.feed(60.0, Time.get_ticks_usec() + 2000000)
	_check(_lines(log).size() == 5, "then hitches are logged again")
	# rotation
	o.log_max_bytes = 200
	o.feed(70.0, Time.get_ticks_usec() + 3000000)
	var old: String = log.get_basename() + ".1.log"
	_check(FileAccess.file_exists(old) and _lines(old).size() == 5 and _lines(log).size() == 1, "past the size limit the log moves to hitches.1.log and starts again")

	# --- StageManager marks its scene changes
	var sm_src: String = FileAccess.get_file_as_string("res://scripts/StageManager.gd")
	_check(sm_src.count("PerfOverlay.mark(") >= 4, "StageManager marks its scene changes for the hitch log")

	o.logging = false
	o.log_path = PerfOverlay.LOG_PATH
	o.log_max_bytes = PerfOverlay.LOG_MAX_BYTES
	scene.queue_free()
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS test_perf_overlay")
		quit(0)
	else:
		print("FAILED test_perf_overlay: %d" % fails.size())
		quit(1)
