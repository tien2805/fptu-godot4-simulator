# File: res://tests/test_feats.gd
# Headless test of the mission feats and the rewind card (Wave 11 stream story2, spec 17.9; plan 2026-12-24-w11-story2.md):
#   A  the table: the 31 ranked beats of StoryRank.MISSIONS in story order, three rows each (93), short plain texts, no name
#      twice; every condition reads something its mission records: an "@" path is a property of the mission's script (and of
#      the engine class behind it), any other key is a base stat of StoryMission or written in the mission's own source.
#   B  each feat fires from a stub stats dictionary, does not fire when one of its conditions is off or its key was never
#      recorded, pays Payouts.FEAT once (the second run pays nothing), ticks [done] feat; count / text / the ledger group.
#   C  StoryMission.finish: the "@" counters of a running mission, the counter / finisher tallies and the sprint seconds
#      reach Feats.record; the card's lines name the new, the owned and the missing ones; an old profile has none.
#   D  d4_escape through StoryDirector.on_horror_result; CHỌN CẢNH reads "Thành tích 2/3"; its card has the feat lines and
#      the rewind choices (review S2).
#   E  the rewind card: actions only while the backup is further in the story; CHƠI LẠI rewinds to the same beat, QUAY VỀ
#      TIẾN ĐỘ puts the real progress back (a round trip), neither emits `closed`; a refused action does. Both ask first,
#      by key and by button; the reload key [R] does nothing (review S1).
#   F  the "before rewind" backup belongs to one story (review B1): another story's is never offered or restored, new_story
#      and a rewind that needs its place move it to the dated folder; saves from before the story ids.
#   G  the real progress survives every order of rewinds, replays and restarts (reviews B2, M6): a poorer run to the same
#      beat never takes its place, CHƠI LẠI writes neither the backup nor a dated copy; QUAY VỀ keeps the backup until the story runs (M5).
# Run:  bash tools/gdtest.sh tests/test_feats.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const M: String = "res://scripts/story/missions/"
## The mission script behind each mission beat kind that StoryRoam / the lairs name by a task.
const FIGHTS: Array[String] = ["d1_brawl", "d2_duel", "d4_brawl"]
const BASE_STATS: Array[String] = ["time", "fails", "dmg", "headshots", "counters", "finishers", "sprint_s"]
const ENGINES: Dictionary = {"MissionBikeChase.gd": {"chase": "res://scripts/combat/bike/BikeChase.gd"},
	"MissionTowerParking.gd": {"chase": "res://scripts/combat/bike/BikeChase.gd"},
	"MissionDriftDuel.gd": {"duel": "res://scripts/combat/bike/DriftDuel.gd"},
	"MissionTowerForklift.gd": {"pf": "res://scripts/combat/guns/PlayerForklift.gd"},
	"MissionHack.gd": {"hack": "res://scripts/story/StoryHack.gd"},
	"MissionTowerTyping.gd": {"hack": "res://scripts/story/StoryHack.gd"}}

var fails: Array[String] = []
var sm: Node
var sd: Node


class FakeEngine extends RefCounted:
	var attack_hits: int = 1


class FakeHost extends Node3D:
	var player: ThirdPersonController = null
	var combat: PlayerCombat = null
	var weapons: WeaponDirector = null
	var mounted: bool = false


## A director whose story does not start.
class FlakyDirector extends "res://scripts/story/StoryDirector.gd":
	func continue_story() -> bool:
		return false


class ChaseProbe extends StoryMission:
	var chase: FakeEngine = FakeEngine.new()
	func _cleanup() -> void:
		chase = null                      # the real missions free their engines here


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
	print("  %s %s" % ["ok  " if ok else "FAIL", msg])
	return ok


func _initialize() -> void:
	print("== test_feats")
	call_deferred("_run")


func _run() -> void:
	sm = root.get_node("StageManager")
	sd = root.get_node("StoryDirector")
	sd.set("save_path", TmpUser.file("feats_save.cfg"))
	sd.set("nav_enabled", false)
	StoryChapters.unlocks_path = TmpUser.file("feats_unlocks.cfg")
	StoryChapters.chapters_path = TmpUser.file("feats_chapters.cfg")
	StoryChapters.backup_path = TmpUser.file("feats_backup.cfg")
	Progress.path = TmpUser.file("feats_profile.cfg")
	Progress.reset_for_test()
	Progress.load_now()
	_part_a()
	_part_b()
	await _part_c()
	_part_d()
	await _part_e()
	_part_f()
	_part_g()
	sd.call("reset_state")
	TmpUser.cleanup()
	print("--- FEATS: %s ---" % ("SUCCESS" if fails.is_empty() else "FAIL (%d)" % fails.size()))
	quit(0 if fails.is_empty() else 1)


