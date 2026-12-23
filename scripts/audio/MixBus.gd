# File: res://scripts/audio/MixBus.gd
# The mix that follows the game (Wave 11 stream sound3, spec 2026-11-17-waves-8-9-master-design.md 15.8). GameFX makes the
# one MixBus in _setup_audio_buses; the rest of the game only calls the statics.
#   slow motion   a 10 Hz real-time timer reads Engine.time_scale (none of its owners is edited). Under SLOW_BELOW for
#                 SLOW_HOLD_S real seconds (a hitstop is far shorter) `slow` turns true: a low-pass on the World bus
#                 slides down to SLOW_CUTOFF, and SfxVary starts every gameplay cue at cue_pitch() (SLOW_PITCH).
#   room_reverb   an interior scene calls MixBus.room_reverb(self) from its _ready: a small room, WET wet, for as long as
#                 that node is in the tree (it follows a node that leaves and comes back). The reverb sits on the SFX bus,
#                 which World and Voice send to: the interiors play half of their sounds on SFX directly. Music, the UI
#                 and the scare stings stay dry.
#   pause_muffle  the pause menu muffles the music (MusicDirector.focus_muffle, owner "pause", so bullet time's own muffle
#                 is not cleared). It lets go by itself once the tree runs again: some scene changes hide the pause card
#                 without resume_game.
# Both effects are switched off (AudioServer.set_bus_effect_enabled) while unused, so they cost nothing then. No _process
# but during the 0.15 s slide of the low-pass.
class_name MixBus
extends Node

const POLL_S: float = 0.1
const SLOW_BELOW: float = 0.9
const SLOW_HOLD_S: float = 0.25
const SLOW_CUTOFF: float = 1200.0
const OPEN_CUTOFF: float = 20000.0
const SLIDE_S: float = 0.15
const SLOW_PITCH: float = 0.8
const WET: float = 0.15
const PAUSE_KEY: String = "pause"

## true while slow motion holds (not during a hitstop).
static var slow: bool = false
static var _me: MixBus = null
## Interior nodes in the tree right now (instance ids).
static var _rooms: Dictionary = {}
static var _paused: bool = false

var _slow_ms: int = -1       # when the time scale was first seen low (-1 = it is not)
var _dip: float = 0.0        # 0 = the low-pass open, 1 = at SLOW_CUTOFF


## The one MixBus, under `host` (GameFX), with its two effects on their buses. Idempotent.
static func ensure(host: Node) -> MixBus:
	_ensure_effects()
	if _me == null or not is_instance_valid(_me):
		_me = MixBus.new()
		_me.name = "MixBus"
		host.add_child(_me)
	return _me


## The pitch factor of a gameplay cue that starts now.
static func cue_pitch() -> float:
	return SLOW_PITCH if slow else 1.0


