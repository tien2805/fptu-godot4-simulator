# File: res://scripts/anim/AnimLibrary.gd
# Wave 8 stream fight (spec 2026-11-17-waves-8-9-master-design.md 16.5): gameplay bodies play clips of the Quaternius
# Universal Animation Library (assets/models/quaternius/anim_library/, CC0), the same clips the cinematics retarget live.
# Bake, do not sample live: once per body skeleton the clips of CLIPS are retargeted with CineRetarget (30 samples a
# second, the hips' horizontal travel stripped: gameplay moves the body) into ordinary Animation resources of one shared
# AnimationLibrary, which ensure(body) adds to the body's AnimationPlayer as library "lib" ("lib/jab", "lib/hit_head" ...).
# Every men's body of CharacterBuilder shares one skeleton and every women's body another, so two bakes cover the cast.
# The RigAnimator then plays a game clip through SWAP (CharacterBuilder.RigAnimator.play asks lib_anim()): "jab" plays
# "lib/jab" where the library has it, else its CharacterBuilder.PACK_CLIP fallback (today's clip); a missing source
# file, a wrong clip name or a failed bake only leaves today's clip: never a crash, never a T-pose.
# CombatData.play_clip fits a baked clip with its own from / hit (CLIPS), so the hit times in CombatData do not move.
# Cache: the baked libraries are saved to CACHE_PATH (user://cache/anim_lib_v1.res) only where SaveFile.user_files_ok()
# (the game itself, a sandboxed windowed script); headless runs and hand-started scripts keep them in memory. Tests point
# cache_path at a temp file. A cache whose version or clip table differs is rebaked. Budget: under 1.5 s for the first
# bake, under 0.1 s from the cache (last_bake_ms / last_load_ms). The file keeps the spec's name "anim_lib_v1.res" while
# VERSION is 2: the key inside it (clips_key(): VERSION and the clip table) decides whether a cache is used, never the
# file name, so a VERSION bump needs no rename (fix round, review nit).
# Load time (fix round, review S3): prewarm(parent) bakes (or loads) the men's and the women's skeleton while a stage
# loads (ThirdPersonController._build calls it before the player's own ensure) and saves the cache once, so a fighter
# spawned at a wave start neither bakes (about 40 ms) nor writes the file. ensure() stays the lazy fallback; after a
# prewarm it never saves (the next prewarm, at a load, writes what it baked).
# Hands (task 9 shots): the retargeter matches the fingers and the wrists by direction only, so a baked punch left the
# hand open and limp and a hit reaction left claws. An entry with "grip" holds every finger at the body's own pack clip
# pose instead (the fists of Punch_Right for the three lights, with its straight wrists too ("grip_wrist"), the grip of
# Idle_Gun_Pointing for the pistol clips, the loose hands of HitRecieve / Death for the reactions), sampled at
# "grip_at" (share of its length).
# The hook (task 9 shots): Melee_Hook is a deep lunge (the hips drop to 0.4 m), so at its impact the head was at the
# target's belt and the fist out of sight. "calm": [other id, weight] blends every bone but the arms and hands (the
# shoulders down) toward another baked clip with the impacts aligned: the hook keeps its swing and does half the lunge
# on the cross's stance.
# GunLayer (batch 1): the upper-body pistol stance on the player's body, after the RigAnimator (process_priority 11):
# the aim pose blended by pitch (Aim_Down / Aim_Neutral / Aim_Up), the ready stance while standing (Pistol_Idle), the
# recoil of Pistol_Shoot added per shot, Pistol_Reload fitted to the reload time. WeaponDirector drives it.
# No autoload is referenced here (a class_name script compiled before the autoloads in a --script test).
class_name AnimLibrary
extends RefCounted

