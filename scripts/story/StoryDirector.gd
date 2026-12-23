# File: res://scripts/story/StoryDirector.gd
# Autoload "StoryDirector" (spec A2-D1, A2-D2): the state of the story "TOOL ĐEN" and its progression through the beats of
# StoryMissions; one save slot user://story_save.cfg (section [story]: version = 1, data = var_to_str(to_dict())).
# It never builds world content: StoryRoam (free roam) and the stages read it. No class_name (it would hide the autoload);
# class_name scripts reach it through StoryUtil / get_node_or_null("/root/StoryDirector").
# Flow: new_story() -> d0_wake ... ; complete_step(id) grants the beat's evidence, enters the next beat (its tod, objective,
# texts; a "day" beat advances the day and passes straight on) and autosaves. Stage beats: launch_stage_beat() sets
# StageManager.story_context and starts the stage; StageManager.report_stage_result forwards to on_stage_result().
# Phase B: horror beats run the Night Building as its own scene (launch_horror_beat -> on_horror_result: E5 only when the
# player was never caught); side markers grant their evidence once (grant_side); a beat's "flag" is set when it completes;
# old saves at dN_locked of a day that is now playable resume at the day's first beat (StoryMissions.migrate).
# Phase C: a choice tail follows its next_by_choice; lair beats run in a dedicated scene (launch_lair_beat -> the scene runs
# the consecutive lair beats -> leave_lair back to story free roam); an "ending" beat (ending C) marks the save finished
# when it completes (finish_story: ending = "C", the story stops, the main menu; Continue refuses a finished save, Chọn cảnh
# can still rewind it).
# Wave 3 ranks (plan 2026-10-30-w3-shared.md T9): `ranks` {beat id: best letter} is part of the save (old saves load with
# none); record_rank(id, letter) keeps only a better letter and mirrors it into the chapter unlock file (StoryChapters,
# which only grows); a loaded save's ranks are mirrored there too. StoryMission.finish records a ranked mission; the
# horror beat d4_escape (not a StoryMission) is ranked here from its catches only (its time cannot be measured across a
# Continue, so it is not a criterion); its card shows in StoryNightEscape (w5-complete).
# Wave 9 stream week (spec 5, 7.1, 7.5; plan 2026-11-17-w9-week.md): `week` (StoryWeek: the daytime slots, the classes
# passed in them, the hangouts) is part of the save; SAVE_VERSION 2, older versions go through migrate_dict (a chain:
# v1 -> v2 adds the default week and flags.legacy_f_rule), a newer one is refused. A "free" beat (the daytime slot) ends
# with end_free_beat; use_slot records its one use; launch_class / on_class_result run a class (StoryClasses).
extends Node

const GameFXScript: Script = preload("res://scripts/GameFX.gd")

signal day_changed(day: int)
signal evidence_added(id: String)
signal objective_changed(text: String)
signal text_received(msg: Dictionary)
signal step_changed(step: String)
## Wave 9: the day's daytime slot was used (use: "class:<id>:<level>:<rank>", "ally:<id>" or "sleep").
signal slot_spent(day: int, use: String)

const SAVE_PATH: String = "user://story_save.cfg"
const SAVE_VERSION: int = 2
const CREATOR_SCENE: String = "res://scenes/story/CharacterCreator.tscn"
const DAYS: int = 7
const NAME_MAX: int = 16

# ----- state (to_dict / from_dict) -----
var active: bool = false
var day: int = 0
var tod: String = "morning"
var step: String = ""
var evidence: Array[String] = []
var choices: Dictionary = {"phuc": "", "zaman_offer": "", "bribe": ""}
var flags: Dictionary = {}
var protagonist: Dictionary = {}
var texts: Array[Dictionary] = []
var objective: String = ""
var spawn: Variant = null
## Phase C: "" while the story runs, else the ending it finished on ("C").
var ending: String = ""
## Wave 3: the best rank per ranked beat {beat id: "S" | "A" | "B" | "C"}.
var ranks: Dictionary = {}
## W11 story2 (review B1): which story this is. Made by new_story, kept in the save and in the "before rewind" backup, so a
## backup of another story is never offered. A save from before it gets the one StoryChapters.story_id_of works out.
var story_id: String = ""
## Wave 9: the student week (StoryWeek.default_week shape): slots per day, classes passed in a slot, hangouts.
var week: Dictionary = StoryWeek.default_week()

# ----- runtime -----
## Save file (tests point it at a temp file).
var save_path: String = SAVE_PATH
## false (tests): navigation is recorded in last_nav instead of changing scenes.
var nav_enabled: bool = true
var last_nav: String = ""
var saves: int = 0
## StoryRoam of the current free roam (weak): asked for the player's spot when leaving for the main menu.
var _roam: WeakRef = null
## from_dict moved an old save's step (StoryMissions.migrate); load_game saves the migrated state once.
var migrated: bool = false
var result_layer: CanvasLayer
var result_title: Label
## Wave 9: the class card's line under the title (hidden on a story beat's card).
var result_sub: Label
var result_buttons: Dictionary = {}
## w8-world: the Cóc Vàng the last record_rank paid (0 = nothing new); a rank card may show it.
var last_pay: int = 0
## w8-world (spec 4.2): the completion percentage when the running stage beat was launched (-1: none); the win banner
## shows "Uy tín +N %" only when the result raised it.
var pct_at_launch: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Feats.register_groups()   # W11 story2: the ledger row "Thành tích nhiệm vụ"


# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------
func reset_state() -> void:
	active = false
	day = 0
	tod = "morning"
	step = ""
	evidence = []
	choices = {"phuc": "", "zaman_offer": "", "bribe": ""}
	flags = {}
	protagonist = {}
	texts = []
	objective = ""
	spawn = null
	ending = ""
	ranks = {}
	story_id = ""
	week = StoryWeek.default_week()


## Starts a new story with the creator's protagonist {female, name, variant, hair_style, hair_color, skin}; autosaves.
func new_story(p: Dictionary) -> void:
	StoryChapters.retire_backup()   # review B1: the old story's "before rewind" backup goes to the dated folder
	reset_state()
	story_id = StoryChapters.new_story_id()
	protagonist = p.duplicate(true)
	protagonist["name"] = clean_name(String(p.get("name", "")))
	active = true
	_enter(StoryMissions.first_beat())
	save_game()


static func clean_name(text: String) -> String:
	var s: String = text.strip_edges()
	if s == "":
		return StoryUtil.DEFAULT_NAME
	return s.substr(0, NAME_MAX).strip_edges()


func display_name() -> String:
	var n: String = String(protagonist.get("name", ""))
	return n if n != "" else StoryUtil.DEFAULT_NAME


func fmt(text: String) -> String:
	return text.replace("{name}", display_name())


## CharacterBuilder opts of the protagonist (story spec 3.1: preset "player" = orange FPT polo, jeans, white sneakers,
## black backpack; the creator only picks sex, face, hair and skin).
func protagonist_opts() -> Dictionary:
	return StoryUtil.builder_opts(protagonist)


func beat() -> Dictionary:
	return StoryMissions.beat(step)


func set_step(id: String) -> void:
	if id == step:
		return
	step = id
	step_changed.emit(id)


## Finishes beat `id` (ignored unless it is the current step): grants its evidence, enters the next beat, autosaves.
## A free beat (the daytime slot) whose slot was never used records "sleep" first (the bed, or a bot that sleeps).
func complete_step(id: String) -> bool:
	if id != step or id == "":
		return false
	var b: Dictionary = StoryMissions.beat(id)
	if String(b.get("kind", "")) == "free" and not slot_used():
		_record_use("sleep", "sleep", "", {})
	if b.has("evidence"):
		add_evidence(String(b["evidence"]))
	if b.has("flag"):
		flags[String(b["flag"])] = true
	var nxt: String = next_of(b)
	if nxt != "":
		_enter(nxt)
	elif b.has("ending"):
		finish_story(resolve_ending(b))
		return true
	save_game()
	return true


