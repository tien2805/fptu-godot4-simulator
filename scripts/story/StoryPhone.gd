# File: res://scripts/story/StoryPhone.gd
# The protagonist's phone in story free roam ([P], spec A2-D7): a vice-styled panel on the right with three tabs
#   "Tin nhắn"   one thread per sender (Mr.T, Phúc, Anh Duy, Số lạ: only senders who wrote) and, last, the class group
#                (ClassChat: "Nhóm lớp (99+)", worked out from the day and the choices, never unread); showing a thread marks it read,
#   "Bằng chứng" E1-E7, a slot not owned yet reads "???",
#   "Nhiệm vụ"   day, objective, days left; w7-travel: the xe ôm button ("Gọi xe ôm tới: ..." / "Gọi xe về BE6" on a bed
#                beat) while a story marker is up: disabled with the reason when StoryTravel.skip_state() refuses;
#   "Tủ đồ"      (w4-endings T5e) the S-rank count and the helmet / jacket colours it unlocks (SideRewards); a tap picks one.
# w8-base: the tabs come from PhonePages (spec 2.3): the four pages above register themselves, other streams add theirs
# ("Hôm nay", "Việc phụ", "Sổ tay", "Hồ sơ"); the order is PhonePages.ORDER, the number keys [1] to [8] open the page with
# that number, the tab row scrolls when it does not fit. `mode` "story" / "free" picks the pages ("" = story while the
# director's story is active); set_tab(i) keeps the old indices (0 Tin nhắn, 1 Bằng chứng, 2 Nhiệm vụ, 3 Tủ đồ).
# w9-allies: the hangouts (StoryAllies, PhoneChat): a chat plays inside the ally's thread (start_hangout(id)), the hero's own
# bubbles stand on the right ("me": true), an ally's thread ends with "RỦ <tên> ĐI CHƠI" when a hangout can start, the
# morning invitation is asked for on every step change (StoryAllies.maybe_invite), Linh and Chú Bảy have their colours.
# While open, player movement / camera input are blocked (block_target.controls_enabled, like the map) and the mouse is
# free; the game is not paused. [P] or [Esc] closes it (handled in _input, before StageManager's pause key).
# Built in code; texts are already formatted ({name}) by StoryDirector.add_text.
class_name StoryPhone
extends Control

const GameFXScript: Script = preload("res://scripts/GameFX.gd")

signal opened_changed(open: bool)

const TABS: Array[String] = ["Tin nhắn", "Bằng chứng", "Nhiệm vụ", "Tủ đồ"]
## w8-base: the page ids of the old tab indices (set_tab).
const LEGACY_IDS: Array[String] = ["messages", "evidence", "missions", "wardrobe"]
const PINK := Color("#FF4FA3")
const CYAN := Color("#3FF2FF")
const INK := Color("#1B0F33")
const SENDER_COLORS: Dictionary = {ClassChat.NAME: ClassChat.COLOR, "Mr.T": Color("#B98CFF"), "Phúc": Color("#FF9A3C"), "Anh Duy": Color("#5BD38A"), "Số lạ": Color("#FF5F7E"),
	"Linh": Color("#6EC6FF"), "Chú Bảy": Color("#E0B341")}
## w9-allies: the hero's own bubbles (a hangout's replies).
const ME_COLOR := Color("#3FF2FF")
const WIDTH: float = 380.0

var director: Node
var block_target: Object
var tab: int = 0
## w8-base: the page shown (a PhonePages id); `tab` is its old index (-1 for a page added by another stream).
var page: String = "messages"
## w8-base: "story", "free" or "" (story while director.active).
var mode: String = ""
var tab_row: HBoxContainer
var tab_scroll: ScrollContainer
var _tab_ids: PackedStringArray = PackedStringArray()
var thread: String = ""
var panel: PanelContainer
var tab_buttons: Array[Button] = []
var list: VBoxContainer
var scroll: ScrollContainer
var header: Label
var _open: bool = false
var _controls_was: bool = true
var _mouse_was: int = Input.MOUSE_MODE_VISIBLE
## FreeRoam (optional): close() gives the player controls back unless riding (review A2-R2).
var roam: Node = null
## w7-travel: StoryTravel (set by its setup): the "Nhiệm vụ" tab offers the xe ôm.
var travel: StoryTravel = null
## w9-allies: the hangout playing in this phone (null = none).
var chat: PhoneChat = null
## w9-allies: the last bubble of the thread view (PhoneChat types into it).
var last_bubble: Label = null
## w9-allies: why the last hangout could not start (shown once in the ally's thread).
var refusal: String = ""


