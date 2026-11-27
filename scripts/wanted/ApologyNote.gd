# File: res://scripts/wanted/ApologyNote.gd
# "Bản kiểm điểm" (Wave 10 stream world2, spec 2026-11-17-waves-8-9-master-design.md 10.3 "Punishments"): the other
# punishment after a bust (WantedDirector alternates it with CommunityService). The player stands still beside a
# supervising officer and types LINES apology lines (unaccented, like the spec's "em xin hua khong nem dep vao nguoi di
# duong nua") within TIME_S. Typing uses TypingCore.find_prefix: each word of the line is a "bullet" (the first word
# lowest, so the prefix always locks the next word in order); a full word is done, a wrong letter clears what was typed
# of the word (no penalty but the time). Out of time: again from the first line with one line fewer (never fewer than
# MIN_LINES: no softlock). All lines typed: `completed`, the node frees itself. state "service" meanwhile, like the chore.
# Keys: letters (a-z) and Backspace are read in _input and marked handled, so they never reach the free-roam hotkeys;
# Esc passes through and never skips the note. type_text(s) feeds letters for tests and bots.
class_name ApologyNote
extends Node3D

signal completed
signal restarted(lines: int)
signal word_done(word: String)
signal line_done(index: int)

const TIME_S: float = 45.0
const LINES_N: int = 3
const MIN_LINES: int = 1
const LINES: Array[String] = [
	"em xin hua khong nem dep vao nguoi di duong nua",
	"em se di xe cham lai va dat xe trong khu dan cu",
	"em xin loi chu dan phong va co to truong a",
]
const TITLE: String = "BẢN KIỂM ĐIỂM"
const T_HINT: String = "Gõ từng chữ cho đúng · Sai thì gõ lại chữ đó"
const T_START: String = "Viết bản kiểm điểm đi em, %d dòng trong %d giây."
const T_AGAIN: String = "Hết giờ! Viết lại, lần này %d dòng thôi."
const T_DONE: String = "Được rồi, lần sau đừng vậy nữa nha."
const INK := Color("#1B2A6B")
const PAPER := Color("#F7F3E6")
const PAPER_W: float = 600.0           # the sheet: inside HudSlots' 620 px centre column
const PAPER_H: float = 180.0
const DONE_INK := Color("#8A8F9C")
const WRONG := Color("#D62828")

var player: ThirdPersonController
var roam: Node
var lines_total: int = LINES_N
var line_i: int = 0
var words: Array[Dictionary] = []        # the bullets of the current line: {"word", "lane", "y", "dead"}
var typed: String = ""
var time_left: float = TIME_S
var restarts: int = 0
var mistakes: int = 0
var done: bool = false
var supervisor: Officer
var hud_layer: CanvasLayer
var paper: Panel
var title_label: Label
var line_label: RichTextLabel
var info_label: Label
var _wrong_t: float = 0.0
var _controls_were: bool = true


## Start the note at the player's spot (`role` the supervising officer's role, "guard" on campus).
func start(p: ThirdPersonController, roam_node: Node, role: String = "police") -> void:
	player = p
	roam = roam_node
	_controls_were = player.controls_enabled
	player.controls_enabled = false
	player.velocity = Vector3.ZERO
	supervisor = Officer.new()
	supervisor.setup(role, null, player, 778)
	var at: Vector3 = player.global_position + Vector3(1.6, 0.05, 1.0)
	if roam and roam.has_method("find_free_spot"):
		var f: Variant = roam.call("find_free_spot", at, player.global_position.y, 3)
		if f is Vector3:
			at = (f as Vector3) + Vector3(0.0, 0.05, 0.0)
	supervisor.position = at
	add_child(supervisor)
	supervisor.supervise()
	_build_hud()
	_begin_line(0)
	supervisor.say(T_START % [lines_total, int(TIME_S)])


func _begin_line(i: int) -> void:
	line_i = i
	typed = ""
	words.clear()
	var parts: PackedStringArray = LINES[i].split(" ", false)
	for k: int in parts.size():
		# the first word lowest on the "screen", so find_prefix always picks the next word in order
		words.append({"word": parts[k], "lane": k, "y": 1.0 - float(k) / float(parts.size() + 1), "dead": false})
	_update_hud()


static func _alive(b: Dictionary) -> bool:
	return not bool(b["dead"])


## The next word to type ({} when the line is done).
func next_word() -> Dictionary:
	for b: Dictionary in words:
		if not bool(b["dead"]):
			return b
	return {}