const VERSION: int = 2
const CACHE_PATH: String = "user://cache/anim_lib_v1.res"
const LIB: String = "lib"
const FPS: float = 30.0
## our clip id -> {"src": CineRetarget source, "a": the library clip, "from" / "hit": clip seconds of the start and of the
## impact (CombatData.play_clip fits "hit" to the move's hit time), "y": keep the hips' vertical travel (falls, crouches),
## "loop", "fit": the default play time in seconds (the getting up: the gameplay's 0.9 s), "grip" / "grip_at" /
## "grip_wrist": the pack clip whose finger (and wrist) pose the clip holds, "calm": [id, weight] (see the header)}.
const CLIPS: Dictionary = {
	# batch 2, melee: the three lights, the reactions, the fall and getting up
	"jab": {"src": "ual1", "a": "Punch_Jab", "from": 0.0, "hit": 0.22, "grip": "Punch_Right", "grip_wrist": true},
	"cross": {"src": "ual1", "a": "Punch_Cross", "from": 0.1, "hit": 0.28, "grip": "Punch_Right", "grip_wrist": true},
	"hook": {"src": "ual2", "a": "Melee_Hook", "from": 0.0, "hit": 0.26, "y": true, "grip": "Punch_Right", "grip_wrist": true,
		"calm": ["cross", 0.5]},
	"hit_head": {"src": "ual1", "a": "Hit_Head", "from": 0.0, "hit": 0.06, "grip": "HitRecieve"},
	"hit_chest": {"src": "ual1", "a": "Hit_Chest", "from": 0.0, "hit": 0.06, "grip": "HitRecieve"},
	"knockback": {"src": "ual2", "a": "Hit_Knockback", "from": 0.08, "y": true, "grip": "Death"},
	"lay_to_idle": {"src": "ual2", "a": "LayToIdle", "from": 0.0, "y": true, "fit": 0.9, "grip": "Death"},
	# batch 1, guns (upper body, GunLayer)
	"pistol_idle": {"src": "ual1", "a": "Pistol_Idle", "loop": true, "grip": "Idle_Gun_Pointing"},
	"pistol_aim": {"src": "ual1", "a": "Pistol_Aim_Neutral", "grip": "Idle_Gun_Pointing"},
	"pistol_aim_up": {"src": "ual1", "a": "Pistol_Aim_Up", "grip": "Idle_Gun_Pointing"},
	"pistol_aim_down": {"src": "ual1", "a": "Pistol_Aim_Down", "grip": "Idle_Gun_Pointing"},
	"pistol_shoot": {"src": "ual1", "a": "Pistol_Shoot", "grip": "Idle_Gun_Pointing"},
	"pistol_reload": {"src": "ual1", "a": "Pistol_Reload", "grip": "Idle_Gun_Pointing"},
	# batch 3 (Wave 10 fight2), blades: the staff's and the katana's swings and the katana's guard (UAL2). Impacts probed
	# on the source's right hand (its speed peak). The swings step into a low stance (the hips drop 0.3 m, like the hook),
	# so they keep the hips' height and do half of it on the cross's stance. The combo's last swing (from its wind-up at
	# 1.2 s) is the staff's third. The hands hold the pack sword grip.
	"sword_a": {"src": "ual2", "a": "Sword_Regular_A", "from": 0.0, "hit": 0.23, "y": true, "grip": "Sword_Slash",
		"calm": ["cross", 0.5]},
	"sword_b": {"src": "ual2", "a": "Sword_Regular_B", "from": 0.0, "hit": 0.27, "y": true, "grip": "Sword_Slash",
		"calm": ["cross", 0.5]},
	"sword_c": {"src": "ual2", "a": "Sword_Regular_C", "from": 0.3, "hit": 0.65, "y": true, "grip": "Sword_Slash",
		"calm": ["cross", 0.5]},
	"sword_combo": {"src": "ual2", "a": "Sword_Regular_Combo", "from": 1.2, "hit": 1.55, "y": true, "grip": "Sword_Slash",
		"calm": ["cross", 0.5]},
	"sword_block": {"src": "ual2", "a": "Sword_Block", "from": 0.0, "hit": 0.1, "y": true, "grip": "Sword_Slash"},
	# batch 4 (Wave 11 move, spec 16.8), the player on foot in free roam: the climb onto a ledge and the slide (in, held,
	# out). ThirdPersonController moves the body, so the climb's own 1 m rise is stripped; the slide keeps its low hips.
	"climb_up": {"src": "ual2", "a": "ClimbUp_1m_RM", "from": 0.0, "fit": 0.45},
	"slide_start": {"src": "ual2", "a": "Slide_Start", "from": 0.0, "y": true, "fit": 0.25},
	"slide_loop": {"src": "ual2", "a": "Slide", "loop": true, "y": true},
	"slide_exit": {"src": "ual2", "a": "Slide_Exit", "from": 0.0, "y": true, "fit": 0.3},
}
## game clip (CharacterBuilder.play / CombatData.play_clip name) -> CLIPS id played instead where the body has it.
## "jab" / "cross" / "hook" are the player's three lights (CombatData.LIGHT; their PACK_CLIP fallbacks are today's left
## punch, right punch and sword slash); "flinch" / "hit_b" the light reactions (head / body), "knockdown" the heavy fall,
## "getup" getting up from it. Enemy attacks keep their own clips (their wind-up tells are tuned on them).
## Batch 3: "blade_a" / "blade_b" / "blade_c" / "blade_combo" the blade swings (SwordData), "blade_block" the katana's guard.
## Batch 4: "mantle" and "slide_start" / "slide_loop" / "slide_exit" are the player's own moves (ThirdPersonController).
const SWAP: Dictionary = {"jab": "jab", "cross": "cross", "hook": "hook", "flinch": "hit_head", "hit_b": "hit_chest",
	"knockdown": "knockback", "getup": "lay_to_idle",
	"blade_a": "sword_a", "blade_b": "sword_b", "blade_c": "sword_c", "blade_combo": "sword_combo", "blade_block": "sword_block",
	"mantle": "climb_up", "slide_start": "slide_start", "slide_loop": "slide_loop", "slide_exit": "slide_exit"}
