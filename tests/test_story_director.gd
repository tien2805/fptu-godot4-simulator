# File: res://tests/test_story_director.gd
# Headless test of the StoryDirector autoload (spec A2-D1, A2-D2, A2-D3, A2-D16): state and signals, {name}
# substitution, the beat chain of StoryMissions (every next exists, Day 0 -> Day 1 -> ... -> the Day 5 placeholder,
# placeholders without markers), autosaves, save / load round trip on a temp file, the version guard (missing,
# garbage, newer version = no save), protagonist opts, day chip text and the evaluate_ending truth table (story spec 6).
# Phase B: every beat valid for its kind (mission / fight / horror fields, slots that exist), the Days 1-5 chain, the
# Days 2-3 placeholder objectives, the calls' N, an A2 save at d1_locked resuming at d1_stakeout, side markers granted
# once, beat flags, the horror result (E5 only with no catch).
# Phase C (plan 2026-10-26-phase-c-integration.md): the chain through Days 2, 3, 5 to the Day 6 placeholder, the lair beats
# (task + scene), old placeholder saves (d2_wait, d3_wait, d5_locked) resuming at the new first beats, choice 2's
# next_by_choice (accept -> d5_end_c, refuse -> d5_duel), finish_story (ending C: the save is marked, Continue refuses it),
# launch_lair_beat / leave_lair, the optional E3 / E4 sides and the guaranteed E6.
# Horror polish (H-D7): the free-roam night events (StoryNightEvents) on stub roam / story nodes: only at night from Day 1,
# never during a mission, a cinematic, a busy beat, a police chase (stars, state still "free"), with the phone or the map
# open; the first one 45-90 s into the night, then at most one per 3 minutes (mission time does not count, and nothing
# comes right after a mission ends); the clone only while riding; the "Số lạ" photo text once per day; the far figure's
# vanish rule.
# Run:  godot --headless --path . --script tests/test_story_director.gd
extends SceneTree

var TMP: String = "user://test_story_director_save_%d.cfg" % OS.get_process_id()
var fails: Array[String] = []
var sd: Node
var counts: Dictionary = {"day": 0, "evidence": 0, "objective": 0, "text": 0, "step": 0}


class FakeRoam extends Node3D:
	var player: Node3D = null
	var tod_preset: String = "night"
	var cine_player: Node = null
	var mounted: bool = false
	var bike: Node3D = null
	var wanted: Node = null
	var map_overlay: Control = null


class FakeStory extends Node:
	var mission_node: Node = null
	var busy: bool = false
	var running: String = ""
	var phone: FakePhone = null


class FakePhone extends Node:
	var open: bool = false

	func is_open() -> bool:
		return open


class FakeWanted extends Node:
	var state: String = "free"
	var stars: int = 0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("  ✗ ", msg)


func _initialize() -> void:
	print("--- TEST STORY DIRECTOR ---")
	sd = (load("res://scripts/story/StoryDirector.gd") as Script).new()
	sd.name = "StoryDirectorTest"
	root.add_child(sd)
	sd.set("save_path", TMP)
	sd.set("nav_enabled", false)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	sd.connect("day_changed", func(_d: int) -> void: counts["day"] += 1)
	sd.connect("evidence_added", func(_e: String) -> void: counts["evidence"] += 1)
	sd.connect("objective_changed", func(_t: String) -> void: counts["objective"] += 1)
	sd.connect("text_received", func(_m: Dictionary) -> void: counts["text"] += 1)
	sd.connect("step_changed", func(_s: String) -> void: counts["step"] += 1)
	_registry()
	_state()
	_save_load()
	_phase_b()
	_phase_c()
	_guard()
	_endings()
	_night_events()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	if fails.is_empty():
		print("✅ SUCCESS: STORY DIRECTOR (state, signals, story chain Day 0 to the ending, Phase B / C beats, save/load, migration, version guard, endings)")
		quit(0)
	else:
		print("❌ FAILED: %d issues" % fails.size())
		quit(1)


