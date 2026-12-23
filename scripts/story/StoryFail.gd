# File: res://scripts/story/StoryFail.gd
# Fail card of the Phase B roam missions (plan 2026-10-25-phase-b-integration.md): the title ("TOANG!", or "BỊ LỘ" for the
# canteen), a one-line reason and two buttons: "THỬ LẠI" (retry from the beat's checkpoint; also [Enter] / [R]) and
# "VỀ THẾ GIỚI MỞ" (leave the mission, its marker comes back). The game keeps running underneath (the mission is frozen in
# its "failed" state); the mouse is freed while it shows and captured again on retry. Plain text only.
# Wave 7 (stream hud): the card always helps. show_fail(title, reason, mission) adds one tip for that mission (TIPS by
# beat id, TIP_DEFAULT otherwise) and, from the EASY_AT-th fail of the same mission run, a third button "CHUYỂN SANG CHẾ ĐỘ
# DỄ VÀ THỬ LẠI" (GameFX.set_easy_mode(true), then the retry). On Dễ already, a line says so instead of the button.
# Fix round: the fails are counted per beat id here (note_fail / fail_count / clear_fails, in memory for the run), so
# leaving to the open world and coming back keeps the count; a win clears it. The Dễ button emits easy_pressed and the
# host restarts the mission from its beat (the fresh-start path), so every mission builds with the Dễ values (retry()
# would keep the values a mission read at its start).
class_name StoryFail
extends CanvasLayer

const GameFXScript: Script = preload("res://scripts/GameFX.gd")

signal retry_pressed
signal leave_pressed
signal easy_pressed
## Wave 8 (spec 15.4): the card was shown (it plays sad_trombone and ducks the music while it shows).
signal fail_shown(title: String)

