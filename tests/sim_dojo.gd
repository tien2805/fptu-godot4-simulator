# File: res://tests/sim_dojo.gd
# Tuning harness for the dojo (Wave 9 stream dojo, spec 2026-11-17-waves-8-9-master-design.md 8.4). Not a regression
# test: it plays the real Màn 4 (Stage4_Vovinam: the Drill on the real PlayerCombat, the padded partner) with the sloppy
# melee bot of tests/sim_side_vovinam.gd (the Q6 standard, plan 2026-10-29-w2-day2.md):
#   - reactions 250-400 ms after a tell (+0.3 s when late, half of the 15 % wrong ones), reads 65 % of the tells; a light
#     wind-up is answered with the guard (held 0.45 s), a red heavy tell with a dodge-roll; 15 % of the answers are wrong;
#   - a call's banner: read in time 65 % of the time (a reaction after it opens), else read late (0.45-0.75 s more); 15 %
#     of the answers are the wrong input (a punch for the kick, the kick for the punches, a punch for the [E]);
#   - punches in reach every 0.35-0.6 s, the finisher on a dazed partner 65 % of the time; it walks at 3.5 m/s;
#   - knocked down, the [Space] tech roll on 80 % of them; level 5's spar: the street-fight bot as it is; level 5's
#     tells: read in time 65 % of the time (else 0.45-0.75 s late), 15 % the wrong key.
# A failed session counts as a fail; the bot starts the level again (shell_retry) until it passes (at most MAX_TRIES),
# so the number per seed is the fails before the pass. Perks: left as the headless default (off: the baseline;
# PERKS_ALL=1 in the environment: every perk on, spec 2.2's second pass). "clean" = the clean bot (reads every tell and
# call, never wrong): its grade is the "clean run" of the rank tuning. SIM_ALL_TRIES=k: every seed plays exactly k
# sessions whatever they give (a sample of tallies for tuning; with SIM_VERBOSE each session's tally is printed).
# Run (fast, no real-time sync):
#   godot --headless --path . --fixed-fps 60 --script tests/sim_dojo.gd -- normal 1 16 1 [clean]
#   (difficulty normal | easy, first seed, seeds, level 1..5 | all)
extends SceneTree

const DT: float = 1.0 / 60.0
const READ_P: float = 0.65
const WRONG_P: float = 0.15
const HEAVY_P: float = 0.15
const FINISH_P: float = 0.65
const TECH_P: float = 0.8
const WALK: float = 3.5
const MAX_TRIES: int = 8
const TRY_CAP_S: float = 240.0
const TELL_KEYS: Array[String] = ["key_a", "key_d", "key_space", "key_q", "key_e"]

var diff: String = "normal"
var seed0: int = 1
var seeds: int = 16
var which: String = "1"
var clean: bool = false
## The stage (untyped: a Stage4_Vovinam type here would compile it before the autoloads).
var st: Node3D
var wall_cap_ms: int = 0
var rng := RandomNumberGenerator.new()
var tech_rng := RandomNumberGenerator.new()
var runs: Array[Dictionary] = []
# bot state
var _last_st: Dictionary = {}
var _plan: Array = []                    # tell answer: [delay left, action, held]
var _call_key: String = ""
var _call: Dictionary = {}               # {"id", "t" (delay left), "wrong"}
var _atk_t: float = 0.0
var _down_t: float = -1.0
var _tech_at: float = -1.0
var _e_t: float = 0.0


func _initialize() -> void:
	Engine.max_fps = 0
	wall_cap_ms = Time.get_ticks_msec() + int(OS.get_environment("SIM_WALL_S")) * 1000 if OS.has_environment("SIM_WALL_S") else 0
	var a: PackedStringArray = OS.get_cmdline_user_args()
	if a.size() >= 1:
		diff = a[0]
	if a.size() >= 2:
		seed0 = int(a[1])
	if a.size() >= 3:
		seeds = int(a[2])
	if a.size() >= 4:
		which = a[3]
	if a.size() >= 5:
		clean = a[4] == "clean"
	_run.call_deferred()


## A wall-clock cap (SIM_WALL_S): a script error must not leave a Godot running.
func _process(_delta: float) -> bool:
	if wall_cap_ms > 0 and Time.get_ticks_msec() > wall_cap_ms:
		print("FAIL: sim dojo wall-clock cap")
		quit(1)
	return false


func _frames(n: int) -> void:
	for i: int in n:
		await physics_frame