## The beat after b: its next_by_choice branch for the recorded choice (Phase C choice 2), else "next".
func next_of(b: Dictionary) -> String:
	var by: Dictionary = b.get("next_by_choice", {})
	if not by.is_empty():
		var key: String = choice_of(String(by.get("id", "")))
		if key != "" and key != "id" and by.has(key):
			return String(by[key])
	return String(b.get("next", ""))


## The story ends on `which` (ending C, story spec section 6): the save is marked finished (TIẾP TỤC hides it, Chọn cảnh
## can still rewind), the story stops, the main menu.
func finish_story(which: String) -> void:
	ending = which
	flags["ending"] = which
	spawn = null
	StoryChapters.record_ending(which)   # w4-endings: the ending gallery (Chọn cảnh, KẾT THÚC)
	save_game()
	active = false
	hide_result()
	var sm: Node = _sm()
	if sm:
		sm.set("story_context", {})
	_nav("menu")


## Makes `id` the current beat: tod, objective, texts; a "day" beat advances the day, autosaves and enters its next beat.
func _enter(id: String) -> void:
	var b: Dictionary = StoryMissions.beat(id)
	if b.is_empty():
		push_error("StoryDirector: unknown beat %s" % id)
		return
	if b.has("tod"):
		tod = String(b["tod"])
	var is_day: bool = String(b["kind"]) == "day"
	if is_day:
		advance_day(int(b["day"]))   # before the texts: they are stamped with the new day (review A2-R1)
	for t: Array in b.get("texts", []):
		add_text(String(t[0]), String(t[1]))
	if b.has("objective"):
		set_objective(fmt(String(b["objective"])))
	set_step(id)
	StoryChapters.on_enter(self, id)   # chapter select: the beat is reached, a replayable beat keeps its start state
	if is_day:
		_enter(String(b["next"]))   # no save of the transient "day" step: complete_step saves the next beat


func advance_day(to_day: int = -1) -> void:
	var d: int = to_day if to_day >= 0 else day + 1
	d = clampi(d, 0, DAYS)
	if d == day:
		return
	day = d
	_read_old_days()
	day_changed.emit(day)


## Texts of the previous days count as read: the badge only counts today's unread (an old text never reads as today's).
func _read_old_days() -> void:
	for m: Dictionary in texts:
		if int(m.get("day", 0)) < day:
			m["read"] = true


func add_evidence(id: String) -> void:
	if id in evidence or not (id in StoryMissions.EVIDENCE_IDS):
		return
	evidence.append(id)
	evidence_added.emit(id)


func has_evidence(id: String) -> bool:
	return id in evidence


func add_text(from: String, text: String) -> void:
	text = StoryVariants.text(step, from, text, choices, self)   # w9-hearing: choices the world remembers (spec 17.6)
	var msg: Dictionary = {"from": from, "text": fmt(text), "day": day, "read": false}
	texts.append(msg)
	text_received.emit(msg)


func unread_count(from: String = "") -> int:
	var n: int = 0
	for m: Dictionary in texts:
		if not bool(m["read"]) and (from == "" or String(m["from"]) == from):
			n += 1
	return n


func mark_read(from: String = "") -> void:
	for m: Dictionary in texts:
		if from == "" or String(m["from"]) == from:
			m["read"] = true


func set_objective(text: String) -> void:
	if text == objective:
		return
	objective = text
	objective_changed.emit(text)


## Days left before the hearing: Day 1 -> 7 ... Day 7 -> 1 (Day 0 -> 8: the countdown starts on Day 1).
func days_left() -> int:
	return DAYS + 1 - day


func day_chip_text() -> String:
	if step == StoryMissions.FREE_DAY:
		return "NGÀY TỰ DO %d" % maxi(int(flags.get("free_days", 1)), 1)
	if day <= 0:
		return "NGÀY 0 · THI EOS"
	return "NGÀY %d · CÒN %d NGÀY" % [day, days_left()]


## Wave 9 (spec 5.1): the chip's second line during a free beat, "BAN NGÀY · Tối nay: Bến container" (Day 4: "BUỔI SÁNG
## · Trưa nay: Căn tin"; after the slot: "BUỔI CHIỀU"); "" outside a free beat.
func day_chip_line2() -> String:
	var b: Dictionary = beat()
	if String(b.get("kind", "")) != "free":
		return ""
	var noon: bool = String(b.get("after_tod", "")) == "noon"
	var part: String = ("BUỔI SÁNG" if noon else "BAN NGÀY") if not slot_used() else ("BUỔI TRƯA" if noon else "BUỔI CHIỀU")
	var tonight: String = String(b.get("tonight", ""))
	if tonight == "":
		return part
	return "%s · %s: %s" % [part, "Trưa nay" if noon else "Tối nay", tonight]


# ---------------------------------------------------------------------------
# Wave 9: the daytime slot (spec 5.3)
# ---------------------------------------------------------------------------
const T_SLOT_USED: String = "Hôm nay đã dùng buổi ban ngày rồi"


func in_free_beat() -> bool:
	if not active:
		return false
	if step == StoryMissions.FREE_DAY:
		return true   # (no beat() copy of the synthetic beat: StoryClasses asks at 4 Hz)
	return String(beat().get("kind", "")) == "free"


## The use of day n's slot ("" = unused); on a free day after an ending, today's free_slot.
func slot_of(n: int = -1) -> String:
	if step == StoryMissions.FREE_DAY and (n < 0 or n == day):
		return String(flags.get("free_slot", ""))
	var v: Variant = (week.get("slots", {}) as Dictionary).get(day if n < 0 else n, "")
	return String(v) if v is String else ""


## true when today's slot is spent (a class passed, a hangout, or sleep).
func slot_used() -> bool:
	return slot_of() != ""


## Records the day's one use of the slot (spec 5.3): kind "class" (id, info {"level", "rank"}), "ally" (id) or "sleep".
## Only during a free beat and only once a day ("Hôm nay đã dùng buổi ban ngày rồi" is the caller's line). The time of day
## moves on to the beat's after_tod; autosaves. false when refused.
func use_slot(kind: String, id: String = "", info: Dictionary = {}) -> bool:
	if not in_free_beat() or slot_used():
		return false
	var use: String = ""
	match kind:
		"class":
			if not (id in StoryWeek.CLASS_IDS) or not StoryWeek.POINTS.has(String(info.get("rank", ""))):
				return false
			use = StoryWeek.class_use(id, clampi(int(info.get("level", 1)), 1, StoryWeek.MAX_LEVEL), String(info["rank"]))
		"ally":
			if id == "":
				return false
			use = "ally:" + id
		"sleep":
			use = "sleep"
		_:
			return false
	_record_use(kind, use, id, info)
	save_game()
	return true


func _record_use(kind: String, use: String, id: String, info: Dictionary) -> void:
	var b: Dictionary = beat()
	if step == StoryMissions.FREE_DAY:
		flags["free_slot"] = use   # a free day after an ending: no GPA, the week of the finished run stays as it was
	else:
		(week["slots"] as Dictionary)[day] = use
		if kind == "class":
			(week["classes"] as Array).append({"day": day, "id": id, "level": clampi(int(info.get("level", 1)), 1, StoryWeek.MAX_LEVEL),
				"rank": String(info.get("rank", "C"))})
		elif kind == "ally" and not (week["hangouts"] as Array).has(id):
			(week["hangouts"] as Array).append(id)
	if b.has("after_tod") and tod == String(b.get("tod", tod)):
		tod = String(b["after_tod"])   # review S4: forward from the beat's start only (a free day's night stays night)
	slot_spent.emit(day, use)