func setup(sd: Node, block: Object = null, roam_node: Node = null) -> void:
	director = sd
	block_target = block
	roam = roam_node
	name = "StoryPhone"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()
	StoryAllies.wire_today()   # w9-allies: stream week's Hôm nay page fills [2] NHẮN BẠN from StoryAllies
	if director != null and director.has_signal("step_changed") and not director.is_connected("step_changed", _on_step):
		director.connect("step_changed", _on_step)   # w9-allies: the morning invitation of a free beat
	_on_step.call_deferred("")


func _exit_tree() -> void:
	if director != null and is_instance_valid(director) and director.has_signal("step_changed") and director.is_connected("step_changed", _on_step):
		director.disconnect("step_changed", _on_step)


## w9-allies: on a free beat the ally with the lowest rank invites the hero (once per beat).
func _on_step(_id: String) -> void:
	if director != null and is_instance_valid(director) and in_story():
		StoryAllies.maybe_invite(director)


## w9-allies: starts a hangout with ally `id` (StoryAllies.start commits it) and plays it in that ally's thread. When it
## cannot start, the reason shows once at the end of the thread. true = started.
func start_hangout(id: String, opts: Dictionary = {}) -> bool:
	if chat != null and is_instance_valid(chat):
		return false
	var res: Dictionary = StoryAllies.start(id, director, roam, bool(opts.get("force", false)), self)
	if not bool(res.get("ok", false)):
		refusal = String(res.get("reason", ""))
		select_thread(StoryAllies.name_of(id))
		return false
	refusal = ""
	chat = PhoneChat.new()
	chat.setup(self, res, opts)
	thread = StoryAllies.name_of(id)
	page = "messages"
	add_child(chat)
	if not _open:
		open()
	select_thread(thread)
	return true


## w9-allies: PhoneChat is done (its card closed).
func end_chat(c: PhoneChat) -> void:
	if chat == c:
		chat = null
	refresh()


## w9-allies: the thread scrolled to its newest bubble (after this frame's layout).
func scroll_to_end() -> void:
	if scroll != null and scroll.is_inside_tree():
		_scroll_end.call_deferred()


## Waits one frame: the list lays the new bubble or card out first, or the bar's max_value is still the old one.
func _scroll_end() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if scroll != null and is_instance_valid(scroll) and scroll.is_inside_tree():
		var bar: VScrollBar = scroll.get_v_scroll_bar()
		scroll.scroll_vertical = int(bar.max_value) if bar else 1000000


func _on_scroll_input(event: InputEvent) -> void:
	if chat != null and is_instance_valid(chat) and event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			chat.advance()


func _build() -> void:
	panel = PanelContainer.new()
	panel.name = "Phone"
	panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -WIDTH - 28.0
	panel.offset_right = -28.0
	panel.offset_top = 70.0
	panel.offset_bottom = -70.0
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.03, 0.13, 0.96)
	sb.border_color = PINK
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(22)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	sb.shadow_size = 10
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)
	var m := MarginContainer.new()
	for side: String in ["margin_left", "margin_right"]:
		m.add_theme_constant_override(side, 16)
	for side2: String in ["margin_top", "margin_bottom"]:
		m.add_theme_constant_override(side2, 14)
	panel.add_child(m)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	m.add_child(col)
	header = _label("ĐIỆN THOẠI", 22, PINK, true)
	col.add_child(header)
	var notch := ColorRect.new()
	notch.custom_minimum_size = Vector2(0.0, 3.0)
	notch.color = CYAN
	col.add_child(notch)
	tab_scroll = ScrollContainer.new()   # w8-base: the tab row scrolls when it does not fit
	tab_scroll.name = "TabScroll"
	tab_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tab_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	col.add_child(tab_scroll)
	tab_row = HBoxContainer.new()
	tab_row.name = "Tabs"
	tab_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_row.add_theme_constant_override("separation", 6)
	tab_scroll.add_child(tab_row)
	_rebuild_tabs()
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.gui_input.connect(_on_scroll_input)   # w9-allies: a click on the thread advances a chat
	col.add_child(scroll)
	list = VBoxContainer.new()
	list.name = "List"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	col.add_child(_label("[P] / [Esc] đóng", 12, Color("#B8A9D9"), false))


