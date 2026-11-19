# File: res://scripts/weapons/WeaponAudio.gd
# Phase W sound cues, synthesized in code with the A1 voice helpers (CineAudio._tone / _noise / _mix / _paste / _to_wav).
# Any cue can be overridden by the owner's user://sfx/<cue>.ogg (local only: never committed, never exported). The loa kẹo
# kéo music (W-D5) is the owner's user://sfx/loa_keo_keo.ogg or .mp3 when present, otherwise the "loa_buzz" cue, a
# loudspeaker hum with no notes (Wave 8 fix round: the old synthesized melody broke the no-code-music rule). Main thread only (static cache). Each task adds its cues to CUES and to synth(). warm() fills the cache once per
# process when the weapons load: equipping or scrolling never synthesizes.
class_name WeaponAudio
extends RefCounted

const SFX_DIR: String = "user://sfx/"
const LOA_FILE: String = "loa_keo_keo"
const SIUUU_FILE: String = "siuuu"
## Fixed layout of every siuuu cue (synthesized or the owner's file, spec section 9): "S" from SIUUU_S, the vowel burst (the
## loudest instant) at SIUUU_BURST, the vowel sustained to SIUUU_END, a soft tail to SIUUU_LEN.
const SIUUU_S: float = 0.25
const SIUUU_BURST: float = 0.31
const SIUUU_END: float = 1.57
const SIUUU_LEN: float = 2.0
## Where owner overrides are looked up (user://sfx/); tests point it at an empty folder so they never depend on his files.
static var sfx_dir: String = SFX_DIR
const CUES: Array[String] = ["punch", "swish", "knife_hit", "reload", "dry_click", "shot_pistol", "shot_shotgun", "pump", "ricochet",
	"rocket_launch", "explosion", "bonk", "dep_whoosh", "durian_pop", "cough", "loa_buzz", "bag_drop", "siuuu"]
const LOA_BUZZ_S: float = 2.0
static var _cache: Dictionary = {}


## Wave 8 (spec 15.8): the World bus (under SFX, its own limiter) when GameFX made it, so every gameplay pool moves there.
static func bus() -> StringName:
	if AudioServer.get_bus_index("World") >= 0:
		return &"World"
	return &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"


## The owner's override file of a cue: sfx_dir/<cue>.ogg or .mp3 ("" when there is none).
static func override_file(cue: String) -> String:
	return owner_file(cue)


## Fill the cache with every cue, the loa music and the siuuu shout (at load time; cheap once cached).
static func warm() -> void:
	SfxVary.warm()   # Wave 8: the variants of the most repeated cues, on their own worker task
	for c: String in CUES:
		stream(c)
	loa_stream()
	siuuu_stream()


static func is_warm() -> bool:
	return _cache.has("@loa") and _cache.has("@siuuu") and _cache.size() >= CUES.size() + 2


static func stream(cue: String) -> AudioStream:
	if _cache.has(cue):
		return _cache[cue]
	var st: AudioStream = null
	var f: String = override_file(cue)
	if f != "":
		st = CineAudio._load_file(f)
		if cue == "loa_buzz":
			_set_loop(st)                    # an owner loa_buzz override loops like the synthesized one
	if st == null:
		st = synth(cue)
	_cache[cue] = st
	return st


static func _set_loop(st: AudioStream) -> void:
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	elif st is AudioStreamMP3:
		(st as AudioStreamMP3).loop = true


static func _gap(secs: float) -> PackedFloat32Array:
	var g := PackedFloat32Array()
	g.resize(int(secs * CineAudio.SR))
	return g