# ---------------------------------------------------------------------------
# A: the table
# ---------------------------------------------------------------------------
static func plain(s: String) -> bool:
	for i: int in s.length():
		var u: int = s.unicode_at(i)
		if u == 0x2026 or (u >= 0x2190 and u <= 0x2BFF) or u >= 0x1F000:
			return false
	return s == s.strip_edges() and s != ""


func _script_of(beat: String) -> GDScript:
	if beat in FIGHTS:
		return load(M + "MissionFight.gd")
	var b: Dictionary = StoryMissions.beat(beat)
	var task: String = String(b.get("task", b.get("mission", "")))
	if not String(b.get("lair", "")) in ["", "basement", "canal", "tower"]:
		b = b.merged({"lair": ""}, true)       # Day 3's yard is played in free roam
	for host: String in ["res://scripts/story/StoryRoam.gd", "res://scripts/story/StoryBasement.gd",
			"res://scripts/story/StoryCanal.gd", "res://scripts/story/StoryTower.gd"]:
		var lair: String = String({"StoryBasement.gd": "basement", "StoryCanal.gd": "canal", "StoryTower.gd": "tower"}.get(host.get_file(), ""))
		if String(b.get("lair", "")) != lair:
			continue
		var map: Dictionary = (load(host) as GDScript).get_script_constant_map().get("MISSION_SCRIPTS", {})
		if map.has(task):
			return load(String(map[task]))
	return null


static func _has_prop(s: GDScript, prop: String) -> bool:
	for p: Dictionary in s.get_script_property_list():
		if String(p["name"]) == prop:
			return true
	return false


## The mission's source and its parents' up to StoryMission.
static func _source(s: GDScript) -> String:
	var out: String = ""
	var c: Script = s
	while c != null and c.resource_path.get_file() != "StoryMission.gd":
		out += (c as GDScript).source_code
		c = c.get_base_script()
	return out


func _part_a() -> void:
	print("  [part] A table")
	_check(Feats.TABLE.keys() == StoryRank.MISSIONS.keys(), "the 31 ranked beats, in story order")
	_check(Feats.ids().size() == 93, "93 feats (%d)" % Feats.ids().size())
	var names: Dictionary = {}
	var bad: Array[String] = []
	for b: String in Feats.TABLE.keys():
		var rows: Array = Feats.TABLE[b]
		if rows.size() != Feats.PER_BEAT:
			bad.append(b + " rows")
		var s: GDScript = _script_of(b) if b != "d4_escape" else null
		if s == null and b != "d4_escape":
			bad.append(b + " has no mission script")
			continue
		var src: String = _source(s) if s else ""
		for i: int in rows.size():
			var row: Array = rows[i]
			var id: String = Feats.id_of(b, i + 1)
			if names.has(row[0]) and id != "d7_boss2.1":   # "Sạch bong" is the boss one, twice on purpose
				bad.append("%s: the name %s twice" % [id, row[0]])
			names[row[0]] = true
			if not plain(String(row[0])) or not plain(String(row[1])) or String(row[0]).length() > 32 or String(row[1]).length() > 48:
				bad.append(id + " text")
			for c: Array in row[2]:
				var k: String = String(c[0])
				if not String(c[1]) in ["min", "max", "eq", "is", "has"]:
					bad.append(id + " op")
				if b == "d4_escape":
					if not k in ["fails", "batteries"]:
						bad.append("%s reads %s" % [id, k])
				elif k.begins_with("@"):
					var path: PackedStringArray = k.substr(1).split(".")
					var ok: bool = _has_prop(s, path[0])
					if ok and path.size() > 1:
						var eng: String = String((ENGINES.get(s.resource_path.get_file(), {}) as Dictionary).get(path[0], ""))
						ok = eng != "" and _has_prop(load(eng), path[1])
					if not ok:
						bad.append("%s reads %s: %s has no such counter" % [id, k, s.resource_path.get_file()])
				elif not (k in BASE_STATS) and not src.contains("\"%s\"" % k):
					bad.append("%s reads %s: %s never records it" % [id, k, s.resource_path.get_file()])
	_check(bad.is_empty(), "every row is short, plain and reads a stat its mission records (%s)" % str(bad))


