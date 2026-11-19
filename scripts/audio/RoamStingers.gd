# File: res://scripts/audio/RoamStingers.gd
# Stingers for the free-roam systems that were mute (Wave 8 stream sound, spec 2026-11-17-waves-8-9-master-design.md
# 15.4). A RoamExtras system: it only listens to signals that exist, plus a 4 Hz check of the police bikes.
#   wanted       stars_changed -> a rising blip a step higher per star, a falling one on a drop; cleared -> "success";
#                busted -> the stamp slam (toang_sting) and the music cut dead with record_scratch
#   officers     Officer.spotted -> the pea whistle in 3D from him, once per officer per WHISTLE_GAP_S
#   police bikes up to MAX_SIRENS looping 3D sirens (alarm_siren pitched up) on the nearest bikes riding at the player,
#                checked at 4 Hz, off when the rider gets off (police_arrived) or in a cinematic
#   wheels       RadialWheel opened / closed / cycled and a tick per highlighted segment while open (pitch by segment)
#   phone        StoryPhone.opened_changed; text_received and tab_changed when the phone has them
#   traffic      RoamTraffic.blocked(index, secs) when it exists (spec 10.1): the horn wav, random pitch, 3D, one per
#                HORN_GAP_S in the scene
#   Progress     marked "prank" -> a rubber stamp, "card" -> a card flip; leveled "class.*" -> the school drum; earned ->
#                "cash"
# Officers, wheels and phones built later (a new officer, the prank wheel) are caught with SceneTree.node_added.
# Silent while roam.cine_player != null. Its players run while the tree is paused (the bust stamp pauses it).
# The mission-failed trombone and the big-choice heartbeat live in StoryFail / StoryChoice (they also run in the lairs).
class_name RoamStingers
extends Node

const WHISTLE_GAP_S: float = 6.0
const HORN_GAP_S: float = 3.0
const MAX_SIRENS: int = 2
const SIREN_PITCH: float = 1.25
const SIREN_DB: float = -4.0
const POLL_S: float = 0.25
const UI_DB: float = -10.0
const STAR_DB: float = -6.0
const WORLD_DB: float = 0.0
const HORN_FILE: String = "res://assets/audio/bike_horn.wav"
const SEMI: float = 1.0594630943592953

var roam: Node = null
var wanted: Node = null
var traffic: Node = null
var stars_seen: int = 0
var sirens: Array[AudioStreamPlayer3D] = []
## Vehicle index each siren is on (-1 = free).
var siren_on: PackedInt32Array = []
var horns: int = 0
var whistles: int = 0
var _busts_seen: int = 0

var _ui: Array[AudioStreamPlayer] = []
var _ui_next: int = 0
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_next: int = 0
var _p3: Array[AudioStreamPlayer3D] = []
var _p3_next: int = 0
## Open wheels: instance id -> highlighted segment (ids, so a wheel freed while open is dropped safely).
var _open_wheels: Dictionary = {}
var _wheels: Dictionary = {}   # instance id -> true (hooked once)
var _last_horn_ms: int = -100000
var _horn: AudioStream = null
var _poll: Timer
var _rng := RandomNumberGenerator.new()
## Tests: the clock in ms (-1 = Time.get_ticks_msec()).
var test_now_ms: int = -1


static func attach(r: Node3D) -> Node:
	var s := RoamStingers.new()
	s.name = "RoamStingers"
	s.roam = r
	return s


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	StingerAudio.warm()
	for i: int in 3:
		_ui.append(_mk(AudioStreamPlayer.new(), &"UI" if AudioServer.get_bus_index("UI") >= 0 else &"Master") as AudioStreamPlayer)
	for i2: int in 2:
		_sfx.append(_mk(AudioStreamPlayer.new(), WeaponAudio.bus()) as AudioStreamPlayer)
	for i3: int in 3:
		var p3: AudioStreamPlayer3D = _mk(AudioStreamPlayer3D.new(), WeaponAudio.bus()) as AudioStreamPlayer3D
		p3.unit_size = 8.0
		p3.max_distance = 90.0
		_p3.append(p3)
	_poll = Timer.new()
	_poll.wait_time = POLL_S
	_poll.process_mode = Node.PROCESS_MODE_PAUSABLE
	_poll.timeout.connect(_poll_sirens)
	add_child(_poll)
	_poll.start()
	set_process(false)
	if roam != null:
		hook_roam(roam)
	get_tree().node_added.connect(_on_node_added)


func _mk(p: Node, bus: StringName) -> Node:
	p.set(&"bus", bus)
	add_child(p)
	return p


