# File: res://scripts/MusicDirector.gd
# Background music from the owner's files only (spec H-D8, "tuyệt đối không xài nhạc code nữa"): every slot plays
# user://music/<slot>.ogg or .mp3 (local, never committed or exported), looping; a missing file means silence. There is
# no synthesis anywhere in this file.
# Two AudioStreamPlayers crossfade (CROSSFADE s) on the bus "MusicBed" (send -> "Music", so the settings volume applies),
# which carries one low-pass filter. Tension 0..1 maps to volume (tension_db) for every slot and, only for TENSION_SLOTS
# (stage 1 speed and near-miss chain, the capstone boss HP), to the low-pass cutoff (tension_cutoff); it never changes the
# notes. Wave 8: every slot plays at CineAudio.slot_gain_db (the levelling table to -14 LUFS plus SLOT_DB, the trims
# meant on purpose: mission_canteen -6 dB so Dolly's hum stays audible, the coffin dance and night_escape +3). duck(on): a replay with its
# own track fades the bed out (players keep running) and back in. RESUME_SLOTS (free roam) continue where they stopped.
# focus_muffle(on, owner) (bullet time, plan 2026-10-30-w3-shared.md; Wave 11: the pause menu too, each its own owner): the
# low-pass slides to MUFFLE_CUTOFF over MUFFLE_TIME real seconds and back to the tension cutoff once every owner released it
# (BulletTime reaches it as GameFX.music, guarded).
# GameFX creates one node at startup:  GameFX.music_play("stage1_race", 0.3) · GameFX.music_tension(0.7) · GameFX.music_stop()
# Loading (review I2): both OGG and MP3 are read and parsed whole (an 8-50 MB file is tens of ms or more), so streams live
# in a small static cache and warm(slots) loads them on WorkerThreadPool tasks ahead of time (FreeRoam warms both roam
# tracks, StoryRoam the next mission track, NightMusic the four night tracks). load_slot() takes the cached stream, waits
# for a pending task, and only reads on the main thread as a last resort (counted in main_thread_loads).
# Statics (NightMusic, tests): SLOTS / all_slots(), slot_file, load_slot, warm, is_warm, roam_slot(tod, mounted),
# tension_db, tension_cutoff.
# Wave 10 (stream sound2, spec 15.6): the bike radio. roam_slot(tod, mounted) asks the radio (BikeRadio registers itself
# in `radio`) before the roam track: a radio slot is "radio:<slot>" (the plain slot's owner file, gain and cache, its own
# resume point; "radio:radio/<station>/<file>" for the owner's radio folder), so a song heard on the radio never moves a
# mission's own playback. The roam and radio slots join the tension filter (tension_slot): the wanted heat drives them
# (calm a little dull and 4.5 dB down, mayhem bright and full). park_muffle(on): the parked-bike low-pass (MUFFLE_CUTOFF)
# while the rider walks away from the radio. OPTIONAL_SLOTS: owner slots outside the catalogue (roam_wanted).
class_name MusicDirector
extends Node

const BUS: String = "MusicBed"
const CROSSFADE: float = 1.2
const DUCK_TIME: float = 0.3
## Slots the MusicDirector plays (menu, free roam, stages, story missions).
const SLOTS: Array[String] = ["menu", "roam_day", "roam_night",
	"stage1_race", "stage2_parking", "stage3_classroom", "stage4_vovinam", "stage5_canteen", "stage6_capstone", "stage_extra_exam",
	"mission_stakeout", "mission_chase", "mission_fight", "mission_canteen", "mission_corridor",
	# Phase C (spec C-D11): missions, bosses and the coffin-dance meme of Days 2, 3 and 5
	"mission_bike_chase", "boss_d2", "mission_sneak", "mission_gunfight", "meme_coffin_dance", "boss_d3", "mission_basement",
	"mission_gunfight_d5", "mission_typing", "boss_d5",
	# Day 2 "Tokyo Drift" (spec 2026-10-27 D2X-3): the chase's wave 3 after the Sói Xám cameo (else the chase track goes on)
	"mission_bike_chase_b",
	# Day 2 Tokyo Drift (plan 2026-10-27-d2x-drift.md): the drift duel with Sói Xám
	"race_d2_drift",
	# Wave 3 (plan 2026-10-30-w3-shared.md): the Day 3 mannequin-challenge meme, the Day 5 burning-server typing
	"meme_mannequin", "mission_fire_hack",
	# Phase D Day 6 (plan 2026-11-01-w4-day6.md): the shift behind the Trà Sữa Lọ counter, the speedboat chase
	"mission_shop", "mission_boat",
	# w4-endings (plan 2026-11-01-w4-endings.md T5): the free-roam side activities (night races, delivery runs)
	"side_drift", "side_delivery",
	# Phase D Day 7 (w4-day7): the Lọ Academy tower floors and the final boss
	"mission_tower", "boss_d7"]
