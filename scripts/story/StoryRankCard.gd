# File: res://scripts/story/StoryRankCard.gd
# Wave 3 results card (plan docs/superpowers/plans/2026-10-30-w3-shared.md T8): StoryMission.finish shows it for a ranked
# beat before `done` is emitted (so before the beat's "after" cinematic and the next beat, after a lair mission's short
# replay). Plain text only: the big letter ("S" / "A" / "B" / "C", no star glyphs), the beat title, one line per criterion
# with its value (StoryRank.evaluate lines), "Kỷ lục: A" when an earlier best exists ("Kỷ lục mới" when this run beats it),
# the skip hint, and a short synthesized cue per letter (an SFX: a rising triad for S ... a sagging two-note for C).
# It holds HOLD_S real seconds (Time ticks: a leftover slow motion never stretches it), skippable with [E], [Enter] or a
# click on its release (a key held from before never skips it; see _input); it processes while the tree is paused.
# closed fires once.
# Fix round: presses in the first ARM_S seconds are swallowed without arming, so the attack click still going when the
# fight is won does not close the card on its first frame. While it shows it swallows every key but [Esc] and every mouse
# button (no phone, map, bike or attack under it; StoryMission freezes walking and riding); the pause menu over it gets
# its input.
# Wave 7 (stream hud): the card waits for the player (HOLD_S 8 s, it was 2.5 s and closed before it could be read); it is
# a framed panel over the dimmed world with the HUD layers moved away (HudSlots.curtain); it leads with "QUA MÔN!" whatever the letter, shows
# the letter beside the criteria, then one line with what the next letter needs (StoryRank.next_hint); the cue of C is
# one plain note (no sagging pair: the mission is passed).
# skip_all (static): no card at all. It defaults to true on a headless run so the existing story tests keep their flow;
# test_story_rank sets it false to check the card. A mission running `manual` / `manual_replay` (tests) shows the card but
# does not hold `done` for it.
# Wave 9 stream class (StageShell, spec 8.0): the study stages show this card too. Optional members: `headline` (the top
# line; "QUA MÔN!" by default, "TRƯỢT MÔN" / "BỊ BẮT" for a stage's fail), `extra_texts` (the Cóc Vàng and class lines
# under the criteria), `actions` ([{"key": "Enter" | "R" | "V", "label", "fn"}]: the card waits for one of them, run on the
# key's release or a click on its button; no clock), `passive` (a stage run by a story beat: no keys, no clock; the
# story's own result layer has the buttons). A card without letter (a fail) hides the letter column. skip_all never
# touches a stage's card (StageShell builds it itself).
# Wave 11 stream story2 (spec 17.9): the feat lines are extra_texts (Feats.card_lines). After a mission played from a
# rewind (rewind_actions: the "before rewind" backup is further in the story) the card has three actions: [Enter] TIẾP
# TỤC, [L] CHƠI LẠI (the same beat again), [V] QUAY VỀ TIẾN ĐỘ (the backup back). An action with "instead": true takes
# the place of `closed`: its fn returns a bool, and only a false (the save could not be written) emits `closed` after all.
# Review S1: those two ask first ("ask": the question). The first press shows the question and the button says BẤM LẦN NỮA;
# only a second press of the same key or button, ASK_GAP_S later, runs it. CHƠI LẠI is not [R]: that is the reload key,
# still being hammered when a gunfight ends.
class_name StoryRankCard
extends CanvasLayer

signal closed

