# File: res://scripts/horror/ScareDirector.gd
# Pacing and sound of a horror level (spec B-D3, horror polish H-D2, H-D3, H-D6):
# - jump scares: a budget of 1-2 per mission (`budget`, default MAX_JUMP), at least MIN_GAP_S apart on the mission clock;
#   try_jump_scare() is called at the level's scripted moments and only fires within the budget. A full scare = a white
#   flash, violin_screech + sheep_bleat_distorted, a camera shake and the masked `figure` standing 1.1 m in front of the
#   camera for 0.6 s (process off while hidden). The catch scare (play_catch_scare) always plays and does not count.
# - staged catch scares (H-D2): play_catch_scare(spot) snaps the catcher's face in relative to the current camera after the
#   duck: "desk" upside down from above into the gap under the desk; "locker" from behind the slats (the door is yanked:
#   catch_beat("reveal") and locker_slam); "stall" the camera tilts up and the head pops up over the partition; "open"
#   straight at the camera. catch_beat(name): "duck", "face" (the snap), "reveal" (the level clears its peek overlay),
#   "end". The face is Dolly's (cream wool hood) or, when a clone made the catch (by_dolly = false), a clone's (dark hair).
#   The camera's near plane is CATCH_NEAR while it plays; near, FOV, rotation and offsets come back after.
# - jump scare v2 (owner: "jumpscare chưa đủ đáng sợ"): every face scare (catch, scripted jump, play_face_scare for the
#   level's events) is ScareFace's: the face snaps in 0.1 s with an overshoot to fill ~78 % of the screen height, a FOV
#   punch-in, a twitching 0.5 s hold, a hard cut to black (catch, jump; 20 % of catches flash the face once more), the
#   screen hit (white frame, red frames, red vignette, RGB-split + noise overlay, camera shake), the creepier scare mask;
#   the sting gets a sub boom under it and the screech pitched down, +8 dB; a sharp inhale INHALE_BEFORE s before the snap.
# - duck and sting (owner request, every catch and scripted jump scare): DUCK_S before the face / figure appears the other
#   audio ducks toward silence (this director's loops, the players the level registers with register_duck: Dolly's hum,
#   her monologue, the siren; and the "Music" bus), then the sting hits loud and sudden: two cues layered (CATCH_CUES /
#   JUMP_CUES) at STING_BOOST_DB above the normal SFX level on their own "Sting" bus (created when missing, following the
#   SFX bus volume, with a hard limiter so the boost never clips the master); the levels come back over RESTORE_S after
#   the scare. "Giảm hù dọa": no duck, no boost, the soft sting at the normal level. step(delta) advances all of it (tests).
# - fake-outs (H-D6, H-D7): their own budget (fake_budget, default FAKE_MAX, at least fake_gap_s apart): try_fake_out(kind)
#   then fake_sting() (a short sting; a soft one with "Giảm hù dọa").
# - "Giảm hù dọa" (A2-D14; `reduce_scares`, from the GameFX setting or the level's override): every scare becomes a soft
#   sting (metal_creak and a dark vignette: no flash, no screech, no shake, no figure; a catch is a soft sting and a fade
#   to dark, no face), horror cues play 6 dB quieter (cue_db), flicker events become a slow dim instead of a strobe, the
#   heartbeat is capped at BPM_REDUCED_MAX.
# - heartbeat (H-D3): continuous while the nearest hunter is within HEART_FAR (14 m): heart_bpm_for(dist) = 70 BPM at 14 m
#   up to 160 BPM within 2 m, each beat scheduled on its own (heart_beats counts them), louder as the hunter nears (+3 dB
#   while hidden); while hidden every beat pulses a dark red screen edge (edge_a). Each beat restarts the cue, so an owner
#   override user://sfx/heartbeat.(ogg|mp3|wav) must hold a single lub-dub (a longer file is cut off at every beat).
# - loops: breath while hidden (silent while the breath is held: breath_held), whisper_bed always on, swelling near
#   stalkers. loops_enabled = false (other scenes) keeps every loop and the heartbeat off.
# - flicker events: every 18-34 s (seeded) the emissive light groups within FLICKER_R of the player stutter for 1.6 s
#   (emission_energy_multiplier only: no shader variant switch, A2-R3). The level registers the groups; drop_light_groups
#   hands some back (the SOS lights take the corridor over).
# Sounds come from StoryAudio (owner overrides in user://sfx); build warms them on worker threads, loops start once ready.
# class_name script: no autoload identifiers (StoryUtil bridges the setting).
class_name ScareDirector
extends Node