## Night Building tracks (NightMusic).
const NIGHT_SLOTS: Array[String] = ["night_stealth", "night_tense", "night_chase", "night_escape"]
## Short replays (CineReplay through StoryStage.play_replay; they have no timeline file).
const REPLAY_SLOTS: Array[String] = ["seg_d0_race", "seg_d0_exam", "seg_d1_chase", "seg_d4_escape",
	"seg_d2_chase", "seg_d3_gunfight", "seg_d3_crates", "seg_d5_gunfight", "seg_d5_hack", "seg_d6_infiltrate",
	"seg_d7_floors", "seg_d7_phase1"]   # Day 7 (w4-day7)
## Slots whose tension also drives the low-pass (the others play with the filter open).
const TENSION_SLOTS: Array[String] = ["stage1_race", "stage6_capstone", "roam_day", "roam_night", "roam_wanted"]
## Wave 10: optional owner slots that are not in the catalogue (a missing file is the plain roam track, not silence).
const OPTIONAL_SLOTS: Array[String] = ["roam_wanted", "d7_lift"]
## Wave 10: the prefix of the bike radio's slots ("radio:<slot>").
const RADIO_PREFIX: String = "radio:"
## Radio songs within this many seconds of their end start over instead of resuming.
const RADIO_TAIL_S: float = 10.0
## Fixed per-slot trims in dB, on top of the levelling gain (CineAudio.slot_gain_db adds them): Dolly's hum stays audible
## over the canteen track; the coffin dance and the Night Building escape are loud on purpose (spec 15.2, the jokes).
const SLOT_DB: Dictionary = {"mission_canteen": -6.0, "meme_coffin_dance": 3.0, "night_escape": 3.0}
## Slots that resume where they stopped instead of restarting from 0:00.
const RESUME_SLOTS: Array[String] = ["roam_day", "roam_night"]
const TENSION_DB_MIN: float = -4.5
const CUTOFF_MIN: float = 5000.0
const CUTOFF_OPEN: float = 20000.0
const CUTOFF_OPEN_AT: float = 0.6
const CACHE_MAX: int = 8
## Bullet time (W-1): focus_muffle(true) pulls the bed's low-pass down to this cutoff over MUFFLE_TIME real seconds.
const MUFFLE_CUTOFF: float = 900.0
const MUFFLE_TIME: float = 0.15
## Wave 8 (spec 15.8): the voice side-chain on MusicBed (a gentle dip under the blips).
const VOICE_BUS: String = "Voice"
const SIDECHAIN_THRESHOLD_DB: float = -26.0
const SIDECHAIN_RATIO: float = 2.0
const SIDECHAIN_ATTACK_US: float = 2000.0
const SIDECHAIN_RELEASE_MS: float = 300.0