# ---------------------------------------------------------------------------
# B: each one fires, once
# ---------------------------------------------------------------------------
static func _stub(row: Array) -> Dictionary:
	var out: Dictionary = {}
	for c: Array in row[2]:
		out[String(c[0])] = [c[2]] if String(c[1]) == "has" else c[2]
	return out


static func _spoil(c: Array) -> Variant:
	match String(c[1]):
		"min":
			return float(c[2]) - 1.0
		"max", "eq":
			return float(c[2]) + 1.0
		"is":
			return not bool(c[2])
	return []


func _part_b() -> void:
	print("  [part] B firing and paying")
	var w0: int = int(sm.get("wallet"))
	var bad: Array[String] = []
	for b: String in Feats.TABLE.keys():
		for i: int in Feats.PER_BEAT:
			var row: Array = Feats.TABLE[b][i]
			var id: String = Feats.id_of(b, i + 1)
			var st: Dictionary = _stub(row)
			if not (i + 1) in Feats.met(b, st):
				bad.append(id + " does not fire")
			if not (i + 1) in Feats.met(b, {}, st):
				bad.append(id + " does not fire from the done info")
			for c: Array in row[2]:
				var off: Dictionary = st.duplicate()
				off[String(c[0])] = _spoil(c)
				if (i + 1) in Feats.met(b, off):
					bad.append("%s fires with %s off" % [id, c[0]])
				off.erase(String(c[0]))
				if not String(c[0]) in Feats.COUNTS and (i + 1) in Feats.met(b, off):
					bad.append("%s fires without %s" % [id, c[0]])
			var fresh: Array[Dictionary] = Feats.record(b, st)
			if not fresh.any(func(f: Dictionary) -> bool: return String(f["id"]) == id) and not Feats.owned(b, i + 1):
				bad.append(id + " not recorded")
			if not Feats.record(b, st).is_empty():
				bad.append(id + " recorded twice")
	_check(bad.is_empty(), "each feat fires from a stub, and only then (%s)" % str(bad))
	_check(Payouts.FEAT == 30 and int(sm.get("wallet")) == w0 + 93 * Payouts.FEAT, "93 x %d Cóc Vàng, each once (+%d)" % [Payouts.FEAT, int(sm.get("wallet")) - w0])
	_check(Progress.count("feat") == 93 and Feats.count("d1_brawl") == 3 and Feats.text("d1_brawl") == "3/3" and Feats.text("d0_wake") == "", "ticked in [done] feat; count and text")
	Feats.register_groups()
	var g: Array = Progress.groups().filter(func(x: Dictionary) -> bool: return x["id"] == "feat")
	_check(g.size() == 1 and int(g[0]["total"]) == 93, "the ledger group 'feat' of 93")
	_check(Feats.record("d0_wake", {"dmg": 0.0}).is_empty(), "an unranked beat has none")
	_check(not (1 in Feats.met("d2_duel", {})), "a run without a dmg stat is not a clean run")
	_check(3 in Feats.met("d2_drift", {"time": 5.0}), "a count nobody wrote is 0 (no kick landed)")


# ---------------------------------------------------------------------------
# C: a mission
# ---------------------------------------------------------------------------
func _fresh_profile(n: String) -> void:
	Progress.path = TmpUser.file(n)
	Progress.reset_for_test()
	Progress.load_now()