const GameFXScript: Script = preload("res://scripts/GameFX.gd")
## Wave 7: the card waits for the player ([E], [Enter], a click) and closes by itself only after HOLD_S (it used to close
## after 2.5 s, before it could be read).
const HOLD_S: float = 8.0
const DIM_ALPHA: float = 0.72
const PANEL_W: float = 580.0
const LETTER_COLS: Dictionary = {"S": Color("#FFD23F"), "A": Color("#7CFF6B"), "B": Color("#5CC8FF"), "C": Color("#B8B4C8")}
const T_PASS: String = "QUA MÔN!"
const T_RANK: String = "HẠNG"
const T_TITLE: String = "KẾT QUẢ"
const T_BEST: String = "Kỷ lục: %s"
const T_NEW_BEST: String = "Kỷ lục mới"
const T_SKIP: String = "[E] / [Enter] tiếp tục"
const T_GO_ON: String = "TIẾP TỤC"
const T_AGAIN: String = "CHƠI LẠI"
const T_BACK: String = "QUAY VỀ TIẾN ĐỘ"
const T_ASK_AGAIN: String = "Chơi lại từ đầu màn này? Kết quả vừa rồi không đi tiếp vào cốt truyện."
const T_ASK_BACK: String = "Về lại tiến độ trước khi tua? Đoạn vừa chơi lại sẽ bỏ."
const T_ONCE_MORE: String = "BẤM LẦN NỮA"
## A second press sooner than this is a double tap, not an answer.
const ASK_GAP_S: float = 0.5
const CUE_DB: float = -6.0
const MOUSE_ID: int = -1000              # the left button's id in _armed (keycodes are positive)
## Presses in the first ARM_S seconds never arm a skip (the fight's last attack clicks run into the card).
const ARM_S: float = 0.8

static var skip_all: bool = DisplayServer.get_name() == "headless"
static var _cue_streams: Dictionary = {}

var letter: String = ""
var title_text: String = ""
var best_text: String = ""
var line_texts: Array[String] = []
## Wave 7: what the next letter needs (StoryRank.next_hint), "" when the evaluation has no beat.
var next_text: String = ""
## Wave 9 (StageShell): the headline, the lines under the criteria, the actions, the passive mode (see the header).
var headline: String = T_PASS
var headline_col: Color = Color("#FFD23F")
var extra_texts: Array[String] = []
var actions: Array = []
var passive: bool = false
## The action run last (tests): its key, "" before.
var acted: String = ""
var action_buttons: Dictionary = {}       # key -> Button
## The key of the action that is asking ("" = none), since when, and its line on the card.
var asking: String = ""
var ask_label: Label = null
var _ask_ms: int = 0
var panel: PanelContainer
var hold_left: float = HOLD_S
var is_open: bool = false
var manual: bool = false
var cue_player: AudioStreamPlayer = null
var _t0_ms: int = 0
var _sm_ref: Node = null          # /root/StageManager, looked up once
var _armed: Dictionary = {}      # keys / the mouse button pressed while the card shows: their release skips it
## The mouse mode before an actions / passive card showed the pointer (restored when the card closes); -1 = untouched.
var _prev_mouse: int = -1


## A card for evaluation `ev` (StoryRank.evaluate) of the beat titled `title`; `best_before` = the best letter recorded
## before this run ("" = none). Add it to the tree to show it.
static func make(ev: Dictionary, title: String, best_before: String) -> StoryRankCard:
	var c := StoryRankCard.new()
	c.name = "StoryRankCard"
	c.letter = String(ev.get("letter", ""))
	c.title_text = title
	for l: Variant in ev.get("lines", []):
		var d: Dictionary = l
		c.line_texts.append("%s: %s" % [String(d["label"]), String(d["value"])])
	c.next_text = StoryRank.next_hint(ev)
	if best_before != "":
		c.best_text = T_NEW_BEST if StoryRank.better(c.letter, best_before) else T_BEST % best_before
	return c


## A card from ready-made lines (StageShell): `lines` are "label: value" strings, `next_line` what the next letter needs.
static func make_lines(l: String, title: String, lines: Array[String], next_line: String) -> StoryRankCard:
	var c := StoryRankCard.new()
	c.name = "StoryRankCard"
	c.letter = l
	c.title_text = title
	c.line_texts = lines
	c.next_text = next_line
	return c


## Every string the card can show (tests: plain text).
func texts() -> Array[String]:
	var out: Array[String] = [T_PASS, T_RANK, T_TITLE, letter, title_text, best_text, next_text, T_SKIP, T_NEW_BEST, T_BEST % "A",
		StoryRank.T_TOP, headline]
	out.append_array(line_texts)
	out.append_array(extra_texts)
	for a: Variant in actions:
		out.append(_action_text(a))
		if String((a as Dictionary).get("ask", "")) != "":
			out.append(String(a["ask"]))
	return out


