# File: res://tests/test_stage2_stairs.gd
# Màn 2 "TRỄ HỌC!" (Wave 9 stream dojo, spec 8.2): the parking duel is gone, the scene opens straight into the run.
#   1. The scene starts in the run (no card swipe, no rival; the bike parked in its bay, locked).
#   2. A clean bot (lane changes, jumps, slides, the long jump on the "NHẢY!" strip) reaches Lab 402 in time: a win, no
#      stumble at the crowd, paper cups picked up (each +0.3 s).
#   3. The crowd: a plain jump into it is a stumble; the long jump from the strip clears it.
#   4. The vending machine (Cóc Mart 24h): [E] far from it does nothing; beside it with an empty wallet the stall refuses;
#      with the money it sells a Quái Thú (the wallet pays the stall price, stamina full, the "Hăng máu" buff); after a
#      retry the drunk can is gone and the machine sells nothing.
#   5. The record: Progress stat RECORD_STAT keeps the smallest time.
#   6. The story run: only before the classroom class; the context's "run" is read; a tap of [Tab] does nothing, [Tab]
#      held skips with no extras, in time gives +20 CV and one free miss, late gives "late"; run_first() refuses outside
#      a story.
# Run: bash tools/gdtest.sh tests/test_stage2_stairs.gd <log>
extends SceneTree

const STAGE_PATH: String = "res://scenes/Stage2_Parking.tscn"
const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
var failures: Array[String] = []
## The stage (untyped: a Stage2_Parking type here would compile it before the autoloads).
var stage: Node3D
var K: Dictionary = {}                   # the stage script's constants
var sm: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> bool:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		failures.append(what)
	return ok


func _frames(n: int) -> void:
	for i: int in n:
		await physics_frame


func _run() -> void:
	print("--- TEST MÀN 2: TRỄ HỌC! (THE RUN) ---")
	sm = root.get_node("StageManager")
	root.get_node("StoryDirector").set("save_path", TmpUser.file("stairs_save.cfg"))
	StoryChapters.unlocks_path = TmpUser.file("stairs_unlocks.cfg")
	Progress.path = TmpUser.file("stairs_profile.cfg")
	Perks.enabled = false
	Buffs.clear()
	K = (load("res://scripts/Stage2_Parking.gd") as GDScript).get_script_constant_map()
	stage = (load(STAGE_PATH) as PackedScene).instantiate()
	stage.set("sim", true)
	root.add_child(stage)
	await _frames(10)
	_part_start()
	await _part_clean_run()
	await _part_crowd()
	await _part_machine()
	_part_record()
	stage.queue_free()
	await _frames(3)
	await _part_story()
	Perks.enabled = true
	TmpUser.cleanup()
	if failures.is_empty():
		print("SUCCESS: Màn 2 run checks passed")
		quit(0)
	else:
		print("FAILED: %d checks: %s" % [failures.size(), str(failures)])
		quit(1)


func _part_start() -> void:
	_check(stage.get("runner_body") != null and not bool(stage.get("is_stage_ended")), "the scene opens straight into the run")
	var bike: Node = stage.get_node_or_null("PlayerBike")
	_check(bike != null and bool(bike.get("is_controls_locked")), "the bike is parked in its bay, locked")
	_check(not stage.has_method("_scan_student_card") and not stage.has_method("_build_rival"), "the parking duel is gone")
	_check(is_equal_approx(float(stage.get("run_time")), float(K["RUN_TIME"])), "the run has RUN_TIME s on Thường")
	_check(float(stage.get("crowd_at")) > 0.0 and float(stage.get("crowd_at")) < float(stage.get("stairs_at")),
		"the crowd crosses before the stairs")


