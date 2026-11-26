# File: res://tests/test_classes.gd
# Headless test of the five classes (Wave 9 stream week, spec 7.1, 7.2, 7.3, 7.5; plan 2026-11-17-w9-week.md).
#   _statics: StoryClasses levels, reward ids and names, labels, Payouts.class_table and the tiết chính x1.5.
#   _explore: KHÁM PHÁ CAMPUS (the story inactive): launch_class sets StageManager.story_context (class, level,
#     max_level, practice_ok, no slot), StoryStage.in_story is false for it, a win through report_stage_result raises the
#     level, unlocks the reward, pays class_pay and no RANK_COINS, the card says VỀ CAMPUS; a repeat pays 30.
#   _story: a free beat: the pass spends the slot (the week, after_tod, the GPA line), Số lạ's text on Day 3, the card's
#     TỚI TỐI LUÔN (the night beat, the TỐI NGÀY 3 card), refusals (outside a free beat, the slot used), a fail keeps the
#     slot, Mr.T's text when the GPA passes 3,2, Ending F by the week and the legacy rule, f_rule_text, the day report.
#   _free_days: CHƠI TIẾP SAU KẾT: continue_free_days, the chip, classes without a slot, day -> night -> the next day.
#   world: KHÁM PHÁ CAMPUS keeps two hotspots (Màn 1, Màn 2) and has five class markers plus the night door, cyan blips
#     and pins, the home marker outside the spawn's keep-clear circle, the practice picker ([Q] / [E], [Enter], walking
#     off closes it); in the story the markers show in the free beat only, "Chỉ đường" (TodayPage) points the travel at
#     a class ("class:<id>"), the xe ôm card names it, the page's buttons are off while busy, the bed's sleep confirm
#     closes off the bed / under a cinematic / with the phone, the markers hide at night.
#   Fix round (review S1, S4, S9, extras): the card's retry rows restart a StageShell host in place, a hangout at night
#     on a free day keeps the night, Perks "class_pay" multiplies the pay, launch_class passes extra context keys.
# Run:  bash tools/gdtest.sh tests/test_classes.gd <LOG>
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")

var fails: Array[String] = []
var sd: Node
var sm: Node
var fr: Node
var sr: StoryRoam
var phase: int = 0
var frames: int = 0
var total: int = 0
## Seconds in the current phase (review S5: wait on a condition with a timeout, not on a frame count, for the 4 Hz ticks).
var waited: float = 0.0
var xf := Transform3D(Basis.IDENTITY, Vector3(12.0, 0.0, -7.0))


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  ✗ ", msg)
	return ok


func _initialize() -> void:
	print("--- TEST CLASSES ---")


## The headless parts (the first frame: the autoloads are in the tree by then).
func _parts() -> void:
	sd = root.get_node("StoryDirector")
	sm = root.get_node("StageManager")
	sd.set("save_path", TmpUser.file("classes_save.cfg"))
	sd.set("nav_enabled", false)
	StoryChapters.unlocks_path = TmpUser.file("classes_unlocks.cfg")
	Progress.path = TmpUser.file("classes_profile.cfg")
	Progress.reset_for_test()
	Progress.load_now()
	Progress.take_toasts()
	Perks.enabled = false
	print("  [part] statics")
	_statics()
	print("  [part] KHÁM PHÁ")
	_explore()
	print("  [part] story")
	_story()
	print("  [part] free days")
	_free_days()
	print("  [part] world")
	sd.call("reset_state")
	sd.set("nav_enabled", false)


func _end() -> bool:
	if sd:
		sd.call("reset_state")
		sd.set("save_path", "user://story_save.cfg")
		sd.set("nav_enabled", true)
	sm.set("story_context", {})
	Progress.path = Progress.PATH
	StoryChapters.unlocks_path = StoryChapters.UNLOCKS_PATH
	TmpUser.cleanup()
	if fails.is_empty():
		print("✅ SUCCESS: CLASSES (levels, rewards, pay, KHÁM PHÁ launch and card, the slot, GPA texts, ending F, free days, markers in the world, travel to a class)")
		quit(0)
	else:
		print("❌ FAILED: %d issues" % fails.size())
		quit(1)
	return true


