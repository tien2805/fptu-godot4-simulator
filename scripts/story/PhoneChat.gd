# File: res://scripts/story/PhoneChat.gd
# A hangout's chat inside the phone's "Tin nhắn" thread (Wave 9 stream allies, spec 2026-11-17-waves-8-9-master-design.md
# 6.1, 6.3). StoryAllies.start has already committed the hangout (slot, rank, ability, gift); this node only plays it:
#   - each bubble: "<Phúc> đang nhập..." for a moment, then the text types out with the speaker's blip voice
#     (StoryRadio on the UI bus: the existing typing speed), then a read pause and the next bubble. [E], [Space] or a
#     click on the thread skips the typing, then the pause. Each shown bubble is added to director.texts as a read
#     message (the hero's own carry "me": true), so the thread keeps the conversation.
#   - the reply: two buttons under the thread ([1] / [2] or a click); the pick is the hero's bubble, then the ally answers.
#     Flavour only: both answers rank up.
#   - [Esc] held SKIP_HOLD_S skips to the end (the rank already counts).
#   - the card: "THÂN HƠN: PHÚC · BẬC 2", "MỞ NĂNG LỰC: Hóng hớt", the ability's line, the gift, and the two buttons of
#     spec 5.1: "TỚI TỐI LUÔN" ([Enter], director.end_free_beat() when the director has it) and "ĐI CHƠI TIẾP".
#     Review B2 (night falls only when the player says so): [Enter] never advances a bubble, and the card's buttons and
#     its [Enter] arm CARD_ARM_S after it shows; an [Enter] counts only after CARD_ARM_S without one, so pressing it
#     over and over through the chat never presses TỚI TỐI LUÔN.
# It pauses while the phone is closed or shows another page or thread; freed early (the phone closed under a cinematic,
# the scene left) it adds what was not shown yet, so the thread is complete. StoryPhone owns it (phone.chat), routes keys
# to handle_key() and calls decorate(list) at the end of the thread view, so a refresh never loses the chat's widgets.
# opts (tests): manual (no _process: the test calls step(dt)).
class_name PhoneChat
extends Node

signal finished(id: String, rank: int)
signal closed(to_night: bool)

const TYPING_S: float = 0.45          # "đang nhập..." before a bubble
const TYPING_PER_CHAR: float = 0.008
const READ_S: float = 0.8             # the pause after a bubble finished typing
const READ_PER_CHAR: float = 0.03
const SKIP_HOLD_S: float = 0.6
const CARD_ARM_S: float = 0.4        # review B2: the card's buttons and [Enter] wait this long, and [Enter] this long quiet
const T_TYPING: String = "%s đang nhập..."
const T_CARD: String = "THÂN HƠN: %s · BẬC %d"
const T_ABILITY: String = "MỞ NĂNG LỰC: %s"
const T_GIFT: String = "+%d Cóc Vàng · lì xì"
const T_NIGHT: String = "[Enter] %s"
## Review S4: the button names where the free time ends (stream week's beat "after_tod"; Day 4 ends at noon) and, on a
## free day after an ending that is already night, the bed.
const T_TO_NIGHT: String = "TỚI TỐI LUÔN"
const T_TO_NOON: String = "TỚI TRƯA LUÔN"
const T_TO_BED: String = "ĐI NGỦ"
const T_STAY: String = "ĐI CHƠI TIẾP"
const T_HINT: String = "[E] tiếp · giữ [Esc] bỏ qua"
const T_PICK: String = "[%d] %s"
const GOLD := Color("#F1C40F")
const MUTED := Color("#B8A9D9")

var phone: StoryPhone
var director: Object
var ally: String = ""
var sender: String = ""
var rank: int = 0
var data: Dictionary = {}
var scene: Dictionary = {}
var manual: bool = false
## "typing" | "show" | "read" | "choice" | "card" | "done"
var state: String = "typing"
var pick: int = -1
var shown: int = 0                 # bubbles added to the thread so far
var script_lines: Array = []       # [[speaker, text], ...] up to the choice (with the greeting), then the rest after it
var t: float = 0.0
var wait_s: float = 0.0
var skip_t: float = -1.0
var card_t: float = 0.0            # time the card has shown (live)
var _enter_gap: float = 99.0       # time since the last [Enter] press
var typer: StoryRadio
var typing_label: Label = null
var _last_bubble: Label = null
var _voice_ally: String = ""
var _voice_me: String = ""