func _label(text: String, size: int, col: Color, italic: bool) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 4 if size >= 18 else 2)
	if italic:
		l.add_theme_font_override("font", GameFXScript.vice_font(0.7, 0.22))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func is_open() -> bool:
	return _open


func open() -> void:
	if _open:
		return
	_open = true
	visible = true
	if block_target and "controls_enabled" in block_target:
		_controls_was = bool(block_target.get("controls_enabled"))
		block_target.set("controls_enabled", false)
	_mouse_was = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if chat != null and is_instance_valid(chat):
		thread = chat.sender   # w9-allies: back to the hangout
		page = "messages"
	elif director != null and (thread == "" or int(director.call("unread_count")) > 0):
		thread = _default_thread()
	refresh()
	opened_changed.emit(true)


func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	if block_target and "controls_enabled" in block_target:
		var on: bool = not bool(roam.get("mounted")) if roam else _controls_was
		block_target.set("controls_enabled", on)
	if _mouse_was == Input.MOUSE_MODE_CAPTURED and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED   # roam had the mouse: give it back
	opened_changed.emit(false)


func toggle() -> void:
	if _open:
		close()
	else:
		open()


## The old tab index (0 Tin nhắn, 1 Bằng chứng, 2 Nhiệm vụ, 3 Tủ đồ).
func set_tab(i: int) -> void:
	show_page(LEGACY_IDS[clampi(i, 0, LEGACY_IDS.size() - 1)])


## w8-base: opens a page by id (a page not shown in this mode falls back to the first one shown).
func show_page(id: String) -> void:
	page = id
	refresh()


## w8-base: the number keys [1] to [8]: the page whose PhonePages order is n, when it is shown. false = none.
func press_number(n: int) -> bool:
	for p: Dictionary in visible_pages():
		if int(p["order"]) == n:
			show_page(String(p["id"]))
			return true
	return false


## w8-base: true while the phone serves the story (mode "story", or "" with the director's story active).
func in_story() -> bool:
	if mode != "":
		return mode == "story"
	return director != null and bool(director.get("active"))


## w8-base: the pages of this mode, in tab order.
func visible_pages() -> Array[Dictionary]:
	_ensure_builtin()
	return PhonePages.pages(in_story())


## w8-base: the four pages this file builds, registered once (a stream may register one of these ids first to replace
## it). Lambdas of a static function: they hold no phone, the phone comes in as the argument.
static func _ensure_builtin() -> void:
	if not PhonePages.has_page("messages"):
		PhonePages.register("messages", "Tin nhắn", PhonePages.ORDER["messages"], _page_messages, "story")
	if not PhonePages.has_page("missions"):
		PhonePages.register("missions", "Nhiệm vụ", PhonePages.ORDER["missions"], _page_missions, "story")
	if not PhonePages.has_page("evidence"):
		PhonePages.register("evidence", "Bằng chứng", PhonePages.ORDER["evidence"], _page_evidence, "story")
	if not PhonePages.has_page("wardrobe"):
		PhonePages.register("wardrobe", "Tủ đồ", PhonePages.ORDER["wardrobe"], _page_wardrobe, "always")


static func _page_messages(_l: VBoxContainer, p: StoryPhone) -> void:
	p._fill_messages()


static func _page_missions(l: VBoxContainer, p: StoryPhone) -> void:
	l.add_child(p._label(p.mission_text(), 16, Color("#F4F1FF"), false))
	p._fill_ride()


static func _page_evidence(l: VBoxContainer, p: StoryPhone) -> void:
	for t: String in p.evidence_texts():
		l.add_child(p._label(t, 16, Color("#8F84A8") if t.ends_with("???") else CYAN, false))


static func _page_wardrobe(_l: VBoxContainer, p: StoryPhone) -> void:
	p._fill_wardrobe()