func _run() -> void:
	Difficulty.set_easy(diff == "easy")
	print("--- SIM DOJO (%s bot, %s, perks %s, seeds %d..%d) ---" % ["clean" if clean else "sloppy", diff,
		"on" if Perks.enabled else "off", seed0, seed0 + seeds - 1])
	var lvls: Array[int] = []
	if which == "all":
		lvls = [1, 2, 3, 4, 5]
	else:
		lvls = [int(which)]
	StageShell.force_level = lvls[0]
	st = (load("res://scenes/Stage4_Vovinam.tscn") as PackedScene).instantiate()
	st.set("sim", true)
	root.add_child(st)
	await _frames(30)
	for lv: int in lvls:
		if lv > ((st.get_script() as GDScript).get_script_constant_map()["LEVELS"] as Array).size():
			print("  level %d: not built" % lv)
			continue
		for m: int in seeds:
			await _seed_run(lv, seed0 + m)
	_summary(lvls)
	StageShell.force_level = 0
	Difficulty.set_easy(false)
	print("SUCCESS: sim dojo done")
	quit(0)


func _seed_run(lv: int, sd: int) -> void:
	rng.seed = sd * 7919 + lv * 131 + (1 if diff == "easy" else 0)
	tech_rng.seed = rng.seed + 104729
	var fails: int = 0
	var won: bool = false
	var tries: int = 0
	var notes: Array[String] = []
	var grade: String = ""
	var pct: float = 0.0
	var all_tries: int = int(OS.get_environment("SIM_ALL_TRIES")) if OS.has_environment("SIM_ALL_TRIES") else 0
	while (tries < all_tries) if all_tries > 0 else (tries < MAX_TRIES and not won):
		tries += 1
		var r: Dictionary = await _attempt(lv, sd * 10 + tries)
		notes.append("%s %.0f%% %.0fs" % ["won" if bool(r.get("won", false)) else "fail", float(r.get("pct", 0.0)), float(r.get("t", 0.0))])
		if bool(r.get("won", false)):
			won = true
			grade = String(r.get("rank", ""))
			pct = float(r.get("pct", 0.0))
		else:
			fails += 1
	runs.append({"lv": lv, "seed": sd, "fails": fails, "won": won, "rank": grade, "pct": pct})
	print("  level %d %s seed %d: %s after %d fails, grade %s (%s)" % [lv, diff, sd, "won" if won else "NOT WON", fails, grade,
		", ".join(PackedStringArray(notes))])


func _attempt(lv: int, sd: int) -> Dictionary:
	_last_st.clear()
	_plan.clear()
	_call_key = ""
	_call = {}
	_atk_t = 0.0
	_down_t = -1.0
	_tech_at = -1.0
	StageShell.force_level = lv
	st.set("rng_seed", sd)
	st.call("start_session")
	await _frames(2)
	var n: int = 0
	while not bool(st.get("done")) and n < int(TRY_CAP_S * 60.0):
		await _frames(1)
		n += 1
		_bot()
	var c: PlayerCombat = st.get("combat")
	if c != null and is_instance_valid(c):
		c.block_override = null
		c.light_override = false
		c.heavy_override = false
		c.finisher_override = false
	var out: Dictionary = (st.get("last_result") as Dictionary).duplicate()
	out["t"] = float(n) / 60.0
	if OS.has_environment("SIM_VERBOSE"):
		print("    attempt: %s why %s spar %.1fs hits %d forgiven %d redo %d tally %s" % [str(out.get("won", false)),
			String(out.get("why", "")), float(st.get("spar_s")), int(st.get("spar_hits")), int(out.get("forgiven", 0)),
			int(out.get("forgiven_redo", 0)), str(out.get("tally", {}))])
	await _frames(10)
	return out


func _roll(p: float) -> bool:
	if clean:
		return p >= 0.5 if p != WRONG_P and p != HEAVY_P else false
	return rng.randf() < p


func _react() -> float:
	var d: float = rng.randf_range(0.25, 0.4)
	if not clean and _roll(WRONG_P * 0.5):
		d += 0.3
	return d


func _tech_press(c: PlayerCombat, pl: ThirdPersonController) -> void:
	if pl == null or not pl.is_knocked_down():
		_down_t = -1.0
		return
	if _down_t < 0.0:
		_down_t = 0.0
		_tech_at = ThirdPersonController.TECH_AFTER_S + tech_rng.randf_range(0.25, 0.4) if (clean or tech_rng.randf() < TECH_P) else -1.0
	_down_t += DT
	if _tech_at >= 0.0 and _down_t >= _tech_at:
		_tech_at = -1.0
		c.try_dodge()


