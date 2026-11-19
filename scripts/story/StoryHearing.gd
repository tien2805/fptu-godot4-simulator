# File: res://scripts/story/StoryHearing.gd
# "Phiên kỷ luật", the hearing the player plays (spec 17.5, plan 2026-11-17-w9-hearing.md T1): a short interactive scene
# StoryEndingRunner opens in front of the ending cinematics of the "auto" ending beat (never ending C). Built like
# StoryChoice: a CanvasLayer over the paused world (layer 117, under the end summary), its own real-time clock, `manual`
# + step(dt) for tests. Plain text only (no emoji, no decorative symbols, "..." written as three dots).
#   The other side's lawyer, Luật sư Lươn Văn Lẹo (a new minor character in a grey suit, drawn in code), makes the seven
#   CLAIMS one at a time. The player presents the piece that breaks each one: [1] to [7] or a click on its card.
#   - the right piece: a "TOANG!" stamp on the claim, "BÁC BỎ!" and the rebuttal line;
#   - a wrong piece: Mr.T "Cái đó... không liên quan em ơi." and one more try; a second wrong one: Anh Duy presents it;
#   - the piece was never found: "Không có gì để phản bác", the claim stands ("LẬP LUẬN ĐỨNG VỮNG");
#   - the bribe taken: claim 7 opens with Thị Lọ's photo of the wet suitcase and E7 is struck out on screen
#     ("Bằng chứng số 7 bị loại: người nộp đã nhận tiền của bị đơn."), the claim stands;
#   - TIMEOUT s on a claim the player could break: Anh Duy presents it ("Để anh. (Dịch: Anh đưa giùm.)").
#   It ends on "ĐÃ BÁC BỎ N/7" (END_HOLD s), then `finished(skipped)` and the node frees itself. Held [Esc] (SkipHold)
#   jumps straight to that line.
# So the count is fixed by the state, never by the player: refutable(state) / expected(state). The scene reads a copy of
# StoryDirector.ending_state() and writes nothing: StoryDirector.evaluate_ending decides the ending, this only shows it.
# open(parent, state, opts): opts "manual" (step() drives it), "audio" (default true; the tests pass false).
class_name StoryHearing
extends CanvasLayer

signal finished(skipped: bool)

const GameFXScript: Script = preload("res://scripts/GameFX.gd")

const LAWYER: String = "Luật sư Lươn Văn Lẹo"
## The seven claims in order; each is broken by its evidence piece `id` (E1..E7). `who` says the rebuttal.
const CLAIMS: Array = [
	{"id": "E1", "claim": "Chính sinh viên này mang kính gian lận vào phòng thi.", "who": "mr_t",
		"rebut": "Chính em ấy báo vụ tai nghe sáng hôm đó. Ảnh còn đây."},
	{"id": "E2", "claim": "Trong trường không hề có ai giao tool.", "who": "hero",
		"rebut": "Danh sách shipper giao tool đây, đủ tên, đủ giờ."},
	{"id": "E3", "claim": "Bầy Sói chỉ là hội chạy xe đêm.", "who": "hero",
		"rebut": "Hội chạy xe đêm gì mà ghi sổ toàn mã đơn Lọ Thần?"},
	{"id": "E4", "claim": "Hàng ở bến chỉ là kính cận.", "who": "hero",
		"rebut": "Bảng kê hàng ghi rõ: nơi nhận là... phòng thi."},
	{"id": "E5", "claim": "Không có đường dây thi hộ nào cả.", "who": "hero",
		"rebut": "Danh sách thi hộ của Cừu Dolly đây, đủ cả bầy."},
	{"id": "E6", "claim": "Lọ Thần 9.0 là phần mềm ôn thi hợp pháp.", "who": "anh_duy",
		"rebut": "App ôn thi mà 3 giờ sáng push đáp án? (Dịch: Log giao dịch ghi hết rồi.)"},
	{"id": "E7", "claim": "Tiền của Trà Sữa Lọ sạch một trăm phần trăm.", "who": "hero",
		"rebut": "Sổ cái ghi một ly trà sữa giá hai triệu. Sạch chỗ nào?"},
]
const SPEAKERS: Dictionary = {"mr_t": "Mr.T", "anh_duy": "Anh Duy", "thi_lo": "Thị Lọ"}
const T_HEADER: String = "PHIÊN KỶ LUẬT · LẬP LUẬN %d/7"
const T_PROMPT: String = "Chọn bằng chứng để phản bác"
const T_NOTHING: String = "Không có gì để phản bác"
const T_STAMP: String = "TOANG!"
const T_REFUTED: String = "BÁC BỎ!"
const T_STANDS: String = "LẬP LUẬN ĐỨNG VỮNG"
const T_WRONG: String = "Cái đó... không liên quan em ơi."
const T_DUY: String = "Để anh. (Dịch: Anh đưa giùm.)"
const T_STRUCK: String = "Bằng chứng số 7 bị loại: người nộp đã nhận tiền của bị đơn."
const T_PHOTO: String = "Ảnh vali tiền ướt sũng: ai đó đã nhận nó."
const T_PHOTO_CAPTION: String = "Thị Lọ nộp ảnh"
const T_INTRO: String = "Thưa hội đồng, tôi sẽ chứng minh sinh viên này có tội. Bảy lập luận."
const T_END: String = "ĐÃ BÁC BỎ %d/7"
const T_KEYS: String = "[1] - [7] hoặc bấm vào thẻ  ·  Giữ [Esc] để bỏ qua"
const T_MISSING_CARD: String = "Chưa có"
const T_STRUCK_CARD: String = "Bị loại"