## Spec 7.1 practice: in KHÁM PHÁ CAMPUS [E] at a class with a passed level opens the picker at the next level, [Q] / [E]
## move it within 1..next, [Enter] starts that level; walking off the marker closes it and its [Enter] starts nothing.
func _picker(cl: StoryClasses) -> void:
	var pl: ThirdPersonController = fr.get("player")
	var vm: Vector3 = (cl.markers["vovinam"] as Node3D).global_position
	pl.teleport(vm + Vector3(0.0, 0.2, 0.0), 0.0)
	_check(cl.launch("vovinam") and cl.picker_open() and cl.pick_level == 3 and sm.get("story_context").is_empty(), "a passed class opens the practice picker at the next level (%d)" % cl.pick_level)
	for i: int in range(3):
		cl._input(_key(KEY_Q))
	_check(cl.pick_level == 1 and cl.picker_label.text.contains("cấp 1/5 (ôn lại)"), "[Q] steps down to level 1: %s" % cl.picker_label.text)
	cl._input(_key(KEY_E))
	cl._input(_enter())
	var c: Dictionary = _ctx()
	_check(not cl.picker_open() and String(c.get("class", "")) == "vovinam" and int(c.get("level", 0)) == 2, "[Enter] starts the practice at level 2 (%s)" % str(c))
	sm.set("story_context", {})
	cl.launch("vovinam")
	pl.teleport(vm + Vector3(10.0, 0.2, 0.0), 0.0)
	cl._input(_enter())
	_check(not cl.picker_open() and _ctx().is_empty(), "off the marker the picker closes and starts nothing")
	_check(not cl.launch("nope") and not cl.picker_open(), "no picker for an unknown class")


## Review B1: the bed's sleep confirm closes when the player walks off, under a cinematic and with the phone open, and
## its [Enter] then sleeps nothing; at the bed [Enter] sleeps the slot away (the night beat).
func _sleep_confirm() -> void:
	var step: String = String(sd.get("step"))
	var bed: Vector2 = sr.marker_pos.get(step, Vector2.ZERO)
	var pl: ThirdPersonController = fr.get("player")
	pl.teleport(Vector3(bed.x, 0.2, bed.y), 0.0)
	_check(sr.start_marker(step) and sr.sleep_confirm_open(), "the bed asks before sleeping the slot away")
	pl.teleport(Vector3(bed.x + 10.0, 0.2, bed.y), 0.0)
	sr._input(_enter())
	_check(not sr.sleep_confirm_open() and String(sd.get("step")) == step and not bool(sd.call("slot_used")), "10 m from the bed, [Enter] sleeps nothing and the confirm closes")
	pl.teleport(Vector3(bed.x, 0.2, bed.y), 0.0)
	sr.start_marker(step)
	var dummy := CinePlayer.new()
	fr.set("cine_player", dummy)
	sr._input(_enter())   # the cinematic's skip key
	fr.set("cine_player", null)
	dummy.free()
	_check(not sr.sleep_confirm_open() and String(sd.get("step")) == step and not bool(sd.call("slot_used")), "[Enter] under a cinematic sleeps nothing")
	sr.start_marker(step)
	sr.phone.open()
	sr._input(_enter())
	sr.phone.close()
	_check(not sr.sleep_confirm_open() and String(sd.get("step")) == step and not bool(sd.call("slot_used")), "[Enter] with the phone open sleeps nothing")
	sr.start_marker(step)
	sr._update_active()
	_check(sr.sleep_confirm_open(), "the confirm stays open while the player stays at the bed")
	sr._input(_enter())
	_check(String(sd.get("step")) == "d3_sneak" and String(sd.call("slot_of", 3)) == "sleep", "at the bed [Enter] sleeps the slot away (%s)" % String(sd.call("slot_of", 3)))


func _enter() -> InputEventKey:
	return _key(KEY_ENTER)


func _key(code: Key) -> InputEventKey:
	var k := InputEventKey.new()
	k.physical_keycode = code
	k.keycode = code
	k.pressed = true
	return k


## A stage that restarts in place (StageShell's host with shell_retry(), Màn 3).
class FakeShellStage extends Node:
	var retries: int = 0

	func shell_retry() -> void:
		retries += 1