## Ends the free beat (spec 5.3): the bed marker, "Chờ tới tối" in the phone and "TỚI TỐI LUÔN" call it. The player
## stays where they stand. An unused slot is recorded as "sleep". false outside a free beat.
func end_free_beat() -> bool:
	if not in_free_beat():
		return false
	if step == StoryMissions.FREE_DAY:
		return _advance_free_day()
	var noon: bool = String(beat().get("after_tod", "")) == "noon"
	time_card = ("TRƯA NGÀY %d" if noon else "TỐI NGÀY %d") % day
	return complete_step(step)


## A free day after an ending (spec 5.6): its daytime ends at night, its night at the next free day ("NGÀY TỰ DO N",
## the slot free again). The roam follows through slot_spent (the time of day) and the step's refresh.
func _advance_free_day() -> bool:
	var n: int = maxi(int(flags.get("free_days", 1)), 1)
	if tod != "night":
		tod = "night"
		time_card = "TỐI NGÀY TỰ DO %d" % n
	else:
		n += 1
		flags["free_days"] = n
		flags["free_slot"] = ""
		tod = "morning"
		time_card = "NGÀY TỰ DO %d" % n
	save_game()
	slot_spent.emit(day, "")
	step_changed.emit(step)
	return true


## Main menu "CHƠI TIẾP SAU KẾT" (spec 5.6): a finished save goes on as free days (StoryMissions.FREE_DAY): no missions,
## the classes, the friends and the side jobs; the ending stays recorded (the gallery, the save's flags). false without
## a finished save.
func continue_free_days() -> bool:
	var d: Dictionary = read_save(save_path)
	if save_ending(d) == "":
		return false
	from_dict(d)
	if step != StoryMissions.FREE_DAY:
		var n: int = int(flags.get("free_days", 0)) + 1
		flags["free_days"] = n
		flags["free_slot"] = ""
		step = StoryMissions.FREE_DAY
		tod = "morning"
		spawn = null
		objective = fmt(String(StoryMissions.FREE_DAY_BEAT["objective"]))
		time_card = "NGÀY TỰ DO %d" % n
	active = true
	save_game()
	enter_roam()
	return true


## true when the save holds a finished story (the menu's "CHƠI TIẾP SAU KẾT").
func has_finished_save() -> bool:
	return save_ending(read_save(save_path)) != ""


## The ending a save's data recorded ("" = not finished): flags.ending, else the top-level ending.
static func save_ending(d: Dictionary) -> String:
	if d.is_empty():
		return ""
	var e: String = String((d.get("flags", {}) as Dictionary).get("ending", ""))
	return e if e != "" else String(d.get("ending", ""))


# ---------------------------------------------------------------------------
# Wave 9: the classes (spec 7.1, 7.2)
# ---------------------------------------------------------------------------
const T_CLASS_PASS: String = "QUA LỚP!"
const T_CLASS_FAIL: String = "CHƯA QUA"
const T_CLASS_LINE: String = "%s cấp %d · hạng %s"
const T_CLASS_PAY: String = " · +%d Cóc Vàng"
const T_CLASS_REWARD: String = " · mở \"%s\""
const T_CLASS_GPA: String = "GPA tuần: %s (%d buổi)"
const T_CLASS_FAIL_LINE: String = "%s cấp %d · chưa đạt. Buổi ban ngày vẫn còn."
const T_CLASS_FAIL_FREE: String = "%s cấp %d · chưa đạt."
const T_TO_NIGHT: String = "TỚI TỐI LUÔN"
const T_TO_NOON: String = "TỚI TRƯA LUÔN"
const T_RETRY: String = "THỬ LẠI"
const T_REPLAY: String = "CHƠI LẠI"
const T_ROAM_BACK: String = "VỀ THẾ GIỚI MỞ"
const T_MORE: String = "ĐI CHƠI TIẾP"
const T_BACK_CAMPUS: String = "VỀ CAMPUS"
const T_GPA_PASS_TEXT: String = "Bảng điểm đẹp đó em. Giữ vậy tới phiên họp là thầy đề xuất học bổng."
const T_STUDY_TEXT: String = "Học hành chăm chỉ nhỉ. Còn %d ngày."
## The Số lạ text after a class on these days (spec 7.5).
const STUDY_TEXT_DAYS: Array[int] = [3, 5]
## The last class result for the card and the tests: {"id", "level", "rank", "won", "pay", "reward", "slot", "first"}.
var class_result: Dictionary = {}
## Wave 9: the card the roam shows once when a free beat ends ("TỐI NGÀY 3", "TRƯA NGÀY 4"; "" = none). StoryRoam takes it.
var time_card: String = ""


## The time card StoryRoam shows once ("" = none); clears it.
func take_time_card() -> String:
	var t: String = time_card
	time_card = ""
	return t


## Starts class `id` (StoryClasses) at `level` (-1: the next level, min(level + 1, 5); a lower level is practice when
## the class has a passed level) from story free roam during a free beat, or from KHÁM PHÁ CAMPUS (the story inactive).
## xf: the return spot beside the class marker (after a win and a fail). StageManager.story_context gets
## {"class", "level", "max_level", "practice_ok", "stage", "beat", "slot", "story", "win_xf", "fail_xf", "name", "opts",
## "replay"}; "slot" = the class uses today's daytime slot (a story day with the slot unused). Stages read "class" and
## "level" (StageShell.level()); StoryStage.in_story is false for a class. extras: more context keys for the stage (stream
## dojo's "free_misses" and "late", read by StageShell.free_misses() / late()); they never replace the keys above.
## launch_class(id, extras) works too. A story weekday always plays the next level (practice of a passed level is for
## KHÁM PHÁ CAMPUS and the free days, spec 7.1). false when refused.
func launch_class(id: String, level: Variant = -1, xf: Variant = null, extras: Dictionary = {}) -> bool:
	if level is Dictionary:
		extras = level
		level = -1
	if not (id in StoryWeek.CLASS_IDS):
		return false
	var story: bool = active
	if story and not in_free_beat():
		return false
	var free_day: bool = step == StoryMissions.FREE_DAY
	if story and not free_day and slot_used():
		return false
	var top: int = StoryClasses.next_level(id)
	var want: int = int(level) if (level is int or level is float) else -1
	var lv: int = top if want < 1 or (story and not free_day) else clampi(want, 1, top)
	var stage: int = StoryClasses.stage_of(id)
	var ctx: Dictionary = {"class": id, "level": lv, "max_level": top, "practice_ok": StoryClasses.level_of(id) >= 1,
		"stage": stage, "beat": step if story else "", "slot": story and not free_day, "story": story,
		"win_xf": xf, "fail_xf": xf, "name": display_name() if story else "", "opts": protagonist_opts() if story else {},
		"replay": ""}
	ctx.merge(extras, false)
	class_result = {}   # (a report that does not match this class gets no stale buttons)
	if story and xf is Transform3D:
		spawn = xf
	var sm: Node = _sm()
	if sm:
		sm.set("story_context", ctx)
		sm.set("roam_spawn", xf if xf is Transform3D else null)
	pct_at_launch = ProfilePage.percent()
	if story:
		save_game()
	_nav("stage:%d" % stage)
	return true


