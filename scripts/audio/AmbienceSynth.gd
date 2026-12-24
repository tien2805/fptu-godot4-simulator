# File: res://scripts/audio/AmbienceSynth.gd
# The synthesized sound effects of the city (Wave 10 stream sound2, spec 2026-11-17-waves-8-9-master-design.md 15.5 and
# 15.7). Sound effects only: animal calls, insects, water, a room's hum, a speaker squeal, a school drum. Nothing here
# plays notes or a tune (the owner's rule: music is never made in code; the karaoke, the radio and the neighbour's radio
# play only the owner's files).
#   beds (looping, seamless):  crickets, cicadas, birds, water, frogs, room
#   one-shots:                 gecko, rooster, squeal, school_drum, far_dog
#   build(names) -> {name: AudioStreamWAV}   pure (no scene tree, no shared state): runs on a WorkerThreadPool task
#   fx_bus(name, effects)                     an effect bus under the World bus (created once; main thread)
# Recipes follow the table of spec 15.5: crickets are a 4.5 kHz sine in three-pulse chirps at 20 Hz with random gaps;
# cicadas noise band-passed at 4 to 6 kHz, amplitude-modulated at 120 to 180 Hz, swelling over 6 to 10 s, two detuned
# voices; birds short sweeps between 2 and 5 kHz in random groups over quiet air; the canal lapping water (low-passed
# noise under a slow irregular swell) and frogs in call and answer (300 to 600 Hz pulses through a formant).
class_name AmbienceSynth
extends RefCounted

const SR: int = 22050
const BEDS: Array[String] = ["crickets", "cicadas", "birds", "water", "frogs", "room", "rain"]
const SHOTS: Array[String] = ["gecko", "rooster", "squeal", "school_drum", "far_dog"]
## Loop lengths (s) of the beds.
const BED_S: Dictionary = {"crickets": 6.0, "cicadas": 8.0, "birds": 8.0, "water": 6.0, "frogs": 8.0, "room": 4.0, "rain": 6.0}
const XFADE_S: float = 0.35


## Wave 11 (spec 15.9): the rate a cue is synthesized at (the cicadas live in the top octave).
static func cue_rate(nm: String) -> int:
	return CineAudio.SR_HI if nm == "cicadas" else SR


## Every named cue as a stream (beds loop). Pure: safe on a worker thread.
static func build(names: Array) -> Dictionary:
	var out: Dictionary = {}
	for v: Variant in names:
		var nm: String = String(v)
		var buf: PackedFloat32Array = samples(nm)
		if buf.is_empty():
			continue
		var w: AudioStreamWAV = CineAudio._to_wav(buf, cue_rate(nm))
		if nm in BEDS:
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = buf.size()
		if nm == "rain":
			w = _wide(buf)
		out[nm] = w
	return out


static func samples(nm: String) -> PackedFloat32Array:
	match nm:
		"crickets":
			return _loopify(_crickets(BED_S["crickets"]))
		"cicadas":
			return _loopify(_cicadas(BED_S["cicadas"]), cue_rate(nm))
		"birds":
			return _loopify(_birds(BED_S["birds"]))
		"water":
			return _loopify(_water(BED_S["water"]))
		"frogs":
			return _loopify(_frogs(BED_S["frogs"]))
		"room":
			return _loopify(_room(BED_S["room"]))
		"rain":
			return _loopify(_rain(BED_S["rain"]))
		"gecko":
			return _gecko()
		"rooster":
			return _rooster()
		"squeal":
			return _squeal()
		"school_drum":
			return _school_drum()
		"far_dog":
			return _far_dog()
	return PackedFloat32Array()


# ---------------------------------------------------------------------------
# Beds
# ---------------------------------------------------------------------------
## Three-pulse chirps of a 4.5 kHz sine (pulses at 20 Hz), two crickets a little apart in pitch, random gaps.
static func _crickets(dur: float) -> PackedFloat32Array:
	var buf: PackedFloat32Array = _zeros(dur)
	var rng := _rng(5101)
	for voice: int in 2:
		var f: float = 4500.0 + 260.0 * float(voice)
		var t: float = rng.randf_range(0.0, 0.4)
		while t < dur - 0.2:
			for k: int in 3:
				_paste_wrap(buf, _sine_pulse(0.022, f, 0.32 - 0.1 * float(voice)), t + 0.05 * float(k))
			t += 0.15 + rng.randf_range(0.2, 0.75)
	return buf