## One typed letter (lower case a-z); true when it fits the next word.
func type_char(c: String) -> bool:
	if done or c.length() != 1:
		return false
	var cand: String = typed + c.to_lower()
	var b: Dictionary = TypingCore.find_prefix(words, cand, _alive)
	if b.is_empty() or not is_same(b, next_word()):
		mistakes += 1
		typed = ""
		_wrong_t = 0.35
		_update_hud()
		return false
	typed = cand
	if typed == String(b["word"]):
		b["dead"] = true
		typed = ""
		word_done.emit(String(b["word"]))
		if next_word().is_empty():
			line_done.emit(line_i)
			if line_i + 1 >= lines_total:
				finish()
				return true
			_begin_line(line_i + 1)
			return true
	_update_hud()
	return true


## Feeds every letter of s (spaces are skipped: words end by themselves). Tests and bots.
func type_text(s: String) -> void:
	for i: int in s.length():
		var c: String = s[i]
		if c != " ":
			type_char(c)


func backspace() -> void:
	if typed != "":
		typed = typed.substr(0, typed.length() - 1)
		_update_hud()


func _process(delta: float) -> void:
	if done:
		return
	time_left -= delta
	_wrong_t = maxf(0.0, _wrong_t - delta)
	if time_left <= 0.0:
		_restart()
	_update_hud()


func _restart() -> void:
	restarts += 1
	lines_total = maxi(MIN_LINES, lines_total - 1)
	time_left = TIME_S
	_begin_line(0)
	if supervisor:
		supervisor.say(T_AGAIN % lines_total)
	restarted.emit(lines_total)


func _input(event: InputEvent) -> void:
	if done or not (event is InputEventKey):
		return
	var k: InputEventKey = event
	if not k.pressed or k.echo:
		return
	if k.keycode == KEY_BACKSPACE:
		backspace()
		get_viewport().set_input_as_handled()
		return
	if k.keycode == KEY_SPACE:
		get_viewport().set_input_as_handled()
		return
	var u: int = k.unicode
	if u >= 65 and u <= 90:
		u += 32
	if u >= 97 and u <= 122:
		type_char(char(u))
		get_viewport().set_input_as_handled()


## Done: `completed`, the controls back, the node frees itself.
func finish() -> void:
	if done:
		return
	done = true
	if supervisor:
		supervisor.say(T_DONE)
	if player and is_instance_valid(player):
		player.controls_enabled = _controls_were
	if hud_layer:
		hud_layer.queue_free()
		hud_layer = null
	set_process(false)
	completed.emit()
	queue_free()


func _exit_tree() -> void:
	if not done and player and is_instance_valid(player):
		player.controls_enabled = _controls_were


# ---------------------------------------------------------------------------
# The sheet of paper
# ---------------------------------------------------------------------------
func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 2
	add_child(hud_layer)
	paper = Panel.new()
	paper.name = "ApologyPaper"
	paper.custom_minimum_size = Vector2(PAPER_W, PAPER_H)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAPER
	sb.border_color = Color("#C9C2AE")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	sb.shadow_size = 8
	paper.add_theme_stylebox_override("panel", sb)
	hud_layer.add_child(paper)
	# Fix round S8: the sheet is a bottom-centre slot (above the key hints and the stamina bar), never over them.
	HudSlots.claim(paper, HudSlots.BOTTOM_CENTER, 6, {"fit": true})
	title_label = _label(paper, 14.0, 26, INK)
	title_label.text = TITLE
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line_label = RichTextLabel.new()
	line_label.name = "ApologyLine"
	line_label.bbcode_enabled = true
	line_label.fit_content = true
	line_label.scroll_active = false
	line_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line_label.position = Vector2(28.0, 62.0)
	line_label.size = Vector2(PAPER_W - 56.0, 70.0)
	line_label.add_theme_font_size_override("normal_font_size", 24)
	line_label.add_theme_color_override("default_color", INK)
	paper.add_child(line_label)
	info_label = _label(paper, 138.0, 16, Color("#4A5068"))
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _label(parent: Control, y: float, size: int, col: Color) -> Label:
	var l := Label.new()
	l.position = Vector2(16.0, y)
	l.size = Vector2(PAPER_W - 32.0, 34.0)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## The line as bbcode: done words grey, the typed part of the next word in ink and underlined, the rest plain.
func line_bbcode() -> String:
	var parts: PackedStringArray = []
	var nxt: Dictionary = next_word()
	for b: Dictionary in words:
		var w: String = String(b["word"])
		if bool(b["dead"]):
			parts.append("[color=#%s]%s[/color]" % [DONE_INK.to_html(false), w])
		elif is_same(b, nxt):
			var col: String = (WRONG if _wrong_t > 0.0 else INK).to_html(false)
			parts.append("[u][b][color=#%s]%s[/color][/b]%s[/u]" % [col, w.substr(0, typed.length()), w.substr(typed.length())])
		else:
			parts.append(w)
	return " ".join(parts)


func _update_hud() -> void:
	if line_label == null:
		return
	line_label.text = line_bbcode()
	var s: int = maxi(0, ceili(time_left))
	info_label.text = "Dòng %d/%d · %d giây · %s" % [line_i + 1, lines_total, s, T_HINT]
