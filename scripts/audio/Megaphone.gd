# File: res://scripts/audio/Megaphone.gd
# A vendor's megaphone (Wave 10 stream sound2, spec 2026-11-17-waves-8-9-master-design.md 15.7; the contract of the
# Wave 10 brief that world2's xe loa phường van and mischief2's gag 7 use):
#   Megaphone.attach(parent: Node3D, cry: String) -> Megaphone   a 3D emitter under `parent`, crying `cry`
#   say(text: String)                                             a one-off line now (the longer cry when honked at)
# The recorded cry is gibberish in the right tones: DialogueVoice turns each word into one blip along its tone contour
# (so "Bánh mì Sài Gòn đặc biệt thơm bơ" sounds like the real cry without a real voice), played on the "Loa" bus
# (band-pass 500 to 3 000 Hz with drive), the cry repeated with a GAP_S pause while `crying`. A Label3D shows the line
# over the emitter while it speaks (readability; `show_text` = false hides it). No real voice, no music.
# Silent while the roam above it plays a cinematic or runs a story mission (it finds the roam among its ancestors).
# Words step on a Timer while speaking, nothing runs between lines.
class_name Megaphone
extends Node3D

const GAP_S: float = 2.0
const WORD_S: float = 0.19
const VOICE: String = "chu_bay"
const DB: float = -2.0
const RANGE_M: float = 60.0
const TEXT_RANGE_M: float = 26.0

## The cry repeated while `crying`.
var cry: String = ""
var crying: bool = true
var voice: String = VOICE
var show_text: bool = true
var player: AudioStreamPlayer3D
var label: Label3D
## Words blipped and lines finished (tests).
var words_spoken: int = 0
var lines_done: int = 0
## The line being spoken ("" = between lines) and whether it came from say().
var line: String = ""
var _words: PackedStringArray = []
var _wi: int = 0
var _said: bool = false
var _queued: String = ""
var _timer: Timer
var _roam: Node = null


static func attach(parent: Node3D, cry_text: String) -> Megaphone:
	var m := Megaphone.new()
	m.name = "Megaphone"
	m.cry = cry_text
	if parent != null:
		parent.add_child(m)
		m.position = Vector3(0.0, 1.7, 0.0)
	return m


func _ready() -> void:
	DialogueVoice.warm([voice])
	player = AudioStreamPlayer3D.new()
	player.name = "Loa"
	player.bus = AmbienceSynth.loa_bus()
	player.unit_size = 7.0
	player.max_distance = RANGE_M
	player.volume_db = DB
	add_child(player)
	label = Label3D.new()
	label.name = "LoaText"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.0035
	label.font_size = 44
	label.outline_size = 10
	label.modulate = Color(1.0, 0.95, 0.75)
	label.position = Vector3(0.0, 0.55, 0.0)
	label.visibility_range_end = TEXT_RANGE_M
	label.visible = false
	add_child(label)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(_step)
	add_child(_timer)
	var n: Node = get_parent()
	while n != null:
		if &"cine_player" in n:
			_roam = n
			break
		n = n.get_parent()
	_timer.start(randf_range(0.3, 1.2))


## Speaks `text` now (it cuts the cry short); the cry resumes GAP_S after it.
func say(text: String) -> void:
	if text.strip_edges() == "":
		return
	_queued = text
	if is_inside_tree() and _timer != null:
		_timer.start(0.05)


## true while the roam above it is in a cinematic, a story mission or the room (home's in_room meta).
func quiet() -> bool:
	if _roam == null or not is_instance_valid(_roam):
		return false
	if _roam.get(&"cine_player") != null or bool(_roam.get_meta(&"in_room", false)):
		return true
	return _roam.has_method(&"story_mission_active") and bool(_roam.call(&"story_mission_active"))


func speaking() -> bool:
	return line != ""


func _begin(text: String, said: bool) -> void:
	line = text
	_said = said
	_words = DialogueVoice.new_words(text, 0, text.length())
	_wi = 0
	if label:
		label.text = text
		label.visible = show_text and not quiet()


func _step() -> void:
	if _queued != "":
		_begin(_queued, true)
		_queued = ""
	elif line == "":
		if not crying or cry == "":
			if label:
				label.visible = false
			return
		_begin(cry, false)
	if _wi >= _words.size():
		line = ""
		lines_done += 1
		if label:
			label.visible = false
		_timer.start(GAP_S)
		return
	var w: String = _words[_wi]
	_wi += 1
	if quiet():
		if label:
			label.visible = false
	else:
		var st: AudioStream = DialogueVoice.blip(voice, w)
		if st != null and player.is_inside_tree():
			player.stream = st
			player.pitch_scale = 1.0 + 0.03 * float(_wi % 3)
			player.play()
		words_spoken += 1
	_timer.start(WORD_S * (1.5 if w.length() > 4 else 1.0))
