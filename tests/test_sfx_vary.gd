# File: res://tests/test_sfx_vary.gd
# Headless test of SfxVary (Wave 8 stream sound, spec 15.1): the pitch and level ranges per cue class, no pitch step twice
# in a row, a seeded (deterministic) sequence, the thud combo ladder of the Impact clock (one semitone per hit, four at
# most, a gap starts over, the finisher an octave down), the three variants of the six most repeated cues (variant 0 is
# the old cue byte for byte, the others differ, round-robin), an owner override keeps its file, a pooled player never
# keeps a stale pitch, the five pool functions call it, and the cost of one call.
# Run:  bash tools/gdtest.sh tests/test_sfx_vary.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const POOL_FILES: Array[String] = ["res://scripts/combat/Impact.gd", "res://scripts/combat/PlayerCombat.gd",
	"res://scripts/combat/guns/GunFight.gd", "res://scripts/weapons/WeaponDirector.gd", "res://scripts/combat/bike/BikeChase.gd"]

var fails: Array[String] = []
var sfx0: String = ""


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _semis(p: float) -> float:
	return 12.0 * log(p) / log(2.0)


func _initialize() -> void:
	print("== test_sfx_vary")
	sfx0 = WeaponAudio.sfx_dir
	WeaponAudio.sfx_dir = TmpUser.dir("no_sfx")
	_ranges()
	_determinism()
	_ladder()
	_variants()
	_override()
	_stale_and_calls()
	_cost()
	WeaponAudio.sfx_dir = sfx0
	SfxVary.reset(SfxVary.SEED, true)
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS test_sfx_vary")
		quit(0)
	else:
		print("FAILED test_sfx_vary: %d" % fails.size())
		quit(1)


func _ranges() -> void:
	SfxVary.reset(7)
	var p := AudioStreamPlayer3D.new()
	for cue: String in ["punch", "swish", "shot_pistol", "shot_shotgun", "keng", "parry_ring", "hit_tick", "reload", "horn"]:
		var cls: String = SfxVary.class_of(cue)
		var lo: float = 99.0
		var hi: float = -99.0
		var vlo: float = 99.0
		var vhi: float = -99.0
		var last: float = NAN
		var repeats: int = 0
		var steps: Dictionary = {}
		for i: int in 300:
			p.volume_db = -3.0
			p.pitch_scale = 1.0
			SfxVary.apply(p, cue)
			var s: float = _semis(p.pitch_scale)
			lo = minf(lo, s)
			hi = maxf(hi, s)
			vlo = minf(vlo, p.volume_db + 3.0)
			vhi = maxf(vhi, p.volume_db + 3.0)
			if not is_nan(last) and is_equal_approx(s, last):
				repeats += 1
			last = s
			steps[snappedf(s, 0.001)] = true
		var r: Array = SfxVary.RANGES.get(cls, [0.0, 0.0])
		var pr: float = float(r[0])
		var vr: float = float(r[1])
		_check(lo >= -pr - 1e-4 and hi <= pr + 1e-4, "%s (%s): pitch within +-%.1f st (%.2f .. %.2f)" % [cue, cls, pr, lo, hi])
		_check(vlo >= -vr - 1e-4 and vhi <= vr + 1e-4, "%s (%s): level within +-%.1f dB (%.2f .. %.2f)" % [cue, cls, vr, vlo, vhi])
		if cls == "none":
			_check(lo == 0.0 and hi == 0.0 and vlo == 0.0 and vhi == 0.0, "%s: no variation for class none" % cue)
		else:
			_check(repeats == 0, "%s: never the same pitch twice in a row (%d repeats)" % [cue, repeats])
			_check(steps.size() == SfxVary.STEPS, "%s: every pitch step is used (%d of %d)" % [cue, steps.size(), SfxVary.STEPS])
			_check(hi - lo > pr, "%s: the range is really used (%.2f st wide)" % [cue, hi - lo])
	p.free()


