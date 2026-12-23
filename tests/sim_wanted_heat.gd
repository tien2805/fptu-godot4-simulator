# File: res://tests/sim_wanted_heat.gd
# Balance harness for the bike heat (Wave 10 stream world2, spec 10.2 / 10.3). Not a regression test: in FreeRoam with
# the crowd and the traffic on, the Q6 sloppy rider of tests/sim_side_delivery.gd rides the corridor from the FPTU gate
# towards BE6 (RoadNav's roads, stopping 80 m short of the BE6 door so the door's "Dắt xe" zone is not in it; at the end
# he starts over at the gate) for RIDE_S, then prints per seed the people he knocked down, the hits that counted
# (WantedDirector.bike_hits: 30 km/h or more), the "Dắt xe" heat, his crashes and the most stars. The bar (spec 10.2):
# a sloppy rider stays under 3 stars unless he hits people; both kinds of run are counted in the summary. The bot does
# not look out for people, so whether it hits anyone is the crowd's and the seed's doing. It does not look out for the
# traffic either: stuck behind a car that waits for it (no STUCK_M of progress in STUCK_S) it is put SKIP_M further on, as
# a player would ride round it (counted, "skips"). A catch (pulled over, or a
# bust) ends that run early (the stars it reached are kept). Each seed gets a fresh FreeRoam and a fresh ledger.
# Run:
#   GODOT=<repo>/.claude/tools/godot_args.sh SIM_ARGS="normal 1 4" bash tools/gdtest.sh tests/sim_wanted_heat.gd LOG
#   (difficulty normal | easy, first seed, seeds[, "trace": the rider's spot every 5 s and every crash]); the env decides
#   the perks (PERKS_ALL=1 every perk on).
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")   # W11: outside user://, removed at the end

const RIDE_S: float = 300.0
const WRONG_P: float = 0.15
const CARE: Vector2 = Vector2(0.55, 1.0)
const TOP_V: Vector2 = Vector2(22.0, 40.0)
const FROM: Vector2 = Vector2(16.1, 99.5)
const END_SHORT: float = 80.0
const DT: float = 1.0 / 60.0
const STUCK_S: float = 3.0
const STUCK_M: float = 1.0
const SKIP_M: float = 12.0

var diff: String = "normal"
var seed0: int = 1
var seeds: int = 4
var trace: bool = false
var fr: Node
var bike: PlayerBike
var wanted: WantedDirector
var rng := RandomNumberGenerator.new()
var runs: Array[Dictionary] = []
var _t: float = 0.0
var _wander_ph: float = 0.0
var _steer_hist := PackedFloat32Array()
var _care: float = 1.0
var _s: float = 0.0
var _ray_q := PhysicsRayQueryParameters3D.new()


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
		trace = a[3] == "trace"
	PlayerBike.sfx_dir = OS.get_cache_dir().replace("\\", "/").trim_suffix("/") + "/fptu_sim_heat_no_sfx/"
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await physics_frame


func _run() -> void:
	Difficulty.set_easy(diff == "easy")
	print("--- SIM WANTED HEAT (sloppy rider, the corridor, crowd and traffic on, %s, seeds %d..%d, perks %s) ---" % [diff, seed0,
		seed0 + seeds - 1, "on" if Perks.enabled else "off"])
	for m: int in seeds:
		rng.seed = (seed0 + m) * 7919
		await _ride_one(seed0 + m)
	_summary()
	Difficulty.set_easy(false)
	TmpUser.cleanup()
	quit(0)


func _course(a: Vector2, b: Vector2) -> DriftCourse:
	var nav: RoadNav = RoadNav.of(fr.get("md"))
	var leg: PackedVector2Array = nav.route(a, b)
	var pts: Array[Vector2] = []
	var w: Array[float] = []
	for p: Vector2 in leg:
		if not pts.is_empty() and pts[pts.size() - 1].distance_to(p) <= 0.5:
			continue
		if not pts.is_empty():
			var q: Vector2 = pts[pts.size() - 1]
			var n: int = ceili(q.distance_to(p) / SideDelivery.DENSE_M)
			for k: int in range(1, n):
				pts.append(q.lerp(p, float(k) / float(n)))
				w.append(3.0)
		pts.append(p)
		w.append(3.0)
	var c := DriftCourse.new()
	c.build(pts, w, [0, pts.size() - 1] as Array[int], pts.size() - 1)
	return c


