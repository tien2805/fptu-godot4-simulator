# File: res://tests/test_stage4_vovinam.gd
# Màn 4, the dojo (Wave 9 stream dojo, spec 2026-11-17-waves-8-9-master-design.md 8.4): five drill levels on the real
# PlayerCombat against a padded partner, driven by Drill (scripts/stage/Drill.gd).
#   1. Drill on its own (ticked by hand): a call shows (the demonstration), opens, is answered by its events; a missed
#      call comes again once, then counts as a miss; "then" needs a second stage; a "fed" call has no latency; skip().
#   2. The levels: five, every call id known, the pass counts reachable, level 5 is the spar + the tells.
#   3. The statics: pct() (first try, repeat, forgiven, hits, latency), gate_pct() (no answer times) and the fail
#      reason (only the real causes), the free miss on the session's first mistake (forgiveness(): a redone call becomes
#      a first try, a lost one counts as answered), rank_of(), exam_pct(), home_for() (the partner re-homes in front of
#      the hero, on the mat).
#   4. Level 1 with a clean bot on the real combat (punches, the kick, the finisher on a dazed partner): a pass, A or S.
#   5. A skipped drill fails (C); shell_retry() starts the level again.
#   5b. Levels 2-4 with the clean bot on the real combat (sim_dojo's clean branch: the guard on a wind-up for the
#      counters, the roll on a red telegraph, the throws, the chair): each a pass, A or S. The pass check gates on what
#      the HUD counts (gate_pct: no answer times), and its fail reason names only the real causes.
#   7. One CombatPose on the hero across every session and retry (review S1: the old PlayerCombat's pose is freed).
#   6. Level 5: the spar (the three partners knocked out here), the examiner, the tells (a wrong key loses a tell, the
#      repeat answered), the #21 cinematic, then done and won.
# Run: bash tools/gdtest.sh tests/test_stage4_vovinam.gd <log>
extends SceneTree

const STAGE_PATH: String = "res://scenes/Stage4_Vovinam.tscn"
const DT: float = 1.0 / 60.0
var failures: Array[String] = []
## The stage (untyped: a Stage4_Vovinam type here would compile it before the autoloads).
var st: Node3D
var K: Dictionary = {}
var _key: String = ""
var _atk_t: float = 0.0
var _call_t: float = 0.0
var _plan: Array = []                    # a fed strike's answer: [delay left, "block" | "dodge", held]
var _last_pst: int = -1
var _down_t: float = -1.0
var pose_counts: Array[int] = []         # the hero's CombatPose nodes at each session start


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
	print("--- TEST MÀN 4: VÕ ĐƯỜNG (THE DRILL LEVELS) ---")
	Perks.enabled = false
	_part_drill()
	K = (load("res://scripts/Stage4_Vovinam.gd") as GDScript).get_script_constant_map()
	_part_levels()
	StageShell.force_level = 1
	st = (load(STAGE_PATH) as PackedScene).instantiate()
	st.set("sim", true)
	st.set("rng_seed", 7)
	root.add_child(st)
	await _frames(20)
	_part_statics()
	await _part_level1()
	await _part_retry()
	await _part_more_levels()
	await _part_exam()
	_check(pose_counts.size() >= 6 and pose_counts.count(1) == pose_counts.size(),
		"one CombatPose on the hero across the sessions and retries (%s)" % str(pose_counts))
	StageShell.force_level = 0
	Perks.enabled = true
	Engine.time_scale = 1.0
	st.queue_free()
	await _frames(3)
	if failures.is_empty():
		print("SUCCESS: Màn 4 dojo checks passed")
		quit(0)
	else:
		print("FAILED: %d checks: %s" % [failures.size(), str(failures)])
		quit(1)