## StageManager.report_stage_result forwards here while story_context names a class (no RANK_COINS for a class): a pass
## (a win with a rank letter) raises the class level (Progress "class.<id>"), unlocks the level's reward, pays
## Payouts.class_pay (x1.5 on the day's tiết chính), spends the daytime slot on a story day (the week's GPA) and
## autosaves; the result gets "class" and "coins" (the card's +N line), never "story" (a class fail reads "TRƯỢT MÔN" /
## "BỊ BẮT", not the story's "TOANG!"). A stage on stream class's StageShell (result "shell") shows StageShell's rank card,
## whose keys come from class_card_actions and whose GPA line from gpa_line(); any other stage gets the director's class
## card in place of its own buttons.
func on_class_result(stage_id: int, result: Dictionary) -> void:
	var sm: Node = _sm()
	var ctx: Dictionary = sm.get("story_context") if sm else {}
	if ctx.is_empty() or not ctx.has("class") or int(ctx.get("stage", -1)) != stage_id:
		return
	var id: String = String(ctx["class"])
	var lv: int = clampi(int(ctx.get("level", 1)), 1, StoryWeek.MAX_LEVEL)
	var rank: String = String(result.get("rank", ""))
	var won: bool = String(result.get("result", "")) == "win" and StoryWeek.POINTS.has(rank)
	var slot: bool = bool(ctx.get("slot", false)) and active and in_free_beat() and not slot_used()
	var retake: bool = won and not slot and bool(ctx.get("slot", false)) and StoryAllies.retake_open(self, id)   # integrator line (w9-allies): Kèm cặp
	result["class"] = id
	var info: Dictionary = {"id": id, "level": lv, "rank": rank, "won": won, "pay": 0, "reward": "", "slot": slot,
		"first": false, "story": active, "shell": bool(result.get("shell", false))}
	if won:
		info["first"] = StoryClasses.level_of(id) < lv
		Progress.set_level("class." + id, lv)
		info["reward"] = StoryClasses.unlock_reward(id, lv)
		var main: bool = slot and StoryWeek.is_main(day, id)
		info["pay"] = Payouts.class_pay(id, lv, rank, main, StoryClasses.short_of(id))
		result["coins"] = int(info["pay"])
		if slot:
			var passed: bool = StoryWeek.passes(week)
			use_slot("class", id, {"level": lv, "rank": rank})
			if not passed and StoryWeek.passes(week) and not bool(flags.get("gpa_text", false)):
				flags["gpa_text"] = true
				add_text("Mr.T", T_GPA_PASS_TEXT)
			if day in STUDY_TEXT_DAYS and not bool(flags.get("study_text_%d" % day, false)):
				flags["study_text_%d" % day] = true
				add_text("Số lạ", T_STUDY_TEXT % days_left())
		elif retake and StoryAllies.retake(self, id, {"level": lv, "rank": rank}):   # integrator line (w9-allies)
			info["retake"] = true
		if active:
			if ctx.get("win_xf") is Transform3D:
				spawn = ctx["win_xf"]
			save_game()
		ProfilePage.check_milestones()
	info["slot_left"] = active and in_free_beat() and step != StoryMissions.FREE_DAY and not slot_used()
	class_result = info
	if bool(result.get("shell", false)):
		pct_at_launch = -1
		return   # StageShell's card (class_card_actions)
	show_class_result(info)


## A class pass on a story day (not the free day) can end the free beat at once ("TỚI TỐI LUÔN").
func _class_night_ok(info: Dictionary) -> bool:
	return bool(info.get("won", false)) and bool(info.get("story", false)) and in_free_beat() and step != StoryMissions.FREE_DAY


## "TỚI TRƯA LUÔN" on a beat whose free time ends at noon (Day 4), else "TỚI TỐI LUÔN".
func _class_night_text() -> String:
	return T_TO_NOON if String(beat().get("after_tod", "")) == "noon" else T_TO_NIGHT


## Stream class's StageShell (class mode) asks this for its rank card's keys, after on_class_result: a pass on a story
## day [Enter] TỚI TỐI LUÔN (Day 4 TỚI TRƯA LUÔN) and [V] ĐI CHƠI TIẾP (free roam, the slot used); a pass on the free day
## or in KHÁM PHÁ [Enter] ĐI CHƠI TIẾP / VỀ CAMPUS; every pass [R] CHƠI LẠI (the same level, pays the repeat); a fail
## [Enter] THỬ LẠI (the same level, the slot kept) and [V] the way back. [{"key", "label", "fn"}], the same buttons as
## show_class_result.
func class_card_actions(_stage_id: int, _result: Dictionary) -> Array:
	var info: Dictionary = class_result
	if info.is_empty():
		return []   # no class result from this director (launch_class clears it): StageShell keeps its own keys
	var story: bool = bool(info.get("story", false))
	var out: Array = []
	if not bool(info.get("won", false)):
		out.append({"key": "Enter", "label": T_RETRY, "fn": class_retry, "retry": true})
		out.append({"key": "V", "label": T_ROAM_BACK if story else T_BACK_CAMPUS, "fn": leave_class})
		return out
	var more: String = T_MORE if story else T_BACK_CAMPUS
	if _class_night_ok(info):
		out.append({"key": "Enter", "label": _class_night_text(), "fn": class_to_night})
		out.append({"key": "V", "label": more, "fn": leave_class})
	else:
		out.append({"key": "Enter", "label": more, "fn": leave_class})
	var rl: String = StoryAllies.T_RETAKE if StoryAllies.retake_open(self, String(info.get("id", ""))) else T_REPLAY   # integrator line (w9-allies)
	out.append({"key": "R", "label": rl, "fn": class_retry, "retry": true})
	return out


## The class card's THỬ LẠI / CHƠI LẠI (review S1): the same class level again at once. In place when the stage can
## (a StageShell host with shell_retry(): Màn 3 restarts its session, no scene reload); a StageShell stage without it
## reloads its scene (no transition card); a stage on its old card goes through retry_stage. The rows carry "retry":
## true, so StageShell may put its own retry callable in their "fn" instead. story_context stays as it was: a fail kept
## the slot, a pass's replay spends nothing more (on_class_result checks slot_used()).
func class_retry() -> void:
	hide_result()
	var host: Node = _shell_retry_host()
	if host != null:
		last_nav = "retry_in_place"
		host.call("shell_retry")
		return
	if bool(class_result.get("shell", false)) and nav_enabled and get_tree().current_scene != null:
		last_nav = "retry_reload"
		get_tree().reload_current_scene()
		return
	retry_stage()


## The stage node that restarts itself in place (StageShell's shell_retry host): the current scene, else the last root
## child that has it (a stage added under the root). null when none.
func _shell_retry_host() -> Node:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var cs: Node = tree.current_scene
	if cs != null and cs.has_method("shell_retry"):
		return cs
	for i: int in range(tree.root.get_child_count() - 1, -1, -1):
		var ch: Node = tree.root.get_child(i)
		if ch != self and ch.has_method("shell_retry"):
			return ch
	return null


## The week's GPA line on a class card (StageShell asks it; TodayPage's line): "" outside the story and on the free day.
func gpa_line() -> String:
	return TodayPage.gpa_line(self) if active else ""


## The card line under the title: "Vovinam cấp 2 · hạng A · +150 Cóc Vàng · mở "Phản đòn chuẩn"" and the GPA on a
## story day; a fail says the slot is still there.
func class_result_line(info: Dictionary) -> String:
	var who: String = StoryClasses.short_of(String(info.get("id", "")))
	var lv: int = int(info.get("level", 1))
	if not bool(info.get("won", false)):
		return (T_CLASS_FAIL_LINE if bool(info.get("slot_left", false)) else T_CLASS_FAIL_FREE) % [who, lv]
	var t: String = T_CLASS_LINE % [who, lv, String(info.get("rank", ""))]
	if int(info.get("pay", 0)) > 0:
		t += T_CLASS_PAY % int(info["pay"])
	if String(info.get("reward", "")) != "":
		t += T_CLASS_REWARD % String(info["reward"])
	if bool(info.get("slot", false)):
		t += "\n" + T_CLASS_GPA % [StoryWeek.fmt_gpa(StoryWeek.gpa_so_far(week)), StoryWeek.counted_sessions(week)]
	return t


## A class fail's line for StageShell's card (StageShell's own says "không mất buổi" even when the slot is spent): "Buổi
## ban ngày vẫn còn." only while today's slot is unused on a story day. "" after a pass.
func class_fail_line() -> String:
	var info: Dictionary = class_result
	if info.is_empty() or bool(info.get("won", false)):
		return ""
	return class_result_line(info)


