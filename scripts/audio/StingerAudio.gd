# File: res://scripts/audio/StingerAudio.gd
# The synthesized stingers of the systems that had no sound (Wave 8 stream sound, spec
# 2026-11-17-waves-8-9-master-design.md 15.4): the wanted stars, the officer's pea whistle, the big-choice confirm, the
# wheel ticks, the phone, the prank stamp and the card flip. Sound effects only (synthesized in code is allowed for
# effects, never for music). The story's own cues (toang_sting, record_scratch, sad_trombone, heartbeat, alarm_siren) stay
# in StoryAudio and are only played from here.
#   - warm() builds every cue on ONE worker task (and asks StoryAudio to warm the story cues it plays); stream(cue)
#     adopts it, and only synthesizes on the main thread when asked before the worker finished (each cue < 0.6 s);
#   - an owner file user://sfx/<cue>.ogg | .mp3 replaces a cue (WeaponAudio.owner_file);
#   - scare_db(cue): the startling ones are 6 dB softer while "Giảm hù dọa" is on;
#   - played: every cue played through note() (tests), the last LOG_MAX.
class_name StingerAudio
extends RefCounted

const SR: int = 22050
const CUES: Array[String] = ["star_up", "star_down", "whistle", "choice_confirm", "wheel_tick", "wheel_open", "wheel_close",
	"phone_open", "phone_close", "phone_tab", "phone_text", "stamp", "card_flip"]
## StoryAudio cues the stingers play (warmed with ours).
const STORY_CUES: Array[String] = ["toang_sting", "record_scratch", "sad_trombone", "heartbeat", "alarm_siren"]
## Startling: 6 dB softer with "Giảm hù dọa" (the StoryAudio horror cues get theirs from StoryAudio.cue_db).
const SCARY: Array[String] = ["whistle", "toang_sting", "record_scratch", "alarm_siren", "choice_confirm"]
const LOG_MAX: int = 64

static var _cache: Dictionary = {}
static var _task: int = -1
static var _box: Array = []
static var played: Array[String] = []


## Starts the synthesis once per run (ours on one worker task, the story cues on StoryAudio's).
static func warm() -> void:
	StoryAudio.warm(STORY_CUES)
	if not _cache.is_empty() or _task >= 0:
		return
	_box = [null]
	var box: Array = _box
	_task = WorkerThreadPool.add_task(func() -> void: box[0] = build_all(), false, "StingerAudio synth")


static func wait_warm() -> void:
	warm()
	_adopt(true)


static func _adopt(block: bool) -> void:
	if _task < 0:
		return
	if not block and not WorkerThreadPool.is_task_completed(_task):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	var built: Dictionary = _box[0] if _box[0] is Dictionary else {}
	for k: String in built.keys():
		if not _cache.has(k):
			_cache[k] = built[k]


## A cue's stream: the owner's file, else the synthesized one (cached). A StoryAudio cue comes from StoryAudio. Main
## thread only.
static func stream(cue: String) -> AudioStream:
	if StoryAudio.is_cue(cue):
		return StoryAudio.stream(cue)
	_adopt(false)
	if _cache.has(cue):
		return _cache[cue]
	var st: AudioStream = null
	var f: String = WeaponAudio.owner_file(cue)
	if f != "":
		st = CineAudio._load_file(f)
	if st == null:
		st = CineAudio._to_wav(synth_samples(cue), cue_rate(cue))
	_cache[cue] = st
	return st


static func scare_db(cue: String) -> float:
	var d: float = StoryAudio.cue_db(cue) if StoryAudio.is_cue(cue) else 0.0
	if cue in SCARY and StoryUtil.reduce_scares() and d == 0.0:
		d = StoryAudio.REDUCED_DB
	return d


## Records a played cue (tests read `played`).
static func note(cue: String) -> void:
	if played.size() >= LOG_MAX:
		played.pop_front()
	played.append(cue)


