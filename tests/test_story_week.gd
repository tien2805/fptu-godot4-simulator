# File: res://tests/test_story_week.gd
# Headless test of the student week (Wave 9 stream week, spec 5 and 7.5; plan 2026-11-17-w9-week.md).
#   _migration: SAVE_VERSION 2; version 1 saves at a morning beat, a mission beat and a bed beat load, gain the default
#     `week` and flags.legacy_f_rule, and continue; a save of a newer version is refused and left alone; a version 2
#     round trip keeps `week`; an edited `week` cannot add junk.
#   _slots: the chain order of the six days; use_slot once per free beat only ("class", "ally", "sleep"), the time of day
#     moves to after_tod, a refused second use, complete_step on an unused slot records "sleep" (the sleeping bot), the
#     chip's second line.
#   _gpa: StoryWeek arithmetic (best four, a missing session counts 0, the 3.2 line), the tiết chính table.
#   world (FreeRoam in story mode): the free beat's bed marker ("Ngủ tới tối", no beam), the chip line, the sleep confirm
#     ([Esc] closes it without the pause menu, [Enter] sleeps), Day 4's "Ngủ tới trưa" and noon after a used slot.
# Run:  bash tools/gdtest.sh tests/test_story_week.gd <LOG>
extends SceneTree

var TMP: String = "user://test_story_week_save_%d.cfg" % OS.get_process_id()
var fails: Array[String] = []
var sd: Node
## The autoload (the world part): FreeRoam builds its StoryRoam from it.
var ad: Node
var fr: Node
var sr: StoryRoam
var phase: int = 0
var frames: int = 0
var total: int = 0


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  ✗ ", msg)
	return ok


func _initialize() -> void:
	print("--- TEST STORY WEEK ---")
	sd = (load("res://scripts/story/StoryDirector.gd") as Script).new()
	sd.name = "StoryDirectorWeekTest"
	root.add_child(sd)
	sd.set("save_path", TMP)
	sd.set("nav_enabled", false)
	_rm(TMP)
	_migration()
	_slots()
	_gpa()
	_rm(TMP)
	_rm(TMP + ".bak")
	sd.queue_free()
	ad = root.get_node("StoryDirector")
	ad.set("save_path", TMP)
	ad.set("nav_enabled", false)


func _end() -> bool:
	_rm(TMP)
	_rm(TMP + ".bak")
	if ad:
		ad.call("reset_state")
		ad.set("save_path", "user://story_save.cfg")
	if fails.is_empty():
		print("✅ SUCCESS: STORY WEEK (save version 2, v1 migration at morning / mission / bed beats, the week round trip, slots, GPA, the free beat in the world)")
		quit(0)
	else:
		print("❌ FAILED: %d issues" % fails.size())
		quit(1)
	return true


## Enters day n's morning beat on director d (from the previous day's call), as the night before would.
func _to_morning(d: Node, n: int) -> void:
	d.set("step", "d%d_call" % (n - 1) if n > 1 else "d0_intro")
	d.call("complete_step", String(d.get("step")))


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)


func _next(p: int) -> void:
	phase = p
	frames = 0


func _chip() -> String:
	var vh: ViceHUD = fr.get("vice_hud")
	return vh.day_label.text if ViceHUD.style_active() and vh else sr.day_label.text