const EASY_AT: int = 3
const FAIL_DUCK_DB: float = -10.0
const DUCK_KEY: String = "story_fail"
const T_TIP: String = "Mẹo: %s"
const T_EASY: String = "CHUYỂN SANG CHẾ ĐỘ DỄ VÀ THỬ LẠI"
const T_EASY_ON: String = "Đang chơi Chế độ Dễ. Đổi lại trong Tạm dừng, mục Cài đặt."
## Wave 11 story2 (spec 17.8): one line under the reason per kind of fail (by the card's title), the next one each time.
const QUIPS: Dictionary = {
	"TOANG!": ["Coi như thi thử, lần sau mới tính điểm.", "Không sao, điểm chuyên cần vẫn còn.", "Đứng dậy đi, sàn này chưa ai lau đâu."],
	"BỊ LỘ": ["Đi nhẹ kiểu đó cả ký túc xá dậy luôn.", "Bảo vệ nhớ mặt mày còn hơn giảng viên.", "Núp vậy là núp với chính mình thôi."],
	"08:00": ["Trễ một phút cũng là trễ, hỏi phòng thi đi.", "Mai mốt nhớ đặt năm cái báo thức.", "Cổng đóng rồi, năn nỉ chú bảo vệ không kịp đâu."],
}
const TIP_DEFAULT: String = "Đọc dòng phím trên màn hình rồi thử một cách khác. Hạng không chặn truyện."
const TIP_FIGHT: String = "Giữ [Q] để đỡ đòn thường. Thấy vòng đỏ thì lăn né [Space]: đòn đó không đỡ được."
const TIP_SWORD: String = "Giữ [Q] để đỡ và gạt kiếm, đòn nặng thì lăn né [Space]. Hắn choáng thì bấm [E] kết liễu."
const TIP_GUNS: String = "Núp [Ctrl] sau vật chắn, ló ra bắn rồi núp lại. Đừng đứng giữa chỗ trống."
const TIP_FORKLIFT: String = "Lên xe nâng bằng [F]. Chỉ húc vào hông xe Alexander lúc hắn sơ hở hoặc giơ càng."
## One tip per mission (beat id), written from the prompts of each mission and checked against how it can fail (fix round:
## the game's own word "rón rén" for [Ctrl] walking, no mechanic that does not exist). The sneaks do not fail when the
## player is seen (the guards fight), only when he goes down or runs; the crates are shot and time up is not a fail.
const TIPS: Dictionary = {
	"d1_stakeout": "Hắn sắp quay lại thì núp [Ctrl] ngay. Chụp lúc hắn nghiêng mặt: giơ máy [Q], bấm [E], đủ 3 ảnh trước khi giao hàng xong.",
	"d1_chase": "Giữ [Shift] để bám sát, gặp vật cản thì [Space] phóng qua hoặc [Ctrl] trượt qua. Tới gần hắn ở đoạn cuối thì bấm [Space] để vồ.",
	"d1_brawl": TIP_FIGHT,
	"d2_chase": "Áp sát rồi đạp [Q] bên trái hoặc [E] bên phải. Xe địch lao vào thì cúi [Ctrl].",
	"d2_duel": "Sói Xám ra đòn nặng có vòng đỏ: lăn né [Space] rồi phản công. Hắn choáng thì bấm [E].",
	"d3_sneak": "Tránh vùng sáng của đèn pha, núp sau container, rón rén [Ctrl] khi tới gần bảo vệ. Bị lộ thì núp rồi bắn trả.",
	"d3_gunfight": "Đèn pin quét tới thì giữ [X] đứng im giữa đám ma-nơ-canh. Lúc đấu súng, núp [Ctrl] rồi mới bắn.",
	"d3_crates": "Bắn vỡ từng thùng, bắn dây đai kệ pallet cho đổ cả kệ. Bảo vệ ở cổng nổ súng thì núp [Ctrl] rồi bắn trả.",
	"d3_boss": TIP_FORKLIFT,
	"d4_canteen": "Cầm khay đi thong thả, đừng chạy. Lại gần nghe tiếng ngân nga, đủ dấu hiệu rồi mới bấm [E] tố cáo: tố nhầm là bị nghi thêm.",
	"d4_brawl": "Đừng đứng giữa vòng vây. Lăn né [Space] ra ngoài rồi đánh từng tên một.",
	"d5_stealth": "Rón rén [Ctrl], đợi bảo vệ quay lưng rồi mới qua. Cúp điện thì nhìn đèn LED trên kính họ, đừng bật đèn pin [F].",
	"d5_gunfight": "Núp [Ctrl] sau tủ server, ló ra bắn rồi núp lại. Bắn tủ dán nhãn đỏ cho cả dãy đổ đè bảo vệ.",
	"d5_hack": "Gõ nhanh, đừng để chữ rơi xuống đáy. Bảo vệ xông vào thì núp sau thùng bắn trả, xong bấm [E] quay lại máy trước khi hết giờ.",
	"d5_duel": TIP_SWORD,
	"d6_shop": "Đọc kỹ đơn: cỡ ly, vị, topping; ba ly kia chỉ sai một thứ. Bấm đúng số [1] tới [4] trước khi khách bỏ đi.",
	"d6_backroom": "Hộp nhạc kêu là bảo vệ đi tới đó: men theo tường trái tới két, giữ [E]. Hắn kêu Hửm? là sắp ngoảnh lại, lùi khỏi tầm nhìn.",
	"d6_boat": "Tới cầu thấp thì cúi [Ctrl]. Mô tô nước áp sát thì đạp [Q] / [E], bám sát cano của Thị Lọ.",
	"d7_parking": "Áp sát rồi đạp [Q] / [E], hạ hết từng đợt trước khi chúng lên tới dốc cuối. Xe lao vào thì cúi [Ctrl].",
	"d7_warehouse": TIP_FORKLIFT,
	"d7_servers": TIP_SWORD,
	"d7_mannequins": "Rón rén [Ctrl] sau lưng bảo vệ, nấp sau vách trưng bày, đừng chạy. Bị thấy thì núp rồi bắn trả.",
	"d7_lasers": "Tia nháy mờ là sắp bật, vệt mờ chạy trước là tia quét sắp tới. Qua từng đoạn, đừng chạy thẳng một lèo.",
	"d7_boss1": "Nấp sau bệ bình cổ. Lọ ngắm tia đỏ thì chạy khỏi đó ngay, bình vỡ thì đổi chỗ nấp.",
	"d7_boss2": "Bật đèn pin [F] rọi vào mặt Lọ cho hắn chói mắt, rồi giữ [E] bật từng cầu dao.",
	"d7_boss3": TIP_SWORD,
	"d7_typing": "Gõ lần lượt từng dòng, đừng dừng tay: Lọ Thần gửi đề ra ngoài theo thời gian.",
}
## Ranked missions that never fail (no fail card, so no tip): the corridor walk, the bridge walk, the drift race.
const NEVER_FAIL: Array[String] = ["d1_corridor", "d2_bridge", "d2_drift"]