## Tests only: slot -> AudioStream used instead of the owner's file (no cache; also read by CineAudio.load_music).
static var test_streams: Dictionary = {}
## Tests only: Callable(slot) -> AudioStream standing in for the file reader (goes through the cache and warm()).
static var test_loader: Callable = Callable()
## Loads done on the main thread inside load_slot (a warmed slot never adds one).
static var main_thread_loads: int = 0
static var _cache: Dictionary = {}     # slot -> AudioStream (looping), insertion order = age
static var _pending: Dictionary = {}   # slot -> {task, box}
static var _resume: Dictionary = {}    # slot -> playback position (s) for RESUME_SLOTS
## Wave 10: the bike radio (a BikeRadio with slot_for(tod, mounted) -> String, "" = no say), registered by it.
static var radio: Object = null

var slot: String = ""            # requested slot ("" = stopped); kept while it fades out
var target_gain: float = 0.0     # 1 while a slot plays, 0 after stop()
var tension: float = 0.0
var fade_time: float = CROSSFADE
var players: Array[AudioStreamPlayer] = []
var gains := PackedFloat32Array([0.0, 0.0])   # crossfade gain per player (linear)
var goals := PackedFloat32Array([0.0, 0.0])
var player_slots: Array[String] = ["", ""]    # slot each player holds
var cur: int = 0                 # index of the incoming / current player
var duck_gain: float = 1.0
var duck_target: float = 1.0
var _duck_time: float = DUCK_TIME
var _tension_cur: float = 0.0
var _filter: AudioEffectLowPassFilter
var _cutoff_set: float = -1.0
var muffle: float = 0.0          # 0 = the tension cutoff, 1 = MUFFLE_CUTOFF (bullet time)
var muffle_target: float = 0.0
## Wave 11 (spec 15.8): who asks for the muffle ("focus" = bullet time, "pause" = the pause menu): it holds while any does.
var muffle_owners: Dictionary = {}
## Wave 10: the parked-bike low-pass (0 off .. 1 at MUFFLE_CUTOFF), slid like the muffle.
var park: float = 0.0
var park_target: float = 0.0
## Wave 8: duck_request owners -> [target dB, current dB, dB per real second], applied as GameFX music ducks.
var duck_requests: Dictionary = {}


# ---------------------------------------------------------------------------
# Slots
# ---------------------------------------------------------------------------
## Every music slot of the game: the MusicDirector ones, the night tracks, the cinematic timelines, the short replays.
static func all_slots() -> PackedStringArray:
	var out: PackedStringArray = []
	for s: String in SLOTS + NIGHT_SLOTS:
		out.append(s)
	for s2: String in CineTimeline.slots():
		var tl: CineTimeline = CineTimeline.load_slot(s2)
		var ms: String = tl.music_slot if tl and tl.music_slot != "" else s2
		if not out.has(ms):
			out.append(ms)
	for s3: String in REPLAY_SLOTS:
		if not out.has(s3):
			out.append(s3)
	return out


## The owner's file for a slot (user://music/<slot>.ogg, then .mp3, then CineAudio.SLOT_FALLBACK), "" = silence.
static func slot_file(s: String) -> String:
	return CineAudio.music_file(src_slot(s))   # Wave 10: a radio slot uses its plain slot's file


## The slot's looping stream (null = silence), from the cache / a pending warm task, else read now on the main thread.
static func load_slot(s: String) -> AudioStream:
	if test_streams.has(s):
		return test_streams[s]
	s = src_slot(s)
	if test_streams.has(s):
		return test_streams[s]
	poll()
	if _pending.has(s):
		_adopt(s, true)
	if _cache.has(s):
		var st: AudioStream = _cache[s]
		_cache.erase(s)
		_cache[s] = st   # most recently used goes last
		return st
	if not test_loader.is_valid() and slot_file(s) == "":
		return null
	main_thread_loads += 1
	var st2: AudioStream = _read(s)
	if st2:
		_store(s, st2)
	return st2