# --- 1. Drill on its own ------------------------------------------------------------------------------------------
func _part_drill() -> void:
	var d := Drill.new()
	d.auto_tick = false
	root.add_child(d)
	var seen: Array[String] = []
	d.shown.connect(func(c: Dictionary, again: bool) -> void: seen.append("shown %s%s" % [c["id"], " again" if again else ""]))
	d.opened.connect(func(c: Dictionary) -> void: seen.append("open %s" % c["id"]))
	d.answered.connect(func(c: Dictionary) -> void: seen.append("ok %s" % c["id"]))
	d.missed.connect(func(c: Dictionary, final: bool) -> void: seen.append("miss %s%s" % [c["id"], " final" if final else ""]))
	var fin: Array = []
	d.finished.connect(func(t: Dictionary) -> void: fin.append(t))
	d.setup({"calls": [
		{"id": "p", "need": {"light": 3}, "beats": 2},
		{"id": "k", "need": {"guard_break": 1}, "beats": 2},
		{"id": "q", "need": {"dodge": 1}, "then": {"throw": 1}, "beats": 4},
		{"id": "f", "need": {"counter": 1}, "beats": 4, "fed": true}],
		"bpm": 120.0, "demo_beats": 2, "gap_s": 0.4, "repeat": true})
	d.start()
	_check(d.phase == Drill.Phase.DEMO and seen == ["shown p"], "a call shows first (the master's demonstration)")
	d.note("light", 3)
	_check(not d.is_open() and d.n_answered == 0, "events during the demonstration do not count")
	_tick(d, 1.05)
	_check(d.is_open() and absf(d.time_left() - 0.95) < 0.06, "it opens after two beats, the window is its beats")
	d.note("light", 2)
	d.note("kick")
	_check(d.is_open(), "two punches of three and an unknown event leave it open")
	_tick(d, 0.25)
	d.note("light")
	_check(not d.is_open() and d.n_answered == 1 and d.n_first == 1 and absf(d.latency - 0.3) < 0.06,
		"the third punch answers it (first try, latency 0.3 of the window)")
	_tick(d, 0.45 + 1.05 + 1.05)
	_check(seen.has("miss k") and not seen.has("miss k final"), "an unanswered window misses (it will come again)")
	_tick(d, 0.45 + 1.05)
	_check(seen.has("shown k again") and d.again and d.is_open(), "the missed call comes again once")
	_tick(d, 1.05)
	_check(seen.has("miss k final") and d.n_missed == 1, "missed on its repeat: a miss")
	_tick(d, 0.45 + 1.05)
	d.note("throw")
	_check(d.is_open(), "Né rồi quật: the throw before the roll does not count")
	d.note("dodge")
	_check(d.is_open() and d.left() == {"throw": 1}, "the roll opens the second stage")
	d.note("throw")
	_check(not d.is_open() and d.n_answered == 2, "then the throw answers it")
	_tick(d, 0.45 + 1.05 + 1.5)
	d.note("counter")
	_check(d.n_answered == 3 and fin.is_empty(), "the fed call answered late in its window")
	_tick(d, 0.5)
	_check(fin.size() == 1, "the last call done: finished")
	var t: Dictionary = fin[0] if not fin.is_empty() else {}
	_check(int(t.get("calls", 0)) == 4 and int(t.get("answered", 0)) == 3 and int(t.get("missed", 0)) == 1
		and int(t.get("first_try", 0)) == 3, "the tally: 4 calls, 3 answered first try, 1 missed")
	var q: float = float(t.get("latency", 0.0))
	_check(absf(q - 1.5) < 0.1, "a fed call adds no latency (%.2f = the punch's 0.3 + the miss's 1.0 + the roll's 0.2)" % q)
	_check((t.get("by_id", {}) as Dictionary).get("k", []) == [0, 1], "by_id: [answered, total] per id")
	d.setup({"calls": [{"id": "x", "need": {"aim": 1}, "beats": 0}], "demo_beats": 0})
	fin.clear()
	seen.clear()
	d.start()
	_check(d.is_open() and seen == ["open x"], "demo_beats 0: opens at once, no demonstration")
	_tick(d, 30.0)
	_check(d.is_open() and d.time_left() < 0.0, "beats 0: untimed, open until answered")
	d.skip()
	_check(fin.size() == 1 and bool((fin[0] as Dictionary)["skipped"]), "skip(): finished, skipped")
	d.queue_free()


