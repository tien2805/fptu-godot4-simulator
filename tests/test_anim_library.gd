# File: res://tests/test_anim_library.gd
# Wave 8 stream fight (plan 2026-11-17-w8-fight.md task 2, spec 16.5): the baked library of gameplay clips.
#   A. the bake gives every clip of AnimLibrary.CLIPS on a man's and on a woman's body; the men share one bake, the women
#      another; the first bake of both skeletons fits the 1.5 s budget; the punches, the pistol clips and the reactions
#      hold the body's own finger pose (the fists of Punch_Right with its wrists, the grip of Idle_Gun_Pointing, the loose
#      hands of HitRecieve); the pistol clips keep the retargeted wrists (the gun's aim); the hook does half of Melee_Hook's
#      deep lunge (its hips stay well above the clip's own 0.4 m low point);
#   B. CharacterBuilder.play plays "lib/<id>" for a swapped game clip, and CombatData.play_clip fits the baked clip by its
#      own from / hit (the jab's impact on the move's hit time, the same on the woman's body: a baked clip is not stretched);
#      the jab's left fist is out in front at the impact; the body is never left in its rest pose;
#   C. the cache round trip: a bake saves the file, a fresh start loads it (no bake) under the 0.1 s budget;
#   D. the fallback: a wrong clip name leaves that clip out (today's clip plays), a table where nothing resolves gives no
#      library at all, and nothing crashes;
#   E. the gun layer: the aim stance raises both hands in front of the chest, a higher pitch lifts them, a lower one drops
#      them; a shot plays the recoil; a reload moves the hands off the aim pose;
#   F. (fix round S3) prewarm() bakes both skeletons and saves the cache once; a fighter spawned after it bakes nothing
#      and writes nothing (its ensure time printed: the first-fight hitch); a second prewarm does nothing; (review nit)
#      the skeleton signature is memoized per body model file and equals a fresh count;
#   G. (Wave 10 fight2, batch 3) Sword_Regular_A / _B / _C, Sword_Regular_Combo and Sword_Block are baked on both bodies;
#      the staff's three slashes and the katana's three slashes play them with their impact on the move's hit time, the
#      katana's guard plays Sword_Block; a body without the library plays today's chop;
#   H. (Wave 11 move, batch 4) ClimbUp_1m_RM and Slide_Start / Slide / Slide_Exit are baked on both bodies and play for the
#      player's "mantle" and "slide_start" / "slide_loop" / "slide_exit".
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
	for b3: Node3D in [man, woman]:
		var apg: AnimationPlayer = AnimLibrary.player_of(b3)
		var skg: Skeleton3D = b3.get_meta("skeleton") as Skeleton3D
		var fp: NodePath = NodePath(String(apg.get_node(apg.root_node).get_path_to(skg)) + ":Index2.R")
		var who: String = "man" if b3 == man else "woman"
		for pair: Array in [["lib/jab", "Punch_Right"], ["lib/hook", "Punch_Right"], ["lib/pistol_aim", "Idle_Gun_Pointing"], ["lib/hit_head", "HitRecieve"]]:
			var la: Animation = apg.get_animation(String(pair[0]))
			var pk: Animation = apg.get_animation(String(pair[1]))
			var li: int = la.find_track(fp, Animation.TYPE_ROTATION_3D)
			var pki: int = pk.find_track(fp, Animation.TYPE_ROTATION_3D)
			_check(li >= 0 and pki >= 0 and la.track_get_key_count(li) == 1
				and la.rotation_track_interpolate(li, 0.1).is_equal_approx(pk.rotation_track_interpolate(pki, pk.length * 0.5)),
				"%s: %s holds the finger pose of the body's own %s" % [who, pair[0], pair[1]])
		var wp: NodePath = NodePath(String(fp).replace(":Index2.R", ":Wrist.L"))
		var ja: Animation = apg.get_animation("lib/jab")
		var jw: int = ja.find_track(wp, Animation.TYPE_ROTATION_3D)
		_check(jw >= 0 and ja.track_get_key_count(jw) == 1, "%s: the jab holds a straight wrist (the pack's)" % who)
		var hk: Animation = apg.get_animation("lib/hook")
		var hp: NodePath = NodePath(String(fp).replace(":Index2.R", ":Body"))
		var hki: int = hk.find_track(hp, Animation.TYPE_POSITION_3D)
		var cr: Animation = apg.get_animation("lib/cross")
		var cri: int = cr.find_track(hp, Animation.TYPE_POSITION_3D)
		var low: float = INF
		if hki >= 0:
			for k: int in hk.track_get_key_count(hki):
				low = minf(low, (hk.track_get_key_value(hki, k) as Vector3).y)
		var stand: float = cr.position_track_interpolate(cri, 0.0).y if cri >= 0 else 0.0
		print("%s: the hook's lowest hips %.2f, the cross's stance %.2f" % [who, low, stand])
		_check(hki >= 0 and cri >= 0 and low > stand * 0.6, "%s: the hook does half the lunge (hips %.2f of %.2f)" % [who, low, stand])
		var pa: Animation = apg.get_animation("lib/pistol_aim")
		var pw: int = pa.find_track(wp, Animation.TYPE_ROTATION_3D)
		_check(pw >= 0 and pa.track_get_key_count(pw) > 1, "%s: the pistol stance keeps the retargeted wrists" % who)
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
	# --- F: prewarm at load time (fix round S3)
	AnimLibrary.reset()
	DirAccess.remove_absolute(path)
	var nb: int = AnimLibrary.prewarm(world)
	_check(nb == 2 and AnimLibrary.saves == 1 and FileAccess.file_exists(path),
		"prewarm bakes both skeletons and saves once (%d baked, %d saves, %.0f ms)" % [nb, AnimLibrary.saves, AnimLibrary.prewarm_ms])
	var w2: Node3D = _body({"preset": "student_f", "seed": 21, "rigged": true})
	var m7: Node3D = _body({"preset": "guard", "seed": 22, "rigged": true})
	var t4: int = Time.get_ticks_usec()
	var okw: bool = AnimLibrary.ensure(w2) and AnimLibrary.ensure(m7)
	var spawn_ms: float = float(Time.get_ticks_usec() - t4) / 1000.0
	print("prewarm %.0f ms; two fighters' ensure after it %.2f ms (the first-fight hitch)" % [AnimLibrary.prewarm_ms, spawn_ms])
	_check(okw and AnimLibrary.bakes == 2 and AnimLibrary.saves == 1 and spawn_ms < 10.0,
		"after prewarm spawned fighters bake nothing and save nothing (%.2f ms, %d bakes, %d saves)" % [spawn_ms, AnimLibrary.bakes, AnimLibrary.saves])
	_check(AnimLibrary.prewarm(world) == 0 and AnimLibrary.saves == 1, "a second prewarm does nothing")
	var skw: Skeleton3D = w2.get_meta("skeleton") as Skeleton3D
	var srcw: String = String(skw.get_meta("body_src", ""))
	AnimLibrary.signature(skw, "P")
	var t5: int = Time.get_ticks_usec()
	var memo_sig: String = AnimLibrary.signature(skw, "P")
	var memo_us: int = Time.get_ticks_usec() - t5
	skw.remove_meta("body_src")
	var t6: int = Time.get_ticks_usec()
	var fresh_sig: String = AnimLibrary.signature(skw, "P")
	var fresh_us: int = Time.get_ticks_usec() - t6
	skw.set_meta("body_src", srcw)
	print("signature: memo %d us, fresh %d us" % [memo_us, fresh_us])
	_check(srcw != "" and AnimLibrary._sig_memo.has(srcw + "|P") and memo_sig == fresh_sig,
		"the skeleton signature is memoized per body model file (%s) and equals a fresh count" % srcw.get_file())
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
	CombatData.play_clip(m6, "blade_a", 0.36, 0.2, 0.5, 0.18)
	_check(AnimLibrary.player_of(m6).current_animation == "Sword_Slash", "a blade swing without the library plays today's chop (%s)"
		% AnimLibrary.player_of(m6).current_animation)
	AnimLibrary.clips_override = {}
	AnimLibrary.reset()
	TmpUser.cleanup()
	# --- B: playing (man and woman already hold the full library)
	for b2: Node3D in [man, woman]:
		CombatData.play_clip(b2, "jab", 0.34, 0.25, 0.57, 0.18)
		var ap2: AnimationPlayer = AnimLibrary.player_of(b2)
		_check(ap2.current_animation == "lib/jab", "play_clip plays the baked jab (%s)" % ap2.current_animation)
		_check(absf(ap2.speed_scale - 0.22 / 0.18) < 0.01, "the jab's impact lands on the hit time (speed %.3f)" % ap2.speed_scale)
	# batch 3 (Wave 10 fight2): the blade clips of the staff and the katana
	var batch3: Dictionary = {"sword_a": "Sword_Regular_A", "sword_b": "Sword_Regular_B", "sword_c": "Sword_Regular_C",
		"sword_combo": "Sword_Regular_Combo", "sword_block": "Sword_Block"}
	for id3: String in batch3.keys():
		_check(AnimLibrary.CLIPS.has(id3) and String(AnimLibrary.CLIPS[id3]["a"]) == String(batch3[id3])
			and AnimLibrary.player_of(man).has_animation("lib/" + id3) and AnimLibrary.player_of(woman).has_animation("lib/" + id3),
			"batch 3: %s (%s) is baked on both bodies" % [id3, batch3[id3]])
	for row: Array in [["slash1", SwordData.STAFF_LIGHT[0]["clip"], "lib/sword_a"], ["slash2", SwordData.STAFF_LIGHT[1]["clip"], "lib/sword_b"],
			["slash3", SwordData.STAFF_LIGHT[2]["clip"], "lib/sword_combo"], ["katana slash_r", SwordData.STEPS["slash_r"]["clip"], "lib/sword_a"],
			["katana slash_l", SwordData.STEPS["slash_l"]["clip"], "lib/sword_b"], ["katana slash_down", SwordData.STEPS["slash_down"]["clip"], "lib/sword_c"]]:
		CombatData.play_clip(woman, String(row[1]), 0.5, 0.2, 0.5, 0.2)
		var apb: AnimationPlayer = AnimLibrary.player_of(woman)
		var eb: Dictionary = AnimLibrary.entry_of(String(row[2]))
		_check(apb.current_animation == String(row[2]) and absf(apb.speed_scale - (float(eb["hit"]) - float(eb["from"])) / 0.2) < 0.01,
			"the %s plays %s with its impact on the hit time (%s, speed %.2f)" % [row[0], row[2], apb.current_animation, apb.speed_scale])
	CombatData.play_clip(man, "blade_block", 0.6)
	_check(AnimLibrary.player_of(man).current_animation == "lib/sword_block", "the katana's guard plays Sword_Block")
	# batch 4 (Wave 11 move): the climb and the slide of the player on foot
	var batch4: Dictionary = {"climb_up": "ClimbUp_1m_RM", "slide_start": "Slide_Start", "slide_loop": "Slide", "slide_exit": "Slide_Exit"}
	for id4: String in batch4.keys():
		_check(AnimLibrary.CLIPS.has(id4) and String(AnimLibrary.CLIPS[id4]["a"]) == String(batch4[id4])
			and AnimLibrary.player_of(man).has_animation("lib/" + id4) and AnimLibrary.player_of(woman).has_animation("lib/" + id4),
			"batch 4: %s (%s) is baked on both bodies" % [id4, batch4[id4]])
	for row4: Array in [["mantle", "lib/climb_up"], ["slide_start", "lib/slide_start"], ["slide_loop", "lib/slide_loop"], ["slide_exit", "lib/slide_exit"]]:
		for b4: Node3D in [man, woman]:
			CharacterBuilder.play(b4, String(row4[0]))
			_check(AnimLibrary.player_of(b4).current_animation == String(row4[1]), "%s plays %s (%s)" % [row4[0], row4[1],
				AnimLibrary.player_of(b4).current_animation])
	_check(AnimLibrary.player_of(man).get_animation("lib/slide_loop").loop_mode != Animation.LOOP_NONE, "the slide's middle loops")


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