var title_label: Label
var reason_label: Label
var retry_button: Button
var leave_button: Button
var tip_label: Label
var quip_label: Label
static var _quip_i: int = 0
var easy_button: Button
var easy_note: Label
var shown: int = 0
var _mouse_was: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
## Fails per beat id for this run of the game (StoryMission.fail adds one, StoryMission.finish clears the beat).
static var _fails: Dictionary = {}


## One more fail of a beat; returns the new count.
static func note_fail(beat_id: String) -> int:
	if beat_id == "":
		return 0
	_fails[beat_id] = int(_fails.get(beat_id, 0)) + 1
	return int(_fails[beat_id])


static func fail_count(beat_id: String) -> int:
	return int(_fails.get(beat_id, 0))


## A won beat starts from zero again; "" clears every beat (tests).
static func clear_fails(beat_id: String = "") -> void:
	if beat_id == "":
		_fails.clear()
	else:
		_fails.erase(beat_id)


func _ready() -> void:
	layer = 116
	process_mode = Node.PROCESS_MODE_ALWAYS
	StingerAudio.warm()   # Wave 8: the trombone is built on a worker before the first fail (lairs too)
	visible = false
	visibility_changed.connect(_on_visibility_changed)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.0, 0.05, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -330.0
	panel.offset_right = 330.0
	panel.offset_top = -110.0
	panel.offset_bottom = 110.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.03, 0.14, 0.96)
	sb.border_color = Color("#FF3B5C")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 12
	sb.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	title_label = Label.new()
	title_label.name = "FailTitle"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_override("font", GameFXScript.vice_font(0.9, 0.26))
	title_label.add_theme_font_size_override("font_size", 48)
	title_label.add_theme_color_override("font_color", Color("#FF3B5C"))
	title_label.add_theme_color_override("font_outline_color", Color("#2A0E3A"))
	title_label.add_theme_constant_override("outline_size", 8)
	vb.add_child(title_label)
	reason_label = Label.new()
	reason_label.name = "FailReason"
	reason_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reason_label.custom_minimum_size = Vector2(600.0, 0.0)
	reason_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reason_label.add_theme_font_size_override("font_size", 18)
	reason_label.add_theme_color_override("font_color", Color("#F4F1FF"))
	vb.add_child(reason_label)
	quip_label = Label.new()
	quip_label.name = "FailQuip"
	quip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	quip_label.add_theme_font_size_override("font_size", 16)
	quip_label.add_theme_color_override("font_color", Color("#FFD27A"))
	vb.add_child(quip_label)
	tip_label = Label.new()
	tip_label.name = "FailTip"
	tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip_label.custom_minimum_size = Vector2(600.0, 0.0)
	tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_label.add_theme_font_size_override("font_size", 16)
	tip_label.add_theme_color_override("font_color", Color("#8FF6FF"))
	vb.add_child(tip_label)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 12)
	vb.add_child(hb)
	retry_button = _button("Fail_retry", "THỬ LẠI")
	retry_button.pressed.connect(func() -> void: _close(true))
	hb.add_child(retry_button)
	leave_button = _button("Fail_leave", "VỀ THẾ GIỚI MỞ")
	leave_button.pressed.connect(func() -> void: _close(false))
	hb.add_child(leave_button)
	easy_button = _button("Fail_easy", T_EASY)
	easy_button.custom_minimum_size = Vector2(512.0, 44.0)
	easy_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	easy_button.add_theme_stylebox_override("normal", GameFXScript.make_panel_style(Color("#7CFF6B"), Color(0.06, 0.16, 0.1, 0.95), 10))
	easy_button.pressed.connect(press_easy)
	easy_button.visible = false
	vb.add_child(easy_button)
	easy_note = Label.new()
	easy_note.name = "FailEasyNote"
	easy_note.text = T_EASY_ON
	easy_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	easy_note.add_theme_font_size_override("font_size", 14)
	easy_note.add_theme_color_override("font_color", Color(0.75, 0.75, 0.84))
	easy_note.visible = false
	vb.add_child(easy_note)