func setup(p: StoryPhone, res: Dictionary, opts: Dictionary = {}) -> void:
	phone = p
	director = p.director if p != null else null
	data = res
	ally = String(res.get("id", ""))
	sender = StoryAllies.name_of(ally)
	rank = int(res.get("rank", 0))
	scene = res.get("scene", {})
	manual = bool(opts.get("manual", false))
	name = "PhoneChat"
	process_mode = Node.PROCESS_MODE_ALWAYS
	script_lines = []
	if bool(res.get("greet", false)) and AllyScenes.GREETINGS.has(ally):
		script_lines.append([AllyScenes.ALLY, String(AllyScenes.GREETINGS[ally])])
	for b: Variant in scene.get("before", []):
		script_lines.append((b as Array).duplicate())
	_voice_ally = DialogueVoice.voice_for("", sender)
	_voice_me = DialogueVoice.voice_for("hero")


func _ready() -> void:
	typer = StoryRadio.new("UI")
	typer.name = "ChatVoice"
	add_child(typer)
	set_process(not manual)
	_begin_bubble()


func _exit_tree() -> void:
	if state != "done" and state != "card":
		flush()


## The chat is shown and may advance: the phone open on this thread.
func live() -> bool:
	return phone != null and is_instance_valid(phone) and phone.is_open() and phone.page == "messages" and phone.thread == sender


func _process(delta: float) -> void:
	step(delta)


func step(dt: float) -> void:
	if state == "done":
		return
	_enter_gap += dt
	if skip_t >= 0.0:
		skip_t += dt
		if skip_t >= SKIP_HOLD_S:
			skip()
			return
	if not live():
		return
	match state:
		"typing":
			t += dt
			if t >= wait_s:
				_show_bubble()
		"show":
			typer.step(dt)
			if typer.done():
				_to_read()
		"read":
			t += dt
			if t >= wait_s:
				_next()
		"card":
			card_t += dt


## The speaker id of the bubble at script index i.
func _speaker(i: int) -> String:
	return String((script_lines[i] as Array)[0])


func _begin_bubble() -> void:
	if shown >= script_lines.size():
		if pick < 0 and not scene.is_empty():
			state = "choice"
			_redraw()
			return
		_to_card()
		return
	var txt: String = String((script_lines[shown] as Array)[1])
	state = "typing"
	t = 0.0
	wait_s = TYPING_S + TYPING_PER_CHAR * float(txt.length())
	_redraw()


func _show_bubble() -> void:
	var line: Array = script_lines[shown]
	var me: bool = String(line[0]) == AllyScenes.ME
	_add_text(String(line[1]), me)
	shown += 1
	state = "show"
	typer.label = null   # the new bubble gets its own typing below (decorate leaves it alone)
	_redraw()
	if _last_bubble != null and is_instance_valid(_last_bubble):
		typer.type_text(_last_bubble, "", _last_bubble.text, "", _voice_me if me else _voice_ally)
	else:
		_to_read()


func _to_read() -> void:
	state = "read"
	t = 0.0
	var txt: String = String((script_lines[shown - 1] as Array)[1]) if shown > 0 else ""
	wait_s = READ_S + READ_PER_CHAR * float(txt.length())


func _next() -> void:
	_begin_bubble()


## The card's first button without its key: TỚI TRƯA LUÔN when the beat's free time ends at noon (Day 4), ĐI NGỦ on a
## free day after an ending at night, else TỚI TỐI LUÔN.
static func night_label(d: Object) -> String:
	if d == null or not is_instance_valid(d):
		return T_TO_NIGHT
	var b: Variant = d.call("beat") if d.has_method("beat") else {}
	if b is Dictionary and String((b as Dictionary).get("after_tod", "")) == "noon":
		return T_TO_NOON
	if StoryAllies.free_days(d) and String(d.get("tod")) == "night":
		return T_TO_BED
	return T_TO_NIGHT