## The class card (spec 7.3): a pass on a story day "TỚI TỐI LUÔN" (the default, Enter; Day 4 "TỚI TRƯA LUÔN") and
## "ĐI CHƠI TIẾP"; a pass on a free day or in KHÁM PHÁ "ĐI CHƠI TIẾP" / "VỀ CAMPUS"; a fail "THỬ LẠI" and the way back.
func show_class_result(info: Dictionary) -> void:
	if result_layer == null:
		_build_result_layer()
	pct_at_launch = -1
	var won: bool = bool(info.get("won", false))
	var story: bool = bool(info.get("story", false))
	result_title.text = T_CLASS_PASS if won else T_CLASS_FAIL
	result_title.add_theme_color_override("font_color", Color("#3FF2FF") if won else Color("#FF3B5C"))
	result_sub.text = class_result_line(info)
	result_sub.visible = true
	var night: bool = _class_night_ok(info)
	(result_buttons["continue"] as Button).visible = false
	(result_buttons["night"] as Button).visible = night
	(result_buttons["night"] as Button).text = _class_night_text()
	(result_buttons["more"] as Button).visible = won
	(result_buttons["more"] as Button).text = T_MORE if story else T_BACK_CAMPUS
	(result_buttons["retry"] as Button).visible = not won
	(result_buttons["roam"] as Button).visible = not won
	(result_buttons["roam"] as Button).text = T_ROAM_BACK if story else T_BACK_CAMPUS
	result_layer.visible = true
	_hide_card_buttons.call_deferred()
	var focus: Button = result_buttons["night"] if night else (result_buttons["more"] if won else result_buttons["retry"])
	if focus.is_inside_tree():
		focus.grab_focus.call_deferred()


## "TỚI TỐI LUÔN": the free beat ends (the night mission's beat), back to free roam at the class.
func class_to_night() -> void:
	hide_result()
	end_free_beat()
	enter_roam()


## "ĐI CHƠI TIẾP" / "VỀ CAMPUS" (and a fail's way back): story free roam at the class, or KHÁM PHÁ CAMPUS beside it.
func leave_class() -> void:
	hide_result()
	var sm: Node = _sm()
	var ctx: Dictionary = sm.get("story_context") if sm else {}
	if active:
		enter_roam()
		return
	if sm:
		sm.set("story_context", {})
		sm.set("roam_spawn", ctx.get("fail_xf") if ctx.get("fail_xf") is Transform3D else null)
	_nav("roam")


# ---------------------------------------------------------------------------
# Save / load (A2-D2)
# ---------------------------------------------------------------------------
func to_dict() -> Dictionary:
	return {"active": active, "day": day, "tod": tod, "step": step, "evidence": evidence.duplicate(),
		"choices": choices.duplicate(true), "flags": flags.duplicate(true), "protagonist": protagonist.duplicate(true),
		"texts": texts.duplicate(true), "objective": objective, "spawn": spawn, "ending": ending, "ranks": ranks.duplicate(),
		"week": week.duplicate(true), "story_id": story_id}


func from_dict(d: Dictionary) -> void:
	reset_state()
	story_id = str(d["story_id"]) if d.has("story_id") else StoryChapters.story_id_of(d)
	day = clampi(int(d.get("day", 0)), 0, DAYS)
	tod = String(d.get("tod", "morning"))
	step = String(d.get("step", StoryMissions.first_beat()))
	for e: Variant in d.get("evidence", []):
		var eid: String = String(e)
		if eid in StoryMissions.EVIDENCE_IDS and not (eid in evidence):   # an edited save cannot inflate the count
			evidence.append(eid)
	var ch: Variant = d.get("choices", {})
	if ch is Dictionary:
		choices.merge(ch, true)
	var fl: Variant = d.get("flags", {})
	flags = (fl as Dictionary).duplicate(true) if fl is Dictionary else {}
	var pr: Variant = d.get("protagonist", {})
	protagonist = (pr as Dictionary).duplicate(true) if pr is Dictionary else {}
	for m: Variant in d.get("texts", []):
		if m is Dictionary:
			texts.append((m as Dictionary).duplicate(true))
	objective = String(d.get("objective", ""))
	var sp: Variant = d.get("spawn", null)
	spawn = sp if sp is Transform3D else null
	active = bool(d.get("active", true))
	ending = String(d.get("ending", ""))
	var rk: Variant = d.get("ranks", {})
	if rk is Dictionary:
		for k: Variant in (rk as Dictionary).keys():
			var letter: String = str(rk[k])
			if StoryRank.is_ranked(str(k)) and letter in StoryRank.LETTERS:   # an edited save cannot add junk
				ranks[str(k)] = letter
	StoryChapters.record_ranks(ranks)
	week = StoryWeek.clean(d.get("week", {}))
	_read_old_days()
	migrated = false
	var mig: String = StoryMissions.migrate(step)
	if mig != step:
		_resume_at(mig)
		migrated = true   # load_game saves at once: the beat's texts are added once, not on every load


## An A2 save stopped at a day placeholder that is now playable: resume at its first beat (tod, objective, texts).
func _resume_at(id: String) -> void:
	var b: Dictionary = StoryMissions.beat(id)
	if b.is_empty():
		return
	step = id
	if b.has("tod"):
		tod = String(b["tod"])
	for t: Array in b.get("texts", []):
		add_text(String(t[0]), String(t[1]))
	if b.has("objective"):
		objective = fmt(String(b["objective"]))


func save_game(path: String = "") -> bool:
	var p: String = path if path != "" else save_path
	if p == SAVE_PATH and not SaveFile.user_files_ok():
		return false   # bots, tests and tools never overwrite the player's save (tests pass a temp path)
	var cfg := ConfigFile.new()
	cfg.set_value("story", "version", SAVE_VERSION)
	cfg.set_value("story", "data", var_to_str(to_dict()))
	# temp file, then rename; the previous good save stays as .bak; a damaged save, or one of another game version, is
	# set aside under its own name at this moment (never at read time, never deleted)
	var ok: bool = SaveFile.write(cfg, p, _judge_save) == OK
	if ok:
		saves += 1
	return ok


## Puts the save file at `src` (a rewind backup) in place of the save, with the same care as save_game: whatever is at
## the save path now becomes the .bak or is set aside. false when `src` is not a usable save.
func replace_save_from(src: String) -> bool:
	var r: Dictionary = SaveFile.read(src, _judge_save)
	if r["cfg"] == null:
		return false
	return SaveFile.write(r["cfg"], save_path, _judge_save) == OK


## What is wrong with the save file, in Vietnamese, for the main menu ("" = nothing). Set by read_save when the save is
## damaged (and the backup is read instead, or nothing could be read) or comes from another game version. read_save
## never touches the file itself.
static var save_notice: String = ""


## The save_notice text, cleared (the main menu shows it once).
static func take_save_notice() -> String:
	var t: String = save_notice
	save_notice = ""
	return t


## SaveFile judge of a parsed story save:
##   "ok"            this build can load it;
##   "version:<n>"   another save version;
##   "unknown_step"  the right version, but its beat does not exist in this build (a save of a newer or older build);
##   "corrupt"       it parses but holds no story (no version, no data, no step).
## The two middle answers are intact saves of another build: SaveFile leaves them exactly where they are.
## Older versions (1 .. SAVE_VERSION - 1) are this build's saves too: _save_data migrates them (migrate_dict).
static func _judge_save(cfg: ConfigFile) -> String:
	var ver: int = _version_of(cfg)
	if ver > SAVE_VERSION or ver < 0:
		return "version:%d" % ver
	if ver == 0:
		return "corrupt"
	var v: Variant = str_to_var(String(cfg.get_value("story", "data", "")))
	if not (v is Dictionary) or not (v as Dictionary).has("step"):
		return "corrupt"
	return "ok" if not _save_data(cfg).is_empty() else "unknown_step"


