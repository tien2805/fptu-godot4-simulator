# File: res://tools/shots/shoot.gd
# In-game screenshot tool. Needs a real window (the headless renderer draws nothing):
#   bash tools/shots/run.sh [group|id ...]        (the launcher: sandboxed user folder, log files, a time limit)
#   godot --path . --resolution 1600x900 --script tools/shots/shoot.gd     (direct; see README.md for the env variables)
# It loads the real game scenes, stages every shot of tools/shots/shot_table.gd (ShotTable.SHOTS), lets the picture
# settle, and saves a PNG at the window size plus one line per image in <out>/shots.jsonl.
#
# Safety (binding):
#   - it refuses to run unless user:// points at a throwaway folder: the launcher sets APPDATA to a sandbox, so the
#     owner's settings.cfg, progress.cfg, story saves and local music can be neither read nor written;
#   - on top of that the save paths of GameFX / StoryDirector / StoryChapters are per-process temp files, as in the tests;
#   - the quality tier and the art style are set in memory only (GameFX.save_settings is never called by this tool);
#   - audio is muted.
# Env:
#   SHOTS=id1,id2      only these shot ids          SHOTS_GROUP=world,ui   only these groups
#   SHOTS_OUT=<dir>    output folder (default user://shots inside the sandbox)
#   SHOTS_QUALITY=0..2 GameFX.visual_quality for shots that do not set "quality" (default 2 = highest)
#   SHOTS_STYLE=vice|classic   art style for shots that do not set "style" (default vice)
#   SHOTS_MAX_S=<s>    hard time limit of the run (default 420): the run stops there, the launcher starts the next one
#   SHOTS_RESUME=1     skip shots whose image exists already (the launcher sets it; SHOTS_REDO=1 retakes them)
#   SHOTS_SKIP=id,...  shots to leave out (the launcher: shots that crashed or hung an earlier run)
#   SHOTS_LIST=1       print the table and quit
extends SceneTree

const Table: Script = preload("res://tools/shots/shot_table.gd")
const OpsScript: Script = preload("res://tools/shots/shot_ops.gd")
const SANDBOX_MARK: String = "shots_sandbox"
const SETTLE_FIRST: int = 150      # first shot after a scene load: shaders compile, shadows and sky settle
const SETTLE: int = 80
const DT: float = 1.0 / 60.0

var sd: Node
var sm: Node
var fx: Node
var out_dir: String = ""
var shots: Array = []
var scene: Node = null            # the loaded game scene of the current session
var session_key: String = ""
var free_cam: Camera3D
var holder: Node3D
var ops: RefCounted
var places: Dictionary = {}
var t_start: int = 0
var max_s: float = 420.0
var started: bool = false
var done: bool = false
var session_shots: int = 0
var saved: int = 0
var failed: Array[String] = []
var cur_id: String = ""
var hud_off: bool = false
var settling: bool = false
var def_quality: int = 2
var def_style: String = "vice"


func _initialize() -> void:
	var user_dir: String = OS.get_user_data_dir().replace("\\", "/")
	if not user_dir.contains(SANDBOX_MARK):
		push_error("shots: user:// is not sandboxed (%s). Run through tools/shots/run.sh (it sets APPDATA)." % user_dir)
		print("SHOTS ABORT: user:// is the real user folder; nothing was loaded or written")
		quit(3)
		done = true
		return
	if DisplayServer.get_name() == "headless":
		print("SHOTS ABORT: needs a window (no --headless)")
		quit(3)
		done = true
		return
	Engine.max_fps = 60
	sd = root.get_node_or_null("StoryDirector")
	sm = root.get_node_or_null("StageManager")
	fx = root.get_node_or_null("GameFX")
	var pid: int = OS.get_process_id()
	# per-process temp files, as the tests do (the autoloads' _ready has not run yet: GameFX loads nothing -> defaults)
	fx.set("settings_path", "user://shots_settings_%d.cfg" % pid)
	sd.set("save_path", "user://shots_story_%d.cfg" % pid)
	sd.set("nav_enabled", false)
	StoryChapters.unlocks_path = "user://shots_unlocks_%d.cfg" % pid
	StoryChapters.chapters_path = "user://shots_chapters_%d.cfg" % pid
	StoryChapters.backup_path = "user://shots_backup_%d.cfg" % pid
	var env_out: String = OS.get_environment("SHOTS_OUT")
	out_dir = env_out.replace("\\", "/") if env_out != "" else ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	if OS.get_environment("SHOTS_QUALITY") != "":
		def_quality = clampi(int(OS.get_environment("SHOTS_QUALITY")), 0, 2)
	if OS.get_environment("SHOTS_STYLE") != "":
		def_style = OS.get_environment("SHOTS_STYLE")
	if OS.get_environment("SHOTS_MAX_S") != "":
		max_s = float(OS.get_environment("SHOTS_MAX_S"))
	# SHOTS_ASPECT=expand: the "expand" stretch aspect for this run only (a 16:10 window then shows 1280x800 design
	# pixels instead of the 16:9 picture with bars): to check HUD layouts on a 1920x1200 panel
	if OS.get_environment("SHOTS_ASPECT") == "expand":
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	shots = _select()
	if OS.get_environment("SHOTS_LIST") == "1":
		for s: Dictionary in Table.SHOTS:
			print("%s\t%s\t%s\t%s" % [s["group"], s["id"], _session_of(s), s.get("desc", "")])
		quit(0)
		done = true
		return
	t_start = Time.get_ticks_msec()
	print("SHOTS: %d shot(s) -> %s (user:// = %s)" % [shots.size(), out_dir, user_dir])