## Starts a WorkerThreadPool task per slot that is neither cached, pending nor without a file. Returns the tasks started.
static func warm(slots: Array) -> int:
	poll()
	var n: int = 0
	for v: Variant in slots:
		var s: String = src_slot(String(v))
		if s == "" or test_streams.has(s) or _cache.has(s) or _pending.has(s):
			continue
		if not test_loader.is_valid() and slot_file(s) == "":
			continue
		var box: Array = [null]
		_pending[s] = {"task": WorkerThreadPool.add_task(_warm_job(box, s, test_loader)), "box": box}
		n += 1
	return n


## true when the slot is cached (or has nothing to load).
static func is_warm(s: String) -> bool:
	s = src_slot(s)
	poll()
	return _cache.has(s) or test_streams.has(s) or (not _pending.has(s) and not test_loader.is_valid() and slot_file(s) == "")


## Adopts finished warm tasks (main thread). Called by load_slot / warm and every MusicDirector frame.
static func poll() -> void:
	for s: String in _pending.keys():
		if WorkerThreadPool.is_task_completed(int((_pending[s] as Dictionary)["task"])):
			_adopt(s, false)


## Waits for every pending task (exit, tests) and empties the cache.
static func clear_cache() -> void:
	for s: String in _pending.keys():
		WorkerThreadPool.wait_for_task_completion(int((_pending[s] as Dictionary)["task"]))
	_pending.clear()
	_cache.clear()
	_resume.clear()


static func _warm_job(box: Array, s: String, loader: Callable) -> Callable:
	return func() -> void: box[0] = loader.call(s) if loader.is_valid() else _read_file(s)


static func _adopt(s: String, _waiting: bool) -> void:
	var t: Dictionary = _pending[s]
	WorkerThreadPool.wait_for_task_completion(int(t["task"]))
	_pending.erase(s)
	var st: AudioStream = (t["box"] as Array)[0]
	if st:
		_store(s, st)


static func _read(s: String) -> AudioStream:
	return test_loader.call(s) if test_loader.is_valid() else _read_file(s)


## Pure file read (worker-safe): the slot's file as a looping stream, or null.
static func _read_file(s: String) -> AudioStream:
	var p: String = CineAudio.music_file(s)
	if p == "":
		return null
	var st: AudioStream = CineAudio._load_file(p)
	if st and "loop" in st:
		st.set("loop", true)
	return st


static func _store(s: String, st: AudioStream) -> void:
	_cache[s] = st
	while _cache.size() > CACHE_MAX:
		_cache.erase(_cache.keys()[0])


## Free roam slot for a FreeRoam time-of-day preset: "night" -> roam_night, every other preset (sunset too) -> roam_day.
## Wave 10: `mounted` lets the bike radio answer first (a station's song, the parked bike's song, roam_wanted).
static func roam_slot(tod: String, mounted: bool = false) -> String:
	if radio != null and is_instance_valid(radio) and radio.has_method(&"slot_for"):
		var r: String = String(radio.call(&"slot_for", tod, mounted))
		if r != "":
			return r
	return "roam_night" if tod == "night" else "roam_day"   # GameFX.TOD_ALIASES never maps to or from "night"


## Wave 10: a bike radio slot ("radio:<slot>").
static func is_radio(s: String) -> bool:
	return s.begins_with(RADIO_PREFIX)


## The slot whose file, gain and cache a slot uses: the plain slot of a radio slot, else itself.
static func src_slot(s: String) -> String:
	return s.substr(RADIO_PREFIX.length()) if s.begins_with(RADIO_PREFIX) else s


## Slots whose tension also drives the low-pass: TENSION_SLOTS and every radio slot.
static func tension_slot(s: String) -> bool:
	return TENSION_SLOTS.has(s) or is_radio(s)


## Slots that resume where they stopped: RESUME_SLOTS and every radio slot (own resume point per radio slot).
static func resumes(s: String) -> bool:
	return RESUME_SLOTS.has(s) or is_radio(s)


## Tension -> volume offset (dB): TENSION_DB_MIN at 0, 0 dB at 1.
static func tension_db(t: float) -> float:
	return lerpf(TENSION_DB_MIN, 0.0, clampf(t, 0.0, 1.0))


