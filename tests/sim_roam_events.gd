# File: res://tests/sim_roam_events.gd
# Tuning harness for the eight roadside substories (RoamEvents, w10-world2, spec 11.4). Not a regression test: it plays
# the real plays in FreeRoam (traffic on, no crowd) with a sloppy bot, then prints one line per seed and a summary per
# story. A failed attempt counts; the bot retries at once until it wins, at most MAX_TRIES, so the number per seed is
# the fails before a win.
#   - on the bike (shipper, ti_net_po, tre_xe_buyt, nguoi_doi_xe): the Q6 rider of tests/sim_side_delivery.gd (a
#     250-400 ms steering lag, a twitch the wrong way now and then, a slow wander across the lane, corners at the
#     course's speed x its care, the straights at TOP_V by its push, no nitro) along the play's course. The chase: from
#     the start of his route it closes on the shipper and holds his pace near his shoulder, misjudging the gap by up to
#     30 %. The drag:
#     it stops in the ring; DRAG_JUMP of the counts it jumps the start (the play sends it back to the ring); after "go"
#     a 0.15-0.45 s reaction, then flat out.
#   - on foot: the flyer man: it sprints after him and throws a dép every FLIGHT_S once within THROW_R; a throw hits with
#     HIT_P(d) (modelled, the dép itself is not flown). Lu: it heads for the barks (its bearing off by up to 35 degrees
#     far out, 15 within 60 m, true within 20 m), feeds him 0.3-0.8 s after it is in reach, then walks him home,
#     sprinting SPRINT_P of the time; when Lu sits down behind it notices after 1.5-3 s and walks back to him.
#   - the cart: it holds [W]; once the tilt passes its nerve (50-85, drawn per attempt) it lets go and holds [Space]
#     after a 0.2-0.45 s reaction, until the tilt is under 10-20.
#   - the keep-up: each [E] lands off the shuttle's moment by a normal error of sigma 55-85 ms (drawn per attempt), and
#     LAPSE_P of the kicks it is 0.22 s late.
# Each attempt starts fresh (a new Progress ledger, no scare gap). The world's random jump scares are off: one fired
# while the bot was placed and the shared scare gap held the start back. A start the gates still refuse is a "no
# start" fail and prints the gate.
# Run:
#   GODOT=<repo>/.claude/tools/godot_args.sh SIM_ARGS="normal 1 8 all" bash tools/gdtest.sh tests/sim_roam_events.gd LOG
#   (difficulty normal | easy, first seed, seeds, story id | all); the env decides the perks (headless default off,
#   PERKS_ALL=1 every perk on).
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")   # W11: outside user://, removed at the end

const WRONG_P: float = 0.15
const SPRINT_P: float = 0.8
const MAX_TRIES: int = 8
const CARE: Vector2 = Vector2(0.55, 1.0)
const TOP_V: Vector2 = Vector2(22.0, 40.0)
const DRAG_JUMP: float = 0.2
const THROW_R: float = 7.0
const LAPSE_P: float = 0.03
const DT: float = 1.0 / 60.0

var diff: String = "normal"
var seed0: int = 1
var seeds: int = 4
var which: String = "all"
var fr: Node
var ev: RoamEvents
var bike: PlayerBike
var pl: ThirdPersonController
var rng := RandomNumberGenerator.new()
var runs: Array[Dictionary] = []
var _t: float = 0.0
var _wander_ph: float = 0.0
var _steer_hist := PackedFloat32Array()
var _ray_q := PhysicsRayQueryParameters3D.new()
var _care: float = 1.0
var _s_bot: float = 0.0
var _end: String = ""
# per-play bot state
var _react_t: float = -1.0
var _throw_t: float = 0.0
var _hit_at: float = -1.0
var _nerve: float = 60.0
var _calm: float = 15.0
var _sigma: float = 0.07
var _press_at: float = -1.0
var _notice_t: float = -1.0
var _sprint_off_t: float = 0.0
var _feed_t: float = -1.0
var _aim_err: float = 0.0
var _gap_k: float = 1.0
var _n_att: int = 0
var trace: bool = false                # a fifth argument "trace": the play's state every second, one try per seed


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
	PlayerBike.sfx_dir = OS.get_cache_dir().replace("\\", "/").trim_suffix("/") + "/fptu_sim_roam_no_sfx/"
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await physics_frame