func _tick(d: Drill, secs: float) -> void:
	var n: int = int(round(secs / 0.05))
	for i: int in n:
		d.advance(0.05)


# --- 2. The levels --------------------------------------------------------------------------------------------------
func _part_levels() -> void:
	var levels: Array = K["LEVELS"]
	var calls: Dictionary = K["CALLS"]
	_check(levels.size() == 5, "five dojo levels")
	for i: int in levels.size():
		var lv: Dictionary = levels[i]
		if bool(lv.get("spar", false)):
			var tells: Array = lv.get("tells", [])
			_check(i == 4 and tells.size() == 5 and int(lv["pass"]) <= tells.size(), "level 5: the spar, then five tells")
			for id: Variant in tells:
				_check((K["TELLS"] as Dictionary).has(String(id)), "tell %s known" % String(id))
			continue
		var ok: bool = true
		for id: Variant in lv["calls"]:
			ok = ok and calls.has(String(id))
		_check(ok and int(lv["pass"]) <= (lv["calls"] as Array).size(), "level %d: every call known, the pass count reachable" % (i + 1))
	_check(String((levels[1] as Dictionary).get("pass_id", {}).keys()[0]) == "counter", "level 2 passes on the counters")


# --- 3. The statics -------------------------------------------------------------------------------------------------
func _part_statics() -> void:
	var clean: Dictionary = {"calls": 8, "answered": 8, "first_try": 8, "hits_taken": 0, "latency": 2.0}
	var p0: float = float(st.call("pct", clean))
	_check(is_equal_approx(p0, 100.0 - float(K["SLOW_PCT"]) * 2.0 / 8.0), "pct: all first try, less the answer time")
	var rep: Dictionary = {"calls": 8, "answered": 8, "first_try": 6, "hits_taken": 2, "latency": 2.0}
	var p1: float = float(st.call("pct", rep))
	_check(is_equal_approx(p1, p0 - 2.0 * 100.0 / 8.0 * (1.0 - float(K["REPEAT_CREDIT"])) - 2.0 * float(K["HIT_PCT"])),
		"pct: a repeat counts REPEAT_CREDIT, each hit HIT_PCT")
	var miss: Dictionary = {"calls": 8, "answered": 7, "first_try": 7, "hits_taken": 0, "latency": 2.0}
	_check(float(st.call("pct", miss, 1)) > float(st.call("pct", miss, 0)), "pct: a forgiven miss earns FREE_CREDIT")
	var many: Dictionary = {"calls": 8, "answered": 8, "first_try": 8, "hits_taken": 40, "latency": 0.0}
	_check(is_equal_approx(float(st.call("pct", many)), 100.0 - float(K["HIT_PCT_MAX"])), "pct: the hits cap at HIT_PCT_MAX")
	_check(st.call("rank_of", 95.0) == "S" and st.call("rank_of", 80.0) == "A" and st.call("rank_of", 61.0) == "B"
		and st.call("rank_of", 40.0) == "C", "rank_of: S / A / B / C")
	var tells: Dictionary = {"calls": 5, "answered": 5, "first_try": 5, "latency": 0.0}
	_check(is_equal_approx(float(st.call("exam_pct", tells, 0, 0, 5.0)), 100.0), "exam_pct: clean tells, no hits, fast = 100")
	_check(float(st.call("exam_pct", tells, 0, 6, 30.0)) < 70.0, "exam_pct: six hits and a slow spar cost 30 % + most of 20 %")
	var slow: Dictionary = {"calls": 8, "answered": 8, "first_try": 4, "hits_taken": 0, "latency": 6.0}
	_check(float(st.call("pct", slow)) < float(K["RANK_B"]) and is_equal_approx(float(st.call("gate_pct", slow)), 75.0),
		"gate_pct: the answer times count in the rank only, never in the pass check")
	var why: String = String(st.call("score_why", 40.0, {"calls": 8, "answered": 7, "first_try": 3, "missed": 1}, 0, 0, 0))
	_check(why.contains("4 lượt phải làm lại") and why.contains("1 lượt hụt") and not why.contains("đánh trúng"),
		"the fail reason names the real causes (no hit when none was taken): %s" % why)
	var why2: String = String(st.call("score_why", 50.0, {"calls": 8, "answered": 8, "first_try": 6, "missed": 0}, 0, 3, 0))
	_check(why2.contains("3 lần bị đánh trúng") and not why2.contains("hụt"), "...and the hits when there were: %s" % why2)
	# the free miss (Linh: "lỗi đầu tiên của buổi không bị tính"): the session's first mistake, whatever it became
	st.set("free_left", 1)
	var errs: Array = st.get("_errs")
	var redone: Dictionary = st.get("_redone")
	var lost: Dictionary = st.get("_lost")
	errs.append(2)
	errs.append(5)
	redone[2] = true
	lost[5] = true
	var f1: Array = st.call("forgiveness")
	_check(f1 == [0, 1], "the first mistake redone: the free miss makes it a first try, the later miss stands (%s)" % str(f1))
	redone.clear()
	lost[2] = true
	var f2: Array = st.call("forgiveness")
	_check(f2 == [1, 0], "the first mistake missed for good: it counts as answered (%s)" % str(f2))
	var tf: Dictionary = st.call("forgiven_tally", {"calls": 8, "answered": 7, "first_try": 5}, 1)
	_check(int(tf["first_try"]) == 6 and int(tf["answered"]) == 7, "forgiven_tally: a forgiven repeat counts as a first try")
	errs.clear()
	lost.clear()
	st.set("free_left", 0)
	var pa: Vector3 = K["PARTNER_AT"]
	_check(st.call("home_for", pa + Vector3(0.0, 0.0, 1.7)) == pa, "home_for: the hero near: the partner's own mark")
	var far: Vector3 = st.call("home_for", Vector3(-12.0, 0.12, 9.0))
	var mn: Vector2 = K["MAT_MIN"]
	var mx: Vector2 = K["MAT_MAX"]
	_check(far.x >= mn.x and far.x <= mx.x and far.z >= mn.y and far.z <= mx.y, "home_for: the hero far: in front of him, on the mat")


