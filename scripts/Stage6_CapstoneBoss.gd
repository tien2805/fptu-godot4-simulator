# File: res://scripts/Stage6_CapstoneBoss.gd
# MÀN 6: BOSS FIGHT CAPSTONE 23:59 – BULLET-HELL GÕ CHỮ
#   - Boss "Quái vật Deadline" phóng "viên đạn lỗi" (404, null, NPE, merge...) rơi xuống 4 làn ứng 4 thành viên.
#   - Gõ đúng tên lỗi để bắn hạ (sát thương = độ dài × combo). Đạn chạm đáy -> thành viên làn đó mất HP.
#   - [Tab] đổi thành viên điều khiển, [Enter] dùng skill có cooldown. Bạn "seen không rep" đang NGỦ:
#     chọn + [Enter] -> mash [SPACE] gọi điện tới khi bắt máy mới mở skill "git merge".
#   - Boss còn 40% HP -> pha Git Merge Conflict: 3 lần chọn [←]/[→] đúng khối code trong 8s.
#   - Cuối cùng gõ "git push origin main" để nộp đồ án. 2 thành viên gục hoặc hết giờ 23:59 = thua.
# The five levels (Wave 11, spec 8.6; the rules add up; free play is level 1). Every level also spawns faster (LEVEL_GAP):
#   1 the stage above   2 at 30 s and 60 s of the clock the fight stops for 2 s and three upgrade cards come up, picked
#   with [1] [2] [3] (TypingCore.CARDS)   3 in wave 3, 30 % of the words are symbol tokens (null->ptr) for double damage
#   4 four Git conflicts and a decoy (both sides identical: [↓] skips it), the sleeping teammate must be phoned twice
#   5 "Bảo vệ đồ án": boss HP 2 000, the council asks two memory questions (a word shown 2 s, then typed from memory),
#   the push is two commands (FINAL_COMMANDS).
# Dễ (Difficulty.pick): words spawn and fall 25 % slower, the 23:59 clock runs 25 % slower (time_k; the waves and the
#   on-screen clock follow it), the boss has 25 % less HP (boss_max_hp), the cards and the memory word stay longer.
# Linh's perk (StageShell.free_misses()): the first word that lands does no damage. Rank thresholds rise 8 % per level.
# The result goes through StageShell.finish; shell_retry() starts the fight again in place. Tuned with the 45 wpm / 5 %
#   typo bot of tests/support/stage6_bot.gd (tests/sim_stage6_capstone.gd).
class_name Stage6_CapstoneBoss
extends Node3D

@onready var clock_label: Label = $HUD/TopBar/ClockPanel/ClockLabel
@onready var boss_hp_bar: ProgressBar = $HUD/TopBar/BossPanel/VBox/BossHPBar
@onready var boss_name_lbl: Label = $HUD/TopBar/BossPanel/VBox/BossNameLabel
@onready var combat_log: Label = $HUD/LogPanel/LogLabel
@onready var log_panel: PanelContainer = $HUD/LogPanel
@onready var actions_panel: PanelContainer = $HUD/ActionsPanel
@onready var actions_hbox: HBoxContainer = $HUD/ActionsPanel/HBox

@onready var git_panel: PanelContainer = $HUD/CenterModals/GitConflictModal
@onready var git_vbox: VBoxContainer = $HUD/CenterModals/GitConflictModal/Margin/VBox
@onready var git_title: Label = $HUD/CenterModals/GitConflictModal/Margin/VBox/Title
@onready var git_desc: Label = $HUD/CenterModals/GitConflictModal/Margin/VBox/Desc
@onready var resolve_btn: Button = $HUD/CenterModals/GitConflictModal/Margin/VBox/ResolveButton

@onready var modal_overlay: ColorRect = $HUD/ModalOverlay

@onready var boss_core: MeshInstance3D = $Arena/DeadlineBoss/BossCore
@onready var boss_root: Node3D = $Arena/DeadlineBoss
@onready var laptop_screen: MeshInstance3D = $Arena/LaptopScreen
@onready var hud: CanvasLayer = $HUD

enum State { INTRO, BATTLE, GIT, FINAL_PUSH, WIN, LOSE, MEMORY }

const BOSS_MAX_HP: float = 1850.0     # level 1: about 30 words typed right at an average combo
## Boss HP per level (level 5 "Bảo vệ đồ án" 2 000) and how much of the fall time is left.
const LEVEL_HP: Array[float] = [BOSS_MAX_HP, 1950.0, 2000.0, 2000.0, 2000.0]
const LEVEL_FALL: Array[float] = [1.0, 0.86, 0.85, 0.85, 0.88]
## The clock seconds left until 23:59 when the fight starts.
const LEVEL_TIME: Array[float] = [81.0, 76.0, 75.0, 73.0, 82.0]
const LANE_COUNT: int = 4
const WORDS_W1: Array[String] = ["404", "500", "null", "lag", "typo", "bug", "NaN", "undefined"]
const WORDS_W2: Array[String] = ["NPE", "CORS", "leak", "OOM", "regex", "merge", "crash", "timeout", "403"]
const WORDS_W3: Array[String] = ["deadlock", "segfault", "overflow", "conflict", "rollback", "hotfix", "race", "panic"]
const FINAL_COMMANDS: Array[String] = ["git push origin main", "git tag v1.0"]
const LEVEL_GAP: Array[float] = [1.0, 0.93, 0.86, 0.8, 0.74]
const LEVEL_RANK_STEP: float = 0.08
const EASY_GAP_K: float = 1.25
const EASY_FALL_K: float = 1.25
const EASY_TIME_K: float = 1.25
## Level 2: the cards. Clock seconds they come at; the fight stands still for CARD_PAUSE_S, then they stay up for
## CARD_HOLD_S more while it goes on (not picked: the first one).
const CARD_AT: Array[float] = [30.0, 60.0]
const CARD_PAUSE_S: float = 2.0
const EASY_CARD_PAUSE_S: float = 4.0
const CARD_HOLD_S: float = 6.0
## Level 3: the share of symbol tokens in wave 3.
const TOKEN_P: float = 0.3
const GIT_S: float = 8.0
const GIT_LOCK_S: float = 0.5            # a conflict takes no key this long: the letters of a word still being typed
const GIT_SHARE: float = 0.36            # of the boss's HP, shared by the real conflicts
const PHONE_PRESSES: int = 14
## Level 5: the council's questions. Clock seconds they come at, how long the word shows, how long the answer may take.
const MEM_AT: Array[float] = [20.0, 46.0]
const MEM_SHOW_S: float = 2.0
const EASY_MEM_SHOW_S: float = 3.5
const MEM_ANSWER_S: float = 9.0
const MEM_SHARE: float = 0.08
const MEM_HURT: float = 20.0
const MEM_PTS: int = 150
const ENTER_MUTE_S: float = 0.6          # after an answer: an [Enter] meant for the question must not fire a skill
const QUESTIONS: Array[Dictionary] = [
	{"ask": "Cổng database của nhóm em là gì?", "word": "localhost:3306"},
	{"ask": "Đọc lại tên nhánh nộp bài.", "word": "main-v2-final"},
	{"ask": "API nộp bài nằm ở đường dẫn nào?", "word": "api/v1/nop-bai"},
	{"ask": "Nhóm em chạy bản Node nào?", "word": "node-18.2"},
	{"ask": "Địa chỉ máy chủ demo?", "word": "10.0.4.02"},
	{"ask": "Sprint cuối của nhóm tên gì?", "word": "sprint-14b"},
]

const CONFLICT_POOL: Array = [
	{"hint": "Bản nào gọi đúng hàm submitCapstone() với ĐỦ 2 tham số?", "head": "submitCapstone(team);", "theirs": "submitCapstone(team, deadline);", "correct": KEY_RIGHT},
	{"hint": "Bản nào KHÔNG dính NullPointerException?", "head": "if (user != null) user.save();", "theirs": "user.save();", "correct": KEY_LEFT},
	{"hint": "Bản nào đúng cú pháp Java?", "head": "int score = 10", "theirs": "int score = 10;", "correct": KEY_RIGHT},
	{"hint": "Bản nào gõ ĐÚNG tên nhánh nộp bài?", "head": "git push origin main", "theirs": "git push origin mian", "correct": KEY_LEFT},
	{"hint": "Bản nào KHÔNG hardcode mật khẩu database?", "head": "password = \"123456\";", "theirs": "password = env(\"DB_PASS\");", "correct": KEY_RIGHT},
	{"hint": "Vòng lặp nào KHÔNG chạy vô hạn?", "head": "for (i = 0; i < n; i++)", "theirs": "for (i = 0; i < n; i--)", "correct": KEY_LEFT},
	{"hint": "Bản nào trả về đúng kiểu boolean?", "head": "return isValid;", "theirs": "return \"true\";", "correct": KEY_LEFT}
]
## Level 4: a block that only looks like a conflict (both sides are the same): leave it alone with [↓].
const DECOY_POOL: Array = [
	{"hint": "Bản nào tính trung bình đúng hơn?", "head": "return total / count;", "theirs": "return total / count;", "correct": KEY_DOWN},
	{"hint": "Bản nào đóng kết nối đúng chỗ?", "head": "finally { db.close(); }", "theirs": "finally { db.close(); }", "correct": KEY_DOWN},
	{"hint": "Bản nào so sánh chuỗi an toàn hơn?", "head": "\"admin\".equals(role)", "theirs": "\"admin\".equals(role)", "correct": KEY_DOWN},
]
const T_HINT: String = "Gõ chữ trên viên đạn để bắn · [Backspace] xóa · [Tab] đổi người · [Enter] skill"