## Hidden by a button, a key or the host (StoryRoam sets visible = false): the HUD comes back.
func _on_visibility_changed() -> void:
	if not visible:
		HudSlots.curtain(self, false)
		StingerAudio.duck(self, DUCK_KEY, 0.0)


func _exit_tree() -> void:
	HudSlots.curtain(self, false)
	StingerAudio.duck(self, DUCK_KEY, 0.0)


func _button(n: String, text: String) -> Button:
	var b := Button.new()
	b.name = n
	b.text = text
	b.custom_minimum_size = Vector2(250.0, 44.0)
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_stylebox_override("normal", GameFXScript.make_panel_style(Color("#FF4FA3"), Color(0.12, 0.05, 0.2, 0.95), 10))
	b.add_theme_stylebox_override("hover", GameFXScript.make_panel_style(Color("#3FF2FF"), Color(0.2, 0.08, 0.3, 0.98), 10))
	return b


## The next line for this kind of fail ("" = an unknown title).
static func next_quip(title: String) -> String:
	var rows: Array = QUIPS.get(title, [])
	if rows.is_empty():
		return ""
	_quip_i += 1
	return String(rows[_quip_i % rows.size()])


## The tip of a mission (its beat id), TIP_DEFAULT for an unknown one.
static func tip_for(beat_id: String) -> String:
	return String(TIPS.get(beat_id, TIP_DEFAULT))


## `mission`: the failed StoryMission (its beat id picks the tip and the beat's fail count offers Chế độ Dễ); null = the
## default tip.
func show_fail(title: String, reason: String, mission: Node = null) -> void:
	title_label.text = title
	reason_label.text = reason
	quip_label.text = next_quip(title)
	var beat_id: String = ""
	var fails: int = 0
	if mission != null and is_instance_valid(mission):
		beat_id = String((mission.get("beat") as Dictionary).get("id", "")) if mission.get("beat") is Dictionary else ""
		fails = fail_count(beat_id) if beat_id != "" else (int(mission.get("fails")) if "fails" in mission else 0)
	tip_label.text = T_TIP % tip_for(beat_id)
	HudSlots.curtain(self, true)      # the card has the screen: no HUD panel peeks out from under it
	easy_button.visible = fails >= EASY_AT and not Difficulty.easy
	easy_note.visible = fails >= EASY_AT and Difficulty.easy
	visible = true
	shown += 1
	_mouse_was = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if retry_button.is_inside_tree():
		retry_button.grab_focus.call_deferred()
	StingerAudio.one_shot(self, "sad_trombone", -4.0)   # Wave 8 (spec 15.4): the trombone over a ducked bed
	StingerAudio.duck(self, DUCK_KEY, FAIL_DUCK_DB)
	fail_shown.emit(title)


func _close(retry: bool, easy: bool = false) -> void:
	if not visible:
		return
	visible = false
	if _mouse_was == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED   # both ways: no recapture click (which would also throw a punch)
	if easy and easy_pressed.get_connections().size() > 0:
		easy_pressed.emit()          # the host restarts the mission from its beat
	elif retry:
		retry_pressed.emit()
	else:
		leave_pressed.emit()


func press_retry() -> void:
	_close(true)


## "CHUYỂN SANG CHẾ ĐỘ DỄ VÀ THỬ LẠI": Dễ from now on (saved like the settings toggle), then the host restarts the
## mission from its beat (easy_pressed; a plain retry when nothing listens).
func press_easy() -> void:
	if not visible:
		return
	var fx: Node = get_node_or_null("/root/GameFX")
	if fx != null and fx.has_method("set_easy_mode"):
		fx.call("set_easy_mode", true)
	else:
		Difficulty.set_easy(true)
	_close(true, true)


func press_leave() -> void:
	_close(false)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey):
		return
	var k: InputEventKey = event
	if k.pressed and not k.echo and (k.physical_keycode == KEY_ENTER or k.physical_keycode == KEY_KP_ENTER or k.physical_keycode == KEY_R):
		_close(true)
		get_viewport().set_input_as_handled()