## Game clips with no CharacterBuilder.PACK_CLIP entry of their own: where the body has no library clip for one,
## CombatData.play_clip plays this one instead (today's clip; "" = none, the code pose alone).
const FALLBACK: Dictionary = {"blade_a": "chop", "blade_b": "chop", "blade_c": "chop", "blade_combo": "chop", "blade_block": ""}
## Not on the player's own body (CharacterBuilder.RigAnimator.play): the player falls and gets up with the pack Death as
## before. Hit_Knockback drops the chest too fast for the foot camera's framing guard, which reads the bones a frame late.
const NOT_ON_PLAYER: Array[String] = ["knockdown", "getup"]

## Test seams: a replacement clip table ({} = CLIPS), the cache file ("" = the default rule above), off = no library.
static var clips_override: Dictionary = {}
static var cache_path: String = ""
static var enabled: bool = true
## Measurements of the last bake / cache load (ms) and counters (tests).
static var last_bake_ms: float = 0.0
static var last_load_ms: float = 0.0
static var bakes: int = 0
## Cache files written (tests: a fighter spawned after prewarm() writes none).
static var saves: int = 0
static var prewarmed: bool = false
static var prewarm_ms: float = 0.0
static var _dirty: bool = false               # baked after a prewarm, not saved yet
static var _libs: Dictionary = {}            # skeleton signature -> AnimationLibrary
static var _sig_memo: Dictionary = {}        # fix round (review nit): "<body model file>|<track prefix>" -> signature
static var _cache_tried: bool = false


static func clips() -> Dictionary:
	return clips_override if not clips_override.is_empty() else CLIPS


## The cache file in use: "" = none (memory only).
static func cache_file() -> String:
	if cache_path != "":
		return cache_path
	return CACHE_PATH if SaveFile.user_files_ok() else ""


## The table key a cache must match: the version and the clip table.
static func clips_key() -> String:
	return "%d:%s" % [VERSION, str(clips()).md5_text()]


## Forget every baked library and the cache state (tests). Bodies that already hold a library keep it.
static func reset() -> void:
	_libs.clear()
	_sig_memo.clear()
	_cache_tried = false
	bakes = 0
	saves = 0
	prewarmed = false
	_dirty = false


## The body's AnimationPlayer (its RigAnimator's), or null (a code-built body, no animator).
static func player_of(body: Node3D) -> AnimationPlayer:
	if body == null or not is_instance_valid(body) or not bool(body.get_meta("rigged", false)):
		return null
	var an: Node = CharacterBuilder.get_animator(body)
	if an == null:
		return null
	return an.get("player") as AnimationPlayer


## Give a rigged body the baked library (baked or loaded on the first body of its skeleton). Returns true when the body's
## player holds library "lib" afterwards. Anything missing returns false and leaves the body as it was.
static func ensure(body: Node3D) -> bool:
	if not enabled:
		return false
	var ap: AnimationPlayer = player_of(body)
	var sk: Skeleton3D = body.get_meta("skeleton", null) as Skeleton3D if ap else null
	if ap == null or sk == null:
		return false
	if ap.has_animation_library(LIB):
		return true
	var root: Node = ap.get_node_or_null(ap.root_node)
	if root == null:
		return false
	var prefix: String = String(root.get_path_to(sk))
	var sig: String = signature(sk, prefix)
	var lib: AnimationLibrary = _libs.get(sig)
	if lib == null:
		_load_cache()
		lib = _libs.get(sig)
	if lib == null:
		PerfOverlay.mark("anim library bake")
		var t0: int = Time.get_ticks_usec()
		lib = bake(sk, ap, prefix)
		last_bake_ms = float(Time.get_ticks_usec() - t0) / 1000.0
		if lib == null:
			return false
		bakes += 1
		_libs[sig] = lib
		if prewarmed:
			_dirty = true                     # fix round S3: no synchronous save mid-fight; the next prewarm writes it
		else:
			_save_cache()
	ap.add_animation_library(LIB, lib)
	return true