func _bot() -> void:
	var c: PlayerCombat = st.get("combat")
	var pl: ThirdPersonController = st.get("player")
	if c == null or not is_instance_valid(c) or pl == null:
		return
	_tech_press(c, pl)
	match String(st.get("phase")):
		"drill":
			_bot_drill(c, pl)
		"spar":
			_bot_spar(c, pl)
		"tells":
			_bot_exam()


## Level 5's spar: the street-fight bot as it is (tests/sim_side_vovinam.gd): the tells, then the nearest partner.
func _bot_spar(c: PlayerCombat, pl: ThirdPersonController) -> void:
	var f: MeleeFight = st.get("fight")
	if f == null or not is_instance_valid(f):
		return
	var foes: Array = f.alive()
	if _bot_tells(c, pl, foes):
		return
	var best: MeleeEnemy = null
	var bd: float = INF
	for e1: Variant in foes:
		var e2: MeleeEnemy = e1 as MeleeEnemy
		if e2 == null or not is_instance_valid(e2) or e2.is_down():
			continue
		var dd: float = StoryMission.flat(e2.global_position, pl.global_position)
		if dd < bd:
			bd = dd
			best = e2
	if best == null:
		return
	_walk_to(c, pl, best.global_position, 1.4)
	_atk_t -= DT
	if _atk_t <= 0.0 and bd <= 2.2:
		_atk_t = rng.randf_range(0.35, 0.6)
		if best.is_dazed() and _roll(FINISH_P):
			c.finisher_override = true
		elif _roll(HEAVY_P):
			c.heavy_override = true
		else:
			c.light_override = true


## Level 5's tells: read in time READ_P (a reaction after the tell shows), else late (0.45-0.75 s more); WRONG_P of the
## answers are another key.
func _bot_exam() -> void:
	var d: Drill = st.get("drill")
	if d == null or not d.is_open():
		_call_key = ""
		return
	var key: String = "t%d/%s" % [d.index, str(d.again)]
	if key != _call_key:
		_call_key = key
		var need: String = String((d.current().get("need", {}) as Dictionary).keys()[0])
		var k: String = need
		if _roll(WRONG_P):
			k = TELL_KEYS[(TELL_KEYS.find(need) + 1 + rng.randi() % (TELL_KEYS.size() - 1)) % TELL_KEYS.size()]
		_call = {"t": _react() + (0.0 if _roll(READ_P) else rng.randf_range(0.45, 0.75)), "k": k, "done": false}
	if bool(_call.get("done", true)):
		return
	_call["t"] = float(_call["t"]) - DT
	if float(_call["t"]) <= 0.0:
		_call["done"] = true
		st.call("tell_key", String(_call["k"]))


## The tells of the fed strikes (as the street-fight bot): a light wind-up -> the guard, a red telegraph -> a roll.
## true while an answer is planned or running (the bot does nothing else then).
func _bot_tells(c: PlayerCombat, pl: Node3D, foes: Array) -> bool:
	for e0: Variant in foes:
		var e: MeleeEnemy = e0 as MeleeEnemy
		if e == null or not is_instance_valid(e):
			continue
		var was: int = int(_last_st.get(e, -1))
		_last_st[e] = e.st
		if e.st == was or (e.st != MeleeEnemy.St.WINDUP and e.st != MeleeEnemy.St.TELEGRAPH):
			continue
		if StoryMission.flat(e.global_position, pl.global_position) > 4.0:
			continue
		if not _roll(READ_P) or not _plan.is_empty():
			continue
		var heavy: bool = e.st == MeleeEnemy.St.TELEGRAPH
		var act: String = "dodge" if heavy else "block"
		if _roll(WRONG_P):
			act = "block" if heavy else ("dodge" if _roll(0.5) else "none")
		_plan = [_react(), act, 0.0]
	if _plan.is_empty():
		c.block_override = null
		return false
	_plan[0] = float(_plan[0]) - DT
	if float(_plan[0]) <= 0.0:
		match String(_plan[1]):
			"block":
				c.block_override = true
				_plan[2] = float(_plan[2]) + DT
				if float(_plan[2]) > 0.45:
					c.block_override = null
					_plan.clear()
			"dodge":
				c.try_dodge()
				_plan.clear()
			_:
				_plan.clear()
	return true