## Connects the roam's systems (also usable by a test on a fake roam).
func hook_roam(r: Node) -> void:
	roam = r
	wanted = r.get(&"wanted") as Node
	if wanted != null:
		stars_seen = int(wanted.get(&"stars"))
		wanted.connect(&"stars_changed", _on_stars)
		wanted.connect(&"cleared", _on_cleared)
		wanted.connect(&"busted", _on_busted)
		_busts_seen = _busts()
		if wanted.has_signal(&"service_started"):
			wanted.connect(&"service_started", _on_service_started)
	traffic = r.get(&"traffic") as Node
	if traffic != null:
		if traffic.has_signal(&"police_arrived"):
			traffic.connect(&"police_arrived", _on_police_arrived)
		if traffic.has_signal(&"blocked"):   # spec 10.1 (stream ride): absent until it lands
			traffic.connect(&"blocked", _on_blocked)
	for key: StringName in [&"weapon_wheel", &"emote_wheel"]:
		var w: Variant = r.get(key)
		if w is RadialWheel:
			hook_wheel(w)
	var sr: Variant = r.get(&"story_roam")
	if sr is Object and is_instance_valid(sr) and (sr as Object).get(&"phone") is StoryPhone:
		hook_phone((sr as Object).get(&"phone"))
	var b: Node = Progress.bus()
	if b != null and not b.is_connected(&"marked", _on_marked):
		b.connect(&"marked", _on_marked)
		b.connect(&"leveled", _on_leveled)
		b.connect(&"earned", _on_earned)


func _on_node_added(n: Node) -> void:
	if n is Officer:
		hook_officer(n)
	elif n is RadialWheel:
		hook_wheel(n)
	elif n is StoryPhone:
		hook_phone(n)


func hook_officer(o: Node) -> void:
	if o.has_signal(&"spotted") and not o.is_connected(&"spotted", _on_spotted):
		o.connect(&"spotted", _on_spotted)


func hook_wheel(w: RadialWheel) -> void:
	if _wheels.has(w.get_instance_id()):
		return
	_wheels[w.get_instance_id()] = true
	w.opened.connect(_on_wheel_opened.bind(w))
	w.closed.connect(_on_wheel_closed.bind(w))
	w.cycled.connect(_on_wheel_cycled)


func hook_phone(ph: Node) -> void:
	if ph.is_connected(&"opened_changed", _on_phone):
		return
	ph.connect(&"opened_changed", _on_phone)
	if ph.has_signal(&"text_received"):
		ph.connect(&"text_received", func(_a: Variant = null, _b: Variant = null) -> void: _ui_cue("phone_text"))
	if ph.has_signal(&"tab_changed"):
		ph.connect(&"tab_changed", func(_a: Variant = null) -> void: _ui_cue("phone_tab"))


func quiet() -> bool:
	return roam != null and is_instance_valid(roam) and roam.get(&"cine_player") != null


func _now() -> int:
	return test_now_ms if test_now_ms >= 0 else Time.get_ticks_msec()


# ---------------------------------------------------------------------------
# Players
# ---------------------------------------------------------------------------
func _ui_cue(cue: String, db: float = UI_DB, pitch: float = 1.0) -> void:
	if quiet():
		return
	StingerAudio.play_on(_ui[_ui_next], cue, db, pitch)
	_ui_next = (_ui_next + 1) % _ui.size()


func _sfx_cue(cue: String, db: float = 0.0, pitch: float = 1.0) -> void:
	if quiet():
		return
	StingerAudio.play_on(_sfx[_sfx_next], cue, db, pitch)
	_sfx_next = (_sfx_next + 1) % _sfx.size()


func _world_cue(cue: String, at: Vector3, db: float = WORLD_DB, pitch: float = 1.0, st: AudioStream = null) -> void:
	if quiet():
		return
	var p: AudioStreamPlayer3D = _p3[_p3_next]
	_p3_next = (_p3_next + 1) % _p3.size()
	p.global_position = at
	if st != null:
		p.stream = st
		p.volume_db = db
		p.pitch_scale = pitch
		p.play()
		StingerAudio.note(cue)
	else:
		StingerAudio.play_on(p, cue, db, pitch)


## GameFX's synthesized bank ("success", "cash", "drum"), through the tree (no compile-time dependency on the autoload).
func _fx(cue: String, db: float) -> void:
	if quiet():
		return
	var fx: Node = get_tree().root.get_node_or_null(^"GameFX") if is_inside_tree() else null
	if fx != null and fx.has_method(&"play_sfx"):
		fx.call(&"play_sfx", cue, db)
	StingerAudio.note(cue)