func _part_c() -> void:
	print("  [part] C StoryMission")
	_fresh_profile("feats_c.cfg")
	_check(Feats.count("d2_chase") == 0 and Feats.text("d2_chase") == "0/3", "a profile from before has none")
	var host := FakeHost.new()
	root.add_child(host)
	host.combat = PlayerCombat.new()
	host.combat.process_mode = Node.PROCESS_MODE_DISABLED
	host.add_child(host.combat)
	var m := ChaseProbe.new()
	m.setup(host, {"id": "d2_chase", "title": "Bầy Sói"}, {"manual": true})
	host.add_child(m)
	StoryRankCard.skip_all = false
	m.begin()
	m.advance(10.0)
	for i: int in 3:
		host.combat.countered.emit(null)
	host.combat.finisher.emit(null)
	m.finish({"takedowns": 1, "escaped": 0})
	_check(int(m.stats.get("counters", 0)) == 3 and int(m.stats.get("finishers", 0)) == 1, "counters and finishers are tallied (%s)" % str(m.stats))
	_check(int(m.stats.get("@chase.attack_hits", -1)) == 1, "the engine's counter is read before the mission frees it")
	var got: Array = m.feats_new.map(func(f: Dictionary) -> String: return String(f["id"]))
	_check(got == ["d2_chase.2", "d2_chase.3"], "two feats earned (%s)" % str(got))
	host.combat.countered.emit(null)
	_check(int(m.stats["counters"]) == 3 and not host.combat.countered.is_connected(m._on_tally_counter), "the tally lets go at the end")
	var lines: Array[String] = m.rank_card.extra_texts if m.rank_card else ([] as Array[String])
	_check(lines.size() == 3 and lines[0] == "+30 Cóc Vàng · Không sót con nào" and lines[2].begins_with("Chưa có · Dọn đường: "), "the card: %s" % str(lines))
	_check(m.rank_card != null and m.rank_card.actions.is_empty(), "no rewind, no actions")
	_check(Feats.card_lines("d2_chase", [])[1] == "Đã có · Không sót con nào", "a later run reads 'Đã có'")
	StoryRankCard.skip_all = true
	host.queue_free()
	await process_frame


func _part_d() -> void:
	print("  [part] D night escape, chapter row")
	_fresh_profile("feats_d.cfg")
	sd.call("new_story", {"female": false, "name": "Khoa", "variant": 0, "hair_style": "short", "hair_color": 0, "skin": 1})
	sd.set("step", "d4_escape")
	sd.call("on_horror_result", 0, false)
	_check(Feats.owned("d4_escape", 1) and Feats.count("d4_escape") == 1, "never caught: d4_escape.1 only (no scene, no batteries read)")
	Feats.record("d4_escape", {"fails": 2, "batteries": 3})
	_check(ChapterSelect.feats_text("d4_escape") == "Thành tích 2/3", "the row text (%s)" % ChapterSelect.feats_text("d4_escape"))
	# its results card (review S2): the feat lines, and the two choices of a rewound story
	_fresh_profile("feats_d2.cfg")
	_check(Feats.horror_stats(null, 1) == {"fails": 1}, "no scene: no batteries read")
	sd.call("new_story", {"female": false, "name": "Khoa", "variant": 0, "hair_style": "short", "hair_color": 0, "skin": 1})
	_walk("d5_duel")
	_check(StoryChapters.rewind(sd, "d4_escape"), "rewound to d4_escape")
	sm.set("story_context", {})
	StoryRankCard.skip_all = false
	var esc := StoryNightEscape.new()
	esc.result_caught = 0
	var c: StoryRankCard = esc._make_rank_card()
	_check(c.extra_texts.size() == 3 and c.extra_texts[0].begins_with("+30 Cóc Vàng") and c.extra_texts[1].begins_with("Chưa có"), "the feat lines (%s)" % str(c.extra_texts))
	_check(c.actions.map(func(a: Dictionary) -> String: return String(a["key"])) == ["Enter", "L", "V"], "the three choices")
	_check(String((sd.get("ranks") as Dictionary).get("d4_escape", "")) == "S", "the rank is recorded before the card, like a mission's")
	var w: int = int(sm.get("wallet"))
	sd.call("on_horror_result", 0, false)
	_check(int(sm.get("wallet")) == w and String(sd.get("step")) != "d4_escape", "TIẾP TỤC: the hand-off pays nothing twice")
	StoryChapters.rewind(sd, "d4_escape")
	var n: Array[int] = [0]
	c.closed.connect(func() -> void: n[0] += 1)
	root.add_child(c)
	_check(c.run_action("V") and n[0] == 0 and String(sd.get("step")) == "d5_duel", "QUAY VỀ leaves without the hand-off")
	StoryRankCard.skip_all = true
	esc.free()


# ---------------------------------------------------------------------------
# E: the rewind card
# ---------------------------------------------------------------------------
func _walk(to: String) -> void:
	var n: int = 0
	while String(sd.get("step")) != to and n < 200:
		sd.call("complete_step", String(sd.get("step")))
		n += 1


func _card() -> StoryRankCard:
	var c: StoryRankCard = StoryRankCard.make(StoryRank.evaluate("d1_brawl", {"time": 60.0, "dmg": 10.0}), "Ba shipper", "")
	c.actions = StoryRankCard.rewind_actions(sd, "d1_brawl")
	c.set_meta("closed", 0)
	c.closed.connect(func() -> void: c.set_meta("closed", int(c.get_meta("closed")) + 1))
	root.add_child(c)
	return c