func _ctx() -> Dictionary:
	return sm.get("story_context")


func _report(stage: int, rank: String, won: bool = true, extra: Dictionary = {}) -> Dictionary:
	var r: Dictionary = {"result": "win" if won else "fail", "rank": rank, "score": 100}
	r.merge(extra)
	sm.call("report_stage_result", stage, r)
	return r


func _btn(id: String) -> Button:
	return (sd.get("result_buttons") as Dictionary).get(id)


## StoryDirector.class_card_actions as "Key LABEL" strings (stream class's StageShell card keys).
func _keys() -> Array[String]:
	var out: Array[String] = []
	for a: Dictionary in sd.call("class_card_actions", 0, {}):
		out.append("%s %s" % [String(a["key"]), String(a["label"])])
	return out


func _key_fn(key: String) -> Callable:
	for a: Dictionary in sd.call("class_card_actions", 0, {}):
		if String(a["key"]) == key:
			return a["fn"]
	return Callable()


func _to_free(n: int) -> void:
	sd.set("step", "d%d_call" % (n - 1) if n > 1 else "d0_intro")
	sd.call("complete_step", String(sd.get("step")))
	sd.call("complete_step", "d%d_morning" % n)


# ---------------------------------------------------------------------------
func _statics() -> void:
	StoryClasses.ensure()
	_check(StoryClasses.level_of("vovinam") == 0 and StoryClasses.next_level("vovinam") == 1, "a fresh profile plays level 1")
	_check(StoryClasses.reward_id("vovinam", 1) == "perk.vovinam_1" and StoryClasses.reward_id("do_an", 2) == "decor.do_an_2", "reward ids: perks on odd levels, room items on even")
	_check(StoryClasses.reward_name("lop_hoc", 1) == "Chuyên cần" and StoryClasses.reward_name("lop_hoc", 6) == "", "reward names")
	_check(StoryClasses.label_text("vovinam") == "VÕ ĐƯỜNG VOVINAM · cấp 1/5" and StoryClasses.label_text("do_an").ends_with(" · ở nhà"), "labels: %s" % StoryClasses.label_text("vovinam"))
	_check(StoryClasses.class_of_stage(4) == "vovinam" and StoryClasses.class_of_stage(7) == "coi_thi" and StoryClasses.class_of_stage(1) == "", "stage -> class")
	var t1: Dictionary = Payouts.class_table(1)
	_check(int(t1["C"]) == 75 and int(t1["B"]) == 75 and int(t1["A"]) == 100 and int(t1["S"]) == 125, "pay table level 1: %s" % str(t1))
	_check(int(Payouts.class_table(1, true)["S"]) == 188 and int(Payouts.class_table(3)["A"]) == 150, "tiết chính x1,5 and level 3")
	_check(StoryClasses.next_perk("vovinam", 2) == [3, "Phản đòn chuẩn"] and StoryClasses.next_perk("vovinam", 6).is_empty(), "the next perk")
	var rw: Dictionary = StoryClasses.reward("vovinam", 2)
	_check(String(rw.get("kind", "")) == "item" and String(rw.get("id", "")) == "decor.vovinam_2" and String(rw.get("name", "")) == StoryClasses.reward_name("vovinam", 2)
		and String(StoryClasses.reward("do_an", 3).get("kind", "")) == "perk" and StoryClasses.reward("do_an", 6).is_empty(), "the one reward table: StoryClasses.reward (%s)" % str(rw))
	Perks.enabled = true
	Perks.hold("test.class_pay", {"class_pay": 1.15})
	var tp: Dictionary = Payouts.class_table(1)
	Perks.release("test.class_pay")
	Perks.enabled = false
	_check(int(tp["S"]) == 144 and int(tp["A"]) == 115, "Perks class_pay (Linh rank 3) x1,15 on the class pay (%s)" % str(tp))
	var hub: Array = (sm.get("_rank_labels") as Dictionary).keys()
	hub.sort()
	var note: Node = (sm.get("modal_layer") as Node).find_child("HubClassesNote", true, false) if sm.get("modal_layer") else null
	_check(hub == [1, 2] and note != null, "the Campaign Hub lists Màn 1 and Màn 2 only, with the classes note (%s)" % str(hub))