var state: int = State.INTRO
var intro_timer: float = 2.0
var time_left: float = LEVEL_TIME[0]
## The shift's real length (battle_time() x time_k()); _elapsed() is in clock seconds (0 to battle_time()).
var battle_len: float = LEVEL_TIME[0]
var boss_hp: float = BOSS_MAX_HP
## This shift's boss HP (boss_max_hp(): Dễ spawns fewer words, so the boss has that much less HP).
var boss_max: float = BOSS_MAX_HP
var score: int = 0
var combo: int = 0
var max_combo: int = 0
var words_destroyed: int = 0
var typos: int = 0
var members: Array[Dictionary] = []
var active_idx: int = 0
var bullets: Array[Dictionary] = []
var spawn_timer: float = 1.2
var freeze_timer: float = 0.0
var typed: String = ""
var locked: Dictionary = {}
var phone_active: bool = false
var phone_presses: int = 0
var phone_timer: float = 0.0
var phone_cd: float = 0.0
var conflicts: Array = []
var conflict_idx: int = 0
var conflict_timer: float = 0.0
var conflicts_right: int = 0
var git_lock: float = 0.0
var final_bullet: Dictionary = {}
var hits_taken: int = 0
var rng := RandomNumberGenerator.new()
var free_left: int = 0
# level 2: the cards
var cards: Array[String] = []            # the ones taken
var hand: Array[String] = []             # the three on offer
var cards_dealt: int = 0
var card_pause: float = 0.0
var card_hold: float = 0.0
var pair_lanes: Array[int] = []
# level 4 and 5
var phone_got: int = 0                   # calls the sleeper has answered
var final_idx: int = 0
var mem_queue: Array[Dictionary] = []    # the questions still to ask
var mem: Dictionary = {}                 # the one being asked
var mem_t: float = 0.0
var mem_shown: bool = false
var mem_typed: String = ""
var mem_right: int = 0
var mem_asked: int = 0
var enter_mute: float = 0.0
var _token_told: bool = false
var _held: Array[int] = []               # the digits down now (TypingCore.digit_key)
var _after_mem: Callable = Callable()
var _fireworks: Array[Node] = []

# UI tạo bằng code
var arena: Control
var lane_rects: Array[ColorRect] = []
var member_cards: Array[Dictionary] = []
var typing_panel: PanelContainer
var typing_label: Label
var hint_label: Label
var phone_panel: PanelContainer
var phone_label: Label
var phone_bar: ProgressBar
var card_panel: PanelContainer
var card_labels: Array[Label] = []
var mem_panel: PanelContainer
var mem_ask: Label
var mem_word: Label
var mem_bar: ProgressBar
var git_skip_lbl: Label
var council: Node3D
var git_head_lbl: Label
var git_theirs_lbl: Label
var git_bar: ProgressBar
var log_lines: Array[String] = []
var team_people: Array[Node3D] = []
var team_meshes: Array[Node3D] = []
var sleep_label: Label3D

## Spawn gap factor of the level and difficulty.
static func gap_k() -> float:
	return LEVEL_GAP[StageShell.level() - 1] * float(Difficulty.pick(1.0, EASY_GAP_K))


## Boss HP of the shift, divided by Dễ's spawn factor (the damage comes only from the words; with 25 % fewer words a Dễ
## shift at level 1 could not reach the Git phase before 23:59, tuning bot, w9 fix round S10).
static func boss_max_hp() -> float:
	return LEVEL_HP[StageShell.level() - 1] / float(Difficulty.pick(1.0, EASY_GAP_K))


static func battle_time() -> float:
	return LEVEL_TIME[StageShell.level() - 1]


## The clock at the start, in seconds of the hour: every level ends at 23:59.
static func clock_start() -> int:
	return 59 * 60 - int(battle_time())


static func has_cards() -> bool:
	return StageShell.level() >= 2


static func has_tokens() -> bool:
	return StageShell.level() >= 3


## Real conflicts of the Git phase; from level 4 a decoy block comes on top.
static func conflict_count() -> int:
	return 4 if StageShell.level() >= 4 else 3


static func has_decoy() -> bool:
	return StageShell.level() >= 4


## Answered calls it takes to wake the sleeper.
static func phone_calls() -> int:
	return 2 if StageShell.level() >= 4 else 1


static func question_count() -> int:
	return 2 if StageShell.level() >= 5 else 0


static func final_commands() -> Array[String]:
	return FINAL_COMMANDS.slice(0, 2 if StageShell.level() >= 5 else 1)


static func card_pause_s() -> float:
	return float(Difficulty.pick(CARD_PAUSE_S, EASY_CARD_PAUSE_S))


static func mem_show_s() -> float:
	return float(Difficulty.pick(MEM_SHOW_S, EASY_MEM_SHOW_S))


## Clock factor (Dễ: the shift lasts 25 % longer, in real seconds; the clock on screen still ends at 23:59). Tuning
## bot, fix round S10: with the same 90 s, Dễ lost up to 2 of 3 level 1 shifts in the Git phase / final push.
static func time_k() -> float:
	return float(Difficulty.pick(1.0, EASY_TIME_K))


## Fall time factor (Dễ: words fall slower).
static func fall_k() -> float:
	return LEVEL_FALL[StageShell.level() - 1] * float(Difficulty.pick(1.0, EASY_FALL_K))


## S / A / B thresholds of the level: 2 600 / 1 900 / 1 200 at level 1, +8 % a level.
static func rank_thresholds() -> Vector3:
	var k: float = 1.0 + LEVEL_RANK_STEP * float(StageShell.level() - 1)
	return Vector3(2600.0, 1900.0, 1200.0) * k


func _ready() -> void:
	modal_overlay.visible = false
	git_panel.visible = false
	resolve_btn.visible = false
	rng.randomize()
	_apply_laptop_texture()
	_init_members()
	_build_team_meshes()
	_build_lab_night_world()
	_build_arena_ui()
	_build_member_cards()
	_build_typing_ui()
	_build_git_ui()
	_build_card_ui()
	_build_memory_ui()
	_build_council()
	GameFX.upgrade_scene_visuals(self, "night")
	GameFX.music_play("stage6_capstone", 0.3)
	start_session()


## A fight from the start, in place: the lab, the team and the panels stay built.
func start_session() -> void:
	StageManager.typing_mode = true
	state = State.INTRO
	intro_timer = 2.0
	boss_max = boss_max_hp()
	boss_hp = boss_max
	battle_len = battle_time() * time_k()
	time_left = battle_len
	free_left = StageShell.free_misses()
	score = 0
	combo = 0
	max_combo = 0
	words_destroyed = 0
	typos = 0
	hits_taken = 0
	active_idx = 0
	spawn_timer = 1.2
	freeze_timer = 0.0
	typed = ""
	locked = {}
	for b: Dictionary in bullets:
		_free_node(b.get("node"))
	bullets.clear()
	_free_node(final_bullet.get("node"))
	final_bullet = {}
	final_idx = 0
	phone_active = false
	phone_got = 0
	phone_cd = 0.0
	conflicts.clear()
	conflict_idx = 0
	conflicts_right = 0
	cards.clear()
	hand.clear()
	cards_dealt = 0
	card_pause = 0.0
	card_hold = 0.0
	pair_lanes.clear()
	mem = {}
	mem_typed = ""
	mem_right = 0
	mem_asked = 0
	enter_mute = 0.0
	_token_told = false
	var pool: Array = QUESTIONS.duplicate()
	_shuffle(pool)
	mem_queue.assign(pool.slice(0, question_count()))
	for p: Control in [git_panel, phone_panel, card_panel, mem_panel]:
		p.visible = false
	typing_panel.visible = true
	for n: Node in _fireworks:
		_free_node(n)
	_fireworks.clear()
	boss_root.scale = Vector3.ONE
	boss_root.position.x = 0.0
	_init_members()
	for i: int in team_meshes.size():
		var asleep: bool = not members[i]["awake"]
		team_meshes[i].rotation_degrees = Vector3(0.0, 0.0, 80.0 if asleep else 0.0)
		team_meshes[i].position.y = 0.3 if asleep else 0.0
		CharacterBuilder.play(team_people[i], "lie" if asleep else "type")
	sleep_label.text = "zZz (seen lúc 22:03)"
	council.visible = StageShell.level() >= 5
	clock_label.modulate = Color.WHITE
	hint_label.text = T_HINT
	log_lines.clear()
	_log("BẢO VỆ ĐỒ ÁN! Hội đồng đã tới đông đủ. Gõ tên lỗi để bắn hạ, nhớ kỹ những gì họ hỏi." if StageShell.level() >= 5
		else "ĐỒNG HỒ ĐIỂM 23:57! QUÁI VẬT DEADLINE XUẤT HIỆN! GÕ TÊN LỖI ĐỂ BẮN HẠ. [TAB] ĐỔI NGƯỜI · [ENTER] SKILL")
	_refresh_typing_label()
	_refresh_cards()
	_update_boss_ui()


## StageShell's retry ([R] / THỬ LẠI): the fight again in place, no reload of the lab.
func shell_retry() -> void:
	start_session()


