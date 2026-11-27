# File: res://scripts/mischief/PrankSfx.gd
# The notebook's sound effects (Wave 8 stream mischief, spec 9), synthesized in code (never music, never a file):
#   stamp        the notebook's rubber stamp when a line is done (a dull thump with a paper slap)
#   ding         one lift chime (bam_het_tang plays it 30 times, a step higher each time)
#   whistle      a guard's whistle (two short trills)
#   splash       a splash at the pool
#   slide        a slide whistle going down (the banana peel)
#   doorbell     the intercom's two-tone chime
#   pop          the confetti popper
#   throw        a soft swish (a slipper thrown back)
# Wave 10 (stream mischief2), the street and campus pages and the gags:
#   horn         a scooter's two-tone beep (ket_xe's chorus)        clank   a parked bike falling (domino)
#   drum         the school drum's boom (trong_truong)              bark    a dog's two barks (the dogs, gag 11)
#   chime        a wind chime's tinkle (gag 11)                     drill   a concrete drill on the line (gag 9)
#   ting         a coin's ting (xin_via, gag 12)                    squeal  a loudspeaker's feedback (gag 7)
#   burp         the penguin bin's burp (gag 6)                     rumble  the massage chair (gag 10)
#   ladle        a ladle on a steel pot (ngu_gat caught)
# PrankSfx.stream(cue) caches the AudioStreamWAV; PrankSfx.play(node, cue, at, db, pitch) plays it on a pooled 3D player
# owned by `node` (MischiefBook / PrankTools make one pool each with make_pool). No autoload identifiers here.
class_name PrankSfx
extends RefCounted

const RATE: int = 22050
const CUES: Array[String] = ["stamp", "ding", "whistle", "splash", "slide", "doorbell", "pop", "throw",
	"horn", "clank", "drum", "bark", "chime", "drill", "ting", "squeal", "burp", "rumble", "ladle"]
const POOL: int = 4

static var _cache: Dictionary = {}


static func stream(cue: String) -> AudioStreamWAV:
	if _cache.has(cue):
		return _cache[cue]
	var s: PackedFloat32Array = _synth(cue)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	var data := PackedByteArray()
	data.resize(s.size() * 2)
	for i: int in s.size():
		data.encode_s16(i * 2, int(clampf(s[i], -1.0, 1.0) * 30000.0))
	w.data = data
	_cache[cue] = w
	return w


static func length(cue: String) -> float:
	return float(stream(cue).data.size() / 2) / float(RATE)


## A pool of POOL 3D players under `owner` (call once in _ready).
static func make_pool(owner: Node) -> Array[AudioStreamPlayer3D]:
	var out: Array[AudioStreamPlayer3D] = []
	for i: int in POOL:
		var p := AudioStreamPlayer3D.new()
		p.name = "PrankSfx%d" % i
		p.bus = WeaponAudio.bus()
		p.max_distance = 60.0
		p.unit_size = 6.0
		p.top_level = true
		owner.add_child(p)
		out.append(p)
	return out


## Plays cue at `at` on the next player of the pool (round robin). Returns the player used (null without a pool).
static func play(pool: Array[AudioStreamPlayer3D], cue: String, at: Vector3, db: float = 0.0, pitch: float = 1.0) -> AudioStreamPlayer3D:
	if pool.is_empty():
		return null
	var best: AudioStreamPlayer3D = pool[0]
	for p: AudioStreamPlayer3D in pool:
		if not p.playing:
			best = p
			break
	if not best.is_inside_tree():
		return null
	best.stream = stream(cue)
	best.volume_db = db
	best.pitch_scale = pitch
	best.global_position = at
	best.play()
	return best


static func _synth(cue: String) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	match cue:
		"stamp":
			_tone(out, 70.0, 0.16, 0.9, 22.0, rng, 0.25)
			_noise(out, 0.06, 0.35, 40.0, rng, 0, 0.03)
		"ding":
			_bell(out, 1318.5, 0.55, 0.45)
		"whistle":
			for k: int in 2:
				_trill(out, 2600.0, 0.16, 0.45, rng)
				_silence(out, 0.05)
		"splash":
			_noise(out, 0.5, 0.6, 5.0, rng, 1, 0.0)
		"slide":
			_sweep(out, 1700.0, 380.0, 0.55, 0.45)
		"doorbell":
			_bell(out, 987.8, 0.35, 0.45)
			_bell(out, 784.0, 0.6, 0.45)
		"pop":
			_noise(out, 0.08, 0.8, 45.0, rng, 0, 0.0)
			_tone(out, 420.0, 0.06, 0.4, 50.0, rng, 0.0)
		"throw":
			_noise(out, 0.22, 0.35, 8.0, rng, 2, 0.0)
		"horn":
			_buzz(out, 420.0, 0.16, 0.35)
			_buzz(out, 520.0, 0.22, 0.35)
		"clank":
			_noise(out, 0.05, 0.6, 50.0, rng, 0, 0.0)
			_bell(out, 520.0, 0.3, 0.5)
		"drum":
			_noise(out, 0.04, 0.5, 60.0, rng, 0, 0.0)
			_tone(out, 74.0, 0.7, 0.95, 5.0, rng, 0.12)
		"bark":
			for k: int in 2:
				_noise(out, 0.03, 0.4, 60.0, rng, 0, 0.0)
				_buzz(out, 470.0 - 40.0 * float(k), 0.1, 0.4)
				_silence(out, 0.09)
		"chime":
			for f: float in [2093.0, 2637.0, 3136.0]:
				_bell(out, f, 0.22, 0.3)
		"drill":
			_drill(out, 1.3, rng)
		"ting":
			_bell(out, 2637.0, 0.6, 0.45)
		"squeal":
			_sweep(out, 2400.0, 3300.0, 0.7, 0.35)
		"burp":
			_buzz(out, 96.0, 0.5, 0.5)
		"rumble":
			_drill(out, 0.8, rng)
		"ladle":
			_bell(out, 880.0, 0.12, 0.5)
			_bell(out, 660.0, 0.45, 0.5)
	return out


