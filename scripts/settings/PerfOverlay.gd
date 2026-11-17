# File: res://scripts/settings/PerfOverlay.gd
# Frame-time overlay and hitch log (Wave 7, stream system; review tech.md T4). One node on the GameFX canvas layer, in
# every scene.
#   [F3]        shows / hides the overlay (off by default): FPS and frame time (average), 1 % low and the worst frame of
#               the last RING frames, physics and process time, draw calls, the current scene, the hitch count, the frame
#               cap / V-Sync / render scale in use, and a bar graph of the last frames (green under 16.7 ms, yellow under
#               33 ms, red above).
#   hitch log   a frame that is too long goes to user://logs/hitches.log with the time, the scene and how long it has
#               been up, what was loading, how many nodes were added that frame and the physics time. After an evening of
#               play the file names the real stutter sources. "Too long" follows the frame cap: 1.5 frame times of the
#               cap and never under HITCH_MS (33 ms at 60, 120, 144 and unlimited; 50 ms at the 30 cap, where every
#               normal frame is 33.3 ms). At most MAX_LINES_PER_S lines a second (the next line says how many were left
#               out), the file stays open and is flushed twice a second, and it moves to hitches.1.log at LOG_MAX_BYTES.
#   PerfOverlay.mark("free roam: build world")
#               one line where heavy work starts: hitches of the next MARK_S seconds carry that text as "what was
#               loading". Without a mark the log says "scene load" for the first seconds of a scene, or "built N nodes".
# Cost when the overlay is hidden: one clock read, the current scene's id, one counter read, one compare and one array
# write per frame; no allocation, no tree search. The label and the graph only update while shown. Headless and under --script (tests, the screenshot tool) the
# node does not process at all unless a test turns it on.
class_name PerfOverlay
extends Control

const HITCH_MS: float = 33.0
## A frame this long is a blocking load (a scene change, the world build), not rendering: it goes to the hitch log but not
## into the overlay's numbers, where one 5 s frame would hold the 1 % low at 0 FPS for the next ten seconds.
const LOAD_MS: float = 1000.0
const RING: int = 600
const GRAPH_N: int = 150
const MARK_S: float = 3.0
const SCENE_LOAD_S: float = 5.0
const REFRESH_S: float = 0.25
const LOG_PATH: String = "user://logs/hitches.log"
const LOG_MAX_BYTES: int = 1024 * 1024
const MAX_LINES_PER_S: int = 4
const FLUSH_S: float = 0.5
const TOGGLE_KEY: Key = KEY_F3

static var _mark: String = ""
static var _mark_us: int = 0

var shown: bool = false
## Hitches go to log_path. Off headless and under --script (set by setup()).
var logging: bool = true
var log_path: String = LOG_PATH:
	set(v):
		if v != log_path:
			close_log()
			_header_done = false
		log_path = v
## A frame longer than this (ms) is a hitch: hitch_threshold() of the frame cap in use.
var hitch_ms: float = HITCH_MS
var log_max_bytes: int = LOG_MAX_BYTES
## Hitches seen since the start (also while the log is off).
var hitches: int = 0
var lines_written: int = 0
var refreshes: int = 0
var _ring: PackedFloat32Array = PackedFloat32Array()
var _count: int = 0
var _head: int = 0
var _last_us: int = 0
var _refresh_t: float = 0.0
var _scene_id: int = 0
var _scene_name: String = ""
var _scene_us: int = 0
var _nodes: float = 0.0
var _added: int = 0
var _focus_us: int = 0
var _focused: bool = true
var _header_done: bool = false
var _log: FileAccess = null
var _log_bytes: int = 0
var _dirty: bool = false
var _flush_t: float = 0.0
var _win_us: int = 0
var _win_n: int = 0
var _skipped: int = 0
var _fx: Node = null
var _panel: PanelContainer = null
var _label: Label = null
var _graph: Control = null
var _sorted: PackedFloat32Array = PackedFloat32Array()


