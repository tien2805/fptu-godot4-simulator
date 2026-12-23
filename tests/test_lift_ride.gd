# File: res://tests/test_lift_ride.gd
# Headless test of the Day 7 lift rides (Wave 11 stream story2, spec 17.7; scripts/story/LiftRide.gd, StoryTower.start_lift):
#   A  the data: a ride for each of the six changes of floor of a full Day 7 and for no other pair, 10-15 s, a chat for each
#      floor it goes to (both speakers, lines of at most 60 characters, the last one said before the doors open), the floor
#      number from the old floor to the new one, d7_lift an optional owner slot
#   B  a ride in the real tower scene: the floor won -> the cabin, the hero on its floor and free to walk (the walls hold),
#      emotes play, the 08:00 clock stands still, the health comes back, the control card shows here (not again on the
#      floor), the intercom types, one ding, then the next mission on its floor
#   C  [Enter] skips: full health, one ding, the mission starts; not in the first ARM_S
#   D  no ride: a scene opened on a beat (TIẾP TỤC), a retry, two tasks on one floor
# Run:  godot --headless --path . --script tests/test_lift_ride.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const TOWER: String = "res://scenes/story/StoryTower.tscn"
const DT: float = 1.0 / 60.0
const TASKS: Array[String] = ["parking", "warehouse", "servers", "mannequins", "lasers", "boss_guns", "boss_dark", "boss_saber", "typing"]
var fails: int = 0
var sd: Node
var tw: StoryTower


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("  ok   ", msg)
	else:
		fails += 1
		print("  FAIL ", msg)


func _initialize() -> void:
	_run()


func _frames(n: int, physics: bool = false) -> void:
	for i: int in n:
		if physics:
			await physics_frame
		else:
			await process_frame


func _run() -> void:
	print("--- LIFT RIDE ---")
	await process_frame
	sd = root.get_node("StoryDirector")
	sd.set("save_path", TmpUser.file("story.cfg"))
	sd.set("nav_enabled", false)
	StoryChapters.unlocks_path = TmpUser.file("unlocks.cfg")
	StoryChapters.chapters_path = TmpUser.file("chapters.cfg")
	StoryChapters.backup_path = TmpUser.file("backup.cfg")
	Progress.path = TmpUser.file("progress.cfg")
	StoryTower.test_opts = {"missions": {"manual": true, "manual_replay": true, "manual_card": true, "seed": 3},
		"cine": {"manual": true, "music": false}, "capture_mouse": false, "go_roam": false, "lift": true, "cards": true}
	_a_data()
	await _b_ride()
	await _c_skip()
	await _d_none()
	StoryTower.test_opts = {}
	TmpUser.cleanup()
	print("--- LIFT RIDE: %s ---" % ("SUCCESS" if fails == 0 else "FAIL (%d)" % fails))
	quit(0 if fails == 0 else 1)


func _a_data() -> void:
	print("A. data")
	var pairs: Array[String] = []
	for i: int in range(1, TASKS.size()):
		if LiftRide.needed(TASKS[i - 1], TASKS[i]):
			pairs.append(TASKS[i])
	_check(pairs == ["warehouse", "servers", "mannequins", "lasers", "boss_saber", "typing"], "six rides in a full Day 7 (%s)" % str(pairs))
	_check(not LiftRide.needed("", "warehouse") and not LiftRide.needed("lasers", "boss_guns") and not LiftRide.needed("parking", "nope"),
		"no ride without a floor won, on the same floor or for an unknown task")
	_check(LiftRide.LEN >= 10.0 and LiftRide.LEN <= 15.0, "10-15 s (%.1f)" % LiftRide.LEN)
	var bad: Array[String] = []
	for task: String in pairs:
		var fl: String = LairTower.floor_of(task)
		var rows: Array = LiftRide.LINES.get(fl, [])
		var who: Dictionary = {}
		var last: float = -9.0
		for r: Array in rows:
			who[r[1]] = true
			if String(r[2]).length() > 60:
				bad.append("%s: %s (%d)" % [fl, r[2], String(r[2]).length()])
			if float(r[0]) < last + 2.5:
				bad.append(fl + " too close")
			last = float(r[0])
		if rows.size() < 3 or who.size() < 2 or last > LiftRide.LEN - 2.5:
			bad.append(fl + " shape")
	_check(bad.is_empty(), "each floor has its own chat, both speakers, lines <= 60 (%s)" % str(bad))
	_check(MusicDirector.OPTIONAL_SLOTS.has("d7_lift") and not MusicDirector.SLOTS.has("d7_lift"), "d7_lift is an optional owner slot")