## The small-room reverb while `node` (an interior scene) is in the tree.
static func room_reverb(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	var id: int = node.get_instance_id()
	if not node.has_meta(&"mix_room"):
		node.set_meta(&"mix_room", true)
		node.tree_entered.connect(_room.bind(id, true))
		node.tree_exited.connect(_room.bind(id, false))
	_room(id, node.is_inside_tree())


static func room_on() -> bool:
	return not _rooms.is_empty()


static func pause_muffle(on: bool) -> void:
	_paused = on
	var fx: Node = _me.get_parent() if _me != null and is_instance_valid(_me) else null
	var md: Variant = fx.get(&"music") if fx != null else null
	if md is MusicDirector:
		(md as MusicDirector).focus_muffle(on, PAUSE_KEY)


static func _room(id: int, on: bool) -> void:
	if on:
		if _rooms.is_empty():
			_fresh_reverb()
		_rooms[id] = true
	else:
		_rooms.erase(id)
	_enable(&"SFX", "AudioEffectReverb", room_on())


## Puts the reverb in anew, at its place on the bus: a switched-off effect keeps what still rang in it when the last room
## was left (a siren, a shot) and would let it out in the next room.
static func _fresh_reverb() -> void:
	var b: int = AudioServer.get_bus_index("SFX")
	var i: int = _find(b, "AudioEffectReverb") if b >= 0 else -1
	if i < 0:
		return
	var rv: AudioEffect = AudioServer.get_bus_effect(b, i)
	AudioServer.remove_bus_effect(b, i)
	AudioServer.add_bus_effect(b, rv, i)


# ---------------------------------------------------------------------------
# Effects
# ---------------------------------------------------------------------------
static func _ensure_effects() -> void:
	var world: int = AudioServer.get_bus_index("World")
	if world >= 0 and _find(world, "AudioEffectLowPassFilter") < 0:
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = OPEN_CUTOFF
		lp.db = AudioEffectFilter.FILTER_12DB
		AudioServer.add_bus_effect(world, lp, 0)   # before World's limiter
		AudioServer.set_bus_effect_enabled(world, 0, false)
	var sfx: int = AudioServer.get_bus_index("SFX")
	if sfx >= 0 and _find(sfx, "AudioEffectReverb") < 0:
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.35
		rv.damping = 0.6
		rv.spread = 0.6
		rv.hipass = 0.15          # no boom under the low cues
		rv.predelay_msec = 18.0
		rv.predelay_feedback = 0.0
		rv.dry = 1.0
		rv.wet = WET
		AudioServer.add_bus_effect(sfx, rv)
		AudioServer.set_bus_effect_enabled(sfx, AudioServer.get_bus_effect_count(sfx) - 1, false)


static func _find(bus: int, cls: String) -> int:
	for i: int in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i).is_class(cls):
			return i
	return -1


static func _enable(bus: StringName, cls: String, on: bool) -> void:
	var b: int = AudioServer.get_bus_index(bus)
	var i: int = _find(b, cls) if b >= 0 else -1
	if i >= 0 and AudioServer.is_bus_effect_enabled(b, i) != on:
		AudioServer.set_bus_effect_enabled(b, i, on)


# ---------------------------------------------------------------------------
# The node
# ---------------------------------------------------------------------------
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	var t := Timer.new()
	t.name = "Tick"
	t.wait_time = POLL_S
	t.ignore_time_scale = true
	t.timeout.connect(tick)
	add_child(t)
	t.start()


func _exit_tree() -> void:
	if _me == self:
		_me = null
		slow = false


## 10 Hz. now_ms: the real-time clock (tests pass their own).
func tick(now_ms: int = -1) -> void:
	var now: int = now_ms if now_ms >= 0 else Time.get_ticks_msec()
	if Engine.time_scale >= SLOW_BELOW:
		_slow_ms = -1
	elif _slow_ms < 0:
		_slow_ms = now
	var want: bool = _slow_ms >= 0 and now - _slow_ms >= int(SLOW_HOLD_S * 1000.0)
	if want != slow:
		slow = want
		if slow:
			_enable(&"World", "AudioEffectLowPassFilter", true)
		set_process(true)
	if _paused and is_inside_tree() and not get_tree().paused:
		pause_muffle(false)


## The slide of the low-pass, in real time; switched off again once it is open.
func _process(delta: float) -> void:
	var goal: float = 1.0 if slow else 0.0
	_dip = move_toward(_dip, goal, delta / maxf(Engine.time_scale, 0.01) / SLIDE_S)
	var world: int = AudioServer.get_bus_index("World")
	var i: int = _find(world, "AudioEffectLowPassFilter") if world >= 0 else -1
	if i >= 0:
		(AudioServer.get_bus_effect(world, i) as AudioEffectLowPassFilter).cutoff_hz = cutoff()
	if _dip == goal:
		set_process(false)
		if goal == 0.0:
			_enable(&"World", "AudioEffectLowPassFilter", false)


## World's low-pass cutoff right now (Hz).
func cutoff() -> float:
	return OPEN_CUTOFF * pow(SLOW_CUTOFF / OPEN_CUTOFF, _dip)
