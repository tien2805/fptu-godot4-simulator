# File: res://scripts/StageExtra_EOSExam.gd
# EXTRA: TRỢ GIẢNG COI THI (spec 2026-11-17-waves-8-9-master-design.md 8.7; plan 2026-12-24-w11-stages3.md). 90 s in room 311:
#   - Walk [WASD] or watch the CCTV [C] (20 s of battery per shift, 30 on Dễ). A cheat only gives himself away in a short
#     "tell"; honest students stretch, scratch their heads and stare at the ceiling too.
#   - [F] takes the evidence photo while the tell runs (8 photos, 10 on Dễ; in the CCTV view the left mouse button too).
#     [E] inspects the desk: with a photo [Space] books the student, [Shift+Space] books without one (a gamble).
#   - A wrongful booking costs Uy tín (at 0 the exam office sends you home) and the whole room turns to look at you.
#   - [Tab] shows the shift's rule sheet (from shift 4 with the seat list).
# The five shifts (SHIFTS; Wave 11) are the class levels. shift() picks the rules:
#   1 Alt+Tab only, five cheats among twelve desks, tells 30 % longer (the story beat d0_exam always plays this one)
#   2 phones under the desk   3 earbuds and the watch "Táo Cắn Dở"
#   4 a seat swap: name and code on the tag both differ from the seat list -> [Q] books it, no photo needed; one wrong digit
#     alone is a typing error on the list (innocent)
#   5 a decoy who acts guilty and is not: his photo opens the booking too, but it shows what he really does; booking him
#     costs double
#   0 free play (hub, menu, campus): the old mixed exam, 16 desks, six cheats of all four kinds, five to book.
# The booking pays off (_payoff_begin): the director's push-in in slow motion, the head drops to the desk, a stamp. The exam
# clock and the keys wait meanwhile. The story's last booking keeps its own path (_story_finish: mark, 1 s, the replay).
# The dossier (dossier, strip_label, card_panel): the first catch of each kind shows "THỦ ĐOẠN: ..." for 1.5 s and stays in
# the strip at the top. The HUD pieces sit in HudSlots.
# Tests and sims: force the shift with StageShell.force_level; `sim` = true skips every effect (sound, popups, tweens, cuts)
# and lets tick(delta) be stepped by hand (tests/support/exam_bot.gd); `rng` seeds the deal. shell_retry() starts the shift
# again in place. The result goes through StageShell.finish.
class_name StageExtra_EOSExam
extends Node3D

@onready var proctor: CharacterBody3D = $Proctor
@onready var walk_cam: Camera3D = $Proctor/Camera3D
@onready var timer_label: Label = $HUD/TopBar/TimerPanel/TimerLabel
@onready var count_label: Label = $HUD/TopBar/ScorePanel/CountLabel
@onready var prompt_panel: PanelContainer = $HUD/PromptPanel
@onready var prompt_label: Label = $HUD/PromptPanel/PromptLabel

@onready var inspect_panel: PanelContainer = $HUD/CenterModals/InspectModal
@onready var inspect_vbox: VBoxContainer = $HUD/CenterModals/InspectModal/Margin/VBox
@onready var inspect_title: Label = $HUD/CenterModals/InspectModal/Margin/VBox/Title
@onready var inspect_text: Label = $HUD/CenterModals/InspectModal/Margin/VBox/StatusLabel
@onready var confiscate_btn: Button = $HUD/CenterModals/InspectModal/Margin/VBox/ConfiscateButton
@onready var close_btn: Button = $HUD/CenterModals/InspectModal/Margin/VBox/CloseButton

@onready var modal_overlay: ColorRect = $HUD/ModalOverlay
@onready var modal_title: Label = $HUD/ModalOverlay/Center/Card/Margin/VBox/TitleLabel
@onready var modal_sub: Label = $HUD/ModalOverlay/Center/Card/Margin/VBox/SubLabel
@onready var replay_btn: Button = $HUD/ModalOverlay/Center/Card/Margin/VBox/ReplayCampaignButton
@onready var menu_btn: Button = $HUD/ModalOverlay/Center/Card/Margin/VBox/MenuButton
@onready var retry_btn: Button = $HUD/ModalOverlay/Center/Card/Margin/VBox/RetryButton
@onready var hud: CanvasLayer = $HUD

enum Tell { NONE, ALT_TAB, PHONE, EARBUD, WATCH, SWAP }

const STAGE_TIME: float = 90.0
const MAX_PHOTOS: int = 8
const MAX_PHOTOS_EASY: int = 10
const TELL_SCALE_EASY: float = 1.3
const GAP_EASY: float = 0.45                # Dễ: the cheats show themselves more often
const CCTV_S: float = 20.0
const CCTV_S_EASY: float = 30.0
const REP_WRONG: int = 35
const REP_DECOY: int = 70                   # the decoy costs double
const REP_FORCED: int = 10                  # a real cheat booked without a photo
## The shifts (index = shift(); 0 = free play). "tells": the kinds dealt, "starts": the exam second each of them wakes up
## (empty: the kind's own TELL_INFO start), "gap": the factor on the wait between two tells of a cheat, "swap": two
## students in each other's seats, "typo": a misprint on the seat list (one digit of a code, or a name), "decoy": the student who acts guilty, "rule": the sheet's new line.
const SHIFTS: Array[Dictionary] = [
	{"desks": 16, "need": 5, "scale": 1.0, "gap": 1.65, "tells": [Tell.ALT_TAB, Tell.ALT_TAB, Tell.PHONE, Tell.PHONE, Tell.EARBUD, Tell.WATCH],
		"starts": [], "swap": false, "typo": false, "decoy": false, "rule": "Đủ mọi thủ đoạn, đủ mọi lý do."},
	{"desks": 12, "need": 5, "scale": 1.3, "gap": 2.35, "tells": [Tell.ALT_TAB, Tell.ALT_TAB, Tell.ALT_TAB, Tell.ALT_TAB, Tell.ALT_TAB],
		"starts": [0.0, 4.0, 18.0, 34.0, 50.0], "swap": false, "typo": false, "decoy": false,
		"rule": "Màn hình chớp XANH LÁ là Alt+Tab ra ngoài EOS."},
	{"desks": 16, "need": 5, "scale": 1.15, "gap": 2.6, "tells": [Tell.PHONE, Tell.ALT_TAB, Tell.PHONE, Tell.PHONE, Tell.ALT_TAB, Tell.PHONE],
		"starts": [0.0, 4.0, 15.0, 28.0, 40.0, 52.0], "swap": false, "typo": false, "decoy": false,
		"rule": "Cúi đầu, gầm bàn sáng XANH DƯƠNG là điện thoại."},
	{"desks": 16, "need": 5, "scale": 1.0, "gap": 1.5, "tells": [Tell.EARBUD, Tell.WATCH, Tell.ALT_TAB, Tell.WATCH, Tell.EARBUD, Tell.PHONE],
		"starts": [0.0, 4.0, 8.0, 18.0, 28.0, 38.0], "swap": false, "typo": false, "decoy": false,
		"rule": "Tay che tai có đốm sáng: tai nghe. Cổ tay sáng xanh: Táo Cắn Dở."},
	{"desks": 16, "need": 6, "scale": 0.9, "gap": 1.55, "tells": [Tell.EARBUD, Tell.ALT_TAB, Tell.WATCH, Tell.PHONE, Tell.PHONE],
		"starts": [0.0, 6.0, 14.0, 24.0, 34.0], "swap": true, "typo": true, "decoy": false,
		"rule": "Đổi chỗ: thẻ lệch CẢ tên lẫn mã so với danh sách, bấm [Q] khi soi. Chỉ lệch tên hoặc chỉ lệch mã là lỗi gõ máy."},
	{"desks": 16, "need": 6, "scale": 0.8, "gap": 1.35, "tells": [Tell.WATCH, Tell.EARBUD, Tell.PHONE, Tell.ALT_TAB, Tell.PHONE],
		"starts": [0.0, 6.0, 14.0, 24.0, 34.0], "swap": true, "typo": true, "decoy": true,
		"rule": "Có một em nhìn rất gian mà oan. Đọc kỹ ảnh trước khi ký: bắt oan em này mất gấp đôi uy tín."}
]
## The photo key (Wave 7: its own key, not the walk-back key) and its glyph in every prompt.
const PHOTO_KEY: Key = KEY_F
const T_PHOTO: String = "[F]"
const INSPECT_RANGE: float = 3.2
## The hint and the prompt fit between the two 270-280 px columns, so an open rule sheet never pushes them up the screen.
const BOTTOM_W: float = 676.0
const TELL_INFO: Dictionary = {
	Tell.ALT_TAB: {"name": "Alt+Tab giấu tài liệu", "rule": "Điều 1: Mở ứng dụng ngoài EOS", "dur": 1.5, "gap": [5.0, 8.0], "start": 0.0,
		"short": "Alt+Tab", "line": "Mở tài liệu, chớp mắt là về lại bài thi. Màn hình thì không biết nói dối."},
	Tell.PHONE: {"name": "Điện thoại sáng xanh dưới gầm bàn", "rule": "Điều 2: Thiết bị liên lạc trong phòng thi", "dur": 1.2, "gap": [6.0, 9.0], "start": 25.0,
		"short": "Điện thoại gầm bàn", "line": "Không ai cười với đầu gối của mình lâu như vậy."},
	Tell.EARBUD: {"name": "Tai nghe bluetooth nhận đáp án", "rule": "Điều 2: Thiết bị liên lạc trong phòng thi", "dur": 0.85, "gap": [6.0, 9.5], "start": 50.0,
		"short": "Tai nghe", "line": "Tay che tai, miệng lẩm bẩm A, C, C, D. Đầu dây bên kia cũng rớt môn này."},
	Tell.WATCH: {"name": "Đồng hồ Táo Cắn Dở hiện đáp án", "rule": "Điều 3: Thiết bị thông minh đeo tay", "dur": 0.85, "gap": [6.0, 9.5], "start": 50.0,
		"short": "Táo Cắn Dở", "line": "Xem giờ 14 lần một phút. Đồng hồ nhắc: câu 7 chọn B."},
	Tell.SWAP: {"name": "Đổi chỗ ngồi để chép bài", "rule": "Điều 4: Ngồi sai chỗ trong danh sách", "dur": 0.0, "gap": [0.0, 0.0], "start": 0.0,
		"short": "Đổi chỗ", "line": "Hai em, hai cái thẻ, không cái nào đúng ghế."}
}
## What a photo of the decoy really shows (shift 5), by the act he copies.
const DECOY_INFO: Dictionary = {
	Tell.PHONE: "Ánh sáng VÀNG dưới gầm bàn là đèn pin soi bịch bánh tráng trộn",
	Tell.WATCH: "Đồng hồ kim của ông nội, mặt tối thui, chết máy từ 2009"
}
const NAMES: Array[String] = ["Tuấn", "Linh", "Khoa", "My", "Đạt", "Trang", "Huy", "Ngân", "Phúc", "Vy", "Long", "Hà", "Quân", "Thảo", "Bảo", "Nhi"]
## Names of nobody in the room: a misprinted name on the seat list.
const MISPRINTS: Array[String] = ["Tú", "Lan", "Nam", "Thư", "Hùng", "Vân"]
const GREEN_SCREEN := Color("#1F7A4D")
const BLUE_GLOW := Color("#74B9FF")
const SNACK_GLOW := Color("#FFA63D")
## A station is built at this scale (the desk is 0.8 m high); the student on it is scaled back to a real person.
const STATION_K: float = 0.62
const SEAT_X: float = 0.32                  # the student sits right of the screen, so it can be read over the shoulder
## Poses {CharacterBuilder joint: Euler} over the "type" clip.
const POSE_REST: Dictionary = {"torso": Vector3(-0.12, 0.0, 0.0), "head": Vector3(-0.18, 0.0, 0.0),
	"shoulder_l": Vector3(0.45, 0.0, 0.14), "shoulder_r": Vector3(0.45, 0.0, -0.14), "elbow_l": Vector3(1.45, 0.0, 0.0), "elbow_r": Vector3(1.45, 0.0, 0.0)}