## The tower on `step`; `won` = the task just won there.
func _open(step: String) -> void:
	if tw and is_instance_valid(tw):
		tw.queue_free()
		await _frames(3)
	sd.call("new_story", {"female": false, "name": "An", "variant": 0, "hair_style": "short", "hair_color": 0, "skin": 1})
	var d: Dictionary = sd.call("to_dict")
	d["step"] = step
	d["day"] = 7
	(d["flags"] as Dictionary)[Day7Clock.FLAG] = 900.0
	sd.call("from_dict", d)
	tw = (load(TOWER) as PackedScene).instantiate()
	root.add_child(tw)
	await _mission()


func _mission(cap: int = 200) -> void:
	for i: int in cap:
		if tw.mission_node != null and is_instance_valid(tw.mission_node):
			return
		await process_frame


## The running mission is won the way StoryTower hears it.
func _win() -> void:
	tw.call("_on_mission_done", {}, tw.mission_beat)
	for i: int in 60:
		await process_frame
		if tw.lift != null or tw.mission_node != null:
			return


func _key(code: Key) -> void:
	var k := InputEventKey.new()
	k.keycode = code
	k.physical_keycode = code
	k.pressed = true
	root.push_input(k)


func _b_ride() -> void:
	print("B. a ride")
	await _open("d7_warehouse")
	_check(tw.mission_node is MissionTowerForklift and tw.lift == null and tw.lifts == 0, "opened on the warehouse: the mission, no ride")
	tw.combat.hp = 20.0
	await _win()
	var l: LiftRide = tw.lift
	_check(l != null and tw.mission_node == null and String(sd.get("step")) == "d7_servers", "the floor won: the lift, no mission")
	if l == null:
		return
	_check(l.from_floor == "warehouse" and l.to_floor == "servers", "warehouse -> servers")
	var clock0: float = Day7Clock.remaining(sd)
	_check(tw.control_card != null and is_instance_valid(tw.control_card) and tw.control_card.visible, "the sword card shows in the lift")
	_check(l.floor_label.text == "TẦNG %d" % int(LiftRide.FLOOR_NO["warehouse"]) and l.display.text == str(int(LiftRide.FLOOR_NO["warehouse"])), "the number starts at the old floor")
	# the hero stands and walks in the cabin
	var p: ThirdPersonController = tw.player
	await _frames(20, true)
	_check(p.is_on_floor() and absf(p.global_position.y) < 0.2 and p.controls_enabled and p.visible, "he stands on the cabin floor, controls on")
	var at: Vector3 = p.global_position
	p.input_override = Vector2(1.0, 0.0)
	await _frames(30, true)
	_check(p.global_position.distance_to(at) > 0.5, "he walks (%.2f m)" % p.global_position.distance_to(at))
	for dir: Vector2 in [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]:
		p.input_override = dir
		await _frames(50, true)
	var loc: Vector3 = p.global_position - l.global_position
	_check(absf(loc.x) < LiftRide.W * 0.5 and absf(loc.z) < LiftRide.D * 0.5 and absf(loc.y) < 0.3, "the walls hold him (%s)" % str(loc))
	p.input_override = Vector2.ZERO
	await _frames(20, true)
	p.input_override = null
	_check(tw.weapons_blocked() and not l.emotes.is_blocked(), "no weapons, emotes allowed")
	var played: bool = l.emotes.play(0)
	await _frames(4)
	await _frames(4, true)
	_check(played and l.emotes.active, "an emote plays")
	var said0: int = l.said
	var typed: bool = false
	var hud_ok: bool = false
	var hp_mid: float = 0.0
	while not l.over and l.t < LiftRide.LEN + 1.0:
		l.advance(DT)
		if l.said > said0 and l.panel.visible and l.line_label.text.length() > 10:
			typed = true
		if l.t > 6.0 and hp_mid == 0.0:
			hp_mid = tw.combat.hp
			hud_ok = l.floor_panel.visible and l.hint.visible
			_check(int(l.number_at(l.t)) > int(LiftRide.FLOOR_NO["warehouse"]), "the number ticks (%s)" % l.floor_label.text)
	_check(l.over and not l.skipped and absf(l.t - LiftRide.LEN) < 0.1, "it ends by itself after LEN")
	_check(typed and l.said == (LiftRide.LINES["servers"] as Array).size(), "the whole chat over the intercom")
	_check(hp_mid > 20.0 and is_equal_approx(tw.combat.hp, tw.combat.max_hp), "the health comes back (%.0f, %.0f of %.0f)" % [hp_mid, tw.combat.hp, tw.combat.max_hp])
	_check(hud_ok and l.floor_label.text == "TẦNG %d" % int(LiftRide.FLOOR_NO["servers"]) and l.dings == 1, "the new floor's number, one ding")
	_check(not l.emotes.active, "the emote ended with the ride")
	_check(is_equal_approx(Day7Clock.remaining(sd), clock0), "the 08:00 clock did not tick")
	await _mission()
	_check(tw.mission_node is MissionTowerKatana and tw.level.current_floor == "servers", "then the server floor")
	_check(tw.control_card == null or not is_instance_valid(tw.control_card) or tw.control_card.is_queued_for_deletion(), "its card does not show twice")
	_check(tw.lift == null and tw.lifts == 1 and tw.player.global_position.distance_to(LiftRide.AT) > 100.0, "the hero is on the floor, the cabin is gone")