## The hitch threshold (ms) for a frame cap: 1.5 frame times of the cap, at least HITCH_MS; no cap = HITCH_MS.
static func hitch_threshold(cap: int) -> float:
	return maxf(HITCH_MS, 1500.0 / float(cap)) if cap > 0 else HITCH_MS


## Heavy work starts here: the next hitches are attributed to `text`.
static func mark(text: String) -> void:
	_mark = text
	_mark_us = Time.get_ticks_usec()


func _init() -> void:
	name = "PerfOverlay"
	_ring.resize(RING)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var headless: bool = DisplayServer.get_name() == "headless"
	logging = not headless and not SaveFile.scripted()
	set_process(not headless)   # headless: nothing to measure, nothing to show
	var fx: Node = _game_fx()
	if fx != null and fx.has_signal("option_changed"):
		fx.connect("option_changed", _on_option_changed)
	refresh_threshold()
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.position = Vector2(12.0, 12.0)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.02, 0.07, 0.78)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(8.0)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.visible = false
	add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE   # a click on the overlay goes to whatever is under it
	_panel.add_child(vb)
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 13)
	_label.add_theme_color_override("font_color", Color("#E8F6FF"))
	_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_label.add_theme_constant_override("outline_size", 4)
	vb.add_child(_label)
	_graph = Graph.new()
	_graph.set("overlay", self)
	_graph.custom_minimum_size = Vector2(GRAPH_N * 2.0, 44.0)
	_graph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_graph)


## The GameFX autoload, looked up once.
func _game_fx() -> Node:
	if _fx == null and is_inside_tree():
		_fx = get_node_or_null("/root/GameFX")
	return _fx


func _on_option_changed(option: String) -> void:
	if option == "frame_cap":
		refresh_threshold()


## hitch_ms from the frame cap in use (GameFX.frame_cap; call it after loading settings by hand).
func refresh_threshold() -> void:
	var fx: Node = _game_fx()
	hitch_ms = hitch_threshold(int(fx.get("frame_cap")) if fx != null and fx.get("frame_cap") != null else 0)


func _exit_tree() -> void:
	close_log()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		close_log()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
		flush_log()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true
		_focus_us = Time.get_ticks_usec()


func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo and k.physical_keycode == TOGGLE_KEY:
		set_shown(not shown)
		get_viewport().set_input_as_handled()


func set_shown(on: bool) -> void:
	shown = on
	if _panel:
		_panel.visible = on
	if on:
		if not is_processing():
			set_process(true)   # asked for explicitly (a headless test)
		_refresh_t = REFRESH_S
		_refresh()