## Tension -> low-pass cutoff (Hz): CUTOFF_MIN at 0, rising exponentially, fully open from CUTOFF_OPEN_AT.
static func tension_cutoff(t: float) -> float:
	var u: float = clampf(t / CUTOFF_OPEN_AT, 0.0, 1.0)
	return CUTOFF_MIN * pow(CUTOFF_OPEN / CUTOFF_MIN, u)


## The bus every bed track plays on (created on first use, sends to "Music" or "Master"). Wave 8: once the "Voice" bus
## exists (GameFX), a compressor side-chained to it sits after the low-pass, so a voice line dips the music a little.
static func ensure_bus() -> int:
	var idx: int = AudioServer.get_bus_index(BUS)
	if idx < 0:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, BUS)
		AudioServer.set_bus_send(idx, "Music" if AudioServer.get_bus_index("Music") >= 0 else "Master")
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = CUTOFF_OPEN
		AudioServer.add_bus_effect(idx, lp)
	if AudioServer.get_bus_index(VOICE_BUS) >= 0:
		var has_comp: bool = false
		for i: int in AudioServer.get_bus_effect_count(idx):
			has_comp = has_comp or AudioServer.get_bus_effect(idx, i) is AudioEffectCompressor
		if not has_comp:
			var c := AudioEffectCompressor.new()
			c.threshold = SIDECHAIN_THRESHOLD_DB
			c.ratio = SIDECHAIN_RATIO
			c.attack_us = SIDECHAIN_ATTACK_US
			c.release_ms = SIDECHAIN_RELEASE_MS
			c.sidechain = StringName(VOICE_BUS)
			AudioServer.add_bus_effect(idx, c)
	return idx


## Wave 8 (spec 15.8): the bus for ANY music player (the bed, a cinematic, a replay, a clip, the Night Building tracks):
## MusicBed, so the Music slider, the ducks, the bullet-time muffle and the voice side-chain reach all music alike.
static func bed_bus() -> StringName:
	ensure_bus()
	return StringName(BUS)


# ---------------------------------------------------------------------------
# Playback
# ---------------------------------------------------------------------------
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var idx: int = ensure_bus()
	for i: int in AudioServer.get_bus_effect_count(idx):
		if AudioServer.get_bus_effect(idx, i) is AudioEffectLowPassFilter:
			_filter = AudioServer.get_bus_effect(idx, i)
	for i2: int in 2:
		var p := AudioStreamPlayer.new()
		p.name = "Track%d" % i2
		p.bus = BUS
		p.volume_db = -80.0
		add_child(p)
		players.append(p)


func _exit_tree() -> void:
	for s: String in _pending.keys():
		WorkerThreadPool.wait_for_task_completion(int((_pending[s] as Dictionary)["task"]))
	_pending.clear()


## Crossfades to `s` (fade s). Same slot already playing: nothing; same slot fading out: it fades back in. No owner file:
## the current track fades out and the slot is silent. Both players busy (a switch inside a crossfade): the quieter one
## is reused, the louder keeps fading out (no hard cut).
func play(s: String, fade: float = CROSSFADE) -> void:
	if s == "":
		stop(true)
		return
	if players.is_empty():
		return
	fade_time = maxf(fade, 0.0)
	if s == slot and players[cur].playing:
		target_gain = 1.0
		goals[cur] = 1.0
		return
	if s == slot and target_gain > 0.0:
		return   # the silent slot (no file) is already "playing"
	slot = s
	target_gain = 1.0
	for i: int in 2:
		goals[i] = 0.0
	var st: AudioStream = load_slot(s)
	var nxt: int = 1 - cur
	if players[cur].playing:
		if players[nxt].playing and gains[nxt] > gains[cur]:
			_halt(cur)          # the incoming track barely started: reuse it, the older louder one keeps fading
		else:
			if players[nxt].playing:
				_halt(nxt)
			cur = nxt
	var p: AudioStreamPlayer = players[cur]
	_halt(cur)
	p.stream = st
	player_slots[cur] = s
	gains[cur] = 0.0
	if st:
		goals[cur] = 1.0
		if fade_time <= 0.0:
			gains[cur] = 1.0
		p.volume_db = -80.0 if fade_time > 0.0 else _slot_db(cur)   # never a blip at the reused player's old level
		var from: float = float(_resume.get(s, 0.0)) if resumes(s) else 0.0
		p.play(from if from < st.get_length() - (RADIO_TAIL_S if is_radio(s) else 1.0) else 0.0)
	if fade_time <= 0.0:
		for i2: int in 2:
			if i2 != cur:
				gains[i2] = 0.0
				_halt(i2)
	_apply_volumes()