## Fix round (review S3): during a load, give the library to one throwaway man's body and one woman's body (built under
## parent, then freed): both skeletons are baked or loaded now, and the cache is saved once. Later calls only write a
## bake that happened since (_dirty). Returns the number of skeletons baked by this call.
static func prewarm(parent: Node = null) -> int:
	if not enabled:
		return 0
	if prewarmed:
		if _dirty:
			_dirty = false
			_save_cache()
		return 0
	var t0: int = Time.get_ticks_usec()
	var n0: int = bakes
	prewarmed = true                          # (ensure below then defers its save to the end of this call)
	for female: bool in [false, true]:
		var body: Node3D = CharacterBuilder.build({"preset": "student", "rigged": true, "female": female, "seed": 1,
			"name": "AnimPrewarm"})
		if body == null:
			continue
		if parent != null and is_instance_valid(parent):
			parent.add_child(body)
		ensure(body)
		if body.get_parent():
			body.get_parent().remove_child(body)
		body.free()
	if bakes > n0 or _dirty:
		_dirty = false
		_save_cache()
	prewarm_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	return bakes - n0


## The skeleton's key: bone names, parents and rest transforms (rounded to 1 mm / 0.001 rad) and the track path prefix.
## Fix round (review nit): computed once per body model file (CharacterBuilder's skeleton meta "body_src"; nothing
## changes a bone rest after the load), not on every spawned fighter (about 65 bones of string formatting and an md5).
static func signature(sk: Skeleton3D, prefix: String) -> String:
	var src: String = String(sk.get_meta("body_src", ""))
	var key: String = src + "|" + prefix
	if src != "" and _sig_memo.has(key):
		return String(_sig_memo[key])
	var s: String = prefix + "|"
	for b: int in sk.get_bone_count():
		var r: Transform3D = sk.get_bone_rest(b)
		s += "%s<%d %s %s;" % [sk.get_bone_name(b), sk.get_bone_parent(b), str(r.origin.snappedf(0.001)),
			str(r.basis.get_rotation_quaternion().get_euler().snappedf(0.001))]
	var sig: String = s.md5_text()
	if src != "":
		_sig_memo[key] = sig
	return sig


## Retarget every clip of clips() onto this skeleton. null when the retargeter has no source at all.
static func bake(sk: Skeleton3D, ap: AnimationPlayer, prefix: String) -> AnimationLibrary:
	var bd: Dictionary = CineRetarget.bind(sk, ap)
	var lib := AnimationLibrary.new()
	var table: Dictionary = clips()
	for id: String in table.keys():
		var e: Dictionary = table[id]
		var anim: Animation = _bake_clip(bd, sk, prefix, String(e["src"]), String(e["a"]), bool(e.get("y", false)), bool(e.get("loop", false)))
		if anim != null:
			if e.has("grip"):
				_grip(anim, ap, sk, prefix, String(e["grip"]), float(e.get("grip_at", 0.5)), bool(e.get("grip_wrist", false)))
			lib.add_animation(id, anim)
	for id2: String in table.keys():
		var c: Array = (table[id2] as Dictionary).get("calm", [])
		if c.size() == 2 and lib.has_animation(id2) and lib.has_animation(String(c[0])):
			var other: Dictionary = table.get(String(c[0]), {})
			var k: float = float(other.get("hit", 0.0)) / maxf(float((table[id2] as Dictionary).get("hit", 0.0)), 0.01)
			_calm(lib.get_animation(id2), lib.get_animation(String(c[0])), float(c[1]), k if k > 0.0 else 1.0)
	if lib.get_animation_list().is_empty():
		return null
	return lib