static func _action_text(a: Dictionary) -> String:
	return "[%s] %s" % [String(a.get("key", "")), String(a.get("label", ""))]


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Wave 7: the HUD behind the card is gone (HudSlots.curtain moves the HUD layers off screen until the card closes; it
	# used to show through the dim), the world stays visible under a darker dim, and the text sits in a framed panel like
	# the fail card's (it used to float on the world)
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.03, 0.01, 0.07, DIM_ALPHA)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# actions mode: the dim takes every click outside the buttons (no bike recapture, no CCTV click under the card)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP if not actions.is_empty() else Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	if not actions.is_empty() or passive:
		# a stage that captured the mouse (Màn 1's bike) would leave the buttons unclickable
		_prev_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var col: Color = LETTER_COLS.get(letter, Color.WHITE)
	var centre := CenterContainer.new()
	centre.name = "Centre"
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	panel = PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = Vector2(PANEL_W, 0.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.03, 0.14, 0.97)
	sb.border_color = col
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 14
	sb.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", sb)
	centre.add_child(panel)
	var box := VBoxContainer.new()
	box.name = "Box"
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	var head: Label = _add(box, headline, 44, headline_col)     # the positive line first, whatever the letter
	head.name = "Headline"
	head.add_theme_font_override("font", GameFXScript.vice_font(0.9, 0.26))
	_add(box, title_text, 20, Color(0.92, 0.9, 0.98))
	var rule := ColorRect.new()
	rule.color = Color(col, 0.7)
	rule.custom_minimum_size = Vector2(0.0, 2.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rule)
	var row := HBoxContainer.new()
	row.name = "Row"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 34)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	var left := VBoxContainer.new()
	left.name = "LetterCol"
	left.visible = letter != ""
	left.add_theme_constant_override("separation", -14)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(left)
	_add(left, T_RANK, 16, Color(0.8, 0.8, 0.9))
	var big: Label = _add(left, letter, 120, col)
	big.name = "Letter"
	big.add_theme_font_override("font", CombatHUD.font())
	var lines := VBoxContainer.new()
	lines.name = "Lines"
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", 0)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lines)
	for s: String in line_texts:
		_add(lines, s, 20, Color.WHITE).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if next_text != "":
		var nx: Label = _add(box, next_text, 18, Color("#8FF6FF") if letter != "S" else Color("#FFD23F"))
		nx.name = "Next"
		nx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nx.custom_minimum_size = Vector2(PANEL_W - 52.0, 0.0)
	if best_text != "":
		_add(box, best_text, 18, Color("#FFD23F") if best_text == T_NEW_BEST else Color(0.8, 0.8, 0.88))
	if not extra_texts.is_empty():
		var ex := VBoxContainer.new()
		ex.name = "Extra"
		ex.add_theme_constant_override("separation", 0)
		ex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(ex)
		for t: String in extra_texts:
			var el: Label = _add(ex, t, 19, Color("#9BEA7A") if t.begins_with("+") else Color("#FFD9A0"))
			el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			el.custom_minimum_size = Vector2(PANEL_W - 52.0, 0.0)
	if not actions.is_empty():
		var hb := HBoxContainer.new()
		hb.name = "Actions"
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 12)
		box.add_child(hb)
		for a: Variant in actions:
			var ad: Dictionary = a
			var b := Button.new()
			b.text = _action_text(ad)
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(150.0, 40.0)
			b.add_theme_font_size_override("font_size", 18)
			var k: String = String(ad.get("key", ""))
			b.pressed.connect(func() -> void: press(k))
			hb.add_child(b)
			action_buttons[k] = b
			if String(ad.get("ask", "")) != "" and ask_label == null:
				ask_label = _add(box, " ", 18, Color("#FFD23F"))     # its line is there from the start: the card never jumps
				ask_label.name = "Ask"
				ask_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				ask_label.custom_minimum_size = Vector2(PANEL_W - 52.0, 0.0)
	elif not passive:
		_add(box, T_SKIP, 14, Color(0.7, 0.7, 0.78))
	cue_player = AudioStreamPlayer.new()
	cue_player.name = "Cue"
	cue_player.bus = WeaponAudio.bus()
	cue_player.volume_db = CUE_DB
	cue_player.stream = card_cue(letter)
	add_child(cue_player)
	cue_player.play()
	is_open = true
	hold_left = HOLD_S
	_t0_ms = Time.get_ticks_msec()
	HudSlots.curtain(self, true)