## Plays `cue` once on `player` (a pooled AudioStreamPlayer / 3D) at db + scare_db, pitch.
static func play_on(player: Node, cue: String, db: float = 0.0, pitch: float = 1.0) -> void:
	if player == null or not is_instance_valid(player):
		return
	var st: AudioStream = stream(cue)
	if st == null:
		return
	player.set(&"stream", st)
	player.set(&"volume_db", db + scare_db(cue))
	player.set(&"pitch_scale", pitch)
	player.call(&"play")
	note(cue)


## Every cue (pure, thread-safe: no scene tree, no shared state). Owner-overridden cues are skipped.
static func build_all() -> Dictionary:
	var out: Dictionary = {}
	for c: String in CUES:
		if WeaponAudio.owner_file(c) == "":
			out[c] = CineAudio._to_wav(synth_samples(c), cue_rate(c))
	return out


## Wave 11 (spec 15.9): the rate a cue is synthesized at (the whistle needs its top octave).
static func cue_rate(cue: String) -> int:
	return CineAudio.SR_HI if cue == "whistle" else SR


static func synth_samples(cue: String) -> PackedFloat32Array:
	match cue:
		"star_up":   # a rising two-note blip (played a step higher per star)
			return _two(988.0, 1319.0, 0.07)
		"star_down":   # a falling blip
			return _two(1319.0, 880.0, 0.09)
		"whistle":   # pea whistle "tuýt tuýt": 2.9 kHz with the pea's 35 Hz wobble, 8 % breath noise, two 0.18 s blasts
			var out := PackedFloat32Array()
			out.resize(int(0.5 * cue_rate(cue)))
			CineAudio._paste(out, _pea(0.18, 11), 0.0, 1.0, cue_rate(cue))
			CineAudio._paste(out, _pea(0.18, 12), 0.26, 1.0, cue_rate(cue))
			return out
		"choice_confirm":   # a heavy confirm: a low drop, a chord hit and a short noise slam
			return _norm(CineAudio._mix([CineAudio._tone(0.55, 70.0, 38.0, 0.9, 6.0), CineAudio._tone(0.4, 220.0, 218.0, 0.3, 8.0),
				CineAudio._tone(0.4, 330.0, 327.0, 0.22, 9.0), CineAudio._tone(0.4, 466.0, 462.0, 0.12, 10.0),
				CineAudio._noise(0.12, 0.5, 30.0, 41, 0.55)]), 0.85)
		"wheel_tick":   # a short click (the wheel plays it a step higher per segment)
			return _norm(CineAudio._mix([CineAudio._tone(0.025, 1800.0, 1700.0, 0.6, 180.0), CineAudio._noise(0.008, 0.25, 400.0, 42, 0.2)]), 0.7)
		"wheel_open":   # a soft rising whoosh
			return _norm(CineAudio._mix([CineAudio._tone(0.16, 380.0, 900.0, 0.25, 10.0), CineAudio._whoosh(0.16, 500.0, 1100.0, 2000.0, 1.0, 0.1, 43, 0.45)]), 0.42)
		"wheel_close":   # the same, falling
			return _norm(CineAudio._mix([CineAudio._tone(0.14, 900.0, 380.0, 0.25, 14.0), CineAudio._whoosh(0.14, 2000.0, 1000.0, 500.0, 1.0, 0.1, 44, 0.4)]), 0.42)
		"phone_open":
			return _two(1046.0, 1568.0, 0.05)
		"phone_close":
			return _two(1568.0, 1046.0, 0.05)
		"phone_tab":
			return _norm(CineAudio._tone(0.03, 2400.0, 2300.0, 0.5, 120.0), 0.55)
		"phone_text":   # three quick blips
			var t := PackedFloat32Array()
			t.resize(int(0.3 * SR))
			for i: int in 3:
				CineAudio._paste(t, CineAudio._tone(0.06, 1760.0, 1760.0, 0.5, 30.0), 0.09 * i, 1.0)
			return _norm(t, 0.6)
		"stamp":   # a rubber stamp: a dull thump and the slap of the pad
			return _norm(CineAudio._mix([CineAudio._tone(0.16, 110.0, 70.0, 0.9, 22.0), CineAudio._noise(0.05, 0.7, 70.0, 45, 0.35)]), 0.8)
		"card_flip":   # a card flicked over: two short paper ticks
			var c := PackedFloat32Array()
			c.resize(int(0.12 * SR))
			CineAudio._paste(c, CineAudio._noise(0.025, 0.6, 140.0, 46, 0.1), 0.0, 1.0)
			CineAudio._paste(c, CineAudio._noise(0.03, 0.5, 110.0, 47, 0.25), 0.05, 1.0)
			return _norm(c, 0.6)
	return CineAudio._tone(0.05, 880.0, 880.0, 0.3, 40.0)