func _c_skip() -> void:
	print("C. [Enter]")
	tw.combat.hp = 30.0
	await _win()
	var l: LiftRide = tw.lift
	_check(l != null and l.to_floor == "mannequins", "the next ride")
	if l == null:
		return
	var clock0: float = Day7Clock.remaining(sd)
	_key(KEY_ENTER)
	_check(not l.over, "not in the first %.1f s" % LiftRide.ARM_S)
	while l.t < 1.0:
		l.advance(DT)
	_key(KEY_ENTER)
	_check(l.over and l.skipped and l.dings == 1, "skipped, one ding")
	_check(is_equal_approx(tw.combat.hp, tw.combat.max_hp), "full health all the same")
	_check(is_equal_approx(Day7Clock.remaining(sd), clock0), "the clock did not tick")
	await _mission()
	_check(tw.mission_node is MissionTowerStealth, "the next mission")


func _d_none() -> void:
	print("D. no ride")
	var n: int = tw.lifts
	tw.mission_node.fail("test", "TOANG!")
	await _frames(3)
	if tw.fail_ui and tw.fail_ui.visible:
		tw.fail_ui.press_retry()
	await _frames(20)
	_check(tw.lift == null and tw.lifts == n and tw.mission_node is MissionTowerStealth, "a retry stays on its floor")
	await _open("d7_boss1")
	_check(tw.lifts == 0 and tw.mission_node is MissionBossGuns, "TIẾP TỤC on a floor: no ride")
	await _open("d7_lasers")
	await _win()
	_check(tw.lift == null and tw.lifts == 0 and tw.mission_node is MissionBossGuns, "lasers -> the vase hall: the same floor")
	tw.queue_free()
	await _frames(3)