func _process(_d: float) -> bool:
	frames += 1
	total += 1
	if total > 20000:
		_check(false, "timeout in phase %d" % phase)
		return _end()
	match phase:
		0:
			ad.call("new_story", {"name": "Tuần"})
			_to_morning(ad, 3)
			ad.call("complete_step", "d3_morning")
			_check(String(ad.get("step")) == "d3_free", "the story is at d3_free")
			fr = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate()
			fr.set("crowd_enabled", false)
			root.add_child(fr)
			sr = fr.get("story_roam")
			_next(1)
		1:
			if frames < 20:
				return false
			if not _check(sr != null, "story free roam has its StoryRoam"):
				return _end()
			_check(String(fr.get("tod_preset")) == "morning", "the free beat runs in the morning (%s)" % String(fr.get("tod_preset")))
			var mk: Node3D = sr.markers.get("d3_free")
			_check(mk != null and mk.get_node_or_null("Beam") == null, "the bed marker of the free beat, with no story beam")
			var tl: Label3D = mk.get_node_or_null("Title") as Label3D if mk else null
			_check(tl != null and tl.text == "Ngủ tới tối", "its label reads Ngủ tới tối (%s)" % (tl.text if tl else "-"))
			var chip: String = _chip()
			_check(chip.contains("NGÀY 3 · CÒN 5 NGÀY") and chip.contains("BAN NGÀY · Tối nay: Bến container"), "the day chip's two lines: %s" % chip.replace("\n", " | "))
			sr.active_marker = "d3_free"
			_check(sr.hint_text() == "[E] Ngủ tới tối", "the hint: %s" % sr.hint_text())
			_check(sr.start_marker("d3_free") and sr.sleep_confirm_open() and String(ad.get("step")) == "d3_free",
				"[E] with the slot unused asks first, the beat stays")
			_check(sr.sleep_confirm_label.text.begins_with("Buổi hôm nay chưa dùng. Ngủ tới tối luôn?"), "the confirm text: %s" % sr.sleep_confirm_label.text)
			_key(KEY_ESCAPE)
			_next(2)
		2:
			if frames < 3:
				return false
			var sm: Node = root.get_node("StageManager")
			_check(not sr.sleep_confirm_open() and not bool(sm.call("is_paused")) and String(ad.get("step")) == "d3_free",
				"[Esc] closes the confirm, not into the pause menu, the beat stays")
			sr.start_marker("d3_free")
			_key(KEY_ENTER)
			_next(3)
		3:
			if frames < 10:
				return false
			_check(String(ad.get("step")) == "d3_sneak" and String(fr.get("tod_preset")) == "night", "[Enter]: the slot is slept away, night, the yard mission")
			_check(String(ad.call("slot_of", 3)) == "sleep", "slot 3 = sleep")
			_check(sr.markers.has("d3_sneak") and (sr.markers["d3_sneak"] as Node).get_node_or_null("Beam") != null, "the night marker has its beam again")
			_check(not _chip().contains("Tối nay"), "at night the chip has one line again")
			_to_morning(ad, 4)
			ad.call("complete_step", "d4_morning")
			_next(4)
		4:
			if frames < 10:
				return false
			var mk4: Node3D = sr.markers.get("d4_free")
			var tl4: Label3D = mk4.get_node_or_null("Title") as Label3D if mk4 else null
			_check(tl4 != null and tl4.text == "Ngủ tới trưa", "Day 4: Ngủ tới trưa")
			_check(bool(ad.call("use_slot", "ally", "phuc", {})) and String(fr.get("tod_preset")) == "noon", "a hangout uses the slot: noon (%s)" % String(fr.get("tod_preset")))
			_check(_chip().contains("BUỔI TRƯA · Trưa nay: Căn tin"), "the chip after the slot: %s" % _chip().replace("\n", " | "))
			_check(not bool(ad.call("use_slot", "sleep")), "a used slot is refused")
			_check(sr.start_marker("d4_free") and not sr.sleep_confirm_open() and String(ad.get("step")) == "d4_canteen",
				"[E] with the slot used: no question, the canteen beat")
			fr.queue_free()
			_next(5)
		5:
			if frames < 5:
				return false
			return _end()
	return false