const TIMEOUT: float = 10.0          # real seconds per claim the player could break
const ARM_S: float = 0.35            # a key only presents this long after the claim showed (no mashing through)
const INTRO_HOLD: float = 3.2
const WRONG_HOLD: float = 1.5
const DUY_HOLD: float = 1.6
const NOTHING_WAIT: float = 1.6      # a claim nobody can break stands after this
const STANDS_HOLD: float = 2.2
const PHOTO_HOLD: float = 3.6
const END_HOLD: float = 2.4
const STAMP_IN: float = 0.15
const READ_PER_CHAR: float = 0.05

const PINK := Color("#FF4FA3")
const CYAN := Color("#3FF2FF")
const INK := Color("#F4F1FF")
const MUTED := Color("#7F8C8D")
const RED := Color("#E8202E")
const GOLD := Color("#F1C40F")
const FOUND := Color("#7CFF6B")

var state: Dictionary = {}
var evidence: Array[String] = []
var bribe: bool = false
var manual: bool = false
var audio: bool = true
var force_skip_hold: bool = false
## "intro" | "claim" | "wrong" | "duy" | "right" | "nothing" | "photo" | "stands" | "end" | "done"
var phase: String = "intro"
var index: int = 0
var t: float = 0.0                   # real seconds in the current phase
var claim_t: float = 0.0             # real seconds the current claim has waited for the player (the TIMEOUT clock)
var wrongs: int = 0
var by_duy: bool = false
var skipped: bool = false
## One per claim, in order: "right" (the player), "helped" (Anh Duy: a timeout or a second wrong piece), "stands",
## "struck" (E7 after the bribe).
var outcomes: Array[String] = []
var refuted: int = 0
var lines_shown: Array[String] = []  # every text the scene showed (tests: plain text)
var header_label: Label
var prompt_label: Label
var claim_label: Label
var lawyer_label: Label
var stamp_label: Label
var verdict_label: Label
var reply_label: Label
var keys_label: Label
var end_label: Label
var bar_back: ColorRect
var bar_fill: ColorRect
var photo: Control
var photo_note: Label
var cards: Dictionary = {}           # id -> Button
var _usable_cards: Array[Button] = []   # the cards this state can present, built once (_refresh runs every frame)
var skip_ring: SkipHold.Ring
var _skip: SkipHold = SkipHold.new()
var _player: AudioStreamPlayer
var _last_us: int = 0
var _was_paused: bool = false
var _paused_by_me: bool = false
var _mouse_was: Input.MouseMode = Input.MOUSE_MODE_VISIBLE


## The hearing under `parent` for the ending state (StoryDirector.ending_state(): evidence, choices), open at once.
static func open(parent: Node, st: Dictionary, opts: Dictionary = {}) -> StoryHearing:
	var h := StoryHearing.new()
	h.setup(st, opts)
	parent.add_child(h)
	return h


func setup(st: Dictionary, opts: Dictionary = {}) -> void:
	name = "StoryHearing"
	state = st.duplicate(true)
	evidence = _evidence_of(state)
	bribe = took_bribe(state)
	manual = bool(opts.get("manual", false))
	audio = bool(opts.get("audio", true))