func _explore() -> void:
	sd.call("reset_state")
	sd.set("nav_enabled", false)
	_check(bool(sd.call("launch_class", "vovinam", -1, xf)) and String(sd.get("last_nav")) == "stage:4", "KHÁM PHÁ: launch_class starts Màn 4 (%s)" % String(sd.get("last_nav")))
	var c: Dictionary = _ctx()
	_check(String(c.get("class", "")) == "vovinam" and int(c.get("level", 0)) == 1 and int(c.get("max_level", 0)) == 1
		and not bool(c.get("practice_ok", true)) and not bool(c.get("slot", true)) and not bool(c.get("story", true)), "the class context: %s" % str(c))
	_check(not StoryStage.in_story(4) and StoryStage.context_for(4).is_empty(), "a class is not a story beat for the stage")
	_check(not bool(sd.call("launch_class", "nope", -1, xf)), "an unknown class is refused")
	sd.set("class_result", {"id": "stale", "won": true})
	_check(bool(sd.call("launch_class", "vovinam", {"late": true, "free_misses": 1, "class": "nope"})), "launch_class(id, extras)")
	c = _ctx()
	_check(bool(c.get("late", false)) and int(c.get("free_misses", 0)) == 1 and String(c.get("class", "")) == "vovinam" and int(c.get("level", 0)) == 1
		and (sd.get("class_result") as Dictionary).is_empty(), "extras reach story_context without replacing its keys; the last result is cleared (%s)" % str(c))
	sd.call("launch_class", "vovinam", -1, xf)
	var w0: int = int(sm.get("wallet"))
	var r: Dictionary = _report(4, "A")
	_check(int(r.get("coins", -1)) == 100 and String(r.get("class", "")) == "vovinam", "the pass pays class_pay A level 1 = 100, no RANK_COINS (%s)" % str(r.get("coins")))
	_check(not r.has("story") and String(sm.call("result_banner_title", r)) == "QUA MÔN!", "a class result is not a story beat's: the stage headline")
	_check(_keys() == ["Enter VỀ CAMPUS", "R CHƠI LẠI"] and String(sd.call("gpa_line")) == "", "KHÁM PHÁ: the shell card's keys (%s), no GPA line" % str(_keys()))
	_check(int(sm.get("wallet")) - w0 == 100, "the wallet got exactly 100 (%d)" % (int(sm.get("wallet")) - w0))
	_check(Progress.level("class.vovinam") == 1 and Progress.has("perk.vovinam_1") and Progress.paid("class.vovinam_1") == "A", "level 1 passed, the perk unlocked, paid at A")
	var info: Dictionary = sd.get("class_result")
	_check(bool(info.get("won", false)) and bool(info.get("first", false)) and String(info.get("reward", "")) == "Lên đai", "the result info: %s" % str(info))
	var layer: CanvasLayer = sd.get("result_layer")
	_check(layer != null and layer.visible and String((sd.get("result_title") as Label).text) == "QUA LỚP!", "the class card is up")
	_check(not _btn("night").visible and _btn("more").visible and _btn("more").text == "VỀ CAMPUS" and not _btn("continue").visible, "KHÁM PHÁ: one button, VỀ CAMPUS")
	_check(String((sd.get("result_sub") as Label).text).begins_with("Vovinam cấp 1 · hạng A · +100 Cóc Vàng · mở \"Lên đai\""), "the card line: %s" % (sd.get("result_sub") as Label).text)
	sd.call("leave_class")
	_check(String(sd.get("last_nav")) == "roam" and _ctx().is_empty() and sm.get("roam_spawn") == xf and not layer.visible, "VỀ CAMPUS: free roam beside the class")
	# practice: the level passed can be played again; a repeat pays 30
	_check(bool(sd.call("launch_class", "vovinam", 1, xf)), "a repeat of level 1")
	c = _ctx()
	_check(int(c.get("level", 0)) == 1 and int(c.get("max_level", 0)) == 2 and bool(c.get("practice_ok", false)), "practice: level 1, max 2 (%s)" % str(c))
	r = _report(4, "A", true, {"shell": true})
	_check(int(r.get("coins", -1)) == 30 and Progress.level("class.vovinam") == 1, "the repeat pays 30 (%s), the level stays" % str(r.get("coins")))
	_check(not layer.visible and String((sd.get("class_result") as Dictionary).get("rank", "")) == "A", "a StageShell stage (result shell): no director card, the result kept for its keys")
	sd.call("leave_class")
	# a fail in KHÁM PHÁ: THỬ LẠI and VỀ CAMPUS, nothing paid
	sd.call("launch_class", "can_tin", -1, xf)
	r = _report(5, "C", false)
	_check(int(r.get("coins", -1)) == 0 and Progress.level("class.can_tin") == 0 and _btn("retry").visible and _btn("roam").visible and _btn("roam").text == "VỀ CAMPUS", "a fail: no pay, THỬ LẠI / VỀ CAMPUS")
	_check(String(sm.call("result_banner_title", r)) == "TRƯỢT MÔN" and _keys() == ["Enter THỬ LẠI", "V VỀ CAMPUS"], "a class fail reads TRƯỢT MÔN (not TOANG!), keys %s" % str(_keys()))
	_check(String(sd.call("class_fail_line")) == "Căn tin cấp 1 · chưa đạt.", "KHÁM PHÁ fail line: %s" % String(sd.call("class_fail_line")))
	var rows: Array = sd.call("class_card_actions", 5, r)
	_check(bool((rows[0] as Dictionary).get("retry", false)) and not bool((rows[1] as Dictionary).get("retry", false)), "the retry row is marked for StageShell")
	var fake := FakeShellStage.new()
	root.add_child(fake)
	_key_fn("Enter").call()
	_check(fake.retries == 1 and String(sd.get("last_nav")) == "retry_in_place" and String(_ctx().get("class", "")) == "can_tin", "THỬ LẠI restarts the stage in place, the context kept")
	fake.queue_free()   # (not free(): GameFX themes a new root child deferred)
	_key_fn("V").call()
	_check(String(sd.get("last_nav")) == "roam" and _ctx().is_empty(), "the fail's way back")


