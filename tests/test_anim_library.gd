# File: res://tests/test_anim_library.gd
# Wave 8 stream fight (plan 2026-11-17-w8-fight.md task 2, spec 16.5): the baked library of gameplay clips.
#   A. the bake gives every clip of AnimLibrary.CLIPS on a man's and on a woman's body; the men share one bake, the women
#      another; the first bake of both skeletons fits the 1.5 s budget;
#   B. CharacterBuilder.play plays "lib/<id>" for a swapped game clip, and CombatData.play_clip fits the baked clip by its
#      own from / hit (the jab's impact on the move's hit time, the same on the woman's body: a baked clip is not stretched);
#      the jab's left fist is out in front at the impact; the body is never left in its rest pose;
#   C. the cache round trip: a bake saves the file, a fresh start loads it (no bake) under the 0.1 s budget;
#   D. the fallback: a wrong clip name leaves that clip out (today's clip plays), a table where nothing resolves gives no
#      library at all, and nothing crashes;
#   E. the gun layer: the aim stance raises both hands in front of the chest, a higher pitch lifts them, a lower one drops
#      them; a shot plays the recoil; a reload moves the hands off the aim pose.
# Run:  bash tools/gdtest.sh tests/test_anim_library.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")

var fails: Array[String] = []
var world: Node3D
var man: Node3D
var woman: Node3D
var frames: int = 0
var phase: int = 0
var t_phase: int = 0
var rest_dev: float = 0.0
var jab_reach: float = -1.0
var gun: AnimLibrary.GunLayer
var hand_y: Dictionary = {}
var shoot_dev: float = 0.0
var reload_dev: float = 0.0
var aim_ref: Array[Quaternion] = []


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("FAIL: ", msg)
	else:
		print("ok: ", msg)


func _body(opts: Dictionary) -> Node3D:
	var b: Node3D = CharacterBuilder.build(opts)
	world.add_child(b)
	return b