func _slots() -> void:
	sd.call("new_story", {"name": "Tuần"})
	var chain: Array[String] = []
	var cur: String = StoryMissions.first_beat()
	while cur != "" and chain.size() < 200:
		chain.append(cur)
		cur = String(StoryMissions.beat(cur).get("next", ""))
	var firsts: Dictionary = {1: "d1_stakeout", 2: "d2_chase", 3: "d3_sneak", 4: "d4_canteen", 5: "d5_stealth", 6: "d6_shop"}
	for n: int in firsts.keys():
		var i: int = chain.find("d%d_morning" % n)
		_check(i >= 0 and chain[i + 1] == "d%d_free" % n and chain[i + 2] == String(firsts[n]), "Day %d: morning, free, %s" % [n, String(firsts[n])])
	_check(chain.find("d0_free") < 0 and chain.find("d7_free") < 0, "no slot on Days 0 and 7")
	# outside a free beat nothing uses a slot
	_check(not bool(sd.call("use_slot", "sleep")) and String(sd.call("day_chip_line2")) == "", "no slot at d0_wake, no second chip line")
	_to_morning(sd, 2)
	_check(not bool(sd.call("use_slot", "ally", "phuc", {})), "no slot during the morning scene")
	sd.call("complete_step", "d2_morning")
	_check(String(sd.get("step")) == "d2_free" and bool(sd.call("in_free_beat")) and not bool(sd.call("slot_used")), "d2_free, the slot unused")
	_check(String(sd.call("day_chip_line2")) == "BAN NGÀY · Tối nay: Bầy Sói", "chip line 2: %s" % String(sd.call("day_chip_line2")))
	var used: Array = []
	sd.connect("slot_spent", func(dd: int, u: String) -> void: used.append([dd, u]))
	_check(not bool(sd.call("use_slot", "class", "nope", {"level": 1, "rank": "A"})) and not bool(sd.call("use_slot", "class", "vovinam", {"level": 1, "rank": "F"})),
		"an unknown class or a failing rank uses nothing")
	_check(bool(sd.call("use_slot", "class", "do_an", {"level": 2, "rank": "A"})), "a passed class uses the slot")
	var wk: Dictionary = sd.get("week")
	_check(String((wk["slots"] as Dictionary).get(2, "")) == "class:do_an:2:A" and (wk["classes"] as Array).size() == 1
		and String(((wk["classes"] as Array)[0] as Dictionary).get("id", "")) == "do_an", "week: slot 2 = class:do_an:2:A, one class")
	_check(String(sd.get("tod")) == "sunset" and used.size() == 1 and int(used[0][0]) == 2, "the time of day moves to after_tod (sunset), slot_spent fired")
	_check(String(sd.call("day_chip_line2")) == "BUỔI CHIỀU · Tối nay: Bầy Sói", "after the slot: %s" % String(sd.call("day_chip_line2")))
	_check(not bool(sd.call("use_slot", "ally", "phuc", {})) and not bool(sd.call("use_slot", "sleep")), "the slot is used once")
	var saved: Dictionary = sd.call("read_save", TMP)
	_check(String(((saved.get("week", {}) as Dictionary).get("slots", {}) as Dictionary).get(2, "")) == "class:do_an:2:A", "use_slot autosaves")
	_check(bool(sd.call("end_free_beat")) and String(sd.get("step")) == "d2_chase" and String(sd.get("tod")) == "night", "end_free_beat: the night mission")
	_check(not bool(sd.call("end_free_beat")), "end_free_beat outside a free beat does nothing")
	# the sleeping bot: complete_step on an unused slot records sleep
	_to_morning(sd, 3)
	sd.call("complete_step", "d3_morning")
	sd.call("complete_step", "d3_free")
	_check(String(sd.call("slot_of", 3)) == "sleep" and String(sd.get("step")) == "d3_sneak", "a bot that sleeps: slot 3 = sleep")
	# Day 4 is a morning only
	_to_morning(sd, 4)
	sd.call("complete_step", "d4_morning")
	_check(String(sd.call("day_chip_line2")) == "BUỔI SÁNG · Trưa nay: Căn tin", "Day 4 chip: %s" % String(sd.call("day_chip_line2")))
	_check(bool(sd.call("use_slot", "ally", "linh", {})) and String(sd.get("tod")) == "noon" and ((sd.get("week") as Dictionary)["hangouts"] as Array) == ["linh"],
		"a Day 4 hangout: noon, the hangout listed")
	sd.call("end_free_beat")
	_check(String(sd.get("step")) == "d4_canteen" and String(sd.get("tod")) == "noon", "Day 4: the canteen at noon")


