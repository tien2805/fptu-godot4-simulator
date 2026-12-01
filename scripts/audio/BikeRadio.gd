# File: res://scripts/audio/BikeRadio.gd
# The bike radio (Wave 10 stream sound2, spec 2026-11-17-waves-8-9-master-design.md 15.6). A RoamExtras system.
#   [N] on the bike (never in a story mission, a cinematic or the room): off (today's roam track), then each station on
#       the air (RadioData.stations) in turn, then off again. A change plays STATIC_S of the existing static_burst and
#       types a one-line DJ joke in the blip voice (StoryRadio on the Voice bus, a HudSlots label at the bottom).
#   Music: MusicDirector.roam_slot(tod, mounted) asks slot_for() first (registered as MusicDirector.radio), so every
#       roam_music() call of FreeRoam (mount, dismount, the end of a cinematic or a mission) lands on the radio's song.
#       A station plays "radio:<slot>" for its unlocked songs with a file; one with none plays "radio:silence" (static
#       and the DJ only). The next song is warmed WARM_AHEAD_S before the end and cross-faded in ADVANCE_S before it.
#   Getting off: the song stays on for PARK_S, through the 900 Hz low-pass (MusicDirector.park_muffle) and PARK_DB, as if
#       heard from the parked bike; then roam_music() hands over to the roam track and the ambience. Getting back on
#       resumes the song (radio slots keep their own resume point).
#   Heat: at 4 Hz the roam and radio slots get their tension from the wanted stars (the tension filter, spec 15.6); at
#       WANTED_STARS stars or more while riding the optional owner slot roam_wanted takes over (without its file the
#       tension rise alone), and back when the search ends.
# Music is only ever the owner's files: nothing here builds audio (static_burst is an existing SFX cue).
class_name BikeRadio
extends Node

const POLL_S: float = 0.25
const STATIC_S: float = 0.3
const STATIC_DB: float = -12.0
const PARK_S: float = 2.0
const PARK_DB: float = -12.0
const WARM_AHEAD_S: float = 12.0
const ADVANCE_S: float = 1.6
const WANTED_STARS: int = 2
const WANTED_SLOT: String = "roam_wanted"
const SILENT_SLOT: String = "radio:silence"
const TENSION_FOOT: float = 0.15
const TENSION_BIKE: float = 0.3
const TENSION_PER_STAR: float = 0.25
const DJ_SHOW_S: float = 4.5
const DJ_VOICE: String = "generic"
const PARK_KEY: String = "bike_radio_park"

var roam: Node = null
## The stations on the air (refresh()), the one playing (-1 = off), the song index per station id.
var on_air: Array[Dictionary] = []
var station: int = -1
var track_i: Dictionary = {}
## The radio slot the radio plays ("" = off).
var current: String = ""
var changes: int = 0
var advances: int = 0
var last_dj: String = ""
## Tests: the clock in ms (-1 = Time.get_ticks_msec()), and the unlock state (null = StoryChapters' file).
var test_now_ms: int = -1
var test_beats: Variant = null
var test_endings: Variant = null
var _cache_beats: Array = []
var _playable: Dictionary = {}          # station id -> Array[String] of playable songs (refresh())
var _cache_ends: Array = []
var _riding: bool = false
var _park_until: int = -1
var _warmed: String = ""
var _wanted_on: bool = false
var _stars: int = 0
var _static: AudioStreamPlayer
var _static_t: Timer
var _timer: Timer
var _radio: StoryRadio
var _layer: CanvasLayer
var _panel: PanelContainer
var _label: Label
var _dj_left: float = 0.0
var _rng := RandomNumberGenerator.new()


static func attach(r: Node3D) -> Node:
	var b := BikeRadio.new()
	b.name = "BikeRadio"
	b.roam = r
	return b


func _ready() -> void:
	_rng.randomize()
	StoryAudio.warm(["static_burst"])   # the first [N]'s static, built on a worker
	MusicDirector.radio = self
	_static = AudioStreamPlayer.new()
	_static.name = "Static"
	_static.bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
	add_child(_static)
	_static_t = Timer.new()
	_static_t.one_shot = true
	_static_t.timeout.connect(func() -> void: _static.stop())
	add_child(_static_t)
	_radio = StoryRadio.new()
	add_child(_radio)
	_build_label()
	_timer = Timer.new()
	_timer.name = "Tick"
	_timer.wait_time = POLL_S
	_timer.timeout.connect(tick)
	add_child(_timer)
	_timer.start()
	set_process(false)
	DialogueVoice.warm([DJ_VOICE])
	refresh()


func _exit_tree() -> void:
	if MusicDirector.radio == self:
		MusicDirector.radio = null
	var md: MusicDirector = _md()
	if md != null:
		md.park_muffle(false)
		md.duck_release(PARK_KEY, 0.0)


