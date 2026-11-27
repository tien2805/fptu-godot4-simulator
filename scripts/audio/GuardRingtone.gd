# File: res://scripts/audio/GuardRingtone.gd
# The stealth guard's phone (Wave 10 stream sound2, spec 2026-11-17-waves-8-9-master-design.md 15.7): now and then one
# unalerted guard's phone rings, Sói Xám's cheesy synth ringtone (CineAudio "ringtone_synth") from where he stands, with
# a "reng reng..." tag over his head. Audio and a tag only: the patrol, the sight and the AI are untouched (it gives the
# player a free fix on one guard; the stealth sims are run with it on).
#   GuardRingtone.attach(guard)    # idempotent (the guard's meta); from the three stealth missions' guard loops
# One shared schedule for every guard alive: a ring every GAP_S (40 to 60 s of game time, own RNG), the first GAP_S after
# the first guard got his phone. The clock is the phones' own 4 Hz timers (one of them leads), so it follows the game's
# frame clock (the --fixed-fps sims too). GUARD_RING_LOG=1 prints each ring (sims). No ring from an alerted, knocked-out or beaten guard, nor during a cinematic. Off with the env
# var GUARD_RING=0 (before/after sims); `easy_only` keeps it to Dễ.
class_name GuardRingtone
extends Node3D

const META: StringName = &"guard_ringtone"
const CUE: String = "ringtone_synth"
const GAP_S: Vector2 = Vector2(40.0, 60.0)
const POLL_S: float = 0.25
const RING_S: float = 2.6
const DB: float = -6.0
const TAG: String = "reng reng..."
const TAG_Y: float = 2.25

## true: the phones ring on Dễ only (the fallback when a stealth sim drops under 0.7).
static var easy_only: bool = false
## Tests: the clock in ms (-1 = the phones' own game-time clock).
static var test_now_ms: int = -1
## Rings so far (tests, sims).
static var rings: int = 0
static var _next_ms: int = -1
static var _live: int = 0
static var _clock_ms: int = 0
static var _leader: WeakRef = null
static var _rng: RandomNumberGenerator = null

var guard: Node3D = null
var player: AudioStreamPlayer3D
var tag: Label3D
var rang: int = 0
var _ring_until: int = -1
var _roam: Node = null


## Gives `guard` his phone (once). Returns the ringtone node (the existing one on a second call), null for no guard.
static func attach(g: Node3D) -> GuardRingtone:
	if g == null or not is_instance_valid(g):
		return null
	if g.has_meta(META):
		var old: Variant = g.get_meta(META)
		if old is GuardRingtone and is_instance_valid(old):
			return old
	var r := GuardRingtone.new()
	r.name = "GuardRingtone"
	r.guard = g
	g.set_meta(META, r)
	g.add_child(r)
	return r


## Whether the phones ring at all (env GUARD_RING=0 turns them off; easy_only keeps them to Dễ).
static func enabled() -> bool:
	if OS.get_environment("GUARD_RING") == "0":
		return false
	return not easy_only or Difficulty.easy


## Tests: a fresh schedule and counters.
static func reset() -> void:
	_next_ms = -1
	rings = 0
	test_now_ms = -1
	easy_only = false


static func _now() -> int:
	return test_now_ms if test_now_ms >= 0 else _clock_ms


static func _gap_ms() -> int:
	if _rng == null:
		_rng = RandomNumberGenerator.new()
		_rng.seed = 7041
	return int(_rng.randf_range(GAP_S.x, GAP_S.y) * 1000.0)


func _ready() -> void:
	CineAudio.sfx(CUE)   # built once (cached) while the mission loads, not on the first ring mid-mission
	player = AudioStreamPlayer3D.new()
	player.name = "Phone"
	player.bus = WeaponAudio.bus()
	player.volume_db = DB
	player.unit_size = 6.0
	player.max_distance = 40.0
	player.position = Vector3(0.25, 1.0, 0.0)
	add_child(player)
	tag = Label3D.new()
	tag.name = "Tag"
	tag.text = TAG
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = false   # review S5: in line of sight only (the 3D ring is the tell, not a tag through walls)
	tag.fixed_size = false
	tag.pixel_size = 0.006
	tag.font_size = 44
	tag.outline_size = 10
	tag.modulate = Color(1.0, 0.92, 0.35)
	tag.position = Vector3(0.0, TAG_Y, 0.0)
	tag.visible = false
	add_child(tag)
	var t := Timer.new()
	t.name = "Tick"
	t.wait_time = POLL_S
	t.autostart = true
	t.timeout.connect(tick)
	add_child(t)
	# the roam above (a cinematic silences the phone): looked up once
	var n: Node = get_parent()
	while n != null:
		if &"cine_player" in n:
			_roam = n
			break
		n = n.get_parent()


func _enter_tree() -> void:
	_live += 1
	if _live == 1 and (_next_ms < 0 or _next_ms < _now()):
		_next_ms = _now() + _gap_ms()


func _exit_tree() -> void:
	_live = maxi(_live - 1, 0)


## The guard can take a call: alive, not knocked out, not alerted.
func can_ring() -> bool:
	var g: Node3D = guard
	if g == null or not is_instance_valid(g) or not g.is_inside_tree():
		return false
	if g.has_method(&"is_defeated") and bool(g.call(&"is_defeated")):
		return false
	if g.has_method(&"is_down") and bool(g.call(&"is_down")):
		return false
	return not bool(g.get(&"is_alerted")) if &"is_alerted" in g else true


func _cine() -> bool:
	return _roam != null and is_instance_valid(_roam) and _roam.get(&"cine_player") != null


func ringing() -> bool:
	return _ring_until >= 0


## 4 Hz: ends a ring (or cuts it when the guard is alerted / down), else rings when the shared schedule is due.
func tick() -> void:
	if _leader == null or not is_instance_valid(_leader.get_ref()) or not (_leader.get_ref() as Node).is_inside_tree():
		_leader = weakref(self)
	if _leader.get_ref() == self:
		_clock_ms += int(POLL_S * 1000.0)
	var now: int = _now()
	if ringing():
		if now >= _ring_until or not can_ring() or _cine():
			_stop()
		return
	if _next_ms < 0 or now < _next_ms or not enabled() or _cine() or not can_ring():
		return
	ring()


## Rings now (tests call it directly too) and moves the shared schedule on.
func ring() -> void:
	var now: int = _now()
	_next_ms = now + _gap_ms()
	var st: AudioStream = CineAudio.sfx(CUE)
	if st != null:
		player.stream = st
		player.play()
	tag.visible = true
	_ring_until = now + int(RING_S * 1000.0)
	rang += 1
	rings += 1
	if OS.get_environment("GUARD_RING_LOG") == "1":
		print("GUARD_RING %d at %.1f s (%s)" % [rings, float(now) / 1000.0, String(guard.name) if guard != null else "?"])


func _stop() -> void:
	_ring_until = -1
	tag.visible = false
	if player.playing:
		player.stop()