func _registry() -> void:
	var ids: PackedStringArray = StoryMissions.all_ids()
	for id: String in ids:
		var b: Dictionary = StoryMissions.beat(id)
		_check(not b.is_empty() and String(b["kind"]) in StoryMissions.KINDS, "beat %s has a known kind" % id)
		var nx: String = String(b.get("next", ""))
		# wave4: Days 6, 7 and the endings are merged, so every next beat exists (d6_call -> d7_start, d7_typing -> d7_ending)
		_check(nx == "" or not StoryMissions.beat(nx).is_empty(), "beat %s: next %s exists" % [id, nx])
		if String(b["kind"]) == "stage":
			_check(b.has("stage") and b.has("anchor") and b.has("return") and b.has("replay"), "stage beat %s has stage, anchor, return, replay" % id)
		if String(b["kind"]) in ["cine", "video"]:
			_check(b.has("slot") and b.has("at"), "cinematic beat %s has slot + at" % id)
			_check(CineTimeline.load_slot(String(b["slot"])) != null or String(b["kind"]) == "video", "beat %s: slot %s exists" % [id, String(b["slot"])])
			for sl: Variant in (b.get("slot_by_choice", {}) as Dictionary).keys():
				if String(sl) != "id":
					_check(CineTimeline.load_slot(String(b["slot_by_choice"][sl])) != null, "beat %s: tail %s exists" % [id, String(b["slot_by_choice"][sl])])
		if String(b["kind"]) == "mission":
			_check(String(b.get("mission", "")) in StoryMissions.MISSIONS and b.has("anchor"), "mission beat %s has a known mission + anchor" % id)
		if String(b["kind"]) == "fight":
			_check(String(b.get("fight", "")) in StoryMissions.FIGHTS and b.has("anchor"), "fight beat %s has a known fight + anchor" % id)
		if String(b["kind"]) == "horror":
			_check(b.has("anchor") and ResourceLoader.exists(String(b.get("scene", ""))), "horror beat %s has an anchor and its scene" % id)
		if String(b["kind"]) == "lair":
			_check(String(b.get("task", "")) in StoryMissions.LAIR_TASKS and b.has("anchor") and ResourceLoader.exists(StoryMissions.lair_scene(b)),
				"lair beat %s has a known task, an anchor and its scene" % id)
		if String(b.get("lair", "")) == "basement":
			_check(b.has("anchor"), "basement beat %s has the marker that launches the scene" % id)
		for k2: String in ["intro", "after"]:
			if b.has(k2):
				_check(CineTimeline.load_slot(String(b[k2])) != null, "beat %s: %s %s exists" % [id, k2, String(b[k2])])
	var chain: Array[String] = []
	var cur: String = StoryMissions.first_beat()
	while cur != "" and chain.size() < 200:   # wave4: the whole story is 83 beats
		chain.append(cur)
		cur = String(StoryMissions.beat(cur).get("next", ""))
	var want: Array[String] = ["d0_cold", "d0_wake", "d0_race", "d0_exam", "d0_exam_end", "d0_bed", "d0_midnight", "d0_call", "d0_intro", "d1_start", "d1_morning", "d1_free",
		"d1_stakeout", "d1_chase", "d1_brawl", "d1_corridor", "d1_choice", "d1_choice_tail", "d1_end", "d1_bed", "d1_call",
		"d2_start", "d2_morning", "d2_free", "d2_chase", "d2_drift", "d2_bridge", "d2_duel", "d2_end", "d2_bed", "d2_call",
		"d3_start", "d3_morning", "d3_free", "d3_sneak", "d3_mannequins", "d3_gunfight", "d3_crates", "d3_boss", "d3_end", "d3_bed", "d3_call",
		"d4_start", "d4_morning", "d4_free", "d4_canteen", "d4_stare", "d4_brawl", "d4_escape", "d4_end", "d4_bed", "d4_call",
		"d5_start", "d5_morning", "d5_free", "d5_stealth", "d5_monitors", "d5_gunfight", "d5_hack", "d5_choice", "d5_choice_tail", "d5_duel",
		"d5_end", "d5_bed", "d5_call", "d6_start", "d6_morning", "d6_free", "d6_shop", "d6_backroom", "d6_caught", "d6_boat", "d6_choice",
		"d6_choice_tail", "d6_reveal", "d6_bed", "d6_call", "d7_start", "d7_morning", "d7_parking", "d7_warehouse", "d7_servers",
		"d7_mannequins", "d7_lasers", "d7_boss1", "d7_monologue", "d7_boss2", "d7_boss3", "d7_typing", "d7_ending"]
	_check(chain == want, "story chain is %s (got %s)" % [str(want), str(chain)])   # wave4: the whole story, Day 0 to the ending
	var fin: Dictionary = StoryMissions.beat("d7_ending")
	_check(String(fin.get("ending", "")) == "auto" and String(fin.get("next", "x")) == "" and StoryMissions.lair_scene(fin) == "",
		"the chain ends on the endings' auto beat in free roam (d7_ending)")
	_check(String(StoryMissions.beat("d6_call").get("next", "")) == "d7_start" and String(StoryMissions.beat("d7_start").get("kind", "")) == "day",
		"Day 6 hands over to Day 7 (d6_call -> d7_start)")
	var calls: Dictionary = {"d1_call": 6, "d2_call": 5, "d3_call": 4, "d4_call": 3, "d5_call": 2, "d6_call": 1}
	for cid: String in calls.keys():
		_check(int(StoryMissions.beat(cid)["days"]) == int(calls[cid]), "%s says %d days" % [cid, int(calls[cid])])
	_check(StoryMissions.beat("d2_wait").is_empty() and StoryMissions.beat("d3_wait").is_empty(), "Phase C: the Day 2 / Day 3 placeholders are gone")
	for pair: Array in [["d2_wait", "d2_chase"], ["d3_wait", "d3_sneak"], ["d2_locked", "d2_chase"], ["d3_locked", "d3_sneak"], ["d5_locked", "d5_stealth"], ["d6_locked", "d6_shop"], ["d7_locked", "d7_parking"]]:
		_check(StoryMissions.migrate(String(pair[0])) == String(pair[1]), "an old save at %s resumes at %s" % [String(pair[0]), String(pair[1])])
	_check(String(StoryMissions.beat("d1_stakeout")["intro"]) == "cine_d1_intro" and String(StoryMissions.beat("d4_canteen")["intro"]) == "cine_d4_intro", "mission intros")
	_check(String(StoryMissions.beat("d1_brawl")["after"]) == "seg_d1_brawl" and String(StoryMissions.beat("d4_brawl")["after"]) == "seg_d4_brawl" and String(StoryMissions.beat("d1_corridor")["after"]) == "cine_d1_corridor", "after cinematics")
	_check(String(StoryMissions.beat("d1_chase")["replay"]) == "seg_d1_chase" and String(StoryMissions.beat("d4_escape")["replay"]) == "seg_d4_escape", "short replays")
	_check(int(StoryMissions.beat("d0_race")["stage"]) == 1 and int(StoryMissions.beat("d0_exam")["stage"]) == 7, "race = Stage 1, exam = Extra (7)")
	_check(String(StoryMissions.beat("d0_exam").get("evidence", "")) == "E1", "the exam win grants E1")
	_check(int(StoryMissions.beat("d0_call")["days"]) == 7, "the 3 a.m. call after Day 0 says 7")
	for n: int in range(1, 8):
		var p: Dictionary = StoryMissions.beat("d%d_locked" % n)
		_check(String(p.get("kind", "")) == "locked" and not p.has("anchor"), "Day %d placeholder is locked without a marker" % n)
		_check(String(p.get("objective", "")) == "Ngày %d: %s – sắp có trong bản cập nhật sau" % [n, StoryMissions.DAY_TITLES[n]], "Day %d objective text" % n)
	_check(StoryMissions.beat("d8_locked").is_empty() and StoryMissions.beat("nope").is_empty(), "unknown beats are empty")
	var tods: Dictionary = {"d0_wake": "morning", "d0_race": "morning", "d0_exam_end": "morning", "d0_bed": "sunset", "d0_midnight": "night", "d1_start": "morning",
		"d1_stakeout": "night", "d1_chase": "night", "d4_canteen": "noon", "d4_escape": "night"}
	for k: String in tods.keys():
		_check(String(StoryMissions.beat(k)["tod"]) == String(tods[k]), "A2-D13: %s at %s" % [k, String(tods[k])])
	# Wave 9 (spec 5.2): the daytime slot of Days 1-6 sits between the morning scene and the night's first beat
	var firsts: Dictionary = {1: "d1_stakeout", 2: "d2_chase", 3: "d3_sneak", 4: "d4_canteen", 5: "d5_stealth", 6: "d6_shop"}
	for n: int in firsts.keys():
		var fb: Dictionary = StoryMissions.beat("d%d_free" % n)
		_check(String(fb.get("kind", "")) == "free" and String(StoryMissions.beat("d%d_morning" % n).get("next", "")) == "d%d_free" % n
			and String(fb.get("next", "")) == String(firsts[n]) and String(fb.get("anchor", "")) == "be6_bed" and String(fb.get("tod", "")) == "morning"
			and String(fb.get("after_tod", "")) == ("noon" if n == 4 else "sunset") and String(fb.get("tonight", "")) != "",
			"d%d_free: kind free, morning -> %s, after the slot %s, the bed anchor" % [n, String(firsts[n]), "noon" if n == 4 else "sunset"])
		_check(not StoryMissions.beat(String(firsts[n])).has("texts") or n != 1, "the appointment text left %s" % String(firsts[n]))
	_check(StoryMissions.free_beat_of(0) == "" and StoryMissions.free_beat_of(7) == "" and StoryMissions.free_beat_of(3) == "d3_free", "no slot on Days 0 and 7")
	var fd: Dictionary = StoryMissions.beat(StoryMissions.FREE_DAY)
	_check(String(fd.get("kind", "")) == "free" and String(fd.get("next", "x")) == "" and String(fd.get("title", "")) == "Ngày tự do", "the synthetic free_day beat (spec 5.6)")