# ---------------------------------------------------------------------------
# Wanted
# ---------------------------------------------------------------------------
func _on_stars(stars: int) -> void:
	if stars > stars_seen:
		_sfx_cue("star_up", STAR_DB, pow(SEMI, 2.0 * float(clampi(stars, 1, 5) - 1)))
	elif stars < stars_seen and stars > 0:
		_sfx_cue("star_down", STAR_DB, pow(SEMI, 2.0 * float(clampi(stars, 1, 5) - 1)))
	stars_seen = stars


func _on_cleared() -> void:
	stars_seen = 0
	var busts: int = _busts()
	if busts != _busts_seen:   # the clear() at the end of community service: the bust was no success
		_busts_seen = busts
		return
	_sfx_cue("star_down", STAR_DB)
	_fx("success", -6.0)


func _busts() -> int:
	var b: Variant = wanted.get(&"busts") if wanted != null and is_instance_valid(wanted) else null
	return int(b) if b is int else 0


## Community service started: if the bed is still cut from the bust (the busted cinematic did not start, so nothing
## restarted it), the roam music comes back.
func _on_service_started(_on_campus: bool = false) -> void:
	var fx: Node = get_tree().root.get_node_or_null(^"GameFX") if is_inside_tree() else null
	var md: Variant = fx.get(&"music") if fx != null else null
	if md is MusicDirector and (md as MusicDirector).target_gain <= 0.0 and roam != null and roam.has_method(&"roam_music"):
		roam.call(&"roam_music")
		StingerAudio.note("roam_music")


func _on_busted(_catcher: String) -> void:
	_stop_sirens()
	_sfx_cue("toang_sting", -2.0)
	_sfx_cue("record_scratch", -4.0)
	var fx: Node = get_tree().root.get_node_or_null(^"GameFX")
	var md: Variant = fx.get(&"music") if fx != null else null
	if md is MusicDirector:
		(md as MusicDirector).stop(false)   # cut dead (the bust cinematic and the roam music restart it after)


func _on_spotted(o: Node) -> void:
	if not (o is Node3D) or not is_instance_valid(o):
		return
	var last: int = int(o.get_meta(&"whistle_ms", -100000))
	if _now() - last < int(WHISTLE_GAP_S * 1000.0):
		return
	o.set_meta(&"whistle_ms", _now())
	whistles += 1
	_world_cue("whistle", (o as Node3D).global_position + Vector3(0.0, 1.6, 0.0), -2.0)


# ---------------------------------------------------------------------------
# Police bikes: up to MAX_SIRENS looping sirens, parented to the nearest riding bikes (4 Hz)
# ---------------------------------------------------------------------------
func _poll_sirens() -> void:
	if traffic == null or not is_instance_valid(traffic):
		return
	if quiet():
		_stop_sirens()
		return
	var vs: Array = traffic.get(&"vehicles")
	var want: Array[int] = []
	var player: Node3D = roam.get(&"player") as Node3D if roam != null else null
	var at: Vector3 = player.global_position if player != null else Vector3.ZERO
	var dists: Array[float] = []
	for i: int in vs.size():
		var c: Object = vs[i]
		if c == null or not bool(c.get(&"police")) or not bool(c.get(&"active")) or String(c.get(&"police_state")) != "ride":
			continue
		var body: Node3D = c.get(&"body") as Node3D
		if body == null or not is_instance_valid(body):
			continue
		var d: float = at.distance_squared_to(body.global_position)
		var k: int = 0
		while k < dists.size() and dists[k] <= d:
			k += 1
		dists.insert(k, d)
		want.insert(k, i)
	if want.size() > MAX_SIRENS:
		want.resize(MAX_SIRENS)
	# free the sirens no longer wanted, then put the wanted bikes on free sirens
	for s: int in siren_on.size():
		if siren_on[s] >= 0 and not (siren_on[s] in want):
			_siren_off(s)
	for idx: int in want:
		if idx in siren_on:
			continue
		_siren_onto(idx, (vs[idx] as Object).get(&"body") as Node3D)


func _siren_onto(idx: int, body: Node3D) -> void:
	var s: int = siren_on.find(-1)
	if s < 0:
		if sirens.size() >= MAX_SIRENS:
			return
		var p := AudioStreamPlayer3D.new()
		p.bus = WeaponAudio.bus()
		p.unit_size = 10.0
		p.max_distance = 140.0
		sirens.append(p)
		siren_on.append(-1)
		s = sirens.size() - 1
	var sp: AudioStreamPlayer3D = sirens[s]
	if not is_instance_valid(sp):
		sp = AudioStreamPlayer3D.new()
		sp.bus = WeaponAudio.bus()
		sirens[s] = sp
	if sp.get_parent() != null:
		sp.get_parent().remove_child(sp)
	body.add_child(sp)
	sp.position = Vector3(0.0, 1.2, 0.0)
	sp.stream = StingerAudio.stream("alarm_siren")
	sp.volume_db = SIREN_DB + StingerAudio.scare_db("alarm_siren")
	sp.pitch_scale = SIREN_PITCH + 0.03 * float(s)
	sp.play()
	siren_on[s] = idx
	StingerAudio.note("siren")