func _process(delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	_scene()   # notices a scene change on the frame it happens (the log's "scene load" window starts there)
	var nodes_now: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	_added = int(nodes_now - _nodes)   # nodes built during the frame that just ended
	_nodes = nodes_now
	if _last_us != 0:
		feed(float(now - _last_us) * 0.001, now)
		if _dirty:
			_flush_t += float(now - _last_us) * 1e-6
			if _flush_t >= FLUSH_S:
				_flush_t = 0.0
				flush_log()
	_last_us = now
	if shown:
		_refresh_t += delta if Engine.time_scale <= 0.0 else delta / Engine.time_scale
		if _refresh_t >= REFRESH_S:
			_refresh_t = 0.0
			_refresh()
		_graph.queue_redraw()


## One frame of `ms` milliseconds (tests call it directly).
func feed(ms: float, now_us: int = -1) -> void:
	if ms < LOAD_MS:
		_ring[_head] = ms
		_head = (_head + 1) % RING
		if _count < RING:
			_count += 1
	if ms > hitch_ms:
		_hitch(ms, now_us if now_us >= 0 else Time.get_ticks_usec())


## {"avg_ms", "fps", "low1_fps", "worst_ms", "frames"} over the ring. The 1 % low is the FPS of the slowest 1 % of the
## frames (at least one frame): the number that shows hitches, which the average hides.
func stats() -> Dictionary:
	if _count == 0:
		return {"avg_ms": 0.0, "fps": 0.0, "low1_fps": 0.0, "worst_ms": 0.0, "frames": 0}
	_sorted = _ring.slice(0, _count)
	_sorted.sort()
	var sum: float = 0.0
	for v: float in _sorted:
		sum += v
	var avg: float = sum / float(_count)
	var n1: int = maxi(1, int(ceil(float(_count) * 0.01)))
	var slow: float = 0.0
	for i: int in n1:
		slow += _sorted[_count - 1 - i]
	slow /= float(n1)
	return {"avg_ms": avg, "fps": 1000.0 / maxf(avg, 0.001), "low1_fps": 1000.0 / maxf(slow, 0.001), "worst_ms": _sorted[_count - 1], "frames": _count}


## The ring's frame i back from the newest (0 = newest), for the graph.
func frame_ms(back: int) -> float:
	if back >= _count:
		return 0.0
	return _ring[(_head - 1 - back + RING * 2) % RING]


func _scene() -> String:
	var tree: SceneTree = get_tree() if is_inside_tree() else null
	var cs: Node = tree.current_scene if tree else null
	var id: int = cs.get_instance_id() if cs else 0
	if id != _scene_id:
		_scene_id = id
		_scene_name = String(cs.name) if cs else "(none)"
		_scene_us = Time.get_ticks_usec()
	return _scene_name


func _refresh() -> void:
	refreshes += 1
	var s: Dictionary = stats()
	var fx: Node = _game_fx()
	var cap: int = int(fx.get("frame_cap")) if fx else 0
	var lines: PackedStringArray = PackedStringArray([
		"FPS %d   khung hình %.1f ms (trung bình)" % [int(round(float(s["fps"]))), float(s["avg_ms"])],
		"1%% thấp %d FPS   tệ nhất %.1f ms" % [int(round(float(s["low1_fps"]))), float(s["worst_ms"])],
		"vật lý %.1f ms   xử lý %.1f ms   lệnh vẽ %d" % [Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))],
		"cảnh %s   giật %d lần (trên %d ms)" % [_scene(), hitches, int(hitch_ms)],
		"giới hạn %s   V-Sync %s   3D %d%%   màn hình %s" % [("không" if cap == 0 else str(cap)), ("bật" if fx == null or bool(fx.get("vsync")) else "tắt"),
			int(round((float(fx.get("render_scale")) if fx else 1.0) * 100.0)), _screen_hz()],
		"[F3] ẩn bảng đo",
	])
	_label.text = "\n".join(lines)


## "144 Hz": the refresh rate of the screen the window is on ("?" when the system does not say). Bodies move on the
## 60 Hz physics tick, so the picture is only even when the refresh rate is a multiple of the frame rate shown.
func _screen_hz() -> String:
	if DisplayServer.get_name() == "headless":
		return "?"
	var hz: float = DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())
	return "%d Hz" % int(round(hz)) if hz > 0.0 else "?"


## What the log says was loading for a hitch at now_us.
func loading_at(now_us: int, nodes_added: int) -> String:
	if _mark != "" and float(now_us - _mark_us) * 1e-6 <= MARK_S:
		return _mark
	if float(now_us - _scene_us) * 1e-6 <= SCENE_LOAD_S:
		return "scene load"
	if nodes_added >= 100:
		return "built %d nodes" % nodes_added
	return "-"


