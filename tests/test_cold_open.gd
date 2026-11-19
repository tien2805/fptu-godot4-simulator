# File: res://tests/test_cold_open.gd
# Headless test of the cold open (spec 17.3, plan 2026-11-17-w9-hearing.md T4), cold_open in a CinePlayer on an empty world:
#   - validates at exactly 19.5 s, the finisher's stage signature (the stage bake holds it), the card ramp "7 NGÀY TRƯỚC"
#     for 2.5 s with the tail of 3 to 4 s after it, music slot cold_open falling back to seg_d7_finisher;
#   - the strict shot check of tests/support/cine_frame.gd on tiers 1 and 3 (inserts at most 1.5 s, no subject lost);
#   - the man in the white suit never shows his face: in every sampled frame where his head is on screen, it faces away
#     from the camera; he has no speaker name and no subtitle;
#   - lightning flashes and their booms only without "Giảm hù dọa"; the calm variant still validates at the same length;
#   - skippable (held skip ends it, finished(true));
#   - the story: StoryMissions.FIRST is d0_cold (kind cine, slot cold_open, next d0_wake), StoryChapters.INSERTED derives
#     its snapshot from d0_wake's, the gallery lists it first, the built main menu's tagline is the short one.
# Run:  bash tools/gdtest.sh tests/test_cold_open.gd
extends SceneTree

const Frame = preload("res://tests/support/cine_frame.gd")

var fails: Array[String] = []
var world: Node3D


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("  ✗ ", msg)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("--- TEST COLD OPEN (cold_open: length, card, framing, the boss's back, lightning, skip, the story's first beat) ---")
	await process_frame
	world = Node3D.new()
	world.name = "CineWorld"
	root.add_child(world)
	var fx: Node = root.get_node("GameFX")
	var was: bool = bool(fx.get("reduce_scares"))
	fx.set("reduce_scares", false)
	var tl: CineTimeline = CineTimeline.load_slot("cold_open")
	_check(tl != null, "cold_open loads")
	if tl == null:
		_end()
		return
	_static(tl)
	fx.set("reduce_scares", true)
	var calm: CineTimeline = CineTimeline.load_slot("cold_open")
	fx.set("reduce_scares", was)
	_check(calm.validate().is_empty() and is_equal_approx(calm.length, 19.5) and absf(calm.clock.real_duration() - 19.5) < 0.0005,
		"Giảm hù dọa: the calm cold open validates at 19.5 s")
	_check(not tl.fx.filter(func(e: Dictionary) -> bool: return String(e["kind"]) == "flash").is_empty()
		and tl.sfx.any(func(e: Dictionary) -> bool: return String(e["cue"]) == "sub_boom"), "lightning: flashes and booms by default")
	_check(calm.fx.filter(func(e: Dictionary) -> bool: return String(e["kind"]) == "flash").is_empty()
		and not calm.sfx.any(func(e: Dictionary) -> bool: return String(e["cue"]) == "sub_boom"), "Giảm hù dọa: no lightning flash, no boom")
	for cap: int in [1, 3]:
		CineMoves.max_tier = cap
		var pf := CinePlayer.new()
		world.add_child(pf)
		pf.setup(tl, Transform3D.IDENTITY, {"manual": true, "music": false})
		pf.start()
		await process_frame
		var vs: Vector2 = root.get_visible_rect().size
		var lb: float = (pf.overlay.bar_height_full() / vs.y) if tl.letterbox else 0.0
		for m: String in Frame.check(tl, pf, lb, [], {}, ["mixamo", "ual", "native", "code"][cap]):
			_check(false, m)
		_back_only(tl, pf, cap)
		pf.queue_free()
		await process_frame
	CineMoves.max_tier = 3
	await _skip(tl)
	_story()
	await _tagline()
	_end()