func _tap(c: StoryRankCard, code: Key) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.pressed = down
		c._input(ev)


func _wait(s: float) -> void:
	var until: int = Time.get_ticks_msec() + int(s * 1000.0)   # the card's own clock
	while Time.get_ticks_msec() < until:
		await process_frame


## Review S1: CHƠI LẠI and QUAY VỀ need a second press; [R] (reload) does nothing.
func _asks_first() -> void:
	StoryChapters.rewind(sd, "d1_brawl")
	var c: StoryRankCard = _card()
	for t: String in c.texts():
		_check(plain(t) or t in ["", " "], "plain: " + t)
	await _wait(StoryRankCard.ARM_S + 0.05)
	sd.set("last_nav", "")
	_tap(c, KEY_R)
	_check(c.is_open and c.asking == "" and String(sd.get("last_nav")) == "", "[R], the reload key, does nothing")
	_tap(c, KEY_L)
	_tap(c, KEY_L)
	_check(c.is_open and c.asking == "L" and String(sd.get("last_nav")) == "", "[L] twice at once only asks")
	_check(c.ask_label.text == StoryRankCard.T_ASK_AGAIN and (c.action_buttons["L"] as Button).text == "[L] BẤM LẦN NỮA", "the question is on the card")
	await _wait(StoryRankCard.ASK_GAP_S + 0.05)
	_tap(c, KEY_V)
	_check(c.is_open and c.asking == "V" and (c.action_buttons["L"] as Button).text == "[L] CHƠI LẠI" and c.ask_label.text == StoryRankCard.T_ASK_BACK, "another key asks its own question")
	await _wait(StoryRankCard.ASK_GAP_S + 0.05)
	(c.action_buttons["V"] as Button).pressed.emit()
	_check(not c.is_open and String(sd.get("step")) == "d2_drift" and not StoryChapters.has_backup(sd), "the second press goes back")
	StoryChapters.rewind(sd, "d1_brawl")
	var c2: StoryRankCard = _card()
	await _wait(StoryRankCard.ARM_S + 0.05)
	_tap(c2, KEY_V)
	_tap(c2, KEY_ENTER)
	_check(not c2.is_open and c2.acted == "Enter" and int(c2.get_meta("closed")) == 1 and StoryChapters.has_backup(sd), "[Enter] goes on without asking")
	StoryChapters.restore_backup(sd)


func _part_e() -> void:
	print("  [part] E the rewind card")
	sd.call("new_story", {"female": false, "name": "Khoa", "variant": 0, "hair_style": "short", "hair_color": 0, "skin": 1})
	_walk("d2_drift")
	sd.call("save_game")
	_check(StoryRankCard.rewind_actions(sd, "d2_drift").is_empty(), "no backup: a plain card")
	_check(StoryChapters.rewind(sd, "d1_brawl") and String(sd.get("step")) == "d1_brawl", "rewound from d2_drift to d1_brawl")
	var a: Array = StoryRankCard.rewind_actions(sd, "d1_brawl")
	var keys: Array = a.map(func(x: Dictionary) -> String: return "%s %s" % [x["key"], x["label"]])
	_check(keys == ["Enter TIẾP TỤC", "L CHƠI LẠI", "V QUAY VỀ TIẾN ĐỘ"], "the three actions (%s)" % str(keys))
	var c1: StoryRankCard = _card()
	sd.set("last_nav", "")
	_check(c1.run_action("L") and int(c1.get_meta("closed")) == 0 and String(sd.get("step")) == "d1_brawl" and String(sd.get("last_nav")) == "roam",
		"CHƠI LẠI: the same beat again, the mission's done never fires")
	_check(StoryChapters.has_backup(sd), "the real progress is still backed up")
	var c2: StoryRankCard = _card()
	_check(c2.run_action("Enter") and int(c2.get_meta("closed")) == 1, "TIẾP TỤC closes like any card")
	var c3: StoryRankCard = _card()
	_check(c3.run_action("V") and int(c3.get_meta("closed")) == 0 and String(sd.get("step")) == "d2_drift" and not StoryChapters.has_backup(sd),
		"QUAY VỀ TIẾN ĐỘ: back at d2_drift (%s)" % String(sd.get("step")))
	_check(StoryRankCard.rewind_actions(sd, "d2_drift").is_empty(), "back at the real progress: a plain card again")
	var c4: StoryRankCard = StoryRankCard.make(StoryRank.evaluate("d1_brawl", {"time": 60.0}), "Ba shipper", "")
	c4.actions = [{"key": "V", "label": "x", "instead": true, "fn": func() -> bool: return false}]
	var n4: Array[int] = [0]
	c4.closed.connect(func() -> void: n4[0] += 1)
	root.add_child(c4)
	_check(c4.run_action("V") and n4[0] == 1, "a refused action goes on like TIẾP TỤC")
	await _asks_first()
	# the story caught up with the backup: no offer
	StoryChapters.rewind(sd, "d1_brawl")
	_walk("d2_bridge")
	_check(StoryRankCard.rewind_actions(sd, "d2_bridge").is_empty(), "past the backup: a plain card")
	await process_frame