## The card's buttons answer (review B2): CARD_ARM_S after it showed.
func card_armed() -> bool:
	return state == "card" and card_t >= CARD_ARM_S


func _on_card_button(to_night: bool) -> void:
	if card_armed():
		close_card(to_night)


## [E] / [Space] / a click: the typing at once, then the next bubble.
func advance() -> void:
	match state:
		"typing":
			_show_bubble()
		"show":
			typer.reveal()
			_to_read()
		"read":
			_next()


## The reply (0 or 1): the hero's bubble and the ally's answer, then the rest of the scene.
func choose(i: int) -> void:
	if state != "choice":
		return
	pick = clampi(i, 0, 1)
	script_lines.append([AllyScenes.ME, String((scene["options"] as Array)[pick])])
	script_lines.append([AllyScenes.ALLY, String((scene["answers"] as Array)[pick])])
	for a: Variant in scene.get("after", []):
		script_lines.append((a as Array).duplicate())
	_begin_bubble()


## Every bubble not shown yet goes into the thread at once (the first reply when none was picked).
func flush() -> void:
	if pick < 0 and not scene.is_empty():
		pick = 0
		script_lines.append([AllyScenes.ME, String((scene["options"] as Array)[0])])
		script_lines.append([AllyScenes.ALLY, String((scene["answers"] as Array)[0])])
		for a: Variant in scene.get("after", []):
			script_lines.append((a as Array).duplicate())
	while shown < script_lines.size():
		var line: Array = script_lines[shown]
		_add_text(String(line[1]), String(line[0]) == AllyScenes.ME)
		shown += 1
	if director != null and is_instance_valid(director) and director.has_method("save_game"):
		director.call("save_game")


## [Esc] held: to the end at once.
func skip() -> void:
	skip_t = -1.0
	if state == "card" or state == "done":
		return
	flush()
	_to_card()


func _to_card() -> void:
	if state == "card" or state == "done":
		return
	if director != null and is_instance_valid(director) and director.has_method("save_game"):
		director.call("save_game")
	state = "card"
	card_t = 0.0
	_redraw()
	finished.emit(ally, rank)


## Ends the chat: to_night = "TỚI TỐI LUÔN" (the free beat ends), else "ĐI CHƠI TIẾP". The phone closes.
func close_card(to_night: bool) -> void:
	if state != "card":
		return
	state = "done"
	var p: StoryPhone = phone
	var d: Object = director
	closed.emit(to_night)
	if p != null and is_instance_valid(p):
		p.end_chat(self)
		p.close()
	if to_night and d != null and is_instance_valid(d) and d.has_method("end_free_beat"):
		d.call("end_free_beat")
	queue_free()


func _add_text(text: String, me: bool) -> void:
	if director == null or not is_instance_valid(director):
		return
	var tx: Variant = director.get("texts")
	if not (tx is Array):
		return
	var shown_text: String = String(director.call("fmt", text)) if director.has_method("fmt") else text
	var msg: Dictionary = {"from": sender, "text": shown_text, "day": int(director.get("day")), "read": true}
	if me:
		msg["me"] = true
	(tx as Array).append(msg)


func _redraw() -> void:
	if phone != null and is_instance_valid(phone) and live():
		phone.refresh()
		phone.scroll_to_end()