## Synthesized cue (pure: no cache, no scene tree).
static func synth(cue: String) -> AudioStreamWAV:
	match cue:
		"punch":
			return _punch(0, 1.0, 1.0)
		"swish":
			return CineAudio._to_wav(CineAudio._noise(0.22, 0.35, 10.0, 22, 0.8))
		"knife_hit":
			return CineAudio._to_wav(CineAudio._mix([CineAudio._noise(0.05, 0.5, 70.0, 23, 0.2), CineAudio._tone(0.18, 1400.0, 900.0, 0.18, 18.0), CineAudio._tone(0.1, 160.0, 90.0, 0.4, 25.0)]))
		"reload":
			var a: PackedFloat32Array = CineAudio._mix([CineAudio._noise(0.04, 0.6, 90.0, 24, 0.1), CineAudio._tone(0.04, 2200.0, 1800.0, 0.3, 80.0)])
			a.append_array(_gap(0.18))
			a.append_array(CineAudio._mix([CineAudio._noise(0.05, 0.7, 80.0, 25, 0.1), CineAudio._tone(0.05, 1600.0, 1300.0, 0.35, 70.0)]))
			return CineAudio._to_wav(a)
		"dry_click":
			return CineAudio._to_wav(CineAudio._tone(0.03, 3000.0, 2600.0, 0.3, 120.0))
		"shot_pistol":
			return _shot_pistol(0, 1.0, 1.0)
		"shot_shotgun":
			return CineAudio._to_wav(CineAudio._mix([CineAudio._noise(0.42, 1.0, 9.0, 32, 0.3), CineAudio._tone(0.3, 120.0, 40.0, 0.9, 9.0)]))
		"pump":
			var p: PackedFloat32Array = CineAudio._mix([CineAudio._noise(0.06, 0.7, 60.0, 33, 0.2), CineAudio._tone(0.05, 900.0, 700.0, 0.3, 50.0)])
			p.append_array(_gap(0.12))
			p.append_array(CineAudio._mix([CineAudio._noise(0.07, 0.8, 55.0, 34, 0.2), CineAudio._tone(0.06, 700.0, 520.0, 0.35, 45.0)]))
			return CineAudio._to_wav(p)
		"ricochet":
			return CineAudio._to_wav(CineAudio._tone(0.35, 2600.0, 900.0, 0.25, 7.0))
		"rocket_launch":
			return CineAudio._to_wav(CineAudio._mix([CineAudio._noise(0.6, 0.6, 3.5, 41, 0.7), CineAudio._tone(0.25, 300.0, 120.0, 0.5, 10.0)]))
		"explosion":
			return CineAudio._to_wav(CineAudio._mix([CineAudio._noise(1.4, 1.0, 3.0, 42, 0.55), CineAudio._tone(0.9, 80.0, 30.0, 1.0, 4.0), CineAudio._noise(0.12, 0.8, 30.0, 43, 0.1)]))
		"bonk":
			return CineAudio._to_wav(CineAudio._mix([CineAudio._tone(0.25, 520.0, 260.0, 0.6, 12.0), CineAudio._tone(0.25, 1040.0, 700.0, 0.15, 16.0)]))
		"dep_whoosh":
			return CineAudio._to_wav(CineAudio._noise(0.35, 0.3, 6.0, 52, 0.85))
		"durian_pop":
			return CineAudio._to_wav(CineAudio._mix([CineAudio._noise(0.5, 0.6, 6.0, 53, 0.7), CineAudio._tone(0.2, 140.0, 90.0, 0.5, 10.0)]))
		"cough":
			var c: PackedFloat32Array = CineAudio._mix([CineAudio._noise(0.12, 0.5, 18.0, 54, 0.5), CineAudio._tone(0.12, 210.0, 170.0, 0.2, 14.0)])
			c.append_array(_gap(0.1))
			c.append_array(CineAudio._mix([CineAudio._noise(0.1, 0.45, 20.0, 55, 0.5), CineAudio._tone(0.1, 200.0, 160.0, 0.18, 15.0)]))
			return CineAudio._to_wav(c)
		"loa_buzz":
			return synth_loa_buzz()
		"bag_drop":
			return CineAudio._to_wav(CineAudio._mix([CineAudio._tone(0.25, 95.0, 55.0, 0.7, 12.0), CineAudio._noise(0.12, 0.45, 30.0, 61, 0.6)]))
		"siuuu":
			return synth_siuuu()
	return CineAudio._to_wav(CineAudio._tone(0.08, 800.0, 800.0, 0.3, 20.0))


## Wave 8 (spec 15.1, SfxVary): variant v (0..2) of punch or shot_pistol (seeds moved by SfxVary.SEED_STEP * v, start
## frequencies and decays scaled by SfxVary.variant_k(v)); v = 0 is synth(cue).
static func synth_variant(cue: String, v: int) -> AudioStreamWAV:
	var k: Vector2 = SfxVary.variant_k(v)
	var sd: int = SfxVary.SEED_STEP * v
	match cue:
		"punch":
			return _punch(sd, k.x, k.y)
		"shot_pistol":
			return _shot_pistol(sd, k.x, k.y)
	return synth(cue)


static func _punch(sd: int, kf: float, kd: float) -> AudioStreamWAV:
	return CineAudio._to_wav(CineAudio._mix([CineAudio._noise(0.07, 0.7, 50.0 * kd, 21 + sd, 0.45), CineAudio._tone(0.12, 180.0 * kf, 90.0 * kf, 0.6, 22.0 * kd)]))


static func _shot_pistol(sd: int, kf: float, kd: float) -> AudioStreamWAV:
	return CineAudio._to_wav(CineAudio._mix([CineAudio._noise(0.18, 0.9, 22.0 * kd, 31 + sd, 0.15), CineAudio._tone(0.12, 220.0 * kf, 70.0 * kf, 0.7, 20.0 * kd)]))