func _gpa() -> void:
	var w: Dictionary = StoryWeek.default_week()
	_check(is_equal_approx(StoryWeek.gpa(w), 0.0) and StoryWeek.sessions(w) == 0 and not StoryWeek.passes(w), "an empty week: GPA 0")
	(w["classes"] as Array).append({"day": 1, "id": "vovinam", "level": 1, "rank": "S"})
	(w["classes"] as Array).append({"day": 2, "id": "do_an", "level": 1, "rank": "A"})
	_check(is_equal_approx(StoryWeek.gpa(w), 7.5 / 4.0) and is_equal_approx(StoryWeek.gpa_so_far(w), 3.75), "two classes: GPA 1.875 over four, 3.75 so far")
	(w["classes"] as Array).append({"day": 3, "id": "lop_hoc", "level": 1, "rank": "A"})
	(w["classes"] as Array).append({"day": 4, "id": "can_tin", "level": 1, "rank": "C"})
	_check(is_equal_approx(StoryWeek.gpa(w), (4.0 + 3.5 + 3.5 + 1.5) / 4.0) and not StoryWeek.passes(w), "S A A C: 3.125, under 3.2")
	(w["classes"] as Array).append({"day": 5, "id": "coi_thi", "level": 1, "rank": "B"})
	_check(is_equal_approx(StoryWeek.gpa(w), (4.0 + 3.5 + 3.5 + 2.5) / 4.0) and StoryWeek.passes(w), "the best four of five: S A A B = 3.375, a pass")
	var w2: Dictionary = StoryWeek.default_week()
	for r: String in ["A", "A", "A", "B"]:
		(w2["classes"] as Array).append({"day": 1, "id": "vovinam", "level": 1, "rank": r})
	_check(StoryWeek.passes(w2) and is_equal_approx(StoryWeek.gpa(w2), 3.25), "A A A B = 3.25: three of four at A or better pass")
	var w3: Dictionary = StoryWeek.default_week()
	for r3: String in ["S", "S", "S"]:
		(w3["classes"] as Array).append({"day": 1, "id": "vovinam", "level": 1, "rank": r3})
	_check(is_equal_approx(StoryWeek.gpa(w3), 3.0) and not StoryWeek.passes(w3), "three S and a missing session: 3.0, no pass")
	_check(StoryWeek.fmt_gpa(3.0) == "3,0" and StoryWeek.fmt_gpa(3.375) == "3,4", "GPA written with a comma (%s)" % StoryWeek.fmt_gpa(3.375))
	_check(StoryWeek.main_class(1) == "vovinam" and StoryWeek.main_class(2) == "do_an" and StoryWeek.main_class(3) == "lop_hoc"
		and StoryWeek.main_class(4) == "can_tin" and StoryWeek.main_class(5) == "coi_thi" and StoryWeek.is_main(6, "can_tin")
		and StoryWeek.main_class(7) == "" and not StoryWeek.is_main(1, "do_an"), "the tiết chính table")


func _rm(p: String) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _v1_save(step: String, day: int, tod: String, extra: Dictionary = {}) -> void:
	var d: Dictionary = {"active": true, "day": day, "tod": tod, "step": step, "evidence": ["E1", "E2"],
		"choices": {"phuc": "cover"}, "flags": {"d1_key": true}, "protagonist": {"name": "Cũ"},
		"texts": [{"from": "Phúc", "text": "hi", "day": day, "read": true}], "objective": "x", "spawn": null,
		"ending": "", "ranks": {"d1_chase": "A"}}
	d.merge(extra, true)
	var cfg := ConfigFile.new()
	cfg.set_value("story", "version", 1)
	cfg.set_value("story", "data", var_to_str(d))
	cfg.save(TMP)