func _free_node(n: Variant) -> void:
	if is_instance_valid(n):
		(n as Node).queue_free()


func _shuffle(a: Array) -> void:
	for i: int in range(a.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var v: Variant = a[i]
		a[i] = a[j]
		a[j] = v

func _exit_tree() -> void:
	StageManager.typing_mode = false

func _apply_laptop_texture() -> void:
	var path: String = "res://assets/textures/capstone_code_screen.png"
	if FileAccess.file_exists(path):
		var img: Image = GameFX.load_image_any(path)
		if img:
			var tex: ImageTexture = ImageTexture.create_from_image(img)
			var qm := QuadMesh.new()
			qm.size = Vector2(2.4, 1.35)
			laptop_screen.mesh = qm
			var mat := StandardMaterial3D.new()
			mat.albedo_texture = tex
			mat.emission_enabled = true
			mat.emission_texture = tex
			mat.emission_energy_multiplier = 0.8
			laptop_screen.material_override = mat

func _init_members() -> void:
	members = [
		{"name": "LEADER", "hp": 100.0, "awake": true, "down": false,
		 "skill": "Clean Architecture", "skill_desc": "xóa 3 đạn thấp nhất", "cd": 10.0, "cd_left": 0.0, "shield": 0, "color": Color("#F37021")},
		{"name": "FRONTEND", "hp": 100.0, "awake": true, "down": false,
		 "skill": "CSS Shield", "skill_desc": "chặn 3 đạn làn mình", "cd": 12.0, "cd_left": 0.0, "shield": 0, "color": Color("#3498DB")},
		{"name": "TESTER QA", "hp": 100.0, "awake": true, "down": false,
		 "skill": "Ném SRS 300 trang", "skill_desc": "đóng băng đạn 2.5s", "cd": 15.0, "cd_left": 0.0, "shield": 0, "color": Color("#2ECC71")},
		{"name": "SEEN KO REP", "hp": 100.0, "awake": false, "down": false,
		 "skill": "git merge", "skill_desc": "hồi 40 HP cả team", "cd": 20.0, "cd_left": 0.0, "shield": 0, "color": Color("#9B59B6")}
	]

# ===========================================================================
# 3D
# ===========================================================================
func _build_team_meshes() -> void:
	# 4 thành viên nhóm Capstone (CharacterBuilder) ngồi gõ máy; người thứ 4 đang ngủ gục dưới sàn
	for i: int in range(LANE_COUNT):
		var m: Dictionary = members[i]
		var root := Node3D.new()
		root.position = Vector3(-2.1 + i * 1.4, 0.0, 2.6)
		$Arena.add_child(root)
		var person: Node3D = CharacterBuilder.build({"preset": "student", "seed": 600 + i * 29, "name": "Member%d" % i, "shirt_color": m["color"], "backpack": false, "clip": "type" if m["awake"] else "lie"})
		root.add_child(person)
		team_people.append(person)
		var lbl := Label3D.new()
		lbl.text = String(m["name"])
		lbl.font_size = 22
		lbl.outline_size = 8
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = Vector3(0.0, 1.75, 0.0)
		root.add_child(lbl)
		if not m["awake"]:
			root.rotation_degrees.z = 80.0
			root.position.y = 0.3
			sleep_label = Label3D.new()
			sleep_label.text = "zZz (seen lúc 22:03)"
			sleep_label.font_size = 26
			sleep_label.outline_size = 8
			sleep_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sleep_label.position = Vector3(0.0, 2.3, 0.0)
			root.add_child(sleep_label)
		team_meshes.append(root)

## LAB 402 LÚC 23:57: cùng căn phòng Màn 3 nhưng đêm – campus tối ngoài cửa sổ, đèn trần + màn hình là nguồn sáng.
func _build_lab_night_world() -> void:
	var cm: Dictionary = FPTUCampusBuilder.make_materials()
	var c: Vector3 = FPTUCampusBuilder.lab402_room_center()
	var world := Node3D.new()
	world.name = "CampusWorld"
	world.position = Vector3(c.x, -c.y, c.z)
	world.rotation_degrees.y = 180.0
	$Arena.add_child(world)
	FPTUCampusBuilder.build_authentic_campus(world, Vector3.ZERO, 0.0, {"grass": false, "palms": GameFX.art_style == "vice"})
	FPTUCampusBuilder.build_hutech(world, FPTUCampusBuilder.hutech_origin_local(), cm)
	FPTUCampusBuilder.build_d1_road_piece(world, -13.0, -80.0, 300.0, cm, 0.0)
	FPTUCampusBuilder.build_room_interior($Arena, FPTUCampusBuilder.lab402_room_size(), cm, {
		"windows": ["+x", "+z"], "door": "-z", "door_x": -0.35, "board_side": "-x", "name": "LAB 402", "night": true
	})
	# Bàn máy của 4 thành viên (sau lưng hàng người), bàn giữa đặt laptop chung, pizza & lon nước thức đêm
	for i: int in range(LANE_COUNT):
		FPTUCampusBuilder.build_lab_desk($Arena, Vector3(-2.1 + i * 1.4, 0.0, 3.7), cm, 1, 0.0, "chair_orange", 1.3)
	FPTUCampusBuilder.build_lab_desk($Arena, Vector3(0.0, 0.0, 1.5), cm, 0, 0.0, "chair_orange", 3.0)
	var mat_pizza := StandardMaterial3D.new()
	mat_pizza.albedo_color = Color("#D9B47A")
	for pz: Vector3 in [Vector3(-1.1, 0.79, 1.4), Vector3(1.2, 0.79, 1.55)]:
		var box := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.45, 0.05, 0.45)
		box.mesh = bm
		box.material_override = mat_pizza
		box.position = pz
		$Arena.add_child(box)
	var mat_can := StandardMaterial3D.new()
	mat_can.albedo_color = Color("#27AE60")
	mat_can.metallic = 0.6
	mat_can.emission_enabled = true
	mat_can.emission = Color("#2ECC71") * 0.4
	for cz: Vector3 in [Vector3(-0.5, 0.86, 1.3), Vector3(0.3, 0.86, 1.7), Vector3(-2.3, 0.86, 3.5), Vector3(0.9, 0.86, 3.6)]:
		var can := MeshInstance3D.new()
		var cm2 := CylinderMesh.new()
		cm2.top_radius = 0.035
		cm2.bottom_radius = 0.035
		cm2.height = 0.16
		can.mesh = cm2
		can.material_override = mat_can
		can.position = cz
		$Arena.add_child(can)
	# Boss hạ xuống dưới trần 3.3 m; camera vào trong phòng
	boss_root.position.y = 1.9
	$Camera3D.global_position = Vector3(0.0, 3.0, 5.3)
	$Camera3D.look_at(Vector3(0.0, 1.5, -1.6), Vector3.UP)
	$DirectionalLight3D.rotation_degrees = Vector3(-34.0, 58.0, 0.0)

# ===========================================================================
# UI
# ===========================================================================
func _build_arena_ui() -> void:
	arena = Control.new()
	arena.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	arena.offset_top = 92.0
	arena.offset_bottom = -250.0
	arena.offset_left = 120.0
	arena.offset_right = -120.0
	arena.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena.clip_contents = true
	hud.add_child(arena)
	hud.move_child(arena, 0)
	for i: int in range(LANE_COUNT):
		var r := ColorRect.new()
		r.color = Color(0.1, 0.12, 0.2, 0.22) if i % 2 == 0 else Color(0.06, 0.08, 0.14, 0.22)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arena.add_child(r)
		lane_rects.append(r)
	# Vạch "deadline" dưới đáy
	var line := ColorRect.new()
	line.color = Color(1.0, 0.25, 0.25, 0.7)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.name = "DeadlineLine"
	arena.add_child(line)

func _layout_arena() -> void:
	var w: float = arena.size.x / float(LANE_COUNT)
	for i: int in range(LANE_COUNT):
		var r: ColorRect = lane_rects[i]
		r.position = Vector2(i * w, 0.0)
		r.size = Vector2(w - 2.0, arena.size.y)
		var m: Dictionary = members[i]
		if i == active_idx:
			r.color = Color(0.95, 0.44, 0.13, 0.16)
		elif i in pair_lanes:
			r.color = Color(0.25, 0.9, 0.75, 0.16)
		elif m["down"]:
			r.color = Color(0.3, 0.05, 0.05, 0.3)
		elif m["shield"] > 0:
			r.color = Color(0.2, 0.55, 0.95, 0.2)
		else:
			r.color = Color(0.1, 0.12, 0.2, 0.22) if i % 2 == 0 else Color(0.06, 0.08, 0.14, 0.22)
	var line: ColorRect = arena.get_node("DeadlineLine")
	line.position = Vector2(0.0, arena.size.y - 4.0)
	line.size = Vector2(arena.size.x, 4.0)

func _build_member_cards() -> void:
	for c: Node in actions_hbox.get_children():
		c.queue_free()
	actions_hbox.add_theme_constant_override("separation", 10)
	for i: int in range(LANE_COUNT):
		var m: Dictionary = members[i]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 96)
		actions_hbox.add_child(card)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 3)
		card.add_child(vb)
		var btn := Button.new()
		btn.text = String(m["name"])
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 14)
		btn.pressed.connect(func() -> void: _select_member(i))
		vb.add_child(btn)
		var hp := GameFX.make_bar(100.0, m["color"], 12)
		vb.add_child(hp)
		var sk := GameFX.make_label("", 11, Color("#DFE6E9"))
		vb.add_child(sk)
		member_cards.append({"card": card, "btn": btn, "hp": hp, "skill": sk})
	_refresh_cards()