# ---------------------------------------------------------------------------
# The count, from the state alone
# ---------------------------------------------------------------------------
static func _evidence_of(st: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var ev: Variant = st.get("evidence", [])
	if ev is Array:
		for e: Variant in ev:
			if String(e) in StoryMissions.EVIDENCE_IDS and not (String(e) in out):
				out.append(String(e))
	return out


static func took_bribe(st: Dictionary) -> bool:
	var ch: Variant = st.get("choices", {})
	return ch is Dictionary and String((ch as Dictionary).get("bribe", "")) == "take"


## The pieces the hearing will present: every one found, except E7 when the bribe was taken (it is struck out).
static func refutable(st: Dictionary) -> Array[String]:
	var have: Array[String] = _evidence_of(st)
	var out: Array[String] = []
	for c: Dictionary in CLAIMS:
		var id: String = String(c["id"])
		if id in have and not (id == "E7" and took_bribe(st)):
			out.append(id)
	return out


## "ĐÃ BÁC BỎ N/7": N for this state, whatever the player presses.
static func expected(st: Dictionary) -> int:
	return refutable(st).size()


## The outcome kind of every claim for this state: "refute" (right or helped), "stands" or "struck" (E7 found, then the
## bribe taken: struck out on screen; the bribe without E7 in hand: claim 7 simply stands).
static func plan(st: Dictionary) -> Array[String]:
	var can: Array[String] = refutable(st)
	var have: Array[String] = _evidence_of(st)
	var out: Array[String] = []
	for c: Dictionary in CLAIMS:
		var id: String = String(c["id"])
		if id in can:
			out.append("refute")
		elif id == "E7" and took_bribe(st) and id in have:
			out.append("struck")
		else:
			out.append("stands")
	return out


func can_break(i: int) -> bool:
	if i < 0 or i >= CLAIMS.size():
		return false
	var id: String = String((CLAIMS[i] as Dictionary)["id"])
	return id in evidence and not (id == "E7" and bribe)


func usable(id: String) -> bool:
	return id in evidence and not (id == "E7" and bribe)


# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------
func _ready() -> void:
	layer = 117
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	var tree: SceneTree = get_tree()
	_was_paused = tree.paused
	if not tree.paused:
		tree.paused = true
		_paused_by_me = true
	_mouse_was = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # the cards are clickable
	HudSlots.curtain(self, true)   # the HUD layers move away while the hearing is open (as for the rank card)
	_last_us = Time.get_ticks_usec()
	if audio:
		StoryAudio.warm(["toang_sting", "bonk", "sad_trombone", "record_scratch", "ba_dum_tss"])
	_go("intro")


func _label(parent: Node, text: String, size: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l: Label = GameFXScript.make_label(text, size, col, align)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _build() -> void:
	var bg := _Room.new()
	bg.name = "Room"
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["margin_left", "margin_right"]:
		m.add_theme_constant_override(side, 40)
	m.add_theme_constant_override("margin_top", 22)
	m.add_theme_constant_override("margin_bottom", 18)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(m)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(col)
	header_label = _label(col, T_HEADER % 1, 30, PINK)
	header_label.name = "Header"
	header_label.add_theme_font_override("font", GameFXScript.vice_font(0.9, 0.2))
	header_label.add_theme_constant_override("outline_size", 8)
	header_label.add_theme_color_override("font_outline_color", Color("#2A0E3A"))
	prompt_label = _label(col, T_PROMPT, 18, CYAN)
	prompt_label.name = "Prompt"
	var bar_box := CenterContainer.new()
	bar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(bar_box)
	bar_back = ColorRect.new()
	bar_back.name = "TimerBack"
	bar_back.custom_minimum_size = Vector2(520.0, 8.0)
	bar_back.color = Color(1.0, 1.0, 1.0, 0.12)
	bar_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_box.add_child(bar_back)
	bar_fill = ColorRect.new()
	bar_fill.name = "TimerFill"
	bar_fill.size = Vector2(520.0, 8.0)
	bar_fill.color = GOLD
	bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_back.add_child(bar_fill)
	# the lawyer and his claim
	var mid := PanelContainer.new()
	mid.name = "ClaimPanel"
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_stylebox_override("panel", GameFXScript.make_panel_style(Color(0.62, 0.64, 0.7, 0.8), Color(0.06, 0.05, 0.1, 0.92), 14))
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(mid)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 24)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(hb)
	var portrait := _Portrait.new()
	portrait.name = "Lawyer"
	portrait.custom_minimum_size = Vector2(170.0, 210.0)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(portrait)
	var cv := VBoxContainer.new()
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.add_theme_constant_override("separation", 12)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(cv)
	lawyer_label = _label(cv, LAWYER.to_upper(), 17, Color("#B8BDC7"), HORIZONTAL_ALIGNMENT_LEFT)
	lawyer_label.name = "LawyerName"
	claim_label = _label(cv, "", 27, INK, HORIZONTAL_ALIGNMENT_LEFT)
	claim_label.name = "Claim"
	verdict_label = _label(cv, "", 24, FOUND, HORIZONTAL_ALIGNMENT_LEFT)
	verdict_label.name = "Verdict"
	reply_label = _label(cv, "", 19, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	reply_label.name = "Reply"
	# the stamp sits over the claim (a free Control: it is scaled and turned, the layout does not move)
	stamp_label = GameFXScript.make_label(T_STAMP, 76, RED, HORIZONTAL_ALIGNMENT_CENTER)
	stamp_label.name = "Stamp"
	stamp_label.add_theme_font_override("font", GameFXScript.vice_font(0.9, 0.25))
	stamp_label.add_theme_constant_override("outline_size", 10)
	stamp_label.add_theme_color_override("font_outline_color", Color(0.25, 0.0, 0.02, 0.95))
	stamp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp_label.set_anchors_preset(Control.PRESET_CENTER)
	stamp_label.offset_left = -210.0
	stamp_label.offset_right = 210.0
	stamp_label.offset_top = -170.0
	stamp_label.offset_bottom = -60.0
	stamp_label.pivot_offset = Vector2(210.0, 55.0)
	stamp_label.rotation = deg_to_rad(-12.0)
	stamp_label.visible = false
	add_child(stamp_label)
	# the evidence row
	var row := HBoxContainer.new()
	row.name = "Cards"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	for i: int in StoryMissions.EVIDENCE_IDS.size():
		var id: String = StoryMissions.EVIDENCE_IDS[i]
		var b := Button.new()
		b.name = "Card_" + id
		b.custom_minimum_size = Vector2(164.0, 92.0)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", 13)
		var ok: bool = usable(id)
		b.focus_mode = Control.FOCUS_ALL if ok else Control.FOCUS_NONE   # a gamepad: left / right, then accept presents
		var accent: Color = CYAN if ok else (RED if id == "E7" and bribe and id in evidence else MUTED)
		b.add_theme_stylebox_override("normal", GameFXScript.make_panel_style(Color(accent, 0.7), Color(0.05, 0.07, 0.12, 0.94), 10))
		b.add_theme_stylebox_override("hover", GameFXScript.make_panel_style(GOLD, Color(0.12, 0.08, 0.2, 0.98), 10))
		b.add_theme_stylebox_override("pressed", GameFXScript.make_panel_style(GOLD, Color(0.18, 0.1, 0.03, 0.98), 10))
		b.add_theme_stylebox_override("disabled", GameFXScript.make_panel_style(Color(accent, 0.35), Color(0.04, 0.05, 0.08, 0.75), 10))
		b.add_theme_color_override("font_color", INK)
		b.add_theme_color_override("font_hover_color", GOLD)
		b.add_theme_color_override("font_disabled_color", Color(MUTED, 0.9) if accent != RED else Color("#FF8A8A"))
		b.text = card_text(id)
		b.disabled = not ok
		b.pressed.connect(present.bind(id))
		row.add_child(b)
		cards[id] = b
		if ok:
			_usable_cards.append(b)
		lines_shown.append(b.text)
		if id == "E7" and bribe and id in evidence:
			var s := _Strike.new()
			s.name = "Strike"
			s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			s.mouse_filter = Control.MOUSE_FILTER_IGNORE
			s.visible = false   # drawn on screen the moment claim 7 strikes it
			b.add_child(s)
	keys_label = _label(col, T_KEYS, 13, MUTED)
	keys_label.name = "Keys"
	lines_shown.append(T_KEYS)
	# Thị Lọ's photo (claim 7 after the bribe): the right end of the claim panel, clear of the claim and the reply
	photo = _Photo.new()
	photo.name = "Photo"
	photo.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	photo.offset_left = -360.0
	photo.offset_right = -64.0
	photo.offset_top = -190.0
	photo.offset_bottom = 66.0
	photo.rotation = deg_to_rad(4.0)
	photo.pivot_offset = Vector2(148.0, 128.0)
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo.visible = false
	add_child(photo)
	var cap: Label = GameFXScript.make_label(T_PHOTO_CAPTION, 16, Color("#3A2A2A"), HORIZONTAL_ALIGNMENT_CENTER)
	cap.position = Vector2(0.0, 214.0)
	cap.size = Vector2(296.0, 30.0)
	cap.add_theme_constant_override("outline_size", 0)
	photo.add_child(cap)
	lines_shown.append(T_PHOTO_CAPTION)
	# the end line, over everything
	end_label = GameFXScript.make_label("", 64, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	end_label.name = "EndLine"
	end_label.add_theme_font_override("font", GameFXScript.vice_font(0.9, 0.2))
	end_label.add_theme_constant_override("outline_size", 10)
	end_label.add_theme_color_override("font_outline_color", Color("#2A0E3A"))
	end_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	end_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	end_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	end_label.visible = false
	add_child(end_label)
	skip_ring = SkipHold.Ring.new()
	skip_ring.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	skip_ring.offset_left = -220.0
	skip_ring.offset_top = 20.0
	skip_ring.offset_right = -24.0
	skip_ring.offset_bottom = 44.0
	skip_ring.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(skip_ring)
	_player = AudioStreamPlayer.new()
	_player.name = "Sfx"
	_player.bus = CinePlayer._bus("SFX")
	add_child(_player)


## "[1] E1\nẢnh tai nghe..." (the piece), "E3 · Chưa có" (never found), "E7 · Bị loại" (the bribe).
func card_text(id: String) -> String:
	var n: int = StoryMissions.EVIDENCE_IDS.find(id) + 1
	if id == "E7" and bribe and id in evidence:
		return "[%d] %s · %s" % [n, id, T_STRUCK_CARD]
	if not (id in evidence):
		return "[%d] %s · %s" % [n, id, T_MISSING_CARD]
	return "[%d] %s\n%s" % [n, id, StoryMissions.evidence_name(id)]


func _show(l: Label, text: String) -> void:
	l.text = text
	if text != "" and not (text in lines_shown):
		lines_shown.append(text)


func _speaker(who: String) -> String:
	if who == "hero":
		return StoryUtil.hero_name()
	return String(SPEAKERS.get(who, who))


func _sfx(cue: String, db: float = -4.0) -> void:
	if not audio or _player == null or not _player.is_inside_tree():
		return
	var st: AudioStream = StoryAudio.stream(cue)
	if st == null:
		return
	_player.stream = st
	_player.volume_db = StoryAudio.cue_db(cue) + db
	_player.play()


# ---------------------------------------------------------------------------
# The run
# ---------------------------------------------------------------------------
func _process(_d: float) -> void:
	if manual:
		return
	var now: int = Time.get_ticks_usec()
	var dt: float = minf(float(now - _last_us) / 1e6, 0.1)
	_last_us = now
	step(dt)


## Advances the scene by dt real seconds.
func step(dt: float) -> void:
	if phase == "done":
		return
	var held: bool = force_skip_hold or (not manual and SkipHold.held())
	if phase != "end" and _skip.step(dt, held):
		skip()
		return
	skip_ring.set_progress(_skip.progress() if phase != "end" else -1.0)
	t += dt
	match phase:
		"intro":
			if t >= INTRO_HOLD:
				_claim(0)
		"claim":
			claim_t += dt
			if can_break(index) and claim_t >= TIMEOUT - 1e-6:
				claim_t = TIMEOUT
				_help()
			elif not can_break(index) and t >= NOTHING_WAIT:
				_go("nothing")
		"wrong":
			if t >= WRONG_HOLD:
				phase = "claim"   # one more try: the claim's clock resumes (it stood still while Mr.T spoke)
				t = ARM_S
				_show(reply_label, "")
		"duy":
			if t >= DUY_HOLD:
				_right()
		"right":
			if t >= _right_hold():
				_claim(index + 1)
		"photo":
			if t >= PHOTO_HOLD:
				_go("stands")
		"nothing":
			if t >= STANDS_HOLD - NOTHING_WAIT:
				_claim(index + 1)
		"stands":
			if t >= STANDS_HOLD:
				_claim(index + 1)
		"end":
			if t >= END_HOLD:
				_close()
	_refresh()


func _right_hold() -> float:
	var c: Dictionary = CLAIMS[index]
	return maxf(1.8, READ_PER_CHAR * float(String(c["rebut"]).length()))


func _go(p: String) -> void:
	phase = p
	t = 0.0
	match p:
		"intro":
			_show(claim_label, "\"%s\"" % T_INTRO)
			_show(prompt_label, "")
			header_label.text = "PHIÊN KỶ LUẬT"
			lines_shown.append(header_label.text)
		"nothing":
			_show(prompt_label, T_NOTHING)
			_show(verdict_label, T_STANDS)
			verdict_label.add_theme_color_override("font_color", RED)
			outcomes.append("stands")
			_sfx("sad_trombone", -8.0)
		"photo":
			photo.visible = true
			_show(prompt_label, T_NOTHING)
			_show(reply_label, "%s: %s" % [_speaker("thi_lo"), T_PHOTO])
			var c7: Button = cards.get("E7")
			if c7:
				var strike: Node = c7.get_node_or_null("Strike")
				if strike:
					(strike as Control).visible = true
			_sfx("record_scratch", -4.0)
		"stands":
			photo.visible = false
			_show(reply_label, T_STRUCK)
			_show(verdict_label, T_STANDS)
			verdict_label.add_theme_color_override("font_color", RED)
			outcomes.append("struck")
			_sfx("sad_trombone", -8.0)
		"end":
			_end_line()


## Claim i comes up (past the last: the end line).
func _claim(i: int) -> void:
	stamp_label.visible = false
	photo.visible = false
	if i >= CLAIMS.size():
		_go("end")
		return
	index = i
	wrongs = 0
	by_duy = false
	claim_t = 0.0
	phase = "claim"
	t = 0.0
	var c: Dictionary = CLAIMS[i]
	header_label.text = T_HEADER % (i + 1)
	lines_shown.append(header_label.text)
	_show(claim_label, "\"%s\"" % String(c["claim"]))
	_show(verdict_label, "")
	_show(reply_label, "")
	_show(prompt_label, T_PROMPT if can_break(i) else "")
	verdict_label.add_theme_color_override("font_color", FOUND)
	if can_break(i) and not _usable_cards.is_empty() and is_inside_tree() and not (get_viewport().gui_get_focus_owner() in _usable_cards):
		_usable_cards[0].grab_focus()   # a gamepad can present with no mouse (left / right, accept)
	if String(c["id"]) == "E7" and bribe and "E7" in evidence:
		_go("photo")   # claim 7 opens with Thị Lọ's photo of the wet suitcase


## The player presents piece `id` (a key, a click, a test). Ignored outside a claim, before ARM_S, or for a card the
## player does not have.
func present(id: String) -> bool:
	if phase != "claim" or t < ARM_S - 1e-6 or not usable(id):
		return false
	var c: Dictionary = CLAIMS[index]
	if id == String(c["id"]):
		_right()
		return true
	wrongs += 1
	if wrongs >= 2:
		_help()
		return true
	phase = "wrong"
	t = 0.0
	_show(reply_label, "%s: %s" % [_speaker("mr_t"), T_WRONG])
	_sfx("bonk", -6.0)
	return true


## Anh Duy presents the right piece for the player (the timeout, or a second wrong piece).
func _help() -> void:
	by_duy = true
	phase = "duy"
	t = 0.0
	_show(reply_label, "%s: %s" % [_speaker("anh_duy"), T_DUY])


func _right() -> void:
	var c: Dictionary = CLAIMS[index]
	phase = "right"
	t = 0.0
	refuted += 1
	outcomes.append("helped" if by_duy else "right")
	stamp_label.visible = true
	stamp_label.scale = Vector2.ONE * 2.6
	lines_shown.append(T_STAMP)
	_show(verdict_label, T_REFUTED)
	verdict_label.add_theme_color_override("font_color", FOUND)
	_show(reply_label, "%s: %s" % [_speaker(String(c["who"])), String(c["rebut"])])
	_show(prompt_label, "")
	_sfx("toang_sting", -6.0)


func _end_line() -> void:
	stamp_label.visible = false
	photo.visible = false
	end_label.visible = true
	_show(end_label, T_END % refuted)
	_sfx("ba_dum_tss" if refuted < 7 else "toang_sting", -6.0)


## Held [Esc]: every remaining claim resolves as the state says (no input), then the end line.
func skip() -> void:
	if phase in ["end", "done"]:
		return
	skipped = true
	var p: Array[String] = plan(state)
	for i: int in range(outcomes.size(), CLAIMS.size()):
		match p[i]:
			"refute":
				outcomes.append("helped")
				refuted += 1
			_:
				outcomes.append(p[i])
	_go("end")
	_refresh()


func _refresh() -> void:
	if bar_fill == null:
		return
	var timed: bool = (phase == "claim" or phase == "wrong") and can_break(index)
	bar_back.visible = timed
	var k: float = clampf(1.0 - claim_t / TIMEOUT, 0.0, 1.0)
	bar_fill.size = Vector2(520.0 * k, 8.0)
	bar_fill.color = RED if TIMEOUT - claim_t < 3.0 else GOLD
	if stamp_label.visible:
		var u: float = clampf(t / STAMP_IN, 0.0, 1.0) if phase == "right" else 1.0
		stamp_label.scale = Vector2.ONE * lerpf(2.6, 1.0, u)
		stamp_label.modulate.a = lerpf(0.3, 1.0, u)
	var off: bool = phase != "claim"
	for b: Button in _usable_cards:
		if b.disabled != off:
			b.disabled = off


func _unhandled_input(event: InputEvent) -> void:
	if phase != "claim" or not (event is InputEventKey) or not (event as InputEventKey).pressed or (event as InputEventKey).echo:
		return
	var k: Key = (event as InputEventKey).physical_keycode
	var n: int = -1
	if k >= KEY_1 and k <= KEY_7:
		n = int(k) - int(KEY_1)
	elif k >= KEY_KP_1 and k <= KEY_KP_7:
		n = int(k) - int(KEY_KP_1)
	if n < 0:
		return
	present(StoryMissions.EVIDENCE_IDS[n])
	get_viewport().set_input_as_handled()


func _close() -> void:
	if phase == "done":
		return
	phase = "done"
	HudSlots.curtain(self, false)
	if _paused_by_me and is_inside_tree():
		get_tree().paused = _was_paused
	Input.mouse_mode = _mouse_was
	finished.emit(skipped)
	queue_free()


func _exit_tree() -> void:
	if phase != "done":   # freed early (the scene closed): give the pause state and the HUD back
		HudSlots.curtain(self, false)
		Input.mouse_mode = _mouse_was
		if _paused_by_me and get_tree():
			get_tree().paused = _was_paused


# ---------------------------------------------------------------------------
# Code-drawn pieces
# ---------------------------------------------------------------------------
## The hearing room behind the panels: a dark wall with wood panelling and the long table of the board.
class _Room extends Control:
	func _draw() -> void:
		var s: Vector2 = size
		draw_rect(Rect2(Vector2.ZERO, s), Color(0.035, 0.03, 0.06, 1.0))
		for i: int in 9:   # wall panels
			var x: float = s.x * float(i) / 8.0
			draw_rect(Rect2(x - 2.0, 0.0, 4.0, s.y * 0.72), Color(0.16, 0.1, 0.07, 0.55))
		draw_rect(Rect2(0.0, s.y * 0.72, s.x, s.y * 0.28), Color(0.2, 0.12, 0.07, 1.0))   # the table
		draw_rect(Rect2(0.0, s.y * 0.72, s.x, 6.0), Color(0.42, 0.27, 0.14, 1.0))
		draw_circle(Vector2(s.x * 0.5, s.y * 0.38), s.y * 0.2, Color(0.25, 0.2, 0.12, 0.18))   # the faded school seal


## Luật sư Lươn Văn Lẹo: grey suit, white shirt, a thin dark-red tie, slicked hair, a smug little smile (code only).
class _Portrait extends Control:
	func _draw() -> void:
		var s: Vector2 = size
		var c := Vector2(s.x * 0.5, s.y * 0.34)
		draw_rect(Rect2(Vector2.ZERO, s), Color(0.12, 0.12, 0.16, 1.0))
		var suit := PackedVector2Array([Vector2(s.x * 0.06, s.y), Vector2(s.x * 0.14, s.y * 0.66), Vector2(s.x * 0.36, s.y * 0.58),
			Vector2(s.x * 0.64, s.y * 0.58), Vector2(s.x * 0.86, s.y * 0.66), Vector2(s.x * 0.94, s.y)])
		draw_colored_polygon(suit, Color("#8A8F98"))
		draw_colored_polygon(PackedVector2Array([Vector2(s.x * 0.38, s.y * 0.58), Vector2(s.x * 0.62, s.y * 0.58),
			Vector2(s.x * 0.5, s.y * 0.86)]), Color("#F2F2EE"))
		draw_colored_polygon(PackedVector2Array([Vector2(s.x * 0.48, s.y * 0.6), Vector2(s.x * 0.52, s.y * 0.6),
			Vector2(s.x * 0.535, s.y * 0.82), Vector2(s.x * 0.5, s.y * 0.86), Vector2(s.x * 0.465, s.y * 0.82)]), Color("#7A1424"))
		draw_rect(Rect2(s.x * 0.43, s.y * 0.48, s.x * 0.14, s.y * 0.1), Color("#E0B48C"))   # neck
		draw_circle(c, s.x * 0.2, Color("#E8BD93"))
		draw_colored_polygon(PackedVector2Array([c + Vector2(-s.x * 0.21, -s.y * 0.01), c + Vector2(-s.x * 0.17, -s.y * 0.13),
			c + Vector2(s.x * 0.02, -s.y * 0.17), c + Vector2(s.x * 0.21, -s.y * 0.08), c + Vector2(s.x * 0.2, -s.y * 0.02),
			c + Vector2(-s.x * 0.05, -s.y * 0.09)]), Color("#1E1A1A"))   # slicked hair, a side part
		for side: float in [-1.0, 1.0]:   # thin glasses
			draw_arc(c + Vector2(side * s.x * 0.08, s.y * 0.0), s.x * 0.055, 0.0, TAU, 18, Color("#2B2B2B"), 2.0)
		draw_line(c + Vector2(-s.x * 0.025, 0.0), c + Vector2(s.x * 0.025, 0.0), Color("#2B2B2B"), 2.0)
		draw_arc(c + Vector2(s.x * 0.02, s.y * 0.07), s.x * 0.06, 0.2, PI - 0.9, 10, Color("#6A3030"), 2.0)   # the smirk


## Thị Lọ's photo: a white print, a wet suitcase dripping on the bank at night.
class _Photo extends Control:
	func _draw() -> void:
		var s: Vector2 = size
		draw_rect(Rect2(Vector2(6.0, 8.0), s), Color(0.0, 0.0, 0.0, 0.45))   # shadow
		draw_rect(Rect2(Vector2.ZERO, s), Color("#F4F0E6"))
		var pic := Rect2(16.0, 16.0, s.x - 32.0, s.y - 60.0)
		draw_rect(pic, Color("#0E1A2C"))
		draw_rect(Rect2(pic.position.x, pic.end.y - 60.0, pic.size.x, 60.0), Color("#1C2B22"))   # the bank
		var body := Rect2(pic.position.x + pic.size.x * 0.28, pic.position.y + pic.size.y * 0.38, pic.size.x * 0.44, pic.size.y * 0.42)
		draw_rect(body, Color("#7A4A26"))
		draw_rect(Rect2(body.position + Vector2(0.0, body.size.y * 0.45), Vector2(body.size.x, 6.0)), Color("#4E2E16"))
		draw_rect(Rect2(body.position.x + body.size.x * 0.36, body.position.y - 18.0, body.size.x * 0.28, 8.0), Color("#3A2412"))
		draw_rect(Rect2(body.position.x + body.size.x * 0.36, body.position.y - 18.0, 6.0, 18.0), Color("#3A2412"))
		draw_rect(Rect2(body.position.x + body.size.x * 0.64 - 6.0, body.position.y - 18.0, 6.0, 18.0), Color("#3A2412"))
		for i: int in 7:   # drips
			var x: float = body.position.x + body.size.x * (0.08 + 0.14 * float(i))
			draw_circle(Vector2(x, body.end.y + 8.0 + float(i % 3) * 9.0), 3.0, Color("#7FC8FF"))
		draw_rect(Rect2(body.position.x - 10.0, body.end.y + 2.0, body.size.x + 20.0, 5.0), Color(0.5, 0.75, 1.0, 0.35))   # puddle


## The red line that strikes E7's card out.
class _Strike extends Control:
	func _draw() -> void:
		draw_line(Vector2(6.0, size.y - 8.0), Vector2(size.x - 6.0, 8.0), Color("#E8202E"), 5.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.9, 0.1, 0.15, 0.12))
