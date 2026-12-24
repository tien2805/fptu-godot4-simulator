# File: res://scripts/audio/SfxVary.gd
# Wave 8 (spec 2026-11-17-waves-8-9-master-design.md 15.1): every punch and gunshot used to be one sample at one pitch.
# The five gameplay pool functions (Impact.play behind Impact.sound, PlayerCombat._cue, GunFight.play_cue,
# WeaponDirector.play_cue, BikeChase.cue) call apply(player, cue) just before player.play(), after they set the stream
# and volume_db:
#   - pitch_scale is always set (base_pitch x the variation), so a pooled player never keeps the last cue's pitch;
#   - volume_db gets a random offset on top of the level the pool just wrote;
#   - by cue class (CLASS): "impact" (body impacts, whooshes) +-1.5 semitones, +-1.5 dB; "gun" +-0.7 semitones, +-1 dB;
#     "ring" (keng, parry_ring, sword_clang, blade_clash) +-0.3 semitones, no volume change; anything else (hit markers,
#     UI, stingers, horns, cinematic cues) is untouched (pitch = base_pitch);
#   - the pitch range is cut into STEPS steps and a cue never gets the step it had the time before (never the same pitch
#     twice in a row); one seeded generator (reset(seed)) keeps the tests deterministic;
#   - the combo ladder: the Impact clock's "thud" plays one semitone above the previous one within COMBO_GAP_S real
#     seconds (COMBO_MAX steps at most), with no random pitch; the finisher tier's thud (recognised by the level the
#     clock gives it, Impact.TIERS["finisher"]) drops an octave and starts the ladder again;
#   - VARIANT_CUES have three variants (the cue itself and two re-seeded recipes with start frequency and decay scaled by
#     variant_k: ImpactAudio / WeaponAudio / SwordAudio.synth_variant), picked round-robin. They are built once on a
#     WorkerThreadPool task (warm(), started from ImpactAudio.warm and WeaponAudio.warm) and swapped in only once ready;
#     a cue the owner overrides with his own file (WeaponAudio.owner_file) keeps his file and only varies in pitch.
#   - Wave 11 (spec 15.8): a cue that starts during slow motion starts MixBus.cue_pitch() lower (0.8), whatever its class.
# Cinematic players never call this: their cues are timed and reviewed. Main thread only (static state). No autoload.
class_name SfxVary
extends RefCounted

const CLASS: Dictionary = {
	# body impacts and whooshes
	"punch": "impact", "thud": "impact", "body": "impact", "whoosh_hit": "impact", "swish": "impact", "knife_hit": "impact",
	"bonk": "impact", "dep_whoosh": "impact", "bag_drop": "impact", "durian_pop": "impact", "staff_swish": "impact",
	"staff_hit": "impact", "staff_hit_heavy": "impact", "katana_slash": "impact", "slam": "impact", "metal_slam": "impact",
	"wood_break": "impact", "stick_crack": "impact", "impact_light": "impact", "impact_medium": "impact",
	"impact_heavy": "impact", "whoosh_down": "impact", "body_fall": "impact", "crate_smash": "impact",
	"chair_smash": "impact", "tray_clang": "impact", "pot_clonk": "impact", "helmet_clonk": "impact",
	# gunshots
	"shot_pistol": "gun", "shot_shotgun": "gun", "rocket_launch": "gun", "explosion": "gun", "ricochet": "gun",
	# ringing cues
	"keng": "ring", "parry_ring": "ring", "sword_clang": "ring", "blade_clash": "ring",
}
## class -> [pitch range in semitones (+-), volume range in dB (+-)]
const RANGES: Dictionary = {"impact": [1.5, 1.5], "gun": [0.7, 1.0], "ring": [0.3, 0.0]}
const STEPS: int = 7
const VARIANT_CUES: Array[String] = ["punch", "thud", "body", "whoosh_hit", "shot_pistol", "staff_hit"]
const VARIANTS: int = 3
## Variant noise seeds move by this much per variant index (synth_variant).
const SEED_STEP: int = 1000
const COMBO_CUE: String = "thud"
const COMBO_GAP_S: float = 0.9
const COMBO_MAX: int = 4
const SEED: int = 1517

static var _rng := RandomNumberGenerator.new()
static var _seeded: bool = false
static var _last_step: Dictionary = {}     # cue -> the pitch step it got last
static var _rr: Dictionary = {}            # cue -> next variant index (round-robin)
static var _variants: Dictionary = {}      # cue -> [variant 1, variant 2] (AudioStream), once built
static var _owner: Dictionary = {}         # cue -> true when the owner overrides it (no variants)
static var _task: int = -1
static var _warmed: bool = false
static var _box: Array = []
static var _ladder: int = 0
static var _ladder_ms: int = -1000000
static var _fin_db: float = NAN
## Tests: the real-time clock in ms (-1 = Time.get_ticks_msec()).
static var test_now_ms: int = -1
## Telemetry (tests): applies done, variants swapped in.
static var applied: int = 0
static var swapped: int = 0


## [start frequency factor, decay factor] of variant v: 0 = the cue itself.
static func variant_k(v: int) -> Vector2:
	match v:
		1:
			return Vector2(1.08, 0.92)
		2:
			return Vector2(0.92, 1.08)
	return Vector2(1.0, 1.0)


static func class_of(cue: String) -> String:
	return String(CLASS.get(cue, "none"))


