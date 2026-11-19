# File: res://tests/test_bike_look.gd
# Headless test of the free look on the bike (Wave 8 stream ride, spec 16.3) on a flat floor with the real PlayerBike:
#   - no offset until the mouse moves: the arm's yaw is the sprung swing alone (the locked yaw of the framing tests);
#   - look(rel): the UserPrefs sensitivity (mouse right turns the view right, invert Y flips the pitch), yaw clamped to
#     +-150 degrees, pitch to -10 .. +25 degrees;
#   - a large offset looks at the bike, a small one still at the point ahead;
#   - 1.5 s without motion: the offset holds, then springs back to zero;
#   - the nitro recentres at once; snap() recentres;
#   - holding [C] (look_behind) looks behind: the camera in front of the bike, looking back at it; released: behind again;
#   - mouse motion reaches the rig only while the mouse is captured (PlayerBike._unhandled_input).
# Counts physics frames (Engine.max_fps = 60).
# Run:  bash tools/gdtest.sh tests/test_bike_look.gd
extends SceneTree

const BIKE_SCENE: String = "res://scenes/PlayerBike.tscn"

var fails: Array[String] = []
var bike: PlayerBike
var rig: BikeCamRig


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("  x ", msg)
	else:
		print("  ok ", msg)


func _initialize() -> void:
	Engine.max_fps = 60
	print("--- TEST BIKE LOOK (W8 ride, spec 16.3) ---")
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await physics_frame


## Degrees between the camera's view and the direction to `p`.
func _view_err(p: Vector3) -> float:
	var cam: Camera3D = bike.chase_cam
	return rad_to_deg((-cam.global_basis.z).angle_to(p - cam.global_position))


func _bike_centre() -> Vector3:
	return bike.global_position + Vector3.UP * (CameraRules.BIKE_GROUND + CameraRules.BIKE_LOOK_H)