# ---------------------------------------------------------------------------
# F: one backup, one story
# ---------------------------------------------------------------------------
const CU: Dictionary = {"female": false, "name": "Cu", "variant": 0, "hair_style": "short", "hair_color": 0, "skin": 1}
const MOI: Dictionary = {"female": true, "name": "Moi", "variant": 1, "hair_style": "bob", "hair_color": 2, "skin": 2}


func _read(path: String) -> Dictionary:
	return sd.call("read_save", path, false)


func _backup() -> Dictionary:
	return _read(StoryChapters.backup_path)


## The retired backups in the dated folder: [state].
func _retired() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f: String in DirAccess.get_files_at(StoryChapters.backups_dir):
		if f.begins_with("story_before_rewind_"):
			out.append(_read(StoryChapters.backups_dir + f))
	return out


## No save, no backup, empty dated folder.
func _clean_slate() -> void:
	sd.call("reset_state")
	for p: String in [String(sd.get("save_path")), StoryChapters.backup_path]:
		DirAccess.remove_absolute(p)
	for f: String in DirAccess.get_files_at(StoryChapters.backups_dir):
		DirAccess.remove_absolute(StoryChapters.backups_dir + f)


## To the main menu, and the game started again (nothing is left in memory).
func _quit_and_reload() -> void:
	sd.call("on_leave_to_menu")
	sd.call("reset_state")
	_check(bool(sd.call("continue_story")), "the save continues after a restart")


func _strip_id(path: String) -> void:
	var c: ConfigFile = SaveFile.load_cfg(path)
	var d: Dictionary = str_to_var(String(c.get_value("story", "data")))
	d.erase("story_id")
	c.set_value("story", "data", var_to_str(d))
	SaveFile.write(c, path)