func _story() -> void:
	sd.call("reset_state")
	sd.set("nav_enabled", false)
	sd.call("new_story", {"name": "Lớp"})
	_to_free(3)
	_check(String(sd.get("step")) == "d3_free", "the story is at d3_free")
	_check(bool(sd.call("launch_class", "lop_hoc", -1, xf)), "a class in the free beat")
	var c: Dictionary = _ctx()
	_check(bool(c.get("slot", false)) and bool(c.get("story", false)) and String(c.get("beat", "")) == "d3_free" and sd.get("spawn") == xf, "the story context: the slot, the beat, the spawn")
	var r: Dictionary = _report(3, "S")
	_check(String(sd.call("slot_of", 3)) == "class:lop_hoc:1:S" and String(sd.get("tod")) == "sunset", "the pass spends slot 3 (%s), sunset" % String(sd.call("slot_of", 3)))
	_check(int(r.get("coins", -1)) == 188, "Day 3's tiết chính is Lớp học: x1,5 (%s)" % str(r.get("coins")))
	_check(int(sd.call("unread_count", "Số lạ")) >= 1, "Số lạ texts after a class on Day 3")
	_check(_btn("night").visible and _btn("night").text == "TỚI TỐI LUÔN" and _btn("more").visible and _btn("more").text == "ĐI CHƠI TIẾP", "the story card: TỚI TỐI LUÔN and ĐI CHƠI TIẾP")
	_check(String((sd.get("result_sub") as Label).text).contains("GPA tuần: 4,0 (1 buổi)"), "the GPA line: %s" % (sd.get("result_sub") as Label).text)
	_check(_keys() == ["Enter TỚI TỐI LUÔN", "V ĐI CHƠI TIẾP", "R CHƠI LẠI"] and String(sd.call("gpa_line")).contains("4,0"), "the shell card's keys on a story day (%s), the GPA line %s" % [str(_keys()), String(sd.call("gpa_line"))])
	_check(not bool(sd.call("launch_class", "vovinam", -1, xf)), "the slot is used: no second class today")
	sd.call("class_to_night")
	_check(String(sd.get("step")) == "d3_sneak" and String(sd.get("last_nav")) == "roam" and String(sd.call("take_time_card")) == "TỐI NGÀY 3", "TỚI TỐI LUÔN: the night beat, the TỐI NGÀY 3 card")
	_check(not bool(sd.call("launch_class", "vovinam", -1, xf)), "outside a free beat: refused")
	# Day 4: a fail keeps the slot; the noon button
	_to_free(4)
	sd.call("launch_class", "can_tin", -1, xf)
	_report(5, "B", false)
	_check(String(sd.call("slot_of", 4)) == "" and String(sd.get("step")) == "d4_free" and _btn("retry").visible, "a fail keeps the slot")
	_check(_keys() == ["Enter THỬ LẠI", "V VỀ THẾ GIỚI MỞ"], "a story fail's keys: %s" % str(_keys()))
	_check(String(sd.call("class_fail_line")).ends_with("Buổi ban ngày vẫn còn."), "a story fail with the slot unused: %s" % String(sd.call("class_fail_line")))
	sd.call("back_to_roam")
	sd.call("launch_class", "can_tin", -1, xf)
	_report(5, "A")
	_check(_btn("night").text == "TỚI TRƯA LUÔN" and String(sd.get("tod")) == "noon" and _keys()[0] == "Enter TỚI TRƯA LUÔN", "Day 4: TỚI TRƯA LUÔN, noon")
	_key_fn("V").call()
	_check(String(sd.get("step")) == "d4_free" and String(sd.get("last_nav")) == "roam", "ĐI CHƠI TIẾP: the free beat goes on")
	# Day 5: the GPA passes 3,2 -> Mr.T's text once
	sd.call("end_free_beat")
	_to_free(5)
	var w: Dictionary = sd.get("week")
	(w["classes"] as Array).append({"day": 2, "id": "do_an", "level": 1, "rank": "S"})   # S, A, S = 2,9: not yet
	var mr0: int = int(sd.call("unread_count", "Mr.T"))
	sd.call("launch_class", "coi_thi", -1, xf)
	_report(7, "S")
	_check(StoryWeek.passes(sd.get("week")) and bool((sd.get("flags") as Dictionary).get("gpa_text", false)) and int(sd.call("unread_count", "Mr.T")) == mr0 + 1,
		"the GPA passes 3,2: Mr.T's text (GPA %s)" % StoryWeek.fmt_gpa(StoryWeek.gpa(sd.get("week"))))
	# the day report of the calendar card
	_check(StoryWeek.day_report(sd.get("week"), 4) == "Hôm qua: Lớp học cấp 1 · hạng S\nBuổi học: 4/4 · GPA 3,9", "the day report: %s" % StoryWeek.day_report(sd.get("week"), 4).replace("\n", " | "))
	_check(StoryWeek.day_report(sd.get("week"), 1) == "", "no report on Day 1")
	# Ending F
	var st: Dictionary = {"evidence": StoryMissions.EVIDENCE_IDS.duplicate(), "choices": {"phuc": "cover", "zaman_offer": "refuse", "bribe": "refuse"}}
	_check(sd.call("evaluate_ending", st) == "A", "no week: A")
	st["week"] = sd.get("week")
	_check(sd.call("evaluate_ending", st) == "F", "the week's GPA 3,2+: F")
	st["week"] = StoryWeek.default_week()
	st["study_ranks"] = {3: "S", 6: "S", 7: "S"}
	_check(sd.call("evaluate_ending", st) == "A", "the old S rule alone: A")
	st["legacy_f"] = true
	_check(sd.call("evaluate_ending", st) == "F", "a save from before Wave 9 keeps the old rule: F")
	_check(String(sd.call("f_rule_text")) == "Kết F: đi học đủ 4 buổi trong tuần, GPA từ 3,2", "f_rule_text")
	var es: Dictionary = sd.call("ending_state")
	_check(es.has("week") and es.has("legacy_f") and not bool(es["legacy_f"]), "ending_state carries the week and legacy_f")