func select_thread(from: String) -> void:
	thread = from
	show_page("messages")


## Senders with at least one message, in StoryMissions.SENDERS order (unknown senders after them).
func thread_names() -> PackedStringArray:
	var out := PackedStringArray()
	var texts: Array = director.get("texts") if director else []
	for s: String in StoryMissions.SENDERS:
		for m: Dictionary in texts:
			if String(m["from"]) == s:
				out.append(s)
				break
	for m2: Dictionary in texts:
		if not out.has(String(m2["from"])):
			out.append(String(m2["from"]))
	if chat != null and is_instance_valid(chat) and not out.has(chat.sender):
		out.append(chat.sender)   # w9-allies: a hangout with an ally who never texted before has its thread at once
	if director != null and bool(director.get("active")):
		out.append(ClassChat.NAME)   # W11 story2: the class group, always last
	return out


## The messages of thread `from`: the director's texts, or the class group's rows for this day and these choices.
func thread_messages(from: String) -> Array[Dictionary]:
	if from == ClassChat.NAME:
		return ClassChat.rows(int(director.get("day")), director.get("choices"))
	var out: Array[Dictionary] = []
	for m: Dictionary in director.get("texts"):
		if String(m["from"]) == from:
			out.append(m)
	return out


## The thread with the newest unread message, else the newest message's sender.
func _default_thread() -> String:
	var texts: Array = director.get("texts") if director else []
	for i: int in range(texts.size() - 1, -1, -1):
		if not bool(texts[i]["read"]):
			return String(texts[i]["from"])
	if texts.is_empty():
		return ClassChat.NAME if director != null and bool(director.get("active")) else ""
	return String(texts[texts.size() - 1]["from"])


## "E1 · <name>" when owned, "E1 · ???" when not.
func evidence_texts() -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in StoryMissions.EVIDENCE_IDS:
		var owned: bool = director != null and bool(director.call("has_evidence", id))
		out.append("%s · %s" % [id, StoryMissions.evidence_name(id) if owned else "???"])
	return out


func mission_text() -> String:
	if director == null:
		return ""
	var d: int = int(director.get("day"))
	var lines: PackedStringArray = [String(director.call("day_chip_text"))]
	var b: Dictionary = director.call("beat")
	if not b.is_empty():
		lines.append("Nhiệm vụ: %s" % String(b.get("title", "")))
	lines.append(String(director.get("objective")))
	if d >= 1:
		lines.append("Còn %d ngày tới buổi xét kỷ luật. Bằng chứng: %d/7." % [int(director.call("days_left")), (director.get("evidence") as Array).size()])
	else:
		lines.append("Hôm nay: thi EOS ở phòng 311. Bằng chứng: %d/7." % (director.get("evidence") as Array).size())
	return "\n\n".join(lines)


func refresh() -> void:
	if list == null:
		return
	for c: Node in list.get_children():
		list.remove_child(c)
		c.queue_free()
	var pages: Array[Dictionary] = visible_pages()
	var cur: Dictionary = {}
	for p: Dictionary in pages:
		if String(p["id"]) == page:
			cur = p
	if cur.is_empty() and not pages.is_empty():
		cur = pages[0]
	page = String(cur.get("id", ""))
	tab = LEGACY_IDS.find(page)
	if not cur.is_empty():
		(cur["build"] as Callable).call(list, self)
	_refresh_tabs()


## w7-travel: the xe ôm to the story marker (none while no marker is up: a mission runs, a cinematic beat).
func _fill_ride() -> void:
	if travel == null or not is_instance_valid(travel):
		return
	var st: Dictionary = travel.skip_state()
	if String(st["id"]) == "":
		return
	var b := Button.new()
	b.name = "RideButton"
	b.text = StoryTravel.button_text(st)
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = not bool(st["ok"])
	b.custom_minimum_size = Vector2(0.0, 40.0)
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", CYAN)
	b.pressed.connect(_ride)
	list.add_child(b)
	list.add_child(_label(StoryTravel.T_BTN_NOTE if bool(st["ok"]) else String(st["reason"]), 13, Color("#B8A9D9"), false))


func _ride() -> void:
	close()
	if travel != null and is_instance_valid(travel):
		travel.call_ride()