func _part_f() -> void:
	print("  [part] F one backup, one story")
	StoryChapters.backups_dir = TmpUser.dir("feats_backups")
	# the reviewer's probe: "Cu" finished with ending C, rewound, dropped; "Moi" is another story
	for finished: bool in [true, false]:
		var tag: String = "finished" if finished else "unfinished"
		_clean_slate()
		sd.call("new_story", CU)
		_walk("d5_duel")
		if finished:
			sd.set("ending", "C")
		sd.call("save_game")
		_check(StoryChapters.rewind(sd, "d1_brawl") and StoryChapters.has_backup(sd), "%s: Cu rewinds, the backup is his" % tag)
		sd.call("on_leave_to_menu")
		sd.call("reset_state")
		_check(StoryChapters.has_backup(sd), "%s: CHỌN CẢNH offers it from the menu" % tag)
		sd.call("new_story", MOI)
		_check(not StoryChapters.has_backup(sd) and not FileAccess.file_exists(StoryChapters.backup_path), "%s: new_story clears the backup's place" % tag)
		var kept: Array[Dictionary] = _retired()
		_check(kept.size() == 1 and String((kept[0]["protagonist"] as Dictionary)["name"]) == "Cu" and String(kept[0]["step"]) == "d5_duel",
			"%s: Cu's real progress is in the dated folder" % tag)
		_walk("d2_duel")
		_check(StoryRankCard.rewind_actions(sd, "d2_duel").is_empty() and not StoryChapters.restore_backup(sd), "%s: Moi's card is a plain one" % tag)
		_check(String(sd.get("step")) == "d2_duel" and String(_read(String(sd.get("save_path")))["step"]) == "d2_duel", "%s: Moi's save is untouched" % tag)
		# Moi rewinds inside her own story: her own progress is what gets backed up, whatever is further
		_walk("d3_boss")
		_check(StoryChapters.rewind(sd, "d2_duel"), "%s: Moi rewinds" % tag)
		_check(String((_backup()["protagonist"] as Dictionary)["name"]) == "Moi" and String(_backup()["step"]) == "d3_boss", "%s: her backup" % tag)
		_check(StoryChapters.restore_backup(sd) and String(sd.get("step")) == "d3_boss", "%s: and back" % tag)
	# a backup of another story still in its place (it could not be moved, an old build left it): refused, then moved
	_clean_slate()
	sd.call("new_story", CU)
	_walk("d5_duel")
	var foreign: Dictionary = sd.call("to_dict")
	sd.call("new_story", MOI)
	_walk("d3_boss")
	var hers: Dictionary = sd.call("to_dict")
	sd.call("from_dict", foreign)
	sd.call("save_game", StoryChapters.backup_path)
	sd.call("from_dict", hers)
	sd.set("active", true)
	_check(not StoryChapters.has_backup(sd) and not StoryChapters.restore_backup(sd), "another story's backup is not offered")
	_check(FileAccess.file_exists(StoryChapters.backup_path), "and stays where it is")
	_check(StoryChapters.rewind(sd, "d2_duel") and String((_backup()["protagonist"] as Dictionary)["name"]) == "Moi", "a rewind backs up this story though Cu's was further")
	_check(_retired().any(func(d: Dictionary) -> bool: return String(d["step"]) == "d5_duel"), "Cu's went to the dated folder first")
	# old saves carry no id: the hero tells the story
	_clean_slate()
	sd.call("new_story", CU)
	_walk("d3_boss")
	StoryChapters.rewind(sd, "d1_brawl")
	sd.call("on_leave_to_menu")
	_strip_id(String(sd.get("save_path")))
	_strip_id(StoryChapters.backup_path)
	sd.call("reset_state")
	_check(StoryChapters.has_backup(sd), "no ids, the same hero: offered from the menu")
	_check(bool(sd.call("continue_story")) and String(sd.get("story_id")).begins_with("old-"), "an old save gets its id when it is loaded")
	_walk("d2_duel")
	_check(StoryChapters.has_backup(sd) and StoryRankCard.rewind_actions(sd, "d2_duel").size() == 3, "and still offered once the save has its id")
	_check(StoryChapters.restore_backup(sd) and String(sd.get("step")) == "d3_boss", "restored")
	StoryChapters.rewind(sd, "d1_brawl")
	_strip_id(StoryChapters.backup_path)
	sd.call("from_dict", hers)
	sd.set("active", true)
	sd.call("save_game")
	_strip_id(String(sd.get("save_path")))
	sd.call("reset_state")
	_check(not StoryChapters.has_backup(sd) and FileAccess.file_exists(StoryChapters.backup_path), "no ids, another hero: not offered, kept")
	# the save is gone: the backup is all there is
	DirAccess.remove_absolute(String(sd.get("save_path")))
	_check(StoryChapters.has_backup(sd) and StoryChapters.restore_backup(sd) and String(sd.get("step")) == "d3_boss", "no save at all: the backup is offered")
	_check(not StoryChapters.has_backup(sd), "and used up")


# ---------------------------------------------------------------------------
# G: the real progress is never lost
# ---------------------------------------------------------------------------
## Cu at d3_boss with every crate smashed and the manifest (E4) taken: the real progress of the reviewer's probe B2.
func _rich() -> void:
	_clean_slate()
	sd.call("new_story", CU)
	_walk("d3_crates")
	(sd.get("flags") as Dictionary)["d3_all_crates"] = true
	sd.call("complete_step", "d3_crates")
	sd.call("add_evidence", "E4")
	(sd.get("flags") as Dictionary)["d3_manifest"] = true
	sd.call("save_game")
	_check(String(sd.get("step")) == "d3_boss" and bool(sd.call("has_evidence", "E4")), "the real progress: d3_boss with E4")


func _is_rich(d: Dictionary) -> bool:
	return String(d.get("step", "")) == "d3_boss" and "E4" in d.get("evidence", []) and bool((d.get("flags", {}) as Dictionary).get("d3_all_crates", false))


func _dated() -> int:
	return DirAccess.get_files_at(StoryChapters.backups_dir).size()


## `key` on the results card of the beat the story is at.
func _press(key: String) -> bool:
	var c: StoryRankCard = StoryRankCard.make(StoryRank.evaluate("d1_brawl", {"time": 60.0}), "x", "")
	c.actions = StoryRankCard.rewind_actions(sd, String(sd.get("step")))
	root.add_child(c)
	var ok: bool = c.run_action(key)
	if is_instance_valid(c) and c.is_open:
		c.skip()
	return ok