func _free_days() -> void:
	sd.call("finish_story", "A")
	_check(not bool(sd.get("active")) and bool(sd.call("has_finished_save")), "a finished save")
	_check(bool(sd.call("continue_free_days")) and String(sd.get("step")) == StoryMissions.FREE_DAY and bool(sd.get("active")), "CHƠI TIẾP SAU KẾT: the free day")
	_check(String(sd.call("day_chip_text")) == "NGÀY TỰ DO 1" and bool(sd.call("in_free_beat")) and String(sd.call("take_time_card")) == "NGÀY TỰ DO 1", "the chip and card NGÀY TỰ DO 1")
	_check(bool(sd.call("launch_class", "vovinam", -1, xf)) and not bool(_ctx().get("slot", true)), "a class on a free day uses no slot")
	_report(4, "B")
	_check(_btn("more").visible and not _btn("night").visible and _keys() == ["Enter ĐI CHƠI TIẾP", "R CHƠI LẠI"] and String(sd.call("gpa_line")) == "",
		"the free day's card: ĐI CHƠI TIẾP only (%s), no GPA line" % str(_keys()))
	sd.call("leave_class")
	_check(bool(sd.call("launch_class", "vovinam", -1, xf)), "another class the same free day")
	sd.call("leave_class")
	sd.call("end_free_beat")
	_check(String(sd.get("tod")) == "night" and String(sd.call("take_time_card")) == "TỐI NGÀY TỰ DO 1", "the free day's evening")
	_check(bool(sd.call("use_slot", "ally", "linh")) and String(sd.get("tod")) == "night", "a hangout at night on the free day keeps the night (%s)" % String(sd.get("tod")))
	_check(StoryRoam.bed_label(StoryMissions.FREE_DAY_BEAT, true) == "Đi ngủ (sang ngày tự do mới)", "the free day's night bed")
	sd.call("end_free_beat")
	_check(String(sd.get("tod")) == "morning" and int((sd.get("flags") as Dictionary).get("free_days", 0)) == 2 and String(sd.call("day_chip_text")) == "NGÀY TỰ DO 2", "the next free day")
	_check(String(sd.get("ending")) == "A", "the ending stays recorded")