func _state() -> void:
	_check(not bool(sd.get("active")), "inactive before a story starts")
	_check(String(sd.call("display_name")) == "Bạn" and String(sd.call("fmt", "Chào {name}!")) == "Chào Bạn!", "default name Bạn")
	var p0: Dictionary = sd.call("protagonist_opts")
	_check(String(p0["preset"]) == "player" and bool(p0["rigged"]) and not p0.has("female"), "default opts = the roam player")
	sd.call("new_story", {"female": true, "name": "  Hoa Mai  ", "variant": 2, "hair_style": "ponytail", "hair_color": 3, "skin": 1})
	_check(bool(sd.get("active")) and String(sd.get("step")) == "d0_cold" and int(sd.get("day")) == 0, "new story at d0_cold (the cold open), Day 0")
	_check(String(sd.call("display_name")) == "Hoa Mai", "name trimmed")
	_check(int(sd.get("saves")) == 1 and FileAccess.file_exists(TMP), "autosave on creator confirm")
	var po: Dictionary = sd.call("protagonist_opts")
	_check(bool(po["female"]) and int(po["variant"]) == 2 and String(po["hair_style"]) == "ponytail" and int(po["hair_color"]) == 3
		and int(po["skin"]) == 1 and String(po["preset"]) == "player" and bool(po["backpack"]), "protagonist opts carry the creator picks")
	_check(String(sd.call("day_chip_text")) == "NGÀY 0 · THI EOS", "Day 0 chip")
	_check(String(sd.get("objective")).contains("Hoa Mai"), "objective substitutes {name}: %s" % String(sd.get("objective")))
	_check(bool(sd.call("complete_step", "d0_cold")) and String(sd.get("step")) == "d0_wake", "the cold open hands over to d0_wake")
	var c0: Dictionary = counts.duplicate()
	_check(not bool(sd.call("complete_step", "d0_race")), "completing a beat that is not current is ignored")
	_check(bool(sd.call("complete_step", "d0_wake")), "complete d0_wake")
	_check(String(sd.get("step")) == "d0_race" and counts["step"] == c0["step"] + 1 and counts["text"] == c0["text"] + 1, "d0_race entered once, Phúc's text received")
	var texts: Array = sd.get("texts")
	_check(texts.size() == 1 and String(texts[0]["from"]) == "Phúc" and int(sd.call("unread_count")) == 1, "one unread text from Phúc")
	sd.call("mark_read", "Phúc")
	_check(int(sd.call("unread_count")) == 0, "mark_read clears unread")
	sd.call("complete_step", "d0_race")
	sd.call("complete_step", "d0_exam")
	_check(sd.call("has_evidence", "E1") and counts["evidence"] == c0["evidence"] + 1, "E1 granted once by the exam win")
	sd.call("add_evidence", "E1")
	sd.call("add_evidence", "E9")
	_check((sd.get("evidence") as Array).size() == 1, "evidence has no duplicates or unknown ids")
	var mr: Array = (sd.get("texts") as Array).filter(func(m: Dictionary) -> bool: return String(m["from"]) == "Mr.T")
	_check(mr.size() == 1 and String(mr[0]["text"]).contains("Hoa Mai ơi") and String(mr[0]["text"]).contains(" em "), "Mr.T's text uses {name} and em")
	for id: String in ["d0_exam_end", "d0_bed", "d0_midnight", "d0_call"]:
		sd.call("complete_step", id)
	_check(String(sd.get("tod")) == "morning" and String(sd.get("step")) == "d0_intro", "after the call: d0_intro in the morning")
	var day0: int = counts["day"]
	sd.call("complete_step", "d0_intro")
	_check(int(sd.get("day")) == 1 and counts["day"] == day0 + 1 and String(sd.get("step")) == "d1_morning", "d0_intro -> Day 1 -> d1_morning (cine_day_start, A2-D17)")
	_check(String(StoryMissions.beat("d1_morning")["slot"]) == "cine_day_start" and String(StoryMissions.beat("d0_exam")["intro"]) == "cine_d0_brief", "A2-D17 beats: day start + mission intro")
	_check(String(sd.call("day_chip_text")) == "NGÀY 1 · CÒN 7 NGÀY" and int(sd.call("days_left")) == 7, "Day 1 chip: CÒN 7 NGÀY")
	var old_unread: Array = (sd.get("texts") as Array).filter(func(m: Dictionary) -> bool: return int(m["day"]) < 1 and not bool(m["read"]))
	var today: Array = (sd.get("texts") as Array).filter(func(m: Dictionary) -> bool: return int(m["day"]) == 1 and not bool(m["read"]))
	_check(old_unread.is_empty() and int(sd.call("unread_count")) == today.size() and today.size() >= 1, "a new day: the old days' texts are read, the badge counts today's (%d)" % int(sd.call("unread_count")))
	_check(String(sd.get("tod")) == "morning", "Day 1 morning")
	sd.call("complete_step", "d1_morning")
	_check(String(sd.get("step")) == "d1_free" and String(sd.get("tod")) == "morning", "d1_morning -> d1_free (the daytime slot) in the morning")
	var appt: Array = (sd.get("texts") as Array).filter(func(m: Dictionary) -> bool: return String(m["from"]) == "Mr.T" and int(m["day"]) == 1)
	_check(appt.size() == 2 and String(appt[0]["text"]).contains("8 giờ tối") and String(appt[1]["text"]).contains("bảng điểm"),
		"d1_free: Mr.T's appointment text (moved from d1_stakeout) and his new text about the week's grades")
	sd.call("complete_step", "d1_free")
	_check(String(sd.get("step")) == "d1_stakeout" and String(sd.get("tod")) == "night", "d1_free -> d1_stakeout at night")
	_check(String(sd.get("objective")).contains("cổng chính"), "Day 1 objective: the main gate")
	var d1: Array = (sd.get("texts") as Array).filter(func(m: Dictionary) -> bool: return String(m["text"]) == "Ê, tao nghe chuyện rồi... tối nay gặp ở campus nhé.")
	_check(d1.size() == 1 and int(d1[0]["day"]) == 1 and String(d1[0]["from"]) == "Phúc", "Phúc's Day-1 text is stamped Day 1, not Day 0")
	var mt: Array = (sd.get("texts") as Array).filter(func(m: Dictionary) -> bool: return String(m["text"]) == "Thầy tin em. Tìm bằng chứng đi.")
	_check(mt.size() == 1 and int(mt[0]["day"]) == 0, "Mr.T's text arrives with ai_intro (Day 0) and is not repeated on Day 1")