func _part_g() -> void:
	print("  [part] G the real progress is never lost")
	# the reviewer's probe: CHƠI LẠI after a poorer win of the same beat, then QUAY VỀ
	_rich()
	_check(StoryChapters.rewind(sd, "d3_crates"), "rewound to d3_crates")
	sd.call("save_game")
	sd.call("complete_step", "d3_crates")
	_check(String(sd.get("step")) == "d3_boss" and not bool(sd.call("has_evidence", "E4")), "won again, without E4")
	_check(StoryChapters.rewind(sd, "d3_crates", true) and _is_rich(_backup()), "CHƠI LẠI: the backup still has E4")
	_check(StoryChapters.restore_backup(sd) and _is_rich(sd.call("to_dict")), "QUAY VỀ: E4 is back")
	# the same from CHỌN CẢNH
	StoryChapters.rewind(sd, "d3_crates")
	sd.call("complete_step", "d3_crates")
	_check(StoryChapters.rewind(sd, "d3_crates") and _is_rich(_backup()), "CHỌN CẢNH at the same beat but poorer: the backup stays")
	# twice in a row
	_rich()
	_check(StoryChapters.rewind(sd, "d2_duel") and StoryChapters.rewind(sd, "d1_brawl") and _is_rich(_backup()), "two rewinds in a row: the backup is the real progress")
	# restarts in between
	_quit_and_reload()
	_check(String(sd.get("step")) == "d1_brawl" and _is_rich(_backup()), "quit and reload: the rewound story, the same backup")
	_check(_press("V") and _is_rich(sd.call("to_dict")) and _is_rich(_read(String(sd.get("save_path")))), "then QUAY VỀ: the real progress, in memory and on disk")
	# replays, a restart, and back
	StoryChapters.rewind(sd, "d1_brawl")
	var n0: int = _dated()
	var raw: PackedByteArray = FileAccess.get_file_as_bytes(StoryChapters.backup_path)
	for i: int in 3:
		var again: String = String(sd.get("step"))
		_check(StoryRankCard.rewind_actions(sd, again).size() == 3 and StoryChapters.rewind(sd, again, true), "replay %d" % (i + 1))
	_check(_dated() == n0, "replays add no dated copy (%d, %d)" % [n0, _dated()])
	_check(FileAccess.get_file_as_bytes(StoryChapters.backup_path) == raw, "and never write the backup")
	_quit_and_reload()
	_check(_press("V") and _is_rich(sd.call("to_dict")), "QUAY VỀ after the replays and a restart")
	_check(not StoryChapters.rewind(sd, "d1_brawl", true) and _is_rich(sd.call("to_dict")), "no backup: the card's replay is refused, nothing changes")
	# a new story after a rewind: covered with its content in F; here the retired file still restores by hand
	StoryChapters.rewind(sd, "d1_brawl")
	sd.call("new_story", MOI)
	_check(_retired().any(func(d: Dictionary) -> bool: return _is_rich(d)), "new_story after a rewind: the real progress, E4 too, is in the dated folder")
	# further than the backup: it is the real progress now
	_rich()
	StoryChapters.rewind(sd, "d3_crates")
	_walk("d4_canteen")
	_check(StoryChapters.rewind(sd, "d1_brawl") and String(_backup()["step"]) == "d4_canteen", "past the backup: the new progress takes its place")
	# a backup that cannot be written stops the rewind before anything changes
	_rich()
	var good: String = StoryChapters.backup_path
	StoryChapters.backup_path = TmpUser.root_dir() + "/no_such_dir/backup.cfg"
	_check(not StoryChapters.rewind(sd, "d1_brawl") and _is_rich(sd.call("to_dict")) and _is_rich(_read(String(sd.get("save_path")))), "no backup possible: no rewind")
	StoryChapters.backup_path = good
	# the backup goes only once the restored story runs (review M5)
	StoryChapters.rewind(sd, "d1_brawl")
	var flaky := FlakyDirector.new()
	flaky.save_path = String(sd.get("save_path"))
	_check(not StoryChapters.restore_backup(flaky) and _is_rich(_backup()), "the story did not start: the backup is still there")
	flaky.free()
	_check(StoryChapters.has_backup(sd) and StoryChapters.restore_backup(sd) and _is_rich(sd.call("to_dict")) and not StoryChapters.has_backup(sd),
		"the second try works, then it is used up")