static func _two(f0: float, f1: float, each: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int((each * 2.0 + 0.06) * SR))
	for i: int in 2:
		var f: float = f0 if i == 0 else f1
		CineAudio._paste(out, CineAudio._mix([CineAudio._tone(each + 0.04, f, f, 0.5, 18.0), CineAudio._tone(each + 0.04, f * 2.0, f * 2.0, 0.12, 30.0)]), each * i, 1.0)
	return _norm(out, 0.6)


## One whistle blast (at SR_HI): the pea modulates the pitch and the level at 35 Hz, with its first overtones and a little
## breath.
static func _pea(dur: float, sd: int) -> PackedFloat32Array:
	var sr: int = CineAudio.SR_HI
	var n: int = int(dur * sr)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var ph: float = 0.0
	for i: int in n:
		var t: float = float(i) / sr
		var wob: float = sin(TAU * 35.0 * t)
		ph += TAU * (2900.0 + 140.0 * wob) / sr
		var env: float = minf(1.0, t / 0.012) * minf(1.0, (dur - t) / 0.02)
		out[i] = ((sin(ph) + 0.16 * sin(2.0 * ph) + 0.07 * sin(3.0 * ph)) * (0.8 + 0.2 * wob) * 0.86 + rng.randf_range(-1.0, 1.0) * 0.08) * env * 0.7
	return out


static func _norm(x: PackedFloat32Array, peak: float) -> PackedFloat32Array:
	var m: float = 0.0
	for v: float in x:
		m = maxf(m, absf(v))
	if m > 0.000001:
		var g: float = peak / m
		for i: int in x.size():
			x[i] *= g
	return x


# ---------------------------------------------------------------------------
# Helpers for the hosts that play their own stingers (StoryFail, StoryChoice)
# ---------------------------------------------------------------------------
## A one-shot cue on its own player under the root (PROCESS_MODE_ALWAYS, freed when it ends): it outlives its caller.
static func one_shot(from: Node, cue: String, db: float = 0.0, bus: StringName = &"SFX") -> AudioStreamPlayer:
	if from == null or not from.is_inside_tree():
		return null
	var p := AudioStreamPlayer.new()
	p.bus = bus if AudioServer.get_bus_index(bus) >= 0 else &"Master"
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.finished.connect(p.queue_free)
	from.get_tree().root.add_child(p)
	play_on(p, cue, db)
	return p


## A looping cue (a StoryAudio LOOPS cue such as "heartbeat") on a new child of `parent`; it ends with the parent.
static func loop_on(parent: Node, cue: String, db: float = 0.0, bus: StringName = &"SFX") -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = "Stinger_" + cue
	p.bus = bus if AudioServer.get_bus_index(bus) >= 0 else &"Master"
	parent.add_child(p)
	play_on(p, cue, db)
	return p


## The music duck of one owner (db <= 0; 0 releases it): MusicDirector.duck_request / duck_release (faded) on GameFX's
## director, found in the tree (no compile-time dependency); GameFX.set_music_duck when there is no director.
static func duck(from: Node, key: String, db: float, fade_in: float = 0.25, fade_out: float = 0.6) -> void:
	if from == null or not from.is_inside_tree():
		return
	var fx: Node = from.get_tree().root.get_node_or_null(^"GameFX")
	if fx == null:
		return
	var md: Variant = fx.get(&"music")
	if md is MusicDirector:
		if db < 0.0:
			(md as MusicDirector).duck_request(key, db, fade_in)
		else:
			(md as MusicDirector).duck_release(key, fade_out)
	elif fx.has_method(&"set_music_duck"):
		fx.call(&"set_music_duck", key, db)