## The clean bot (tests/sim_run.gd's clean one): the nearest obstacle still to answer first, one plan per obstacle; a
## lane obstacle: the nearest free lane at 0.55 s (a cart whose free lane is taken: over it); a jump / slide timed so the
## move holds from the front edge to the middle; the long jump 2.6 m before the crowd, on the strip; between obstacles
## the paper cups, never into a lane with an obstacle ahead; sprint held above 45 stamina, let go under 12.
const JUMP_MID_S: float = 0.32
const SLIDE_MID_S: float = 0.34
var _plans: Dictionary = {}
var _sprint: bool = false


func _bot() -> void:
	var prog: float = float(stage.get("run_progress"))
	var v: float = maxf(float(stage.get("run_speed_cur")), 3.0)
	var lane: int = int(stage.get("lane"))
	var stamina: float = float(stage.get("stamina"))
	if _sprint and stamina < 12.0:
		_sprint = false
	elif not _sprint and stamina > 45.0:
		_sprint = true
	stage.set("sprint_override", _sprint)
	var best: Dictionary = {}
	var best_dp: float = 1e9
	for ob: Dictionary in (stage.get("obstacles") as Array):
		if bool(ob["hit"]) or bool(ob["dodged"]):
			continue
		var dp: float = float(ob["progress"]) - prog
		if dp < -0.5 or dp > 14.0:
			continue
		if not _plans.has(ob["node"]):
			var lanes0: Array = ob["lanes"]
			var act0: String = "long" if bool(ob["crowd"]) else ("lane" if lanes0.size() < 3 else ("jump" if bool(ob["low"]) else "slide"))
			_plans[ob["node"]] = {"act": act0, "done": false}
		var pl0: Dictionary = _plans[ob["node"]]
		if bool(pl0["done"]) or (String(pl0["act"]) == "lane" and not (lane in (ob["lanes"] as Array))):
			continue
		if dp < best_dp:
			best_dp = dp
			best = ob
	if best.is_empty():
		for c: Dictionary in (stage.get("cup_list") as Array):
			var cdp: float = float(c["progress"]) - prog
			if bool(c["taken"]) or cdp < 0.0 or cdp > 6.0:
				continue
			var step: int = lane + signi(int(c["lane"]) - lane)
			if step != lane and not _blocked(prog, step, null):
				stage.call("press", "left" if step < lane else "right")
			return
		return
	var pl: Dictionary = _plans[best["node"]]
	var act: String = String(pl["act"])
	var half: float = float(best["half_len"])
	if act == "long":
		if bool(stage.call("on_strip")) and best_dp - half <= 2.6:
			stage.call("press", "jump")
			pl["done"] = true
		return
	var tti: float = (best_dp - (half if act != "lane" else 0.0)) / v
	var at: float = 0.55
	if act == "jump" or act == "slide":
		at = (JUMP_MID_S if act == "jump" else SLIDE_MID_S) - 0.5 * half / v
	if tti > at:
		return
	if act == "lane":
		var to: int = lane
		var bd: int = 99
		for l: int in [-1, 0, 1]:
			if not (l in (best["lanes"] as Array)) and absi(l - lane) < bd:
				bd = absi(l - lane)
				to = l
		if bool(best["low"]) and _blocked(prog, to, best["node"]):
			pl["act"] = "jump"                 # the free lane has someone in it: over the cart instead
			return
		if to != lane:
			stage.call("press", "left" if to < lane else "right")
		return
	stage.call("press", act)
	pl["done"] = true


## A lane obstacle not passed yet in lane l close ahead (but: one to leave out).
func _blocked(prog: float, l: int, but: Variant) -> bool:
	for ob: Dictionary in (stage.get("obstacles") as Array):
		if bool(ob["hit"]) or bool(ob["dodged"]) or (ob["lanes"] as Array).size() >= 3 or ob["node"] == but:
			continue
		var dp: float = float(ob["progress"]) - prog
		if dp > -float(ob["half_len"]) - 0.3 and dp < 9.0 and l in (ob["lanes"] as Array):
			return true
	return false