func _phase_b() -> void:
	# an A2 save stopped at the Day 1 placeholder resumes at d1_stakeout (B-D6)
	var old: Dictionary = {"active": true, "day": 1, "tod": "morning", "step": "d1_locked", "evidence": ["E1"], "choices": {},
		"flags": {}, "protagonist": {"name": "Cũ"}, "texts": [], "objective": "Ngày 1: Shipper bóng đêm – sắp có trong bản cập nhật sau", "spawn": null}
	var cfg := ConfigFile.new()
	cfg.set_value("story", "version", 1)
	cfg.set_value("story", "data", var_to_str(old))
	cfg.save(TMP)
	_check(bool(sd.call("load_game")), "an A2 save at d1_locked loads")
	_check(String(sd.get("step")) == "d1_stakeout" and String(sd.get("tod")) == "night" and String(sd.get("objective")).contains("cổng chính")
		and sd.call("has_evidence", "E1"), "the old save resumes at d1_stakeout (night, its objective, evidence kept)")
	var mt_n: int = (sd.get("texts") as Array).size()
	# Wave 9: the appointment text lives on d1_free now, so a save resuming at d1_stakeout gets no text (and none on reload)
	_check(mt_n == 0 and bool(sd.call("load_game")) and (sd.get("texts") as Array).size() == 0, "the migrated save gets no new text, once or on reload")
	# side marker (E2) once, only with the key
	var side: Dictionary = StoryMissions.LOCKER_SIDE
	_check(not bool(sd.call("side_available", side)) and not bool(sd.call("grant_side", side)), "the locker needs Mũ Đỏ's key")
	sd.set("step", "d1_brawl")
	sd.call("complete_step", "d1_brawl")
	_check(bool((sd.get("flags") as Dictionary).get("d1_key", false)) and String(sd.get("step")) == "d1_corridor", "the brawl win sets the key flag")
	_check(bool(sd.call("side_available", side)) and bool(sd.call("grant_side", side)) and sd.call("has_evidence", "E2"), "the locker grants E2")
	_check(not bool(sd.call("grant_side", side)) and not bool(sd.call("side_available", side)), "the locker is used once")
	# horror result: E5 only with no catch
	sd.set("step", "d4_escape")
	_check(bool(sd.call("on_horror_result", 0, false)), "on_horror_result handles the current horror beat")
	_check(sd.call("has_evidence", "E5") and String(sd.get("step")) == "d4_end", "escaped without a catch: E5, d4_end")
	(sd.get("evidence") as Array).erase("E5")
	sd.set("step", "d4_escape")
	sd.call("on_horror_result", 2, false)
	_check(not sd.call("has_evidence", "E5") and String(sd.get("step")) == "d4_end" and int((sd.get("flags") as Dictionary).get("d4_caught", -1)) == 2, "caught twice: no E5")
	# anti save-scum: a catch saved in an abandoned run still counts in the next run
	sd.set("step", "d4_escape")
	sd.call("note_horror_catch", 1)
	_check(int((sd.call("read_save", TMP) as Dictionary).get("flags", {}).get("d4_catches", 0)) == 1, "a catch is saved at once")
	sd.call("on_horror_result", 0, false)
	_check(not sd.call("has_evidence", "E5"), "a clean run after a saved catch: still no E5")
	sd.set("step", "d1_corridor")
	_check(not bool(sd.call("on_horror_result", 0, false)), "on_horror_result is ignored outside a horror beat")
	_check(not bool(sd.call("launch_horror_beat", "d4_escape")), "launch_horror_beat only for the current horror beat")
	sd.set("step", "d4_escape")
	_check(bool(sd.call("launch_horror_beat", "d4_escape")) and String(sd.get("last_nav")) == "horror:" + StoryMissions.HORROR_SCENE, "launch_horror_beat navigates to the night escape scene")
	_check(String(sd.call("choice_of", "phuc")) == "", "no choice recorded yet")
	sd.call("reset_state")