func stop(fade: bool = true) -> void:
	target_gain = 0.0
	for i: int in 2:
		goals[i] = 0.0
	if not fade:
		for i2: int in 2:
			gains[i2] = 0.0
			if players.size() > i2:
				_halt(i2)
		slot = ""


func set_tension(v: float) -> void:
	tension = clampf(v, 0.0, 1.0)


## Replays with their own track: the bed fades to silence over `time` (players keep running) and back on release.
func duck(on: bool, time: float = DUCK_TIME) -> void:
	duck_target = 0.0 if on else 1.0
	if time <= 0.0:
		duck_gain = duck_target
	_duck_time = maxf(time, 0.0)
	_apply_volumes()



## Wave 8 (spec 15.8), the one duck API: `owner` asks the Music bus (every music player) down to `db` (<= 0), faded over
## `fade` real seconds; the deepest request wins (with GameFX.set_music_duck's own owners, which it goes through). The old
## duck(on) (the bed alone, for a replay's own track) and GameFX.set_music_duck (instant) stay as they were.
func duck_request(owner_key: String, db: float, fade: float = DUCK_TIME) -> void:
	var cur_db: float = float((duck_requests[owner_key] as Array)[1]) if duck_requests.has(owner_key) else 0.0
	var goal: float = minf(db, 0.0)
	duck_requests[owner_key] = [goal, cur_db, absf(goal - cur_db) / fade if fade > 0.0 else INF]
	_step_ducks(0.0)


## Releases `owner`'s duck, faded over `fade` real seconds (nothing when it holds none).
func duck_release(owner_key: String, fade: float = DUCK_TIME) -> void:
	if duck_requests.has(owner_key):
		duck_request(owner_key, 0.0, fade)


## The current (faded) dB of `owner`'s request (0 when it holds none).
func duck_db(owner_key: String) -> float:
	return float((duck_requests[owner_key] as Array)[1]) if duck_requests.has(owner_key) else 0.0


func _step_ducks(real_dt: float) -> void:
	if duck_requests.is_empty():
		return
	var fx: Node = get_parent() if get_parent() != null and get_parent().has_method(&"set_music_duck") else null
	if fx == null and is_inside_tree():
		fx = get_tree().root.get_node_or_null(^"GameFX")
	for k: String in duck_requests.keys():
		var d: Array = duck_requests[k]
		if not is_finite(float(d[2])):
			d[1] = float(d[0])   # fade 0: at once
		elif real_dt > 0.0:
			d[1] = move_toward(float(d[1]), float(d[0]), float(d[2]) * real_dt)
		if fx != null and fx.has_method(&"set_music_duck"):
			fx.call(&"set_music_duck", "md:" + k, float(d[1]))
		if float(d[0]) >= 0.0 and float(d[1]) >= -0.001:
			duck_requests.erase(k)


## Bullet time (W-1): a low-pass override on the bed. On: the cutoff slides to MUFFLE_CUTOFF over MUFFLE_TIME real
## seconds; off: back to the slot's tension cutoff. Idempotent (a repeated call changes nothing). Wave 11: keyed by
## owner, so bullet time ending under the pause menu (or the other way round) never clears the other's muffle.
func focus_muffle(on: bool, owner_key: String = "focus") -> void:
	if on:
		muffle_owners[owner_key] = true
	else:
		muffle_owners.erase(owner_key)
	muffle_target = 0.0 if muffle_owners.is_empty() else 1.0


