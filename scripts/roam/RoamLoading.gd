# File: res://scripts/roam/RoamLoading.gd
# The loading card of free roam (plan 2026-11-17-w7-travel.md T6; review tech T3): FreeRoam builds its world on the main
# thread for seconds, 10-15 times per playthrough, and until now the last frame of the previous scene stayed on screen.
#   RoamLoading.enter(tree, scene_path, story)   shows the card on a top CanvasLayer under the root, lets it draw
#                                                 (WAIT_FRAMES process frames, with the tree paused and input
#                                                 swallowed: see show_then), then changes scene;
#   RoamLoading.release()                         FreeRoam calls it at the end of _ready: the card stays HOLD_FRAMES
#                                                 drawn frames of the new scene, fades out in FADE_S and frees itself.
# One tip per card, taken in order from the pool of the mode (story or free play), starting at a random one. A card that
# nobody releases frees itself after MAX_S seconds of wall-clock time, so a failed load never leaves it up.
# No GameFX / StageManager identifiers (class_name scripts compile before the autoloads in --script tests).
class_name RoamLoading
extends CanvasLayer

const GameFXScript: Script = preload("res://scripts/GameFX.gd")

const LAYER: int = 125
## Process frames between the card and the scene change. A call from an input event resumes its first wait in the same
## frame (input runs before process), so 3 waits give the card at least two drawn frames before the load blocks.
const WAIT_FRAMES: int = 3
const HOLD_FRAMES: int = 3
const FADE_S: float = 0.3
const MAX_S: float = 60.0
const PINK := Color("#FF4FA3")
const CYAN := Color("#3FF2FF")
const BG := Color(0.055, 0.025, 0.1, 1.0)
const T_TITLE: String = "ĐANG VÀO THÀNH PHỐ"
const T_SUB: String = "Vinhomes Grand Park · Nguyễn Xiển · Đại học FPT"
const T_TIP: String = "MẸO"
const T_WAIT: String = "Đang dựng thế giới mở, vài giây thôi..."
const TIPS_STORY: Array[String] = [
	"Cột sáng hồng trên trời là nơi cốt truyện tiếp tục. Vạch xanh trên đường và trên radar dẫn bạn tới đó.",
	"Nơi nào bạn đã từng tới thì giữ [T] để gọi xe ôm chở tới cột hồng ở đó. Miễn phí, chú còn kể chuyện cho nghe.",
	"Cuối ngày phải về BE6 ngủ. Lười chạy thì mở điện thoại [P], thẻ Nhiệm vụ, bấm Gọi xe về BE6.",
	"Chạy xe thẳng vào cột hồng rồi bấm [E]: xuống xe và nhận nhiệm vụ luôn.",
	"Đang bị truy nã thì không nhận được nhiệm vụ. Cắt đuôi trước đã.",
	"Trên xe: [Shift] là nitro, [Space] là drift, [Ctrl] là cúi người, [H] là còi.",
	"Bấm [M] để mở bản đồ: vạch xanh là đường tới nhiệm vụ, hình thoi là chỗ bạn đỗ xe.",
	"Đạt hạng S để mở mũ bảo hiểm và áo khoác mới trong thẻ Tủ đồ của điện thoại.",
	"Ban đêm quanh cầu Rạch Hầm có đua xe đường phố. Tìm chấm \"Đua\" trên radar.",
	"Bằng chứng tùy chọn quyết định kết thúc. Thấy cột hồng nào ghi (tùy chọn) thì đừng bỏ qua.",
	"Xe đỗ ở đâu thì nằm ở đó. Bấm [F] khi đứng cạnh xe để lên xe.",
	"Tin nhắn mới nằm trong điện thoại [P]. Thầy Mr.T không nhắn hai lần đâu.",
]
const TIPS_ROAM: Array[String] = [
	"Bấm [T] để đổi giờ trong ngày. Thử chạy xe lúc nửa đêm xem.",
	"Cột sáng màu là cửa vào các màn chơi: đứng vào trong rồi bấm [E].",
	"Bấm [F] để lấy xe máy. Trên xe: [Shift] là nitro, [Space] là drift.",
	"Bấm [M] để mở bản đồ: từ BE6 tới cổng trường là 5,5 km.",
	"[Shift] khi đi bộ là chạy nước rút. Thanh xanh là thể lực.",
	"Rơi xuống kênh không sao: vài giây sau bạn được vớt lên chỗ khô gần nhất.",
]

static var _card: RoamLoading = null
static var _pending: bool = false
static var _tip_i: int = -1

var tip: String = ""
var releasing: bool = false
var _root: Control
var _tip_label: Label
var _frames: int = 0
var _fade: float = 0.0
var _born_ms: int = 0


## The tips of a mode (tests: plain text, no emoji).
static func tips(story: bool) -> Array[String]:
	return TIPS_STORY if story else TIPS_ROAM