## Every track of `anim` but the arms and hands (Shoulder, UpperArm, LowerArm, Wrist and the fingers keep theirs) blended
## toward `other` by w: key time t reads `other` at t * t_scale (the impacts aligned).
static func _calm(anim: Animation, other: Animation, w: float, t_scale: float) -> void:
	for ti: int in anim.get_track_count():
		var bone: String = String(anim.track_get_path(ti)).get_slice(":", 1)
		if bone.begins_with("Shoulder") or bone.begins_with("UpperArm") or bone.begins_with("LowerArm") or bone.begins_with("Wrist") \
				or bone.begins_with("Index") or bone.begins_with("Middle") or bone.begins_with("Ring") or bone.begins_with("Pinky") \
				or bone.begins_with("Thumb"):
			continue
		var typ: int = anim.track_get_type(ti)
		var oi: int = other.find_track(anim.track_get_path(ti), typ as Animation.TrackType)
		if oi < 0:
			continue
		for k: int in anim.track_get_key_count(ti):
			var to: float = clampf(anim.track_get_key_time(ti, k) * t_scale, 0.0, other.length)
			if typ == Animation.TYPE_ROTATION_3D:
				var q: Quaternion = anim.track_get_key_value(ti, k)
				anim.track_set_key_value(ti, k, q.slerp(other.rotation_track_interpolate(oi, to), w))
			elif typ == Animation.TYPE_POSITION_3D:
				var v: Vector3 = anim.track_get_key_value(ti, k)
				anim.track_set_key_value(ti, k, v.lerp(other.position_track_interpolate(oi, to), w))


static func _bake_clip(bd: Dictionary, sk: Skeleton3D, prefix: String, src: String, clip: String, keep_y: bool, loop: bool) -> Animation:
	if not CineRetarget.has_anim(src, clip):
		return null
	var a: Animation = CineRetarget.get_anim(src, clip)
	if a == null or a.length <= 0.0:
		return null
	var out := Animation.new()
	out.length = a.length
	out.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var n: int = maxi(2, int(ceil(a.length * FPS)) + 1)
	var rot_t: Dictionary = {}
	var pos_t: Dictionary = {}
	var root: Dictionary = {"xz": true, "y": not keep_y, "ref": 0.0}
	for i: int in n:
		var t: float = minf(float(i) / FPS, a.length)
		if i == n - 1:
			t = a.length
		var p: Dictionary = CineRetarget.sample(bd, src, clip, t, false, root)
		var pr: Dictionary = p["rot"]
		for b: int in pr.keys():
			if not rot_t.has(b):
				var ti: int = out.add_track(Animation.TYPE_ROTATION_3D)
				out.track_set_path(ti, NodePath(prefix + ":" + sk.get_bone_name(b)))
				rot_t[b] = ti
			out.rotation_track_insert_key(rot_t[b], t, pr[b])
		var pp: Dictionary = p["pos"]
		for b2: int in pp.keys():
			if not pos_t.has(b2):
				var tj: int = out.add_track(Animation.TYPE_POSITION_3D)
				out.track_set_path(tj, NodePath(prefix + ":" + sk.get_bone_name(b2)))
				pos_t[b2] = tj
			out.position_track_insert_key(pos_t[b2], t, pp[b2])
	if rot_t.is_empty():
		return null
	return out


## The finger bones (Index / Middle / Ring / Pinky / Thumb, both hands; with `wrist` the Wrist bones too) of `anim` held at
## their pose in the body's own pack clip `pack` at `at` (share of its length): one key each. Bones the pack clip does not
## animate keep the retarget.
static func _grip(anim: Animation, ap: AnimationPlayer, sk: Skeleton3D, prefix: String, pack: String, at: float, wrist: bool = false) -> int:
	if ap == null or not ap.has_animation(pack):
		return 0
	var src: Animation = ap.get_animation(pack)
	var t: float = src.length * clampf(at, 0.0, 1.0)
	var n: int = 0
	for b: int in sk.get_bone_count():
		var bn: String = sk.get_bone_name(b)
		if not (bn.begins_with("Index") or bn.begins_with("Middle") or bn.begins_with("Ring") or bn.begins_with("Pinky") or bn.begins_with("Thumb")
				or (wrist and bn.begins_with("Wrist"))):
			continue
		var path := NodePath(prefix + ":" + bn)
		var si: int = src.find_track(path, Animation.TYPE_ROTATION_3D)
		if si < 0:
			continue
		var q: Quaternion = src.rotation_track_interpolate(si, t)
		var ti: int = anim.find_track(path, Animation.TYPE_ROTATION_3D)
		if ti >= 0:
			anim.remove_track(ti)
		ti = anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(ti, path)
		anim.rotation_track_insert_key(ti, 0.0, q)
		n += 1
	return n