func _siren_off(s: int) -> void:
	siren_on[s] = -1
	var sp: AudioStreamPlayer3D = sirens[s]
	if is_instance_valid(sp):
		sp.stop()
		if sp.get_parent() != null and sp.get_parent() != self:
			sp.get_parent().remove_child(sp)
		add_child(sp)


func _stop_sirens() -> void:
	for s: int in siren_on.size():
		if siren_on[s] >= 0:
			_siren_off(s)


func sirens_playing() -> int:
	var n: int = 0
	for s: int in siren_on.size():
		if siren_on[s] >= 0 and is_instance_valid(sirens[s]) and sirens[s].playing:
			n += 1
	return n


func _on_police_arrived(idx: int, _at: Vector3) -> void:
	var s: int = siren_on.find(idx)
	if s >= 0:
		_siren_off(s)


func _exit_tree() -> void:
	# a siren parented to a bike body goes back to be freed with us
	for s: int in sirens.size():
		if is_instance_valid(sirens[s]) and sirens[s].get_parent() != self:
			sirens[s].get_parent().remove_child(sirens[s])
			sirens[s].free()


# ---------------------------------------------------------------------------
# Traffic horn (RoamTraffic.blocked, spec 10.1)
# ---------------------------------------------------------------------------
func _on_blocked(idx: int, _secs: float = 0.0) -> void:
	if _now() - _last_horn_ms < int(HORN_GAP_S * 1000.0) or traffic == null:
		return
	var vs: Array = traffic.get(&"vehicles")
	if idx < 0 or idx >= vs.size():
		return
	var body: Node3D = (vs[idx] as Object).get(&"body") as Node3D
	if body == null or not is_instance_valid(body):
		return
	if _horn == null:
		var fx: Node = get_tree().root.get_node_or_null(^"GameFX")
		if fx != null and fx.has_method(&"load_wav"):
			_horn = fx.call(&"load_wav", HORN_FILE)
	if _horn == null:
		return
	_last_horn_ms = _now()
	horns += 1
	_world_cue("horn", body.global_position + Vector3(0.0, 1.0, 0.0), -3.0, _rng.randf_range(0.85, 1.2), _horn)


# ---------------------------------------------------------------------------
# Wheels and phone
# ---------------------------------------------------------------------------
func _on_wheel_opened(w: RadialWheel) -> void:
	_ui_cue("wheel_open", UI_DB - 2.0)
	_open_wheels[w.get_instance_id()] = w.highlight
	set_process(true)


func _on_wheel_closed(changed: bool, w: RadialWheel) -> void:
	_ui_cue("wheel_close" if not changed else "wheel_tick", UI_DB - 2.0, 0.8 if changed else 1.0)
	_open_wheels.erase(w.get_instance_id())
	set_process(not _open_wheels.is_empty())


func _on_wheel_cycled(step: int) -> void:
	_ui_cue("wheel_tick", UI_DB, 1.12 if step > 0 else 0.9)


## Only while a wheel is open: a tick when the highlighted segment changes (pitch by segment).
func _process(_d: float) -> void:
	for id: int in _open_wheels.keys():
		var w: RadialWheel = instance_from_id(id) as RadialWheel
		if w == null:
			_open_wheels.erase(id)   # freed while open (it never sent closed): stop watching it
			continue
		var hl: int = w.highlight
		if hl != int(_open_wheels[id]):
			_open_wheels[id] = hl
			if hl >= 0:
				_ui_cue("wheel_tick", UI_DB, pow(SEMI, float(hl)))
	if _open_wheels.is_empty():
		set_process(false)


func _on_phone(open: bool) -> void:
	_ui_cue("phone_open" if open else "phone_close", UI_DB - 2.0)


# ---------------------------------------------------------------------------
# Progress
# ---------------------------------------------------------------------------
func _on_marked(group: String, _id: String) -> void:
	if group == "prank":
		_ui_cue("stamp", -6.0)
	elif group == "card":
		_ui_cue("card_flip", -6.0)


func _on_leveled(id: String, _level: int) -> void:
	if id.begins_with("class."):
		_fx("drum", -4.0)


func _on_earned(_amount: int, _reason: String) -> void:
	_fx("cash", -6.0)