func _phase_c() -> void:
	sd.call("reset_state")
	sd.set("active", true)
	# beat data
	_check(String(StoryMissions.beat("d2_chase")["mission"]) == "bike_chase" and String(StoryMissions.beat("d2_chase")["intro"]) == "cine_d2_intro"
		and String(StoryMissions.beat("d2_chase")["replay"]) == "seg_d2_chase", "Day 2: the bike chase, its intro and replay")
	_check(String(StoryMissions.beat("d2_duel")["fight"]) == "d2" and String(StoryMissions.beat("d2_duel")["after"]) == "seg_d2_boss", "Day 2: the Sói Xám duel, seg_d2_boss")
	_check(String(StoryMissions.beat("d2_drift")["mission"]) == "drift_duel" and bool(StoryMissions.beat("d2_drift")["auto"])
		and String(StoryMissions.beat("d2_chase")["next"]) == "d2_drift" and String(StoryMissions.beat("d2_drift")["next"]) == "d2_bridge",
		"Day 2 Tokyo Drift: the drift duel d2_drift between the chase and the bridge")
	_check(String(StoryMissions.beat("d3_boss")["after"]) == "seg_d3_boss" and String(StoryMissions.beat("d5_duel")["after"]) == "seg_d5_boss", "Day 3 / 5 boss cinematics")
	for r: Array in [["d3_gunfight", "seg_d3_gunfight"], ["d3_crates", "seg_d3_crates"], ["d5_gunfight", "seg_d5_gunfight"], ["d5_hack", "seg_d5_hack"]]:
		_check(String(StoryMissions.beat(String(r[0])).get("replay", "")) == String(r[1]), "%s replays %s" % [String(r[0]), String(r[1])])
	_check(String(StoryMissions.beat("d5_duel").get("evidence", "")) == "E6", "E6 is guaranteed with the duel")
	for n3: int in [2, 3, 5]:
		var tx: Array = StoryMissions.day_start_text(n3)
		_check(String(tx[1]) != "", "Day %d has a morning text" % n3)
	for id3: String in StoryMissions.BEATS.keys():
		for t3: Variant in (StoryMissions.beat(id3).get("texts", []) as Array):
			if String(t3[0]) == "Anh Duy":
				_check(String(t3[1]).contains("(Dịch: "), "Anh Duy's text in %s carries a Dịch: line" % id3)
	# next_by_choice: choice 2
	var tail: Dictionary = StoryMissions.beat("d5_choice_tail")
	_check(String(sd.call("next_of", tail)) == "d5_duel", "no answer yet: the tail goes on to the duel")
	(sd.get("choices") as Dictionary)["zaman_offer"] = "refuse"
	_check(String(sd.call("next_of", tail)) == "d5_duel", "refuse -> d5_duel")
	(sd.get("choices") as Dictionary)["zaman_offer"] = "accept"
	_check(String(sd.call("next_of", tail)) == "d5_end_c", "accept -> d5_end_c (ending C)")
	sd.set("step", "d5_choice_tail")
	sd.call("complete_step", "d5_choice_tail")
	_check(String(sd.get("step")) == "d5_end_c", "complete_step follows next_by_choice")
	# ending C: the save is marked finished, the story stops, Continue refuses it
	sd.call("complete_step", "d5_end_c")
	_check(String(sd.get("ending")) == "C" and not bool(sd.get("active")) and String(sd.get("last_nav")) == "menu", "ending C: finished, story off, main menu")
	var sv: Dictionary = sd.call("read_save", TMP)
	_check(String(sv.get("ending", "")) == "C" and String(sv.get("step", "")) == "d5_end_c", "the save is marked finished with ending C")
	_check(String(sd.call("evaluate_ending", sv)) == "C", "the saved state evaluates to ending C")
	sd.call("reset_state")
	_check(not bool(sd.call("continue_story")) and not bool(sd.get("active")), "Continue refuses a finished save")
	# lair beats
	sd.call("reset_state")
	sd.set("active", true)
	sd.set("step", "d5_hack")
	var xf := Transform3D(Basis.IDENTITY, Vector3(3900.0, 0.0, -420.0))
	_check(not bool(sd.call("launch_lair_beat", "d5_gunfight", xf)), "launch_lair_beat only for the current beat")
	_check(bool(sd.call("launch_lair_beat", "d5_hack", xf)) and String(sd.get("last_nav")) == "lair:" + String(StoryMissions.LAIR_SCENES["basement"]),
		"launch_lair_beat navigates to the basement scene")
	_check(sd.get("spawn") is Transform3D and String((sd.call("read_save", TMP) as Dictionary).get("step", "")) == "d5_hack", "the save resumes beside the marker at d5_hack")
	sd.set("step", "d3_crates")
	_check(not bool(sd.call("launch_lair_beat", "d3_crates", xf)), "the yard is not a lair scene (FreeRoam)")
	sd.call("leave_lair")
	_check(String(sd.get("last_nav")) == "roam", "leave_lair goes back to story free roam")
	# old saves at the Phase B placeholders load (review fix: read_save validates the migrated step) and resume at the new
	# first beats; Chọn cảnh seeds their chapters
	var su: String = StoryChapters.unlocks_path
	var sc: String = StoryChapters.chapters_path
	StoryChapters.unlocks_path = ("user://test_story_director_unlocks_%d.cfg" % OS.get_process_id())
	StoryChapters.chapters_path = ("user://test_story_director_chapters_%d.cfg" % OS.get_process_id())
	for old2: Array in [["d2_wait", 2, "d2_chase"], ["d3_wait", 3, "d3_sneak"], ["d5_locked", 5, "d5_stealth"]]:
		for pth: String in [StoryChapters.unlocks_path, StoryChapters.chapters_path]:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(pth))
		var od: Dictionary = {"active": true, "day": int(old2[1]), "tod": "sunset", "step": String(old2[0]), "evidence": ["E1"],
			"choices": {}, "flags": {}, "protagonist": {"name": "Cũ"}, "texts": [], "objective": "", "spawn": null}
		var oc := ConfigFile.new()
		oc.set_value("story", "version", 1)
		oc.set_value("story", "data", var_to_str(od))
		oc.save(TMP)
		sd.call("reset_state")
		_check(not (sd.call("read_save", TMP) as Dictionary).is_empty(), "an old save at %s is a valid save" % String(old2[0]))
		_check(bool(sd.call("continue_story")) and String(sd.get("step")) == String(old2[2]) and String(sd.get("last_nav")) == "roam",
			"an old save at %s continues at %s" % [String(old2[0]), String(old2[2])])
		_check(String((sd.call("read_save", TMP) as Dictionary).get("step", "")) == String(old2[2]), "the migrated %s save is written back once" % String(old2[0]))
		_check(StoryChapters.is_beat_unlocked(String(old2[2])) and not StoryChapters.snapshot(String(old2[2])).is_empty(), "Chọn cảnh seeds %s from the old save" % String(old2[2]))
	for pth2: String in [StoryChapters.unlocks_path, StoryChapters.chapters_path]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(pth2))
	StoryChapters.unlocks_path = su
	StoryChapters.chapters_path = sc
	# optional sides
	sd.call("reset_state")
	sd.set("active", true)
	_check(bool(sd.call("side_available", StoryMissions.LEDGER_SIDE)) and bool(sd.call("grant_side", StoryMissions.LEDGER_SIDE)) and sd.call("has_evidence", "E3"), "E3: the ledger page under the bridge")
	_check(not bool(sd.call("side_available", StoryMissions.MANIFEST_SIDE)), "E4 needs every crate destroyed")
	(sd.get("flags") as Dictionary)["d3_all_crates"] = true
	_check(bool(sd.call("grant_side", StoryMissions.MANIFEST_SIDE)) and sd.call("has_evidence", "E4"), "E4: the manifest")
	sd.call("reset_state")


