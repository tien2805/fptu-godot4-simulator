# File: res://tests/sim_run.gd
# Tuning harness for Màn 2 "TRỄ HỌC!" (Wave 9 stream dojo, spec 2026-11-17-waves-8-9-master-design.md 8.2). Not a
# regression test: it plays the real Stage2_Parking run with a sloppy runner bot of the Q6 standard (plan
# 2026-10-29-w2-day2.md) as it reads in a runner, where every obstacle is in sight long before it arrives:
#   - each obstacle in the runner's lane is read in time 65 % of the time (the answer at a good moment), else mistimed
#     (0.15-0.35 s too early or too late, even odds); 15 % of the answers are wrong (a jump for a slide, a slide for a
#     jump, standing still or jumping for a lane change);
#   - a lane change goes to the nearest free lane; the long jump is pressed on the "NHẢY!" strip when read;
#   - it follows the paper cups 65 % of the time when nothing is coming;
#   - sprint: held above 45 stamina, let go under 12; it never buys at the vending machine (the wallet baseline).
# A run out of time counts as a fail; the bot runs again (start_run) until it makes it (at most MAX_TRIES), so the
# number per seed is the fails before the pass. Perks: the headless default (off; PERKS_ALL=1: every perk on, the run
# reads sprint_time and stamina_regen). "clean" = the clean bot (reads everything at the
# best moment, never wrong).
# Run (fast, no real-time sync): godot --headless --path . --fixed-fps 60 --script tests/sim_run.gd -- normal 1 16 [clean]
extends SceneTree

const DT: float = 1.0 / 60.0
const READ_P: float = 0.65
const WRONG_P: float = 0.15
const MAX_TRIES: int = 8
const TRY_CAP_S: float = 90.0
const JUMP_MID_S: float = 0.32           # the middle of a jump's safe part (0.08-0.95 of 0.62 s) after the press
const SLIDE_MID_S: float = 0.34          # the same for a slide (0.05-0.95 of 0.68 s)

var diff: String = "normal"
var seed0: int = 1
var seeds: int = 16
var clean: bool = false
var st: Node3D
var wall_cap_ms: int = 0
var rng := RandomNumberGenerator.new()
var runs: Array[Dictionary] = []
var _plans: Dictionary = {}              # obstacle (its node) -> {"act", "at" (the time to impact to act at), "done"}
var _sprint: bool = false
var _trace: bool = OS.has_environment("SIM_TRACE")
var _st_seen: int = 0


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
		clean = a[3] == "clean"
	_run.call_deferred()


func _process(_delta: float) -> bool:
	if wall_cap_ms > 0 and Time.get_ticks_msec() > wall_cap_ms:
		print("FAIL: sim run wall-clock cap")
		quit(1)
	return false


func _frames(n: int) -> void:
	for i: int in n:
		await physics_frame


func _run() -> void:
	Difficulty.set_easy(diff == "easy")
	print("--- SIM RUN (%s bot, %s, perks %s, seeds %d..%d) ---" % ["clean" if clean else "sloppy", diff,
		"on" if Perks.enabled else "off", seed0, seed0 + seeds - 1])
	st = (load("res://scenes/Stage2_Parking.tscn") as PackedScene).instantiate()
	st.set("sim", true)
	root.add_child(st)
	await _frames(20)
	for m: int in seeds:
		await _seed_run(seed0 + m)
	_summary()
	Difficulty.set_easy(false)
	print("SUCCESS: sim run done")
	quit(0)


func _seed_run(sd: int) -> void:
	rng.seed = sd * 6007 + (1 if diff == "easy" else 0)
	var fails: int = 0
	var won: bool = false
	var tries: int = 0
	var notes: Array[String] = []
	while tries < MAX_TRIES and not won:
		tries += 1
		var r: Dictionary = await _attempt()
		notes.append("%s %.1fs st%d cups%d" % ["won" if bool(r["won"]) else "late", float(r["t"]), int(r["stumbles"]), int(r["cups"])])
		if bool(r["won"]):
			won = true
		else:
			fails += 1
	runs.append({"seed": sd, "fails": fails, "won": won})
	print("  run %s seed %d: %s after %d fails (%s)" % [diff, sd, "won" if won else "NOT WON", fails, ", ".join(PackedStringArray(notes))])