## Vary `player` (an AudioStreamPlayer / 3D whose stream and volume_db the pool just set) for `cue`.
static func apply(player: Node, cue: String, base_pitch: float = 1.0) -> void:
	if player == null:
		return
	if not _seeded:
		reset(SEED)
	applied += 1
	var cls: String = class_of(cue)
	var pitch: float = base_pitch
	var dv: float = 0.0
	if cls != "none":
		var r: Array = RANGES[cls]
		var vol: float = float(r[1])
		if vol > 0.0:
			dv = _rng.randf_range(-vol, vol)
		if cue == COMBO_CUE and player.get_parent() is Impact:
			pitch *= _ladder_pitch(float(player.get("volume_db")))
		else:
			pitch *= pow(2.0, _step_semis(cue, float(r[0])) / 12.0)
		if VARIANT_CUES.has(cue):
			var st: AudioStream = _variant(cue)
			if st != null:
				player.set("stream", st)
				swapped += 1
	player.set("pitch_scale", pitch * MixBus.cue_pitch())
	if dv != 0.0:
		player.set("volume_db", float(player.get("volume_db")) + dv)


## A random pitch step of +-range semitones, never the step the cue had last.
static func _step_semis(cue: String, rng_semis: float) -> float:
	var last: int = int(_last_step.get(cue, -1))
	var s: int = _rng.randi_range(0, STEPS - 2)
	if last >= 0 and s >= last:
		s += 1                                   # skip the last step: STEPS - 1 choices, none of them a repeat
	_last_step[cue] = s
	return lerpf(-rng_semis, rng_semis, float(s) / float(STEPS - 1))


## The combo ladder of the Impact clock's thud: x2^(n/12) within COMBO_GAP_S of the last one, 0.5 for the finisher.
static func _ladder_pitch(db: float) -> float:
	var now: int = test_now_ms if test_now_ms >= 0 else Time.get_ticks_msec()
	if is_nan(_fin_db):
		_fin_db = _finisher_thud_db()
	var gap: bool = float(now - _ladder_ms) > COMBO_GAP_S * 1000.0
	_ladder_ms = now
	if db >= _fin_db - 0.01:
		_ladder = -1                             # the next hit starts the ladder again
		return 0.5
	_ladder = 0 if gap else mini(_ladder + 1, COMBO_MAX)
	return pow(2.0, float(_ladder) / 12.0)


static func _finisher_thud_db() -> float:
	for e: Array in Impact.TIERS["finisher"]["cues"]:
		if String(e[0]) == COMBO_CUE:
			return float(e[1])
	return INF


## The next round-robin variant of a cue (null = keep the stream the pool set: variant 0, not built yet, or overridden).
static func _variant(cue: String) -> AudioStream:
	_poll()
	if not _variants.has(cue):
		if _task < 0 and not _warmed:
			warm()
		return null
	var i: int = int(_rr.get(cue, 0))
	_rr[cue] = (i + 1) % VARIANTS
	return null if i == 0 else ((_variants[cue] as Array)[i - 1] as AudioStream)



## Starts the worker task that builds every variant (once per process; the owner's overridden cues are skipped).
static func warm() -> void:
	if _warmed:
		return
	_warmed = true
	var todo: Array[String] = []
	for c: String in VARIANT_CUES:
		if WeaponAudio.owner_file(c) != "":
			_owner[c] = true
		else:
			todo.append(c)
	if todo.is_empty():
		return
	_box = [null]
	_task = WorkerThreadPool.add_task(_job(_box, todo))


static func _job(box: Array, cues: Array[String]) -> Callable:
	return func() -> void:
		var out: Dictionary = {}
		for c: String in cues:
			var vs: Array = []
			for v: int in range(1, VARIANTS):
				vs.append(synth_variant(c, v))
			out[c] = vs
		box[0] = out


## The pure variant recipe of a cue (worker-safe): ImpactAudio, WeaponAudio or SwordAudio.
static func synth_variant(cue: String, v: int) -> AudioStreamWAV:
	if ImpactAudio.is_cue(cue):
		return ImpactAudio.synth_variant(cue, v)
	if SwordAudio.is_cue(cue):
		return SwordAudio.synth_variant(cue, v)
	return WeaponAudio.synth_variant(cue, v)


static func _poll() -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		_adopt()


static func _adopt() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	var out: Variant = _box[0] if not _box.is_empty() else null
	if out is Dictionary:
		for c: String in (out as Dictionary).keys():
			_variants[c] = (out as Dictionary)[c]
	_box = []


## Tests: waits for the variants to be built.
static func wait_warm() -> void:
	if _task >= 0:
		_adopt()


## true once the variants of `cue` are in (false for an overridden cue).
static func has_variants(cue: String) -> bool:
	_poll()
	return _variants.has(cue)


## A new seed and a clean state (the variants already built stay; the owner check runs again on the next warm()).
static func reset(seed_v: int = SEED, drop_variants: bool = false) -> void:
	_rng.seed = seed_v
	_seeded = true
	_last_step.clear()
	_rr.clear()
	_ladder = 0
	_ladder_ms = -1000000
	_fin_db = NAN
	applied = 0
	swapped = 0
	if drop_variants:
		if _task >= 0:
			_adopt()
		_variants.clear()
		_owner.clear()
		_warmed = false