## The loa kẹo kéo without the owner's song (Wave 8 fix round, owner rule: music is never made in code): a looping
## loudspeaker buzz, the rectified mains hum (100 Hz and its harmonics, soft-clipped like a cheap horn speaker), a little
## hiss and crackle. One steady pitch, no notes: an effect, not a melody. 100 Hz fits the loop a whole number of times.
static func synth_loa_buzz() -> AudioStreamWAV:
	var n: int = int(LOA_BUZZ_S * CineAudio.SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var hiss: float = 0.0
	var pop: float = 0.0
	for i: int in n:
		var t: float = float(i) / CineAudio.SR
		var hum: float = sin(TAU * 100.0 * t) * 0.5 + sin(TAU * 200.0 * t) * 0.25 + sin(TAU * 300.0 * t) * 0.12
		hiss = lerpf(rng.randf_range(-1.0, 1.0), hiss, 0.6)
		if rng.randf() < 0.0015:
			pop = rng.randf_range(-0.5, 0.5)
		pop *= 0.93
		buf[i] = clampf(hum * 1.8, -0.6, 0.6) + hiss * 0.05 + pop
	var w: AudioStreamWAV = CineAudio._to_wav(buf)
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	return w


## Loa kẹo kéo music (W-D5): the owner's user://sfx/loa_keo_keo.ogg or .mp3 (local only, never committed or exported),
## looping; otherwise the loa_buzz cue (a speaker hum, never a melody; a user://sfx/loa_buzz.ogg override applies to it).
static func loa_stream() -> AudioStream:
	if _cache.has("@loa"):
		return _cache["@loa"]
	var st: AudioStream = null
	var f: String = loa_file()
	if f != "":
		st = CineAudio._load_file(f)
		_set_loop(st)
	if st == null:
		st = stream("loa_buzz")
	_cache["@loa"] = st
	return st


## The owner's loa file ("" = none: the loa only buzzes).
static func loa_file() -> String:
	return owner_file(LOA_FILE)


## The owner's local file sfx_dir/<name>.ogg or .mp3 ("" when there is none).
static func owner_file(file_name: String) -> String:
	for ext: String in [".ogg", ".mp3"]:
		var p: String = sfx_dir + file_name + ext
		if FileAccess.file_exists(p):
			return p
	return ""


static func clear_cache() -> void:
	_cache.clear()


## The owner's siuuu file (W-D12, trimmed to the fixed layout) or "".
static func siuuu_file() -> String:
	return owner_file(SIUUU_FILE)


## The "Siuuu!" shout: the owner's local file when present, else the synthesized cue (same layout either way).
static func siuuu_stream() -> AudioStream:
	if _cache.has("@siuuu"):
		return _cache["@siuuu"]
	var st: AudioStream = null
	var f: String = siuuu_file()
	if f != "":
		st = CineAudio._load_file(f)
	if st == null:
		st = synth_siuuu()
	_cache["@siuuu"] = st
	return st


## Synthesized "Siuuu" on the fixed layout (no recording of any real person, W-D11/W-D12): silence, a bright noise "S" from
## SIUUU_S swelling into the vowel; at SIUUU_BURST a sharp attack into a voiced tone gliding from "i" (bright upper
## harmonics) to a long "uuu" (dark), slight vibrato, fading out by SIUUU_END; a soft crowd-like noise tail to SIUUU_LEN.
static func synth_siuuu() -> AudioStreamWAV:
	var sr: int = CineAudio.SR
	var buf := PackedFloat32Array()
	buf.resize(int(round(SIUUU_LEN * sr)))
	var s_noise: PackedFloat32Array = CineAudio._noise(SIUUU_BURST - SIUUU_S, 0.35, 0.0, 71, 0.0)
	for i: int in s_noise.size():
		s_noise[i] *= 0.4 + 0.6 * float(i) / float(s_noise.size())
	CineAudio._paste(buf, s_noise, SIUUU_S, 1.0)
	var a0: int = int(SIUUU_BURST * sr)
	var a1: int = int(SIUUU_END * sr)
	var dur: float = SIUUU_END - SIUUU_BURST
	var ph: float = 0.0
	for i2: int in range(a0, a1):
		var tt: float = float(i2 - a0) / float(sr)
		var u: float = tt / dur
		var f: float = lerpf(330.0, 230.0, smoothstep(0.0, 0.35, u)) * (1.0 + 0.025 * sin(TAU * 5.5 * tt) * smoothstep(0.1, 0.4, u))
		ph += TAU * f / float(sr)
		var bright: float = 1.0 - smoothstep(0.0, 0.3, u)
		var v: float = sin(ph) + (0.45 * bright + 0.12) * sin(2.0 * ph) + (0.3 * bright + 0.05) * sin(3.0 * ph)
		var env: float = minf(1.0, tt / 0.006) * (1.0 - 0.35 * u) * (1.0 - smoothstep(0.85, 1.0, u))
		buf[i2] += v * 0.42 * env
	var crowd: PackedFloat32Array = CineAudio._noise(SIUUU_LEN - 1.2, 0.08, 0.0, 72, 0.85)
	for i3: int in crowd.size():
		var u2: float = float(i3) / float(crowd.size())
		crowd[i3] *= smoothstep(0.0, 0.3, u2) * (1.0 - smoothstep(0.5, 1.0, u2))
	CineAudio._paste(buf, crowd, 1.2, 1.0)
	return CineAudio._to_wav(buf)