# ---------------------------------------------------------------------------
# CACHE
# ---------------------------------------------------------------------------
static func _load_cache() -> void:
	if _cache_tried:
		return
	_cache_tried = true
	var path: String = cache_file()
	if path == "" or not FileAccess.file_exists(path):
		return
	var t0: int = Time.get_ticks_usec()
	var res: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if res == null or String(res.get_meta("key", "")) != clips_key():
		return
	var libs: Variant = res.get_meta("libs", {})
	if libs is Dictionary:
		for sig: Variant in (libs as Dictionary).keys():
			var l: Variant = (libs as Dictionary)[sig]
			if l is AnimationLibrary and not _libs.has(String(sig)):
				_libs[String(sig)] = l
	last_load_ms = float(Time.get_ticks_usec() - t0) / 1000.0


static func _save_cache() -> void:
	var path: String = cache_file()
	if path == "":
		return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var res := Resource.new()
	res.set_meta("key", clips_key())
	res.set_meta("libs", _libs.duplicate())
	var tmp: String = path.get_basename() + ".tmp." + path.get_extension()   # (the saver picks the format by extension)
	if ResourceSaver.save(res, tmp) != OK:
		DirAccess.remove_absolute(tmp)
		return
	saves += 1
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	DirAccess.rename_absolute(tmp, path)


# ---------------------------------------------------------------------------
# PLAYING
# ---------------------------------------------------------------------------
## The library animation ("lib/<id>") a game clip plays on this player, "" = none (play today's clip).
static func lib_anim(ap: AnimationPlayer, game_clip: String) -> String:
	if ap == null or not SWAP.has(game_clip):
		return ""
	var a: String = LIB + "/" + String(SWAP[game_clip])
	return a if ap.has_animation(a) else ""


## The CLIPS entry of a library animation name ("lib/jab" -> CLIPS["jab"]); {} for any other animation.
static func entry_of(anim: String) -> Dictionary:
	if not anim.begins_with(LIB + "/"):
		return {}
	return clips().get(anim.substr(LIB.length() + 1), {})


## The upper-body gun layer of a rigged body with the library, made once (a child of the body); null without one.
static func gun_layer(body: Node3D) -> GunLayer:
	var old: Node = body.get_node_or_null("GunLayer") if body else null
	if old is GunLayer:
		return old
	if not ensure(body):
		return null
	var ap: AnimationPlayer = player_of(body)
	var lib: AnimationLibrary = ap.get_animation_library(LIB)
	if not (lib.has_animation("pistol_aim") and lib.has_animation("pistol_aim_up") and lib.has_animation("pistol_aim_down")):
		return null
	var g := GunLayer.new()
	g.name = "GunLayer"
	if not g.setup(body.get_meta("skeleton") as Skeleton3D, lib, ap):
		g.free()
		return null
	body.add_child(g)
	return g