func _seq(seed_v: int) -> PackedFloat32Array:
	SfxVary.reset(seed_v)
	var p := AudioStreamPlayer3D.new()
	var out := PackedFloat32Array()
	for i: int in 40:
		p.volume_db = 0.0
		SfxVary.apply(p, ["punch", "shot_pistol", "keng", "body"][i % 4])
		out.append(p.pitch_scale)
		out.append(p.volume_db)
	p.free()
	return out


func _determinism() -> void:
	var a: PackedFloat32Array = _seq(42)
	var b: PackedFloat32Array = _seq(42)
	var c: PackedFloat32Array = _seq(43)
	_check(a == b, "the same seed gives the same sequence")
	_check(a != c, "another seed gives another sequence")


func _ladder() -> void:
	SfxVary.reset(3)
	var clock := Impact.new()
	var p := AudioStreamPlayer3D.new()
	clock.add_child(p)
	var fin_db: float = 2.0
	for e: Array in Impact.TIERS["finisher"]["cues"]:
		if String(e[0]) == "thud":
			fin_db = float(e[1])
	var heavy_db: float = 0.0
	var t: int = 10000
	var got: Array[float] = []
	for i: int in 6:
		SfxVary.test_now_ms = t
		p.volume_db = heavy_db
		SfxVary.apply(p, "thud")
		got.append(_semis(p.pitch_scale))
		t += 300
	_check(absf(got[0]) < 1e-3, "ladder: the first thud of a combo at its own pitch (%.2f)" % got[0])
	var ok_steps: bool = true
	for i2: int in range(1, 6):
		var want: float = float(mini(i2, SfxVary.COMBO_MAX))
		if absf(got[i2] - want) > 1e-3:
			ok_steps = false
	_check(ok_steps, "ladder: one semitone per hit, four at most (%s)" % str(got))
	t += 2000
	SfxVary.test_now_ms = t
	p.volume_db = heavy_db
	SfxVary.apply(p, "thud")
	_check(absf(_semis(p.pitch_scale)) < 1e-3, "ladder: a gap of %.1f s starts it over" % SfxVary.COMBO_GAP_S)
	t += 300
	SfxVary.test_now_ms = t
	p.volume_db = fin_db
	SfxVary.apply(p, "thud")
	_check(is_equal_approx(p.pitch_scale, 0.5), "ladder: the finisher's thud drops an octave (%.3f)" % p.pitch_scale)
	t += 300
	SfxVary.test_now_ms = t
	p.volume_db = heavy_db
	SfxVary.apply(p, "thud")
	_check(absf(_semis(p.pitch_scale)) < 1e-3, "ladder: the hit after a finisher starts over")
	var loose := AudioStreamPlayer3D.new()   # a thud outside the Impact clock is varied like any impact
	var seen: Dictionary = {}
	for i3: int in 20:
		SfxVary.apply(loose, "thud")
		seen[snappedf(loose.pitch_scale, 0.001)] = true
	_check(seen.size() > 3, "a thud outside the clock gets the random impact pitch (%d values)" % seen.size())
	SfxVary.test_now_ms = -1
	loose.free()
	clock.free()


func _variants() -> void:
	SfxVary.reset(SfxVary.SEED, true)
	SfxVary.warm()
	SfxVary.wait_warm()
	for cue: String in SfxVary.VARIANT_CUES:
		var base: AudioStreamWAV = _base_synth(cue)
		var v0: AudioStreamWAV = SfxVary.synth_variant(cue, 0)
		var v1: AudioStreamWAV = SfxVary.synth_variant(cue, 1)
		var v2: AudioStreamWAV = SfxVary.synth_variant(cue, 2)
		_check(v0.data == base.data, "%s: variant 0 is the old cue, byte for byte" % cue)
		_check(v1.data != base.data and v2.data != base.data and v1.data != v2.data, "%s: variants 1 and 2 differ from it and from each other" % cue)
		_check(absf(v1.get_length() - base.get_length()) < 0.02 and absf(v2.get_length() - base.get_length()) < 0.02, "%s: variants keep the length" % cue)
		_check(SfxVary.has_variants(cue), "%s: the variants were built on the worker" % cue)
		var p := AudioStreamPlayer3D.new()
		var streams: Array = []
		for i: int in 6:
			p.stream = base
			p.volume_db = 0.0
			SfxVary.apply(p, cue)
			streams.append(p.stream)
		_check(streams[0] == base and streams[1] != base and streams[2] != base and streams[1] != streams[2]
			and streams[3] == base and streams[4] == streams[1] and streams[5] == streams[2], "%s: three variants round-robin" % cue)
		p.free()