func _initialize() -> void:
	Engine.max_fps = 60
	print("--- TEST ANIM LIBRARY ---")
	AnimLibrary.reset()
	AnimLibrary.cache_path = ""
	_check(AnimLibrary.cache_file() == "", "headless: no cache file (memory only)")
	world = Node3D.new()
	root.add_child(world)
	# --- A: the bake on a man and a woman
	man = _body({"preset": "player", "seed": 2805, "rigged": true, "female": false})
	woman = _body({"preset": "student_f", "seed": 7, "rigged": true})
	woman.position = Vector3(3.0, 0.0, 0.0)
	var t0: int = Time.get_ticks_usec()
	var ok_m: bool = AnimLibrary.ensure(man)
	var ok_w: bool = AnimLibrary.ensure(woman)
	var first_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	print("first bake of both skeletons: %.0f ms (last bake %.0f ms)" % [first_ms, AnimLibrary.last_bake_ms])
	_check(ok_m and ok_w, "ensure() gives both bodies the library")
	_check(first_ms < 1500.0, "first bake of both skeletons under 1.5 s (%.0f ms)" % first_ms)
	_check(AnimLibrary.bakes == 2, "one bake per skeleton (bakes %d)" % AnimLibrary.bakes)
	for b: Node3D in [man, woman]:
		var ap: AnimationPlayer = AnimLibrary.player_of(b)
		var missing: Array[String] = []
		for id: String in AnimLibrary.CLIPS.keys():
			if not ap.has_animation("lib/" + id):
				missing.append(id)
		_check(missing.is_empty(), "%s: every clip baked (missing %s)" % ["man" if b == man else "woman", str(missing)])
	var guard: Node3D = _body({"preset": "guard", "seed": 9, "rigged": true})
	guard.position = Vector3(-3.0, 0.0, 0.0)
	var t1: int = Time.get_ticks_usec()
	_check(AnimLibrary.ensure(guard) and AnimLibrary.bakes == 2, "another man's body reuses the men's bake")
	_check(float(Time.get_ticks_usec() - t1) / 1000.0 < 20.0, "a shared library is added at once")
	_check(AnimLibrary.player_of(guard).get_animation_library("lib") == AnimLibrary.player_of(man).get_animation_library("lib"),
		"the library resource is shared, not copied")
	_check(not AnimLibrary.ensure(null), "ensure(null) is refused")
	var code: Node3D = _body({"preset": "student", "seed": 4, "rigged": false})
	_check(not AnimLibrary.ensure(code), "a code-built body gets no library (no crash)")
	# --- C: the cache round trip (a temp file)
	var path: String = TmpUser.file("anim_lib_test.res")
	AnimLibrary.cache_path = path
	AnimLibrary.reset()
	var m2: Node3D = _body({"preset": "student_m", "seed": 11, "rigged": true})
	AnimLibrary.ensure(m2)
	_check(FileAccess.file_exists(path), "a bake writes the cache file")
	AnimLibrary.reset()
	var m3: Node3D = _body({"preset": "student_m", "seed": 12, "rigged": true})
	var t2: int = Time.get_ticks_usec()
	var ok3: bool = AnimLibrary.ensure(m3)
	var load_ms: float = float(Time.get_ticks_usec() - t2) / 1000.0
	print("cache load: %.1f ms (ensure %.1f ms)" % [AnimLibrary.last_load_ms, load_ms])
	_check(ok3 and AnimLibrary.bakes == 0, "a fresh start loads the cache instead of baking")
	_check(load_ms < 100.0, "the cache load is under 0.1 s (%.1f ms)" % load_ms)
	_check(AnimLibrary.player_of(m3).has_animation("lib/jab"), "the loaded library plays")
	# a cache of another clip table is not used
	AnimLibrary.reset()
	AnimLibrary.clips_override = {"jab": {"src": "ual1", "a": "Punch_Jab", "from": 0.0, "hit": 0.2}}
	var m4: Node3D = _body({"preset": "student_m", "seed": 13, "rigged": true})
	AnimLibrary.ensure(m4)
	_check(AnimLibrary.bakes == 1, "a cache of another clip table is rebaked")
	# --- D: the fallback
	AnimLibrary.cache_path = ""
	AnimLibrary.reset()
	AnimLibrary.clips_override = {"jab": {"src": "ual1", "a": "Punch_Jab_Nope", "from": 0.0, "hit": 0.22},
		"cross": {"src": "ual1", "a": "Punch_Cross", "from": 0.1, "hit": 0.28}}
	var m5: Node3D = _body({"preset": "student_m", "seed": 14, "rigged": true})
	_check(AnimLibrary.ensure(m5), "a table with one wrong name still bakes the rest")
	var ap5: AnimationPlayer = AnimLibrary.player_of(m5)
	_check(not ap5.has_animation("lib/jab") and ap5.has_animation("lib/cross"), "the wrong clip is left out")
	CharacterBuilder.play(m5, "jab", 0.4)
	_check(ap5.current_animation == "Punch_Left", "the left-out clip plays today's clip (%s)" % ap5.current_animation)
	AnimLibrary.reset()
	AnimLibrary.clips_override = {"jab": {"src": "ual9", "a": "Nope", "from": 0.0, "hit": 0.2}}
	var m6: Node3D = _body({"preset": "student_m", "seed": 15, "rigged": true})
	_check(not AnimLibrary.ensure(m6), "nothing resolves: no library")
	CombatData.play_clip(m6, "jab", 0.34, 0.25, 0.57, 0.18)
	_check(AnimLibrary.player_of(m6).current_animation == "Punch_Left", "... and today's clip plays")
	AnimLibrary.clips_override = {}
	AnimLibrary.reset()
	TmpUser.cleanup()
	# --- B: playing (man and woman already hold the full library)
	for b2: Node3D in [man, woman]:
		CombatData.play_clip(b2, "jab", 0.34, 0.25, 0.57, 0.18)
		var ap2: AnimationPlayer = AnimLibrary.player_of(b2)
		_check(ap2.current_animation == "lib/jab", "play_clip plays the baked jab (%s)" % ap2.current_animation)
		_check(absf(ap2.speed_scale - 0.22 / 0.18) < 0.01, "the jab's impact lands on the hit time (speed %.3f)" % ap2.speed_scale)