func _static(tl: CineTimeline) -> void:
	var errs: PackedStringArray = tl.validate()
	_check(errs.is_empty(), "cold_open validates: %s" % "; ".join(errs))
	_check(is_equal_approx(tl.length, 19.5) and absf(tl.clock.real_duration() - 19.5) < 0.0005, "exactly 19.5 s (%.4f)" % tl.clock.real_duration())
	var fin: CineTimeline = CineTimeline.load_slot("seg_d7_finisher")
	for k: String in ["at", "size", "yaw_deg", "landmark", "near"]:
		_check(tl.stage.get(k) == fin.stage.get(k), "the finisher's stage %s (the baked signature)" % k)
	_check(not tl.stage.has("offset") and not tl.stage.has("alt"), "no offset / alt: the same signature as the finisher")
	var p: Dictionary = tl.clock.ramp("FREEZE")
	_check(String(p.get("preset", "")) == "card" and is_equal_approx(float(p.get("freeze", 0.0)), 2.5), "the freeze frame holds 2.5 s")
	var card: Array = tl.cards.filter(func(c: Dictionary) -> bool: return String(c["kind"]) == "villain")
	_check(card.size() == 1 and String((card[0]["data"] as Dictionary)["name"]) == "7 NGÀY TRƯỚC" and is_equal_approx(float(card[0]["dur"]), 2.5),
		"the card 7 NGÀY TRƯỚC for 2.5 s")
	var tail: float = tl.length - float(p.get("r1", 0.0))
	_check(tail >= 3.0 - 1e-6 and tail <= 4.0 + 1e-6, "the tail after the card: %.2f s" % tail)
	_check(tl.music_slot == "cold_open" and String(CineAudio.SLOT_FALLBACK.get("cold_open", "")) == "seg_d7_finisher", "music cold_open, falls back to seg_d7_finisher")
	_check(not String(tl.actors["lo"]["name"]).contains("Lọ") and not tl.subs.any(func(sb: Dictionary) -> bool: return String(sb["speaker"]) == "lo"),
		"the man in the white suit: no name, no line")
	var said: String = ""
	for sb2: Dictionary in tl.subs:
		said += String(sb2["text"]) + "|"
	for c2: Dictionary in tl.cards:
		for v: Variant in (c2["data"] as Dictionary).values():
			if v is String:
				said += String(v) + "|"
	_check(not said.contains("Lọ") and not said.contains("Lùm"), "no name of the boss on screen (%s)" % said)
	_check(said.contains("Đòn chân... số 21!"), "the hero's line before the freeze")
	_check(FileAccess.get_file_as_string("res://docs/cinematics/cold_open.txt").replace("\r\n", "\n") == tl.beat_sheet(),
		"docs/cinematics/cold_open.txt is in sync (run tools/cine_beats.gd)")
	for sh: Dictionary in tl.shots:
		if (sh["params"] as Dictionary).has("subj") and ((sh["params"] as Dictionary)["subj"] as Array).is_empty():
			_check(float(sh["s"]) >= tl.story_time("FREEZE") - 1e-6, "insert %s only in the tail (the move never lands on screen)" % String(sh["id"]))


## His face never turns to the camera: every 1/30 s, when his head is on screen, the camera is behind him.
func _back_only(tl: CineTimeline, pf: CinePlayer, cap: int) -> void:
	var lo: CineActor = pf.actors["lo"]
	var seen: int = 0
	var worst: float = -1.0
	var at: float = -1.0
	var r: float = 0.0
	while r < tl.length:
		pf.seek(r)
		var head: Vector3 = lo.bone_world("Head")
		var uv: Vector2 = CameraFraming.screen_uv(pf.camera, head)
		if lo.is_visible_in_tree() and uv.x >= 0.0 and uv.x <= 1.0 and uv.y >= 0.0 and uv.y <= 1.0:
			seen += 1
			var fwd: Vector3 = -lo.global_transform.basis.z
			fwd.y = 0.0
			var to_cam: Vector3 = pf.camera.global_position - head
			to_cam.y = 0.0
			var d: float = fwd.normalized().dot(to_cam.normalized())
			if d > worst:
				worst = d
				at = r
		r += 1.0 / 30.0
	_check(seen > 60, "tier %d: he is on screen (%d samples)" % [cap, seen])
	_check(worst < 0.0, "tier %d: his face never turns to the camera (worst facing %.2f at r %.2f)" % [cap, worst, at])
	print("  tier %d: his back to the camera in %d samples, worst facing %.2f" % [cap, seen, worst])


