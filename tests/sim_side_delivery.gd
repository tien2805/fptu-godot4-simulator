# File: res://tests/sim_side_delivery.gd
# Tuning harness for the free-roam deliveries (w10-world2, spec 11.1). Not a regression test: it plays the real
# SideDelivery runs in FreeRoam with the traffic on (no crowd) and a sloppy bot, then prints one line per attempt and a
# summary per run.
#   - bike runs (giao_com, giao_dem, giao_tra_sua): the Q6 rider of tests/sim_side_race.gd on the real bike (250-400 ms
#     steering lag, 15 % of the decisions wrong or 0.3 s late, a slow wander across the lane, corners at the course's
#     speed x its care, no nitro) along the run's route course; within LEAVE_M of a drop that sits off the road it turns
#     to the drop ring and back. It does not look out for the traffic. Its push is drawn per attempt (CARE: a sloppy
#     rider does not hold one pace): the straights at TOP_V from 22 m/s (push 0.55) to flat out, the corner speed x
#     push, and the hardest it brakes from 40 % to full.
#   - the foot run (giao_campus): along the run's path on foot, holding sprint SPRINT_P of the time (it forgets in 1-3 s
#     spells), turning to the next point 250-400 ms after it passes one (overshooting), a small wander. Pinned to a wall
#     (under STUCK_V for STUCK_S, as after an overshoot past the room 311 door), it jogs back toward the point it passed
#     for BACK_S and tries again, as a player would.
# A failed attempt (the time, the order spilled, off the bike or on it) counts; the bot tries again from the start until
# it delivers, at most MAX_TRIES, so the number per seed is the fails before a delivered run.
# Run:
#   GODOT=<repo>/.claude/tools/godot_args.sh SIM_ARGS="normal 1 8 all" bash tools/gdtest.sh tests/sim_side_delivery.gd LOG
#   (difficulty normal | easy, first seed, seeds, run giao_com | giao_dem | giao_tra_sua | giao_campus | all); the env
#   decides the perks (headless default off, PERKS_ALL=1 every perk on).
extends SceneTree

const WRONG_P: float = 0.15
const SPRINT_P: float = 0.8
const MAX_TRIES: int = 8
const LEAVE_M: float = 18.0
const CARE: Vector2 = Vector2(0.55, 1.0)
const TOP_V: Vector2 = Vector2(22.0, 40.0)
const STUCK_V: float = 0.8
const STUCK_S: float = 0.6
const BACK_S: float = 0.8

var diff: String = "normal"
var seed0: int = 1
var seeds: int = 4
var which: String = "all"
var fr: Node
var bike: PlayerBike
var dv: SideDelivery
var rng := RandomNumberGenerator.new()
var runs: Array[Dictionary] = []
var _t: float = 0.0
var _wander_ph: float = 0.0
var _steer_hist := PackedFloat32Array()
var _ray_q := PhysicsRayQueryParameters3D.new()
var _wp: int = 1                       # foot: the path point it heads for
var _wp_turn_t: float = -1.0           # foot: the time it turns to _wp (its lag)
var _aim := Vector2.ZERO
var _sprint_off_t: float = 0.0
var _stuck_t: float = 0.0              # foot: how long it has pressed on without moving
var _back_t: float = 0.0               # foot: backing off toward the point it passed
var _care: float = 1.0
var _slosh_lat: float = 0.0            # trace: the cargo lost to the corners and to the brakes
var _slosh_brake: float = 0.0
var trace: bool = false                # a fifth argument "trace": the bot's spot every 5 s, one try per seed


func _initialize() -> void:
	Engine.max_fps = 0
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
		trace = a[4] == "trace"
	PlayerBike.sfx_dir = OS.get_cache_dir().replace("\\", "/").trim_suffix("/") + "/fptu_sim_delivery_no_sfx/"
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await physics_frame