func _process(_d: float) -> bool:
	frames += 1
	t_phase += 1
	var sk: Skeleton3D = man.get_meta("skeleton") as Skeleton3D
	match phase:
		0:
			if t_phase == 5:   # (after the bakes of _initialize: the first frames' deltas are long)
				CombatData.play_clip(man, "jab", 0.34, 0.25, 0.57, 0.18)
			var apj: AnimationPlayer = AnimLibrary.player_of(man)
			if t_phase > 5 and jab_reach < -0.5 and apj.current_animation == "lib/jab" and apj.current_animation_position >= 0.21:
				# the jab's impact (clip 0.22 s)
				var c: int = sk.find_bone("Chest")
				var wl: int = sk.find_bone("Wrist.L")
				jab_reach = sk.get_bone_global_pose(wl).origin.z - sk.get_bone_global_pose(c).origin.z
				var dev: float = 0.0
				for b: int in sk.get_bone_count():
					var d: float = (sk.get_bone_rest(b).basis.get_rotation_quaternion().inverse() * sk.get_bone_pose_rotation(b)).get_angle()
					dev = maxf(dev, d)
				rest_dev = dev
			if t_phase == 40:
				_check(jab_reach > 0.3, "the jab's left fist is out in front at the impact (%.2f m)" % jab_reach)
				_check(rest_dev > 0.2, "a baked clip is not the rest pose (%.2f rad)" % rest_dev)
				CombatData.play_clip(man, "getup", 0.9)
				var ap: AnimationPlayer = AnimLibrary.player_of(man)
				_check(ap.current_animation == "lib/lay_to_idle", "getting up plays LayToIdle (%s)" % ap.current_animation)
				CharacterBuilder.play(woman, "knockdown")
				_check(AnimLibrary.player_of(woman).current_animation == "lib/knockback", "the heavy fall plays Hit_Knockback")
				phase = 1
				t_phase = 0
		1:
			if t_phase == 70:
				CharacterBuilder.stop_clip(man)
				gun = AnimLibrary.gun_layer(man)
				_check(gun != null, "the gun layer is made on a body with the library")
				_check(AnimLibrary.gun_layer(man) == gun, "... once")
				if gun == null:
					return _finish()
				gun.drive(true, false, 0.0, -1.0)
				phase = 2
				t_phase = 0
		2:
			if t_phase == 40:
				hand_y["0"] = _hands(sk)
				aim_ref = _upper(sk)
				gun.drive(true, false, 0.5, -1.0)
			if t_phase == 80:
				hand_y["up"] = _hands(sk)
				gun.drive(true, false, -0.5, -1.0)
			if t_phase == 120:
				hand_y["down"] = _hands(sk)
				gun.drive(true, false, 0.0, -1.0)
			if t_phase == 160:
				gun.shot()
			if t_phase > 160 and t_phase < 175:
				shoot_dev = maxf(shoot_dev, _dev(aim_ref, _upper(sk)))
			if t_phase == 200:
				gun.drive(true, false, 0.0, 0.4)
			if t_phase == 240:
				reload_dev = _dev(aim_ref, _upper(sk))
				gun.drive(false, false, 0.0, -1.0)
			if t_phase == 300:
				var h0: Vector3 = hand_y["0"]
				_check(h0.z > 0.25 and absf(h0.y) < 0.25, "the aim stance holds both hands in front of the chest (fwd %.2f, up %.2f)" % [h0.z, h0.y])
				_check((hand_y["up"] as Vector3).y > h0.y + 0.1, "a higher pitch lifts the hands (%.2f > %.2f)" % [(hand_y["up"] as Vector3).y, h0.y])
				_check((hand_y["down"] as Vector3).y < h0.y - 0.1, "a lower pitch drops them (%.2f < %.2f)" % [(hand_y["down"] as Vector3).y, h0.y])
				_check(gun.shots == 1 and shoot_dev > 0.02, "a shot plays the recoil (%.3f rad)" % shoot_dev)
				_check(reload_dev > 0.15, "a reload moves the hands off the aim pose (%.2f rad)" % reload_dev)
				_check(not gun.active(), "the layer eases out when the gun is put away")
				return _finish()
	if frames > 2000:
		_check(false, "timed out in phase %d" % phase)
		return _finish()
	return false


## Midpoint of the wrists relative to the chest (skeleton space: +Z is the body's front).
func _hands(sk: Skeleton3D) -> Vector3:
	var c: Vector3 = sk.get_bone_global_pose(sk.find_bone("Chest")).origin
	var l: Vector3 = sk.get_bone_global_pose(sk.find_bone("Wrist.L")).origin
	var r: Vector3 = sk.get_bone_global_pose(sk.find_bone("Wrist.R")).origin
	return (l + r) * 0.5 - c


func _upper(sk: Skeleton3D) -> Array[Quaternion]:
	var out: Array[Quaternion] = []
	for n: String in ["UpperArm.L", "LowerArm.L", "Wrist.L", "UpperArm.R", "LowerArm.R", "Wrist.R", "Chest"]:
		out.append(sk.get_bone_pose_rotation(sk.find_bone(n)))
	return out


func _dev(a: Array[Quaternion], b: Array[Quaternion]) -> float:
	var m: float = 0.0
	for i: int in mini(a.size(), b.size()):
		m = maxf(m, (a[i].inverse() * b[i]).get_angle())
	return m


func _finish() -> bool:
	AnimLibrary.reset()
	AnimLibrary.cache_path = ""
	AnimLibrary.clips_override = {}
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS: anim library")
	else:
		print("FAILED: %d" % fails.size())
	quit(0 if fails.is_empty() else 1)
	return true