func _skip(tl: CineTimeline) -> void:
	var p := CinePlayer.new()
	world.add_child(p)
	p.setup(tl, Transform3D.IDENTITY, {"manual": true, "music": false})
	var done: Array = []
	p.finished.connect(func(sk: bool) -> void: done.append(sk))
	p.start()
	for i: int in 60:
		p.step(1.0 / 60.0)
	p.force_skip_hold = true
	var n: int = 0
	while done.is_empty() and n < 200:
		p.step(1.0 / 60.0)
		n += 1
	_check(done == [true], "skippable: a held skip ends it (%s)" % str(done))
	if is_instance_valid(p):
		p.queue_free()
	await process_frame


func _story() -> void:
	var b: Dictionary = StoryMissions.beat("d0_cold")
	_check(StoryMissions.FIRST == "d0_cold" and StoryMissions.first_beat() == "d0_cold", "the story starts on d0_cold")
	_check(String(b.get("kind", "")) == "cine" and String(b.get("slot", "")) == "cold_open" and String(b.get("next", "")) == "d0_wake"
		and int(b.get("day", -1)) == 0 and String(b.get("at", "x")) == "", "d0_cold: a Day 0 cine beat, cold_open, then d0_wake")
	_check(String(StoryChapters.INSERTED.get("d0_cold", "")) == "d0_wake", "INSERTED: d0_cold before d0_wake (old saves derive it)")
	_check(String((StoryChapters.GALLERY[0] as Array)[0]) == "cold_open", "the gallery lists the cold open first")

	var doc: String = FileAccess.get_file_as_string("res://docs/cinematics/music_to_download.md")
	_check(doc.contains("`cold_open_`"), "music_to_download.md has the cold_open row")


## The main menu as built: its tagline label reads the short line (temp save, settings and unlock files).
func _tagline() -> void:
	var pid: int = OS.get_process_id()
	var sd: Node = root.get_node("StoryDirector")
	var fx: Node = root.get_node("GameFX")
	var keep: Array = [sd.get("save_path"), fx.get("settings_path"), StoryChapters.unlocks_path, StoryChapters.chapters_path]
	sd.set("save_path", "user://test_cold_open_save_%d.cfg" % pid)
	fx.set("settings_path", "user://test_cold_open_settings_%d.cfg" % pid)
	StoryChapters.unlocks_path = "user://test_cold_open_unlocks_%d.cfg" % pid
	StoryChapters.chapters_path = "user://test_cold_open_chapters_%d.cfg" % pid
	var menu: Node = (load("res://scenes/MainMenu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await process_frame
	var tag: Label = menu.find_child("Tagline", true, false) as Label
	_check(tag != null and tag.text == "Cốt truyện TOOL ĐEN: 7 ngày minh oan." and tag.is_visible_in_tree(), "the menu shows the short tagline (%s)" % (tag.text if tag else "none"))
	menu.queue_free()
	await process_frame
	for p: String in [String(sd.get("save_path")), String(fx.get("settings_path")), StoryChapters.unlocks_path, StoryChapters.chapters_path]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	sd.set("save_path", keep[0])
	fx.set("settings_path", keep[1])
	StoryChapters.unlocks_path = keep[2]
	StoryChapters.chapters_path = keep[3]


func _end() -> void:
	if fails.is_empty():
		print("✅ SUCCESS: COLD OPEN (19.5 s, the card, framing on two tiers, his back only, lightning off with Giảm hù dọa, skip, d0_cold first)")
		quit(0)
	else:
		print("❌ FAILED: %d issues" % fails.size())
		quit(1)