static func _silence(out: PackedFloat32Array, secs: float) -> void:
	for i: int in int(secs * RATE):
		out.append(0.0)


## A decaying sine (k = decay per second), with a little noise (grit).
static func _tone(out: PackedFloat32Array, f: float, secs: float, amp: float, k: float, rng: RandomNumberGenerator, grit: float) -> void:
	for i: int in int(secs * RATE):
		var t: float = float(i) / RATE
		out.append((sin(TAU * f * t) + grit * rng.randf_range(-1.0, 1.0)) * amp * exp(-k * t))


## Noise with an envelope: shape 0 = sharp attack, 1 = splash (attack then a long hiss), 2 = swell (a swish).
static func _noise(out: PackedFloat32Array, secs: float, amp: float, k: float, rng: RandomNumberGenerator, shape: int, delay: float) -> void:
	var n: int = int(secs * RATE)
	var start: int = out.size()
	_silence(out, delay)
	var lp: float = 0.0
	for i: int in n:
		var t: float = float(i) / RATE
		var env: float
		match shape:
			1:
				env = minf(1.0, t * 60.0) * exp(-k * t) * (0.6 + 0.4 * sin(TAU * 9.0 * t))
			2:
				env = sin(PI * t / secs)
			_:
				env = exp(-k * t)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.5 if shape == 1 else 0.8)
		var v: float = lp * amp * env
		var j: int = start + i
		if j < out.size():
			out[j] += v
		else:
			out.append(v)


## A bell: the fundamental plus two inharmonic partials, a fast attack and a long decay.
static func _bell(out: PackedFloat32Array, f: float, secs: float, amp: float) -> void:
	for i: int in int(secs * RATE):
		var t: float = float(i) / RATE
		var env: float = minf(1.0, t * 400.0) * exp(-5.0 * t)
		out.append((sin(TAU * f * t) + 0.45 * sin(TAU * f * 2.76 * t) + 0.2 * sin(TAU * f * 5.4 * t)) * amp * 0.6 * env)


## A pea whistle: a high tone warbling at about 28 Hz.
static func _trill(out: PackedFloat32Array, f: float, secs: float, amp: float, rng: RandomNumberGenerator) -> void:
	var ph: float = 0.0
	for i: int in int(secs * RATE):
		var t: float = float(i) / RATE
		var ff: float = f * (1.0 + 0.06 * sin(TAU * 28.0 * t))
		ph += TAU * ff / RATE
		var env: float = minf(1.0, t * 80.0) * minf(1.0, (secs - t) * 60.0)
		out.append((sin(ph) + 0.05 * rng.randf_range(-1.0, 1.0)) * amp * env)


## A buzzy voice (the horn, the bark, the burp): the fundamental and two harmonics, a soft edge each side.
static func _buzz(out: PackedFloat32Array, f: float, secs: float, amp: float) -> void:
	var ph: float = 0.0
	for i: int in int(secs * RATE):
		var t: float = float(i) / RATE
		ph += TAU * f * (1.0 + 0.03 * sin(TAU * 7.0 * t)) / RATE
		var env: float = minf(1.0, t * 120.0) * minf(1.0, (secs - t) * 40.0)
		out.append((sin(ph) + 0.5 * sin(2.0 * ph) + 0.3 * sin(3.0 * ph)) * amp * 0.55 * env)


## A drill or a shaking motor: low-passed noise chopped at 32 Hz.
static func _drill(out: PackedFloat32Array, secs: float, rng: RandomNumberGenerator) -> void:
	var lp: float = 0.0
	for i: int in int(secs * RATE):
		var t: float = float(i) / RATE
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.35)
		var env: float = minf(1.0, t * 30.0) * minf(1.0, (secs - t) * 20.0) * (0.55 + 0.45 * sin(TAU * 32.0 * t))
		out.append(lp * 0.6 * env)


static func _sweep(out: PackedFloat32Array, f0: float, f1: float, secs: float, amp: float) -> void:
	var ph: float = 0.0
	for i: int in int(secs * RATE):
		var u: float = float(i) / (secs * RATE)
		ph += TAU * lerpf(f0, f1, u * u) / RATE
		out.append(sin(ph) * amp * minf(1.0, u * 30.0) * minf(1.0, (1.0 - u) * 10.0))