func _part_clean_run() -> void:
	_plans.clear()
	_sprint = false
	stage.call("start_run")
	await _frames(2)
	var n: int = 0
	while not bool(stage.get("is_stage_ended")) and n < 60 * 90:
		_bot()
		await _frames(1)
		n += 1
	stage.set("sprint_override", null)
	var t: float = float(stage.get("elapsed_total"))
	print("    clean run: %.1f s, stumbles %d, dodges %d, cups %d, %.1f s left" % [t, int(stage.get("stumbles")),
		int(stage.get("dodges")), int(stage.get("cups")), float(stage.get("time_left"))])
	_check(bool(stage.get("has_won")), "the clean bot reaches Lab 402 in time")
	_check(int(stage.get("stumbles")) == 0, "a clean run does not stumble (every obstacle has an answer)")
	_check(int(stage.get("cups")) >= 6, "the cups line up in the safe lanes (%d picked up)" % int(stage.get("cups")))
	var crowd_ok: bool = false
	for ob: Dictionary in (stage.get("obstacles") as Array):
		if bool(ob["crowd"]):
			crowd_ok = bool(ob["dodged"]) and not bool(ob["hit"])
	_check(crowd_ok, "the long jump on the strip clears the crowd")
	_check(stage.call("rank_for", 6.5, 0) == "S" and stage.call("rank_for", 3.5, 1) == "A" and stage.call("rank_for", 1.0, 3) == "B",
		"rank_for: S / A / B")


## Places the runner just before the crowd's front, then jumps (plain before the strip, long on it).
func _part_crowd() -> void:
	for long: bool in [false, true]:
		stage.call("start_run")
		await _frames(2)
		var crowd_at: float = float(stage.get("crowd_at"))
		var half: float = float(K["CROWD_HALF"])
		var front: float = crowd_at - half
		var obs: Array = stage.get("obstacles")
		for ob: Dictionary in obs:
			if not bool(ob["crowd"]) and absf(float(ob["progress"]) - crowd_at) < 30.0:
				ob["hit"] = true            # nothing else in the way
		# on the strip (2.5 m before the front) a long jump; off it (the last 0.3 m) a plain one
		stage.set("run_progress", front - (2.5 if long else 0.25))
		stage.set("run_speed_cur", float(K["RUN_SPEED"]))
		var before: int = int(stage.get("stumbles"))
		stage.call("press", "jump")
		_check(bool(stage.get("long_jump")) == long, "a jump %s the strip is %s" % ["on" if long else "off", "long" if long else "plain"])
		var n: int = 0
		while float(stage.get("run_progress")) < crowd_at + half + 1.0 and n < 300 and not bool(stage.get("is_stage_ended")):
			await _frames(1)
			n += 1
		var hit: bool = int(stage.get("stumbles")) > before
		_check(hit != long, "the crowd: a %s jump %s" % ["long" if long else "plain", "clears it" if long else "is a stumble"])


func _part_machine() -> void:
	stage.call("start_run")
	await _frames(2)
	_check(String(stage.call("try_buy")) == "far", "[E] far from the vending machine does nothing")
	stage.set("run_progress", float(stage.get("machine_offset")))
	sm.set("wallet", 0)
	_check(String(stage.call("try_buy")) != "", "beside the machine with an empty wallet the stall refuses")
	sm.set("wallet", 100)
	var w1: int = Progress.wallet()
	stage.set("stamina", 10.0)
	var why: String = String(stage.call("try_buy"))
	var price: int = ShopUI.price(int(ShopData.dish("quai_thu")["price"]), "stall")
	_check(why == "" and Progress.wallet() == w1 - price, "the machine sells a Quái Thú at the stall price (%d CV)" % price)
	_check(float(stage.get("stamina")) >= 99.0 and Buffs.has("hang_mau"), "drunk at once: stamina full, the Hăng máu buff on")
	_check(String(stage.call("try_buy")) == "far", "one per run")
	stage.call("start_run")                    # StageShell's retry
	await _frames(2)
	stage.set("run_progress", float(stage.get("machine_offset")))
	var w2: int = Progress.wallet()
	_check(String(stage.call("try_buy")) != "" and Progress.wallet() == w2, "a retry after the sale: the empty machine sells nothing")
	Buffs.clear()