static func _save_data(cfg: ConfigFile) -> Dictionary:
	var ver: int = _version_of(cfg)
	if ver < 1 or ver > SAVE_VERSION:
		return {}
	var v: Variant = str_to_var(String(cfg.get_value("story", "data", "")))
	if not (v is Dictionary) or not (v as Dictionary).has("step"):
		return {}
	if StoryMissions.beat(StoryMissions.migrate(String(v["step"]))).is_empty():
		return {}   # an old placeholder step (d2_wait, d5_locked...) is valid: from_dict migrates it
	return migrate_dict(v, ver) if ver < SAVE_VERSION else v


static func _version_of(cfg: ConfigFile) -> int:
	var v: Variant = cfg.get_value("story", "version", 0)
	return int(v) if (v is int or v is float) else 0


## Wave 9 (spec 5.4): brings a saved state of version `from_version` up to SAVE_VERSION, one step at a time. Never
## refuses and never remaps a step: an old save is only extended. Returns a new dictionary.
static func migrate_dict(d: Dictionary, from_version: int) -> Dictionary:
	var out: Dictionary = d.duplicate(true)
	if from_version < 2:
		out = migrate_v1_to_v2(out)
	return out


## v1 -> v2: the default week; flags.legacy_f_rule (spec 7.5: for this run the old ending F rule still counts too).
static func migrate_v1_to_v2(d: Dictionary) -> Dictionary:
	var out: Dictionary = d.duplicate(true)
	out["week"] = StoryWeek.default_week()
	var fl: Variant = out.get("flags", {})
	var flags2: Dictionary = (fl as Dictionary).duplicate(true) if fl is Dictionary else {}
	flags2["legacy_f_rule"] = true
	out["flags"] = flags2
	return out


## The saved state, or {} when there is no usable save. Reading changes nothing on disk (SaveFile.read): a damaged save
## is read from its backup when there is one, and a save of another game version (another save version, or a beat this
## build does not know) is refused and left exactly where it is. save_notice says what happened (notify = false for
## the rewind backup and the dated copies, which are not "the save").
static func read_save(path: String = SAVE_PATH, notify: bool = true) -> Dictionary:
	if path == SAVE_PATH and not SaveFile.user_files_ok():
		return {}   # a test or a tool: the player's save does not exist for it
	var r: Dictionary = SaveFile.read(path, _judge_save)
	var state: String = String(r["state"])
	var data: Dictionary = _save_data(r["cfg"]) if r["cfg"] != null else {}
	if not notify:
		return data
	var file: String = path.get_file()
	if state == "recovered" and bool(r["damaged"]):
		save_notice = "Bản lưu cốt truyện bị lỗi. Game đang dùng bản sao lưu gần nhất (Ngày %d).\nFile lỗi (%s) không bị xoá: lần lưu tới, game cất nó sang một bên rồi mới ghi bản mới." % [int(data.get("day", 0)), file]
	elif state == "locked":
		save_notice = "Không mở được file lưu cốt truyện (%s) lúc này: một chương trình khác đang giữ file.\nGame không đổi gì trong file. Đóng chương trình đó rồi mở lại game." % file
	elif state == "corrupt":
		save_notice = "Bản lưu cốt truyện bị lỗi và không đọc được.\nFile (%s) vẫn nằm nguyên chỗ cũ. Nếu bạn bắt đầu CỐT TRUYỆN mới, game cất nó sang một bên, không xoá." % file
	elif state.begins_with("version") or state == "unknown_step":
		var why: String = "bản lưu v%s" % state.get_slice(":", 1) if state.begins_with("version") else "có cảnh mà bản game này chưa có"
		save_notice = "Bản lưu cốt truyện đến từ một phiên bản game khác (%s), bản game này không mở được.\nFile (%s) được giữ nguyên tại chỗ: mở bằng đúng phiên bản đó để chơi tiếp. Nếu bạn bắt đầu CỐT TRUYỆN mới ở đây, game cất nó sang một bên, không xoá." % [why, file]
	return data


func has_save() -> bool:
	return not read_save(save_path).is_empty()


func load_game(path: String = "") -> bool:
	var d: Dictionary = read_save(path if path != "" else save_path)
	if d.is_empty():
		return false
	StoryChapters.ensure_seeded(d)   # a save from before the chapter select: unlock what it has played so far
	from_dict(d)
	active = true
	if migrated:
		save_game(path)
	return true


# ---------------------------------------------------------------------------
# Endings (story spec section 6)
# ---------------------------------------------------------------------------
## state: {"evidence": [...], "choices": {phuc, zaman_offer, bribe}, "week": StoryDirector.week (optional), "legacy_f": bool
## (a save from before Wave 9, optional), "study_ranks": {3: "S", 6: "S", 7: "S"} (read only with legacy_f)}.
## Returns "C", "E", "B", "D", "A" or "F", checked in that order.
static func evaluate_ending(state: Dictionary) -> String:
	var ch: Dictionary = state.get("choices", {})
	var ev: int = (state.get("evidence", []) as Array).size()
	if String(ch.get("zaman_offer", "")) == "accept":
		return "C"
	if ev < 4:
		return "E"
	if String(ch.get("phuc", "")) == "report":
		return "B"
	if ev < 7 or String(ch.get("bribe", "")) == "take":
		return "D"
	# Wave 9 (spec 7.5): F = the week's GPA (4 sessions, StoryWeek.NEED); a save from before Wave 9 ("legacy_f") may still
	# reach it by the old rule, S in the three study stages
	var w: Variant = state.get("week", null)
	if w is Dictionary and StoryWeek.passes(StoryWeek.clean(w)):
		return "F"
	if not bool(state.get("legacy_f", false)):
		return "A"
	var ranks: Dictionary = state.get("study_ranks", {})
	var all_s: bool = true
	for sid: int in [3, 6, 7]:
		if String(ranks.get(sid, ranks.get(str(sid), ""))) != "S":
			all_s = false
	return "F" if all_s else "A"


## w4-endings: the state evaluate_ending reads from this story: the evidence, the three choices (bribe from Day 6) and
## the original study stages' ranks (study_ranks()).
func ending_state() -> Dictionary:
	return {"evidence": evidence.duplicate(), "choices": choices.duplicate(true), "study_ranks": study_ranks(),
		"week": week.duplicate(true), "legacy_f": bool(flags.get("legacy_f_rule", false))}


const T_F_RULE: String = "Kết F: đi học đủ 4 buổi trong tuần, GPA từ 3,2"
const T_F_RULE_LEGACY: String = "Kết F: đi học đủ 4 buổi trong tuần, GPA từ 3,2 (hoặc hạng S ở Màn 3, Màn 6 và Extra)"


## The line that says what Ending F asks for (spec 7.5; the endings page and stream hearing read it).
func f_rule_text() -> String:
	return T_F_RULE_LEGACY if bool(flags.get("legacy_f_rule", false)) else T_F_RULE


## The study stages Ending F asks for (StageManager.StageID 3 FAP class, 6 Capstone, 7 EOS exam).
const STUDY_STAGES: Array[int] = [3, 6, 7]


## {stage id: best rank letter} for STUDY_STAGES: StageManager's saved best_stats (progress.cfg), then
## flags.study_ranks merged on top where it holds a letter (a story-side override, also what the tests set).
func study_ranks() -> Dictionary:
	var out: Dictionary = {}
	var tree: SceneTree = Engine.get_main_loop() as SceneTree   # (also outside the tree: headless tests' director)
	var sm: Node = tree.root.get_node_or_null("StageManager") if tree and tree.root else null
	var best: Variant = sm.get("best_stats") if sm else null
	if best is Dictionary:
		for sid: int in STUDY_STAGES:
			var b: Variant = (best as Dictionary).get(sid)
			if b is Dictionary and int((b as Dictionary).get("wins", 0)) > 0 and String((b as Dictionary).get("rank", "")) != "":
				out[sid] = String((b as Dictionary)["rank"])
	var sr: Variant = flags.get("study_ranks", {})
	if sr is Dictionary:
		for k: Variant in (sr as Dictionary).keys():
			var letter: String = String((sr as Dictionary)[k])
			if letter != "" and str(k).is_valid_int():
				out[int(str(k))] = letter
	return out