func _select() -> Array:
	var ids: PackedStringArray = OS.get_environment("SHOTS").replace(" ", "").split(",", false)
	var groups: PackedStringArray = OS.get_environment("SHOTS_GROUP").replace(" ", "").split(",", false)
	var skip: PackedStringArray = OS.get_environment("SHOTS_SKIP").replace(" ", "").split(",", false)
	var redo: bool = OS.get_environment("SHOTS_REDO") == "1"
	var out: Array = []
	var counts: Dictionary = {}
	for row: Dictionary in Table.SHOTS:
		var s: Dictionary = row.duplicate(true)
		counts[s["group"]] = int(counts.get(s["group"], 0)) + 1
		s["n"] = int(counts[s["group"]])      # the image number: the shot's position in its group of the table
		if String(s["id"]) in skip:
			continue
		if ids.is_empty() and groups.is_empty() and String(s["group"]) == "scout":
			continue                          # scouting views only when asked for
		# a launcher re-run after a crash: images that already exist are not taken again (SHOTS_REDO=1 retakes)
		if not redo and OS.get_environment("SHOTS_RESUME") == "1" and FileAccess.file_exists(out_dir.path_join(_file_of(s))):
			continue
		if not ids.is_empty() and not (String(s["id"]) in ids):
			continue
		if not groups.is_empty() and not (String(s["group"]) in groups):
			continue
		out.append(s)
	return out


func _process(_d: float) -> bool:
	if done:
		return true
	if not started:
		started = true
		_run()   # coroutine: the autoloads are ready on the first frame
	if float(Time.get_ticks_msec() - t_start) / 1000.0 > max_s:
		print("SHOTS TIMEOUT after %.0f s at shot '%s' (%d saved)" % [max_s, cur_id, saved])
		_finish(4)
		return true
	return false


## Just before every draw: a HUD-off shot hides the HUD layers after the game's own _process had its say (several HUD
## layers show themselves again every frame).
func _pre_draw() -> void:
	if settling and hud_off and ops:
		ops.call("hide_hud")


## The tool camera is in the tree only while a "free" shot uses it. Left in the tree it would be the current camera
## between scenes, and a game system that restores "the camera before" (CameraDirector cuts) would hand the view to it.
func free_camera(on: bool) -> void:
	if on:
		if not free_cam.is_inside_tree():
			holder.add_child(free_cam)
		free_cam.make_current()
	elif free_cam.is_inside_tree():
		free_cam.clear_current(true)
		holder.remove_child(free_cam)


func frames(n: int) -> void:
	for i: int in range(n):
		await process_frame


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	holder = Node3D.new()
	holder.name = "ShotsHolder"
	root.add_child(holder)
	free_cam = Camera3D.new()
	free_cam.name = "ShotsCam"
	free_cam.far = 6000.0   # outside the tree until a "free" shot: the game must never hand a view back to it
	ops = OpsScript.new()
	ops.set("t", self)
	RenderingServer.frame_pre_draw.connect(_pre_draw)
	await frames(2)
	for s: Dictionary in shots:
		cur_id = String(s["id"])
		_mark_current(cur_id)
		var key: String = _session_of(s)
		if key != session_key or bool(s.get("fresh", false)):
			await _close_session()
			_apply_render(s)
			var ok: bool = await ops.call("open_session", s)
			if not ok:
				print("  FAIL %s: the session '%s' did not open" % [cur_id, key])
				failed.append(cur_id)
				session_key = ""
				continue
			session_key = key
			session_shots = 0
		var staged: bool = await _stage(s)
		if not staged:
			print("  FAIL %s: staging failed" % cur_id)
			failed.append(cur_id)
			if bool(s.get("fail_closes", true)):
				await _close_session()
			continue
		var settle: int = int(s.get("settle", SETTLE_FIRST if session_shots == 0 else SETTLE))
		settling = true
		for i: int in range(settle):
			ops.call("hold", s)
			await process_frame
		await _capture(s)
		settling = false
		await _steps(s, s.get("after", []))   # undo steps (close a panel, unpause)
		await ops.call("after_shot", s)
		session_shots += 1
		if bool(s.get("closes", false)):
			await _close_session()
	_mark_current("")
	await _close_session()
	print("SHOTS DONE: %d saved, %d failed %s" % [saved, failed.size(), str(failed)])
	_finish(0 if failed.is_empty() else 1)