func _run() -> void:
	UserPrefs.mouse_sens = 1.0
	UserPrefs.invert_y = false
	var world := Node3D.new()
	world.name = "LookWorld"
	root.add_child(world)
	var floor := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(800.0, 1.0, 800.0)
	cs.shape = bs
	floor.add_child(cs)
	floor.position = Vector3(0.0, -0.5, 0.0)
	world.add_child(floor)
	bike = (load(BIKE_SCENE) as PackedScene).instantiate() as PlayerBike
	bike.road_path = null
	bike.lane_clamp_enabled = false
	bike.apply_speed_profile(PlayerBike.OWNER_PROFILE)
	world.add_child(bike)
	bike.set_nitro_enabled(true)
	bike.global_position = Vector3(0.0, 0.3, 0.0)
	bike.chase_cam.make_current()
	rig = bike.cam_rig
	await _frames(20)
	_check(InputMap.has_action("look_behind"), "the bike's input map has look_behind ([C])")

	# --- locked until the mouse moves
	_check(rig.look_yaw == 0.0 and rig.looks == 0 and is_equal_approx(bike.spring_arm.rotation.y, rig.swing), "no offset before the mouse moves: the arm's yaw is the swing alone")
	var behind0: Vector3 = bike.chase_cam.global_position - bike.global_position
	_check(behind0.dot(-bike.global_basis.z) < 0.0, "the camera rides behind the bike")

	# --- a small offset still looks ahead, a large one at the bike
	rig.look(Vector2(-100.0, 0.0))
	_check(is_equal_approx(rig.look_yaw, 100.0 * ThirdPersonController.MOUSE_SENS), "100 px left: %.3f rad (MOUSE_SENS x mouse_sens)" % rig.look_yaw)
	await _frames(2)
	_check(absf(bike.spring_arm.rotation.y - rig.swing - rig.look_yaw) < 0.001, "the arm turns by the offset")
	var ahead: Vector3 = _bike_centre() + (-bike.global_basis.z) * CameraRules.BIKE_LOOK_AHEAD
	_check(_view_err(ahead) < 3.0, "a small offset still looks at the point ahead (%.1f deg off)" % _view_err(ahead))
	rig.look(Vector2(-5000.0, 0.0))
	_check(is_equal_approx(rig.look_yaw, deg_to_rad(CameraRules.BIKE_LOOK_YAW_MAX)), "the yaw stops at 150 degrees (%.1f)" % rad_to_deg(rig.look_yaw))
	await _frames(2)
	_check(_view_err(_bike_centre()) < 3.0, "a large offset looks at the bike (%.1f deg off)" % _view_err(_bike_centre()))
	UserPrefs.mouse_sens = 2.0
	rig.recentre()
	rig.look(Vector2(100.0, 0.0))
	_check(is_equal_approx(rig.look_yaw, -200.0 * ThirdPersonController.MOUSE_SENS), "mouse right turns the view right, at the UserPrefs sensitivity (x2)")
	UserPrefs.mouse_sens = 1.0
	rig.look(Vector2(0.0, 5000.0))
	_check(is_equal_approx(rig.look_pitch, deg_to_rad(CameraRules.BIKE_LOOK_PITCH_MAX)), "mouse down raises the camera up to +25 degrees")
	await _frames(2)
	var high: float = bike.chase_cam.global_position.y
	rig.look(Vector2(0.0, -10000.0))
	_check(is_equal_approx(rig.look_pitch, deg_to_rad(CameraRules.BIKE_LOOK_PITCH_MIN)), "mouse up lowers it down to -10 degrees")
	await _frames(2)
	_check(bike.chase_cam.global_position.y < high - 0.5, "... and the camera really moves (%.2f m lower)" % (high - bike.chase_cam.global_position.y))
	UserPrefs.invert_y = true
	rig.recentre()
	rig.look(Vector2(0.0, 50.0))
	_check(rig.look_pitch < 0.0, "invert Y flips the pitch")
	UserPrefs.invert_y = false

	# --- the spring back after 1.5 s idle
	rig.recentre()
	rig.look(Vector2(-400.0, 0.0))
	var y0: float = rig.look_yaw
	await _frames(80)
	_check(is_equal_approx(rig.look_yaw, y0), "1.3 s without motion: the offset holds")
	await _frames(100)
	_check(absf(rig.look_yaw) < 0.08, "then it springs back (%.3f rad left after 1.7 s of spring)" % rig.look_yaw)
	await _frames(60)
	_check(rig.look_yaw == 0.0 and rig.look_pitch == 0.0, "... to the locked yaw")

	# --- the nitro and snap() recentre at once
	rig.look(Vector2(-400.0, 80.0))
	bike.add_drift_charge(100.0)
	_check(bike.fire_nitro() and rig.look_yaw == 0.0 and rig.look_pitch == 0.0, "the nitro recentres the look at once")
	bike._end_nitro()
	rig.look(Vector2(-400.0, 0.0))
	rig.snap()
	_check(rig.look_yaw == 0.0, "snap() recentres")

	# --- [C] looks behind
	Input.action_press("look_behind")
	await _frames(3)
	var front: Vector3 = bike.chase_cam.global_position - bike.global_position
	_check(rig.behind and absf(wrapf(bike.spring_arm.rotation.y - rig.swing - PI, -PI, PI)) < 0.001, "[C] held: the arm turns 180 degrees")
	_check(front.dot(-bike.global_basis.z) > 1.0 and _view_err(_bike_centre()) < 3.0, "... the camera in front of the bike, looking back over it")
	Input.action_release("look_behind")
	await _frames(3)
	_check(not rig.behind and (bike.chase_cam.global_position - bike.global_position).dot(-bike.global_basis.z) < 0.0, "released: behind the bike again")
	bike.is_controls_locked = true
	Input.action_press("look_behind")
	await _frames(2)
	_check(not rig.behind, "locked (a cut, a cinematic): [C] does nothing")
	Input.action_release("look_behind")
	bike.is_controls_locked = false

	# --- mouse motion through the bike
	var looks0: int = rig.looks
	var mm := InputEventMouseMotion.new()
	mm.relative = Vector2(-50.0, 0.0)
	bike._unhandled_input(mm)
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_check(rig.looks == looks0 + 1, "captured mouse: the motion turns the look")
	else:
		_check(rig.looks == looks0, "mouse not captured: the motion is left alone")
	world.free()
	_finish()


func _finish() -> void:
	if fails.is_empty():
		print("SUCCESS: BIKE LOOK (locked until moved, sensitivity, limits, look at the bike, spring back, nitro, look behind)")
		quit(0)
	else:
		print("FAIL: %d checks" % fails.size())
		quit(1)