func _base_synth(cue: String) -> AudioStreamWAV:
	if ImpactAudio.is_cue(cue):
		return ImpactAudio.synth(cue)
	if SwordAudio.is_cue(cue):
		return SwordAudio.synth(cue)
	return WeaponAudio.synth(cue)


func _override() -> void:
	var d: String = TmpUser.dir("owner_sfx")
	var f := FileAccess.open(d + "punch.ogg", FileAccess.WRITE)   # only its existence matters here
	f.store_8(0)
	f.close()
	WeaponAudio.sfx_dir = d
	SfxVary.reset(SfxVary.SEED, true)
	SfxVary.warm()
	SfxVary.wait_warm()
	_check(not SfxVary.has_variants("punch"), "an owner override of punch: no variants built")
	_check(SfxVary.has_variants("thud"), "the other cues still get their variants")
	var own := AudioStreamWAV.new()
	var p := AudioStreamPlayer3D.new()
	var kept: bool = true
	var pitches: Dictionary = {}
	for i: int in 9:
		p.stream = own
		SfxVary.apply(p, "punch")
		kept = kept and p.stream == own
		pitches[snappedf(p.pitch_scale, 0.001)] = true
	_check(kept, "the owner's file is never swapped out")
	_check(pitches.size() > 2, "the owner's file still varies in pitch")
	p.free()
	WeaponAudio.sfx_dir = TmpUser.dir("no_sfx")
	SfxVary.reset(SfxVary.SEED, true)


func _stale_and_calls() -> void:
	SfxVary.reset(5)
	var p := AudioStreamPlayer3D.new()
	SfxVary.apply(p, "punch")
	SfxVary.apply(p, "punch")
	_check(not is_equal_approx(p.pitch_scale, 1.0), "punch got a varied pitch")
	SfxVary.apply(p, "hit_tick")
	_check(p.pitch_scale == 1.0, "the next cue (class none) on the same player plays at 1.0, not the stale pitch")
	SfxVary.apply(p, "horn", 1.3)
	_check(is_equal_approx(p.pitch_scale, 1.3), "a pitch asked by the pool (BikeChase) passes through for class none")
	for i: int in 12:
		SfxVary.apply(p, "shot_pistol", 0.5)
		_check(absf(_semis(p.pitch_scale / 0.5)) <= 0.7 + 1e-4, "a varied cue multiplies the asked pitch")
	p.free()
	for path: String in POOL_FILES:
		var src: String = FileAccess.get_file_as_string(path)
		_check(src.count("SfxVary.apply(") == 1, "%s calls SfxVary.apply once (%d)" % [path.get_file(), src.count("SfxVary.apply(")])


func _cost() -> void:
	SfxVary.reset(9)
	var p := AudioStreamPlayer3D.new()
	var cues: Array[String] = ["punch", "thud", "shot_pistol", "keng", "hit_tick"]
	var t0: int = Time.get_ticks_usec()
	for i: int in 5000:
		p.volume_db = 0.0
		SfxVary.apply(p, cues[i % 5])
	var us: float = float(Time.get_ticks_usec() - t0) / 5000.0
	print("  cost: %.2f us per apply" % us)
	_check(us < 50.0, "one apply costs under 50 us (%.2f)" % us)
	p.free()