const POSE_PHONE: Dictionary = {"torso": Vector3(-0.3, 0.0, 0.0), "head": Vector3(-0.6, 0.0, 0.0),
	"shoulder_l": Vector3(0.3, 0.0, 0.1), "shoulder_r": Vector3(0.3, 0.0, -0.1), "elbow_l": Vector3(0.75, 0.0, 0.0), "elbow_r": Vector3(0.75, 0.0, 0.0)}
const POSE_EARBUD: Dictionary = {"head": Vector3(-0.1, 0.0, 0.32), "shoulder_r": Vector3(1.15, 0.0, -0.55), "elbow_r": Vector3(2.35, 0.0, 0.0)}
const POSE_WATCH: Dictionary = {"head": Vector3(-0.3, -0.35, 0.0), "shoulder_r": Vector3(1.05, 0.0, -0.1), "elbow_r": Vector3(1.75, 0.0, 0.0)}
const POSE_SLUMP: Dictionary = {"torso": Vector3(-0.95, 0.0, 0.08), "head": Vector3(-0.5, 0.3, 0.2),
	"shoulder_l": Vector3(1.3, 0.0, 0.3), "shoulder_r": Vector3(1.1, 0.0, -0.3), "elbow_l": Vector3(1.4, 0.0, 0.0), "elbow_r": Vector3(1.0, 0.0, 0.0)}
const FIDGETS: Array[Dictionary] = [
	{"shoulder_l": Vector3(2.6, 0.0, 0.35), "shoulder_r": Vector3(2.6, 0.0, -0.35), "elbow_l": Vector3(0.35, 0.0, 0.0), "elbow_r": Vector3(0.35, 0.0, 0.0), "head": Vector3(0.25, 0.0, 0.0)},
	{"shoulder_l": Vector3(1.7, 0.0, 0.5), "elbow_l": Vector3(2.35, 0.0, 0.0), "head": Vector3(-0.1, 0.0, -0.15)},
	{"head": Vector3(0.42, 0.25, 0.0), "torso": Vector3(0.05, 0.0, 0.0)}
]

var time_left: float = STAGE_TIME
## The deal's own generator (sims seed it) and the no-effects switch (see the header).
var rng := RandomNumberGenerator.new()
var sim: bool = false
var pool: Array[Dictionary] = []           # the sixteen built desks; `stations` is this shift's part of them
var is_stage_ended: bool = false
var stations: Array[Dictionary] = []
var caught: int = 0
var wrong_books: int = 0
var photos_used: int = 0
var reputation: int = 100
var score: int = 0
var current_idx: int = -1
var evidence_log: Array[String] = []
var is_cctv: bool = false
var cctv_cam: Camera3D
var cctv_hover_idx: int = -1
var cctv_panel: PanelContainer
@onready var top_bar: Control = $HUD/TopBar
var cctv_label: Label
var evidence_panel: PanelContainer
var evidence_label: Label
var hint_label: Label
var force_btn: Button
var tex_eos: Texture2D
var decoy_timer: float = 3.0
var mat_desk: StandardMaterial3D
var desk_meshes: Dictionary = {}
var cctv_marker: MeshInstance3D
var proctor_model: Node3D
## Story beat d0_exam (A2-D11): the protagonist replaces the proctor, Mr.T stands at the front desk, a replay recorder
## tracks the protagonist and the cheaters; the final confiscation plays seg_d0_exam before the result.
var story: bool = false
var story_rec: CineReplayRecorder
var story_finishing: bool = false
var mr_t: Node3D
## Wave 2 (plan 2026-10-29-w2-early.md Task 3, master plan Q4b): the planted glasses glint, story only. At GLINT_AT s of
## the exam the protagonist's bag on the floor beside Mr.T glints red: a slow push-in (GLINT_PUSH_S; the exam clock, the class
## and the keys frozen) with the dun-dun-duun sting, held GLINT_HOLD_S, then back to the camera that was on. Once.
const GLINT_AT: float = 38.0
const GLINT_PUSH_S: float = 2.2
const GLINT_HOLD_S: float = 0.8
const GLINT_FOV: float = 30.0
const BAG_POS := Vector3(5.3, 0.0, 1.6)      # on the free floor beside Mr.T, between the second and the third row
var glint_state: String = ""            # "" | "push" | "done"
var glint_t: float = 0.0
var glint_cam: Camera3D
var glint_prev: Camera3D
var glint_from: Transform3D
var glint_fov0: float = 70.0
var bag: Node3D
var glint_star: MeshInstance3D
var glint_cues: Array[String] = []
## The booking payoff (real seconds): the push-in, the head on the desk, the stamp; a wrongful one: the room looks.
const PAYOFF_S: float = 1.0
const PAYOFF_CUT_S: float = 0.6
const DROP_AT: float = 0.18
const STAMP_AT: float = 0.34
const WRONG_S: float = 1.1
const CARD_S: float = 1.5
const SHEET_AUTO_S: float = 7.0
var payoff: Dictionary = {}                # {"st", "right", "t", "then": Callable, "dropped", "stamped"}
var payoffs: int = 0                       # tests: how many ran, and the director cuts they got
var payoff_cuts: int = 0
var stamp_label: Label
var dossier: Array[int] = []               # the tell kinds caught, in order
var strip: PanelContainer
var strip_row: HBoxContainer
var card_panel: PanelContainer
var card_title_label: Label
var card_line_label: Label
var card_t: float = 0.0
var card_kind: int = Tell.NONE             # waits for the payoff's end
var cctv_left: float = CCTV_S
var cctv_bar: ProgressBar
var meter_panel: PanelContainer
var meter_label: Label
var sheet: PanelContainer
var sheet_box: VBoxContainer
var sheet_auto: float = SHEET_AUTO_S       # the sheet shows itself at the start, then closes ([Tab] takes over)
var seat_labels: Array[Label] = []
var swap_btn: Button
var won: bool = false
var _meter_secs: int = -1
var cam_yaw: float = PI # yaw camera đang bám (PI = nhìn về phía bảng / cửa sổ D1)

## Photos for the whole exam: 8 on Thường, 10 on Dễ.
static func max_photos() -> int:
	return int(Difficulty.pick(MAX_PHOTOS, MAX_PHOTOS_EASY))


## The rules that play: 0 free play, 1 the story beat, 1 to 5 the class level (see SHIFTS).
static func shift() -> int:
	if classed():
		return clampi(StageShell.level(), 1, SHIFTS.size() - 1)
	return 1 if StoryStage.in_story(StageManager.StageID.STAGE_EXTRA_EOS) else 0


static func rules() -> Dictionary:
	return SHIFTS[shift()]


## Seconds of CCTV battery for the shift: 20 on Thường, 30 on Dễ.
static func cctv_max() -> float:
	return float(Difficulty.pick(CCTV_S, CCTV_S_EASY))


## How long a tell stays visible, as a factor (the shift's, x1.3 on Dễ).
static func tell_scale() -> float:
	return float(rules()["scale"]) * float(Difficulty.pick(1.0, TELL_SCALE_EASY))


## Cheats to book: the shift's number, one fewer on Dễ in the two swap shifts.
static func need_caught() -> int:
	return int(rules()["need"]) - (1 if Difficulty.easy and bool(rules()["swap"]) else 0)


## Played as a class level (not the story beat, not free play).
static func classed() -> bool:
	return not StoryStage.in_story(StageManager.StageID.STAGE_EXTRA_EOS) and (StageShell.class_id() != "" or StageShell.force_level > 0)


## Cheats in the room: the tells and the two swapped students.
static func cheat_count() -> int:
	return (rules()["tells"] as Array).size() + (2 if bool(rules()["swap"]) else 0)


## The card's title: the shift's level only in a class.
static func card_title() -> String:
	return ("Trợ giảng coi thi · ca %d" % StageShell.level()) if classed() else "Trợ giảng coi thi"


## Vật liệu riêng (có alpha) cho thân & đầu giám thị để camera lại gần thì mờ dần.
func _setup_proctor_materials() -> void:
	# Giám thị = CharacterBuilder "proctor" (sơ mi trắng, cà vạt, thẻ, kính). CSG BodyMesh/HeadMesh cũ ẩn đi.
	# Gốc Proctor (CharacterBody3D) ở y = 0.85, mặt hướng +Z (theo _handle_movement) → model y = -0.85, xoay PI.
	for n: String in ["BodyMesh", "HeadMesh"]:
		var g: Node3D = proctor.get_node_or_null(n)
		if g:
			g.visible = false
	var pm_opts: Dictionary = {"preset": "proctor", "seed": 2026, "name": "ProctorModel", "female": false}
	if story:
		pm_opts = StoryUtil.hero_opts(pm_opts)
		pm_opts["name"] = "ProctorModel"
	proctor_model = CharacterBuilder.build(pm_opts)
	proctor_model.position = Vector3(0.0, -0.85, 0.0)
	proctor_model.rotation.y = PI
	proctor.add_child(proctor_model)
	var badge := Label3D.new()
	badge.text = StoryUtil.fmt("{name} · GIÁM THỊ PHỤ") if story else "GIÁM THỊ"
	badge.font_size = 18
	badge.outline_size = 6
	badge.modulate = Color("#F1C40F")
	badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	badge.position = Vector3(0.0, 1.45, 0.0)
	proctor.add_child(badge)