func _run() -> void:
	Difficulty.set_easy(diff == "easy")
	print("--- SIM SIDE DELIVERY (sloppy bot, %s, seeds %d..%d, perks %s) ---" % [diff, seed0, seed0 + seeds - 1, "on" if Perks.enabled else "off"])
	fr = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate()
	fr.set("crowd_enabled", false)
	fr.set("mayhem_enabled", false)
	root.add_child(fr)
	await _frames(30)
	bike = fr.get("bike")
	var ids: Array[String] = SideDelivery.ORDER if which == "all" else ([which] as Array[String])
	for rid: String in ids:
		if fr.has_method("set_time_of_day"):
			fr.call("set_time_of_day", "night" if bool(SideDelivery.RUNS[rid]["night"]) else "day")
		for m: int in seeds:
			await _seed_run(rid, seed0 + m)
	_summary()
	_release()
	Difficulty.set_easy(false)
	quit(0)


func _seed_run(rid: String, sd: int) -> void:
	var fails: int = 0
	var won: bool = false
	var notes: Array[String] = []
	var res_won: Dictionary = {}
	for k: int in MAX_TRIES:
		rng.seed = sd * 7919 + k * 104729 + (1 if diff == "easy" else 0)
		Difficulty.set_easy(diff == "easy")
		var r: Dictionary = await _attempt(rid)
		notes.append("%s %.0fs/%.0f c%d k%.2f h%.2f" % [String(r["end"]), float(r["t"]), float(r["par"]), int(r["crashes"]), float(r["care"]), float(r["cargo"])])
		if String(r["end"]) == "done":
			won = true
			res_won = r
			break
		fails += 1
		if trace:
			break
	runs.append({"id": rid, "seed": sd, "fails": fails, "won": won, "rank": String(res_won.get("rank", "-")),
		"ratio": float(res_won.get("t", 0.0)) / maxf(float(res_won.get("par", 1.0)), 0.01)})
	print("  %s %s seed %d: %s after %d fails (attempts: %s)" % [rid, diff, sd, "delivered" if won else "NOT DELIVERED", fails,
		", ".join(PackedStringArray(notes))])


func _attempt(rid: String) -> Dictionary:
	var foot: bool = bool((SideDelivery.RUNS[rid] as Dictionary).get("foot", false))
	var c: DriftCourse = SideDelivery.route_course(rid)
	_t = 0.0
	_wander_ph = rng.randf_range(0.0, TAU)
	_steer_hist.clear()
	_wp = 1
	_wp_turn_t = -1.0
	_sprint_off_t = 0.0
	_stuck_t = 0.0
	_back_t = 0.0
	_care = rng.randf_range(CARE.x, CARE.y)
	if foot:
		await _place_foot(c)
	else:
		await _place_bike(c)
	await _frames(10)
	dv = SideDelivery.new()
	fr.add_child(dv)
	dv.setup({"roam": fr, "id": rid})
	dv.auto_tick = false
	var end: Array = [""]
	dv.finished.connect(func(_i: String, _r: Dictionary) -> void: end[0] = "done")
	dv.failed.connect(func(_i: String, why: String) -> void: end[0] = why)
	dv.start()
	var n: int = 0
	var cap: int = int((dv.par_t * maxf(SideDelivery.LIMIT_K, SideDelivery.LIMIT_K_NORMAL) + 10.0) * 60.0)
	_slosh_lat = 0.0
	_slosh_brake = 0.0
	while String(end[0]) == "" and n < cap:
		await _frames(1)
		n += 1
		if foot:
			_foot_bot(1.0 / 60.0, c)
		else:
			_bike_bot(1.0 / 60.0, c)
		dv.advance(1.0 / 60.0)
		if trace:
			_slosh_lat += maxf(0.0, dv.a_lat - SideDelivery.LAT_SAFE) / 60.0
			_slosh_brake += maxf(0.0, dv.a_brake - SideDelivery.BRAKE_SAFE) / 60.0
		if trace and n % 300 == 0:
			var f: Node3D = bike if not foot else fr.get("player")
			print("    t %.0f leg %d s_p %.0f / %.0f d_p %.1f at (%.1f, %.1f) v %.1f cargo %.2f (corners %.1f, brakes %.1f m/s2 s)" % [dv.t, dv.leg, dv.s_p,
				c.length, dv.d_p, f.global_position.x, f.global_position.z, bike.current_speed_ms if not foot else (f as ThirdPersonController).horizontal_speed,
				dv.cargo, _slosh_lat, _slosh_brake])
	_release()
	var out: Dictionary = {"end": String(end[0]) if String(end[0]) != "" else "stuck", "t": dv.t, "par": dv.par_t, "crashes": dv.crashes,
		"rank": String(dv.result.get("rank", "-")), "care": _care, "cargo": dv.cargo}
	if String(out["end"]) == "done":
		out["t"] = float(dv.result.get("time", dv.t))
	dv.stop()
	dv.queue_free()
	await _frames(3)
	return out