func _build_label() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "RadioLayer"
	_layer.layer = 6
	add_child(_layer)
	_panel = PanelContainer.new()
	_panel.name = "RadioDJ"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.02, 0.12, 0.78)
	sb.border_color = Color(0.95, 0.35, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	_panel.add_theme_stylebox_override("panel", sb)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 17)
	_label.add_theme_color_override("font_color", Color(1.0, 0.92, 1.0))
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(420.0, 0.0)
	_panel.add_child(_label)
	_layer.add_child(_panel)
	_panel.visible = false
	HudSlots.claim(_panel, HudSlots.BOTTOM_CENTER, 30, {"fit": true})


func _now() -> int:
	return test_now_ms if test_now_ms >= 0 else Time.get_ticks_msec()


func _md() -> MusicDirector:
	var fx: Node = get_tree().root.get_node_or_null(^"GameFX") if is_inside_tree() else null
	var m: Variant = fx.get(&"music") if fx != null else null
	return m as MusicDirector if m is MusicDirector else null


func _valid_roam() -> bool:
	return roam != null and is_instance_valid(roam)


func mounted() -> bool:
	return _valid_roam() and bool(roam.get(&"mounted"))


func in_mission() -> bool:
	return _valid_roam() and roam.has_method(&"story_mission_active") and bool(roam.call(&"story_mission_active"))


func blocked() -> bool:
	if not _valid_roam():
		return true
	# HudSlots holds: a story mission or a side activity (races, deliveries) owns the screen and its own music
	return roam.get(&"cine_player") != null or in_mission() or bool(roam.get_meta(&"in_room", false)) or HudSlots.quiet()


func stars() -> int:
	var w: Variant = roam.get(&"wanted") if _valid_roam() else null
	if w is Object and is_instance_valid(w) and &"stars" in (w as Object):
		return int((w as Object).get(&"stars"))
	return 0


# ---------------------------------------------------------------------------
# Stations
# ---------------------------------------------------------------------------
## Re-reads the unlock state and the stations on the air (a station that left the air turns the radio off).
func refresh() -> void:
	var beats: Array = test_beats if test_beats is Array else StoryChapters.unlocked_beats()
	var ends: Array = test_endings if test_endings is Array else Array(StoryChapters.reached_endings())
	var cur_id: String = String(on_air[station]["id"]) if station >= 0 and station < on_air.size() else ""
	on_air = RadioData.stations(beats, ends)
	station = -1
	for i: int in on_air.size():
		if String(on_air[i]["id"]) == cur_id:
			station = i
	if station < 0:
		current = ""
	_cache_beats = beats
	_cache_ends = ends
	# the playable songs per station, read from disk here only ([N], the radio's start, getting on the bike): the owner
	# adds files between sessions, not during a ride
	_playable.clear()
	for st: Dictionary in on_air:
		_playable[String(st["id"])] = RadioData.playable(String(st["id"]), beats, ends)



func station_id() -> String:
	return String(on_air[station]["id"]) if station >= 0 and station < on_air.size() else ""


func station_name() -> String:
	return String(on_air[station]["name"]) if station >= 0 and station < on_air.size() else ""


## The playable songs of the current station (the list refresh() made: no folder listing or file check per tick).
func songs() -> Array[String]:
	if station < 0:
		return [] as Array[String]
	var l: Variant = _playable.get(station_id(), null)
	return l if l is Array[String] else ([] as Array[String])


## The radio slot of the station's current song, or SILENT_SLOT when it has none.
func _song_slot() -> String:
	var list: Array[String] = songs()
	if list.is_empty():
		return SILENT_SLOT
	var i: int = int(track_i.get(station_id(), 0)) % list.size()
	return MusicDirector.RADIO_PREFIX + list[i]


func _next_slot() -> String:
	var list: Array[String] = songs()
	if list.is_empty():
		return SILENT_SLOT
	var i: int = (int(track_i.get(station_id(), 0)) + 1) % list.size()
	return MusicDirector.RADIO_PREFIX + list[i]


## [N]: off -> each station on the air -> off. Returns false when the radio may not change now.
func cycle() -> bool:
	if not mounted() or blocked():
		return false
	refresh()
	station += 1
	if station >= on_air.size():
		station = -1
	current = _song_slot() if station >= 0 else ""
	_warmed = ""
	changes += 1
	_static_burst()
	if station >= 0:
		var dj: Array = on_air[station]["dj"]
		var line: String = String(dj[_rng.randi() % dj.size()])
		if current == SILENT_SLOT:
			line += " " + RadioData.T_NO_SONG
		show_dj("", line)   # every DJ line names its station
	else:
		show_dj("", RadioData.T_OFF)
	if roam.has_method(&"roam_music"):
		roam.call(&"roam_music")
	return true


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo \
			and (e as InputEventKey).keycode == KEY_N:
		if cycle() and is_inside_tree():
			get_viewport().set_input_as_handled()