func _ready() -> void:
	story = StoryStage.in_story(StageManager.StageID.STAGE_EXTRA_EOS)
	modal_overlay.visible = false
	prompt_panel.visible = false
	inspect_panel.visible = false

	_load_eos_texture()
	_build_room_311_world()
	rng.randomize()
	_build_exam_stations()
	_build_cctv()
	_build_hud_extras()
	_deal_shift()

	confiscate_btn.pressed.connect(_on_confiscate_pressed)
	close_btn.pressed.connect(_on_close_inspect)
	replay_btn.pressed.connect(_on_replay_pressed)
	menu_btn.pressed.connect(_on_menu_pressed)
	retry_btn.pressed.connect(_on_retry_pressed)
	CameraDirector.ensure(self)
	Impact.prepare(self)
	StingerAudio.warm()
	GameFX.disable_button_focus(hud)
	GameFX.upgrade_scene_visuals(self, "exam")
	GameFX.music_play("stage_extra_exam", 0.3)
	walk_cam.top_level = true
	proctor.rotation.y = PI
	cam_yaw = PI
	_setup_proctor_materials()
	_update_walk_camera(1.0)
	_update_hud()
	if story:
		_setup_story()
		GameFX.popup(StoryUtil.fmt("Mr.T nhờ {name} làm giám thị phụ – chụp bằng chứng giúp thầy. %s chụp · [E] lập biên bản · [C] CCTV" % T_PHOTO), GameFX.FPT_YELLOW, 24, 4.0)
	else:
		GameFX.popup(("CA %d · " % shift() if classed() else "") + "GIỜ THI EOS BẮT ĐẦU. QUAN SÁT → %s CHỤP → [E] LẬP BIÊN BẢN" % T_PHOTO, GameFX.FPT_YELLOW, 24, 3.5)

## Story: Mr.T (the fictional lecturer, role mr_t) at the front desk by the board, facing the class; the replay recorder.
func _setup_story() -> void:
	mr_t = CharacterBuilder.build({"preset": "lecturer", "seed": 1995, "glasses": true, "name": "MrT"})
	mr_t.set_meta("role", "mr_t")
	add_child(mr_t)
	mr_t.position = Vector3(5.0, 0.0, 2.7)
	mr_t.rotation.y = PI * 0.5
	var tag := Label3D.new()
	tag.text = "Mr.T"
	tag.font_size = 22
	tag.outline_size = 6
	tag.modulate = Color("#B98CFF")
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = Vector3(0.0, 2.0, 0.0)
	mr_t.add_child(tag)
	_build_bag()
	_reset_story()


## The replay recorder on this deal's cheats, and the glint armed again (also on a retry in place).
func _reset_story() -> void:
	if story_rec and is_instance_valid(story_rec):
		story_rec.queue_free()
	var tracked: Array = [proctor_model]
	for st: Dictionary in stations:
		if bool(st["is_cheater"]):
			tracked.append(st["student"])
	story_rec = StoryStage.make_recorder(self, tracked)
	story_finishing = false
	glint_state = ""
	glint_t = 0.0


## The protagonist's backpack on the floor beside Mr.T, the planted smart glasses peeking out, a hidden red glint.
func _build_bag() -> void:
	bag = CineFX.build_prop("backpack")
	bag.name = "HeroBag"
	add_child(bag)
	bag.position = BAG_POS
	bag.rotation.y = -PI * 0.35
	var gl: Node3D = CineFX.build_prop("glasses")
	bag.add_child(gl)
	gl.position = Vector3(0.0, 0.5, -0.05)
	gl.rotation = Vector3(-0.5, 0.3, 0.0)
	glint_star = MeshInstance3D.new()
	glint_star.name = "GlassesGlint"
	var qm := QuadMesh.new()
	qm.size = Vector2(0.22, 0.22)
	glint_star.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.15, 0.1)
	var soft := GradientTexture2D.new()         # a round glow; the bare quad was a flat red square
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	soft.gradient = Gradient.new()
	soft.gradient.set_color(0, Color.WHITE)
	soft.gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	m.albedo_texture = soft
	m.emission_enabled = true
	m.emission = Color(1.0, 0.1, 0.05)
	m.emission_energy_multiplier = 4.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.set_meta("vice_done", true)
	glint_star.material_override = m
	glint_star.visible = false
	bag.add_child(glint_star)
	glint_star.position = Vector3(0.05, 0.56, -0.12)
	StoryAudio.warm(["dun_dun_duun"])


func _bag_top() -> Vector3:
	return bag.global_position + Vector3(0.0, 0.5, 0.0)


## The glint: a director-style push-in from the current camera onto the bag (story only, once).
func _start_glint() -> void:
	glint_state = "push"
	glint_t = 0.0
	glint_prev = get_viewport().get_camera_3d()
	glint_from = glint_prev.global_transform if glint_prev else walk_cam.global_transform
	glint_fov0 = glint_prev.fov if glint_prev else 70.0
	glint_cam = Camera3D.new()
	glint_cam.name = "GlintCam"
	add_child(glint_cam)
	glint_cam.global_transform = glint_from
	glint_cam.fov = glint_fov0
	glint_cam.make_current()
	glint_star.visible = true
	prompt_panel.visible = false
	cctv_panel.visible = false
	glint_cues.append("dun_dun_duun")
	if StoryAudio.ready_for(["dun_dun_duun"]):
		var sp := AudioStreamPlayer.new()
		sp.bus = "SFX"   # on the "Hiệu ứng" slider (it played on Master)
		sp.stream = StoryAudio.stream_once("dun_dun_duun")
		sp.volume_db = StoryAudio.cue_db("dun_dun_duun") - 2.0
		add_child(sp)
		sp.play()
		sp.finished.connect(sp.queue_free)
	GameFX.popup("...Cái gì vừa lóe đỏ trong balo mình vậy?", Color("#FF6B5A"), 22, GLINT_PUSH_S + GLINT_HOLD_S)


func _tick_glint(delta: float) -> void:
	glint_t += delta
	var u: float = clampf(glint_t / GLINT_PUSH_S, 0.0, 1.0)
	var e: float = u * u * (3.0 - 2.0 * u)
	var look: Vector3 = _bag_top()
	var away: Vector3 = glint_from.origin - look
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.01 else Vector3(-1.0, 0.0, 0.0)
	away = Vector3(-1.0, 0.0, clampf(away.z, -0.3, 0.3)).normalized()   # from the open aisle, never past Mr.T or a student
	var close: Vector3 = look + away * 1.25 + Vector3(0.0, 0.45, 0.0)
	var pos: Vector3 = glint_from.origin.lerp(close, e)
	var aim: Vector3 = (glint_from.origin - glint_from.basis.z * 4.0).lerp(look, minf(1.0, e * 2.5))   # the view swings onto the bag first
	if (aim - pos).length_squared() > 1e-4:
		glint_cam.look_at_from_position(pos, aim, Vector3.UP)
	glint_cam.fov = lerpf(glint_fov0, GLINT_FOV, e)
	glint_star.scale = Vector3.ONE * (0.7 + 0.5 * absf(sin(glint_t * 7.0)))
	if glint_t >= GLINT_PUSH_S + GLINT_HOLD_S:
		_end_glint()


func _end_glint() -> void:
	glint_state = "done"
	glint_star.visible = false
	current_idx = -1
	if is_cctv:
		cctv_cam.make_current()
		cctv_panel.visible = true
	else:
		walk_cam.make_current()
	if glint_cam:
		glint_cam.queue_free()
	glint_cam = null

## Story: the final confiscation -> mark, a short beat of the student being led off, the replay, then the result.
func _story_finish(st: Dictionary) -> void:
	story_finishing = true
	inspect_panel.visible = false
	story_rec.mark("blow")
	await get_tree().create_timer(StoryStage.REPLAY_AFTER + 0.2, false).timeout
	var slot: String = String(StoryStage.context_for(StageManager.StageID.STAGE_EXTRA_EOS).get("replay", "seg_d0_exam"))
	var rp: CineReplay = StoryStage.play_replay(self, story_rec, slot, proctor_model, st["student"])
	if rp:
		await rp.finished
	story_finishing = false
	_complete_stage()

func _load_eos_texture() -> void:
	var path: String = "res://assets/textures/eos_exam_screen.png"
	if FileAccess.file_exists(path):
		var img: Image = GameFX.load_image_any(path)
		if img:
			tex_eos = ImageTexture.create_from_image(img)

# ===========================================================================
# DỰNG PHÒNG THI
# ===========================================================================
## The sixteen desks, built once; _deal_shift() hands out the seats, the names and the cheats (again on a retry).
func _build_exam_stations() -> void:
	var root: Node3D = $ExamRoom/Stations
	mat_desk = StandardMaterial3D.new()
	mat_desk.albedo_color = Color("#34495E")
	for idx: int in 16:
		pool.append(_build_station(root, idx))
	# Bảng quy chế trên tường phía D1 (tường -Z)
	var board := Label3D.new()
	board.text = "PHÒNG 311 – EOS PRACTICAL CODING – 08:00 → 09:30\nĐ1 Ứng dụng ngoài EOS · Đ2 Thiết bị liên lạc · Đ3 Thiết bị đeo tay · Đ4 Ngồi đúng chỗ"
	board.font_size = 22
	board.outline_size = 7
	board.modulate = Color("#F1C40F")
	board.position = Vector3(0.0, 2.85, -4.86)
	$ExamRoom.add_child(board)