func _attempt() -> Dictionary:
	_plans.clear()
	_sprint = false
	st.call("start_run")
	await _frames(2)
	var n: int = 0
	_st_seen = 0
	while not bool(st.get("is_stage_ended")) and n < int(TRY_CAP_S * 60.0):
		_bot()
		if _trace and n % 60 == 0:
			print("    t %.1f prog %.1f / %.1f (crowd %.1f stairs %.1f) left %.1f" % [float(st.get("elapsed_total")),
				float(st.get("run_progress")), float(st.get("run_length")), float(st.get("crowd_at")), float(st.get("stairs_at")),
				float(st.get("time_left"))])
		if _trace and int(st.get("stumbles")) > _st_seen:
			_st_seen = int(st.get("stumbles"))
			_trace_stumble()
		await _frames(1)
		n += 1
	st.set("sprint_override", null)
	var out: Dictionary = {"won": bool(st.get("has_won")), "t": float(st.get("elapsed_total")), "stumbles": int(st.get("stumbles")),
		"cups": int(st.get("cups"))}
	await _frames(5)
	return out


func _trace_stumble() -> void:
	var prog: float = float(st.get("run_progress"))
	for ob: Dictionary in (st.get("obstacles") as Array):
		if bool(ob["hit"]) and absf(float(ob["progress"]) - prog) < 2.5:
			var pl: Dictionary = _plans.get(ob["node"], {})
			print("    stumble %s lanes %s lane %d dp %.2f v %.1f plan %s" % [ob["type"], str(ob["lanes"]),
				int(st.get("lane")), float(ob["progress"]) - prog, float(st.get("run_speed_cur")), str(pl)])


func _roll(p: float) -> bool:
	if clean:
		return p >= 0.5
	return rng.randf() < p


## When to act, as the time to impact (s): the good moment, or mistimed when not read (for a jump or a slide the good
## moment centres the stretch from the obstacle's front edge to its middle, which the move must cover, in the move's safe
## part at the runner's speed then: _when(0.0) is the offset).
func _when(good: float) -> float:
	if clean or _roll(READ_P):
		return good + (0.0 if clean else rng.randf_range(-0.04, 0.04))
	var off: float = rng.randf_range(0.15, 0.35)
	return good + (off if rng.randf() < 0.5 else -off)


func _bot() -> void:
	var prog: float = float(st.get("run_progress"))
	var v: float = maxf(float(st.get("run_speed_cur")), 3.0)
	var lane: int = int(st.get("lane"))
	var stamina: float = float(st.get("stamina"))
	if _sprint and stamina < 12.0:
		_sprint = false
	elif not _sprint and stamina > 45.0:
		_sprint = true
	st.set("sprint_override", _sprint)
	# the nearest obstacle still to answer (a runner sees them all: the closest comes first)
	var best: Dictionary = {}
	var best_dp: float = 1e9
	for ob: Dictionary in (st.get("obstacles") as Array):
		if bool(ob["hit"]) or bool(ob["dodged"]):
			continue
		var dp: float = float(ob["progress"]) - prog
		if dp < -0.5 or dp > 14.0:
			continue
		var key: Variant = ob["node"]
		if not _plans.has(key):
			_plans[key] = _plan_for(ob, ob["lanes"])
		var pl: Dictionary = _plans[key]
		if bool(pl["done"]):
			continue
		if String(pl["act"]) == "lane" and not (lane in (ob["lanes"] as Array)):
			continue                           # in a free lane (a lane plan stays open: back in its lane, it moves again)
		if dp < best_dp:
			best_dp = dp
			best = ob
	if best.is_empty():
		_follow_cups(prog, lane)
		return
	var pl: Dictionary = _plans[best["node"]]
	var act: String = String(pl["act"])
	var lanes: Array = best["lanes"]
	if act == "long":
		if bool(st.call("on_strip")) and pl.has("strip_at") and best_dp - _crowd_half(best) <= float(pl["strip_at"]):
			st.call("press", "jump")
			pl["done"] = true
		elif best_dp - _crowd_half(best) < float(pl.get("late_at", -99.0)):
			st.call("press", "jump")
			pl["done"] = true
		return
	var tti: float = (best_dp - (float(best["half_len"]) if act != "lane" else 0.0)) / v
	var at: float = float(pl["at"])
	if act == "jump" or act == "slide":
		at = (JUMP_MID_S if act == "jump" else SLIDE_MID_S) - 0.5 * float(best["half_len"]) / v + float(pl.get("off", 0.0))
	if tti > at:
		return
	match act:
		"lane":
			var to: int = _free_lane(lane, lanes)
			if bool(best["low"]) and _lane_blocked(prog, to, best["node"]):
				pl["act"] = "jump"                 # the free lane has someone in it: over the cart instead
				return
			if _trace:
				print("    lane %d -> %d for %s %s dp %.2f" % [lane, to, best["type"], str(lanes), best_dp])
			if to < lane:
				st.call("press", "left")
			elif to > lane:
				st.call("press", "right")
		"jump", "slide":
			st.call("press", act)
			pl["done"] = true
		_:
			pl["done"] = true