signal scared(info: Dictionary)
signal flickered(count: int)
signal catch_beat(beat: String)

const MAX_JUMP: int = 2
const MIN_GAP_S: float = 60.0
const REDUCED_DB: float = -6.0
const HEART_FAR: float = 14.0
const HEART_NEAR: float = 2.0
const BPM_FAR: float = 70.0
const BPM_NEAR: float = 160.0
const BPM_REDUCED_MAX: float = 110.0
const EDGE_PEAK: float = 0.55
const HIDDEN_DB: float = 3.0
## The reduced catch (soft sting + fade) length; the full one is catch_total().
const CATCH_S: float = 1.2
const DUCK_S: float = 0.4
const RESTORE_S: float = 0.5
const STING_BOOST_DB: float = 8.0
const STING_BOOM: String = "sub_boom"
const SCREAM_PITCH: float = 0.85
const INHALE_BEFORE: float = 0.15
const STING_BUS: String = "Sting"
const JUMP_CUES: Array[String] = ["violin_screech", "sheep_bleat_distorted"]
const CATCH_NEAR: float = 0.01
const CLONE_HAIR := Color("#2B211C")
const CATCH_KINDS: Array[String] = ["desk", "locker", "stall", "open"]
## The layered sting per spot, played together at the hit (loud, on the Sting bus).
const CATCH_CUES: Dictionary = {"desk": ["violin_screech", "sheep_bleat_distorted"], "locker": ["violin_screech", "static_burst"],
	"stall": ["violin_screech", "sheep_bleat_distorted"], "open": ["violin_screech", "static_burst"]}
const FAKE_MAX: int = 2
const FAKE_GAP_S: float = 20.0
const FLICKER_R: float = 22.0
const FLICKER_S: float = 1.6
const FLICKER_GAP: Vector2 = Vector2(18.0, 34.0)
const FIGURE_S: float = 0.6
const LOOP_CUES: Array[String] = ["heartbeat", "breath", "whisper_bed"]
const SCARE_CUES: Array[String] = ["violin_screech", "sheep_bleat_distorted", "metal_creak", "static_burst", "locker_slam", "gasp", "sub_boom"]
const PLAYED_MAX: int = 32

var reduce_scares: bool = false
var budget: int = MAX_JUMP
## Mission clock (s), advanced in _process (tests may set it).
var clock: float = 0.0
var auto_clock: bool = true
var jump_count: int = 0
var last_jump_t: float = -INF
var scares_played: int = 0
var last_scare: Dictionary = {}
var flicker_events: int = 0
var flicker_enabled: bool = true
## Masked body shown in front of the camera on a full scare (the level builds it; may stay null).
var figure: Node3D = null
## The player (shake target, flicker centre); optional.
var player: Node3D = null
## Cues played (newest last, capped), for tests.
var played: Array[String] = []
## Current loop states, for tests and the HUD.
var heart_k: float = 0.0
## Heartbeat rate now (0 = off: no hunter within HEART_FAR) and beats played so far.
var heart_bpm: float = 0.0
var heart_beats: int = 0
var hidden: bool = false
var breath_on: bool = false
## The player holds the breath (HorrorKit): the breath loop is silent.
var breath_held: bool = false
## Screen-edge pulse alpha now (hidden only).
var edge_a: float = 0.0
## false: no loops and no heartbeat (scenes that only borrow the budget and the stings).
var loops_enabled: bool = true
## Fake-outs: their own budget and gap (H-D6, H-D7).
var fake_budget: int = FAKE_MAX
var fake_gap_s: float = FAKE_GAP_S
var fake_count: int = 0
var last_fake_t: float = -INF
var last_fake: String = ""
## The staged catch now: spot kind, time (s; -1 = none), the face node (built on first use).
var catch_kind: String = ""
var catch_t: float = -1.0
var face: Node3D = null
## Duck now (0 = normal, 1 = silent) and the last loud sting {cues, db, bus, at (catch time or clock)}.
var duck_level: float = 0.0
var last_sting: Dictionary = {}
var rng := RandomNumberGenerator.new()