func _ride_one(sd: int) -> void:
	Progress.path = TmpUser.file("sim_wanted_heat_%d.cfg" % sd)   # a fresh ledger (an empty wallet: a catch is a bust)
	Progress.reset_for_test()
	fr = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate()
	fr.set("crowd_enabled", true)
	root.add_child(fr)
	await _frames(30)
	bike = fr.get("bike")
	wanted = fr.get("wanted")
	var d: Vector3 = BE6Site.door()
	var c: DriftCourse = _course(FROM, Vector2(d.x, d.z))
	if runs.is_empty():
		print("  the corridor: %.0f m (ridden to %.0f m, then from the gate again)" % [c.length, c.length - END_SHORT])
	_t = 0.0
	_wander_ph = rng.randf_range(0.0, TAU)
	_steer_hist.clear()
	_care = rng.randf_range(CARE.x, CARE.y)
	await _place(c, 0.0)
	var n_ped: Array = [0]
	var sp: Variant = fr.get("pedestrians")
	if sp is Object and (sp as Object).has_signal("pedestrian_hit"):
		(sp as Object).connect("pedestrian_hit", func(_p: Node, kind: String) -> void:
			if kind == "bike":
				n_ped[0] += 1)
	var dat: Array = [0, 0.0]
	var zr: ZoneRules = ZoneRules.of(fr)
	if zr:
		zr.dat_xe.connect(func(_z: String, h: float) -> void:
			dat[0] += 1
			dat[1] += h)
	var crashes: Array = [0]
	bike.crash_occurred.connect(func() -> void:
		crashes[0] += 1
		if trace:
			var hit: String = ""
			for i: int in bike.get_slide_collision_count():
				var col: Object = bike.get_slide_collision(i).get_collider()
				hit += " " + (str((col as Node).get_path()) if col is Node else str(col))
			print("    crash at t %.1f s %.0f (%.1f, %.1f) v %.1f:%s" % [_t, _s, bike.global_position.x, bike.global_position.z,
				bike.current_speed_ms, hit]))
	var caught: Array = [""]
	wanted.pulled_over.connect(func(_i: int) -> void:
		if caught[0] == "":
			caught[0] = "pulled over at %d stars" % wanted.stars)
	wanted.busted.connect(func(who: String) -> void:
		if caught[0] == "":
			caught[0] = "busted (%s) at %d stars" % [who, wanted.stars])
	var top: int = 0
	var star_s: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var end_s: float = c.length - END_SHORT
	var dist: float = 0.0
	var laps: int = 0
	var skips: int = 0
	var prog_s: float = 0.0
	var prog_t: float = 0.0
	while _t < RIDE_S and caught[0] == "":
		await _frames(1)
		_t += DT
		if not bool(fr.get("mounted")):
			await _place(c, _s)   # thrown off: on again where he fell (the stars stay)
			continue
		var s0: float = _s
		_bot(DT, c)
		dist += maxf(0.0, _s - s0)
		top = maxi(top, wanted.stars)
		star_s[clampi(wanted.stars, 0, 5)] += DT
		if trace and int(_t / DT) % 300 == 0:
			print("    t %.0f s %.0f / %.0f (%.1f, %.1f) v %.1f stars %d mounted %s" % [_t, _s, end_s, bike.global_position.x,
				bike.global_position.z, bike.current_speed_ms, wanted.stars, str(fr.get("mounted"))])
		if _s > prog_s + STUCK_M or _s < prog_s - 50.0:
			prog_s = _s
			prog_t = _t
		elif _t - prog_t > STUCK_S:
			skips += 1
			await _place(c, minf(_s + SKIP_M, end_s))   # stuck behind a waiting car: round it
			prog_s = _s
			prog_t = _t
			continue
		if _s >= end_s:
			laps += 1
			await _place(c, 0.0)   # the end of the corridor: back to the gate (the ride goes on for RIDE_S)
			prog_s = 0.0
			prog_t = _t
	_release()
	var r: Dictionary = {"seed": sd, "hits": wanted.bike_hits, "knocked": int(n_ped[0]), "top": top, "crashes": int(crashes[0]),
		"dat_xe": int(dat[0]), "caught": String(caught[0]), "km": dist / 1000.0, "skips": skips}
	runs.append(r)
	print("  seed %d (push %.2f, %.1f km in %.0f s, %d laps, %d skips): %d people knocked down, %d counted bike hits, %d crashes, %d \"Dắt xe\" (%.1f heat), most stars %d, time at 0/1/2/3 stars %.0f/%.0f/%.0f/%.0f s%s" % [
		sd, _care, dist / 1000.0, _t, laps, skips, int(r["knocked"]), int(r["hits"]), int(r["crashes"]), int(dat[0]), float(dat[1]), top,
		star_s[0], star_s[1], star_s[2], star_s[3], (", " + String(caught[0])) if String(caught[0]) != "" else ""])
	paused = false   # a bust pauses the tree for its stamp
	fr.queue_free()
	fr = null
	await _frames(5)


