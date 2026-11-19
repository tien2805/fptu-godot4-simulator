# File: res://tests/test_ride_feel.gd
# Headless test of RideFeel (Wave 8 stream ride, spec 16.2) on a small roam (tests/support/ride_roam.gd: a floor, the real
# PlayerBike on the owner profile with nitro, an FxPool), driven by the bike's own near_miss signal:
#   - attach: null without a bike, a node with one; RoamExtras.PATHS holds its path;
#   - speed lines: none at city speed, spawned in front of the camera above 75 % of the top speed and while the nitro
#     burns, none while parked;
#   - a near miss: the popup "SÁT NÚT!" then "SÁT NÚT x2", the chain counter shown (hidden again when the window ends),
#     a pulse on the nitro gauge, best_chain kept as a stat;
#   - chain 5: a 1 s boost through the slipstream path (the target speed rises to slipstream_max_ms) and 10 Cóc Vàng;
#     chain 10: 25 more; the cap: at most 100 in 10 minutes, the window frees up after it; the full window still pays 0
#     after the RideFeel is freed and a new one attached (a free-roam rebuild) and after a fresh Progress load (a reload);
#   - a HudSlots hold (a mission, a side activity) or a cinematic: no popup, no counter, no boost, no pay (best_chain still
#     counts); km_ridden counts the ground distance at 1 Hz and skips teleports;
#   - the road shake grows from 0.008 m to 0.02 m above 90 km/h (CameraRules.bike_road_shake).
# Progress points at a temp file (TmpUser); the wallet is put back at the end.
# Run:  bash tools/gdtest.sh tests/test_ride_feel.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const RoamScript: Script = preload("res://tests/support/ride_roam.gd")
const BIKE_SCENE: String = "res://scenes/PlayerBike.tscn"

var fails: Array[String] = []
var roam: Node3D
var bike: PlayerBike
var rf: RideFeel
var pool: FxPool
var wallet0: int = 0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("  x ", msg)
	else:
		print("  ok ", msg)


func _initialize() -> void:
	Engine.max_fps = 60
	print("--- TEST RIDE FEEL (W8 ride, spec 16.2) ---")
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await physics_frame