var _heart: AudioStreamPlayer
var _breath: AudioStreamPlayer
var _whisper: AudioStreamPlayer
var _pool: Array[AudioStreamPlayer] = []
var _pool_i: int = 0
var _loops_started: bool = false
var _layer: CanvasLayer
var _flash: ColorRect
var _veil: ColorRect
var _edge: TextureRect
var _flash_a: float = 0.0
var _veil_a: float = 0.0
var _figure_t: float = 0.0
var _heart_phase: float = 1.0
var _catch_on: bool = false
var _duck_players: Array[Node] = []
var _duck_base: Dictionary = {}      # instance id -> volume_db at the duck start
var _music_base: float = INF
var _stings: Array[AudioStreamPlayer] = []
var _face_fx: ScareFace = null
var _pending: Dictionary = {}
var _face_mode: String = ""
var _next_double: bool = false
var _event_duck: bool = false
var _groups: Array[Dictionary] = []   # {pos: Vector3, mat: StandardMaterial3D, energy: float}
var _flick: Array[Dictionary] = []    # {mat, energy, t}
var _next_flicker: float = 0.0


func _init() -> void:
	name = "ScareDirector"
	process_priority = 100   # after the player's camera update (the FOV punch wins over its FOV easing)


func _ready() -> void:
	_heart = _make_player("Heartbeat")
	_breath = _make_player("Breath")
	_whisper = _make_player("Whisper")
	for i: int in 4:
		_pool.append(_make_player("Sfx%d" % i))
	for j: int in 3:
		var sp: AudioStreamPlayer = _make_player("Sting%d" % j)
		sp.bus = ensure_sting_bus()
		_stings.append(sp)
	_layer = CanvasLayer.new()
	_layer.name = "ScareLayer"
	_layer.layer = 30
	add_child(_layer)
	_edge = _edge_rect()
	_veil = _rect("Veil", Color(0.0, 0.0, 0.0, 0.0))
	_flash = _rect("Flash", Color(1.0, 1.0, 1.0, 0.0))
	_face_fx = ScareFace.new()
	add_child(_face_fx)
	_face_fx.setup(_layer, rng.seed)
	_face_fx.beat.connect(_on_face_beat)
	face = _face_fx.face
	_next_flicker = rng.randf_range(FLICKER_GAP.x, FLICKER_GAP.y)
	StoryAudio.warm(LOOP_CUES + SCARE_CUES)