func _refresh_cards() -> void:
	for i: int in range(LANE_COUNT):
		var m: Dictionary = members[i]
		var c: Dictionary = member_cards[i]
		var hp_bar: ProgressBar = c["hp"]
		hp_bar.value = m["hp"]
		var sk: Label = c["skill"]
		if m["down"]:
			sk.text = "GỤC – không còn gõ nổi"
		elif not m["awake"]:
			sk.text = "ĐANG NGỦ – chọn + [Enter] để gọi dậy"
		elif m["cd_left"] > 0.0:
			sk.text = "%s (%.0fs)" % [m["skill"], m["cd_left"]]
		else:
			sk.text = "[Enter] %s: %s" % [m["skill"], m["skill_desc"]]
		if m["shield"] > 0:
			sk.text += " · KHIÊN x%d" % m["shield"]
		var card: PanelContainer = c["card"]
		var border: Color = GameFX.ui_accent() if i == active_idx else Color(0.3, 0.35, 0.45)
		if m["down"]:
			border = Color("#E74C3C")
		card.add_theme_stylebox_override("panel", GameFX.make_panel_style(border, Color(0.06, 0.08, 0.14, 0.95), 8))

func _build_typing_ui() -> void:
	var panel: PanelContainer = GameFX.anchored_panel(hud, Control.PRESET_CENTER_BOTTOM, Vector2(760, 0), 24, Color("#F1C40F"))
	# đặt ngay trên LogPanel: dời lên bằng margin bottom lớn hơn
	typing_panel = panel
	var holder: MarginContainer = panel.get_parent()
	holder.add_theme_constant_override("margin_bottom", 236)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	panel.add_child(vb)
	typing_label = GameFX.make_label("ĐANG GÕ: _", 24, Color("#F1C40F"))
	vb.add_child(typing_label)
	hint_label = GameFX.make_label(T_HINT, 12, Color("#BDC3C7"))
	vb.add_child(hint_label)

	phone_panel = GameFX.anchored_panel(hud, Control.PRESET_CENTER, Vector2(520, 0), 24, Color("#9B59B6"))
	phone_panel.visible = false
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	phone_panel.add_child(pv)
	pv.add_child(GameFX.make_label("ĐANG GỌI BẠN SEEN KHÔNG REP...", 22, Color("#9B59B6")))
	phone_label = GameFX.make_label("", 18, Color.WHITE)
	pv.add_child(phone_label)
	phone_bar = GameFX.make_bar(0.0, Color("#9B59B6"), 18)
	pv.add_child(phone_bar)

func _build_git_ui() -> void:
	git_desc.text = ""
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	git_vbox.add_child(hb)
	for side: int in range(2):
		var pc := PanelContainer.new()
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pc.add_theme_stylebox_override("panel", GameFX.make_panel_style(Color("#2ECC71") if side == 0 else Color("#3498DB"), Color(0.03, 0.05, 0.08, 0.98), 6))
		hb.add_child(pc)
		var vb := VBoxContainer.new()
		pc.add_child(vb)
		vb.add_child(GameFX.make_label("[←] <<<<<<< HEAD (code của bạn)" if side == 0 else "[→] >>>>>>> feature/teammate", 13, Color("#2ECC71") if side == 0 else Color("#3498DB")))
		var code := GameFX.make_label("", 18, Color.WHITE)
		code.add_theme_font_override("font", ThemeDB.fallback_font)
		vb.add_child(code)
		if side == 0:
			git_head_lbl = code
		else:
			git_theirs_lbl = code
	git_skip_lbl = GameFX.make_label("[↓] Hai bên giống hệt nhau: mồi nhử, bỏ qua", 14, GameFX.FPT_YELLOW)
	git_vbox.add_child(git_skip_lbl)
	git_bar = GameFX.make_bar(100.0, Color("#E74C3C"), 12)
	git_vbox.add_child(git_bar)


## Level 2: the three cards, side by side in the middle while the fight stands still.
func _build_card_ui() -> void:
	card_panel = GameFX.anchored_panel(hud, Control.PRESET_CENTER, Vector2(860, 0), 24, GameFX.FPT_YELLOW)
	card_panel.visible = false
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card_panel.add_child(vb)
	vb.add_child(GameFX.make_label("CHỌN MỘT NÂNG CẤP: [1] [2] [3]", 20, GameFX.FPT_YELLOW))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	vb.add_child(hb)
	for i: int in 3:
		var pc := PanelContainer.new()
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pc.custom_minimum_size = Vector2(260, 110)
		pc.add_theme_stylebox_override("panel", GameFX.make_panel_style(GameFX.ui_accent(), Color(0.05, 0.07, 0.14, 0.98), 8))
		hb.add_child(pc)
		var l := GameFX.make_label("", 18, Color.WHITE)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pc.add_child(l)
		card_labels.append(l)


## Level 5: the council's question.
func _build_memory_ui() -> void:
	mem_panel = GameFX.anchored_panel(hud, Control.PRESET_CENTER, Vector2(720, 0), 24, Color("#B98CFF"))
	mem_panel.visible = false
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	mem_panel.add_child(vb)
	mem_ask = GameFX.make_label("", 18, Color("#D9C2FF"))
	vb.add_child(mem_ask)
	mem_word = GameFX.make_label("", 36, GameFX.FPT_YELLOW)
	vb.add_child(mem_word)
	mem_bar = GameFX.make_bar(100.0, Color("#B98CFF"), 12)
	mem_bar.show_percentage = false
	vb.add_child(mem_bar)


## Level 5: three lecturers stand on both sides of the boss, watching.
func _build_council() -> void:
	council = Node3D.new()
	council.name = "Council"
	$Arena.add_child(council)
	var k: int = 0
	for at: Vector3 in [Vector3(-2.7, 0.0, -1.3), Vector3(-3.7, 0.0, -0.7), Vector3(3.0, 0.0, -1.1)]:
		var p: Node3D = CharacterBuilder.build({"preset": "lecturer", "seed": 1995 + k * 41, "glasses": k != 1, "female": k == 1, "name": "Council%d" % k, "clip": "idle"})
		p.position = at
		p.rotation.y = PI + atan2(at.x, 5.0 - at.z)
		council.add_child(p)
		k += 1

func _log(text: String) -> void:
	log_lines.append(text)
	while log_lines.size() > 2:
		log_lines.remove_at(0)
	combat_log.text = "\n".join(log_lines)

func _update_boss_ui() -> void:
	boss_hp_bar.value = boss_hp / boss_max * 100.0
	GameFX.music_tension(0.3 + 0.7 * (1.0 - boss_hp / boss_max))
	boss_name_lbl.text = "%s · HP %d/%d · COMBO x%d (%d) · ĐIỂM %d" % ["HỘI ĐỒNG BẢO VỆ ĐỒ ÁN" if StageShell.level() >= 5 else "QUÁI VẬT DEADLINE 23:59", int(boss_hp), int(boss_max), _mult(), combo, score]

func _mult() -> int:
	return TypingCore.mult(combo)   # shared rules with the story mode (StoryHack, Phase C)

# ===========================================================================
# INPUT
# ===========================================================================
func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	var pick: int = TypingCore.digit_key(event, _held)
	if state == State.WIN or state == State.LOSE or state == State.INTRO:
		return
	if not event.is_pressed():
		if pick >= 0 and not hand.is_empty() and _digit_picks(pick):
			_pick_card(pick)                   # an input tool swallowed the press
		return
	var key: int = event.physical_keycode
	if state == State.GIT:
		if event.is_echo() or git_lock > 0.0:
			pass
		elif has_decoy() and key == KEY_DOWN:  # the arrow only: [S] is a letter
			_resolve_conflict(KEY_DOWN)
		elif (key == KEY_LEFT or key == KEY_RIGHT or key == KEY_A or key == KEY_D):
			_resolve_conflict(KEY_LEFT if (key == KEY_LEFT or key == KEY_A) else KEY_RIGHT)
		get_viewport().set_input_as_handled()
		return
	if event.is_echo() and key != KEY_BACKSPACE:
		return
	if state == State.MEMORY:
		_memory_key(key, event.unicode)
		get_viewport().set_input_as_handled()
		return
	if pick >= 0 and not hand.is_empty() and _digit_picks(pick):
		_pick_card(pick)                       # a half typed word stays
		return
	if card_pause > 0.0:
		return                             # the fight stands still: a word half typed waits, nothing counts as a typo
	match key:
		KEY_TAB:
			_cycle_member()
			get_viewport().set_input_as_handled()
		KEY_ENTER, KEY_KP_ENTER:
			if enter_mute <= 0.0:
				_use_skill()
		KEY_BACKSPACE:
			if typed.length() > 0:
				typed = typed.substr(0, typed.length() - 1)
				_relock()
		KEY_SPACE:
			if phone_active:
				_phone_press()
			elif state == State.FINAL_PUSH or _wants_space():
				_type_char(" ")
		KEY_ESCAPE:
			typed = ""
			locked = {}
		_:
			var uni: int = event.unicode
			if uni > 32 and uni < 127:
				var ch: String = String.chr(uni).to_lower()
				_type_char(ch)
	_refresh_typing_label()