## The card on screen now (null = none).
static func current() -> RoamLoading:
	return _card if _card != null and is_instance_valid(_card) else null


## Shows the card (or keeps the one already up) with the next tip of the mode.
static func show_card(tree: SceneTree, story: bool) -> RoamLoading:
	var card: RoamLoading = current()
	if card == null:
		card = RoamLoading.new()
		_card = card
		tree.root.add_child(card)
	var pool: Array[String] = tips(story)
	_tip_i = (randi() % pool.size()) if _tip_i < 0 else (_tip_i + 1) % pool.size()
	card.set_tip(pool[_tip_i % pool.size()])
	card.releasing = false
	card._born_ms = Time.get_ticks_msec()
	card._frames = 0
	card._fade = 0.0
	card._root.modulate.a = 1.0
	return card


## Shows the card, waits until it has been drawn, then runs `action` (the scene change). The wait is WAIT_FRAMES frames
## in which the request is already made but the scene has not changed; they are made safe:
##   - a second call during the wait is ignored (one card, one scene change);
##   - the tree is paused, so the scene being left does nothing more under the card (its pause state is put back right
##     before the action);
##   - the card swallows every key, mouse button and pad button (_input), so the player cannot start anything else;
##   - if the scene was changed by someone else during the wait (code, not the player), the action is dropped and the
##     card leaves: the other scene change stands, this one does not override it.
static func show_then(tree: SceneTree, action: Callable, story: bool = false) -> void:
	if tree == null or _pending:
		return
	_pending = true
	show_card(tree, story)
	var from_scene: Node = tree.current_scene
	var was_paused: bool = tree.paused
	tree.paused = true
	for i: int in WAIT_FRAMES:
		await tree.process_frame
	_pending = false
	if tree.paused:
		tree.paused = was_paused
	if tree.current_scene != from_scene:
		release()
		return
	action.call()


## Free roam behind the card: the card first, then the scene change (StageManager.go_to_roam).
static func enter(tree: SceneTree, scene_path: String, story: bool = false) -> void:
	show_then(tree, func() -> void: tree.change_scene_to_file(scene_path), story)


## The world is built (FreeRoam._ready): the card leaves after HOLD_FRAMES drawn frames. No card = nothing to do.
static func release() -> void:
	var card: RoamLoading = current()
	if card != null:
		card.releasing = true
		card._frames = 0


func _init() -> void:
	name = "RoamLoading"
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_born_ms = Time.get_ticks_msec()
	_build()


func set_tip(text: String) -> void:
	tip = text
	_tip_label.text = text


func _build() -> void:
	_root = Control.new()
	_root.name = "Card"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)
	for band: Array in [[0.0, PINK], [1.0, CYAN]]:
		var line := ColorRect.new()
		line.color = band[1]
		line.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if float(band[0]) == 0.0 else Control.PRESET_BOTTOM_WIDE)
		if float(band[0]) == 0.0:
			line.offset_bottom = 6.0
		else:
			line.offset_top = -6.0
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(line)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.custom_minimum_size = Vector2(820.0, 0.0)
	center.add_child(col)
	var title: Label = _label(T_TITLE, 46, PINK)
	title.add_theme_font_override("font", GameFXScript.vice_font(0.9, 0.26))
	title.add_theme_constant_override("outline_size", 10)
	col.add_child(title)
	col.add_child(_label(T_SUB, 18, CYAN))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 26.0)
	col.add_child(gap)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.04, 0.17, 0.96)
	sb.border_color = PINK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 16
	sb.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", sb)
	col.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	box.add_child(_label(T_TIP, 16, CYAN))
	_tip_label = _label("", 24, Color("#F4F1FF"))
	_tip_label.name = "Tip"
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.custom_minimum_size = Vector2(760.0, 0.0)
	box.add_child(_tip_label)
	var wait: Label = _label(T_WAIT, 15, Color("#B8A9D9"))
	wait.name = "Wait"
	col.add_child(wait)


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.1, 0.95))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _process(delta: float) -> void:
	if not releasing:
		if Time.get_ticks_msec() - _born_ms > int(MAX_S * 1000.0):
			releasing = true   # nobody released it (a failed load): never stay up for good
		return
	_frames += 1
	if _frames <= HOLD_FRAMES:
		return
	_fade += minf(delta, 0.05)   # the first frames after a long build carry a huge delta: fade by drawn frames
	_root.modulate.a = clampf(1.0 - _fade / FADE_S, 0.0, 1.0)
	if _fade >= FADE_S:
		queue_free()


## While the card covers the screen (until it starts to fade) no key, mouse button or pad button reaches the game: not
## during the wait before the scene change, and not the presses made during the load, which arrive right after it.
func _input(event: InputEvent) -> void:
	if _fade > 0.0:
		return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if _card == self:
		_card = null