# --- 4. The clean bot (tests/sim_dojo.gd's clean branch) -----------------------------------------------------------
func _bot() -> void:
	var d: Drill = st.get("drill")
	var p: MeleeEnemy = st.get("partner")
	var c: PlayerCombat = st.get("combat")
	var pl: ThirdPersonController = st.get("player")
	if d == null or p == null or c == null or pl == null or not is_instance_valid(p):
		return
	_tech(c, pl)
	# the fed strikes: the guard on a light wind-up (a counter), a roll on a red telegraph
	var was: int = _last_pst
	_last_pst = p.st
	if p.st != was and (p.st == MeleeEnemy.St.WINDUP or p.st == MeleeEnemy.St.TELEGRAPH) and _plan.is_empty() \
			and StoryMission.flat(p.global_position, pl.global_position) <= 4.0:
		_plan = [0.3, "dodge" if p.st == MeleeEnemy.St.TELEGRAPH else "block", 0.0]
	if not _plan.is_empty():
		_plan[0] = float(_plan[0]) - DT
		if float(_plan[0]) <= 0.0:
			if String(_plan[1]) == "block":
				c.block_override = true
				_plan[2] = float(_plan[2]) + DT
				if float(_plan[2]) > 0.45:
					c.block_override = null
					_plan.clear()
			else:
				c.try_dodge()
				_plan.clear()
		return
	c.block_override = null
	if not d.is_open():
		_key = ""
		return
	var key: String = "%d/%s" % [d.index, str(d.again)]
	if key != _key:
		_key = key
		_call_t = 0.3
		_atk_t = 0.0
	_call_t -= DT
	var id: String = String(d.current().get("id", ""))
	var target: Vector3 = p.global_position
	var reach: float = 1.3
	var props: Array = st.get("props")
	if id == "chair" and c.held_prop == null and not props.is_empty() and is_instance_valid(props[0]):
		target = (props[0] as Node3D).global_position
		reach = 0.9
	var to := Vector3(target.x - pl.global_position.x, 0.0, target.z - pl.global_position.z)
	var dist: float = to.length()
	if c.state == PlayerCombat.St.IDLE and dist > reach:
		pl.teleport(pl.global_position + to.normalized() * minf(3.5 * DT, dist - reach), StoryMission.yaw_of(to))
	elif dist > 0.05:
		pl.rotation.y = StoryMission.yaw_of(to)
	if _call_t > 0.0:
		return
	_atk_t -= DT
	if _atk_t > 0.0:
		return
	_atk_t = 0.45
	var pd: float = StoryMission.flat(p.global_position, pl.global_position)
	match id:
		"punch3":
			if pd <= 2.2:
				c.light_override = true
		"kick":
			if pd <= 2.2:
				c.heavy_override = true
		"finish":
			if pd <= 2.2:
				if p.is_dazed():
					c.finisher_override = true
				else:
					c.light_override = true
		"throw", "dodge_throw":
			if p.can_be_thrown() and pd <= 1.45:
				c.finisher_override = true
		"chair":
			if c.held_prop == null:
				if dist <= 1.5:
					c.finisher_override = true
			elif pd <= 2.2:
				c.light_override = true