func _static_burst() -> void:
	var st: AudioStream = StoryAudio.stream("static_burst")
	if st == null or not _static.is_inside_tree():
		return
	_static.stream = st
	_static.volume_db = STATIC_DB
	_static.play()
	_static_t.start(STATIC_S)


func show_dj(head: String, line: String) -> void:
	last_dj = head + line
	if _label == null:
		return
	_panel.visible = true
	_radio.type_text(_label, head, line, "", DJ_VOICE)
	_dj_left = DJ_SHOW_S
	set_process(true)


func dj_visible() -> bool:
	return _panel != null and _panel.visible


## Only while a DJ line is on screen: the typing on the frame clock, then the panel hides.
func _process(dt: float) -> void:
	_radio.step(dt)
	_dj_left -= dt
	if _dj_left <= 0.0 or blocked():
		_panel.visible = false
		set_process(false)


# ---------------------------------------------------------------------------
# MusicDirector.roam_slot asks this ("" = the plain roam track)
# ---------------------------------------------------------------------------
func slot_for(_tod: String, is_mounted: bool) -> String:
	if not _valid_roam() or blocked():
		_riding = false
		_end_park(false)
		return ""
	if is_mounted:
		_end_park(false)
		if not _riding:
			refresh()   # getting on: the station lists re-read once (not per tick)
			if station >= 0 and current != "" and current != SILENT_SLOT and not songs().has(current.trim_prefix(MusicDirector.RADIO_PREFIX)):
				current = _song_slot()
		_riding = true
		if stars() >= WANTED_STARS and RadioData.has_file(WANTED_SLOT):
			_wanted_on = true
			return WANTED_SLOT
		_wanted_on = false
		return current
	# on foot: the parked bike's song for PARK_S, then the roam track
	if _riding and current != "":
		_riding = false
		_start_park()
		return current
	_riding = false
	if _park_until >= 0:
		return current
	return ""


func parked() -> bool:
	return _park_until >= 0


func _start_park() -> void:
	_park_until = _now() + int(PARK_S * 1000.0)
	var md: MusicDirector = _md()
	if md != null:
		md.park_muffle(true)
		md.duck_request(PARK_KEY, PARK_DB, 0.4)


func _end_park(hand_over: bool) -> void:
	if _park_until < 0:
		return
	_park_until = -1
	var md: MusicDirector = _md()
	if md != null:
		md.park_muffle(false)
		md.duck_release(PARK_KEY, 0.6)
	if hand_over and _valid_roam() and roam.has_method(&"roam_music"):
		roam.call(&"roam_music")


# ---------------------------------------------------------------------------
# Tick (4 Hz)
# ---------------------------------------------------------------------------
func tick() -> void:
	if not _valid_roam():
		return
	var md: MusicDirector = _md()
	var stop: bool = blocked()
	# the parked bike: a cinematic or a mission started by the dismount ends it at once, with no hand-over; the hand-over
	# only while the parked song is still the director's slot (nothing else took the music meanwhile)
	if _park_until >= 0 and (stop or _now() >= _park_until):
		_end_park(not stop and md != null and md.slot == current)
	if md == null or stop:
		return
	var s: int = stars()
	var ride: bool = mounted()
	# the wanted slot: in at WANTED_STARS while riding, out when the search ends
	if ride and s != _stars:
		var want: bool = s >= WANTED_STARS and RadioData.has_file(WANTED_SLOT)
		if want != _wanted_on and roam.has_method(&"roam_music"):
			roam.call(&"roam_music")
	_stars = s
	var slot: String = md.slot
	if slot.begins_with("roam_") or MusicDirector.is_radio(slot):
		md.set_tension(clampf((TENSION_BIKE if ride else TENSION_FOOT) + TENSION_PER_STAR * float(s), 0.0, 1.0))
	# the next song: warmed ahead, cross-faded in before the end
	if ride and current != "" and current != SILENT_SLOT and slot == current and not md.players.is_empty():
		var p: AudioStreamPlayer = md.players[md.cur]
		if p.playing and p.stream != null:
			var left: float = p.stream.get_length() - p.get_playback_position()
			var nxt: String = _next_slot()
			if left < WARM_AHEAD_S and _warmed != nxt:
				_warmed = nxt
				MusicDirector.warm([nxt])
			if left < ADVANCE_S:
				advance()


## Moves to the station's next song (cross-faded through roam_music).
func advance() -> void:
	if station < 0:
		return
	track_i[station_id()] = int(track_i.get(station_id(), 0)) + 1
	current = _song_slot()
	advances += 1
	if _valid_roam() and roam.has_method(&"roam_music"):
		roam.call(&"roam_music")