func _run() -> void:
	Difficulty.set_easy(diff == "easy")
	print("--- SIM ROAM EVENTS (sloppy bot, %s, seeds %d..%d, perks %s) ---" % [diff, seed0, seed0 + seeds - 1, "on" if Perks.enabled else "off"])
	Progress.reset_for_test()
	fr = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate()
	fr.set("crowd_enabled", false)
	fr.set("mayhem_enabled", false)
	root.add_child(fr)
	await _frames(30)
	bike = fr.get("bike")
	pl = fr.get("player")
	ev = RoamEvents.of(fr)
	if ev == null:
		print("SCRIPT ERROR: no RoamEvents")
		TmpUser.cleanup()
		quit(1)
		return
	ev.manual = true
	var rs: Variant = fr.get("random_scares")
	if rs is Node:
		(rs as Node).process_mode = Node.PROCESS_MODE_DISABLED   # the world's own jump scares are not the story's
	ev.story_done.connect(func(_i: String, _p: int) -> void: _end = "done")
	ev.story_failed.connect(func(_i: String, why: String) -> void: _end = why)
	for st: Dictionary in RoamEvents.STORIES:
		var id: String = String(st["id"])
		if which != "all" and not which.split(",").has(id):
			continue
		fr.call("set_time_of_day", "night" if bool(st.get("night", false)) else "day")
		for m: int in seeds:
			await _seed_run(id, seed0 + m)
	_summary()
	_release()
	Difficulty.set_easy(false)
	TmpUser.cleanup()
	quit(0)


func _seed_run(id: String, sd: int) -> void:
	var fails: int = 0
	var won: bool = false
	var notes: Array[String] = []
	var t_won: float = 0.0
	for k: int in MAX_TRIES:
		rng.seed = sd * 7919 + k * 104729 + (1 if diff == "easy" else 0)
		Difficulty.set_easy(diff == "easy")
		var r: Array = await _attempt(id)
		notes.append("%s %.0fs" % [String(r[0]), float(r[1])])
		if String(r[0]) == "done":
			won = true
			t_won = float(r[1])
			break
		fails += 1
		if trace:
			break
	runs.append({"id": id, "fails": fails, "won": won, "t": t_won})
	print("  %s %s seed %d: %s after %d fails (attempts: %s)" % [id, diff, sd, "won" if won else "NOT WON", fails, ", ".join(PackedStringArray(notes))])


func _attempt(id: String) -> Array:
	var i: int = RoamEvents.index_of(id)
	var st: Dictionary = RoamEvents.STORIES[i]
	var play: String = String(st["play"])
	_n_att += 1
	Progress.path = TmpUser.file("sim_roam_events_%d.cfg" % _n_att)   # a fresh ledger each attempt (the story is not won yet)
	Progress.reset_for_test()
	RandomScares.last_any_msec = -100000000
	_t = 0.0
	_end = ""
	_wander_ph = rng.randf_range(0.0, TAU)
	_steer_hist.clear()
	_care = rng.randf_range(CARE.x, CARE.y)
	_s_bot = 0.0
	_react_t = -1.0
	_throw_t = 0.0
	_hit_at = -1.0
	_nerve = rng.randf_range(50.0, 85.0)
	_calm = rng.randf_range(10.0, 20.0)
	_sigma = rng.randf_range(0.055, 0.085)
	_press_at = -1.0
	_notice_t = -1.0
	_sprint_off_t = 0.0
	_feed_t = -1.0
	_gap_k = rng.randf_range(0.7, 1.3)
	var at: Vector2 = st["at"]
	var spot := Vector3(at.x, 0.0, at.y)
	if bool(st.get("foot", false)):
		await _place_foot(spot + Vector3(2.0, 0.0, 0.0))
	else:
		await _place_bike(spot + Vector3(3.0, 0.0, 0.0), 0.0)
	ev.tick()
	if not ev.accept(i):
		print("    no start: %s" % _why_not())
		_release()
		return ["no start", 0.0]
	ev.rng.seed = rng.randi()   # the play's own draws (the cart's drift, Tí's launch) follow the seed too
	if play == "drag":
		var rp: Vector2 = ev.ring_pos()
		await _place_bike(Vector3(rp.x, 0.0, rp.y), ev.course.yaw_at(1.0))
	elif play == "chase":
		var c0: Vector2 = ev.course.world(0.0, 0.0)
		await _place_bike(Vector3(c0.x, 0.0, c0.y), ev.course.yaw_at(1.0))
	var cap: int = 60 * 400
	var n: int = 0
	while _end == "" and n < cap:
		await _frames(1)
		n += 1
		_t += DT
		call("_bot_" + play, DT)
		ev.advance(DT)
		if trace and n % 60 == 0:
			var f: Node3D = bike if bool(fr.get("mounted")) else pl
			print("    t %.0f state %s ev.t %.1f at (%.1f, %.1f) v %.1f s_bot %.0f / %.0f mover_s %.0f" % [_t, ev.state, ev.t,
				f.global_position.x, f.global_position.z, bike.current_speed_ms, _s_bot, ev.course.length if ev.course else 0.0, ev.mover_s])
	_release()
	var out: Array = [_end if _end != "" else "stuck", ev.t if _end != "done" else _t]
	if ev.cur >= 0:
		ev.quit()
	await _frames(3)
	Progress.reset_for_test()
	return out