func _save_load() -> void:
	sd.set("spawn", Transform3D(Basis(Vector3.UP, 0.7), Vector3(12.5, 0.0, -40.25)))
	sd.call("save_game")
	var before: Dictionary = sd.call("to_dict")
	var sd2: Node = (load("res://scripts/story/StoryDirector.gd") as Script).new()
	sd2.set("save_path", TMP)
	_check(bool(sd2.call("load_game")), "load_game reads the temp save")
	var after: Dictionary = sd2.call("to_dict")
	_check(var_to_str(after) == var_to_str(before), "save -> load round trip keeps the state")
	_check(sd2.get("spawn") is Transform3D and (sd2.get("spawn") as Transform3D).origin.is_equal_approx(Vector3(12.5, 0.0, -40.25)), "spawn survives the save")
	_check(bool(sd2.get("active")) and int(sd2.get("day")) == 1, "loaded story is active on Day 1")
	sd2.free()
	_check(String(sd.call("fmt", "{name}")) == "Hoa Mai", "fmt after save")


func _guard() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("story", "version", 3)   # Wave 9: SAVE_VERSION is 2, version 1 migrates (tests/test_story_week.gd)
	cfg.set_value("story", "data", var_to_str({"step": "d0_wake"}))
	cfg.save(TMP)
	_check(sd.call("read_save", TMP).is_empty(), "a newer version is refused")
	cfg = ConfigFile.new()
	cfg.set_value("story", "version", 1)
	cfg.set_value("story", "data", "Vector3(1, 2")
	cfg.save(TMP)
	_check(sd.call("read_save", TMP).is_empty(), "unreadable data is refused")
	cfg = ConfigFile.new()
	cfg.set_value("story", "version", 1)
	cfg.set_value("story", "data", var_to_str({"step": "no_such_beat"}))
	cfg.save(TMP)
	_check(sd.call("read_save", TMP).is_empty(), "an unknown step is refused")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	_check(sd.call("read_save", TMP).is_empty() and not bool(sd.call("has_save")), "a missing file = no save")
	var sd3: Node = (load("res://scripts/story/StoryDirector.gd") as Script).new()
	sd3.call("from_dict", {"step": "d0_wake", "evidence": ["E1", "E1", "E9", "E7"]})
	_check(Array(sd3.get("evidence")) == ["E1", "E7"], "from_dict filters unknown and duplicate evidence")
	sd3.free()
	_check(sd.call("read_save", "user://story_save.cfg") is Dictionary, "default path readable without crashing")