func _run() -> void:
	Progress.reset_for_test()
	Progress.path = TmpUser.file("profile_ride_feel.cfg")
	RideFeel.reset_pay_for_test()
	var sm: Node = root.get_node_or_null("StageManager")
	wallet0 = int(sm.get("wallet")) if sm else 0
	_check(RoamExtras.PATHS.has("res://scripts/roam/RideFeel.gd"), "RoamExtras lists RideFeel")
	var bare := Node3D.new()
	root.add_child(bare)
	_check(RideFeel.attach(bare) == null, "no bike: RideFeel stays out")
	bare.queue_free()

	roam = RoamScript.new()
	roam.name = "RideRoam"
	root.add_child(roam)
	var floor := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2000.0, 1.0, 2000.0)
	cs.shape = bs
	floor.add_child(cs)
	floor.position = Vector3(0.0, -0.5, 0.0)
	roam.add_child(floor)
	pool = FxPool.new()
	roam.add_child(pool)
	bike = (load(BIKE_SCENE) as PackedScene).instantiate() as PlayerBike
	bike.road_path = null
	bike.lane_clamp_enabled = false
	bike.apply_speed_profile(PlayerBike.OWNER_PROFILE)
	roam.add_child(bike)
	bike.set_nitro_enabled(true)
	bike.global_position = Vector3(0.0, 0.3, 0.0)
	bike.chase_cam.make_current()
	roam.set("bike", bike)
	roam.set("mounted", true)
	var n: Node = RideFeel.attach(roam)
	_check(n is RideFeel, "with a bike: a RideFeel node")
	rf = n as RideFeel
	roam.add_child(rf)
	await _frames(3)

	# --- speed lines
	bike.current_speed_ms = 12.0
	var l0: int = rf.lines_spawned
	rf.tick(0.25)
	_check(rf.lines_spawned == l0, "city speed: no speed lines")
	bike.current_speed_ms = bike.max_speed_ms * 0.9
	rf.tick(0.25)
	_check(rf.lines_spawned == l0 + 1 and pool.active_count("speed_lines") >= 1, "above 75 %% of the top speed: speed lines (%d)" % pool.active_count("speed_lines"))
	bike.cam_rig.behind = true
	rf.tick(0.25)
	bike.cam_rig.behind = false
	_check(rf.lines_spawned == l0 + 1, "looking behind ([C]): no speed lines")
	bike.current_speed_ms = 12.0
	bike.add_drift_charge(100.0)
	_check(bike.fire_nitro(), "nitro fires")
	rf.tick(0.25)
	_check(rf.lines_spawned == l0 + 2, "while the nitro burns: speed lines at any speed")
	bike._end_nitro()
	roam.set("mounted", false)
	bike.current_speed_ms = bike.max_speed_ms
	rf.tick(0.25)
	_check(rf.lines_spawned == l0 + 2, "not mounted: no speed lines")
	roam.set("mounted", true)

	# --- near misses
	bike.current_speed_ms = 20.0
	var pulses0: int = bike.nitro_gauge.pulses
	bike.near_miss.emit(1)
	_check(rf.last_popup == "SÁT NÚT!" and rf.counter_shown(), "chain 1: 'SÁT NÚT!' and the counter")
	_check(bike.nitro_gauge.pulses == pulses0 + 1, "the nitro gauge pulses")
	bike.near_miss.emit(2)
	_check(rf.last_popup == "SÁT NÚT x2" and rf.chain_label.text == "SÁT NÚT x2", "chain 2: 'SÁT NÚT x2'")
	_check(is_equal_approx(Progress.stat("best_chain"), 2.0), "best_chain = 2")
	for c: int in [3, 4]:
		bike.near_miss.emit(c)
	var w0: int = Progress.wallet()
	var b0: int = rf.boosts
	bike.near_miss.emit(5)
	_check(rf.boosts == b0 + 1 and bike.boost_left() > 0.9, "chain 5: a 1 s boost (%.2f s)" % bike.boost_left())
	_check(Progress.wallet() == w0 + 10 and rf.paid_total == 10, "chain 5 pays 10 Cóc Vàng (%d)" % (Progress.wallet() - w0))
	# the boost is the slipstream path: the speed may climb past the profile's top
	bike.current_speed_ms = bike.max_speed_ms
	Input.action_press("gas")
	await _frames(20)
	Input.action_release("gas")
	_check(bike.current_speed_ms > bike.max_speed_ms + 0.3, "the boost lifts the cap to the slipstream top (%.1f > %.1f m/s)" % [bike.current_speed_ms, bike.max_speed_ms])
	await _frames(60)
	_check(bike.boost_left() <= 0.0, "the boost ends after 1 s")
	for c: int in [6, 7, 8, 9]:
		bike.near_miss.emit(c)
	bike.near_miss.emit(10)
	_check(Progress.wallet() == w0 + 35 and rf.boosts == b0 + 2, "chain 10 pays 25 more and boosts again")
	_check(is_equal_approx(Progress.stat("best_chain"), 10.0), "best_chain = 10")
	# the cap: 100 in 10 minutes
	for i: int in 4:
		bike.near_miss.emit(5)
		bike.near_miss.emit(10)
	_check(rf.paid_total == 100 and Progress.wallet() == w0 + 100, "at most 100 Cóc Vàng in 10 minutes (%d)" % rf.paid_total)
	# a free-roam rebuild: the old node goes, a new one is attached; the window is still full
	rf.get_parent().remove_child(rf)
	rf.free()
	rf = RideFeel.attach(roam) as RideFeel
	roam.add_child(rf)
	bike.near_miss.emit(5)
	_check(rf.paid_total == 0 and Progress.wallet() == w0 + 100, "a new RideFeel (a rebuild) inside the window pays 0 (%d)" % rf.paid_total)
	# a reload: the static log is gone (a new run), Progress is read again from the file; still full
	RideFeel.pay_log.clear()
	Progress.reload_file()
	_check(int(Progress.stat(RideFeel.STAT_WIN_CV)) == 100, "the window's 100 Cóc Vàng are on disk (%d)" % int(Progress.stat(RideFeel.STAT_WIN_CV)))
	bike.near_miss.emit(10)
	_check(rf.paid_total == 0 and Progress.wallet() == w0 + 100 and RideFeel.room_left() == 0, "after a fresh Progress load inside the window: 0 again")
	RideFeel.test_skew_s = RideFeel.PAY_WINDOW_S + 1.0
	bike.near_miss.emit(5)
	_check(rf.paid_total == 10 and Progress.wallet() == w0 + 110 and int(Progress.stat(RideFeel.STAT_WIN_CV)) == 10, "after the window the chain pays again, a new window (%d)" % rf.paid_total)

	# --- quiet during a hold / a cinematic
	var holder := RefCounted.new()
	HudSlots.hold(holder)
	var p0: int = rf.popups
	var w1: int = Progress.wallet()
	var b1: int = rf.boosts
	rf.hide_counter()
	bike.near_miss.emit(5)
	_check(rf.popups == p0 and not rf.counter_shown() and Progress.wallet() == w1 and rf.boosts == b1, "a mission hold: no popup, counter, boost or pay")
	bike.near_miss.emit(12)
	_check(is_equal_approx(Progress.stat("best_chain"), 12.0), "... best_chain still counts (12)")
	HudSlots.drop(holder)
	roam.set("cine_player", Node.new())
	bike.near_miss.emit(2)
	_check(rf.popups == p0, "a cinematic: no popup")
	(roam.get("cine_player") as Node).free()
	roam.set("cine_player", null)
	bike.near_miss.emit(2)
	_check(rf.popups == p0 + 1, "back in free roam: popups again")
	rf._hide_tw.custom_step(PlayerBike.NEAR_MISS_CHAIN_WINDOW + 0.1)
	_check(not rf.counter_shown(), "the counter hides when the chain window ends")

	# --- km_ridden
	bike.current_speed_ms = 0.0
	rf._has_pos = false               # the 4 Hz timer counted the ride so far: start again at the bike's spot
	rf._km_t = 0.0
	var km0: float = Progress.stat("km_ridden")
	rf.tick(1.0)                      # starts the count at the bike's spot
	bike.global_position += Vector3(30.0, 0.0, 40.0)
	rf.tick(1.0)
	_check(absf(Progress.stat("km_ridden") - km0 - 0.05) < 0.001, "km_ridden counts 50 m (%.4f km)" % (Progress.stat("km_ridden") - km0))
	bike.global_position += Vector3(500.0, 0.0, 0.0)
	rf.tick(1.0)
	_check(absf(Progress.stat("km_ridden") - km0 - 0.05) < 0.001, "a teleport is not ridden")

	# --- the road shake
	_check(is_equal_approx(CameraRules.bike_road_shake(0.0, 1.0), CameraRules.BIKE_ROAD_SHAKE), "road shake at the top of a slow profile: 0.008 m")
	_check(is_equal_approx(CameraRules.bike_road_shake(25.0, 25.0 / 33.3), CameraRules.BIKE_ROAD_SHAKE * pow(25.0 / 33.3, 2.0)), "up to 90 km/h: unchanged")
	_check(is_equal_approx(CameraRules.bike_road_shake(33.3, 1.0), CameraRules.BIKE_ROAD_SHAKE_FAST), "at 120 km/h: 0.02 m")
	var mid: float = CameraRules.bike_road_shake(29.0, 29.0 / 33.3)
	_check(mid > CameraRules.BIKE_ROAD_SHAKE * pow(29.0 / 33.3, 2.0) and mid < CameraRules.BIKE_ROAD_SHAKE_FAST, "between: it grows (%.4f m)" % mid)
	_finish()


func _finish() -> void:
	RideFeel.reset_pay_for_test()
	Progress.flush()
	Progress.reset_for_test()
	Progress.path = Progress.PATH
	var sm: Node = root.get_node_or_null("StageManager")
	if sm:
		sm.set("wallet", wallet0)
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS: RideFeel speed lines, near-miss popup, chain counter, boost, pay cap, stats, road shake")
		quit(0)
	else:
		print("FAIL: %d checks" % fails.size())
		quit(1)