## With the cards open: a digit takes a card, unless the fight goes on and the digit is the next letter of a word ("x=1").
func _digit_picks(i: int) -> bool:
	return card_pause > 0.0 or typed.is_empty() or _find_bullet_with_prefix(typed + str(i + 1)).is_empty()


## The locked word goes on with a space ("git rebase -i").
func _wants_space() -> bool:
	return not typed.is_empty() and _bullet_alive(locked) and str(locked["word"]).substr(typed.length()).begins_with(" ")


func _type_char(ch: String) -> void:
	var candidate: String = typed + ch
	# Ưu tiên viên đạn đang khóa
	if not locked.is_empty() and _bullet_alive(locked) and str(locked["word"]).to_lower().begins_with(candidate):
		typed = candidate
	else:
		var found: Dictionary = _find_bullet_with_prefix(candidate)
		if found.is_empty():
			typos += 1
			combo = 0 if typos > int(Perks.add("typo_shield")) else combo   # w9-allies: Hotfix (Anh Duy 3) forgives one typo
			typed = ""
			locked = {}
			GameFX.play_sfx("error", -10.0)
			typing_label.add_theme_color_override("font_color", Color("#E74C3C"))
			_update_boss_ui()
			return
		locked = found
		typed = candidate
	GameFX.play_sfx("typing", -6.0, randf_range(0.9, 1.1))
	typing_label.add_theme_color_override("font_color", Color("#F1C40F"))
	_refresh_bullet_label(locked)
	if typed == str(locked["word"]).to_lower():
		_destroy_bullet(locked, true)
		typed = ""
		locked = {}

func _relock() -> void:
	if typed.is_empty():
		locked = {}
		return
	if not locked.is_empty() and _bullet_alive(locked) and str(locked["word"]).to_lower().begins_with(typed):
		_refresh_bullet_label(locked)
		return
	locked = _find_bullet_with_prefix(typed)

func _bullet_alive(b: Dictionary) -> bool:
	return not b.is_empty() and not b.get("dead", false) and is_instance_valid(b.get("node"))

func _find_bullet_with_prefix(prefix: String) -> Dictionary:
	var pool: Array = bullets.duplicate()
	if not final_bullet.is_empty():
		pool.append(final_bullet)
	return TypingCore.find_prefix(pool, prefix, _bullet_alive)

func _refresh_typing_label() -> void:
	if typed.is_empty():
		typing_label.text = "ĐANG GÕ: _"
	else:
		var rest: String = ""
		if not locked.is_empty() and _bullet_alive(locked):
			rest = str(locked["word"]).substr(typed.length())
		typing_label.text = "ĐANG GÕ: %s▌%s" % [typed.to_upper(), rest.to_lower()]

# ===========================================================================
# VÒNG LẶP
# ===========================================================================
func _process(delta: float) -> void:
	if state != State.WIN:
		var pulse: float = 1.0 + sin(Time.get_ticks_msec() * 0.006) * 0.08
		boss_core.scale = Vector3(pulse, pulse, pulse)
	if arena:
		_layout_arena()
	enter_mute = maxf(0.0, enter_mute - delta)
	match state:
		State.INTRO:
			intro_timer -= delta
			if intro_timer <= 0.0:
				state = State.BATTLE
				GameFX.play_sfx("alarm", -2.0)
		State.BATTLE, State.FINAL_PUSH:
			if card_pause > 0.0:
				_card_pause(delta)
			else:
				_process_battle(delta)
		State.MEMORY:
			_process_memory(delta)
		State.GIT:
			time_left -= delta
			conflict_timer -= delta
			git_lock -= delta
			git_bar.value = conflict_timer / GIT_S * 100.0
			if conflict_timer <= 0.0:
				_resolve_conflict(-1)
			if time_left <= 0.0:
				_lose("DEADLINE 23:59 ĐÃ QUA KHI ĐANG RESOLVE CONFLICT! Cổng nộp đã đóng.")
	_update_clock()

## Clock seconds since the fight started (Dễ's longer shift shows the same clock seconds).
func _elapsed() -> float:
	return (battle_len - time_left) / time_k()

func _update_clock() -> void:
	var elapsed: float = _elapsed()
	var total_sec: int = clock_start() + int(elapsed)
	clock_label.text = "23:%02d:%02d · còn %ds" % [total_sec / 60, total_sec % 60, int(ceil(maxf(0.0, time_left)))]
	if time_left < 15.0:
		var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.015)
		clock_label.modulate = Color(1.0, 0.3 + pulse * 0.3, 0.3)
	else:
		clock_label.modulate = Color.WHITE

func _wave() -> int:
	var elapsed: float = _elapsed()
	if elapsed < 30.0:
		return 1
	if elapsed < 60.0:
		return 2
	return 3

func _process_battle(delta: float) -> void:
	time_left -= delta
	if time_left <= 0.0:
		_lose("DEADLINE 23:59 ĐÃ QUA! Portal đóng cổng nộp, nhóm nhìn nhau khóc... (boss còn %d HP)" % int(boss_hp))
		return

	if not hand.is_empty():
		card_hold -= delta
		if card_hold <= 0.0:
			_pick_card(0)
	if state == State.BATTLE and not phone_active:
		if has_cards() and cards_dealt < CARD_AT.size() and _elapsed() >= CARD_AT[cards_dealt]:
			_deal_cards()
			return
		if not mem_queue.is_empty() and hand.is_empty() and _elapsed() >= MEM_AT[mem_asked]:
			_ask_memory(func() -> void: state = State.BATTLE)
			return

	if has_tokens() and not _token_told and _wave() >= 3:
		_token_told = true
		_log("Chữ viền xanh có ký hiệu (i:=0, null->ptr) là lỗi nặng: gõ trúng thì sát thương x2!")

	# Cooldown & điện thoại
	for m: Dictionary in members:
		m["cd_left"] = maxf(0.0, float(m["cd_left"]) - delta)
	phone_cd = maxf(0.0, phone_cd - delta)
	if phone_active:
		phone_timer -= delta
		phone_label.text = "BẤM LIÊN TỤC [SPACE] %d / %d · còn %.1fs" % [phone_presses, PHONE_PRESSES, maxf(0.0, phone_timer)]
		phone_bar.value = float(phone_presses) / float(PHONE_PRESSES) * 100.0
		if phone_timer <= 0.0:
			_phone_end(false)
	if freeze_timer > 0.0:
		freeze_timer -= delta

	# Spawn đạn
	if state == State.BATTLE and freeze_timer <= 0.0:
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			var w: int = _wave()
			spawn_timer = [1.7, 1.2, 0.85][w - 1] * gap_k() * rng.randf_range(0.85, 1.15)
			_spawn_bullet(w)

	# Di chuyển đạn
	var fall_speed: float = [1.0 / 6.5, 1.0 / 5.0, 1.0 / 3.8][_wave() - 1] / fall_k()
	var h: float = arena.size.y
	var lane_w: float = arena.size.x / float(LANE_COUNT)
	for b: Dictionary in bullets.duplicate():
		if b.get("dead", false):
			continue
		if freeze_timer <= 0.0:
			b["y"] = float(b["y"]) + fall_speed * TypingCore.fall_k(cards, int(b["lane"]), active_idx) * delta
		if TypingCore.self_pops(cards, str(b["word"]), float(b["y"])):
			_unlock(b)
			_destroy_bullet(b, false)
			if state != State.BATTLE and state != State.FINAL_PUSH:
				return                       # that was the boss's last word: the Git phase
			continue
		var node: Control = b["node"]
		if is_instance_valid(node):
			node.position = Vector2(float(b["lane"]) * lane_w + lane_w * 0.5 - node.size.x * 0.5, float(b["y"]) * (h - 40.0))
		if float(b["y"]) >= 1.0:
			_bullet_hits_bottom(b)
			if state == State.LOSE:
				return
	bullets = bullets.filter(func(b: Dictionary) -> bool: return not b.get("dead", false))

	if state == State.FINAL_PUSH and not final_bullet.is_empty():
		var node: Control = final_bullet["node"]
		if is_instance_valid(node):
			node.position = Vector2(arena.size.x * 0.5 - node.size.x * 0.5, h * 0.35)

	_refresh_cards()

func _spawn_bullet(w: int) -> void:
	var pool: Array[String] = WORDS_W1 if w == 1 else (WORDS_W2 if w == 2 else WORDS_W3)
	if w == 3 and rng.randf() < 0.3:
		pool = WORDS_W2
	if w == 3 and has_tokens() and rng.randf() < TOKEN_P:
		pool = TypingCore.TOKENS
	var word: String = pool[rng.randi() % pool.size()]
	# Tránh 2 đạn cùng tiền tố đầu đang sống (khó phân biệt khi gõ)
	for attempt: int in range(4):
		var clash: bool = false
		for b: Dictionary in bullets:
			if not b.get("dead", false) and str(b["word"]).to_lower()[0] == word.to_lower()[0]:
				clash = true
		if not clash:
			break
		word = pool[rng.randi() % pool.size()]
	var lane: int = rng.randi() % LANE_COUNT
	if lane in pair_lanes:                 # Pair programming: the word of the other lane, unless it has its twin already
		for b: Dictionary in bullets:
			if not b.get("dead", false) and int(b["lane"]) in pair_lanes and int(b["lane"]) != lane and TypingCore.twins(bullets, b, pair_lanes, _bullet_alive).is_empty():
				word = str(b["word"])
				break
	var b: Dictionary = {"word": word, "lane": lane, "y": 0.0, "dead": false}
	b["node"] = _make_bullet_node(b)
	bullets.append(b)
	# Boss "phun" đạn
	var tw := create_tween()
	tw.tween_property(boss_root, "scale", Vector3(1.15, 0.9, 1.15), 0.08)
	tw.tween_property(boss_root, "scale", Vector3.ONE, 0.2)