func _make_player(n: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = n
	if AudioServer.get_bus_index("SFX") != -1:
		p.bus = "SFX"
	add_child(p)
	return p


func _rect(n: String, c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.name = n
	r.color = c
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(r)
	return r


## Dark red radial vignette (code-built gradient) for the heartbeat pulse while hidden.
func _edge_rect() -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	g.colors = PackedColorArray([Color(0.3, 0.0, 0.0, 0.0), Color(0.3, 0.0, 0.0, 0.0), Color(0.32, 0.0, 0.02, 0.95)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 128
	gt.height = 128
	var r := TextureRect.new()
	r.name = "EdgePulse"
	r.texture = gt
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.modulate.a = 0.0
	_layer.add_child(r)
	return r


## The "Sting" bus (created when missing): sends to Master, a hard limiter so the +6 dB boost never clips.
static func ensure_sting_bus() -> String:
	if AudioServer.get_bus_index(STING_BUS) == -1:
		AudioServer.add_bus()
		var i: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, STING_BUS)
		AudioServer.set_bus_send(i, "Master")
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -0.3
		AudioServer.add_bus_effect(i, lim)
	return STING_BUS


## A player (AudioStreamPlayer / 3D) the scares duck too (Dolly's hum, her monologue, the siren).
func register_duck(p: Node) -> void:
	if p != null and not _duck_players.has(p):
		_duck_players.append(p)


## The loud sudden sting: the cues layered on the Sting bus, STING_BOOST_DB above their normal level, the screech pitched
## down a little (a scream), a sub boom under them (STING_BOOM).
func _sting(cues: Array) -> void:
	var sfx: int = AudioServer.get_bus_index("SFX")
	var si: int = AudioServer.get_bus_index(STING_BUS)
	if sfx != -1 and si != -1:
		AudioServer.set_bus_volume_db(si, AudioServer.get_bus_volume_db(sfx))   # the user's SFX volume, plus the boost
	var all: Array = cues.duplicate()
	all.append(STING_BOOM)
	var top: float = -80.0
	for i: int in all.size():
		var cue: String = String(all[i])
		var db: float = STING_BOOST_DB + (0.0 if i == 0 or cue == STING_BOOM else -3.0)
		top = maxf(top, db)
		played.append(cue)
		if i < _stings.size():
			_stings[i].volume_db = db
			_stings[i].pitch_scale = SCREAM_PITCH if cue == "violin_screech" else 1.0
			if StoryAudio.ready_for([cue]):
				_stings[i].stream = StoryAudio.stream_once(cue)
				_stings[i].play()
	if played.size() > PLAYED_MAX:
		played = played.slice(played.size() - PLAYED_MAX)
	last_sting = {"cues": all, "db": top, "bus": STING_BUS, "at": catch_t if _catch_on else clock,
		"pitch": _stings[0].pitch_scale if not _stings.is_empty() else 1.0}


func sting_volume_db(i: int = 0) -> float:
	return _stings[i].volume_db if i < _stings.size() else -80.0


func sting_bus() -> String:
	return _stings[0].bus if not _stings.is_empty() else ""


## Seed of the flicker timing and of the face scares (twitch, double scare).
func set_seed(s: int) -> void:
	rng.seed = s
	_next_flicker = clock + rng.randf_range(FLICKER_GAP.x, FLICKER_GAP.y)
	if _face_fx != null:
		_face_fx.rng.seed = s * 7 + 1


# ---------------------------------------------------------------------------
# Jump scares
# ---------------------------------------------------------------------------
func can_jump_scare() -> bool:
	return jump_count < budget and (clock - last_jump_t) >= MIN_GAP_S


## A scripted jump-scare moment: plays only within the budget and the gap. Returns true when it played.
func try_jump_scare() -> bool:
	if not can_jump_scare():
		return false
	jump_count += 1
	last_jump_t = clock
	_scare("jump")
	return true


## Seconds from a full catch scare's start to its end (the duck, the snap, the hold, the black, a double scare).
func catch_total() -> float:
	if reduce_scares:
		return CATCH_S
	return DUCK_S + _face_fx.SNAP_S + _face_fx.HOLD_S + _face_fx.BLACK_S + ((_face_fx.DOUBLE_GAP_S + _face_fx.DOUBLE_S) if _next_double else 0.0)


## The catch scare: always plays, outside the budget. spot_kind "desk" | "locker" | "stall" | "open": the catcher's face
## (Dolly's, or a clone's when by_dolly is false) snaps in after the duck (ScareFace: jump scare v2); "" = the same as
## "open". Reduced: a soft sting and a fade to dark, no face.
func play_catch_scare(spot_kind: String = "open", by_dolly: bool = true) -> void:
	var k: String = spot_kind if spot_kind in CATCH_KINDS else "open"
	scares_played += 1
	cancel_catch()
	catch_kind = k
	_catch_on = true
	var who: String = "dolly" if by_dolly else "clone"
	if reduce_scares:
		catch_t = 0.0
		last_scare = {"kind": "catch", "spot": k, "who": who, "soft": true, "flash": false, "screech": false, "shake": false,
			"figure": false, "face": false, "fade": true, "upside_down": false, "double": false, "cues": ["metal_creak"]}
		play_cue("metal_creak", -8.0)
		catch_beat.emit("face")
	else:
		catch_t = -DUCK_S   # the duck first, the face after it
		_next_double = _face_fx.roll_double()
		var cues: Array = CATCH_CUES[k]
		last_scare = {"kind": "catch", "spot": k, "who": who, "soft": false, "flash": true, "shake": true, "figure": false,
			"face": true, "fade": false, "upside_down": k == "desk", "double": _next_double, "cues": cues.duplicate(),
			"screech": true}
		_pending = {"kind": k, "mode": "catch", "by_dolly": by_dolly, "t": DUCK_S, "inhaled": false, "double": _next_double}
		catch_beat.emit("duck")
	scared.emit(last_scare)


## A face scare that never catches (the level's scare events): mode "jump" (snap, hold, cut to black) or "lunge" (snap,
## hold, retreat), with the duck and the sting. Reduced: only the soft sting. Returns true when the face will show.
func play_face_scare(kind: String = "open", mode: String = "jump", by_dolly: bool = false) -> bool:
	scares_played += 1
	if reduce_scares:
		play_cue("metal_creak", -8.0)
		return false
	_pending = {"kind": kind, "mode": mode, "by_dolly": by_dolly, "t": DUCK_S, "inhaled": false, "double": false}
	return true


## Advances the face scares and the duck (from _process; tests call it directly).
func step(delta: float) -> void:
	_face_fx.step(delta)
	if _catch_on:
		catch_t += delta
		if reduce_scares:
			_veil_a = maxf(_veil_a, minf(0.85, catch_t / 0.6 * 0.85))
			if catch_t >= CATCH_S:
				_catch_on = false
				catch_beat.emit("end")
	if not _pending.is_empty():
		_pending["t"] = float(_pending["t"]) - delta
		if not bool(_pending["inhaled"]) and float(_pending["t"]) <= INHALE_BEFORE:
			_pending["inhaled"] = true
			play_cue("gasp", -6.0)   # a sharp breath in just before the snap
		if float(_pending["t"]) <= 0.0:
			_fire_face()
	_update_duck(delta)


func tick_catch(delta: float) -> void:
	step(delta)


func _fire_face() -> void:
	var p: Dictionary = _pending
	_pending = {}
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() and get_viewport() != null else null
	var mode: String = String(p["mode"])
	_face_mode = mode
	_face_fx.start(String(p["kind"]), mode, cam, bool(p["by_dolly"]), bool(p["double"]))
	_face_fx.hit(cam)
	if mode == "catch":
		catch_t = maxf(catch_t, 0.0)
		catch_beat.emit("face")
		if String(p["kind"]) in ["desk", "locker", "stall"]:
			if String(p["kind"]) == "locker":
				play_cue("locker_slam", -2.0)   # the door yanked open
			catch_beat.emit("reveal")
	_sting(CATCH_CUES.get(String(p["kind"]), JUMP_CUES) if mode == "catch" else JUMP_CUES)
	if player != null and is_instance_valid(player) and player.has_method("shake"):
		player.call("shake", 0.8)


func _on_face_beat(b: String) -> void:
	if b == "end" and _face_mode == "catch" and _catch_on:
		_catch_on = false
		catch_t = -1.0
		catch_beat.emit("end")


func is_catch_playing() -> bool:
	return _catch_on


## Ends a catch or face scare early (retry): the face goes, the camera comes back.
func cancel_catch() -> void:
	_pending = {}
	if _face_fx != null:
		_face_fx.stop()
	_catch_on = false
	catch_t = -1.0


func _end_catch() -> void:
	cancel_catch()


func _scare(kind: String) -> void:
	scares_played += 1
	if reduce_scares:
		last_scare = {"kind": kind, "soft": true, "flash": false, "screech": false, "shake": false, "figure": false, "face": false,
			"cues": ["metal_creak"]}
		play_cue("metal_creak", -2.0)
		_veil_a = 0.45
	else:
		last_scare = {"kind": kind, "soft": false, "flash": true, "screech": true, "shake": true, "figure": false, "face": true,
			"cues": JUMP_CUES.duplicate()}
		_pending = {"kind": "open", "mode": "jump", "by_dolly": true, "t": DUCK_S, "inhaled": false, "double": false}
	scared.emit(last_scare)


## Scare events (the level's own face scares: ScareSlam, the ceiling drop...) duck the other audio while on.
func event_duck(on: bool) -> void:
	_event_duck = on and not reduce_scares


## The loud layered sting for a scare event (+8 dB, the sub boom); the soft sting when reduced.
func loud_sting(cues: Array = JUMP_CUES) -> void:
	if reduce_scares:
		play_cue("metal_creak", -8.0)
	else:
		_sting(cues)


## The v2 screen hit (white frame, red frames, vignette, RGB-split overlay, shake) for a scare event; nothing when reduced.
func screen_hit() -> void:
	if reduce_scares or _face_fx == null:
		return
	_face_fx.hit(get_viewport().get_camera_3d() if is_inside_tree() and get_viewport() != null else null)


## A face scare or a scare event is on (the level's scare events wait for it).
func scare_busy() -> bool:
	return _catch_on or not _pending.is_empty() or (_face_fx != null and _face_fx.playing) or _event_duck


## Whether the scares want the other audio ducked now.
func _duck_wanted() -> bool:
	if reduce_scares:
		return false
	return (_catch_on and catch_t < 0.0) or not _pending.is_empty() or _face_fx.playing or _event_duck


## Extra gain (dB) of ducked audio now: 0 normal, about -60 at full duck.
func duck_db() -> float:
	return linear_to_db(maxf(1.0 - duck_level, 0.001))


func _update_duck(delta: float) -> void:
	var want: bool = _duck_wanted()
	var before: float = duck_level
	if want:
		duck_level = minf(1.0, duck_level + delta / DUCK_S)
	else:
		duck_level = maxf(0.0, duck_level - delta / RESTORE_S)
	if duck_level <= 0.0 and before <= 0.0:
		return
	if before <= 0.0 and duck_level > 0.0:   # the duck starts: remember the levels to come back to
		_duck_base.clear()
		for p: Node in _duck_players:
			if is_instance_valid(p):
				_duck_base[p.get_instance_id()] = float(p.get("volume_db"))
		var mb: int = AudioServer.get_bus_index("Music")
		_music_base = AudioServer.get_bus_volume_db(mb) if mb != -1 and _music_fx() == null else INF
	var g: float = duck_db() if duck_level > 0.0 else 0.0
	for p2: Node in _duck_players:
		if is_instance_valid(p2) and _duck_base.has(p2.get_instance_id()):
			p2.set("volume_db", float(_duck_base[p2.get_instance_id()]) + g)
	_set_music_duck(g)
	if duck_level <= 0.0:   # back to normal: exact levels
		_duck_base.clear()
		_music_base = INF


## The autoload that owns the Music bus level (GameFX.set_music_duck), or null without it (bare tests). Looked up once
## and kept (a duck calls this every frame); looked up again only if the kept node was freed.
var _fx_cache: Node = null
var _fx_looked: bool = false
var _duck_key: String = ""
func _music_fx() -> Node:
	if _fx_looked:   # found nothing (bare test), or found a node that is still alive
		if _fx_cache == null:
			return null
		if is_instance_valid(_fx_cache):
			return _fx_cache
		_fx_cache = null
	if not is_inside_tree():
		return null
	var fx: Node = get_node_or_null("/root/GameFX")
	_fx_cache = fx if fx != null and fx.has_method("set_music_duck") else null
	_fx_looked = true
	return _fx_cache


## The music g dB (<= 0) under the player's own Music volume; 0 gives it back. Through GameFX, the one writer of that
## bus: the scare used to write the bus itself and restore a remembered level, which overwrote a slider move made during
## the duck. Without the autoload: the bus, from the level remembered when the duck began.
func _set_music_duck(g: float) -> void:
	var fx: Node = _music_fx()
	if fx != null:
		if _duck_key.is_empty():
			_duck_key = "%s_%d" % [name, get_instance_id()]
		fx.call("set_music_duck", _duck_key, g)
		return
	var mb: int = AudioServer.get_bus_index("Music")
	if mb != -1 and _music_base < INF:
		AudioServer.set_bus_volume_db(mb, _music_base + g)


func _exit_tree() -> void:
	_set_music_duck(0.0)   # freed in the middle of a duck: the music comes back


func _show_figure() -> void:
	if figure == null or not is_instance_valid(figure) or not figure.is_inside_tree():
		return
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
	if cam == null:
		return
	var f: Vector3 = -cam.global_transform.basis.z
	f.y = 0.0
	f = f.normalized() if f.length_squared() > 1e-6 else Vector3.FORWARD
	var p: Vector3 = cam.global_position + f * 1.1
	# stands on the floor (the player's feet), whatever the camera height (third-person 2.2 m, peek 0.2-1.55 m)
	var floor_y: float = player.global_position.y if player != null and is_instance_valid(player) and player.is_inside_tree() else cam.global_position.y - 1.55
	figure.global_position = Vector3(p.x, floor_y, p.z)
	figure.rotation.y = atan2(f.x, f.z)   # faces the camera (-Z towards it)
	figure.process_mode = Node.PROCESS_MODE_INHERIT
	figure.visible = true
	_figure_t = FIGURE_S


# ---------------------------------------------------------------------------
# Fake-outs (their own budget)
# ---------------------------------------------------------------------------
func can_fake_out() -> bool:
	return fake_count < fake_budget and (clock - last_fake_t) >= fake_gap_s


## A fake-out moment (the coat, the cat, the shiba, a night figure): true when it may play (then counted).
func try_fake_out(kind: String) -> bool:
	if not can_fake_out():
		return false
	fake_count += 1
	last_fake_t = clock
	last_fake = kind
	return true


## The short fake-out sting: violin_screech at `db`, or a soft metal_creak with "Giảm hù dọa". Returns the cue.
func fake_sting(db: float = -10.0) -> String:
	var cue: String = "metal_creak" if reduce_scares else "violin_screech"
	play_cue(cue, db)
	return cue


# ---------------------------------------------------------------------------
# Sound
# ---------------------------------------------------------------------------
## Extra gain of a cue: -6 dB for horror cues with "Giảm hù dọa".
func cue_db(cue: String) -> float:
	return REDUCED_DB if reduce_scares and StoryAudio.is_horror(cue) else 0.0


## One-shot cue at `db` (+ cue_db). Skips the sound (still recorded) while the cue is still being synthesized.
func play_cue(cue: String, db: float = 0.0) -> void:
	played.append(cue)
	if played.size() > PLAYED_MAX:
		played.remove_at(0)
	if _pool.is_empty() or not StoryAudio.ready_for([cue]):
		return
	var p: AudioStreamPlayer = _pool[_pool_i]
	_pool_i = (_pool_i + 1) % _pool.size()
	p.stream = StoryAudio.stream_once(cue)
	p.volume_db = db + cue_db(cue)
	p.play()


## Heartbeat rate (BPM) for the nearest hunter at `dist` m: 0 beyond HEART_FAR, 70 at 14 m up to 160 within 2 m, capped
## at BPM_REDUCED_MAX with "Giảm hù dọa".
static func heart_bpm_for(dist: float, reduced: bool = false) -> float:
	if dist > HEART_FAR:
		return 0.0
	var k: float = clampf((HEART_FAR - dist) / (HEART_FAR - HEART_NEAR), 0.0, 1.0)
	var b: float = lerpf(BPM_FAR, BPM_NEAR, k)
	return minf(b, BPM_REDUCED_MAX) if reduced else b


## Nearest stalker distance (m; INF = none) and whether the player hides: heartbeat and whisper levels.
func set_threat(dist: float, is_hidden: bool) -> void:
	heart_k = clampf((HEART_FAR - dist) / (HEART_FAR - HEART_NEAR), 0.0, 1.0)
	heart_bpm = heart_bpm_for(dist, reduce_scares)
	set_hidden(is_hidden)


func set_hidden(on: bool) -> void:
	hidden = on
	breath_on = on
	if not on:
		breath_held = false


## Heartbeat volume (dB) for the current threat, or -80 when silent.
func heart_db() -> float:
	if heart_bpm <= 0.0:
		return -80.0
	return lerpf(-24.0, -3.0, heart_k) + (HIDDEN_DB if hidden else 0.0) + cue_db("heartbeat")


## Beats at the current rate, one at a time (from _process; tests call it directly).
func tick_heart(delta: float) -> void:
	if heart_bpm <= 0.0:
		_heart_phase = 1.0   # the first beat comes at once when a hunter comes within range
		return
	_heart_phase += delta * heart_bpm / 60.0
	if _heart_phase < 1.0:
		return
	_heart_phase = fmod(_heart_phase, 1.0)
	heart_beats += 1
	if hidden:
		edge_a = EDGE_PEAK * (0.45 + 0.55 * heart_k) * (0.5 if reduce_scares else 1.0)
	if _heart != null and StoryAudio.ready_for(["heartbeat"]):
		_heart.stream = StoryAudio.stream_once("heartbeat")
		_heart.volume_db = heart_db() + duck_db()
		_heart.play()


func whisper_db() -> float:
	return lerpf(-24.0, -12.0, heart_k) + cue_db("whisper_bed")


func breath_db() -> float:
	return -10.0 + cue_db("breath")


func _update_loops() -> void:
	if not _loops_started:
		if not StoryAudio.ready_for(LOOP_CUES):
			return
		_loops_started = true
		_whisper.stream = StoryAudio.stream("whisper_bed")
		var br: AudioStream = StoryAudio.stream("breath").duplicate()
		StoryAudio._set_loop(br, true)
		_breath.stream = br
	if _heart.playing and heart_bpm <= 0.0:
		_heart.stop()
	_whisper.volume_db = whisper_db() + duck_db()
	if not _whisper.playing:
		_whisper.play()
	_breath.volume_db = breath_db() + duck_db()
	var breathing: bool = breath_on and not breath_held
	if breathing and not _breath.playing:
		_breath.play()
	elif not breathing and _breath.playing:
		_breath.stop()


## Stops every loop (level end).
func stop_all() -> void:
	for p: AudioStreamPlayer in [_heart, _breath, _whisper]:
		if p != null:
			p.stop()
	breath_on = false
	heart_k = 0.0
	heart_bpm = 0.0
	edge_a = 0.0
	if _edge != null:
		_edge.modulate.a = 0.0
	cancel_catch()
	_figure_t = 0.0
	duck_level = 0.0
	_update_duck(0.0)   # levels back exactly
	for p: Node in _duck_players:
		if is_instance_valid(p) and _duck_base.has(p.get_instance_id()):
			p.set("volume_db", float(_duck_base[p.get_instance_id()]))
	_set_music_duck(0.0)
	_duck_base.clear()
	_music_base = INF
	set_process(false)


# ---------------------------------------------------------------------------
# Flicker
# ---------------------------------------------------------------------------
## groups: [{pos: Vector3, mat: StandardMaterial3D, energy: float}] (emissive emergency fixtures).
func register_light_groups(groups: Array) -> void:
	_groups.clear()
	for g: Variant in groups:
		_groups.append(g)


## Removes the groups using any of `mats` (the SOS lights take them over); a running flicker on them is restored first.
func drop_light_groups(mats: Array) -> void:
	for i: int in range(_flick.size() - 1, -1, -1):
		if mats.has(_flick[i]["mat"]):
			(_flick[i]["mat"] as StandardMaterial3D).emission_energy_multiplier = float(_flick[i]["energy"])
			_flick.remove_at(i)
	for j: int in range(_groups.size() - 1, -1, -1):
		if mats.has(_groups[j]["mat"]):
			_groups.remove_at(j)


func light_group_count() -> int:
	return _groups.size()


## Flickers the groups within FLICKER_R of pos for dur seconds (a slow dim with "Giảm hù dọa"). Returns the group count.
func flicker_near(p: Vector3, dur: float = FLICKER_S) -> int:
	var n: int = 0
	for g: Dictionary in _groups:
		if (g["pos"] as Vector3).distance_to(p) > FLICKER_R:
			continue
		var busy: bool = false
		for f: Dictionary in _flick:
			if f["mat"] == g["mat"]:
				busy = true
		if busy:
			continue
		_flick.append({"mat": g["mat"], "energy": float(g["energy"]), "t": 0.0, "dur": dur})
		n += 1
	flicker_events += 1
	flickered.emit(n)
	return n


func _update_flicker(delta: float) -> void:
	for i: int in range(_flick.size() - 1, -1, -1):
		var f: Dictionary = _flick[i]
		f["t"] = float(f["t"]) + delta
		var t: float = float(f["t"])
		var mat: StandardMaterial3D = f["mat"]
		var e: float = float(f["energy"])
		if t >= float(f["dur"]):
			mat.emission_energy_multiplier = e
			_flick.remove_at(i)
			continue
		if reduce_scares:
			mat.emission_energy_multiplier = e * (0.35 + 0.65 * absf(cos(PI * t / float(f["dur"]))))
		else:
			var on: bool = int(floor(t * 17.0)) % 3 != 1 and int(floor(t * 5.0)) % 4 != 2
			mat.emission_energy_multiplier = e if on else e * 0.04


# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	if auto_clock:
		clock += delta
	if flicker_enabled and not _groups.is_empty() and clock >= _next_flicker:
		_next_flicker = clock + rng.randf_range(FLICKER_GAP.x, FLICKER_GAP.y)
		var c: Vector3 = player.global_position if player != null and is_instance_valid(player) and player.is_inside_tree() else Vector3.ZERO
		flicker_near(c)
	_update_flicker(delta)
	step(delta)
	if loops_enabled:
		tick_heart(delta)
		_update_loops()
	if edge_a > 0.0:
		edge_a = maxf(0.0, edge_a - delta * 1.8) if hidden else 0.0
	if _edge != null:
		_edge.modulate.a = edge_a
	if _flash_a > 0.0:
		_flash_a = maxf(0.0, _flash_a - delta * 3.0)
		_flash.color.a = _flash_a
	if _veil_a > 0.0:
		_veil_a = maxf(0.0, _veil_a - delta * 0.6)
		_veil.color.a = _veil_a
	if _figure_t > 0.0:
		_figure_t -= delta
		if _figure_t <= 0.0 and figure != null and is_instance_valid(figure):
			figure.visible = false
			figure.process_mode = Node.PROCESS_MODE_DISABLED   # no animation while unseen