# ---------------------------------------------------------------------------
func _next(p: int) -> void:
	phase = p
	frames = 0
	waited = 0.0


func _roam() -> void:
	fr = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate()
	fr.set("crowd_enabled", false)
	root.add_child(fr)


func _process(_d: float) -> bool:
	frames += 1
	total += 1
	waited += _d
	if total > 20000:
		_check(false, "timeout in phase %d" % phase)
		return _end()
	match phase:
		0:
			_parts()
			_roam()
			_next(1)
		1:
			if frames < 20:
				return false
			var hs: Array = fr.get("hotspots")
			_check(hs.size() == 2, "KHÁM PHÁ CAMPUS keeps two hotspots (Màn 1, Màn 2): %d" % hs.size())
			var cl: StoryClasses = fr.get("classes")
			if not _check(cl != null, "KHÁM PHÁ CAMPUS has its class markers"):
				return _end()
			_check(cl.markers.size() == 5 and cl.night_door != null and cl.shown, "five class markers and the atrium's night door")
			var vis: int = 0
			for m: Node3D in cl.markers.values():
				if m.visible:
					vis += 1
			_check(vis == 5 and not cl.night_door.visible, "by day all five show, the night door does not (%d)" % vis)
			_check(cl.blips().size() == 5 and cl.map_pins().size() == 5, "cyan blips and map pins")
			_check(((cl.markers["vovinam"] as Node3D).get_node("Title") as Label3D).text.begins_with("VÕ ĐƯỜNG VOVINAM · cấp 3/5"), "the label reads the next level (level 2 passed on the free day)")
			fr.call("set_time_of_day", "night")
			cl._refresh(false)
			_check(not (cl.markers["lop_hoc"] as Node3D).visible and cl.night_door.visible, "at night the atrium door is Đồ án")
			var rx: Transform3D = cl.return_xf("can_tin")
			_check(rx.origin.distance_to((cl.markers["can_tin"] as Node3D).global_position) < 9.0, "the return spot is beside the class")
			_check(not BE6Site.in_keep_clear((cl.markers["do_an"] as Node3D).global_position), "the home class marker stands outside the spawn's keep-clear circle")
			_check(cl._dir != null, "the class markers cache the director")
			fr.call("set_time_of_day", "morning")
			cl._refresh(false)
			_picker(cl)
			fr.queue_free()
			_next(2)
		2:
			if frames < 5:
				return false
			sd.call("new_story", {"name": "Lớp"})
			_to_free(3)
			_roam()
			sr = fr.get("story_roam")
			_next(3)
		3:
			var up: bool = sr != null and is_instance_valid(sr) and sr.classes != null and sr.classes.shown
			if frames < 20 or (not up and waited < 5.0):
				return false
			if not _check(sr != null and sr.classes != null, "the story roam has its classes"):
				return _end()
			_check(sr.classes.shown and sr.classes.markers.size() == 5 and sr.classes.night_door == null, "the free beat shows the five class markers")
			_check(fr.get("classes") == null and (fr.get("hotspots") as Array).is_empty(), "story mode: no KHÁM PHÁ markers, no hotspots")
			var list := VBoxContainer.new()
			root.add_child(list)
			TodayPage.build(list, sr.phone)
			_check(list.find_child("Guide_vovinam", true, false) != null and list.find_child("Ride_vovinam", true, false) != null
				and list.find_child("Home_do_an", true, false) != null and list.find_child("Sleep", true, false) != null, "the Hôm nay page lists the classes and sleep")
			var head: Label = list.get_child(0) as Label
			_check(head != null and head.text == "HÔM NAY · NGÀY 3 · CÒN 5 NGÀY", "the page head: %s" % (head.text if head else "-"))
			sr.busy = true
			var bl := VBoxContainer.new()
			root.add_child(bl)
			TodayPage.build(bl, sr.phone)
			var slb: Button = bl.find_child("Sleep", true, false) as Button
			var rdb: Button = bl.find_child("Ride_vovinam", true, false) as Button
			_check(slb != null and slb.disabled and rdb != null and rdb.disabled and bl.find_child("Blocked", true, false) != null, "busy: the page's Ngủ and xe ôm are off with the reason")
			TodayPage._sleep(sr.phone)
			_check(String(sd.get("step")) == "d3_free" and not bool(sd.call("slot_used")), "busy: the phone's Ngủ sleeps nothing")
			sr.busy = false
			bl.queue_free()
			(list.find_child("Guide_vovinam", true, false) as Button).pressed.emit()
			_check(sr.picked_class == "vovinam" and sr.picked_target == sr.classes.markers["vovinam"], "Chỉ đường picks the class")
			list.queue_free()
			sr.travel.tick()
			_check(sr.travel.target_id() == "class:vovinam" and sr.travel.target == "class:vovinam", "the travel targets the class (%s)" % sr.travel.target_id())
			var st: Dictionary = sr.travel.skip_state()
			_check(String(st.get("title", "")) == "Võ đường Vovinam" and not bool(st.get("bed", true)), "the xe ôm names the class: %s" % str(st.get("title")))
			_check(sr.travel.arrival_xf("class:vovinam").origin.distance_to((sr.classes.markers["vovinam"] as Node3D).global_position) < 9.0, "the trip ends beside the class")
			_check(sr.blips().size() >= 5 + 1, "the radar has the class blips with the bed")
			_sleep_confirm()
			_next(4)
		4:
			var hid: bool = String(sd.get("step")) == "d3_sneak" and not sr.classes.shown and sr.picked_class == ""
			if frames < 3 or (not hid and waited < 3.0):
				return false   # run_step after 0.05 s, StoryClasses' 4 Hz tick
			_check(hid, "at night the classes hide, the pick is cleared (after %.2f s)" % waited)
			_check(sr.time_card != null and sr.time_card.visible and sr.time_card.text == "TỐI NGÀY 3", "the TỐI NGÀY 3 card")
			_check(sr.travel.target_id() == "d3_sneak", "the travel is back on the mission marker")
			fr.queue_free()
			_next(5)
		5:
			if frames < 5:
				return false
			return _end()
	return false