func _night_events() -> void:
	RandomScares.shared_gap_s = 0.0   # the fake clock does not move the wall clock the shared gap runs on (tested at the end)
	RandomScares.last_any_msec = -100000000
	sd.call("reset_state")
	sd.set("active", true)
	sd.set("day", 1)
	sd.set("protagonist", {"name": "Tùng"})
	var fr := FakeRoam.new()
	var st := FakeStory.new()
	var wd := FakeWanted.new()
	fr.wanted = wd
	var ph := FakePhone.new()
	st.phone = ph
	var mapc := Control.new()
	mapc.visible = false
	fr.map_overlay = mapc
	root.add_child(ph)
	root.add_child(mapc)
	root.add_child(fr)
	root.add_child(st)
	root.add_child(wd)
	var ev := StoryNightEvents.new()
	ev.auto_tick = false
	ev.dry_run = true
	root.add_child(ev)
	ev.setup(fr, st, sd, 1234)
	_check(ev.eligible(), "night events: story night free roam on Day 1 is eligible")
	sd.set("day", 0)
	_check(not ev.eligible(), "night events: not on Day 0")
	sd.set("day", 1)
	fr.tod_preset = "morning"
	_check(not ev.eligible(), "night events: not by day")
	fr.tod_preset = "night"
	var blocker := Node.new()
	st.mission_node = blocker
	_check(not ev.eligible(), "night events: never during a mission")
	st.mission_node = null
	fr.cine_player = blocker
	_check(not ev.eligible(), "night events: never during a cinematic")
	fr.cine_player = null
	st.busy = true
	_check(not ev.eligible(), "night events: never while a beat runs")
	st.busy = false
	wd.stars = 1   # a police chase: the state stays "free", the stars count
	_check(not ev.eligible(), "night events: not during a police chase (1 star)")
	wd.stars = 0
	wd.state = "stamp"
	_check(not ev.eligible(), "night events: not while busted")
	wd.state = "free"
	ph.open = true
	_check(not ev.eligible(), "night events: not with the phone open")
	ph.open = false
	mapc.visible = true
	_check(not ev.eligible(), "night events: not with the map open")
	mapc.visible = false
	_check(ev.eligible(), "night events: eligible again")
	# cadence over 20 minutes of story night
	var times: Array[float] = []
	var t: float = 0.0
	ev.event_fired.connect(func(_k: String) -> void: times.append(ev.scare.clock))   # lambdas capture t by value
	while t < 1200.0:
		ev.advance(0.5)
		t += 0.5
	var min_gap: float = INF
	for i: int in range(1, times.size()):
		min_gap = minf(min_gap, times[i] - times[i - 1])
	print("  night events over 20 min: %d at %s" % [times.size(), str(times)])
	_check(not times.is_empty() and times[0] >= StoryNightEvents.FIRST_S.x and times[0] <= StoryNightEvents.FIRST_S.y + 1.0, "night events: the first one 45-90 s into the night (%s)" % str(times.slice(0, 1)))
	_check(times.size() >= 5 and times.size() <= 7 and min_gap >= StoryNightEvents.GAP_S, "night events: at most one per 3 minutes (%d, min gap %.0f s)" % [times.size(), min_gap])
	# a mission: nothing fires and its time does not count
	var n0: int = times.size()
	st.mission_node = blocker
	for i2: int in 1200:
		ev.advance(0.5)
		t += 0.5
	_check(times.size() == n0, "night events: none during a 10 min mission")
	st.mission_node = null
	var since_end: float = ev.since
	for i3: int in 100:
		ev.advance(0.5)
		t += 0.5
	_check(since_end < StoryNightEvents.GAP_S - 50.0 and (times.size() == n0 or ev.since < 50.0), "night events: mission time does not count towards the next one")
	# nothing right after a mission or a cinematic ends, even when the 3 minutes were already up before it
	ev.since = StoryNightEvents.GAP_S + 20.0
	var n1: int = times.size()
	fr.cine_player = blocker
	ev.advance(0.5)
	fr.cine_player = null
	for i8: int in 50:
		ev.advance(0.5)
		t += 0.5
	_check(times.size() == n1, "night events: none in the 25 s after a cinematic ends")
	# picks: the clone only while riding, the photo once per day
	var kinds: Dictionary = {}
	for i4: int in 400:
		kinds[ev.pick()] = true
	_check(not kinds.has("clone") and kinds.has("figure") and kinds.has("photo"), "night events: on foot a figure or the photo, never the clone (%s)" % str(kinds.keys()))
	fr.mounted = true
	var clones: int = 0
	for i5: int in 400:
		clones += int(ev.pick() == "clone")
	_check(clones > 30 and clones < 140, "night events: riding, now and then the clone in the headlight (%d of 400)" % clones)
	fr.mounted = false
	var texts0: int = (sd.get("texts") as Array).size()
	_check(ev._start("photo"), "night events: the photo text")
	var msgs: Array = sd.get("texts")
	_check(msgs.size() == texts0 + 1 and String(msgs.back()["from"]) == StoryNightEvents.PHOTO_FROM and String(msgs.back()["text"]).contains("Đẹp đấy Tùng."),
		"night events: Số lạ texts \"Đẹp đấy {name}.\" (%s)" % str(msgs.back()))
	var photo_again: bool = false
	for i6: int in 300:
		photo_again = photo_again or ev.pick() == "photo"
	_check(not photo_again, "night events: the photo only once per day")
	sd.set("day", 2)
	var photo_d2: bool = false
	for i7: int in 300:
		photo_d2 = photo_d2 or ev.pick() == "photo"
	_check(photo_d2, "night events: again on another day")
	var plain: bool = true
	for c: int in StoryNightEvents.PHOTO_TEXT.length():
		plain = plain and StoryNightEvents.PHOTO_TEXT.unicode_at(c) < 0x2000
	_check(plain, "night events: plain text")
	_check(StoryNightEvents.figure_should_vanish(24.0, 0.0, 1.0) and StoryNightEvents.figure_should_vanish(40.0, 0.7, 1.0)
		and StoryNightEvents.figure_should_vanish(40.0, 0.0, 41.0) and not StoryNightEvents.figure_should_vanish(40.0, 0.2, 5.0),
		"night events: the far figure goes within 25 m, when looked away from, or after 40 s")
	# a random scare just now: no night event on top of it (the shared gap)
	RandomScares.shared_gap_s = RandomScares.SHARED_GAP_S
	sd.set("day", 1)
	(sd.get("flags") as Dictionary).clear()
	ev.since = StoryNightEvents.GAP_S + 5.0
	ev.scare.last_fake_t = -INF
	RandomScares.mark_shared()
	var n2: int = times.size()
	for i9: int in 10:
		ev.advance(0.5)
	_check(times.size() == n2, "night events: none right after a random scare (they do not stack)")
	RandomScares.last_any_msec = -100000000
	for nd: Node in [ev, fr, st, wd, blocker, ph, mapc]:
		nd.free()
	sd.call("reset_state")


