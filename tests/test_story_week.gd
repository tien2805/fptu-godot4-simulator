# File: res://tests/test_story_week.gd
# Headless test of the student week (Wave 9 stream week, spec 5 and 7.5; plan 2026-11-17-w9-week.md).
#   _migration: SAVE_VERSION 2; version 1 saves at a morning beat, a mission beat and a bed beat load, gain the default
#     `week` and flags.legacy_f_rule, and continue; a save of a newer version is refused and left alone; a version 2
#     round trip keeps `week`; an edited `week` cannot add junk.
# Run:  bash tools/gdtest.sh tests/test_story_week.gd <LOG>
extends SceneTree

var TMP: String = "user://test_story_week_save_%d.cfg" % OS.get_process_id()
var fails: Array[String] = []
var sd: Node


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
	_rm(TMP)
	_rm(TMP + ".bak")
	if fails.is_empty():
		print("✅ SUCCESS: STORY WEEK (save version 2, v1 migration at morning / mission / bed beats, the week round trip)")
		quit(0)
	else:
		print("❌ FAILED: %d issues" % fails.size())
		quit(1)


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