## Called by StoryPhone at the end of this thread's view: the typing line, the reply buttons or the card.
func decorate(list: VBoxContainer, last_bubble: Label) -> void:
	_last_bubble = last_bubble
	typing_label = null
	if state == "show" and typer != null and typer.label != null and last_bubble != null and typer.label != last_bubble:
		typer.label = last_bubble   # the thread was rebuilt mid-typing (a text came in): keep typing into the new bubble
		last_bubble.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
		typer.step(0.0)
		last_bubble.visible_characters = typer.head.length() + typer.n
	match state:
		"typing":
			typing_label = phone._label(T_TYPING % sender, 13, MUTED, true)
			typing_label.name = "ChatTyping"
			list.add_child(typing_label)
			list.add_child(_hint())
		"show", "read":
			list.add_child(_hint())
		"choice":
			var box := VBoxContainer.new()
			box.name = "ChatChoice"
			box.add_theme_constant_override("separation", 4)
			list.add_child(box)
			for i: int in 2:
				var b := Button.new()
				b.name = "Pick%d" % i
				b.text = T_PICK % [i + 1, String((scene["options"] as Array)[i])]
				b.focus_mode = Control.FOCUS_NONE
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
				b.custom_minimum_size = Vector2(0.0, 36.0)
				b.add_theme_font_size_override("font_size", 15)
				b.add_theme_color_override("font_color", StoryPhone.CYAN)
				b.pressed.connect(choose.bind(i))
				box.add_child(b)
		"card":
			list.add_child(_card())


func _hint() -> Label:
	var l: Label = phone._label(T_HINT, 12, MUTED, false)
	l.name = "ChatHint"
	return l


func _card() -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "ChatCard"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.05, 0.22, 0.98)
	sb.border_color = StoryPhone.PINK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	card.add_child(col)
	var title: Label = phone._label(T_CARD % [sender.to_upper(), rank], 20, StoryPhone.PINK, true)
	title.name = "CardTitle"
	col.add_child(title)
	var ab: String = String(data.get("ability", ""))
	if ab != "":
		var al: Label = phone._label(T_ABILITY % ab, 17, GOLD, true)
		al.name = "CardAbility"
		col.add_child(al)
	var ln: String = String(data.get("line", ""))
	if ln != "":
		col.add_child(phone._label(ln.left(1).to_upper() + ln.substr(1) + ".", 14, Color("#F4F1FF"), false))
	if int(data.get("gift", 0)) > 0:
		var gl: Label = phone._label(T_GIFT % int(data["gift"]), 15, GOLD, false)
		gl.name = "CardGift"
		col.add_child(gl)
	for pair: Array in [["NightButton", T_NIGHT % night_label(director), true], ["StayButton", T_STAY, false]]:
		var b := Button.new()
		b.name = String(pair[0])
		b.text = String(pair[1])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0.0, 40.0)
		b.add_theme_font_size_override("font_size", 16)
		b.add_theme_color_override("font_color", StoryPhone.CYAN if bool(pair[2]) else Color("#E9E1FF"))
		b.pressed.connect(_on_card_button.bind(bool(pair[2])))
		col.add_child(b)
	return card


## The phone's keys while the chat runs (StoryPhone._input asks first). true = the chat took the key.
func handle_key(k: InputEventKey) -> bool:
	var code: Key = k.physical_keycode
	if code == KEY_ESCAPE:
		if state == "card":
			if k.pressed and not k.echo:
				close_card(false)
			return true
		if k.pressed and not k.echo:
			skip_t = 0.0
		elif not k.pressed:
			skip_t = -1.0
		return true
	var enter: bool = code == KEY_ENTER or code == KEY_KP_ENTER
	if not k.pressed or k.echo:
		return code == KEY_P or (code >= KEY_1 and code <= KEY_8) or code == KEY_E or code == KEY_SPACE or enter
	if enter:
		var quiet: bool = _enter_gap >= CARD_ARM_S
		_enter_gap = 0.0
		if card_armed() and quiet:
			close_card(true)
		return true                   # [Enter] never advances a bubble (review B2)
	match state:
		"choice":
			if code == KEY_1 or code == KEY_2:
				choose(int(code - KEY_1))
				return true
		"typing", "show", "read":
			if code == KEY_E or code == KEY_SPACE:
				advance()
				return true
	return code == KEY_P or (code >= KEY_1 and code <= KEY_8)   # no closing and no tab switch while the chat plays