# ===========================================================================
# GUN LAYER (batch 1)
# ===========================================================================
## Upper-body pistol stance over whatever the AnimationPlayer and the RigAnimator wrote this frame. The bones of the Hips
## subtree (spine, arms, hands, fingers) take the stance; the legs keep walking. The hips are set so the upper body keeps
## the stance's orientation in the model frame whatever the walk does with the Body bone. drive() each physics frame;
## shot() per shot. Writes nothing while every weight is 0.
class GunLayer extends Node:
	const EASE: float = 9.0             # 1/s, weights toward their targets
	const SHOOT_S: float = 0.35          # the recoil plays over this long (the clip's kick is in its first third)
	var skeleton: Skeleton3D
	var bones: PackedInt32Array = []     # the Hips subtree, parent first
	var body_bone: int = -1
	var hips_bone: int = -1
	var up_rad: float = 1.2              # pitch of the Aim_Up / Aim_Down stances (measured in setup)
	var down_rad: float = 1.2
	var _neutral: Array[Quaternion] = []
	var _up: Array[Quaternion] = []
	var _down: Array[Quaternion] = []
	var _shoot0: Array[Quaternion] = []
	var _body_aim: Quaternion = Quaternion.IDENTITY
	var _body_up: Quaternion = Quaternion.IDENTITY
	var _body_down: Quaternion = Quaternion.IDENTITY
	var _shoot: Animation
	var _shoot_tr: PackedInt32Array = []
	var _reload: Animation
	var _reload_tr: PackedInt32Array = []
	var _reload_body: int = -1
	var _target: Array[Quaternion] = []
	# driven
	var want_aim: bool = false
	var want_idle: bool = false
	var pitch: float = 0.0
	var reload_u: float = -1.0           # 0..1 through a reload, -1 = none
	# state (tests read these)
	var aim_w: float = 0.0
	var idle_w: float = 0.0
	var reload_w: float = 0.0
	var shoot_t: float = 99.0
	var shots: int = 0
	var writes: int = 0

	func setup(sk: Skeleton3D, lib: AnimationLibrary, ap: AnimationPlayer) -> bool:
		skeleton = sk
		body_bone = sk.find_bone("Body")
		hips_bone = sk.find_bone("Hips")
		if body_bone < 0 or hips_bone < 0:
			return false
		var inside: Dictionary = {hips_bone: true}
		for b: int in sk.get_bone_count():
			var p: int = b
			while p >= 0 and not inside.has(p):
				p = sk.get_bone_parent(p)
			if p >= 0:
				inside[b] = true
				bones.append(b)
		var root: Node = ap.get_node_or_null(ap.root_node)
		var prefix: String = String(root.get_path_to(sk)) if root else "CharacterArmature/Skeleton3D"
		var aim: Animation = lib.get_animation("pistol_aim")
		var up: Animation = lib.get_animation("pistol_aim_up")
		var dn: Animation = lib.get_animation("pistol_aim_down")
		_neutral = _still(aim, prefix)
		_up = _still(up, prefix)
		_down = _still(dn, prefix)
		_body_aim = _still_bone(aim, prefix, body_bone)
		_body_up = _still_bone(up, prefix, body_bone)
		_body_down = _still_bone(dn, prefix, body_bone)
		if lib.has_animation("pistol_shoot"):
			_shoot = lib.get_animation("pistol_shoot")
			_shoot_tr = _tracks(_shoot, prefix)
			_shoot0 = _still(_shoot, prefix, 0.0)
		if lib.has_animation("pistol_reload"):
			_reload = lib.get_animation("pistol_reload")
			_reload_tr = _tracks(_reload, prefix)
			_reload_body = _reload.find_track(NodePath(prefix + ":" + sk.get_bone_name(body_bone)), Animation.TYPE_ROTATION_3D)
		up_rad = maxf(0.4, _elevation(_up, _body_up) - _elevation(_neutral, _body_aim))
		down_rad = maxf(0.4, _elevation(_neutral, _body_aim) - _elevation(_down, _body_down))
		_target.resize(bones.size())
		return true

	func _ready() -> void:
		process_priority = 11

	## Each physics frame: aim (the aim stance, by pitch), idle (the ready stance while standing), the reload (0..1, -1 =
	## none) and the camera pitch (rad, + = up).
	func drive(aim: bool, idle: bool, p: float, reload: float) -> void:
		want_aim = aim
		want_idle = idle
		pitch = p
		reload_u = reload

	## A shot left the gun: the recoil plays.
	func shot() -> void:
		shoot_t = 0.0
		shots += 1

	## Drop every weight at once (the gun put away, a knock-down).
	func reset() -> void:
		want_aim = false
		want_idle = false
		reload_u = -1.0
		aim_w = 0.0
		idle_w = 0.0
		reload_w = 0.0
		shoot_t = 99.0

	func active() -> bool:
		return aim_w > 0.001 or idle_w > 0.001 or reload_w > 0.001

	func _process(delta: float) -> void:
		var e: float = EASE * delta
		aim_w = move_toward(aim_w, 1.0 if want_aim else 0.0, e)
		idle_w = move_toward(idle_w, 1.0 if want_idle and not want_aim else 0.0, e * 0.6)
		reload_w = move_toward(reload_w, 1.0 if reload_u >= 0.0 else 0.0, e)
		shoot_t += delta
		var w: float = maxf(maxf(aim_w, idle_w), reload_w)
		if skeleton == null or w <= 0.001:
			return
		writes += 1
		# the stance: the aim pose by pitch (the ready stance = the neutral aim at pitch 0)
		var pk: float = pitch * aim_w / maxf(aim_w + idle_w, 0.001)
		var to: Array[Quaternion] = _up if pk >= 0.0 else _down
		var k: float = clampf(pk / up_rad if pk >= 0.0 else -pk / down_rad, 0.0, 1.0)
		var body_t: Quaternion = _body_aim.slerp(_body_up if pk >= 0.0 else _body_down, k)
		var n: int = bones.size()
		for i: int in n:
			_target[i] = _neutral[i].slerp(to[i], k)
		# the reload replaces the stance over the reload time
		if reload_w > 0.001 and _reload != null:
			var rt: float = clampf(reload_u, 0.0, 1.0) * _reload.length
			for i2: int in n:
				var tr: int = _reload_tr[i2]
				if tr >= 0:
					_target[i2] = _target[i2].slerp(_reload.rotation_track_interpolate(tr, rt), reload_w)
			if _reload_body >= 0:
				body_t = body_t.slerp(_reload.rotation_track_interpolate(_reload_body, rt), reload_w)
		# the recoil adds on top (the clip's change since its first frame)
		if shoot_t < SHOOT_S and _shoot != null:
			var st: float = shoot_t / SHOOT_S * _shoot.length * 0.6
			for i3: int in n:
				var tr3: int = _shoot_tr[i3]
				if tr3 >= 0:
					_target[i3] = _target[i3] * (_shoot0[i3].inverse() * _shoot.rotation_track_interpolate(tr3, st))
		# the hips keep the stance's facing in the model frame: local = body_now^-1 * body_stance * hips_stance
		var body_now: Quaternion = skeleton.get_bone_pose_rotation(body_bone)
		for i4: int in n:
			var b: int = bones[i4]
			var q: Quaternion = _target[i4]
			if b == hips_bone:
				q = body_now.inverse() * body_t * q
			skeleton.set_bone_pose_rotation(b, skeleton.get_bone_pose_rotation(b).slerp(q.normalized(), w))
		CharacterBuilder._mark_bone_poses_dirty(skeleton)

	## The rotation of every bone of `bones` in animation a at time t (-1 = the middle: the aim clips hold one pose).
	func _still(a: Animation, prefix: String, t: float = -1.0) -> Array[Quaternion]:
		var out: Array[Quaternion] = []
		var tt: float = a.length * 0.5 if t < 0.0 else t
		for b: int in bones:
			var tr: int = a.find_track(NodePath(prefix + ":" + skeleton.get_bone_name(b)), Animation.TYPE_ROTATION_3D)
			out.append(a.rotation_track_interpolate(tr, tt) if tr >= 0 else skeleton.get_bone_rest(b).basis.get_rotation_quaternion())
		return out

	func _still_bone(a: Animation, prefix: String, b: int) -> Quaternion:
		var tr: int = a.find_track(NodePath(prefix + ":" + skeleton.get_bone_name(b)), Animation.TYPE_ROTATION_3D)
		return a.rotation_track_interpolate(tr, a.length * 0.5) if tr >= 0 else skeleton.get_bone_rest(b).basis.get_rotation_quaternion()

	func _tracks(a: Animation, prefix: String) -> PackedInt32Array:
		var out: PackedInt32Array = []
		for b: int in bones:
			out.append(a.find_track(NodePath(prefix + ":" + skeleton.get_bone_name(b)), Animation.TYPE_ROTATION_3D))
		return out

	## Elevation (rad, + = up, in the model frame) from the chest to the midpoint of the two wrists in a stance.
	func _elevation(pose: Array[Quaternion], body_q: Quaternion) -> float:
		var glob: Dictionary = {}
		var body_x := Transform3D(Basis(body_q), skeleton.get_bone_rest(body_bone).origin)
		var rootp: int = skeleton.get_bone_parent(body_bone)
		var base: Transform3D = skeleton.get_bone_rest(rootp) if rootp >= 0 else Transform3D.IDENTITY
		glob[body_bone] = base * body_x
		for i: int in bones.size():
			var b: int = bones[i]
			var p: int = skeleton.get_bone_parent(b)
			var loc := Transform3D(Basis(pose[i]), skeleton.get_bone_rest(b).origin)
			glob[b] = (glob[p] as Transform3D) * loc if glob.has(p) else loc
		var c: int = skeleton.find_bone("Chest")
		var wl: int = skeleton.find_bone("Wrist.L")
		var wr: int = skeleton.find_bone("Wrist.R")
		if c < 0 or wl < 0 or wr < 0 or not glob.has(c):
			return 0.0
		var hand: Vector3 = ((glob[wl] as Transform3D).origin + (glob[wr] as Transform3D).origin) * 0.5
		var d: Vector3 = hand - (glob[c] as Transform3D).origin
		return atan2(d.y, Vector2(d.x, d.z).length())