## Wave 10: the parked bike (spec 15.6): the bed's low-pass slides to MUFFLE_CUTOFF (900 Hz) over MUFFLE_TIME real s.
func park_muffle(on: bool) -> void:
	park_target = 1.0 if on else 0.0


## The cutoff the bed filter is driven to right now (Hz): the tension cutoff, pulled toward MUFFLE_CUTOFF by the muffle
## (bullet time) or the parked bike, whichever is deeper.
func filter_cutoff() -> float:
	# Wave 8: the tension filter only while the bed itself sounds (other music shares MusicBed: a stopped or ducked
	# tension slot must not filter a cinematic's song)
	var live: bool = not players.is_empty() and players[cur].playing and gains[cur] * duck_gain > 0.0
	var c: float = tension_cutoff(_tension_cur) if live and tension_slot(player_slots[cur]) else CUTOFF_OPEN
	# Wave 10: the parked bike's muffle only over the radio / roam bed itself, never a cinematic's or a mission's music
	var ps: String = player_slots[cur] if not players.is_empty() else ""
	var park_live: bool = live and target_gain > 0.0 and (is_radio(ps) or ps.begins_with("roam_"))
	var mu: float = maxf(muffle, park if park_live else 0.0)
	return c * pow(MUFFLE_CUTOFF / c, mu) if mu > 0.0 else c


## The stream of the current slot (null = silence or stopped).
func current_stream() -> AudioStream:
	return players[cur].stream if not players.is_empty() else null


func is_audible() -> bool:
	return not players.is_empty() and players[cur].playing and gains[cur] > 0.0 and duck_gain > 0.0


func _process(delta: float) -> void:
	if players.is_empty():
		return
	poll()
	_tension_cur = lerpf(_tension_cur, tension, minf(1.0, delta * 1.5))
	var rate: float = delta / fade_time if fade_time > 0.0 else 1.0
	duck_gain = move_toward(duck_gain, duck_target, delta / _duck_time if _duck_time > 0.0 else 1.0)
	_step_ducks(delta / maxf(Engine.time_scale, 0.01))   # Wave 8: the duck_request fades, in real time
	if muffle != muffle_target:   # real time: the dive runs at 0.35x and the muffle must land in 0.15 real s
		muffle = move_toward(muffle, muffle_target, delta / maxf(Engine.time_scale, 0.01) / MUFFLE_TIME)
	if park != park_target:
		park = move_toward(park, park_target, delta / maxf(Engine.time_scale, 0.01) / MUFFLE_TIME)
	for i: int in 2:
		gains[i] = move_toward(gains[i], goals[i], rate)
		if gains[i] <= 0.0 and goals[i] <= 0.0 and players[i].playing:
			_halt(i)
	if target_gain <= 0.0 and not players[0].playing and not players[1].playing:
		slot = ""
	_apply_volumes()


## Stops player i, remembering where a RESUME_SLOTS track was, and releases its stream.
func _halt(i: int) -> void:
	var p: AudioStreamPlayer = players[i]
	if p.playing and resumes(player_slots[i]):
		_resume[player_slots[i]] = p.get_playback_position()
	p.stop()
	p.stream = null
	p.volume_db = -80.0


func _slot_db(i: int) -> float:
	return CineAudio.slot_gain_db(src_slot(player_slots[i])) + tension_db(_tension_cur)   # Wave 8: levelling gain + SLOT_DB


func _apply_volumes() -> void:
	for i: int in 2:
		players[i].volume_db = linear_to_db(maxf(gains[i] * duck_gain, 0.0001)) + _slot_db(i)
	if _filter:
		var c: float = filter_cutoff()
		if absf(c - _cutoff_set) > 1.0:
			_filter.cutoff_hz = c
			_cutoff_set = c