## Knocked down: the [Space] tech roll after TECH_AFTER_S.
func _tech(c: PlayerCombat, pl: ThirdPersonController) -> void:
	if not pl.is_knocked_down():
		_down_t = -1.0
		return
	if _down_t < 0.0:
		_down_t = 0.0
	_down_t += DT
	if _down_t >= ThirdPersonController.TECH_AFTER_S + 0.3:
		_down_t = -100.0
		c.try_dodge()


func _bot_reset() -> void:
	_key = ""
	_plan.clear()
	_last_pst = -1
	_down_t = -1.0
	var c: PlayerCombat = st.get("combat")
	if c != null and is_instance_valid(c):
		c.block_override = null
		c.light_override = false
		c.heavy_override = false
		c.finisher_override = false


## The hero's live CombatPose nodes (one per PlayerCombat that posed him).
func _poses() -> int:
	var pl: ThirdPersonController = st.get("player")
	var n: int = 0
	if pl == null or pl.model == null:
		return -1
	for ch: Node in pl.model.get_children():
		if ch is CombatPose and not ch.is_queued_for_deletion():
			n += 1
	return n


func _part_level1() -> void:
	st.call("start_session")
	await _frames(2)
	pose_counts.append(_poses())
	_check(String(st.get("phase")) == "drill" and st.get("drill") != null, "level 1 opens on the drill")
	var n: int = 0
	while not bool(st.get("done")) and n < 60 * 90:
		await _frames(1)
		_bot()
		n += 1
	var r: Dictionary = st.get("last_result")
	print("    level 1 clean: %s %.0f %% %s in %.0f s, tally %s" % [str(r.get("won", false)), float(r.get("pct", 0.0)),
		String(r.get("rank", "")), float(n) / 60.0, str(r.get("tally", {}))])
	_check(bool(r.get("won", false)) and String(r.get("rank", "")) in ["A", "S"],
		"level 1 on the real combat: the clean bot passes with A or S")
	_bot_reset()


