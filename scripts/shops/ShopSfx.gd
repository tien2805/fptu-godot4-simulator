# File: res://scripts/shops/ShopSfx.gd
# The shops' sound effects (Wave 9 stream shops), synthesized in code (never music, never a file):
#   ting         a soft bell: a bus stop found (spec 12.3)
#   cash         a two-coin clink: a purchase
#   refuse       a short low buzz: a refused purchase
#   eat          a crunch: a bite at a stall
#   horn_truck   "Còi hơi xe tải": a loud two-tone air horn, no tune (spec 12.2)
#   horn_duck    "Còi vịt cao su": a rubber duck squeak
#   horn_train   "Còi tàu hỏa": two low notes, a chord, a slow fade
# ShopSfx.stream(cue) caches the AudioStreamWAV. play_ui(owner, cue) plays it on a non-positional player under `owner`
# (made once, reused). No autoload identifiers here.
class_name ShopSfx
extends RefCounted

const RATE: int = 22050
const CUES: Array[String] = ["ting", "cash", "refuse", "eat", "horn_truck", "horn_duck", "horn_train"]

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


## Plays cue on the owner's own UI player (created on first use, named "ShopSfx"). null when owner is not in the tree.
static func play_ui(owner: Node, cue: String, db: float = -4.0) -> AudioStreamPlayer:
	if owner == null or not is_instance_valid(owner) or not owner.is_inside_tree():
		return null
	var p: AudioStreamPlayer = owner.get_node_or_null("ShopSfx") as AudioStreamPlayer
	if p == null:
		p = AudioStreamPlayer.new()
		p.name = "ShopSfx"
		p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
		owner.add_child(p)
	p.stream = stream(cue)
	p.volume_db = db
	p.play()
	return p


static func _synth(cue: String) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(cue)
	match cue:
		"ting":
			_tone(out, 0.6, func(t: float) -> float:
				return (sin(TAU * 1568.0 * t) * 0.5 + sin(TAU * 2349.0 * t) * 0.25) * exp(-t * 6.0))
		"cash":
			_tone(out, 0.35, func(t: float) -> float:
				var a: float = sin(TAU * 2637.0 * t) * exp(-t * 18.0)
				var t2: float = t - 0.09
				var b: float = sin(TAU * 3136.0 * t2) * exp(-t2 * 16.0) if t2 > 0.0 else 0.0
				return (a + b) * 0.45)
		"refuse":
			_tone(out, 0.28, func(t: float) -> float:
				var sq: float = 1.0 if sin(TAU * 110.0 * t) > 0.0 else -1.0
				return sq * 0.22 * (1.0 - t / 0.28))
		"eat":
			for i: int in int(0.3 * RATE):
				var t: float = float(i) / float(RATE)
				var env: float = exp(-fmod(t, 0.1) * 40.0)
				out.append(rng.randf_range(-1.0, 1.0) * 0.35 * env)
		"horn_truck":
			_tone(out, 1.1, func(t: float) -> float:
				var env: float = minf(t / 0.04, 1.0) * (1.0 if t < 0.9 else (1.1 - t) / 0.2)
				var s1: float = _saw(t * 185.0) + _saw(t * 233.0) * 0.8
				return s1 * 0.22 * env)
		"horn_duck":
			_tone(out, 0.42, func(t: float) -> float:
				var f: float = 900.0 + 500.0 * sin(PI * t / 0.42)
				var ph: float = f * t
				var env: float = sin(PI * t / 0.42)
				return (_saw(ph) * 0.4 + sin(TAU * ph * 2.0) * 0.2) * env * 0.6)
		"horn_train":
			_tone(out, 1.8, func(t: float) -> float:
				var env: float = minf(t / 0.12, 1.0) * (1.0 if t < 1.3 else (1.8 - t) / 0.5)
				var s2: float = sin(TAU * 147.0 * t) + sin(TAU * 185.0 * t) * 0.8 + sin(TAU * 220.0 * t) * 0.6
				return (s2 + _saw(t * 147.0) * 0.3) * 0.2 * env)
	return out


static func _tone(out: PackedFloat32Array, secs: float, fn: Callable) -> void:
	var n: int = int(secs * RATE)
	for i: int in n:
		out.append(float(fn.call(float(i) / float(RATE))))


static func _saw(phase: float) -> float:
	return 2.0 * (phase - floorf(phase + 0.5))