## "Tủ đồ": the S-rank count, then the helmets and the jackets (locked: "??? · cần N hạng S"); a tap on an open one picks it.
func _fill_wardrobe() -> void:
	list.add_child(_label("Hạng S đã đạt: %d" % SideRewards.s_count(), 17, Color("#F1C40F"), true))
	var head: String = ""
	for r: Array in SideRewards.rows():
		var h: String = "Mũ bảo hiểm" if String(r[1]) == "helmet" else "Áo khoác"
		if h != head:
			head = h
			list.add_child(_label(h, 16, PINK, true))
		var b := Button.new()
		b.name = "Wear_%s_%s" % [String(r[1]), String(r[2])]
		b.text = String(r[0])
		b.focus_mode = Control.FOCUS_NONE
		b.disabled = not bool(r[3])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 15)
		b.add_theme_color_override("font_color", CYAN if bool(r[4]) else Color("#F4F1FF"))
		if bool(r[3]) and not bool(r[4]):
			b.pressed.connect(_wear.bind(String(r[1]), String(r[2])))
		list.add_child(b)
	list.add_child(_label(SideRewards.T_PENDING if SideRewards.pending else SideRewards.T_LIVE, 13, Color("#B8A9D9"), false))
	if ResourceLoader.exists("res://scripts/shops/Outfits.gd"): load("res://scripts/shops/Outfits.gd").call("fill_page", list, self)   # W11 shops2


## w5-side T4: the pick shows on the rider at once (or once the story is free).
func _wear(kind: String, id: String) -> void:
	if SideRewards.choose(kind, id):
		SideRewards.apply_live(roam)
	refresh()


func _fill_messages() -> void:
	var names: PackedStringArray = thread_names()
	if names.is_empty():
		list.add_child(_label("Chưa có tin nhắn nào.", 15, Color("#B8A9D9"), false))
		return
	if thread == "" or not names.has(thread):
		thread = _default_thread()
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	list.add_child(row)
	for s: String in names:
		var b := Button.new()
		var n: int = int(director.call("unread_count", s))
		b.text = s + (" ●%d" % n if n > 0 and s != thread else "")
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", SENDER_COLORS.get(s, Color.WHITE) if s == thread else Color("#C9B8E8"))
		b.pressed.connect(select_thread.bind(s))
		row.add_child(b)
	director.call("mark_read", thread)
	var col: Color = SENDER_COLORS.get(thread, Color.WHITE)
	list.add_child(_label(thread, 18, col, true))
	last_bubble = null
	var last_day: int = -1
	for m: Dictionary in thread_messages(thread):
		var md: int = int(m.get("day", 0))
		if md != last_day:
			last_day = md   # day header between the days' messages (an old text never reads as today's)
			var hdr: Label = _label("Ngày %d" % md, 14, Color("#FF7AC8"), true)
			hdr.name = "DayHeader%d" % md
			list.add_child(hdr)
		var me: bool = bool(m.get("me", false))   # w9-allies: the hero's own bubble, on the right in the hero's colour
		var bc: Color = ME_COLOR if me else col
		var bubble := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(bc.r * 0.25, bc.g * 0.2, bc.b * 0.3, 0.95)
		sb.border_color = bc
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(12)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		bubble.add_theme_stylebox_override("panel", sb)
		last_bubble = _label(String(m["text"]), 15, Color("#F4F1FF"), false)
		if m.has("who"):   # W11 story2: a group: who wrote it, above the line
			var vb := VBoxContainer.new()
			vb.add_theme_constant_override("separation", 0)
			vb.add_child(_label(String(m["who"]), 13, ClassChat.NAME_COLORS.get(m["who"], col), true))
			vb.add_child(last_bubble)
			bubble.add_child(vb)
		else:
			bubble.add_child(last_bubble)
		if me:
			var mc := MarginContainer.new()
			mc.name = "MeBubble"
			mc.add_theme_constant_override("margin_left", 56)
			mc.add_child(bubble)
			list.add_child(mc)
		else:
			list.add_child(bubble)
	_fill_ally_end()
	if thread == ClassChat.NAME:
		scroll_to_end()   # W11 story2: 99+ of them: open on today's