## w4-endings: the ending beat b finishes on: its "ending" letter, or for "auto" (d7_ending) the evaluated one.
func resolve_ending(b: Dictionary) -> String:
	var e: String = String(b.get("ending", ""))
	return evaluate_ending(ending_state()) if e == "auto" else e


# ---------------------------------------------------------------------------
# Navigation
# ---------------------------------------------------------------------------
func _sm() -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/StageManager")


func register_roam(r: Node) -> void:
	_roam = weakref(r) if r else null


## Enters story free roam at `spawn` (BE6 when none).
func enter_roam() -> void:
	var sm: Node = _sm()
	if sm:
		sm.set("story_context", {})
		sm.set("roam_spawn", spawn if spawn is Transform3D else null)
	_nav("roam")


## Main menu "TIẾP TỤC": restore the save and enter free roam. false without a valid save.
func continue_story() -> bool:
	if not load_game():
		return false
	if ending != "":
		active = false   # a finished story (ending C) does not continue: Chọn cảnh rewinds it
		return false
	enter_roam()
	return true


## Leaving for the main menu (StageManager.go_to_main_menu): remember the player's spot in story free roam, autosave,
## stop the story.
func on_leave_to_menu() -> void:
	hide_result()
	var sm: Node = _sm()
	if sm:
		sm.set("story_context", {})
	if not active:
		return
	var r: Node = _roam.get_ref() if _roam else null
	if r and is_instance_valid(r) and r.has_method("player_xf"):
		var xf: Variant = r.call("player_xf")
		if xf is Transform3D:
			spawn = xf
	save_game()
	active = false


func _nav(where: String) -> void:
	last_nav = where
	if not nav_enabled:
		return
	var sm: Node = _sm()
	if sm == null:
		return
	if where == "roam":
		sm.call("go_to_roam")
	elif where == "menu":
		sm.call("go_to_main_menu")
	elif (where.begins_with("horror:") or where.begins_with("lair:")) and is_inside_tree():
		sm.set("roam_spawn", null)
		var fx: Node = get_node_or_null("/root/GameFX")
		if fx and fx.has_method("music_stop"):
			fx.call("music_stop", true)   # the roam track does not play in the Night Building; FreeRoam restarts it on return
		get_tree().paused = false
		get_tree().change_scene_to_file(where.substr(where.find(":") + 1))
	elif where.begins_with("stage:"):
		sm.call("start_stage_from_roam", int(where.get_slice(":", 1)), sm.get("roam_spawn"))
	elif where == "creator" and is_inside_tree():
		get_tree().change_scene_to_file(CREATOR_SCENE)


# ---------------------------------------------------------------------------
# Stage beats (A2-D11)
# ---------------------------------------------------------------------------
## Starts the stage of beat `id` (the current step) with StageManager.story_context set. win_xf / fail_xf: free-roam return
## spots after a win (next beat) / a fail or a quit (the marker stays). The save resumes at fail_xf until the win.
func launch_stage_beat(id: String, win_xf: Variant = null, fail_xf: Variant = null) -> bool:
	var b: Dictionary = StoryMissions.beat(id)
	if id != step or String(b.get("kind", "")) != "stage":
		return false
	var ctx: Dictionary = {"beat": id, "stage": int(b["stage"]), "replay": String(b.get("replay", "")), "name": display_name(),
		"opts": protagonist_opts(), "win_xf": win_xf, "fail_xf": fail_xf}
	if fail_xf is Transform3D:
		spawn = fail_xf
	var sm: Node = _sm()
	if sm:
		sm.set("story_context", ctx)
		sm.set("roam_spawn", fail_xf if fail_xf is Transform3D else null)
	pct_at_launch = ProfilePage.percent()
	_nav("stage:%d" % int(b["stage"]))
	return true


## StageManager.report_stage_result forwards here while story_context is set: a win completes the beat (evidence, next
## beat, autosave) and moves the return spot to win_xf; the result gets "story" = "win" | "fail" (card titles) and the story
## result buttons replace the stage card's own.
func on_stage_result(stage_id: int, result: Dictionary) -> void:
	var sm: Node = _sm()
	var ctx: Dictionary = sm.get("story_context") if sm else {}
	if ctx.is_empty() or int(ctx.get("stage", -1)) != stage_id:
		return
	var won: bool = String(result.get("result", "")) == "win"
	result["story"] = "win" if won else "fail"
	if won:
		if ctx.get("win_xf") is Transform3D:
			spawn = ctx["win_xf"]
		complete_step(String(ctx["beat"]))
	show_result(won)


## Story result card title (story spec 7; w8-world spec 4.2): win "QUA MÔN!", plus " Uy tín +N %" when the result raised
## the completion percentage by gain; fail "TOANG!".
static func result_title_for(won: bool, gain: int = 0) -> String:
	if not won:
		return "TOANG!"
	return "QUA MÔN! Uy tín +%d %%" % gain if gain > 0 else "QUA MÔN!"


func show_result(won: bool) -> void:
	if result_layer == null:
		_build_result_layer()
	var gain: int = ProfilePage.percent() - pct_at_launch if won and pct_at_launch >= 0 else 0
	pct_at_launch = -1
	result_title.text = result_title_for(won, gain)
	result_title.add_theme_color_override("font_color", Color("#FF4FA3") if won else Color("#FF3B5C"))
	(result_buttons["continue"] as Button).visible = won
	(result_buttons["retry"] as Button).visible = not won
	(result_buttons["roam"] as Button).visible = not won
	(result_buttons["roam"] as Button).text = "VỀ THẾ GIỚI MỞ"
	(result_buttons["night"] as Button).visible = false
	(result_buttons["more"] as Button).visible = false
	result_sub.visible = false
	result_layer.visible = true
	_hide_card_buttons.call_deferred()


## The stage's own card buttons (Chơi lại, Màn tiếp, Campaign Hub...) are replaced by the story's (deferred: stages show
## theirs right after reporting).
func _hide_card_buttons() -> void:
	var sm: Node = _sm()
	if sm == null or not sm.has_method("_result_card_box") or result_layer == null or not result_layer.visible:
		return
	var vb: Node = sm.call("_result_card_box")
	if vb:
		for b: Node in vb.find_children("*", "Button", true, false):
			(b as Button).visible = false


func _build_result_layer() -> void:
	result_layer = CanvasLayer.new()
	result_layer.name = "StoryResult"
	result_layer.layer = 117
	result_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(result_layer)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_bottom = -22.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.03, 0.14, 0.96)
	sb.border_color = Color("#FF4FA3")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", sb)
	result_layer.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)
	result_title = Label.new()
	result_title.name = "StoryResultTitle"
	result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_title.add_theme_font_override("font", GameFXScript.vice_font(0.9, 0.26))
	result_title.add_theme_font_size_override("font_size", 40)
	result_title.add_theme_color_override("font_outline_color", Color("#2A0E3A"))
	result_title.add_theme_constant_override("outline_size", 8)
	vb.add_child(result_title)
	result_sub = Label.new()
	result_sub.name = "StoryResultLine"
	result_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_sub.add_theme_font_size_override("font_size", 18)
	result_sub.add_theme_color_override("font_color", Color("#F4F1FF"))
	result_sub.add_theme_color_override("font_outline_color", Color("#2A0E3A"))
	result_sub.add_theme_constant_override("outline_size", 4)
	result_sub.visible = false
	vb.add_child(result_sub)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 12)
	vb.add_child(hb)
	for pair: Array in [["night", T_TO_NIGHT, class_to_night], ["continue", "TIẾP TỤC CỐT TRUYỆN", continue_from_stage],
			["more", T_MORE, leave_class], ["retry", "THỬ LẠI", retry_stage], ["roam", "VỀ THẾ GIỚI MỞ", back_to_roam]]:
		var b := Button.new()
		b.name = "Story_" + String(pair[0])
		b.text = String(pair[1])
		b.custom_minimum_size = Vector2(260.0, 44.0)
		b.add_theme_font_size_override("font_size", 17)
		b.add_theme_stylebox_override("normal", GameFXScript.make_panel_style(Color("#FF4FA3"), Color(0.12, 0.05, 0.2, 0.95), 10))
		b.add_theme_stylebox_override("hover", GameFXScript.make_panel_style(Color("#3FF2FF"), Color(0.2, 0.08, 0.3, 0.98), 10))
		b.pressed.connect(pair[2])
		hb.add_child(b)
		result_buttons[String(pair[0])] = b