func _exit_tree() -> void:
	HudSlots.curtain(self, false)


func _add(parent: Control, text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color("#1B0F33"))
	l.add_theme_constant_override("outline_size", 8 if size < 60 else 18)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _process(_delta: float) -> void:
	if not is_open or manual or passive or not actions.is_empty():
		return
	hold_left = HOLD_S - float(Time.get_ticks_msec() - _t0_ms) / 1000.0
	if hold_left <= 0.0:
		skip()


## Tests: advance the hold by dt seconds (with manual = true the card never closes on its own clock).
func step(dt: float) -> void:
	if not is_open or passive or not actions.is_empty():
		return
	hold_left -= dt
	if hold_left <= 0.0:
		skip()


## Seconds the card has shown: the wall clock, or the steps of a manual (test) card.
func shown_s() -> float:
	return maxf(float(Time.get_ticks_msec() - _t0_ms) / 1000.0, HOLD_S - hold_left)


## [E], [Enter] or a left click skip the card on the RELEASE of a press made while it shows: a key still held from before
## (a dialogue skipped with Enter) never closes it, and no key is left down for the gameplay or the next cinematic's
## hold-to-skip. Those presses, echoes and releases are consumed while it shows; a press in the first ARM_S seconds
## does not count.
func _input(event: InputEvent) -> void:
	if not is_open or passive or _pause_menu_open():
		return
	if not actions.is_empty():
		_action_input(event)
		return
	var id: int = -1
	var down: bool = false
	if event is InputEventKey:
		var k: InputEventKey = event
		if k.physical_keycode == KEY_ESCAPE:
			return                                    # the pause menu (quit, main menu) stays reachable
		get_viewport().set_input_as_handled()        # no [P] phone, [M] map, [F] bike... under the card
		if k.physical_keycode == KEY_E or k.physical_keycode == KEY_ENTER or k.physical_keycode == KEY_KP_ENTER:
			id = k.physical_keycode
			down = k.pressed
			if k.echo:
				return
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		get_viewport().set_input_as_handled()        # no attack, aim or weapon wheel under the card
		if mb.button_index == MOUSE_BUTTON_LEFT:
			id = MOUSE_ID
			down = mb.pressed
	if id == -1:
		return
	if down:
		if shown_s() >= ARM_S:
			_armed[id] = true
	elif _armed.has(id):
		skip()


## Actions mode: [Enter] / [R] / [L] / [V] run their action on the release of a press made while the card shows (after ARM_S);
## every other key but [Esc] is swallowed; the mouse goes to the buttons.
func _action_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k: InputEventKey = event
	if k.physical_keycode == KEY_ESCAPE:
		return
	get_viewport().set_input_as_handled()
	if k.echo:
		return
	var key: String = ""
	match k.physical_keycode:
		KEY_ENTER, KEY_KP_ENTER:
			key = "Enter"
		KEY_R:
			key = "R"
		KEY_L:
			key = "L"
		KEY_V:
			key = "V"
	if key == "" or not _has_action(key):
		return
	var id: int = k.physical_keycode
	if k.pressed:
		if shown_s() >= ARM_S:
			_armed[id] = true
	elif _armed.has(id):
		press(key)


func _has_action(key: String) -> bool:
	for a: Variant in actions:
		if String((a as Dictionary).get("key", "")) == key:
			return true
	return false


## A key's release or a click on the button of `key`: an action with a question asks it first, the second press runs it.
func press(key: String) -> void:
	if not is_open or passive:
		return
	var ask: String = ""
	for a: Variant in actions:
		if String((a as Dictionary).get("key", "")) == key:
			ask = String((a as Dictionary).get("ask", ""))
	if ask == "":
		run_action(key)
		return
	if asking == key:
		if Time.get_ticks_msec() - _ask_ms >= int(ASK_GAP_S * 1000.0):
			run_action(key)
		return
	asking = key
	_ask_ms = Time.get_ticks_msec()
	if ask_label:
		ask_label.text = ask
	for a2: Variant in actions:
		var k: String = String((a2 as Dictionary).get("key", ""))
		if action_buttons.has(k):
			(action_buttons[k] as Button).text = "[%s] %s" % [k, T_ONCE_MORE] if k == key else _action_text(a2)