## Noise band-passed 4 to 6 kHz, amplitude-modulated (the tymbal buzz), two detuned voices swelling out of phase. At
## SR_HI, each voice in its own band (4.6 and 5.4 kHz): the old one-pole pair leaked half of its hiss above 6 kHz.
static func _cicadas(dur: float) -> PackedFloat32Array:
	var sr: int = cue_rate("cicadas")
	var n: int = int(dur * sr)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := _rng(5202)
	var k1: float = 2.0 * sin(PI * 4600.0 / sr)
	var k2: float = 2.0 * sin(PI * 5400.0 / sr)
	var low1: float = 0.0
	var band1: float = 0.0
	var low2: float = 0.0
	var band2: float = 0.0
	for i: int in n:
		var t: float = float(i) / sr
		var x: float = rng.randf_range(-1.0, 1.0)
		band1 += k1 * (x - low1 - 0.22 * band1)
		low1 += k1 * band1
		band2 += k2 * (x - low2 - 0.22 * band2)
		low2 += k2 * band2
		var v1: float = (0.5 + 0.5 * sin(TAU * 150.0 * t)) * pow(sin(PI * t / dur), 2.0)
		var v2: float = (0.5 + 0.5 * sin(TAU * 137.0 * t + 1.3)) * pow(sin(PI * fmod(t / dur + 0.5, 1.0)), 2.0)
		buf[i] = band1 * v1 + 0.8 * band2 * v2
	return _norm(buf, 0.65)


## Groups of 2 to 5 short sweeps between 2 and 5 kHz over a very soft air.
static func _birds(dur: float) -> PackedFloat32Array:
	var buf: PackedFloat32Array = CineAudio._noise(dur, 0.012, 0.0, 5303, 0.92)
	var rng := _rng(5304)
	var t: float = rng.randf_range(0.1, 0.6)
	while t < dur - 0.4:
		var k: int = rng.randi_range(2, 5)
		var f0: float = rng.randf_range(2200.0, 4200.0)
		for j: int in k:
			var len_s: float = rng.randf_range(0.05, 0.11)
			var f1: float = clampf(f0 + rng.randf_range(-1500.0, 1500.0), 2000.0, 5000.0)
			_paste_wrap(buf, _sweep(len_s, f0, f1, 0.22), t)
			t += len_s + rng.randf_range(0.03, 0.09)
			f0 = f1
		t += rng.randf_range(0.6, 1.8)
	return buf