func _place(c: DriftCourse, s: float) -> void:
	var p: Vector2 = c.world(s, 0.0)
	var yaw: float = c.yaw_at(s + 2.0)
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
		pl.call("teleport", origin + Vector3(0.0, SideRace.BIKE_FLOOR_OFFSET, 0.0), yaw)
		fr.call("mount_bike")
	bike.global_transform = Transform3D(Basis(Vector3.UP, yaw), origin)
	bike.set("velocity", Vector3.ZERO)
	bike.current_speed_ms = 0.0
	_s = s
	await _frames(2)


func _release() -> void:
	for a: String in ["gas", "brake", "steer_left", "steer_right", "drift", "nitro"]:
		Input.action_release(a)


## The Q6 sloppy rider (tests/sim_side_delivery.gd): a lagged steer, a wander across the lane, now and then a wrong
## steer, a top speed and a braking nerve drawn per seed; slows for the bends.
func _bot(dt: float, c: DriftCourse) -> void:
	var bp := Vector2(bike.global_position.x, bike.global_position.z)
	_s = c.project_near(bp, _s).x
	var s: float = _s
	var v: float = bike.current_speed_ms
	var wander: float = sin(_t * 0.5 + _wander_ph) * 0.6 + sin(_t * 1.3 + _wander_ph * 2.0) * 0.3
	var look: float = clampf(v * 0.45, 4.0, 12.0)
	var hw: float = c.half_width_at(s + look)
	var tgt: Vector2 = c.world(s + look, clampf(1.5 + wander, -hw + 0.8, hw - 0.8))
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
	var vt: float = lerpf(TOP_V.x, TOP_V.y, inverse_lerp(CARE.x, CARE.y, _care))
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


func _summary() -> void:
	var clean: Array[int] = []
	var hit: Array[int] = []
	var knocked: Array[int] = []
	for r: Dictionary in runs:
		knocked.append(int(r["knocked"]))
		if int(r["hits"]) > 0:
			hit.append(int(r["top"]))
		else:
			clean.append(int(r["top"]))
	var bar: bool = true
	for x: int in clean:
		bar = bar and x < 3
	print("SUMMARY heat %s perks %s: %d runs without a counted hit, most stars %s; %d runs with hits, most stars %s; knocked down per run %s; bar (under 3 stars without hits) %s" % [
		diff, "on" if Perks.enabled else "off", clean.size(), str(clean), hit.size(), str(hit), str(knocked), "kept" if bar else "BROKEN"])