func _make_bullet_node(b: Dictionary) -> Control:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.55, 0.08, 0.1, 0.95)
	sb.border_color = Color("#FF6B6B")
	if TypingCore.is_token(str(b["word"])):    # double damage
		sb.bg_color = Color(0.06, 0.28, 0.4, 0.95)
		sb.border_color = Color("#3FF2FF")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.scroll_active = false
	rt.autowrap_mode = TextServer.AUTOWRAP_OFF
	rt.custom_minimum_size = Vector2(70, 30)
	rt.add_theme_font_size_override("normal_font_size", 22)
	rt.add_theme_font_size_override("bold_font_size", 22)
	rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rt.text = "[b]%s[/b]" % str(b["word"])
	pc.add_child(rt)
	arena.add_child(pc)
	pc.position = Vector2(float(b["lane"]) * (arena.size.x / LANE_COUNT) + 20.0, -40.0)
	b["label"] = rt
	return pc

func _refresh_bullet_label(b: Dictionary) -> void:
	if not _bullet_alive(b):
		return
	var rt: RichTextLabel = b["label"]
	var word: String = str(b["word"])
	var n: int = mini(typed.length(), word.length())
	rt.text = "[color=#2ECC71][b]%s[/b][/color][b]%s[/b]" % [word.substr(0, n), word.substr(n)]

func _destroy_bullet(b: Dictionary, by_typing: bool) -> void:
	if b.get("dead", false):
		return
	var pair: Array[Dictionary] = TypingCore.twins(bullets, b, pair_lanes, _bullet_alive) if by_typing else ([] as Array[Dictionary])
	b["dead"] = true
	var word: String = str(b["word"])
	var dmg: int = TypingCore.damage(word, by_typing, _mult()) * (TypingCore.shape_k(word) if by_typing else 1)
	if by_typing:
		combo += 1
		max_combo = maxi(max_combo, combo)
		words_destroyed += 1
	score += dmg
	boss_hp = maxf(0.0, boss_hp - float(dmg))
	if bool(b.get("final", false)):
		# "git push origin main" submits the project: the push wins whatever HP is left (it used to need enough combo
		# damage, and FINAL_PUSH spawns no more bullets, so a low combo hung the fight until 23:59; fix round S10)
		final_idx += 1
		boss_hp = 0.0 if final_idx >= final_commands().size() else maxf(1.0, boss_max * 0.02)
	GameFX.play_sfx("explode", -8.0, randf_range(0.9, 1.3))
	var node: Control = b["node"]
	if is_instance_valid(node):
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(node, "scale", Vector2(1.6, 1.6), 0.15)
		tw.tween_property(node, "modulate:a", 0.0, 0.15)
		tw.chain().tween_callback(node.queue_free)
	_shake_boss()
	if by_typing:
		GameFX.float_text(self, boss_root.global_position + Vector3(randf_range(-1.0, 1.0), 1.0, 0.0), "-%d" % dmg, Color("#F1C40F"), 44)
		if combo > 0 and combo % 6 == 0:
			GameFX.popup("COMBO %d! x%d SÁT THƯƠNG" % [combo, _mult()], Color("#F39C12"), 30, 0.8)
	_update_boss_ui()
	for t: Dictionary in pair:
		_destroy_bullet(t, false)
	_check_boss_phase()
	if bool(b.get("final", false)) and state == State.FINAL_PUSH:
		_next_final.call_deferred()


## Frees the typing lock when `b` goes without being typed.
func _unlock(b: Dictionary) -> void:
	if is_same(locked, b):
		locked = {}
		typed = ""
		_refresh_typing_label()

func _bullet_hits_bottom(b: Dictionary) -> void:
	b["dead"] = true
	var node: Control = b["node"]
	if is_instance_valid(node):
		node.queue_free()
	_unlock(b)
	var lane: int = int(b["lane"])
	var m: Dictionary = members[lane]
	var target: Dictionary = m
	if m["down"]:
		target = members[active_idx]
	if int(target["shield"]) > 0:
		target["shield"] = int(target["shield"]) - 1
		GameFX.play_sfx("pop", -4.0, 0.7)
		_log("CSS Shield chặn '%s'! (còn %d)" % [str(b["word"]), int(target["shield"])])
		return
	if free_left > 0:
		free_left -= 1
		_log("'%s' rơi trúng %s, nhưng vở ghi của Linh có sẵn cách sửa: lỗi đầu tiên không tính." % [str(b["word"]), target["name"]])
		return
	var dmg: float = [18.0, 22.0, 26.0][_wave() - 1]
	target["hp"] = maxf(0.0, float(target["hp"]) - dmg)
	hits_taken += 1
	combo = 0
	GameFX.play_sfx("hit", -2.0, 0.8)
	GameFX.shake(0.35)
	GameFX.flash(Color("#E74C3C"), 0.25, 0.3)
	_log("'%s' trúng %s: -%d HP!" % [str(b["word"]), target["name"], int(dmg)])
	if float(target["hp"]) <= 0.0 and not target["down"]:
		target["down"] = true
		_log("%s GỤC TRÊN BÀN PHÍM! %s" % [target["name"], "Team còn %d người..." % (LANE_COUNT - _down_count())])
		GameFX.popup("%s GỤC!" % target["name"], Color("#E74C3C"), 32, 1.2)
		var idx: int = members.find(target)
		if idx >= 0 and idx < team_meshes.size():
			var tw := create_tween()
			tw.tween_property(team_meshes[idx], "rotation_degrees:x", -12.0, 0.4)
			if idx < team_people.size():
				CharacterBuilder.play(team_people[idx], "slump")
		if active_idx == idx:
			_cycle_member()
		if _down_count() >= 2:
			_lose("2 THÀNH VIÊN GỤC TRƯỚC GIỜ G! Đồ án không kịp hoàn thành, hẹn kỳ sau bảo vệ lại...")
	_update_boss_ui()

func _down_count() -> int:
	var c: int = 0
	for m: Dictionary in members:
		if m["down"]:
			c += 1
	return c

func _shake_boss() -> void:
	var tween: Tween = create_tween()
	tween.tween_property(boss_root, "position:x", 0.35, 0.05)
	tween.tween_property(boss_root, "position:x", -0.35, 0.05)
	tween.tween_property(boss_root, "position:x", 0.0, 0.05)

# ===========================================================================
# THÀNH VIÊN & SKILL
# ===========================================================================
func _select_member(i: int) -> void:
	if members[i]["down"]:
		GameFX.play_sfx("error", -8.0)
		return
	active_idx = i
	GameFX.play_sfx("tick", -6.0)
	_refresh_cards()

func _cycle_member() -> void:
	for step: int in range(1, LANE_COUNT + 1):
		var i: int = (active_idx + step) % LANE_COUNT
		if not members[i]["down"]:
			active_idx = i
			break
	GameFX.play_sfx("tick", -6.0)
	_refresh_cards()

func _use_skill() -> void:
	var m: Dictionary = members[active_idx]
	if m["down"]:
		return
	if not m["awake"]:
		if phone_active:
			return
		if phone_cd > 0.0:
			_log("Máy bận... thử lại sau %.0fs" % phone_cd)
			return
		_phone_start()
		return
	if float(m["cd_left"]) > 0.0:
		GameFX.play_sfx("error", -10.0)
		_log("%s đang hồi chiêu (%.0fs)" % [m["skill"], float(m["cd_left"])])
		return
	m["cd_left"] = float(m["cd"])
	GameFX.play_sfx("success", -4.0)
	match active_idx:
		0:
			var alive: Array = bullets.filter(func(b: Dictionary) -> bool: return not b.get("dead", false))
			alive.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["y"]) > float(b["y"]))
			var n: int = mini(3, alive.size())
			for i: int in range(n):
				_destroy_bullet(alive[i], false)
			_log("LEADER 'Clean Architecture': refactor bay %d viên đạn thấp nhất!" % n)
			GameFX.flash(Color("#F37021"), 0.25, 0.3)
		1:
			m["shield"] = 3
			_log("FRONTEND bật 'CSS Shield' (flex + z-index 9999): chặn 3 đạn làn mình!")
		2:
			freeze_timer = 2.5
			_log("TESTER ném SRS 300 trang: Boss choáng, đạn đóng băng 2.5s!")
			GameFX.flash(Color("#2ECC71"), 0.2, 0.3)
		3:
			for mm: Dictionary in members:
				if not mm["down"]:
					mm["hp"] = minf(100.0, float(mm["hp"]) + 40.0)
			_log("'git merge' thành công: cả team hồi +40 HP!")
			GameFX.flash(Color("#9B59B6"), 0.25, 0.3)
	_refresh_cards()

func _phone_start() -> void:
	phone_active = true
	phone_presses = 0
	phone_timer = 4.0
	phone_panel.visible = true
	GameFX.play_sfx("ring", -2.0)
	_log("Gọi bạn seen không rep... (bấm liên tục [SPACE] %d lần trong 4s)" % PHONE_PRESSES)