## The gate that refused accept (RoamEvents.available and _busy, in their order).
func _why_not() -> String:
	if ev.cur >= 0:
		return "a play is running (%d)" % ev.cur
	if ZoneRules.busy(fr):
		return "ZoneRules.busy (a cinematic, a story mission or a side activity)"
	var w: Variant = fr.get("wanted")
	if w is WantedDirector and ((w as WantedDirector).stars > 0 or String((w as WantedDirector).state) != "free"):
		return "wanted: %d stars, state %s" % [(w as WantedDirector).stars, (w as WantedDirector).state]
	if not RoamEvents.scare_ok():
		return "the scare gap"
	return "another gate (story busy, Day 0, the hour, or on the bike for a foot story)"


func _place_bike(p: Vector3, yaw: float) -> void:
	_ray_q.from = Vector3(p.x, 8.0, p.z)
	_ray_q.to = Vector3(p.x, -6.0, p.z)
	_ray_q.exclude = [bike.get_rid(), pl.get_rid()]
	var hit: Dictionary = fr.get_world_3d().direct_space_state.intersect_ray(_ray_q)
	var fy: float = (hit["position"] as Vector3).y if not hit.is_empty() else 0.05
	var origin := Vector3(p.x, fy - SideRace.BIKE_FLOOR_OFFSET, p.z)
	if not bool(fr.get("mounted")):
		if bool(fr.get("bike_parked")):
			bike.global_position = origin
			bike.rotation = Vector3(0.0, yaw, 0.0)
		pl.call("teleport", origin + Vector3(0.0, SideRace.BIKE_FLOOR_OFFSET, 0.0), yaw)
		fr.call("mount_bike")
	bike.global_transform = Transform3D(Basis(Vector3.UP, yaw), origin)
	bike.set("velocity", Vector3.ZERO)
	bike.current_speed_ms = 0.0
	await _frames(2)


func _place_foot(p: Vector3) -> void:
	if bool(fr.get("mounted")):
		fr.call("dismount_bike")
		await _frames(5)
	var spot: Variant = fr.call("find_free_spot", Vector3(p.x, 0.0, p.z), 0.0, 4)
	var at: Vector3 = spot if spot is Vector3 else p
	pl.call("teleport", at + Vector3(0.0, 0.05, 0.0), 0.0)
	pl.stamina = 1.0
	await _frames(2)


func _release() -> void:
	for a: String in ["gas", "brake", "steer_left", "steer_right", "drift", "nitro"]:
		Input.action_release(a)
	if pl:
		pl.input_override = null
		pl.sprint_override = false
	if ev:
		ev.bot_push = false
		ev.bot_steady = false