func _walk_to(c: PlayerCombat, pl: ThirdPersonController, at: Vector3, stop_m: float) -> float:
	var to := Vector3(at.x - pl.global_position.x, 0.0, at.z - pl.global_position.z)
	var d: float = to.length()
	if c.state == PlayerCombat.St.IDLE and d > stop_m:
		pl.teleport(pl.global_position + to.normalized() * minf(WALK * DT, d - stop_m), StoryMission.yaw_of(to))
	elif d > 0.05:
		pl.rotation.y = StoryMission.yaw_of(to)
	return d


func _bot_drill(c: PlayerCombat, pl: ThirdPersonController) -> void:
	var d: Drill = st.get("drill")
	var p: MeleeEnemy = st.get("partner")
	if d == null or p == null or not is_instance_valid(p):
		return
	if _bot_tells(c, pl, [p]):
		return
	if not d.is_open():
		_call_key = ""
		return
	var cur: Dictionary = d.current()
	var key: String = "%d/%s" % [d.index, str(d.again)]
	if key != _call_key:
		_call_key = key
		var read: bool = _roll(READ_P)
		_call = {"id": String(cur.get("id", "")), "t": _react() + (0.0 if read else rng.randf_range(0.45, 0.75)), "wrong": _roll(WRONG_P), "pressed": 0}
		if OS.has_environment("SIM_TRACE"):
			print("      call %s again %s hero %s partner %s st %s" % [String(cur.get("id", "")), str(d.again), str(pl.global_position.snapped(Vector3.ONE * 0.1)),
				str(p.global_position.snapped(Vector3.ONE * 0.1)), MeleeEnemy.ST_NAMES[p.st]])
		_atk_t = 0.0
	_call["t"] = float(_call["t"]) - DT
	var id: String = String(_call["id"])
	var waiting: bool = float(_call["t"]) > 0.0
	# where to stand: the chair first for "Nhặt ghế!", else in reach of the partner
	var target: Vector3 = p.global_position
	var reach: float = 1.3
	var props: Array = st.get("props")
	if id == "chair" and c.held_prop == null and not props.is_empty() and is_instance_valid(props[0]):
		target = (props[0] as Node3D).global_position
		reach = 0.9
	var dist: float = _walk_to(c, pl, target, reach)
	if waiting:
		return
	_atk_t -= DT
	if _atk_t > 0.0:
		return
	_atk_t = rng.randf_range(0.35, 0.6)
	var wrong: bool = bool(_call["wrong"]) and int(_call["pressed"]) == 0
	_call["pressed"] = int(_call["pressed"]) + 1
	match id:
		"punch3":
			if dist <= 2.2:
				if wrong:
					c.heavy_override = true
				else:
					c.light_override = true
		"kick":
			if dist <= 2.2:
				if wrong:
					c.light_override = true
				else:
					c.heavy_override = true
		"finish":
			if dist <= 2.2:
				if p.is_dazed() and not wrong and _roll(FINISH_P):
					c.finisher_override = true
				else:
					c.light_override = true
		"throw", "dodge_throw":
			if p.can_be_thrown() and dist <= 1.45:
				if wrong:
					c.light_override = true
				else:
					c.finisher_override = true
		"chair":
			if c.held_prop == null:
				if dist <= 1.5:
					c.finisher_override = true
			elif StoryMission.flat(p.global_position, pl.global_position) <= 2.2:
				c.light_override = true


func _summary(lvls: Array[int]) -> void:
	for lv: int in lvls:
		var per: Array[int] = []
		var won: int = 0
		var grades: Dictionary = {}
		var pcts: Array[int] = []
		for r: Dictionary in runs:
			if int(r["lv"]) != lv:
				continue
			per.append(int(r["fails"]))
			won += 1 if bool(r["won"]) else 0
			grades[String(r["rank"])] = int(grades.get(String(r["rank"]), 0)) + 1
			pcts.append(int(round(float(r["pct"]))))
		if per.is_empty():
			continue
		var mean: float = 0.0
		for f: int in per:
			mean += float(f)
		mean /= float(per.size())
		print("SUMMARY level %d %s %s: %d seeds, %d won, fails %s = %.2f mean, grades %s, pct %s" % [lv, diff,
			"clean" if clean else "sloppy", per.size(), won, str(per), mean, str(grades), str(pcts)])