## The Git phase and the council's question end a running call: no answer, no wait.
func _phone_drop() -> void:
	phone_active = false
	phone_panel.visible = false


func _phone_press() -> void:
	phone_presses += 1
	GameFX.play_sfx("tick", -8.0, 1.0 + phone_presses * 0.03)
	if phone_presses >= PHONE_PRESSES:
		_phone_end(true)

func _phone_end(success: bool) -> void:
	phone_active = false
	phone_panel.visible = false
	var m: Dictionary = members[3]
	if success:
		phone_got += 1
	if success and phone_got < phone_calls():
		phone_cd = 4.0
		GameFX.play_sfx("miss", -4.0)
		GameFX.popup("\"Ừ... 5 phút nữa...\" rồi ngủ tiếp!", Color("#9B59B6"), 28, 1.6)
		_log("SEEN KO REP bắt máy rồi... ngủ tiếp. Gọi lại lần nữa sau 4s!")
		sleep_label.text = "zZz (5 phút nữa...)"
	elif success:
		m["awake"] = true
		m["hp"] = 100.0
		GameFX.play_sfx("success")
		GameFX.popup("BẮT MÁY RỒI! 'Hả? Deadline hả?! Để tui merge!'", Color("#9B59B6"), 28, 1.8)
		_log("SEEN KO REP đã tỉnh! Skill 'git merge' (+40 HP team) đã mở.")
		if team_meshes.size() > 3:
			var tw := create_tween()
			tw.tween_property(team_meshes[3], "rotation_degrees:z", 0.0, 0.4)
			tw.parallel().tween_property(team_meshes[3], "position:y", 0.0, 0.4)
			if team_people.size() > 3:
				CharacterBuilder.play(team_people[3], "type")
		if sleep_label:
			sleep_label.text = "tỉnh rồi!"
	else:
		phone_cd = 5.0
		GameFX.play_sfx("error")
		_log("Vẫn seen không rep... (thử lại sau 5s)")
	_refresh_cards()

# ===========================================================================
# PHA GIT CONFLICT & FINAL PUSH
# ===========================================================================
func _check_boss_phase() -> void:
	if state == State.BATTLE and boss_hp <= boss_max * 0.4:
		_start_git_phase()
	elif state == State.FINAL_PUSH and boss_hp <= 0.0:
		_win()

func _start_git_phase() -> void:
	state = State.GIT
	_phone_drop()
	typed = ""
	locked = {}
	_refresh_typing_label()
	for b: Dictionary in bullets:
		b["dead"] = true
		if is_instance_valid(b["node"]):
			b["node"].queue_free()
	bullets.clear()
	_drop_hand()
	var pool: Array = CONFLICT_POOL.duplicate()
	_shuffle(pool)
	conflicts = pool.slice(0, conflict_count())
	if has_decoy():
		conflicts.insert(rng.randi_range(1, conflicts.size() - 1), DECOY_POOL[rng.randi() % DECOY_POOL.size()])
	conflict_idx = 0
	GameFX.play_sfx("alarm")
	GameFX.flash(Color("#E74C3C"), 0.35, 0.4)
	GameFX.popup("CẢ NHÓM PUSH CÙNG LÚC 23:58 → GIT MERGE CONFLICT!", Color("#E74C3C"), 30, 2.0)
	_log("Boss yếu rồi nhưng branch main xung đột! Chọn đúng khối code [←] / [→] trong 8s%s." % (", mồi nhử thì [↓]" if has_decoy() else ""))
	git_panel.visible = true
	git_skip_lbl.visible = has_decoy()
	_show_conflict()

func _show_conflict() -> void:
	var c: Dictionary = conflicts[conflict_idx]
	conflict_timer = GIT_S
	git_lock = GIT_LOCK_S
	git_title.text = "GIT MERGE CONFLICT %d/%d TRÊN MAIN!" % [conflict_idx + 1, conflicts.size()]
	git_desc.text = str(c["hint"])
	git_head_lbl.text = str(c["head"])
	git_theirs_lbl.text = str(c["theirs"])
	git_bar.value = 100.0

func _resolve_conflict(choice: int) -> void:
	var c: Dictionary = conflicts[conflict_idx]
	if choice == int(c["correct"]) and choice == KEY_DOWN:
		conflicts_right += 1
		score += 100
		GameFX.play_sfx("success", -2.0)
		GameFX.popup("TINH MẮT! Hai bên y hệt, có conflict đâu", Color("#2ECC71"), 28, 1.0)
	elif choice == int(c["correct"]):
		conflicts_right += 1
		var dmg: float = boss_max * GIT_SHARE / float(conflict_count())
		boss_hp = maxf(1.0, boss_hp - dmg)
		score += int(dmg)
		GameFX.play_sfx("success", -2.0)
		GameFX.popup("RESOLVE ĐÚNG! Boss -%d HP" % int(dmg), Color("#2ECC71"), 28, 1.0)
		_shake_boss()
	else:
		for m: Dictionary in members:
			if not m["down"]:
				m["hp"] = maxf(1.0, float(m["hp"]) - 25.0)
		GameFX.play_sfx("miss")
		GameFX.shake(0.4)
		GameFX.flash(Color("#E74C3C"), 0.3, 0.3)
		GameFX.popup("MERGE SAI! Build fail, cả team -25 HP" if choice != -1 else "HẾT 8s! Conflict tự merge bừa, cả team -25 HP", Color("#E74C3C"), 26, 1.2)
	_update_boss_ui()
	_refresh_cards()
	conflict_idx += 1
	if conflict_idx >= conflicts.size():
		git_panel.visible = false
		_ask_rest()
	else:
		_show_conflict()


## Questions the clock did not reach before the Git phase are asked before the push.
func _ask_rest() -> void:
	if mem_queue.is_empty():
		_start_final_push()
	else:
		_ask_memory(_ask_rest)


func _start_final_push() -> void:
	state = State.FINAL_PUSH
	spawn_timer = 1.0
	_next_final()


func _next_final() -> void:
	if state != State.FINAL_PUSH or final_idx >= final_commands().size():
		return
	var cmd: String = final_commands()[final_idx]
	var many: bool = final_commands().size() > 1
	GameFX.play_sfx("whoosh")
	GameFX.popup("%s GÕ LỆNH: %s" % ["MAIN SẠCH RỒI!" if final_idx == 0 else "ĐẨY LÊN RỒI! GẮN TAG NỮA:", cmd], Color("#F1C40F"), 30, 2.5)
	_log("GÕ NGUYÊN CÂU LỆNH '%s' (có dấu cách) để nộp đồ án!%s" % [cmd, " (%d/%d)" % [final_idx + 1, final_commands().size()] if many else ""])
	hint_label.text = "Gõ '%s' (có dấu cách)" % cmd
	final_bullet = {"word": cmd, "lane": 0, "y": 0.35, "dead": false}
	var pc: Control = _make_bullet_node(final_bullet)
	var sb: StyleBoxFlat = pc.get_theme_stylebox("panel").duplicate()
	sb.bg_color = Color(0.05, 0.3, 0.12, 0.96)
	sb.border_color = Color("#2ECC71")
	pc.add_theme_stylebox_override("panel", sb)
	final_bullet["node"] = pc
	# Gõ xong câu lệnh cuối = thắng
	final_bullet["final"] = true


# ===========================================================================
# LEVEL 2: THE CARDS
# ===========================================================================
func _deal_cards() -> void:
	if not hand.is_empty():
		_pick_card(0)
	cards_dealt += 1
	hand = TypingCore.deal_cards(3, cards, rng)
	card_pause = card_pause_s()
	card_hold = CARD_HOLD_S
	for i: int in card_labels.size():
		var on: bool = i < hand.size()
		(card_labels[i].get_parent() as Control).visible = on
		if on:
			var c: Dictionary = TypingCore.CARDS[hand[i]]
			card_labels[i].text = "[%d] %s\n%s" % [i + 1, String(c["name"]), String(c["desc"])]
	_show_front(card_panel, true)
	GameFX.play_sfx("whoosh", -2.0)


func _card_pause(delta: float) -> void:
	card_pause -= delta
	if card_pause > 0.0:
		return
	_show_front(card_panel, false)
	if not hand.is_empty():
		var bits: PackedStringArray = []
		for i: int in hand.size():
			bits.append("[%d] %s" % [i + 1, String(TypingCore.CARDS[hand[i]]["name"])])
		hint_label.text = "CHỌN NHANH: " + " · ".join(bits)
		hint_label.add_theme_color_override("font_color", GameFX.FPT_YELLOW)


## The cards and the council's question take the place of the typing panel.
func _show_front(panel: Control, on: bool) -> void:
	panel.visible = on
	typing_panel.visible = not on


func _drop_hand() -> void:
	hand.clear()
	card_pause = 0.0
	_show_front(card_panel, false)
	hint_label.text = T_HINT
	hint_label.add_theme_color_override("font_color", Color("#BDC3C7"))


func _pick_card(i: int) -> void:
	if i < 0 or i >= hand.size():
		return
	var id: String = hand[i]
	cards.append(id)
	_drop_hand()
	match id:
		"extension":
			battle_len += TypingCore.EXTENSION_S * time_k()
			time_left += TypingCore.EXTENSION_S * time_k()
		"pair":
			pair_lanes.assign([active_idx, active_idx + 1 if active_idx < LANE_COUNT - 1 else active_idx - 1])
	var c: Dictionary = TypingCore.CARDS[id]
	GameFX.play_sfx("success", -4.0)
	GameFX.popup("%s: %s" % [String(c["name"]).to_upper(), String(c["desc"])], GameFX.FPT_YELLOW, 28, 1.3)
	_log("Nâng cấp '%s': %s." % [String(c["name"]), String(c["desc"])])