func _finish(code: int) -> void:
	done = true
	Engine.time_scale = 1.0
	paused = false
	quit(code)


## The id being staged is kept in <out>/.current so the launcher can skip a shot that crashed or hung the run.
func _mark_current(id: String) -> void:
	var p: String = out_dir.path_join(".current")
	if id == "":
		DirAccess.remove_absolute(p)
		return
	var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
	if f:
		f.store_string(id)
		f.close()


static func _file_of(s: Dictionary) -> String:
	return "%s_%02d_%s.png" % [String(s["group"]), int(s.get("n", 0)), String(s["id"])]


func _session_of(s: Dictionary) -> String:
	return "%s|%s|%s|q%d|%s" % [String(s.get("scene", "roam")), String(s.get("beat", "")), String(s.get("session", "")),
		int(s.get("quality", def_quality)), String(s.get("style", def_style))]


## Quality tier and art style, in memory only (never save_settings).
func _apply_render(s: Dictionary) -> void:
	var q: int = int(s.get("quality", def_quality))
	var style: String = String(s.get("style", def_style))
	fx.set("visual_quality", q)
	fx.call("_apply_global_quality")
	if String(fx.get("art_style")) != style:
		fx.call("set_art_style", style, false)
	# SHOTS_ASPECT=expand | keep: the stretch aspect for this run (default: the game's default), in memory only
	var aspect: String = OS.get_environment("SHOTS_ASPECT")
	if aspect != "" and fx.has_method("set_option"):
		fx.call("set_option", "aspect_expand", aspect == "expand", false)
	# SHOTS_SCALE=0.5 .. 1.0: the 3D render scale (the "Độ phân giải 3D" setting), in memory only
	var scale: String = OS.get_environment("SHOTS_SCALE")
	if scale != "" and fx.has_method("set_option"):
		fx.call("set_option", "render_scale", float(scale), false)


func _close_session() -> void:
	if scene != null and is_instance_valid(scene):
		await ops.call("close_session")
	scene = null
	session_key = ""
	places.clear()
	Engine.time_scale = 1.0
	paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	free_camera(false)
	await frames(3)


func _stage(s: Dictionary) -> bool:
	hud_off = not bool(s.get("hud", false))
	ops.call("show_hud")
	await ops.call("pre_steps", s)
	if not await _steps(s, s.get("steps", [])):
		return false
	var ok: bool = await ops.call("place_camera", s)
	if ok and s.has("late"):
		ok = await _steps(s, s["late"])   # steps that must come after the camera (opening a panel over the view)
	return ok


func _steps(s: Dictionary, list: Array) -> bool:
	for st: Variant in list:
		var step: Array = st
		var name: String = "op_" + String(step[0])
		if not ops.has_method(name):
			print("  unknown op %s" % String(step[0]))
			return false
		var r: Variant = await ops.callv(name, [s] + step.slice(1))
		if r is bool and not bool(r):
			print("  op %s failed" % str(step).substr(0, 160))
			return false
	return true


func _capture(s: Dictionary) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var file: String = _file_of(s)
	var err: int = img.save_png(out_dir.path_join(file))
	# sanity numbers on a small copy: mean luminance and its standard deviation (0..255)
	var small: Image = img.duplicate()
	small.resize(160, 90, Image.INTERPOLATE_BILINEAR)
	var sum: float = 0.0
	var sum2: float = 0.0
	var n: int = 160 * 90
	for y: int in range(90):
		for x: int in range(160):
			var c: Color = small.get_pixel(x, y)
			var l: float = (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) * 255.0
			sum += l
			sum2 += l * l
	var mean: float = sum / n
	var sdv: float = sqrt(maxf(0.0, sum2 / n - mean * mean))
	var cam: Camera3D = root.get_camera_3d()
	var row: Dictionary = {"id": s["id"], "group": s["group"], "file": file, "desc": s.get("desc", ""),
		"scene": s.get("scene", "roam"), "beat": s.get("beat", ""), "place": s.get("place", ""),
		"tod": ops.call("tod_of", s), "look": ops.call("look_of"), "quality": int(fx.get("visual_quality")),
		"style": String(fx.get("art_style")), "hud": bool(s.get("hud", false)), "mean": snappedf(mean, 0.1),
		"std": snappedf(sdv, 0.1), "size": [img.get_width(), img.get_height()],
		"cam": [snappedf(cam.global_position.x, 0.1), snappedf(cam.global_position.y, 0.1), snappedf(cam.global_position.z, 0.1)] if cam else [],
		"fps": snappedf(Engine.get_frames_per_second(), 1.0)}
	var f: FileAccess = FileAccess.open(out_dir.path_join("shots.jsonl"), FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open(out_dir.path_join("shots.jsonl"), FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_line(JSON.stringify(row))
		f.close()
	saved += 1
	print("  saved %s err=%d mean=%.1f std=%.1f fps=%.0f" % [file, err, mean, sdv, Engine.get_frames_per_second()])