## One box of the desk or the chair (station units); the box meshes are shared by the sixteen desks.
func _desk_box(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	if not desk_meshes.has(size):
		var bm := BoxMesh.new()
		bm.size = size
		desk_meshes[size] = bm
	var mi := MeshInstance3D.new()
	mi.mesh = desk_meshes[size]
	mi.material_override = mat_desk
	mi.position = pos
	parent.add_child(mi)


func _build_station(root: Node3D, idx: int) -> Dictionary:
	var station := Node3D.new()
	station.scale = Vector3.ONE * STATION_K
	root.add_child(station)
	# a real desk, open on the student's side (the phone under it must be seen), and a chair
	_desk_box(station, Vector3(2.5, 0.08, 1.25), Vector3(0.0, 1.22, -0.05))
	_desk_box(station, Vector3(0.08, 1.18, 1.1), Vector3(-1.2, 0.59, -0.05))
	_desk_box(station, Vector3(0.08, 1.18, 1.1), Vector3(1.2, 0.59, -0.05))
	_desk_box(station, Vector3(2.32, 0.7, 0.06), Vector3(0.0, 0.8, -0.6))
	_desk_box(station, Vector3(0.7, 0.07, 0.7), Vector3(SEAT_X, 0.68, 1.02))
	_desk_box(station, Vector3(0.7, 0.55, 0.06), Vector3(SEAT_X, 1.12, 1.42))
	_desk_box(station, Vector3(0.1, 0.66, 0.1), Vector3(SEAT_X, 0.33, 1.02))

	var mat_screen := StandardMaterial3D.new()
	var monitor := MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(1.2, 0.8, 0.08)
	monitor.mesh = mm
	monitor.material_override = mat_screen
	monitor.position = Vector3(-0.5, 1.72, -0.3)
	monitor.rotation.y = 0.18
	station.add_child(monitor)

	var student: Node3D = CharacterBuilder.build({"preset": "student", "seed": 900 + idx * 23, "name": "Student%02d" % idx, "backpack": false, "animate": false})
	student.scale = Vector3.ONE / STATION_K
	student.position = Vector3(SEAT_X, 0.0, 0.95)
	station.add_child(student)
	var head: Node3D = CharacterBuilder.get_pivot(student, "head")
	# Tai nghe (ẩn) gắn tai phải
	var earbud := MeshInstance3D.new()
	var em := SphereMesh.new()
	em.radius = 0.03
	em.height = 0.06
	earbud.mesh = em
	var mat_e := StandardMaterial3D.new()
	mat_e.albedo_color = Color.WHITE
	mat_e.emission_enabled = true
	mat_e.emission = Color.WHITE * 1.5
	earbud.material_override = mat_e
	earbud.position = Vector3(0.108, 0.115, 0.0)
	earbud.visible = false
	head.add_child(earbud)
	# Đồng hồ trên cẳng tay phải (sáng lên khi gian lận)
	var watch := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(0.085, 0.05, 0.085)
	watch.mesh = wm
	var mat_w := StandardMaterial3D.new()
	mat_w.albedo_color = Color("#111111")
	mat_w.emission_enabled = true
	mat_w.emission = Color.BLACK
	watch.material_override = mat_w
	watch.position = Vector3(0.0, -0.21, 0.0)
	CharacterBuilder.get_pivot(student, "elbow_r").add_child(watch)
	# Điện thoại + đèn dưới gầm bàn (ẩn)
	var phone := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.18, 0.03, 0.32)
	phone.mesh = pm
	var mat_p := StandardMaterial3D.new()
	mat_p.emission_enabled = true
	phone.material_override = mat_p
	phone.position = Vector3(SEAT_X, 0.98, 0.5)
	phone.rotation.x = 0.5
	phone.visible = false
	station.add_child(phone)
	var light := OmniLight3D.new()
	light.light_energy = 0.0
	light.omni_range = 1.7
	light.position = Vector3(SEAT_X, 0.8, 0.55)
	station.add_child(light)

	var tag := Label3D.new()
	tag.font_size = 20
	tag.outline_size = 6
	tag.position = Vector3(-0.5, 2.3, -0.3)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	station.add_child(tag)
	return {"idx": idx, "node": station, "monitor_mat": mat_screen, "student": student, "head": head, "earbud": earbud,
		"watch_mat": mat_w, "phone": phone, "phone_mat": mat_p, "light": light, "tag": tag}