func _hitch(ms: float, now_us: int) -> void:
	hitches += 1
	if not logging:
		return
	if not _focused or float(now_us - _focus_us) * 1e-6 < 1.0:
		return   # Alt+Tab and coming back: not the game's stutter
	# at most MAX_LINES_PER_S lines a second: a slow stretch (20 FPS on battery) must not turn into file work every frame
	if now_us - _win_us >= 1000000 or now_us < _win_us:
		_win_us = now_us
		_win_n = 0
	if _win_n >= MAX_LINES_PER_S:
		_skipped += 1
		return
	_win_n += 1
	var scene: String = _scene()
	var added: int = _added
	var line: String = "%s | %6.1f ms | scene %s (+%.1f s) | loading: %s | nodes %+d | physics %.1f ms%s%s" % [
		Time.get_datetime_string_from_system(false, true), ms, scene, float(now_us - _scene_us) * 1e-6, loading_at(now_us, added), added,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, " | paused" if get_tree().paused else "",
		(" | +%d more not logged" % _skipped) if _skipped > 0 else ""]
	_skipped = 0
	_append(line)


## The log file, opened once and kept open (no open and close per line); null when it cannot be written.
func _open_log() -> FileAccess:
	if _log != null:
		return _log
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(log_path.get_base_dir()))
	_log = FileAccess.open(log_path, FileAccess.READ_WRITE) if FileAccess.file_exists(log_path) else FileAccess.open(log_path, FileAccess.WRITE)
	if _log == null:
		logging = false   # the folder cannot be written: stop trying
		return null
	_log.seek_end()
	_log_bytes = _log.get_length()
	return _log


## Flushes and closes the log (leaving the tree, the window closing, the path changing).
func close_log() -> void:
	if _log != null:
		_log.close()
		_log = null
	_dirty = false


## What was logged since the last flush reaches the disk (twice a second from _process, not once per line).
func flush_log() -> void:
	if _log != null and _dirty:
		_log.flush()
	_dirty = false


func _append(line: String) -> void:
	if _open_log() == null:
		return
	if _log_bytes > log_max_bytes:
		# full: the file becomes hitches.1.log (the one before it is dropped) and a new one starts
		close_log()
		var old: String = log_path.get_basename() + ".1." + log_path.get_extension()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(old))
		DirAccess.rename_absolute(ProjectSettings.globalize_path(log_path), ProjectSettings.globalize_path(old))
		_header_done = false
		if _open_log() == null:
			return
	if not _header_done:
		_header_done = true
		var fx: Node = _game_fx()
		var win: Vector2i = DisplayServer.window_get_size() if DisplayServer.get_name() != "headless" else Vector2i.ZERO
		_store("=== session %s | %s | window %dx%d | cap %s, vsync %s, quality %s, 3D scale %s | frames over %d ms ===" % [
			Time.get_datetime_string_from_system(false, true), RenderingServer.get_video_adapter_name(), win.x, win.y,
			str(fx.get("frame_cap")) if fx else "?", str(fx.get("vsync")) if fx else "?", str(fx.get("visual_quality")) if fx else "?",
			str(fx.get("render_scale")) if fx else "?", int(hitch_ms)])
	_store(line)
	lines_written += 1


func _store(line: String) -> void:
	_log.store_line(line)
	_log_bytes += line.to_utf8_buffer().size() + 1
	_dirty = true


## The bar graph: one 2 px bar per frame, the newest at the right; the line is 16.7 ms, the top is 50 ms.
class Graph extends Control:
	var overlay: PerfOverlay = null

	func _draw() -> void:
		if overlay == null:
			return
		var h: float = size.y
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.0, 0.0, 0.35))
		for i: int in PerfOverlay.GRAPH_N:
			var ms: float = overlay.frame_ms(i)
			if ms <= 0.0:
				continue
			var bar: float = clampf(ms / 50.0, 0.02, 1.0) * h
			var col: Color = Color("#7CFFB2") if ms <= 17.5 else (Color("#FFD166") if ms <= PerfOverlay.HITCH_MS else Color("#FF5F7E"))
			draw_rect(Rect2(size.x - 2.0 * float(i + 1), h - bar, 2.0, bar), col)
		var y: float = h - (16.7 / 50.0) * h
		draw_line(Vector2(0.0, y), Vector2(size.x, y), Color(1.0, 1.0, 1.0, 0.35), 1.0)