## Runs the action of `key` at once (press asked already, or a test) and closes the card. false when there is none.
func run_action(key: String) -> bool:
	if not is_open:
		return false
	for a: Variant in actions:
		var ad: Dictionary = a
		if String(ad.get("key", "")) != key:
			continue
		acted = key
		var fn: Callable = ad.get("fn", Callable())
		if bool(ad.get("instead", false)):
			_shut()
			if not (fn.is_valid() and bool(fn.call())):
				closed.emit()
			return true
		skip()
		if fn.is_valid():
			fn.call()
		return true
	return false


func _pause_menu_open() -> bool:
	var sm: Node = get_node_or_null("/root/StageManager") if _sm_ref == null else _sm_ref
	_sm_ref = sm
	if sm == null:
		return false
	var pl: Variant = sm.get("pause_layer")
	return pl is CanvasLayer and is_instance_valid(pl) and (pl as CanvasLayer).visible


## Closes now (a key, a click, the hold running out): closed fires once, the card frees itself.
func skip() -> void:
	if not is_open:
		return
	_shut()
	closed.emit()


func _shut() -> void:
	is_open = false
	visible = false
	HudSlots.curtain(self, false)
	if _prev_mouse >= 0 and _prev_mouse != Input.MOUSE_MODE_VISIBLE and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = _prev_mouse as Input.MouseMode
	queue_free()


## W11 story2: the actions of the card of beat `id` while the story runs from a rewind; [] when there is no backup, or the
## story has caught up with it. sd: StoryDirector (its step is still `id` while the card shows).
static func rewind_actions(sd: Node, id: String) -> Array:
	if sd == null or not sd.has_method("read_save") or not sd.has_method("to_dict"):
		return []
	var held: Dictionary = StoryChapters.backup_state(sd)   # {} for another story's backup
	if held.is_empty() or StoryChapters.progress_of(held) <= StoryChapters.progress_of(sd.call("to_dict")):
		return []
	var out: Array = [{"key": "Enter", "label": T_GO_ON, "fn": Callable()}]
	if not StoryChapters.snapshot(id).is_empty():
		out.append({"key": "L", "label": T_AGAIN, "ask": T_ASK_AGAIN, "instead": true, "fn": func() -> bool: return StoryChapters.rewind(sd, id, true)})
	out.append({"key": "V", "label": T_BACK, "ask": T_ASK_BACK, "instead": true, "fn": func() -> bool: return _go_back(sd)})
	return out


## The backup becomes the save again and the story continues from it. A finished story does not continue: the main menu.
static func _go_back(sd: Node) -> bool:
	if not StoryChapters.restore_backup(sd):
		return false
	if StoryChapters.last_restore_finished and sd.has_method("leave_to_menu"):
		sd.call("leave_to_menu")
	return true


## The short synthesized cue of a letter (an SFX through the A1 voice helpers, cached; no music).
static func card_cue(l: String) -> AudioStream:
	if _cue_streams.has(l):
		return _cue_streams[l]
	# Wave 7: no sad cue on C (the mission is passed): one plain note, no sagging pair, no downward bend
	var notes: Array = {"S": [523.0, 659.0, 784.0, 1047.0], "A": [523.0, 784.0], "B": [587.0], "C": [523.0]}.get(l, [440.0])
	var buf := PackedFloat32Array()
	for f: Variant in notes:
		var hz: float = float(f)
		var bend: float = hz
		buf.append_array(CineAudio._mix([CineAudio._tone(0.13, hz, bend, 0.32, 5.0), CineAudio._tone(0.13, hz * 2.0, bend * 2.0, 0.08, 7.0)]))
	var st: AudioStream = CineAudio._to_wav(buf)
	_cue_streams[l] = st
	return st