func _place_bike(c: DriftCourse) -> void:
	var p: Vector2 = c.world(0.0, 0.0)
	var yaw: float = c.yaw_at(2.0)
	_ray_q.from = Vector3(p.x, 8.0, p.y)
	_ray_q.to = Vector3(p.x, -6.0, p.y)
	_ray_q.exclude = [bike.get_rid()]
	var hit: Dictionary = fr.get_world_3d().direct_space_state.intersect_ray(_ray_q)
	var fy: float = (hit["position"] as Vector3).y if not hit.is_empty() else 0.05
	var origin := Vector3(p.x, fy - SideRace.BIKE_FLOOR_OFFSET, p.y)
	if not bool(fr.get("mounted")):
		var pl: Node = fr.get("player")
		if bool(fr.get("bike_parked")):
			bike.global_position = origin
			bike.rotation = Vector3(0.0, yaw, 0.0)
		if pl and pl.has_method("teleport"):
			pl.call("teleport", origin + Vector3(0.0, SideRace.BIKE_FLOOR_OFFSET, 0.0), yaw)
		fr.call("mount_bike")
	bike.global_transform = Transform3D(Basis(Vector3.UP, yaw), origin)
	bike.set("velocity", Vector3.ZERO)
	bike.current_speed_ms = 0.0
	await _frames(2)


func _place_foot(c: DriftCourse) -> void:
	if bool(fr.get("mounted")):
		fr.call("dismount_bike")
		await _frames(5)
	var p: Vector2 = c.world(0.0, 0.0)
	var pl: ThirdPersonController = fr.get("player")
	var spot: Variant = fr.call("find_free_spot", Vector3(p.x, 0.0, p.y), 0.0, 3)
	var at: Vector3 = spot if spot is Vector3 else Vector3(p.x, 0.0, p.y)
	pl.call("teleport", at + Vector3(0.0, 0.05, 0.0), c.yaw_at(1.0))
	pl.stamina = 1.0
	await _frames(2)


func _release() -> void:
	for a: String in ["gas", "brake", "steer_left", "steer_right", "drift", "nitro"]:
		Input.action_release(a)
	var pl: Variant = fr.get("player") if fr else null
	if pl is ThirdPersonController:
		(pl as ThirdPersonController).input_override = null
		(pl as ThirdPersonController).sprint_override = false


## The drop ring the bot heads for when it is near (off the road): its point, or INF.
func _drop_aim(c: DriftCourse, s: float) -> Vector2:
	if dv.leg >= dv.drop_s.size():
		return Vector2(INF, INF)
	var tg: Vector2 = dv.target()
	if float(dv.drop_s[dv.leg]) - s < LEAVE_M and c.point(float(dv.drop_s[dv.leg])).distance_to(tg) > 3.0:
		return tg
	return Vector2(INF, INF)


func _bike_bot(dt: float, c: DriftCourse) -> void:
	_t += dt
	var s: float = dv.s_p
	var v: float = bike.current_speed_ms
	var wander: float = sin(_t * 0.5 + _wander_ph) * 0.6 + sin(_t * 1.3 + _wander_ph * 2.0) * 0.3
	var look: float = clampf(v * 0.45, 4.0, 12.0)
	var tgt: Vector2 = c.world(s + look, clampf(wander, -c.half_width_at(s + look) + 1.0, c.half_width_at(s + look) - 1.0))
	var off: Vector2 = _drop_aim(c, s)
	var vt: float = lerpf(TOP_V.x, TOP_V.y, inverse_lerp(CARE.x, CARE.y, _care))
	if off.x != INF:
		tgt = off
		vt = 7.0
	var bp := Vector2(bike.global_position.x, bike.global_position.z)
	var z: Vector3 = bike.global_transform.basis.z
	var f := Vector2(-z.x, -z.z).normalized()
	var to: Vector2 = (tgt - bp).normalized()
	var ang: float = atan2(f.x * to.y - f.y * to.x, f.dot(to))
	_steer_hist.append(clampf(ang * 2.4, -1.0, 1.0))
	var st: float = _steer_hist[0] if _steer_hist.size() >= 6 else 0.0
	if _steer_hist.size() > 6:
		_steer_hist.remove_at(0)
	if rng.randf() < WRONG_P * dt:     # now and then a twitch the wrong way
		st = -st
	Input.action_release("steer_left")
	Input.action_release("steer_right")
	if st < -0.02:
		Input.action_press("steer_left", -st)
	elif st > 0.02:
		Input.action_press("steer_right", st)
	if off.x == INF:
		var rr: float = minf(minf(c.radius_at(s + 6.0), c.radius_at(s + 12.0)), c.radius_at(s + maxf(v, 12.0)))
		if rr < 30.0:
			vt = c.speed_at(s + 8.0) * _care if rr >= 13.0 else 6.0
		if absf(ang) > 0.9:
			vt = minf(vt, 6.0)       # turned away from the line (after a drop): slow round
	Input.action_release("gas")
	Input.action_release("brake")
	if v < vt - 0.3:
		Input.action_press("gas")
	elif v > vt + 1.5:
		Input.action_press("brake", clampf((v - vt) / 6.0, 0.2, lerpf(0.4, 1.0, inverse_lerp(CARE.x, CARE.y, _care))))