## Hands the shift out: which desks are used, who sits where, who cheats and how, and every desk back to its first state.
func _deal_shift() -> void:
	var cfg: Dictionary = rules()
	var desks: int = int(cfg["desks"])
	var rows: int = int(ceil(desks / 4.0))
	var pitch: float = 2.35 if rows == 4 else 2.75
	stations.clear()
	dossier.clear()
	card_kind = Tell.NONE
	card_t = 0.0
	cctv_left = cctv_max()
	# who sits where changes with every deal: a desk's name on the prompt alone never tells a seat swap
	var names: Array[String] = NAMES.duplicate()
	for i: int in range(names.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var nm: String = names[i]
		names[i] = names[j]
		names[j] = nm
	var order: Array[int] = []
	for i: int in pool.size():
		var st: Dictionary = pool[i]
		var node: Node3D = st["node"]
		node.visible = i < desks
		if i >= desks:
			continue
		node.position = Vector3((i % 4 - 1.5) * 2.6, 0.0, (floorf(i / 4.0) - (rows - 1) * 0.5) * pitch)
		var code: String = "SE%04d" % rng.randi_range(1000, 9999)
		st.merge({"is_cheater": false, "tell": Tell.NONE, "decoy": false, "next_tell": 0.0, "tell_active": false, "tell_left": 0.0,
			"evidence": 0, "booked": false, "fidget": 0.0, "typo": false, "name": names[i], "code": code, "list_name": names[i], "list_code": code}, true)
		if not sim:
			CharacterBuilder.pose(st["student"], "type", float(i) * 0.7)
			_set_screen(st, "exam")
			_set_tell_visual(st, false)
			(st["tag"] as Label3D).text = "MÁY %02d" % (i + 1)
			(st["tag"] as Label3D).modulate = Color("#BDC3C7")
		stations.append(st)
		order.append(i)
	for i: int in range(order.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var t: int = order[i]
		order[i] = order[j]
		order[j] = t
	var tells: Array = cfg["tells"]
	var starts: Array = cfg["starts"]
	for k: int in tells.size():
		var st: Dictionary = stations[order.pop_back()]
		st["is_cheater"] = true
		st["tell"] = int(tells[k])
		var from: float = float(starts[k]) if k < starts.size() else float(TELL_INFO[int(tells[k])]["start"])
		st["next_tell"] = from + rng.randf_range(1.5, 4.0)
	if bool(cfg["swap"]):
		var a: Dictionary = stations[order.pop_back()]
		var b: Dictionary = stations[order.pop_back()]
		for pair: Array in [[a, b], [b, a]]:
			(pair[0] as Dictionary).merge({"is_cheater": true, "tell": Tell.SWAP, "name": (pair[1] as Dictionary)["list_name"], "code": (pair[1] as Dictionary)["list_code"]}, true)
	if bool(cfg["typo"]):
		var ty: Dictionary = stations[order.pop_back()]
		ty["typo"] = true
		if rng.randf() < 0.5:                   # the name or the code, never both: only a swap has both wrong
			ty["list_name"] = MISPRINTS[rng.randi_range(0, MISPRINTS.size() - 1)]
		else:
			var c: String = ty["list_code"]
			var at: int = rng.randi_range(2, 5)
			ty["list_code"] = c.substr(0, at) + str((int(c[at]) + rng.randi_range(1, 9)) % 10) + c.substr(at + 1)
	if bool(cfg["decoy"]):
		var de: Dictionary = stations[order.pop_back()]
		de["decoy"] = true
		de["tell"] = Tell.PHONE if rng.randf() < 0.5 else Tell.WATCH
		de["next_tell"] = 8.0 + rng.randf_range(1.5, 4.0)
	if not sim:
		_fill_sheet()
		_fill_strip()


## The shift again from the start, in place (StageShell's retry: no reload of the campus).
func shell_retry() -> void:
	_payoff_clear()
	time_left = STAGE_TIME
	is_stage_ended = false
	won = false
	sheet_auto = SHEET_AUTO_S
	caught = 0
	wrong_books = 0
	photos_used = 0
	reputation = 100
	score = 0
	current_idx = -1
	evidence_log.clear()
	decoy_timer = 3.0
	inspect_panel.visible = false
	prompt_panel.visible = false
	if is_cctv:
		_toggle_cctv()
	_deal_shift()
	proctor.global_position = Vector3(0.0, 0.85, 0.0)
	proctor.velocity = Vector3.ZERO
	proctor.rotation.y = PI
	cam_yaw = PI
	if story:
		_reset_story()
	if not sim:
		_update_walk_camera(1.0)
		_update_hud()
		GameFX.music_play("stage_extra_exam", 0.3)


## PHÒNG 311 THẬT: cánh trước, module 4, lầu 3 – cửa sổ hai phía (D1 ở -Z, sân trong ở +Z); trần ở layer 2
## để camera CCTV gắn trần (cull_mask = 1) nhìn xuyên xuống lớp.
func _build_room_311_world() -> void:
	var cm: Dictionary = FPTUCampusBuilder.make_materials()
	var c: Vector3 = FPTUCampusBuilder.room311_center()
	var world := Node3D.new()
	world.name = "CampusWorld"
	world.position = -c
	$ExamRoom.add_child(world)
	FPTUCampusBuilder.build_authentic_campus(world, Vector3.ZERO, 0.0, {"grass": true, "palms": GameFX.art_style == "vice"})
	FPTUCampusBuilder.build_hutech(world, FPTUCampusBuilder.hutech_origin_local(), cm)
	FPTUCampusBuilder.build_d1_road_piece(world, -13.0, -80.0, 300.0, cm, 0.0)
	FPTUCampusBuilder.build_room_interior($ExamRoom, FPTUCampusBuilder.room311_size(), cm, {
		"windows": ["-z", "+z"], "door": "-x", "door_x": 0.7, "board_side": "+x", "name": "PHÒNG 311", "ceiling_layer": 2
	})
	$DirectionalLight3D.rotation_degrees = Vector3(-45.0, 20.0, 0.0)

func _build_cctv() -> void:
	# CCTV gắn góc trần phía sau-phải phòng, nhìn chéo xuống (thấy mặt màn hình của cả 16 máy như camera phòng thi thật)
	cctv_cam = Camera3D.new()
	cctv_cam.fov = 92.0
	cctv_cam.position = Vector3(5.55, 3.1, 4.6)
	cctv_cam.current = false
	cctv_cam.cull_mask = 1                  # not the ceiling, nor its own housing and lamp (layer 2)
	add_child(cctv_cam)
	cctv_cam.look_at(Vector3(-0.8, 0.3, -1.6), Vector3.UP)
	# Hộp camera + đèn đỏ ở góc trần
	var cam_box := MeshInstance3D.new()
	var cbm := BoxMesh.new()
	cbm.size = Vector3(0.22, 0.14, 0.3)
	cam_box.mesh = cbm
	var mat_cam := StandardMaterial3D.new()
	mat_cam.albedo_color = Color("#ECEFF1")
	cam_box.material_override = mat_cam
	cam_box.layers = 2
	$ExamRoom.add_child(cam_box)
	cam_box.look_at_from_position(Vector3(5.55, 3.05, 4.6), Vector3(-0.8, 0.3, -1.6), Vector3.UP)
	var cam_led := MeshInstance3D.new()
	var clm := SphereMesh.new()
	clm.radius = 0.025
	clm.height = 0.05
	cam_led.mesh = clm
	var mat_led := StandardMaterial3D.new()
	mat_led.albedo_color = Color("#E74C3C")
	mat_led.emission_enabled = true
	mat_led.emission = Color("#E74C3C") * 2.0
	cam_led.material_override = mat_led
	cam_led.position = Vector3(5.5, 2.98, 4.52)
	cam_led.layers = 2
	$ExamRoom.add_child(cam_led)
	# Vòng đánh dấu máy đang rê chuột trong CCTV
	cctv_marker = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.95
	tm.outer_radius = 1.15
	cctv_marker.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#F1C40F")
	mat.emission_enabled = true
	mat.emission = Color("#F1C40F")
	cctv_marker.material_override = mat
	cctv_marker.visible = false
	add_child(cctv_marker)

## A panel in a HudSlots place (it grows with its text).
func _slot_panel(slot: int, order: int, border: Color, min_w: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(min_w, 0.0)
	p.add_theme_stylebox_override("panel", GameFX.make_panel_style(border))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(p)
	hud.move_child(p, 0)                    # under the inspect window
	HudSlots.claim(p, slot, order, {"fit": true})
	return p


func _fit_top_bar() -> void:
	top_bar.custom_minimum_size = Vector2(get_viewport().get_visible_rect().size.x - HudSlots.SIDE * 2.0, 60.0)


func _build_hud_extras() -> void:
	_fit_top_bar()
	get_viewport().size_changed.connect(_fit_top_bar)
	HudSlots.claim(top_bar, HudSlots.TOP_CENTER, 0, {"fit": true})
	# the dossier strip and its card
	strip = _slot_panel(HudSlots.TOP_CENTER, 1, GameFX.FPT_YELLOW, 0.0)
	strip.name = "DossierStrip"
	strip_row = HBoxContainer.new()
	strip_row.add_theme_constant_override("separation", 16)
	strip.add_child(strip_row)
	card_panel = _slot_panel(HudSlots.TOP_CENTER, 2, Color("#E74C3C"), 560.0)
	card_panel.name = "DossierCard"
	var cv := VBoxContainer.new()
	card_panel.add_child(cv)
	card_title_label = GameFX.make_label("", 28, GameFX.FPT_YELLOW)
	cv.add_child(card_title_label)
	card_line_label = GameFX.make_label("", 17, Color.WHITE)
	cv.add_child(card_line_label)
	card_panel.visible = false
	# the CCTV battery, always on screen; the REC line only in the CCTV view
	meter_panel = _slot_panel(HudSlots.TOP_LEFT, 0, Color("#E74C3C"), 270.0)
	meter_panel.name = "CctvMeter"
	var mv := VBoxContainer.new()
	meter_panel.add_child(mv)
	meter_label = GameFX.make_label("", 14, Color("#FF7675"), HORIZONTAL_ALIGNMENT_LEFT)
	mv.add_child(meter_label)
	cctv_bar = GameFX.make_bar(100.0, Color("#FF7675"), 8)
	cctv_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mv.add_child(cctv_bar)
	cctv_panel = _slot_panel(HudSlots.TOP_LEFT, 1, Color("#E74C3C"), 270.0)
	cctv_label = GameFX.make_label(_cctv_text(0), 13, Color("#FF7675"), HORIZONTAL_ALIGNMENT_LEFT)
	cctv_panel.add_child(cctv_label)
	cctv_panel.visible = false
	sheet = _slot_panel(HudSlots.TOP_LEFT, 2, Color("#8FF6FF"), 270.0)
	sheet.name = "RuleSheet"
	sheet_box = VBoxContainer.new()
	sheet_box.add_theme_constant_override("separation", 3)
	sheet.add_child(sheet_box)

	evidence_panel = _slot_panel(HudSlots.TOP_RIGHT, 0, GameFX.FPT_YELLOW, 280.0)
	var vb := VBoxContainer.new()
	evidence_panel.add_child(vb)
	vb.add_child(GameFX.make_label("SỔ BẰNG CHỨNG (0/%d ảnh)" % max_photos(), 15, GameFX.FPT_YELLOW))
	evidence_label = GameFX.make_label(_no_evidence_text(), 13, Color("#DFE6E9"), HORIZONTAL_ALIGNMENT_LEFT)
	vb.add_child(evidence_label)

	var hint_panel: PanelContainer = _slot_panel(HudSlots.BOTTOM_CENTER, 0, Color("#BDC3C7"), BOTTOM_W)
	hint_label = GameFX.make_label("[WASD] đi tuần · [C] CCTV · %s chụp bằng chứng · [E] soi máy & lập biên bản · [Tab] phiếu coi thi" % T_PHOTO, 13, Color("#BDC3C7"))
	hint_panel.add_child(hint_label)
	prompt_panel.custom_minimum_size = Vector2(BOTTOM_W, 52.0)
	prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # a long text grows upwards, never sideways
	HudSlots.claim(prompt_panel, HudSlots.BOTTOM_CENTER, 1, {"fit": true})

	swap_btn = Button.new()
	swap_btn.text = "LẬP BIÊN BẢN ĐỔI CHỖ: TÊN VÀ MÃ ĐỀU LỆCH [Q]"
	swap_btn.custom_minimum_size = Vector2(0, 38)
	swap_btn.focus_mode = Control.FOCUS_NONE
	swap_btn.pressed.connect(_on_swap_book)
	force_btn = Button.new()
	force_btn.text = "ÉP LẬP BIÊN BẢN KHÔNG BẰNG CHỨNG (rủi ro bắt oan) [Shift+Space]"
	force_btn.custom_minimum_size = Vector2(0, 38)
	force_btn.focus_mode = Control.FOCUS_NONE
	force_btn.pressed.connect(_on_force_book)
	for b: Button in [swap_btn, force_btn]:
		inspect_vbox.add_child(b)
		inspect_vbox.move_child(b, inspect_vbox.get_child_count() - 2)
	# the stamp of a booking
	stamp_label = Label.new()
	stamp_label.name = "BookingStamp"
	stamp_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	stamp_label.offset_left = -360.0
	stamp_label.offset_right = 360.0
	stamp_label.offset_top = 90.0
	stamp_label.offset_bottom = 250.0
	stamp_label.pivot_offset = Vector2(360.0, 80.0)
	stamp_label.rotation = deg_to_rad(-9.0)
	stamp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stamp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stamp_label.add_theme_font_size_override("font_size", 96)
	stamp_label.add_theme_color_override("font_outline_color", Color.WHITE)
	stamp_label.add_theme_constant_override("outline_size", 14)
	stamp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp_label.visible = false
	hud.add_child(stamp_label)


## The rule sheet [Tab]: the shift's numbers, its rules (the new one lit), and from shift 4 the seat list. With the list
## there is room for the rules that belong to it only: the tells of shifts 1 to 3 are known by then.
func _fill_sheet() -> void:
	for c: Node in sheet_box.get_children():
		c.queue_free()
	seat_labels.clear()
	var n: int = shift()
	var grey := Color("#BDC3C7")
	sheet_box.add_child(GameFX.make_label("PHIẾU COI THI" + (" · CA %d" % n if classed() else "") + "  [Tab]", 16, Color("#8FF6FF")))
	sheet_box.add_child(GameFX.make_label("Bắt %d em · %d ảnh · CCTV %d giây" % [need_caught(), max_photos(), int(cctv_max())], 13, GameFX.FPT_YELLOW, HORIZONTAL_ALIGNMENT_LEFT))
	for i: int in range(1, SHIFTS.size()):
		if (n == 0 and i <= 3) or (i <= n and (n < 4 or i >= 4)):
			sheet_box.add_child(GameFX.make_label(("MỚI: " if i == n and n > 1 else "- ") + String(SHIFTS[i]["rule"]), 13, Color.WHITE if i == n or n == 0 else grey, HORIZONTAL_ALIGNMENT_LEFT))
	sheet_box.add_child(GameFX.make_label("Bắt oan: -%d uy tín, cả phòng quay lại nhìn." % REP_WRONG, 13, Color("#FF7675"), HORIZONTAL_ALIGNMENT_LEFT))
	if bool(rules()["swap"]):
		sheet_box.add_child(GameFX.make_label("DANH SÁCH CHỖ NGỒI", 13, GameFX.FPT_YELLOW))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 0)
		sheet_box.add_child(grid)
		for i: int in stations.size():
			var l: Label = GameFX.make_label("%02d %s %s" % [i + 1, stations[i]["list_name"], stations[i]["list_code"]], 12, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
			l.autowrap_mode = TextServer.AUTOWRAP_OFF
			l.custom_minimum_size.x = 114.0
			grid.add_child(l)
			seat_labels.append(l)
	sheet.visible = true


## The strip: one chip per kind this shift can hold, "???" until its first catch.
func _fill_strip() -> void:
	for c: Node in strip_row.get_children():
		c.queue_free()
	var kinds: Array[int] = []
	for t: int in rules()["tells"]:
		if not kinds.has(t):
			kinds.append(t)
	kinds.sort()
	if bool(rules()["swap"]):
		kinds.append(Tell.SWAP)
	var texts: Array = [["THỦ ĐOẠN:", GameFX.FPT_YELLOW]]
	for k: int in kinds:
		texts.append([String(TELL_INFO[k]["short"]), Color.WHITE] if dossier.has(k) else ["???", Color(1.0, 1.0, 1.0, 0.55)])
	for t: Array in texts:
		var l: Label = GameFX.make_label(String(t[0]), 14, t[1])
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		strip_row.add_child(l)


## The first catch of a kind: its card (after the payoff) and its place in the strip.
func _note_catch(kind: int) -> void:
	if dossier.has(kind):
		return
	dossier.append(kind)
	card_kind = kind
	if not sim:
		_fill_strip()


func _show_card() -> void:
	if card_kind == Tell.NONE or is_stage_ended:
		return
	card_title_label.text = "THỦ ĐOẠN: %s" % TELL_INFO[card_kind]["short"]
	card_line_label.text = String(TELL_INFO[card_kind]["line"])
	card_kind = Tell.NONE
	card_t = CARD_S
	card_panel.visible = true
	StingerAudio.one_shot(self, "card_flip", -4.0)


func _toggle_sheet() -> void:
	sheet_auto = 0.0
	sheet.visible = not sheet.visible
	StingerAudio.one_shot(self, "card_flip", -8.0)


## The CCTV panel's two lines at exam second `secs`.
func _cctv_text(secs: int) -> String:
	return "REC · CCTV PHÒNG 311 · CAM 01\n08:%02d:%02d  ·  rê chuột vào máy, %s hoặc chuột trái chụp · [E] soi" % [secs / 60, secs % 60, T_PHOTO]


func _no_evidence_text() -> String:
	return "(chưa có) – bấm %s khi thấy hành vi đáng ngờ" % T_PHOTO


func _update_hud() -> void:
	if sim:
		return
	count_label.text = "THÁNH TOOL: %d / %d · ẢNH %d/%d · UY TÍN %d · ĐIỂM %d" % [caught, need_caught(), photos_used, max_photos(), reputation, score]
	var kid: Node = evidence_panel.get_child(0).get_child(0)
	if kid is Label:
		(kid as Label).text = "SỔ BẰNG CHỨNG (%d/%d ảnh)" % [photos_used, max_photos()]
	evidence_label.text = "\n".join(evidence_log) if not evidence_log.is_empty() else _no_evidence_text()

# ===========================================================================
# INPUT
# ===========================================================================
func _input(event: InputEvent) -> void:
	if is_stage_ended or story_finishing or glint_state == "push" or not payoff.is_empty():
		return
	if event is InputEventMouseButton:
		# Wave 7: in the CCTV view (the mouse is the pointer there) a left click on the hovered desk takes the photo. On foot
		# a click does nothing: a click that only brings the window back must not cost a photo.
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and is_cctv and cctv_hover_idx != -1 and not inspect_panel.visible:
			_take_photo(cctv_hover_idx)
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		var key: int = event.physical_keycode
		if key == KEY_TAB:
			if Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_SHIFT):
				return                          # Ctrl+Tab / Shift+Tab: StageManager's stage list
			_toggle_sheet()
			get_viewport().set_input_as_handled()
			return
		if inspect_panel.visible:
			if key == KEY_Q and swap_btn.visible:
				_on_swap_book()
			elif key == KEY_SPACE and event.shift_pressed:
				_on_force_book()
			elif key in [KEY_SPACE, KEY_ENTER] and not confiscate_btn.disabled:
				_on_confiscate_pressed()
			elif key in [KEY_ESCAPE, KEY_N, KEY_E]:
				_on_close_inspect()
			return
		match key:
			KEY_C:
				_toggle_cctv()
			PHOTO_KEY:                           # Wave 7: [F]; [S] only walks now
				if not is_cctv or cctv_hover_idx != -1:
					_take_photo(_target_station_idx())
			KEY_E:
				var t: int = _target_station_idx()
				if t != -1:
					_inspect_station(t)
				else:
					GameFX.popup("Lại gần máy (hoặc rê chuột vào máy trong CCTV) rồi bấm [E]", Color("#BDC3C7"), 20, 0.8)

func _target_station_idx() -> int:
	if is_cctv:
		return cctv_hover_idx
	return current_idx

# ===========================================================================
# VÒNG LẶP
# ===========================================================================
func _process(delta: float) -> void:
	if is_stage_ended or story_finishing:
		return
	if glint_state == "push":
		_tick_glint(delta)   # the exam waits while the camera pushes in on the bag
		return
	if not payoff.is_empty():
		_tick_payoff(delta / maxf(Engine.time_scale, 0.01))   # the exam waits while the booking plays
		return
	var elapsed: float = STAGE_TIME - time_left + delta
	if story and glint_state == "" and elapsed >= GLINT_AT and bag != null and not inspect_panel.visible:
		time_left -= delta
		_start_glint()
		return
	tick(delta)
	if is_stage_ended:
		return
	_tick_hud(delta)
	var secs: int = int(elapsed)
	timer_label.text = "08:%02d:%02d · còn %ds" % [secs / 60, secs % 60, int(ceil(maxf(0.0, time_left)))]
	if cctv_panel.visible:
		cctv_label.text = _cctv_text(secs)
	if not inspect_panel.visible:
		if is_cctv:
			_update_cctv_hover()
		else:
			_handle_movement(delta)
			_update_proximity()


## One step of the exam itself: the clock, the tells, the battery. _process calls it; the sims step it by hand.
func tick(delta: float) -> void:
	time_left -= delta
	_update_tells(delta, STAGE_TIME - time_left)
	_update_decoys(delta)
	if is_cctv:                              # also behind an open inspect window: the room can be watched around it
		cctv_left = maxf(0.0, cctv_left - delta)
		if cctv_left <= 0.0:
			_toggle_cctv()
			_say("CCTV HẾT PIN! Đi bộ thôi thầy.", GameFX.FPT_RED, 24, 1.6)
	if time_left <= 0.0:
		_fail_stage("HẾT GIỜ THI! Bạn mới bắt %d/%d thánh tool. Phòng Khảo thí: 'Lần sau tinh mắt hơn nha!'" % [caught, need_caught()])

## The dossier card, the sheet's first seconds, the battery.
func _tick_hud(delta: float) -> void:
	if card_t > 0.0:
		card_t -= delta
		if card_t <= 0.0:
			card_panel.visible = false
	if sheet_auto > 0.0:
		sheet_auto -= delta
		if sheet_auto <= 0.0:
			sheet.visible = false
	cctv_bar.value = 100.0 * cctv_left / cctv_max()
	var secs: int = int(ceil(cctv_left))
	if secs != _meter_secs:
		_meter_secs = secs
		meter_label.text = ("[C] CCTV · pin còn %d giây" % secs) if secs > 0 else "CCTV hết pin"


## A popup / a sound, silent in a sim.
func _say(text: String, color: Color, font_size: int, secs: float) -> void:
	if not sim:
		GameFX.popup(text, color, font_size, secs)


func _sfx(cue: String, db: float = 0.0, pitch: float = 1.0) -> void:
	if not sim:
		GameFX.play_sfx(cue, db, pitch)


## Camera đi tuần góc nhìn thứ ba: XOAY THEO HƯỚNG NHÂN VẬT (lười theo sau lưng, lệch vai phải), kẹp trong phòng
## 12 × 10 m. Không đuổi theo khi nhân vật quay ngược lại phía camera (>110°) để tránh quay vòng vô tận khi giữ [S].
## Bị dồn sát tường thì camera hạ thấp, lệch vai hơn và thân giám thị mờ dần để không thành "cục đen" giữa màn hình.
func _update_walk_camera(delta: float) -> void:
	var p: Vector3 = proctor.global_position
	var facing: float = proctor.rotation.y
	if absf(angle_difference(cam_yaw, facing)) < deg_to_rad(110.0):
		cam_yaw = lerp_angle(cam_yaw, facing, minf(1.0, delta * 3.5))
	var f := Vector3(sin(cam_yaw), 0.0, cos(cam_yaw))   # hướng nhìn của nhân vật (local +Z)
	var r := Vector3(-cos(cam_yaw), 0.0, sin(cam_yaw))  # bên phải của nhân vật
	var desired: Vector3 = p - f * 2.8 + r * 1.3 + Vector3(0.0, 2.55, 0.0)
	desired.x = clampf(desired.x, -5.5, 5.5)
	desired.z = clampf(desired.z, -4.6, 4.6)
	var planar: float = Vector2(desired.x - p.x, desired.z - p.z).length()
	var tight: float = clampf((2.8 - planar) / 1.4, 0.0, 1.0) # 1 = camera bị tường ép sát nhân vật
	desired.y = lerpf(2.55, 2.25, tight)
	walk_cam.global_position = walk_cam.global_position.lerp(desired, minf(1.0, delta * 8.0))
	var look: Vector3 = (p + f * 4.5 + r * 0.4 + Vector3(0.0, 1.1, 0.0)).lerp(p + f * 3.0 + Vector3(0.0, 0.8, 0.0), tight)
	if walk_cam.global_position.distance_squared_to(look) > 0.01:
		walk_cam.look_at(look, Vector3.UP)
	var d: float = walk_cam.global_position.distance_to(p + Vector3(0.0, 0.95, 0.0))
	var alpha: float = clampf((d - 1.4) / 1.1, 0.18, 1.0)
	if proctor_model:
		CharacterBuilder.set_opacity(proctor_model, alpha)

func _handle_movement(delta: float) -> void:
	var input_dir := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		input_dir.z -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		input_dir.z += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		input_dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		input_dir.x += 1.0
	input_dir = input_dir.normalized()
	# Phím tính theo hướng camera: [W] = tiến theo hướng đang nhìn, [A]/[D] = rẽ trái/phải (nhân vật quay, camera theo sau)
	var cam_f: Vector3 = -walk_cam.global_basis.z
	cam_f.y = 0.0
	cam_f = cam_f.normalized() if cam_f.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)
	var cam_r: Vector3 = walk_cam.global_basis.x
	cam_r.y = 0.0
	cam_r = cam_r.normalized() if cam_r.length_squared() > 0.0001 else Vector3(1.0, 0.0, 0.0)
	var move: Vector3 = cam_f * (-input_dir.z) + cam_r * input_dir.x
	if move.length_squared() > 0.0001:
		move = move.normalized()
		var target_angle: float = atan2(move.x, move.z)
		proctor.rotation.y = lerp_angle(proctor.rotation.y, target_angle, delta * 10.0)
		proctor.velocity.x = move.x * 4.2
		proctor.velocity.z = move.z * 4.2
		if proctor_model:
			CharacterBuilder.set_speed(proctor_model, 4.2)
	else:
		proctor.velocity.x = move_toward(proctor.velocity.x, 0.0, delta * 20.0)
		if proctor_model:
			CharacterBuilder.set_speed(proctor_model, 0.0)
		proctor.velocity.z = move_toward(proctor.velocity.z, 0.0, delta * 20.0)
	proctor.velocity.y = 0.0
	proctor.move_and_slide()
	proctor.global_position.x = clampf(proctor.global_position.x, -5.4, 5.4)
	proctor.global_position.z = clampf(proctor.global_position.z, -4.3, 3.2)
	proctor.global_position.y = 0.85
	_update_walk_camera(delta)

func _update_proximity() -> void:
	var best: int = -1
	var best_d: float = INSPECT_RANGE
	for st: Dictionary in stations:
		var d: float = proctor.global_position.distance_to((st["node"] as Node3D).global_position + Vector3(0, 0.85, 0.6))
		if d < best_d:
			best_d = d
			best = int(st["idx"])
	if best != current_idx:
		current_idx = best
		if best == -1:
			prompt_panel.visible = false
		else:
			prompt_panel.visible = true
			prompt_label.text = _desk_prompt(best, false)
		_mark_seat(best)

func _update_cctv_hover() -> void:
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var best: int = -1
	var best_d: float = 70.0
	for st: Dictionary in stations:
		var p3: Vector3 = (st["node"] as Node3D).global_position
		if cctv_cam.is_position_behind(p3):
			continue
		var p2: Vector2 = cctv_cam.unproject_position(p3)
		var d: float = p2.distance_to(mouse)
		if d < best_d:
			best_d = d
			best = int(st["idx"])
	if best != cctv_hover_idx:
		_mark_seat(best)
	cctv_hover_idx = best
	cctv_marker.visible = best != -1
	if best != -1:
		cctv_marker.global_position = (stations[best]["node"] as Node3D).global_position + Vector3(0, 0.2, 0.3)
		prompt_panel.visible = true
		prompt_label.text = _desk_prompt(best, true)
	else:
		prompt_panel.visible = false

## The prompt of desk `idx`: one line of BOTTOM_W, so the swap shifts (a longer tag) say it shorter.
func _desk_prompt(idx: int, cctv: bool) -> String:
	var st: Dictionary = stations[idx]
	var who: String = "MÁY %02d (%s)" % [idx + 1, _tag_text(st)]
	if st["booked"]:
		return who + " · ĐÃ LẬP BIÊN BẢN"
	if cctv:
		return "CCTV → %s: %s / CHUỘT TRÁI CHỤP · [E] SOI" % [who, T_PHOTO]
	return "%s – %s %s · [E] SOI & LẬP BIÊN BẢN" % [who, T_PHOTO, "CHỤP" if bool(rules()["swap"]) else "CHỤP BẰNG CHỨNG"]


## What the name tag on the desk says (the code only where the seat list matters).
func _tag_text(st: Dictionary) -> String:
	return ("thẻ: %s · %s" % [st["name"], st["code"]]) if bool(rules()["swap"]) else String(st["name"])


## Dễ: the seat list lights the row of the desk in front of you.
func _mark_seat(idx: int) -> void:
	if not Difficulty.easy:
		return
	for i: int in seat_labels.size():
		if is_instance_valid(seat_labels[i]):
			seat_labels[i].add_theme_color_override("font_color", GameFX.FPT_YELLOW if i == idx else Color.WHITE)


func _toggle_cctv() -> void:
	if not is_cctv and cctv_left <= 0.0:
		_say("CCTV hết pin", GameFX.FPT_RED, 22, 0.9)
		_sfx("error", -6.0)
		return
	is_cctv = not is_cctv
	if sim:
		return
	cctv_cam.current = is_cctv
	walk_cam.current = not is_cctv
	cctv_panel.visible = is_cctv
	cctv_marker.visible = false
	prompt_panel.visible = false
	current_idx = -1
	cctv_hover_idx = -1
	GameFX.play_sfx("beep", -8.0, 0.8 if is_cctv else 1.2)
	if is_cctv:
		GameFX.set_vignette(0.45, Color(0.05, 0.05, 0.08), 0.0)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		GameFX.clear_vignette()

# ===========================================================================
# HÀNH VI GIAN LẬN & NHIỄU
# ===========================================================================
func _update_tells(delta: float, elapsed: float) -> void:
	for st: Dictionary in stations:
		var kind: int = int(st["tell"])
		if kind == Tell.NONE or kind == Tell.SWAP or st["booked"]:
			continue
		if st["tell_active"]:
			st["tell_left"] = float(st["tell_left"]) - delta
			if float(st["tell_left"]) <= 0.0:
				st["tell_active"] = false
				var gap: Array = TELL_INFO[kind]["gap"]
				st["next_tell"] = elapsed + rng.randf_range(float(gap[0]), float(gap[1])) * float(rules()["gap"]) * float(Difficulty.pick(1.0, GAP_EASY))
				if not sim:
					_set_tell_visual(st, false)
		elif elapsed >= float(st["next_tell"]):
			st["tell_active"] = true
			st["tell_left"] = float(TELL_INFO[kind]["dur"]) * tell_scale()   # Dễ: the tell stays 30 % longer
			if not sim:
				_set_tell_visual(st, true)


## The screen: "exam" (the EOS page), "alt" (the hidden document, green), "off" (booked).
func _set_screen(st: Dictionary, mode: String) -> void:
	var m: StandardMaterial3D = st["monitor_mat"]
	m.emission_enabled = true
	var exam: bool = mode == "exam"
	m.albedo_texture = tex_eos if exam else null
	m.emission_texture = tex_eos if exam else null
	match mode:
		"exam":
			m.albedo_color = Color.WHITE if tex_eos else Color("#3498DB")
			# the emission colour ADDS to its texture: white here washed the page out for the rest of the exam, so every
			# Alt+Tab cheat was marked after the first tell
			m.emission = Color.BLACK if tex_eos else Color("#3498DB")
			m.emission_energy_multiplier = 0.75
		"alt":
			m.albedo_color = GREEN_SCREEN
			m.emission = Color("#2ECC71")
			m.emission_energy_multiplier = 1.4
		_:
			m.albedo_color = Color("#2A1018")
			m.emission = Color("#7A1626")
			m.emission_energy_multiplier = 0.5


## Turns the student's joints to `pose` over `secs` (bones on the rigged bodies: get_pivot() does not turn a bone).
func _pose_to(st: Dictionary, pose: Dictionary, secs: float) -> void:
	if sim:
		return
	var student: Node3D = st["student"]
	var sk: Skeleton3D = student.get_meta("skeleton", null) as Skeleton3D
	var old: Tween = st.get("tween", null)
	if old != null and old.is_valid():
		old.kill()
	if sk == null:
		for j: String in pose:
			var pv: Node3D = CharacterBuilder.get_pivot(student, j)
			if pv:
				pv.rotation = pose[j]
		return
	var tw := create_tween()
	st["tween"] = tw
	tw.tween_method(func(w: float) -> void: CharacterBuilder._apply_bone_pose(sk, pose, w), 0.15, 1.0, secs)


func _set_tell_visual(st: Dictionary, on: bool) -> void:
	var kind: int = int(st["tell"])
	var fake: bool = bool(st["decoy"])
	if kind == Tell.ALT_TAB:
		_set_screen(st, "alt" if on else "exam")
		return
	var glow: Color = SNACK_GLOW if fake else BLUE_GLOW
	var pm: StandardMaterial3D = st["phone_mat"]
	pm.albedo_color = glow
	pm.emission = glow * 1.5
	(st["phone"] as MeshInstance3D).visible = on and kind == Tell.PHONE
	(st["light"] as OmniLight3D).light_color = glow
	(st["light"] as OmniLight3D).light_energy = 2.2 if on and kind == Tell.PHONE else 0.0
	(st["earbud"] as MeshInstance3D).visible = on and kind == Tell.EARBUD
	(st["watch_mat"] as StandardMaterial3D).emission = BLUE_GLOW * (2.5 if on and kind == Tell.WATCH and not fake else 0.0)
	if not on:
		_pose_to(st, POSE_REST, 0.25)
	else:
		match kind:
			Tell.PHONE:
				_pose_to(st, POSE_PHONE, 0.2)
			Tell.EARBUD:
				_pose_to(st, POSE_EARBUD, 0.2)
			Tell.WATCH:
				_pose_to(st, POSE_WATCH, 0.2)


## Honest students move too: stretch, scratch, stare at the ceiling (never a tell). `fidget` = seconds left of it.
func _update_decoys(delta: float) -> void:
	for st: Dictionary in stations:
		if float(st["fidget"]) > 0.0:
			st["fidget"] = float(st["fidget"]) - delta
			if float(st["fidget"]) <= 0.0 and not st["booked"] and not st["tell_active"]:
				_pose_to(st, POSE_REST, 0.35)
	decoy_timer -= delta
	if decoy_timer > 0.0:
		return
	decoy_timer = rng.randf_range(2.5, 4.5)
	var honest: Array[Dictionary] = []
	for st: Dictionary in stations:
		if (not st["is_cheater"] or int(st["tell"]) == Tell.SWAP) and not st["booked"] and not st["tell_active"]:
			honest.append(st)
	if honest.is_empty():
		return
	var pick: Dictionary = honest[rng.randi_range(0, honest.size() - 1)]
	pick["fidget"] = 1.0
	_pose_to(pick, FIDGETS[rng.randi_range(0, FIDGETS.size() - 1)], 0.35)


# ===========================================================================
# CHỤP BẰNG CHỨNG & LẬP BIÊN BẢN
# ===========================================================================
func _take_photo(idx: int) -> void:
	if idx == -1:
		_say("Chụp gì vậy? Lại gần một máy đã!", Color("#BDC3C7"), 20, 0.8)
		return
	if photos_used >= max_photos():
		_say("HẾT %d ẢNH! Dùng bằng chứng đã có thôi." % max_photos(), GameFX.FPT_RED, 22, 1.0)
		_sfx("error", -6.0)
		return
	photos_used += 1
	_sfx("shutter", 0.0)
	if not sim:
		GameFX.flash(Color.WHITE, 0.5, 0.18)
	var st: Dictionary = stations[idx]
	if st["tell_active"]:                       # the decoy's act is on the photo too; what it shows is in _inspect_station
		st["evidence"] = int(st["evidence"]) + 1
		var what: String = "nhìn gian lắm, vào [E] đọc kỹ ảnh" if st["decoy"] else String(TELL_INFO[int(st["tell"])]["name"])
		evidence_log.append("#%d Máy %02d (%s): %s" % [photos_used, idx + 1, st["name"], what])
		_say("ẢNH #%d: Máy %02d – %s!" % [photos_used, idx + 1, what], GameFX.FPT_GREEN, 26, 1.4)
		(st["tag"] as Label3D).modulate = Color("#E74C3C")
		(st["tag"] as Label3D).text = "MÁY %02d · %d ẢNH" % [idx + 1, int(st["evidence"])]
	else:
		evidence_log.append("#%d Máy %02d: ...không có gì (tốn 1 ảnh)" % [photos_used, idx + 1])
		_say("Máy %02d: đang làm bài bình thường. Tốn 1 ảnh!" % (idx + 1), Color("#BDC3C7"), 22, 1.0)
	_update_hud()


func _inspect_station(idx: int) -> void:
	current_idx = idx if not is_cctv else current_idx
	var st: Dictionary = stations[idx]
	inspect_panel.visible = true
	inspect_panel.set_meta("idx", idx)
	inspect_title.text = "SOI MÁY %02d – THÍ SINH %s" % [idx + 1, st["name"]]
	swap_btn.visible = bool(rules()["swap"]) and not st["booked"]
	force_btn.visible = not st["booked"]
	if st["booked"]:
		inspect_text.text = "Máy này đã lập biên bản rồi."
		inspect_text.modulate = Color("#BDC3C7")
		confiscate_btn.disabled = true
		return
	var card: String = ("THẺ DỰ THI: %s · %s   (so với danh sách trên phiếu [Tab])\n" % [st["name"], st["code"]]) if swap_btn.visible else ""
	var ev: int = int(st["evidence"])
	confiscate_btn.disabled = ev == 0
	confiscate_btn.text = "LẬP BIÊN BẢN ĐÌNH CHỈ THI [SPACE]" if ev > 0 else "LẬP BIÊN BẢN (cần ≥1 bằng chứng)"
	if ev > 0 and st["decoy"]:
		inspect_text.text = card + "Có %d ảnh. Trên ảnh: %s.\nĐối chiếu phiếu coi thi: không thấy điều nào cấm. Ký hay không, thầy quyết." % [ev, DECOY_INFO[int(st["tell"])]]
		inspect_text.modulate = Color("#F1C40F")
	elif ev > 0:
		var info: Dictionary = TELL_INFO[int(st["tell"])]
		inspect_text.text = card + "Có %d ảnh. Trên ảnh: %s.\nĐối chiếu: %s → VI PHẠM." % [ev, info["name"], info["rule"]]
		inspect_text.modulate = Color("#E74C3C")
	else:
		inspect_text.text = card + "Chưa có bằng chứng ảnh nào của máy này.\nMàn hình hiện EOS bình thường, ngăn bàn trống (lúc này).\nLập biên bản không bằng chứng = rủi ro bắt oan (-%d uy tín)." % REP_WRONG
		inspect_text.modulate = Color("#F1C40F")


func _on_confiscate_pressed() -> void:
	if not inspect_panel.visible or confiscate_btn.disabled:
		return
	var idx: int = int(inspect_panel.get_meta("idx", -1))
	if idx == -1:
		return
	_book(idx, false)


func _on_force_book() -> void:
	if not inspect_panel.visible:
		return
	var idx: int = int(inspect_panel.get_meta("idx", -1))
	if idx == -1 or stations[idx]["booked"]:
		return
	_book(idx, true)


func _on_swap_book() -> void:
	if not inspect_panel.visible or not swap_btn.visible:
		return
	var idx: int = int(inspect_panel.get_meta("idx", -1))
	if idx == -1 or stations[idx]["booked"]:
		return
	_book(idx, false, true)


## Books desk `idx`: forced = without a photo, as_swap = for sitting in someone else's seat ([Q], no photo needed).
func _book(idx: int, forced: bool, as_swap: bool = false) -> void:
	var st: Dictionary = stations[idx]
	if is_stage_ended or st["booked"]:
		return
	st["booked"] = true
	st["tell_active"] = false
	inspect_panel.visible = false
	var right: bool = bool(st["is_cheater"])
	if right:
		caught += 1
		var gain: int = 100 + (50 if int(st["evidence"]) >= 2 else 0)
		if (forced and int(st["evidence"]) == 0) or (as_swap and int(st["tell"]) != Tell.SWAP):
			reputation -= REP_FORCED
			gain = 40
			_say("ĐÌNH CHỈ MÁY %02d – đúng là có tội, nhưng biên bản sai căn cứ: SV khiếu nại (-%d uy tín)" % [idx + 1, REP_FORCED], GameFX.FPT_YELLOW, 24, 1.8)
		else:
			_say("ĐÌNH CHỈ MÁY %02d! %s: 'Dạ em... em xin lỗi thầy cô' (+%d)" % [idx + 1, st["name"], gain], GameFX.FPT_GREEN, 26, 1.6)
		score += gain
		_sfx("success", -4.0)
		(st["tag"] as Label3D).text = "MÁY %02d · ĐÌNH CHỈ" % (idx + 1)
		(st["tag"] as Label3D).modulate = Color("#E74C3C")
		_note_catch(int(st["tell"]))
	else:
		wrong_books += 1
		var loss: int = REP_DECOY if st["decoy"] else REP_WRONG
		reputation -= loss
		score = maxi(0, score - 50)
		_sfx("miss")
		if st["decoy"]:
			_say("BẮT OAN! %s giơ bịch bánh tráng: 'EM CÓ LÀM GÌ ĐÂU!' (-%d uy tín)" % [st["name"], loss], GameFX.FPT_RED, 26, 2.2)
		else:
			_say("BẮT OAN! %s khóc: 'EM OAN MÀ THẦY ƠI!' (-%d uy tín)" % [st["name"], loss], GameFX.FPT_RED, 26, 2.2)
		(st["tag"] as Label3D).text = "MÁY %02d · OAN" % (idx + 1)
		(st["tag"] as Label3D).modulate = Color("#F1C40F")
	_update_hud()
	if right and not sim:
		_set_tell_visual(st, false)
		_set_screen(st, "off")
	var then := Callable()
	if reputation <= 0:
		then = _fail_stage.bind("UY TÍN VỀ 0! Phòng Khảo thí: 'Thầy/cô bắt oan quá nhiều, đình chỉ coi thi.' (bắt đúng %d, bắt oan %d)" % [caught, wrong_books])
	elif caught >= need_caught():
		if story and story_rec:
			_payoff_clear()
			_pose_to(st, POSE_SLUMP, 0.2)
			StingerAudio.one_shot(self, "stamp", 0.0)
			_story_finish(st)
			return
		then = _complete_stage
	_payoff_begin(st, right, then)


# ===========================================================================
# THE BOOKING PAYOFF
# ===========================================================================
## Right: the director's push-in on the student (slow motion), the head on the desk, the stamp. Wrong: every head in the room
## turns to you. The keys and the exam clock wait; `then` (the win, the fail) runs at its end. At once in a sim.
func _payoff_begin(st: Dictionary, right: bool, then: Callable) -> void:
	if sim:
		if then.is_valid():
			then.call()
		return
	_payoff_clear()
	payoffs += 1
	payoff = {"st": st, "right": right, "t": 0.0, "then": then, "dropped": false, "stamped": false}
	prompt_panel.visible = false
	cctv_marker.visible = false
	stamp_label.text = "ĐÌNH CHỈ" if right else "BẮT OAN"
	stamp_label.add_theme_color_override("font_color", Color("#E8323C") if right else Color("#F1A40F"))
	if right:
		var cd: CameraDirector = CameraDirector.live()
		if cd != null and cd.preview_cut(st["student"], PAYOFF_CUT_S, {"dist": 1.9, "up": 0.75}):
			payoff_cuts += 1
	else:
		_room_looks(st)


func _tick_payoff(rdt: float) -> void:
	var t: float = float(payoff["t"]) + rdt
	payoff["t"] = t
	var st: Dictionary = payoff["st"]
	var right: bool = payoff["right"]
	if right and not payoff["dropped"] and t >= DROP_AT:
		payoff["dropped"] = true
		_pose_to(st, POSE_SLUMP, 0.14 * Engine.time_scale)   # the tween runs in the slow motion's time
	if not payoff["stamped"] and t >= STAMP_AT:
		payoff["stamped"] = true
		stamp_label.visible = true
		StingerAudio.one_shot(self, "stamp", 2.0)
		StageShell.impact(st["student"], "heavy" if right else "light", {"fx_k": 0.35})   # little dust: the head must be seen
	if stamp_label.visible:
		var u: float = clampf((t - STAMP_AT) / 0.12, 0.0, 1.0)
		stamp_label.scale = Vector2.ONE * lerpf(2.0, 1.0, u * u * (3.0 - 2.0 * u))
	if t >= (PAYOFF_S if right else WRONG_S):
		var then: Callable = payoff["then"]
		_payoff_clear()
		if then.is_valid():
			then.call()
		else:
			_show_card()


func _payoff_clear() -> void:
	payoff = {}
	current_idx = -1                        # the prompt was hidden: _update_proximity shows it again
	if stamp_label:
		stamp_label.visible = false


## A wrongful booking: everybody who still sits the exam turns to the proctor.
func _room_looks(booked: Dictionary) -> void:
	for st: Dictionary in stations:
		if st["booked"] and not is_same(st, booked):
			continue
		var p: Vector3 = (st["student"] as Node3D).to_local(proctor.global_position)
		var yaw: float = clampf(atan2(-p.x, -p.z), -1.9, 1.9)
		_pose_to(st, {"head": Vector3(0.02, yaw * 0.6, 0.0), "torso": Vector3(-0.05, yaw * 0.4, 0.0)}, 0.22)
		st["fidget"] = 1.0                      # back to the exam a second after the clock runs again


func _on_close_inspect() -> void:
	inspect_panel.visible = false

# ===========================================================================
# KẾT THÚC
# ===========================================================================
## The result card is coming: nothing of the exam's own HUD stays over it.
func _quiet_hud() -> void:
	_payoff_clear()
	inspect_panel.visible = false
	prompt_panel.visible = false
	card_panel.visible = false
	sheet.visible = false
	GameFX.clear_vignette()


func _complete_stage() -> void:
	if is_stage_ended:
		return
	is_stage_ended = true
	won = true
	if sim:
		return
	_quiet_hud()
	var total: int = score + int(maxf(0.0, time_left) * 8.0) + reputation * 3
	var more: float = float(need_caught() - 5) * 100.0   # a sixth cheat is worth 100 more points
	var rank: String = GameFX.rank_for(float(total), 1100.0 + more, 850.0 + more, 600.0 + more)
	if wrong_books > 0 and rank == "S":
		rank = "A"
	GameFX.play_sfx("res://assets/audio/victory_fanfare.wav", 2.0)
	GameFX.flash(GameFX.FPT_GREEN, 0.4, 0.5)
	StageShell.finish(StageManager.StageID.STAGE_EXTRA_EOS, {"won": true, "rank": rank, "score": total, "host": self,
		"title": card_title(),
		"detail": "caught=%d wrong=%d photos=%d rep=%d" % [caught, wrong_books, photos_used, reputation],
		"lines": [["Bắt đúng", "%d thánh tool trong %d giây" % [caught, int(STAGE_TIME - time_left)], ""],
			["Bắt oan", "%d" % wrong_books, "không bắt oan ai" if wrong_books > 0 else ""],
			["Ảnh bằng chứng", "%d/%d" % [photos_used, max_photos()], ""],
			["Uy tín còn", "%d" % reputation, ""],
			["Tổng điểm", "%d" % total, "bắt nhanh hơn" if wrong_books == 0 and rank != "S" else ""]]})

func _fail_stage(reason: String) -> void:
	if is_stage_ended:
		return
	is_stage_ended = true
	won = false
	if sim:
		return
	_quiet_hud()
	GameFX.play_sfx("res://assets/audio/absent_gameover.wav", 2.0)
	StageShell.finish(StageManager.StageID.STAGE_EXTRA_EOS, {"won": false, "score": score, "host": self,
		"title": card_title(), "detail": reason, "tip": reason,
		"lines": [["Bắt đúng", "%d/%d" % [caught, need_caught()], ""], ["Bắt oan", "%d" % wrong_books, ""]]})

func _on_replay_pressed() -> void:
	StageManager.change_stage(StageManager.StageID.STAGE_1_RACE)

func _on_menu_pressed() -> void:
	StageManager.open_stage_select()

func _on_retry_pressed() -> void:
	get_tree().reload_current_scene()


## The screenshot tool: shift `n` dealt from a fixed seed, then `what`: "tells" (every tell of the room shown and held),
## "book" / "wrong" / "decoy" (one of them booked now), "card" (the dossier card), "swap" (a swapped student's desk
## inspected with the sheet open), "cctv", "" (just the shift).
func shot_pose(n: int, what: String = "") -> void:
	StageShell.force_level = n
	rng.seed = 11
	shell_retry()
	decoy_timer = 99.0
	sheet_auto = 0.0
	sheet.visible = what in ["", "swap"]
	var pick := func(f: Callable) -> Dictionary:
		var best: Dictionary = {}
		for st: Dictionary in stations:
			var z: float = (st["node"] as Node3D).position.z
			if f.call(st) and z < 0.5 and (best.is_empty() or z > (best["node"] as Node3D).position.z):
				best = st
		return best if not best.is_empty() else stations.filter(f)[0]
	match what:
		"tells":
			for st: Dictionary in stations:
				if int(st["tell"]) in [Tell.NONE, Tell.SWAP]:
					continue
				st["tell_active"] = true
				st["tell_left"] = 99.0
				_set_tell_visual(st, true)
		"book", "card":
			_book(int(pick.call(func(st: Dictionary) -> bool: return st["is_cheater"])["idx"]), false)
		"wrong":
			_book(int(pick.call(func(st: Dictionary) -> bool: return not st["is_cheater"] and not st["decoy"])["idx"]), true)
		"decoy":
			var de: Dictionary = pick.call(func(st: Dictionary) -> bool: return st["decoy"])
			de["evidence"] = 1
			_inspect_station(int(de["idx"]))
		"swap":
			var sw: Dictionary = pick.call(func(st: Dictionary) -> bool: return int(st["tell"]) == Tell.SWAP)
			proctor.global_position = (sw["node"] as Node3D).global_position + Vector3(0.6, 0.85, 1.6)
			_inspect_station(int(sw["idx"]))
		"cctv":
			_toggle_cctv()