# ===========================================================================
# LEVEL 5: THE COUNCIL'S QUESTIONS
# ===========================================================================
## A word shown for mem_show_s(), then typed from memory; `after` runs when it is answered. The clock keeps running.
func _ask_memory(after: Callable) -> void:
	mem = mem_queue.pop_front()
	mem_asked += 1
	_after_mem = after
	state = State.MEMORY
	_phone_drop()
	mem_t = mem_show_s()
	mem_shown = true
	mem_typed = ""
	mem_ask.text = "HỘI ĐỒNG: \"%s\"\nNhớ kỹ đáp án, chữ sắp biến mất." % String(mem["ask"])
	mem_word.text = String(mem["word"])
	_show_front(mem_panel, true)
	GameFX.play_sfx("beep", -2.0)


func _process_memory(delta: float) -> void:
	time_left -= delta
	mem_t -= delta
	mem_bar.value = mem_t / (mem_show_s() if mem_shown else MEM_ANSWER_S) * 100.0
	if time_left <= 0.0:
		_lose("DEADLINE 23:59 ĐÃ QUA KHI ĐANG TRẢ LỜI HỘI ĐỒNG! Cổng nộp đã đóng.")
		return
	if mem_t > 0.0:
		return
	if mem_shown:
		mem_shown = false
		mem_t = MEM_ANSWER_S
		mem_ask.text = "HỘI ĐỒNG: \"%s\"\nGõ lại đáp án, gõ đúng là tự nộp." % String(mem["ask"])
		_show_mem_typed()
	else:
		_answer(false)


func _show_mem_typed() -> void:
	mem_word.text = mem_typed + "_"


func _memory_key(key: int, uni: int) -> void:
	if mem_shown:
		return
	if key == KEY_BACKSPACE:
		mem_typed = mem_typed.left(-1)
	elif key == KEY_ENTER or key == KEY_KP_ENTER:
		_answer(mem_typed == String(mem["word"]))
		return
	elif uni > 32 and uni < 127 and mem_typed.length() < 24:
		mem_typed += String.chr(uni).to_lower()
		GameFX.play_sfx("typing", -6.0, randf_range(0.9, 1.1))
		if mem_typed == String(mem["word"]):
			_answer(true)
			return
	else:
		return
	_show_mem_typed()


func _answer(right: bool) -> void:
	enter_mute = ENTER_MUTE_S
	_show_front(mem_panel, false)
	if right:
		mem_right += 1
		score += MEM_PTS
		boss_hp = maxf(1.0, boss_hp - boss_max * MEM_SHARE)
		GameFX.play_sfx("success")
		GameFX.popup("HỘI ĐỒNG GẬT GÙ! +%d điểm" % MEM_PTS, Color("#2ECC71"), 28, 1.1)
		_shake_boss()
	else:
		for m: Dictionary in members:
			if not m["down"]:
				m["hp"] = maxf(1.0, float(m["hp"]) - MEM_HURT)
		combo = 0
		GameFX.play_sfx("miss")
		GameFX.shake(0.4)
		GameFX.popup("SAI RỒI! Đáp án là %s. Cả team -%d HP" % [String(mem["word"]), int(MEM_HURT)], Color("#E74C3C"), 26, 1.4)
	mem = {}
	_update_boss_ui()
	_refresh_cards()
	var after: Callable = _after_mem
	_after_mem = Callable()
	after.call()
	_check_boss_phase()

func _win() -> void:
	if state == State.WIN:
		return
	state = State.WIN
	StageManager.typing_mode = false
	_hide_panels()
	GameFX.flash(Color.WHITE, 0.8, 0.6)
	GameFX.play_sfx("res://assets/audio/victory_fanfare.wav", 3.0)
	GameFX.slow_motion(0.35, 1.0)
	# Pháo hoa
	for i: int in range(5):
		var fw := CPUParticles3D.new()
		fw.one_shot = true
		fw.amount = 60
		fw.lifetime = 1.4
		fw.explosiveness = 1.0
		fw.spread = 180.0
		fw.initial_velocity_min = 4.0
		fw.initial_velocity_max = 8.0
		fw.gravity = Vector3(0, -3.0, 0)
		fw.scale_amount_min = 0.2
		fw.scale_amount_max = 0.5
		var sm := SphereMesh.new()
		sm.radius = 0.1
		sm.height = 0.2
		var mat := StandardMaterial3D.new()
		mat.albedo_color = [Color("#F37021"), Color("#F1C40F"), Color("#2ECC71"), Color("#3498DB"), Color("#E84393")][i]
		mat.emission_enabled = true
		mat.emission = mat.albedo_color * 2.0
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.material = mat
		fw.mesh = sm
		fw.position = Vector3(-4.0 + i * 2.0, 2.0 + randf() * 0.7, -3.0)
		$Arena.add_child(fw)
		_fireworks.append(fw)
		fw.emitting = true
	var tw := create_tween()
	tw.tween_property(boss_root, "scale", Vector3(0.01, 0.01, 0.01), 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(_show_win_modal)


func time_bonus_now() -> int:
	return int(maxf(0.0, time_left) / time_k() * 15.0)


func _show_win_modal() -> void:
	if state != State.WIN:
		return
	var time_bonus: int = time_bonus_now()
	score += time_bonus
	var th: Vector3 = rank_thresholds()
	var rank: String = GameFX.rank_for(float(score), th.x, th.y, th.z)
	var done_sec: int = clock_start() + int(_elapsed())
	var next_need: String = ""
	var i: int = StageShell.LETTERS.find(rank)
	if i > 0:
		next_need = "%d điểm" % int([th.x, th.x, th.y, th.z][i])
	StageShell.finish(StageManager.StageID.STAGE_6_CAPSTONE, {"won": true, "rank": rank, "score": score, "host": self,
		"title": "Đồ án Capstone · cấp %d" % StageShell.level(),
		"detail": "words=%d maxcombo=%d typos=%d hits=%d conflicts=%d/%d memory=%d/%d cards=%s" % [words_destroyed, max_combo, typos, hits_taken, conflicts_right, conflicts.size(), mem_right, question_count(), ",".join(cards)],
		"lines": [["Nộp lúc", "23:%02d:%02d" % [done_sec / 60, done_sec % 60], ""],
			["Điểm", "%d (thưởng thời gian +%d)" % [score, time_bonus], next_need],
			["Đạn lỗi bắn hạ", "%d · combo cao nhất %d" % [words_destroyed, max_combo], ""],
			["Gõ sai", "%d lần · trúng %d đạn" % [typos, hits_taken], ""],
			["Git conflict đúng", "%d/%d%s" % [conflicts_right, conflicts.size(), " · trả lời hội đồng %d/%d" % [mem_right, question_count()] if question_count() > 0 else ""], ""],
			["Bạn seen không rep", "đã tỉnh và merge" if members[3]["awake"] else "ngủ tới sáng", ""]],
		"next": func() -> void: StageManager.change_stage(StageManager.StageID.STAGE_EXTRA_EOS)})

func _hide_panels() -> void:
	_drop_hand()
	for p: Control in [git_panel, phone_panel, mem_panel]:
		p.visible = false
	typing_panel.visible = true


func _lose(reason: String) -> void:
	if state == State.LOSE or state == State.WIN:
		return
	state = State.LOSE
	StageManager.typing_mode = false
	_hide_panels()
	GameFX.play_sfx("res://assets/audio/absent_gameover.wav", 2.0)
	StageShell.finish(StageManager.StageID.STAGE_6_CAPSTONE, {"won": false, "score": score, "host": self,
		"title": "Đồ án Capstone · cấp %d" % StageShell.level(), "detail": reason, "tip": reason,
		"lines": [["Boss còn", "%d%% HP" % int(boss_hp / boss_max * 100.0), ""],
			["Đạn lỗi bắn hạ", "%d · combo cao nhất %d" % [words_destroyed, max_combo], ""]]})

## Tools (tools/shots): the fight again at level n, from a fixed seed; `at_s` jumps the clock (30: the cards, 20: a question).
func restart_at(n: int, at_s: float = 0.0, sd: int = 5) -> void:
	StageShell.force_level = n
	rng.seed = sd
	start_session()
	intro_timer = 0.0
	time_left -= at_s * time_k()


## Tools (tools/shots): "tokens" wave 3 with symbol tokens in the air, "card" the level 5 result card.
func shot_pose(what: String) -> void:
	if what == "tokens":
		restart_at(3, 62.0)
		state = State.BATTLE
		cards_dealt = CARD_AT.size()
		for i: int in 4:
			var b: Dictionary = {"word": ["null->ptr", "git rebase -i", "deadlock", "i:=0"][i], "lane": i, "y": 0.05 + 0.1 * i, "dead": false}
			b["node"] = _make_bullet_node(b)
			bullets.append(b)
		return
	restart_at(5, 60.0)
	score = 2650
	max_combo = 24
	conflicts.assign(CONFLICT_POOL.slice(0, 4))
	conflicts_right = 4
	mem_right = 2
	state = State.WIN
	_show_win_modal()