func _foot_bot(dt: float, c: DriftCourse) -> void:
	_t += dt
	var pl: ThirdPersonController = fr.get("player")
	var path: Array[Vector2] = SideDelivery.foot_path(dv.id)
	if path.is_empty():
		return
	var p := Vector2(pl.global_position.x, pl.global_position.z)
	if _wp < path.size() and p.distance_to(path[_wp]) < 1.6 and _wp_turn_t < 0.0:
		var d: float = rng.randf_range(0.25, 0.4)
		if rng.randf() < WRONG_P * 0.5:
			d += 0.3
		_wp_turn_t = _t + d
	if _wp_turn_t >= 0.0 and _t >= _wp_turn_t:
		_wp_turn_t = -1.0
		_wp = mini(_wp + 1, path.size() - 1)
	if _back_t > 0.0:
		_back_t -= dt
		var bk: Vector2 = path[maxi(_wp - 1, 0)] - p
		if bk.length() > 0.3:
			pl.yaw = atan2(-bk.x, -bk.y)
		pl.input_override = Vector2(0.0, -1.0) if bk.length() > 0.3 else Vector2.ZERO
		pl.sprint_override = false
		return
	_stuck_t = _stuck_t + dt if pl.horizontal_speed < STUCK_V else 0.0
	if _stuck_t > STUCK_S:
		_stuck_t = 0.0
		_back_t = BACK_S
		return
	var tg: Vector2 = path[_wp]
	var to: Vector2 = tg - p
	if to.length() < 0.3:
		pl.input_override = Vector2.ZERO
		return
	var wander: float = sin(_t * 0.7 + _wander_ph) * 0.12
	var dir: Vector2 = to.normalized().rotated(wander)
	pl.yaw = atan2(-dir.x, -dir.y)
	pl.input_override = Vector2(0.0, -1.0)
	if _sprint_off_t > 0.0:
		_sprint_off_t -= dt
		pl.sprint_override = false
	else:
		pl.sprint_override = true
		if rng.randf() < (1.0 - SPRINT_P) * dt / 2.0:
			_sprint_off_t = rng.randf_range(1.0, 3.0)


func _summary() -> void:
	for rid: String in SideDelivery.ORDER:
		var per: Array[int] = []
		var ranks: Dictionary = {}
		var ratio: Array[float] = []
		var never: int = 0
		for r: Dictionary in runs:
			if String(r["id"]) != rid:
				continue
			per.append(int(r["fails"]))
			if bool(r["won"]):
				ranks[String(r["rank"])] = int(ranks.get(String(r["rank"]), 0)) + 1
				ratio.append(snappedf(float(r["ratio"]), 0.01))
			else:
				never += 1
		if per.is_empty():
			continue
		var mean: float = 0.0
		for x: int in per:
			mean += float(x)
		mean /= float(per.size())
		print("SUMMARY fails %s %s perks %s: mean %.2f before a delivered run, per seed %s, never %d, ranks %s, time / par %s" % [
			rid, diff, "on" if Perks.enabled else "off", mean, str(per), never, str(ranks), str(ratio)])