## Lapping water: low-passed noise under a slow, irregular swell, and a small plip now and then.
static func _water(dur: float) -> PackedFloat32Array:
	var n: int = int(dur * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := _rng(5405)
	var lp: float = 0.0
	var lp2: float = 0.0
	var a: float = exp(-TAU * 420.0 / SR)
	for i: int in n:
		var t: float = float(i) / SR
		lp = lerpf(rng.randf_range(-1.0, 1.0), lp, a)
		lp2 = lerpf(lp, lp2, a)
		# periods that fit the loop a whole number of times: no seam in the swell
		var sw: float = 0.55 + 0.25 * sin(TAU * 1.0 / dur * 5.0 * t) + 0.2 * sin(TAU * 1.0 / dur * 8.0 * t + 0.7)
		buf[i] = lp2 * 3.0 * sw
	var t2: float = 0.4
	while t2 < dur - 0.2:
		_paste_wrap(buf, _sweep(0.05, rng.randf_range(700.0, 1050.0), rng.randf_range(1100.0, 1400.0), 0.12), t2)
		t2 += rng.randf_range(0.7, 1.6)
	return _norm(buf, 0.45)


## Rain (Wave 11, spec 15.9): the sprinklers' recipe (SwordAudio "rain": a hiss and a dull patter), wider and softer: the
## hiss without its sharp top, a low wash under it, and drops on roofs and leaves close by.
static func _rain(dur: float) -> PackedFloat32Array:
	var n: int = int(dur * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := _rng(5707)
	var hiss: float = 0.0
	var soft: float = 0.0
	var wash: float = 0.0
	for i: int in n:
		var x: float = rng.randf_range(-1.0, 1.0)
		hiss = lerpf(x, hiss, 0.55)
		soft = lerpf(hiss, soft, 0.45)
		wash = lerpf(rng.randf_range(-1.0, 1.0), wash, 0.92)
		buf[i] = soft * 0.34 + wash * 0.4
	var t: float = 0.0
	while t < dur - 0.05:
		var f: float = rng.randf_range(900.0, 2600.0)
		_paste_wrap(buf, CineAudio._tone(0.022, f, f * 0.7, rng.randf_range(0.03, 0.13), 160.0), t)
		t += rng.randf_range(0.008, 0.045)
	return _norm(buf, 0.45)


## A mono loop as a stereo one: the right ear hears the same loop from its middle on, so the two sides never match and the
## sound stands around the player instead of in front (no more synthesis, and the seam stays where it was).
static func _wide(buf: PackedFloat32Array) -> AudioStreamWAV:
	var n: int = buf.size()
	var lr := PackedFloat32Array()
	lr.resize(n * 2)
	for i: int in n:
		lr[i * 2] = buf[i]
		lr[i * 2 + 1] = buf[(i + n / 2) % n]
	var w: AudioStreamWAV = CineAudio._to_wav(lr)
	w.stereo = true
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	return w


## Two frogs in call and answer: short croaks of pulses (a 350 Hz and a 520 Hz voice) through a formant.
static func _frogs(dur: float) -> PackedFloat32Array:
	var buf: PackedFloat32Array = _zeros(dur)
	var rng := _rng(5506)
	var t: float = 0.2
	while t < dur - 1.0:
		var a: PackedFloat32Array = _croak(rng.randi_range(3, 5), 350.0, 900.0, rng.randi())
		_paste_wrap(buf, a, t)
		var ans: float = t + float(a.size()) / SR + rng.randf_range(0.15, 0.35)
		_paste_wrap(buf, _croak(rng.randi_range(2, 4), 520.0, 1300.0, rng.randi()), ans)
		t = ans + rng.randf_range(0.9, 1.8)
	return _norm(buf, 0.45)


## The room's quiet: low brown noise and a faint fridge hum (100 Hz fits the loop a whole number of times).
static func _room(dur: float) -> PackedFloat32Array:
	var n: int = int(dur * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := _rng(5607)
	var lp: float = 0.0
	var a: float = exp(-TAU * 160.0 / SR)
	for i: int in n:
		var t: float = float(i) / SR
		lp = lerpf(rng.randf_range(-1.0, 1.0), lp, a)
		buf[i] = lp * 2.4 + sin(TAU * 100.0 * t) * 0.03 + sin(TAU * 200.0 * t) * 0.012
	return _norm(buf, 0.3)


# ---------------------------------------------------------------------------
# One-shots
# ---------------------------------------------------------------------------
## "Tắc kè": a two-syllable croak repeated six times, slowing down and fading a little.
static func _gecko() -> PackedFloat32Array:
	var buf: PackedFloat32Array = _zeros(5.2)
	var t: float = 0.05
	var gap: float = 0.42
	for k: int in 6:
		var g: float = 1.0 - 0.08 * float(k)
		CineAudio._paste(buf, _croak(1, 820.0, 1800.0, 61 + k, 0.07), t, 0.9 * g)
		CineAudio._paste(buf, _croak(1, 560.0, 1200.0, 71 + k, 0.11), t + 0.14, 0.75 * g)
		t += 0.3 + gap
		gap *= 1.18
	return _norm(buf, 0.6)


## A rooster's crow in four parts (a short call, a rise, a held cry, a long falling tail): a raspy voiced tone with
## vibrato through a formant, one breath, no pitch steps of a scale.
static func _rooster() -> PackedFloat32Array:
	var parts: Array = [[0.16, 520.0, 610.0], [0.22, 600.0, 820.0], [0.34, 830.0, 790.0], [0.75, 760.0, 430.0]]
	var total: float = 0.0
	for p: Array in parts:
		total += float(p[0]) + 0.03
	var buf: PackedFloat32Array = _zeros(total + 0.2)
	var rng := _rng(5708)
	var t: float = 0.0
	var ph: float = 0.0
	for p2: Array in parts:
		var d: float = float(p2[0])
		var n: int = int(d * SR)
		var o: int = int(t * SR)
		var bp: Array = [0.0, 0.0]
		for i: int in n:
			var u: float = float(i) / float(n)
			var f: float = lerpf(float(p2[1]), float(p2[2]), u) * (1.0 + 0.025 * sin(TAU * 7.0 * float(i) / SR))
			ph += TAU * f / SR
			var saw: float = fmod(ph / TAU, 1.0) * 2.0 - 1.0
			var x: float = saw * 0.7 + rng.randf_range(-0.25, 0.25)
			var env: float = minf(1.0, u * 12.0) * minf(1.0, (1.0 - u) * 6.0)
			if o + i < buf.size():
				buf[o + i] += _reso(bp, x, 1500.0, 0.9) * env
		t += d + 0.03
	return _norm(buf, 0.6)


## Speaker feedback: a sine near 3 kHz drifting and swelling for 0.9 s, cut off.
static func _squeal() -> PackedFloat32Array:
	var n: int = int(0.9 * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph: float = 0.0
	for i: int in n:
		var u: float = float(i) / float(n)
		ph += TAU * (2900.0 + 240.0 * u + 30.0 * sin(TAU * 5.0 * u)) / SR
		buf[i] = sin(ph) * minf(1.0, u * 1.6) * minf(1.0, (1.0 - u) * 25.0) * 0.5
	return buf


## The school drum ("trống trường"): three slow hits and a roll that speeds up and dies away, one big low drum.
static func _school_drum() -> PackedFloat32Array:
	var buf: PackedFloat32Array = _zeros(4.0)
	for k: int in 3:
		CineAudio._paste(buf, _drum_hit(1.0, 30 + k), 0.75 * float(k), 1.0)
	var t: float = 2.3
	var gap: float = 0.16
	var g: float = 0.7
	while t < 3.6:
		CineAudio._paste(buf, _drum_hit(g, 40 + int(t * 10.0)), t, 1.0)
		t += gap
		gap = maxf(0.07, gap * 0.85)
		g *= 0.93
	return _norm(buf, 0.8)


## A far dog: the mission bark, low-passed and softer (two "gâu" far off).
static func _far_dog() -> PackedFloat32Array:
	var data: PackedByteArray = MissionSfx._bark()   # the pure recipe (MissionSfx.stream keeps a main-thread cache)
	var buf := PackedFloat32Array()
	buf.resize(data.size() / 2)
	var lp: float = 0.0
	var a: float = exp(-TAU * 900.0 / SR)
	for i: int in buf.size():
		lp = lerpf(float(data.decode_s16(i * 2)) / 32000.0, lp, a)
		buf[i] = lp * 0.8
	return buf


# ---------------------------------------------------------------------------
# Helpers (pure)
# ---------------------------------------------------------------------------
static func _rng(sd: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	return r


static func _zeros(dur: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(dur * SR))
	return b


## Pastes `v` at `at` seconds, wrapping past the end to the start (so a loop has no hole at its seam).
static func _paste_wrap(buf: PackedFloat32Array, v: PackedFloat32Array, at: float) -> void:
	var o: int = int(at * SR)
	var n: int = buf.size()
	for i: int in v.size():
		buf[(o + i) % n] += v[i]


## The bed's end cross-faded into its start (equal power) over XFADE_S, then trimmed: the loop point is seamless.
static func _loopify(buf: PackedFloat32Array, sr: int = SR) -> PackedFloat32Array:
	var x: int = int(XFADE_S * sr)
	var n: int = buf.size()
	if n < x * 3:
		return buf
	var out: PackedFloat32Array = buf.slice(0, n - x)
	for i: int in x:
		var u: float = float(i) / float(x)
		out[i] = out[i] * sin(u * PI * 0.5) + buf[n - x + i] * cos(u * PI * 0.5)
	return out


static func _sine_pulse(dur: float, f: float, amp: float) -> PackedFloat32Array:
	var n: int = int(dur * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	for i: int in n:
		var u: float = float(i) / float(n)
		out[i] = sin(TAU * f * float(i) / SR) * amp * sin(PI * u)
	return out


static func _sweep(dur: float, f0: float, f1: float, amp: float) -> PackedFloat32Array:
	var n: int = int(dur * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph: float = 0.0
	for i: int in n:
		var u: float = float(i) / float(n)
		ph += TAU * lerpf(f0, f1, u) / SR
		out[i] = (sin(ph) + 0.15 * sin(ph * 2.0)) * amp * sin(PI * u)
	return out


## A croak: `pulses` short bursts of a pulse train at f0 through a resonance at `formant` Hz.
static func _croak(pulses: int, f0: float, formant: float, sd: int, each: float = 0.045) -> PackedFloat32Array:
	var n_each: int = int(each * SR)
	var gap: int = int(0.025 * SR)
	var out := PackedFloat32Array()
	out.resize((n_each + gap) * pulses)
	var rng := _rng(sd)
	var bp: Array = [0.0, 0.0]
	var ph: float = 0.0
	for k: int in pulses:
		var o: int = k * (n_each + gap)
		for i: int in n_each:
			var u: float = float(i) / float(n_each)
			ph += TAU * f0 * (1.0 - 0.15 * u) / SR
			var x: float = (1.0 if fmod(ph / TAU, 1.0) < 0.3 else -0.3) + rng.randf_range(-0.15, 0.15)
			out[o + i] = _reso(bp, x * minf(1.0, u * 15.0) * (1.0 - u), formant, 0.94)
	return _norm(out, 0.7)


## One step of a two-pole resonator (state in `st`): a band-pass around f with pole radius r.
static func _reso(st: Array, x: float, f: float, r: float) -> float:
	var y: float = x * (1.0 - r) + 2.0 * r * cos(TAU * f / SR) * float(st[0]) - r * r * float(st[1])
	st[1] = st[0]
	st[0] = y
	return y


static func _drum_hit(g: float, sd: int) -> PackedFloat32Array:
	var n: int = int(0.6 * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng(sd)
	var ph: float = 0.0
	for i: int in n:
		var t: float = float(i) / SR
		ph += TAU * (62.0 + 40.0 * exp(-t * 20.0)) / SR
		out[i] = (sin(ph) * exp(-t * 6.5) * 0.9 + rng.randf_range(-1.0, 1.0) * exp(-t * 60.0) * 0.35) * g
	return out


static func _norm(x: PackedFloat32Array, peak: float) -> PackedFloat32Array:
	var m: float = 0.0
	for v: float in x:
		m = maxf(m, absf(v))
	if m > 0.000001:
		var k: float = peak / m
		for i: int in x.size():
			x[i] *= k
	return x


# ---------------------------------------------------------------------------
# Buses (main thread)
# ---------------------------------------------------------------------------
## An effect bus `nm` (created once with `effects`) that sends to the World bus (WeaponAudio.bus()). Returns its name.
static func fx_bus(nm: String, effects: Array) -> StringName:
	var idx: int = AudioServer.get_bus_index(nm)
	if idx < 0:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, nm)
		AudioServer.set_bus_send(idx, WeaponAudio.bus())
		for e: Variant in effects:
			if e is AudioEffect:
				AudioServer.add_bus_effect(idx, e)
	return StringName(nm)


## The megaphone's bus: band-passed 500 to 3 000 Hz with drive (spec 15.7).
static func loa_bus() -> StringName:
	var hp := AudioEffectHighPassFilter.new()
	hp.cutoff_hz = 500.0
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 3000.0
	var d := AudioEffectDistortion.new()
	d.mode = AudioEffectDistortion.MODE_OVERDRIVE
	d.drive = 0.45
	d.post_gain = -4.0
	return fx_bus("Loa", [hp, lp, d])


## The neighbour's small radio: a narrow band (700 to 2 800 Hz) and a little grit.
static func small_radio_bus() -> StringName:
	var hp := AudioEffectHighPassFilter.new()
	hp.cutoff_hz = 700.0
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 2800.0
	var d := AudioEffectDistortion.new()
	d.mode = AudioEffectDistortion.MODE_LOFI
	d.drive = 0.2
	return fx_bus("SmallRadio", [hp, lp, d])


## The karaoke speaker: an echo of 0.18 s with feedback 0.5 (spec 15.7).
static func karaoke_bus() -> StringName:
	var dl := AudioEffectDelay.new()
	dl.dry = 1.0
	dl.tap1_active = true
	dl.tap1_delay_ms = 180.0
	dl.tap1_level_db = -6.0
	dl.tap2_active = false
	dl.feedback_active = true
	dl.feedback_delay_ms = 180.0
	dl.feedback_level_db = linear_to_db(0.5)
	return fx_bus("Karaoke", [dl])