## How far before the crowd's front edge the strip ends (the crowd's half depth, from the stage).
func _crowd_half(ob: Dictionary) -> float:
	return float(ob["half_len"])


func _plan_for(ob: Dictionary, lanes: Array) -> Dictionary:
	var want: String = "lane"
	if bool(ob["crowd"]):
		var p: Dictionary = {"act": "long", "done": false}
		if clean or _roll(READ_P):
			p["strip_at"] = rng.randf_range(1.2, 4.0) if not clean else 2.6   # metres before the front, on the strip
		else:
			p["late_at"] = rng.randf_range(-0.2, 0.2) if rng.randf() < 0.5 else rng.randf_range(5.6, 7.0)
		if not clean and _roll(WRONG_P):
			p = {"act": "slide", "at": 0.3, "done": false}
		return p
	if lanes.size() >= 3:
		want = "jump" if bool(ob["low"]) else "slide"
	var at: float = _when(0.55)
	var off: float = _when(0.0)
	if not clean and _roll(WRONG_P):
		if want == "jump":
			want = "slide"
		elif want == "slide":
			want = "jump"
		else:
			want = "none" if rng.randf() < 0.5 else "jump"
	return {"act": want, "at": at, "off": off, "done": false}


func _free_lane(cur: int, lanes: Array) -> int:
	var best: int = cur
	var bd: int = 99
	for l: int in [-1, 0, 1]:
		if l in lanes:
			continue
		if absi(l - cur) < bd:
			bd = absi(l - cur)
			best = l
	return best


func _follow_cups(prog: float, lane: int) -> void:
	for c: Dictionary in (st.get("cup_list") as Array):
		if bool(c["taken"]):
			continue
		var dp: float = float(c["progress"]) - prog
		if dp < 0.0 or dp > 6.0:
			continue
		var key: Variant = c["node"]
		if not _plans.has(key):
			_plans[key] = {"follow": _roll(READ_P), "done": false}
		if not bool(_plans[key]["follow"]):
			return
		var want: int = int(c["lane"])
		var step: int = lane + signi(want - lane)
		if step != lane and not _lane_blocked(prog, step):
			if _trace:
				print("    cup lane %d -> %d (cup at %.2f)" % [lane, step, dp])
			st.call("press", "left" if step < lane else "right")
		return


## A lane obstacle not passed yet in `l` close ahead: the cups wait (they lie past it).
func _lane_blocked(prog: float, l: int, but: Variant = null) -> bool:
	for ob: Dictionary in (st.get("obstacles") as Array):
		if bool(ob["hit"]) or bool(ob["dodged"]) or (ob["lanes"] as Array).size() >= 3 or ob["node"] == but:
			continue
		var dp: float = float(ob["progress"]) - prog
		if dp > -float(ob["half_len"]) - 0.3 and dp < 9.0 and l in (ob["lanes"] as Array):
			return true
	return false


func _summary() -> void:
	var per: Array[int] = []
	var won: int = 0
	for r: Dictionary in runs:
		per.append(int(r["fails"]))
		won += 1 if bool(r["won"]) else 0
	var mean: float = 0.0
	for f: int in per:
		mean += float(f)
	mean /= maxf(float(per.size()), 1.0)
	print("SUMMARY run %s %s: %d seeds, %d won, fails %s = %.2f mean" % [diff, "clean" if clean else "sloppy", per.size(), won,
		str(per), mean])