func _endings() -> void:
	var all7: Array = ["E1", "E2", "E3", "E4", "E5", "E6", "E7"]
	var ok: Dictionary = {"phuc": "cover", "zaman_offer": "refuse", "bribe": "refuse"}
	var s_ranks: Dictionary = {3: "S", 6: "S", 7: "S"}
	var cases: Array = [
		[{"evidence": all7, "choices": {"phuc": "cover", "zaman_offer": "accept", "bribe": "refuse"}}, "C"],
		[{"evidence": ["E1"], "choices": {"phuc": "report", "zaman_offer": "accept", "bribe": "take"}}, "C"],
		[{"evidence": ["E1", "E6", "E7"], "choices": ok}, "E"],
		[{"evidence": ["E1", "E6", "E7"], "choices": {"phuc": "report", "zaman_offer": "refuse", "bribe": "take"}}, "E"],
		[{"evidence": all7, "choices": {"phuc": "report", "zaman_offer": "refuse", "bribe": "refuse"}}, "B"],
		[{"evidence": ["E1", "E2", "E6", "E7"], "choices": {"phuc": "report", "zaman_offer": "refuse", "bribe": "take"}}, "B"],
		[{"evidence": ["E1", "E2", "E6", "E7"], "choices": ok}, "D"],
		[{"evidence": ["E1", "E2", "E3", "E5", "E6", "E7"], "choices": ok}, "D"],
		[{"evidence": all7, "choices": {"phuc": "cover", "zaman_offer": "refuse", "bribe": "take"}}, "D"],
		[{"evidence": all7, "choices": ok}, "A"],
		[{"evidence": all7, "choices": ok, "study_ranks": {3: "S", 6: "A", 7: "S"}}, "A"],
		[{"evidence": all7, "choices": ok, "study_ranks": s_ranks}, "A"],   # Wave 9: the S rule alone is the legacy one
		[{"evidence": all7, "choices": ok, "study_ranks": s_ranks, "legacy_f": true}, "F"],
		[{"evidence": all7, "choices": ok, "study_ranks": {"3": "S", "6": "S", "7": "S"}, "legacy_f": true}, "F"],
		[{"evidence": all7, "choices": ok, "week": {"slots": {}, "classes": [{"day": 1, "id": "vovinam", "level": 1, "rank": "S"}, {"day": 2, "id": "do_an", "level": 1, "rank": "S"}, {"day": 3, "id": "lop_hoc", "level": 1, "rank": "A"}, {"day": 4, "id": "can_tin", "level": 1, "rank": "A"}]}}, "F"],   # GPA 3,75
		[{"evidence": all7, "choices": {"phuc": "cover", "zaman_offer": "refuse", "bribe": "take"}, "week": {"slots": {}, "classes": [{"day": 1, "id": "vovinam", "level": 1, "rank": "S"}, {"day": 2, "id": "do_an", "level": 1, "rank": "S"}, {"day": 3, "id": "lop_hoc", "level": 1, "rank": "A"}, {"day": 4, "id": "can_tin", "level": 1, "rank": "A"}]}}, "D"],
		[{"evidence": all7, "choices": {"phuc": "cover", "zaman_offer": "refuse", "bribe": "take"}, "study_ranks": s_ranks}, "D"],
	]
	for c: Array in cases:
		var got: String = sd.call("evaluate_ending", c[0])
		_check(got == String(c[1]), "ending %s expected for %s, got %s" % [String(c[1]), str(c[0]), got])
	_ending_from_progress(all7, ok)


## Ending F in real play: the study ranks come from StageManager's saved best_stats (a temp progress file here),
## not only from flags.study_ranks. The owner's real progress (best_stats, wallet) is restored afterwards.
func _ending_from_progress(all7: Array, ok: Dictionary) -> void:
	var sm: Node = root.get_node_or_null("StageManager")
	_check(sm != null, "endings: StageManager autoload present")
	if sm == null:
		return
	var keep_best: Dictionary = (sm.get("best_stats") as Dictionary).duplicate(true)
	var keep_wallet: int = int(sm.get("wallet"))
	var tmp: String = "user://test_story_director_progress_%d.cfg" % OS.get_process_id()
	var ev: Array[String] = []
	for e: Variant in all7:
		ev.append(String(e))
	sd.set("evidence", ev)
	sd.set("choices", ok.duplicate())
	(sd.get("flags") as Dictionary).erase("study_ranks")
	(sd.get("flags") as Dictionary)["legacy_f_rule"] = true   # Wave 9: the S rule holds for a save from before the week
	var auto: Dictionary = {"ending": "auto"}
	for rank6: String in ["S", "A"]:
		var cfg := ConfigFile.new()
		for sid: int in [3, 6, 7]:
			cfg.set_value("stage_%d" % sid, "score", 900)
			cfg.set_value("stage_%d" % sid, "rank", rank6 if sid == 6 else "S")
			cfg.set_value("stage_%d" % sid, "wins", 1)
			cfg.set_value("stage_%d" % sid, "plays", 1)
		cfg.save(tmp)
		sm.call("load_progress", tmp)
		var want: String = "F" if rank6 == "S" else "A"
		var got: String = String(sd.call("resolve_ending", auto))
		_check(got == want, "endings: best_stats S/%s/S on 3/6/7 -> %s, got %s (study_ranks %s)" % [rank6, want, got, str(sd.call("study_ranks"))])
	# a stage played but never won does not count, and flags.study_ranks still merges on top
	(sm.get("best_stats") as Dictionary)[6] = {"score": 0, "rank": "S", "wins": 0, "plays": 3}
	_check(String(sd.call("resolve_ending", auto)) == "A", "endings: an unwon stage's rank does not count")
	(sd.get("flags") as Dictionary)["study_ranks"] = {"6": "S"}
	_check(String(sd.call("resolve_ending", auto)) == "F", "endings: flags.study_ranks merges over best_stats")
	(sd.get("flags") as Dictionary).erase("study_ranks")
	(sd.get("flags") as Dictionary).erase("legacy_f_rule")
	_check(String(sd.call("resolve_ending", auto)) == "A", "endings: without the legacy flag the S ranks alone are A")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	sm.set("best_stats", keep_best)
	sm.set("wallet", keep_wallet)