# --- 5. A failed drill, the retry -----------------------------------------------------------------------------------
func _part_retry() -> void:
	st.call("shell_retry")
	await _frames(3)
	pose_counts.append(_poses())
	_check(not bool(st.get("done")) and String(st.get("phase")) == "drill", "shell_retry(): the level again")
	var d: Drill = st.get("drill")
	d.skip()
	await _frames(2)
	var r: Dictionary = st.get("last_result")
	_check(bool(st.get("done")) and not bool(r.get("won", true)) and String(r.get("rank", "")) == "C", "a skipped drill fails (C)")


# --- 5b. Levels 2-4, the clean bot ---------------------------------------------------------------------------------
func _part_more_levels() -> void:
	for lv: int in [2, 3, 4]:
		StageShell.force_level = lv
		st.call("shell_retry")
		await _frames(3)
		pose_counts.append(_poses())
		_bot_reset()
		var n: int = 0
		while not bool(st.get("done")) and n < 60 * 120:
			await _frames(1)
			_bot()
			n += 1
		var r: Dictionary = st.get("last_result")
		print("    level %d clean: %s %.0f %% %s in %.0f s, tally %s" % [lv, str(r.get("won", false)), float(r.get("pct", 0.0)),
			String(r.get("rank", "")), float(n) / 60.0, str(r.get("tally", {}))])
		_check(bool(r.get("won", false)) and String(r.get("rank", "")) in ["A", "S"],
			"level %d on the real combat: the clean bot passes with A or S" % lv)
		_bot_reset()


# --- 6. Level 5, the belt exam --------------------------------------------------------------------------------------
func _part_exam() -> void:
	StageShell.force_level = 5
	st.call("shell_retry")
	await _frames(3)
	pose_counts.append(_poses())
	_check(String(st.get("phase")) == "spar", "level 5 opens on the spar")
	var f: MeleeFight = st.get("fight")
	_check(f != null and f.alive().size() == 3, "three partners in the spar")
	var n: int = 0
	while String(st.get("phase")) == "spar" and n < 60 * 30:
		for e: Variant in f.alive():
			var m: MeleeEnemy = e as MeleeEnemy
			if m != null and is_instance_valid(m) and m.is_hostile() and n % 20 == 0:
				m.take_hit({"kind": "blast", "from": m.global_position + Vector3(0.0, 0.0, 1.0)})
		await _frames(1)
		n += 1
	_check(String(st.get("phase")) == "tells" and st.get("examiner") != null, "the spar won: the examiner, the tells")
	var pl: ThirdPersonController = st.get("player")
	var c: PlayerCombat = st.get("combat")
	_check(not pl.controls_enabled and not c.enabled, "the controls lock for the tells")
	var wrong_done: bool = false
	n = 0
	while String(st.get("phase")) == "tells" and n < 60 * 40:
		var d: Drill = st.get("drill")
		if d != null and d.is_open() and d.t > 0.3:
			var need: String = String((d.current().get("need", {}) as Dictionary).keys()[0])
			if not wrong_done:
				wrong_done = true
				st.call("tell_key", "key_e" if need != "key_e" else "key_q")
				_check(not d.is_open() and d.n_answered == 0, "a wrong key loses the tell")
			else:
				st.call("tell_key", need)
		await _frames(1)
		n += 1
	var r: Dictionary = st.get("last_result")
	print("    exam: %s %.0f %% %s, tally %s" % [str(r.get("won", false)), float(r.get("pct", 0.0)), String(r.get("rank", "")),
		str(r.get("tally", {}))])
	_check(int((r.get("tally", {}) as Dictionary).get("answered", 0)) == 5 and bool(r.get("won", false)),
		"five tells answered (one on its repeat): the exam is passed")
	_check(String(st.get("phase")) == "cine" or bool(st.get("done")), "the #21 cinematic plays")
	n = 0
	while not bool(st.get("done")) and n < 60 * 20:
		await _frames(1)
		n += 1
	_check(bool(st.get("done")) and bool(st.get("won")), "after the cinematic: done, won")