# ---------------------------------------------------------------------------
# The bike rider
# ---------------------------------------------------------------------------
## Steers along course c toward offset d at s + look, at speed vt (m/s; corners capped by the care).
func _ride(dt: float, c: DriftCourse, vt: float, d_off: float = 0.0) -> void:
	var bp := Vector2(bike.global_position.x, bike.global_position.z)
	_s_bot = c.project_near(bp, _s_bot).x
	var s: float = _s_bot
	var v: float = bike.current_speed_ms
	var wander: float = sin(_t * 0.5 + _wander_ph) * 0.6 + sin(_t * 1.3 + _wander_ph * 2.0) * 0.3
	var look: float = clampf(v * 0.45, 4.0, 12.0)
	var hw: float = c.half_width_at(s + look)
	var tgt: Vector2 = c.world(s + look, clampf(d_off + wander, -hw + 0.8, hw - 0.8))
	var z: Vector3 = bike.global_transform.basis.z
	var f := Vector2(-z.x, -z.z).normalized()
	var to: Vector2 = (tgt - bp).normalized()
	var ang: float = atan2(f.x * to.y - f.y * to.x, f.dot(to))
	_steer_hist.append(clampf(ang * 2.4, -1.0, 1.0))
	var st: float = _steer_hist[0] if _steer_hist.size() >= 6 else 0.0
	if _steer_hist.size() > 6:
		_steer_hist.remove_at(0)
	if rng.randf() < WRONG_P * dt:
		st = -st
	Input.action_release("steer_left")
	Input.action_release("steer_right")
	if st < -0.02:
		Input.action_press("steer_left", -st)
	elif st > 0.02:
		Input.action_press("steer_right", st)
	var rr: float = minf(minf(c.radius_at(s + 6.0), c.radius_at(s + 12.0)), c.radius_at(s + maxf(v, 12.0)))
	if rr < 30.0:
		vt = minf(vt, c.speed_at(s + 8.0) * _care if rr >= 13.0 else 6.0)
	if absf(ang) > 0.9:
		vt = minf(vt, 6.0)
	Input.action_release("gas")
	Input.action_release("brake")
	if v < vt - 0.3:
		Input.action_press("gas")
	elif v > vt + 1.5:
		Input.action_press("brake", clampf((v - vt) / 6.0, 0.2, lerpf(0.4, 1.0, inverse_lerp(CARE.x, CARE.y, _care))))


func _push_v() -> float:
	return lerpf(TOP_V.x, TOP_V.y, inverse_lerp(CARE.x, CARE.y, _care))


func _bot_chase(dt: float) -> void:
	if ev.course == null or ev.mover == null:
		return
	var mp := Vector2(ev.mover.global_position.x, ev.mover.global_position.z)
	var s_m: float = ev.mover_s
	var gap: float = (s_m - _s_bot) * _gap_k
	var vt: float = _push_v() if gap > 12.0 else ev.mover_v + clampf((gap - 2.5) * 0.9, -6.0, 8.0)
	_ride(dt, ev.course, maxf(vt, 0.0), 1.4 if gap < 8.0 else 0.0)
	var _unused: Vector2 = mp


func _bot_drag(dt: float) -> void:
	match ev.state:
		"run":
			# back to the ring after a false start (the ride back is not simulated)
			if absf(bike.current_speed_ms) > 0.5 or _react_t >= 0.0:
				_react_t = -1.0
				var rp: Vector2 = ev.ring_pos()
				_place_bike_now(Vector3(rp.x, 0.0, rp.y), ev.course.yaw_at(1.0))
		"count":
			Input.action_release("brake")
			Input.action_release("gas")
			if _react_t < 0.0 and rng.randf() < DRAG_JUMP * dt / 3.0 and ev.t > -1.0:
				_react_t = 0.0
			if _react_t >= 0.0:
				Input.action_release("brake")
				Input.action_press("gas")
		"go":
			if _react_t < 0.0:
				_react_t = _t + rng.randf_range(0.15, 0.45)
			if _t < _react_t:
				return
			_ride(dt, ev.course, 60.0, 1.5)


func _place_bike_now(p: Vector3, yaw: float) -> void:
	bike.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, bike.global_position.y, p.z))
	bike.set("velocity", Vector3.ZERO)
	bike.current_speed_ms = 0.0
	Input.action_release("gas")


func _bot_carry(dt: float) -> void:
	if ev.state == "pick":
		return
	_ride(dt, ev.course, _push_v())


func _bot_ghost(dt: float) -> void:
	_bot_carry(dt)


# ---------------------------------------------------------------------------
# On foot
# ---------------------------------------------------------------------------
func _run_to(dt: float, p: Vector3, sprint: bool) -> void:
	var to := Vector2(p.x - pl.global_position.x, p.z - pl.global_position.z)
	if to.length() < 0.4:
		pl.input_override = Vector2.ZERO
		return
	var dir: Vector2 = to.normalized().rotated(sin(_t * 0.7 + _wander_ph) * 0.1)
	pl.yaw = atan2(-dir.x, -dir.y)
	pl.input_override = Vector2(0.0, -1.0)
	if _sprint_off_t > 0.0:
		_sprint_off_t -= dt
		pl.sprint_override = false
	else:
		pl.sprint_override = sprint
		if sprint and rng.randf() < (1.0 - SPRINT_P) * dt / 2.0:
			_sprint_off_t = rng.randf_range(1.0, 3.0)