func _migration() -> void:
	_check(int(sd.get("SAVE_VERSION")) == 2, "SAVE_VERSION is 2")
	# a version 1 save at a morning beat: it flows into the day's new free beat
	_v1_save("d2_morning", 2, "morning")
	var raw: Dictionary = sd.call("read_save", TMP)
	_check(not raw.is_empty() and raw.has("week") and bool((raw.get("flags", {}) as Dictionary).get("legacy_f_rule", false)),
		"read_save migrates a v1 save: the default week and flags.legacy_f_rule (%s)" % str(raw.keys()))
	_check(String(sd.call("take_save_notice")) == "", "a v1 save is no 'other version': no notice")
	_check(bool(sd.call("continue_story")) and String(sd.get("step")) == "d2_morning" and int(sd.get("day")) == 2, "v1 at d2_morning continues at d2_morning")
	var wk: Dictionary = sd.get("week")
	_check((wk.get("slots", null) is Dictionary) and (wk.get("classes", null) is Array) and (wk.get("hangouts", null) is Array)
		and wk.get("retake", null) is bool and int(wk.get("revive_day", 0)) == -1, "the default week: slots, classes, hangouts, retake, revive_day")
	_check(sd.call("has_evidence", "E2") and String(sd.call("choice_of", "phuc")) == "cover" and String((sd.get("ranks") as Dictionary).get("d1_chase", "")) == "A",
		"nothing else of the v1 save changes (evidence, choices, ranks)")
	sd.call("complete_step", "d2_morning")
	_check(String(sd.get("step")) == "d2_free" and String(sd.get("tod")) == "morning", "the migrated morning flows into d2_free")
	var saved: Dictionary = sd.call("read_save", TMP)
	_check(String(saved.get("step", "")) == "d2_free" and bool((saved.get("flags", {}) as Dictionary).get("legacy_f_rule", false)),
		"the next autosave is version 2 and keeps the legacy flag")
	var cf := ConfigFile.new()
	cf.load(TMP)
	_check(int(cf.get_value("story", "version", 0)) == 2, "the autosave writes version 2")
	# a version 1 save at a mission beat: no slot that day, the mission waits
	_v1_save("d3_sneak", 3, "night")
	_check(bool(sd.call("continue_story")) and String(sd.get("step")) == "d3_sneak" and String(sd.get("tod")) == "night",
		"v1 at d3_sneak continues at the mission, at night")
	_check(not ((sd.get("week") as Dictionary).get("slots", {}) as Dictionary).has(3), "the migrated mission day has no slot record")
	sd.call("complete_step", "d3_sneak")
	_check(String(sd.get("step")) == "d3_mannequins", "the mission chain goes on")
	# a version 1 save at a bed beat: the next day has its slot
	_v1_save("d4_bed", 4, "night")
	_check(bool(sd.call("continue_story")) and String(sd.get("step")) == "d4_bed", "v1 at d4_bed continues at the bed")
	sd.call("complete_step", "d4_bed")
	sd.call("complete_step", "d4_call")
	_check(String(sd.get("step")) == "d5_morning" and int(sd.get("day")) == 5, "the bed and the call: Day 5 morning")
	sd.call("complete_step", "d5_morning")
	_check(String(sd.get("step")) == "d5_free", "Day 5 has its daytime slot after a migrated bed")
	# an old placeholder step still migrates inside the version chain
	_v1_save("d2_wait", 2, "sunset")
	_check(bool(sd.call("continue_story")) and String(sd.get("step")) == "d2_chase", "a v1 save at d2_wait still resumes at d2_chase")
	# a newer version is refused and left alone, with the 'other version' notice
	var c3 := ConfigFile.new()
	c3.set_value("story", "version", 3)
	c3.set_value("story", "data", var_to_str({"step": "d0_wake"}))
	c3.save(TMP)
	var t3: String = FileAccess.get_file_as_string(TMP)
	_check((sd.call("read_save", TMP) as Dictionary).is_empty(), "a version 3 save is refused")
	var note: String = String(sd.call("take_save_notice"))
	_check(note.contains("v3") and FileAccess.get_file_as_string(TMP) == t3, "the v3 save: the other-version notice, the file untouched (%s)" % note.replace("\n", " | "))
	# a version 2 round trip keeps the week; an edited week cannot add junk
	sd.call("new_story", {"name": "Tuần"})
	var w: Dictionary = {"slots": {1: "class:vovinam:1:A", 2: "ally:phuc", 3: ""}, "classes": [{"day": 1, "id": "vovinam", "level": 1, "rank": "A"}],
		"hangouts": ["phuc"], "retake": true, "revive_day": 2}
	sd.set("week", w.duplicate(true))
	sd.call("save_game")
	var sd2: Node = (load("res://scripts/story/StoryDirector.gd") as Script).new()
	sd2.set("save_path", TMP)
	_check(bool(sd2.call("load_game")) and var_to_str(sd2.get("week")) == var_to_str(w), "save -> load keeps the week (%s)" % var_to_str(sd2.get("week")))
	_check(not bool((sd2.get("flags") as Dictionary).get("legacy_f_rule", false)), "a new story has no legacy flag")
	sd2.call("from_dict", {"step": "d2_free", "week": {"slots": {"2": "class:lop_hoc:1:B", "x": "y", 9: "sleep", 3: 7},
		"classes": [{"day": 2, "id": "lop_hoc", "level": 1, "rank": "B"}, {"day": 2, "id": "nope", "level": 1, "rank": "A"},
			{"day": 2, "id": "vovinam", "level": 1, "rank": "Z"}, "junk"], "hangouts": ["linh", 5], "retake": "yes", "revive_day": "2"}})
	var cw: Dictionary = sd2.get("week")
	_check(((cw["slots"] as Dictionary).size() == 1 and String((cw["slots"] as Dictionary).get(2, "")) == "class:lop_hoc:1:B"),
		"edited slots: only valid day keys 1-7 with String uses stay (%s)" % str(cw["slots"]))
	_check((cw["classes"] as Array).size() == 1 and (cw["hangouts"] as Array) == ["linh"] and not bool(cw["retake"]) and int(cw["revive_day"]) == -1,
		"edited classes / hangouts / retake / revive_day are cleaned (%s)" % var_to_str(cw))
	sd2.free()