func _part_record() -> void:
	var k: String = String(K["RECORD_STAT"])
	var b0: float = Progress.stat(k)
	if b0 != 0.0:
		Progress.add_stat(k, -b0)
	_check(bool(stage.call("_keep_record", 33.0)) and is_equal_approx(Progress.stat(k), 33.0), "a first time is the record")
	_check(not bool(stage.call("_keep_record", 34.0)) and is_equal_approx(Progress.stat(k), 33.0), "a slower time is not")
	_check(bool(stage.call("_keep_record", 31.4)) and is_equal_approx(Progress.stat(k), 31.4), "a faster one replaces it")


func _part_story() -> void:
	var run: Script = load("res://scripts/Stage2_Parking.gd")
	_check(not bool(run.call("run_first", "lop_hoc", 1, null)), "run_first refuses outside a story")
	_check(not bool(run.call("run_first", "vovinam", 1, null)), "run_first only for the classroom classes")
	var rc: Array = K["RUN_CLASSES"]
	_check(rc.size() == 1 and String(rc[0]) == "lop_hoc", "the run comes before Lớp học only (Coi thi reads no late / free miss)")
	var sd: Node = root.get_node("StoryDirector")
	var was: Array = [sd.get("active"), sd.get("step"), sd.get("day"), (sd.get("flags") as Dictionary).duplicate()]
	sd.set("active", true)
	sd.set("step", StoryMissions.FREE_DAY)
	sd.set("day", 3)
	sd.set("flags", {"run_day": 3})
	_check(not bool(run.call("run_first", "lop_hoc", 1, null)) and (sm.get("story_context") as Dictionary).is_empty(),
		"run_first: once a day (today's run is done, the class starts at once)")
	sd.set("active", was[0])
	sd.set("step", was[1])
	sd.set("day", was[2])
	sd.set("flags", was[3])
	var keep: Dictionary = sm.get("story_context")
	for mode: String in ["skip", "in_time", "late"]:
		sm.set("story_context", {"run": {"class": "lop_hoc", "level": 2, "xf": null}})
		var s2: Node3D = (load(STAGE_PATH) as PackedScene).instantiate()
		s2.set("sim", true)
		root.add_child(s2)
		await _frames(4)
		_check(String((s2.get("run_for") as Dictionary).get("class", "")) == "lop_hoc", "%s: the story run reads its class" % mode)
		var w0: int = Progress.wallet()
		match mode:
			"skip":
				s2.set("tab_override", true)       # a tap...
				await _frames(2)
				s2.set("tab_override", false)
				await _frames(2)
				_check(not bool(s2.get("is_stage_ended")), "a tap of [Tab] does not skip the run")
				s2.set("tab_override", true)       # ...and a hold of WarmUp.HOLD_S
				var t0: int = Time.get_ticks_msec()
				while not bool(s2.get("is_stage_ended")) and Time.get_ticks_msec() - t0 < 4000:
					await _frames(1)
			"in_time":
				s2.call("_end_story_run", true)
			"late":
				s2.call("_end_story_run", false)
		var ex: Dictionary = (s2.get("run_for") as Dictionary).get("extras", {"none": true})
		match mode:
			"skip":
				_check(ex.is_empty() and bool(s2.get("is_stage_ended")), "[Tab] held skips: no bonus, no penalty")
			"in_time":
				_check(int(ex.get("free_misses", 0)) == 1 and Progress.wallet() == w0 + int(K["ON_TIME_CV"]),
					"in time: ĐÚNG GIỜ, +20 CV and one free miss")
				_check(bool((s2.get("end_panel") as Control).visible), "the ĐÚNG GIỜ banner shows")
			"late":
				_check(bool(ex.get("late", false)) and Progress.wallet() == w0, "late: TRỄ 5 PHÚT, the class starts one life down")
		s2.queue_free()
		await _frames(3)
	sm.set("story_context", keep)