## The chance a thrown dép hits the flyer man d m away (modelled).
static func hit_p(d: float) -> float:
	return clampf(0.8 - 0.07 * d, 0.15, 0.7)


func _bot_flyer(dt: float) -> void:
	var m: Vector3 = ev.mover.global_position
	var d: float = Vector2(m.x - pl.global_position.x, m.z - pl.global_position.z).length()
	_run_to(dt, m, d > 3.0)
	if _hit_at >= 0.0 and _t >= _hit_at:
		_hit_at = -1.0
		ev.flyer_hit()
	_throw_t -= dt
	if _throw_t <= 0.0 and d <= THROW_R:
		_throw_t = WeaponDep.FLIGHT_S
		if rng.randf() < hit_p(d):
			_hit_at = _t + d / 14.0


func _bot_lu(dt: float) -> void:
	var lu: Node3D = ev.lu_node
	if lu == null:
		return
	if not ev.fed:
		var to: Vector3 = lu.global_position - pl.global_position
		to.y = 0.0
		var dist: float = to.length()
		if dist < 2.2:
			pl.input_override = Vector2.ZERO
			if _feed_t < 0.0:
				_feed_t = _t + rng.randf_range(0.3, 0.8)
			elif _t >= _feed_t:
				ev.feed()
			return
		if fmod(_t, 2.5) < dt or _aim_err == 0.0:
			var spread: float = deg_to_rad(35.0 if dist > 60.0 else (15.0 if dist > 20.0 else 0.0))
			_aim_err = rng.randf_range(-spread, spread) + 0.0001
		var aim: Vector3 = pl.global_position + to.rotated(Vector3.UP, _aim_err).normalized() * minf(dist, 10.0)
		_run_to(dt, aim, true)
		return
	var home: Vector3 = ev.spots[ev.cur]
	var behind: float = Vector2(lu.global_position.x - pl.global_position.x, lu.global_position.z - pl.global_position.z).length()
	if behind > RoamEvents.LU_FOLLOW.y:
		if _notice_t < 0.0:
			_notice_t = _t + rng.randf_range(1.5, 3.0)
	if _notice_t >= 0.0 and _t >= _notice_t:
		_run_to(dt, lu.global_position, false)
		if behind < 5.0:
			_notice_t = -1.0
		return
	_run_to(dt, home, true)


func _bot_cart(dt: float) -> void:
	ev.bot_push = true
	if not ev.bot_steady and absf(ev.tilt) > _nerve:
		if _react_t < 0.0:
			_react_t = _t + rng.randf_range(0.2, 0.45)
		elif _t >= _react_t:
			ev.bot_steady = true
			_react_t = -1.0
	elif ev.bot_steady and absf(ev.tilt) < _calm:
		ev.bot_steady = false
	var _u: float = dt


func _bot_dacau(_dt: float) -> void:
	if _press_at < 0.0:
		var e: float = rng.randfn(0.0, _sigma)
		if rng.randf() < LAPSE_P:
			e = 0.22
		_press_at = _t + ev.kick_due() + e
	if _t >= _press_at:
		_press_at = -1.0
		ev.kick()


func _summary() -> void:
	for st: Dictionary in RoamEvents.STORIES:
		var id: String = String(st["id"])
		var per: Array[int] = []
		var ts: Array[float] = []
		var never: int = 0
		for r: Dictionary in runs:
			if String(r["id"]) != id:
				continue
			per.append(int(r["fails"]))
			if bool(r["won"]):
				ts.append(snappedf(float(r["t"]), 0.1))
			else:
				never += 1
		if per.is_empty():
			continue
		var mean: float = 0.0
		for x: int in per:
			mean += float(x)
		mean /= float(per.size())
		print("SUMMARY fails %s %s perks %s: mean %.2f before a win, per seed %s, never %d, win times %s" % [
			id, diff, "on" if Perks.enabled else "off", mean, str(per), never, str(ts)])