## Win: back to story free roam at the beat's return spot (next beat).
func continue_from_stage() -> void:
	hide_result()
	enter_roam()


## Fail: the same stage with the same context.
func retry_stage() -> void:
	hide_result()
	var sm: Node = _sm()
	var ctx: Dictionary = sm.get("story_context") if sm else {}
	last_nav = "retry:%d" % int(ctx.get("stage", 0))
	if nav_enabled and sm and not ctx.is_empty():
		sm.call("change_stage", int(ctx["stage"]), true)


## Fail: back to free roam beside the marker (it stays).
func back_to_roam() -> void:
	var sm: Node = _sm()
	if sm and (sm.get("story_context") as Dictionary).has("class"):
		leave_class()   # Wave 9: a class's way back (KHÁM PHÁ CAMPUS too)
		return
	hide_result()
	enter_roam()


# ---------------------------------------------------------------------------
# Phase B: side markers, choices, the horror scene
# ---------------------------------------------------------------------------
## Side marker of a beat (StoryMissions "side"): grants its evidence and marks it done, once. false when its flag is
## missing or it was already taken.
func grant_side(side: Dictionary) -> bool:
	var sid: String = String(side.get("id", ""))
	if sid == "" or bool(flags.get(sid, false)) or not side_available(side):
		return false
	flags[sid] = true
	if side.has("evidence"):
		add_evidence(String(side["evidence"]))
	save_game()
	return true


## true while a side marker can be used (its "need" flag is set and it was not taken yet).
func side_available(side: Dictionary) -> bool:
	var need: String = String(side.get("need", ""))
	return not bool(flags.get(String(side.get("id", "")), false)) and (need == "" or bool(flags.get(need, false)))


## The recorded answer of choice `id` ("" when not asked yet).
func choice_of(id: String) -> String:
	return String(choices.get(id, ""))


## Starts the horror beat `id` (the Night Building scene). win_xf / fail_xf as launch_stage_beat: the save resumes at
## fail_xf (beside the marker) until the escape.
func launch_horror_beat(id: String, win_xf: Variant = null, fail_xf: Variant = null) -> bool:
	var b: Dictionary = StoryMissions.beat(id)
	if id != step or String(b.get("kind", "")) != "horror":
		return false
	if fail_xf is Transform3D:
		spawn = fail_xf
	var sm: Node = _sm()
	if sm:
		sm.set("story_context", {"beat": id, "horror": true, "replay": String(b.get("replay", "")), "win_xf": win_xf,
			"fail_xf": fail_xf})
	save_game()
	_nav("horror:" + String(b.get("scene", StoryMissions.HORROR_SCENE)))
	return true


## Wave 3: keeps `letter` as the beat's best rank when it beats the recorded one (true) and mirrors it into the chapter
## unlock file. Saved with the next autosave (complete_step).
func record_rank(id: String, letter: String) -> bool:
	last_pay = 0   # an early return must not leave the previous beat's pay for the rank card
	if not StoryRank.is_ranked(id) or not (letter in StoryRank.LETTERS):
		return false
	# w8-world (spec 3.2): the rank pays Payouts.MISSION once per beat, a better rank later the difference (the paid rank
	# is global, in the profile: a CHỌN CẢNH rewind or a new run never pays a rank twice). last_pay: what this call paid.
	last_pay = Payouts.pay_story(id, letter, String(StoryMissions.beat(id).get("title", "")))
	if not StoryRank.better(letter, String(ranks.get(id, ""))):
		return false
	ranks[id] = letter
	StoryChapters.record_ranks({id: letter})
	ProfilePage.check_milestones()   # w8-world (spec 4.2): a new rank may pass a completion milestone
	return true


## W11 story2: the results card put a finished story back as the save (QUAY VỀ TIẾN ĐỘ): the main menu, nothing is saved.
func leave_to_menu() -> void:
	hide_result()
	var sm: Node = _sm()
	if sm:
		sm.set("story_context", {})
	_nav("menu")


## A catch in the Night Building is saved at once (flags.d4_catches): quitting to the menu and continuing does not reset
## the count, so E5 (never caught) cannot be save-scummed.
func note_horror_catch(caught_count: int) -> void:
	flags["d4_catches"] = maxi(caught_count, int(flags.get("d4_catches", 0)))
	save_game()


## The horror scene reports the escape: E5 only when the player was never caught (B-D7), the beat completes (autosave),
## the return spot moves to win_xf, then story free roam. false when no horror beat is running.
func on_horror_result(caught_count: int, go_roam: bool = true) -> bool:
	var sm: Node = _sm()
	var ctx: Dictionary = sm.get("story_context") if sm else {}
	var b: Dictionary = beat()
	if String(b.get("kind", "")) != "horror":
		return false
	caught_count = maxi(caught_count, int(flags.get("d4_catches", 0)))   # catches of earlier, abandoned runs count too
	if caught_count == 0:
		add_evidence("E5")
	flags["d4_caught"] = caught_count
	if ctx.get("win_xf") is Transform3D:
		spawn = ctx["win_xf"]
	record_rank(step, StoryRank.report(step, {"fails": caught_count}))   # Wave 3: ranked from the catches (the card: StoryNightEscape)
	Feats.record(step, _horror_stats(caught_count))   # W11 story2: shown by the Cóc Vàng toasts in free roam
	complete_step(step)
	if go_roam:
		enter_roam()
	return true


## W11 story2: what the feats of the night escape read: the catches, and the batteries the player picked up (off the
## running NightBuilding; left out when the escape is reported without the scene).
func _horror_stats(catches: int) -> Dictionary:
	var out: Dictionary = {"fails": catches}
	var sc: Node = get_tree().current_scene if is_inside_tree() else null
	var night: Variant = sc.get("night") if sc else null
	if night is Object and is_instance_valid(night) and "batteries" in night:
		var n: int = 0
		for b: Dictionary in night.get("batteries"):
			if bool(b.get("taken", false)):
				n += 1
		out["batteries"] = n
	return out


# ---------------------------------------------------------------------------
# Phase C: lair scenes (the Day 5 server basement)
# ---------------------------------------------------------------------------
## Starts the dedicated lair scene of beat `id` (the current step, a beat with a lair scene). fail_xf: the free-roam spot
## the save resumes at until the scene hands back (beside the marker). The scene runs this and the following lair beats.
func launch_lair_beat(id: String, fail_xf: Variant = null) -> bool:
	var b: Dictionary = StoryMissions.beat(id)
	var scene: String = StoryMissions.lair_scene(b)
	if id != step or scene == "":
		return false
	if fail_xf is Transform3D:
		spawn = fail_xf
	var sm: Node = _sm()
	if sm:
		sm.set("story_context", {"beat": id, "lair": String(b["lair"]), "fail_xf": fail_xf})
	save_game()
	_nav("lair:" + scene)
	return true


## The lair scene is done (the current beat is outside it): back to story free roam beside the marker it started from.
func leave_lair() -> void:
	enter_roam()


## Main menu: story start goes through the character creator.
func open_creator() -> void:
	_nav("creator")


func hide_result() -> void:
	if result_layer:
		result_layer.visible = false