## w9-allies: the end of an ally's thread: the chat's widgets while it plays, else the hangout button (when one can
## start), "Phúc đã xem." (reported), or why not when today is a free beat.
func _fill_ally_end() -> void:
	if chat != null and is_instance_valid(chat) and chat.sender == thread:
		chat.decorate(list, last_bubble)
		return
	var id: String = StoryAllies.id_of(thread)
	if id == "" or director == null:
		return
	var why: String = StoryAllies.available(id, director, roam, self)
	if refusal != "":
		why = refusal
		refusal = ""
	if why == "":
		var b := Button.new()
		b.name = "HangoutButton"
		b.text = StoryAllies.T_BUTTON % StoryAllies.name_of(id).to_upper()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0.0, 40.0)
		b.add_theme_font_size_override("font_size", 15)
		b.add_theme_color_override("font_color", CYAN)
		b.pressed.connect(func() -> void: start_hangout(id))
		list.add_child(b)
		list.add_child(_label(StoryAllies.state_text(id, director), 13, Color("#B8A9D9"), false))
	elif why == StoryAllies.T_SEEN:
		var seen: Label = _label(StoryAllies.T_SEEN, 13, Color("#8F84A8"), true)
		seen.name = "SeenLine"
		list.add_child(seen)
	elif StoryAllies.in_free_beat(director) and why != StoryAllies.T_MAX:
		var w: Label = _label(why, 13, Color("#B8A9D9"), false)
		w.name = "HangoutWhy"
		list.add_child(w)


## Tab captions after the list is filled (the shown thread is read by then: no stale count).
func _refresh_tabs() -> void:
	_rebuild_tabs()
	for i: int in tab_buttons.size():
		var id: String = _tab_ids[i]
		var sel: bool = id == page
		var n: int = int(director.call("unread_count")) if id == "messages" and director else 0
		tab_buttons[i].text = String(PhonePages.page(id).get("title", id)) + (" (%d)" % n if n > 0 else "")
		tab_buttons[i].add_theme_color_override("font_color", PINK if sel else Color("#E9E1FF"))
	if tab_scroll and tab_scroll.is_inside_tree():
		_scroll_to_tab.call_deferred()


## w8-base: the selected tab scrolled into view (after the layout of this frame).
func _scroll_to_tab() -> void:
	var i: int = _tab_ids.find(page)
	if i >= 0 and i < tab_buttons.size() and is_instance_valid(tab_buttons[i]) and tab_buttons[i].get_parent() == tab_row:
		tab_scroll.ensure_control_visible(tab_buttons[i])


## w8-base: one button per page of this mode, rebuilt only when the list of pages changed.
func _rebuild_tabs() -> void:
	if tab_row == null:
		return
	var ids := PackedStringArray()
	for p: Dictionary in visible_pages():
		ids.append(String(p["id"]))
	if ids == _tab_ids and tab_buttons.size() == ids.size():
		return
	_tab_ids = ids
	for b: Button in tab_buttons:
		tab_row.remove_child(b)
		b.queue_free()
	tab_buttons.clear()
	for id: String in ids:
		var b := Button.new()
		b.name = "Tab_" + id
		b.text = String(PhonePages.page(id).get("title", id))
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 14)
		b.pressed.connect(show_page.bind(id))
		tab_row.add_child(b)
		tab_buttons.append(b)


## While open the phone owns the keyboard (review A2-R2): P / Esc close it, every other key press is consumed so no roam
## key (F bike, E marker, B emotes, R reload, M map...) acts behind it. Mouse events pass (tabs, scrolling).
func _input(event: InputEvent) -> void:
	if not _open or not (event is InputEventKey):
		return
	var k: InputEventKey = event
	if chat != null and is_instance_valid(chat) and chat.handle_key(k):   # w9-allies: the hangout's keys first
		get_viewport().set_input_as_handled()
		return
	if k.pressed and not k.echo and (k.physical_keycode == KEY_ESCAPE or k.physical_keycode == KEY_P):
		close()
	elif k.pressed and not k.echo and k.physical_keycode >= KEY_1 and k.physical_keycode <= KEY_8:
		press_number(int(k.physical_keycode - KEY_1) + 1)   # w8-base: [1] to [8] switch tabs
	if k.pressed or k.echo:
		get_viewport().set_input_as_handled()
