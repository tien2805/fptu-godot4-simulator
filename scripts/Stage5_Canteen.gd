# File: res://scripts/Stage5_Canteen.gd
# MÀN 5: CA PHỤ CĂN TIN & CÓC MART 24H (spec 2026-11-17-waves-8-9-master-design.md 8.5; Wave 11, stream stages2)
#   Phase 1, the shift: an order board with up to three open tickets, each with its own clock. [1] [2] [3] picks a ticket,
#     [E] takes its tray at the counter (nothing picked: the most urgent one), [E] at the numbered table hands it over.
#     The tray is fair: it tips only from the player's own speed (tilt_rate) and from bumps. Running tips it, [Shift]
#     (a careful walk) holds it, standing levels it, [Space] (stop and brace) levels it fast. Full tilt = a spill.
#     A walker about to set off looks where they are going and a floor arrow shows it (tell_s()) before the first step.
#     Every ticket served without a spill, a wrong tray or a lost ticket in between pays a bigger tip (chain).
#   Phase 2, Cóc Mart 24h: the keyboard shop: fill energy and spirit inside the budget. In a class what the lunch budget
#     buys goes home for real: Quái Thú and Bánh bao go into the bag (Buffs.bag_add; refused when it is full).
# The five levels (LEVELS; the rules add up; free play is level 1):
#   1 three tickets, 60 s   2 four tickets, a soup bowl that tips twice as fast   3 notes ("không hành"): the right tray
#   of three at the counter   4 rush hour: 50 % more walkers, two trays stacked   5 Mr.T's table: his ticket has 20 s and
#   may not be lost; the shop has 50k and exactly two solutions.
# Dễ (Difficulty.pick): more time and patience, a slower tilt, a lighter bump, a longer tell, one more ticket to lose.
# Linh's perk (StageShell.free_misses()): the first spill keeps the chain, or the first lost ticket is not counted.
# The result goes through StageShell.finish (the story's rank card); the .tscn card is never shown. shell_retry() starts
#   the shift again in place. Bots: `bot` replaces the keys (tests/support/stage5_bot.gd).
class_name Stage5_Canteen
extends Node3D

@onready var mission_panel: PanelContainer = $HUD/MissionPanel
@onready var mission_label: Label = $HUD/MissionPanel/MissionLabel
@onready var balance_panel: PanelContainer = $HUD/BalancePanel
@onready var balance_vbox: VBoxContainer = $HUD/BalancePanel/VBox
@onready var balance_title: Label = $HUD/BalancePanel/VBox/Label
@onready var balance_bar: ProgressBar = $HUD/BalancePanel/VBox/BalanceBar
@onready var balance_hbox: HBoxContainer = $HUD/BalancePanel/VBox/HBox

@onready var shop_panel: PanelContainer = $HUD/CenterModals/SevenElevenModal
@onready var shop_vbox: VBoxContainer = $HUD/CenterModals/SevenElevenModal/Margin/VBox
@onready var shop_title: Label = $HUD/CenterModals/SevenElevenModal/Margin/VBox/Title
@onready var buy_noodles_btn: Button = $HUD/CenterModals/SevenElevenModal/Margin/VBox/BuyNoodlesButton
@onready var buy_drink_btn: Button = $HUD/CenterModals/SevenElevenModal/Margin/VBox/BuyDrinkButton
@onready var finish_shop_btn: Button = $HUD/CenterModals/SevenElevenModal/Margin/VBox/FinishButton

@onready var modal_overlay: ColorRect = $HUD/ModalOverlay

@onready var se_sign_mesh: MeshInstance3D = $CanteenHall/SevenElevenSign
@onready var hall: Node3D = $CanteenHall
@onready var camera: Camera3D = $Camera3D
@onready var hud: CanvasLayer = $HUD

enum Phase { SERVE, TO_SHOP, SHOP, DONE }
enum Ticket { WAIT, OPEN, DONE, LOST }

const COUNTER_FRONT: Vector3 = Vector3(-8.0, 0.0, -5.6)
const SHOP_FRONT: Vector3 = Vector3(8.0, 0.0, -5.4)
const PLAYER_START: Vector3 = Vector3(-3.0, 0.0, -3.5)
const COUNTER_M: float = 2.8
const TABLE_M: float = 2.4
const SHOP_M: float = 3.0
const WALK_SPEED: float = 3.4
const WALK_SPEED_FREE: float = 4.6
const CAREFUL_K: float = 0.5             # [Shift]: this much of the carrying speed
const HALL_HALF: Vector2 = Vector2(14.5, 11.0)
const BOARD_MAX: int = 3                 # tickets open at once
const OPEN_S: float = 0.8                # a closed ticket's place on the board stays empty this long
const CAM_ASIDE: float = 1.8             # m
const HOLD_S: float = 4.0                # the shift's clocks wait for the first key, this long at most

## The five levels. tickets, time (s), walkers, soup (the soup ticket is in), notes (tickets with a note), stack (trays
## carried at once), vip (Mr.T), patience (the first three tickets' clocks, s), next_patience (every later ticket's).
const LEVELS: Array[Dictionary] = [
	{"tickets": 3, "time": 60.0, "walkers": 14, "soup": false, "notes": 0, "stack": 1, "vip": false,
		"patience": [15.5, 23.0, 31.0], "next_patience": 30.0},
	{"tickets": 4, "time": 72.0, "walkers": 14, "soup": true, "notes": 0, "stack": 1, "vip": false,
		"patience": [25.0, 37.0, 51.0], "next_patience": 38.0},
	{"tickets": 4, "time": 76.0, "walkers": 14, "soup": true, "notes": 3, "stack": 1, "vip": false,
		"patience": [28.0, 43.0, 57.0], "next_patience": 42.0},
	{"tickets": 5, "time": 96.0, "walkers": 21, "soup": true, "notes": 3, "stack": 2, "vip": false,
		"patience": [45.0, 66.0, 88.0], "next_patience": 66.0},
	{"tickets": 5, "time": 90.0, "walkers": 21, "soup": true, "notes": 3, "stack": 2, "vip": true,
		"patience": [42.0, 57.0, 77.0], "next_patience": 59.0},
]
const VIP_S: float = 20.0
const VIP_AT: int = 3                    # Mr.T's place in the queue: he sits down when the first ticket closes
const VIP_CUT_S: float = 0.7
const RUSH_WALKERS: int = 5              # the bell after the second delivery sends this many more

## The tray. Tilt runs from 0 to +-100 (a spill).
const SWAY: float = 28.0                 # /s at full carrying speed
const CALM: float = 0.55                 # share of full speed the tray still holds at
const LEVEL_STILL: float = 40.0          # /s standing
const LEVEL_BRACE: float = 70.0          # /s standing with [Space]
const SOUP_K: float = 2.0
const STACK_K: float = 1.5
const BUMP: float = 52.0
const BUMP_R: float = 0.75
const TELL_S: float = 0.4

## A spill is mopped up on the spot: the player stands that long.
const MOP_S: float = 1.6
const EASY_MOP_S: float = 0.6
const EASY_TIME_K: float = 1.25
const EASY_PATIENCE_K: float = 1.45
const EASY_SWAY_K: float = 0.7
const EASY_BUMP: float = 22.0
const EASY_TELL_S: float = 0.6
const EASY_SHOP_K: float = 1.4

const PTS_ORDER: int = 300
const TIP_STEP: int = 40                 # tip = TIP_STEP x chain + up to TIP_FAST for the time left on the ticket
const TIP_FAST: int = 60
const VIP_TIP_K: int = 2
const PTS_CLEAN: int = 200               # no spill in the whole shift, less PTS_SPILL for each
const PTS_SPILL: int = 100
## S / A / B of every level, from the bots of tests/sim_stage5_canteen.gd (S: the clean bot's median).
const RANKS: Array[Vector3] = [Vector3(1500, 1250, 950), Vector3(1900, 1600, 1250), Vector3(1900, 1600, 1250),
	Vector3(2300, 1950, 1500), Vector3(2300, 1950, 1500)]

## The dishes a ticket can ask for: food, the table's number, who waits there, the tray's look, soup.
const ORDERS: Array[Dictionary] = [
	{"food": "Cơm tấm sườn trứng", "no": 2, "friend": "Minh 'ăn chực'", "kind": "com", "soup": false},
	{"food": "Mì xào bò", "no": 3, "friend": "Hằng 'deadline'", "kind": "com", "soup": false},
	{"food": "Bánh mì ốp la", "no": 5, "friend": "Vy 'lớp trưởng'", "kind": "com", "soup": false},
	{"food": "Cơm chiên dương châu", "no": 6, "friend": "Nam 'lớp bên'", "kind": "com", "soup": false},
	{"food": "Bún bò", "no": 4, "friend": "Tuấn 'thức khuya'", "kind": "bun", "soup": true},
]
const VIP_ORDER: Dictionary = {"food": "Cơm gà xối mỡ", "no": 1, "friend": "Thầy T", "kind": "com", "soup": false}
## Table number -> the design position (table_spots gives where it really stands).
const TABLES: Dictionary = {1: Vector3(-10.0, 0.0, 0.0), 2: Vector3(10.0, 0.0, 5.0), 3: Vector3(-10.0, 0.0, 5.0),
	4: Vector3(4.0, 0.0, 10.0), 5: Vector3(-4.0, 0.0, 10.0), 6: Vector3(10.0, 0.0, 0.0)}
## A note is one of these to leave out; each of the three trays lacks exactly one of the three it is drawn from.
const TOPPINGS: Array[String] = ["hành", "ớt", "rau thơm", "tương", "đồ chua"]
const CROWDS: Array[Vector3] = [Vector3(0.0, 0.0, 3.0), Vector3(6.5, 0.0, 2.5), Vector3(-6.0, 0.0, 8.0)]

const T_START: String = "[WASD] đi · giữ [Shift] đi chậm cho khay khỏi nghiêng · [E] lấy khay / giao bàn · [1] [2] [3] chọn phiếu"
const T_TAKEN: String = "Đã lấy %s cho bàn %d: đi xuống, %s, %s.%s%s"
const T_COUNTER: String = "Tới quầy cô Ba (bên trái) bấm [E] lấy khay cho phiếu đang chọn."
const T_NO_TICKET: String = "Phiếu nào cũng có khay rồi, đem ra bàn đi!"
const T_HANDS: String = "Tay hết chỗ bưng rồi, đi giao đã!"
const T_CHOICE: String = "Bàn %d dặn KHÔNG %s. Bấm [1] [2] [3] lấy đúng khay:\n%s"
const T_WRONG: String = "%s: \"Tui dặn KHÔNG %s mà!\" Khay bị trả, quay lại quầy lấy khay đúng."
const T_LOST: String = "%s đợi lâu quá, bỏ đi ăn chỗ khác rồi. Mất phiếu bàn %d."
const T_FREE: String = "Vở ghi của Linh: lỗi đầu tiên không tính."
const T_BAG_IN: String = "Bỏ vào túi: %s"
const T_BAG_LEFT: String = "túi đầy, %d món ăn luôn tại quầy"

# Giá được cân để: 30k có đúng 2 giỏ đạt (Quái Thú không nằm trong đó), 40k thoải mái hơn, 50k đủ tiền Quái Thú.
const SHOP_ITEMS: Array = [
	# W7: no emoji icons (the UI rule: plain labels)
	{"id": "indomie", "name": "Mì trộn Inđômì", "price": 10, "energy": 30, "sanity": 0},
	{"id": "banh_bao", "name": "Bánh bao trứng cút", "price": 8, "energy": 20, "sanity": 0},
	{"id": "xucxich", "name": "Xúc xích nướng", "price": 5, "energy": 10, "sanity": 0},
	{"id": "monster", "name": "Tăng lực Quái Thú", "price": 18, "energy": 0, "sanity": 40},
	{"id": "sting", "name": "Chích Dâu", "price": 7, "energy": 0, "sanity": 20},
	{"id": "tra", "name": "Trà xanh Âm Độ", "price": 5, "energy": 0, "sanity": 10},
	{"id": "coffee", "name": "Cà phê lon", "price": 10, "energy": -5, "sanity": 30},
	{"id": "keo", "name": "Kẹo cao su", "price": 2, "energy": 4, "sanity": 0}
]
## Shop item -> the 12.1 dish that goes into the bag (only the two the bag takes, ShopData "carry").
const BAG_DISH: Dictionary = {"monster": "quai_thu", "banh_bao": "banh_bao"}
const BASKET_MAX: int = 6
const TARGET_ENERGY: int = 50
const TARGET_SANITY: int = 30
const SHOP_TIME: float = 35.0
## Level 5's puzzle: exactly two baskets reach it (3 mì + 2 cà phê, 50k; 2 mì + bánh bao + 3 Chích Dâu, 49k).
const HARD_SHOP: Dictionary = {"budget": 50, "energy": 80, "sanity": 60, "time": 45.0}

var phase: int = Phase.SERVE
var time_left: float = 60.0
var is_stage_ended: bool = false
var has_won: bool = false
var rng := RandomNumberGenerator.new()
## Where every table really stands, after dodging the campus columns: design position -> position.
var table_spots: Dictionary = {}
var _table_list: Array[Vector3] = []

# Phase 1
var player: CharacterBody3D
var player_visual: Node3D
var tray_mesh: Node3D
var queue: Array[Dictionary] = []        # every ticket of the shift, in order
var board: Array[Dictionary] = []        # the open ones, in the board's order ([1] [2] [3])
var carry: Array[Dictionary] = []        # {"t": ticket, "ok": the right tray, "node"}
var picked: Dictionary = {}              # the ticket chosen with [1] [2] [3] ({} = the most urgent)
var choice: Dictionary = {}              # the three trays on the counter: {"t", "opts", "right"}
var tilt: float = 0.0
var bump_cooldown: float = 0.0
var tray_shake: float = 0.0
var chain: int = 0
var best_chain: int = 0
var tips: int = 0
var orders_done: int = 0
var lost: int = 0
var wrongs: int = 0
var spills: int = 0
var bumps: int = 0
var free_left: int = 0
var score_phase1: int = 0
var npcs: Array[Dictionary] = []
var friends: Dictionary = {}             # table number -> {"root", "person", "label"}
var hold: float = 0.0
var _open_t: float = 0.0
var _cut_t: float = 0.0
var _rushed: bool = false
var _puddles: Array[Node3D] = []
var _choice_nodes: Array[Node3D] = []
var _choice_labels: Array[Label3D] = []
var _arrow_mesh: ArrayMesh
var way_arrow: MeshInstance3D            # at the player's feet: to the table of the tray carried
var _cam_side: float = 1.0
var _back: float = 0.0                   # the indoor camera steps back while a tray is carried (0 to 1)
var _shown_s: int = -1
var _bracing: bool = false
var _mop_t: float = 0.0                 # still mopping up a spill
var _cam_ray: PhysicsRayQueryParameters3D
var _held: Array[int] = []               # the digits down now (TypingCore.digit_key)
var _warned: bool = false                # the red zone's beep was given
## A bot's keys instead of the keyboard: {"dir": Vector3, "careful": bool, "brace": bool} ({} = the keyboard).
var bot: Dictionary = {}

# HUD
var prompt_label: Label
var prompt_panel: PanelContainer
var balance_hint: Label
var board_panel: PanelContainer
var board_rows: Array[Dictionary] = []

# Phase 2
var budget: int = 40
var target_energy: int = TARGET_ENERGY
var target_sanity: int = TARGET_SANITY
var shop_len: float = SHOP_TIME
var bagged: Array[String] = []           # the dishes the bag took
var bag_refused: int = 0
var basket: Array[Dictionary] = []
var basket_list: VBoxContainer
var totals_label: Label
var pay_btn: Button
var shop_timer_bar: ProgressBar
var _shop_body: VBoxContainer
# Điều khiển cửa hàng bằng bàn phím (Slay the Spire style): lưới 4x2, Enter thêm, Backspace bỏ, Tab sang giỏ, Space trả tiền
var shop_cards: Array[PanelContainer] = []
var shop_focus_idx: int = 0
var shop_focus_zone: int = 0 # 0 = kệ hàng, 1 = giỏ
var basket_focus_idx: int = 0
var basket_buttons: Array[Button] = []


# ===========================================================================
# THE RULES (static: the tests and the bots read the same numbers)
# ===========================================================================
static func level_data() -> Dictionary:
	return LEVELS[StageShell.level() - 1]


static func tickets() -> int:
	return int(level_data()["tickets"])


static func serve_time() -> float:
	var t: float = float(level_data()["time"])
	return float(Difficulty.pick(t, t * EASY_TIME_K))


static func walkers() -> int:
	return int(level_data()["walkers"])


static func stack_max() -> int:
	return int(level_data()["stack"])


## The clock of the i-th ticket of the shift (Mr.T: VIP_S).
static func patience(i: int, vip: bool = false) -> float:
	var d: Dictionary = level_data()
	var first: Array = d["patience"]
	var s: float = VIP_S if vip else (float(first[i]) if i < first.size() else float(d["next_patience"]))
	return float(Difficulty.pick(s, s * EASY_PATIENCE_K))


## Tickets that may run out before the shift is failed (Mr.T's never may).
static func lost_allowed() -> int:
	return int(Difficulty.pick(1, 2))


static func tell_s() -> float:
	return float(Difficulty.pick(TELL_S, EASY_TELL_S))


static func bump_tilt() -> float:
	return float(Difficulty.pick(BUMP, EASY_BUMP))


static func shop_time() -> float:
	var s: float = float(HARD_SHOP["time"]) if StageShell.level() >= 5 else SHOP_TIME
	return float(Difficulty.pick(s, s * EASY_SHOP_K))


## How fast the tray tips (> 0) or levels (< 0), in tilt points a second. `speed_k` is the player's speed as a share of the
## carrying speed, `load_k` the load factor (load_factor). Only the player's own speed counts: standing always levels.
static func tilt_rate(speed_k: float, load_k: float, brace: bool = false) -> float:
	if speed_k > CALM:
		return float(Difficulty.pick(SWAY, SWAY * EASY_SWAY_K)) * load_k * clampf((speed_k - CALM) / (1.0 - CALM), 0.0, 1.0)
	if speed_k < 0.07:
		return -(LEVEL_BRACE if brace else LEVEL_STILL)
	return -LEVEL_STILL * (1.0 - speed_k / CALM)


## Soup tips twice as fast, a second tray on top half as fast again.
static func load_factor(trays: int, soup: bool) -> float:
	return (SOUP_K if soup else 1.0) * (STACK_K if trays > 1 else 1.0)


## The tip of a delivery: grows with the chain and with the time left on the ticket.
static func tip_for(chain_n: int, left_k: float, vip: bool) -> int:
	return (TIP_STEP * chain_n + int(TIP_FAST * clampf(left_k, 0.0, 1.0))) * (VIP_TIP_K if vip else 1)


## S / A / B score of the level.
static func rank_thresholds() -> Vector3:
	return RANKS[StageShell.level() - 1]


class ShopCard extends PanelContainer:
	var item: Dictionary
	var stage: Node
	func _get_drag_data(_at: Vector2) -> Variant:
		var prev := Label.new()
		prev.text = String(item["name"])
		prev.add_theme_font_size_override("font_size", 20)
		prev.add_theme_color_override("font_color", Color("#F1C40F"))
		set_drag_preview(prev)
		return item
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and ev.double_click:
			stage.call("add_to_basket", item)
			accept_event()

class BasketDrop extends PanelContainer:
	var stage: Node
	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("price")
	func _drop_data(_at: Vector2, data: Variant) -> void:
		stage.call("add_to_basket", data)

func _ready() -> void:
	if ResourceLoader.exists("res://scripts/audio/MixBus.gd"): load("res://scripts/audio/MixBus.gd").call("room_reverb", self)   # W11 sound3
	modal_overlay.visible = false
	shop_panel.visible = false
	rng.randomize()
	_apply_7eleven_sign()
	_build_hall()
	_build_player()
	_build_friends()
	_build_hud()
	GameFX.upgrade_scene_visuals(self, "midday_open")
	GameFX.music_play("stage5_canteen", 0.35)
	start_session()


## A shift from the start, in place: the hall, the player and the people at the tables stay built.
func start_session() -> void:
	is_stage_ended = false
	has_won = false
	phase = Phase.SERVE
	time_left = serve_time()
	hold = HOLD_S
	free_left = StageShell.free_misses()
	for e: Dictionary in carry:
		_free_node(e.get("node"))
	carry.clear()
	picked = {}
	_close_choice()
	for p: Node3D in _puddles:
		_free_node(p)
	_puddles.clear()
	tilt = 0.0
	bump_cooldown = 0.0
	tray_shake = 0.0
	_back = 0.0
	way_arrow.visible = false
	chain = 0
	best_chain = 0
	tips = 0
	orders_done = 0
	lost = 0
	wrongs = 0
	spills = 0
	bumps = 0
	score_phase1 = 0
	_open_t = 0.0
	_cut_t = 0.0
	_mop_t = 0.0
	_rushed = false
	basket.clear()
	bagged.clear()
	bag_refused = 0
	bot = {}
	player.position = PLAYER_START
	player.velocity = Vector3.ZERO
	CharacterBuilder.stop_clip(player_visual)
	for f: Dictionary in friends.values():
		(f["root"] as Node3D).visible = false
	while npcs.size() > walkers():
		_free_walker(npcs.pop_back())
	for n: Dictionary in npcs:
		_place_walker(n)
	_add_walkers(walkers() - npcs.size())
	_deal_tickets()
	for i: int in BOARD_MAX:
		_open_next()
	shop_panel.visible = false
	board_panel.visible = true
	balance_panel.visible = true
	balance_hint.text = "Chưa cầm khay"
	mission_label.add_theme_color_override("font_color", GameFX.FPT_YELLOW)
	_shown_s = -1
	_refresh_mission()
	_say(T_START, GameFX.FPT_YELLOW)


## StageShell's retry ([R] / THỬ LẠI): the shift again in place, no reload of the campus.
func shell_retry() -> void:
	start_session()


func _free_node(n: Variant) -> void:
	if is_instance_valid(n):
		(n as Node).queue_free()

# ===========================================================================
# 3D
# ===========================================================================
func _apply_7eleven_sign() -> void:
	var path: String = "res://assets/textures/coc_mart_sign.png"
	if FileAccess.file_exists(path):
		var img: Image = GameFX.load_image_any(path)
		if img:
			var tex: ImageTexture = ImageTexture.create_from_image(img)
			var qm := QuadMesh.new()
			qm.size = Vector2(6.0, 1.0)
			se_sign_mesh.mesh = qm
			var mat := StandardMaterial3D.new()
			mat.albedo_texture = tex
			mat.emission_enabled = true
			mat.emission_texture = tex
			mat.emission_energy_multiplier = 0.6
			se_sign_mesh.material_override = mat

func _build_hall() -> void:
	# Sàn có va chạm + tường bao
	var floor_body := StaticBody3D.new()
	var fc := CollisionShape3D.new()
	var fb := BoxShape3D.new()
	fb.size = Vector3(34.0, 0.4, 28.0)
	fc.shape = fb
	floor_body.add_child(fc)
	floor_body.position = Vector3(0.0, -0.12, 0.0)
	hall.add_child(floor_body)

	# CAMPUS THẬT: căn tin = tầng trệt MỞ của cánh trước (module 3 + 4, trụ link giữa thành cột lớn),
	# hiên ăn ngoài trời trải ra sân trong; quầy cô Ba & Cóc Mart nằm sâu phía D1.
	var cmat: Dictionary = FPTUCampusBuilder.make_materials()
	var cc: Vector3 = FPTUCampusBuilder.canteen_center()
	var world := Node3D.new()
	world.name = "CampusWorld"
	world.position = -cc
	hall.add_child(world)
	FPTUCampusBuilder.build_authentic_campus(world, Vector3.ZERO, 0.0, {
		"colliders": true,
		"open_front_modules": [3, 4],
		"palms": GameFX.art_style == "vice",
		"no_grass_rects": [Rect2(cc.x - 15.5, FPTUCampusBuilder.RING_V0 + FPTUCampusBuilder.LONG_D - 1.0, 31.0, 13.0)]
	})
	FPTUCampusBuilder.build_hutech(world, FPTUCampusBuilder.hutech_origin_local(), cmat)
	FPTUCampusBuilder.build_d1_road_piece(world, -13.0, -80.0, 300.0, cmat, 0.0)
	$DirectionalLight3D.rotation_degrees = Vector3(-58.0, 20.0, 0.0)
	# Hiên ăn lát gạch + bồn cây viền + cây xanh
	var slab := MeshInstance3D.new()
	var slm := BoxMesh.new()
	slm.size = Vector3(30.0, 0.03, 10.4)
	slab.mesh = slm
	slab.material_override = cmat["terrazzo"]
	slab.position = Vector3(0.0, 0.075, 7.1)
	hall.add_child(slab)
	for edge: Array in [[Vector3(-15.2, 0.3, 7.1), Vector3(0.6, 0.6, 10.4)], [Vector3(15.2, 0.3, 7.1), Vector3(0.6, 0.6, 10.4)], [Vector3(0.0, 0.3, 12.5), Vector3(31.0, 0.6, 0.6)]]:
		var planter := MeshInstance3D.new()
		var plm := BoxMesh.new()
		plm.size = edge[1]
		planter.mesh = plm
		planter.material_override = cmat["terracotta"]
		planter.position = edge[0]
		hall.add_child(planter)
		var bush := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(edge[1].x - 0.1, 0.5, edge[1].z - 0.1)
		bush.mesh = bm
		bush.material_override = cmat["leaf"]
		bush.position = edge[0] + Vector3(0.0, 0.5, 0.0)
		hall.add_child(bush)
	for csg_name: String in ["FoodCounter", "SevenElevenStore", "Table1", "Table2"]:
		var csg: CSGBox3D = hall.get_node_or_null(csg_name)
		if csg:
			csg.use_collision = true
	# QUẦY CƠM CÔ BA: mặt inox, kính chắn, khay thức ăn, nồi cơm, bảng menu cam
	var counter: CSGBox3D = hall.get_node("FoodCounter")
	var mat_inox := StandardMaterial3D.new()
	mat_inox.albedo_color = Color("#C8CDD1")
	mat_inox.metallic = 0.8
	mat_inox.roughness = 0.3
	counter.material = mat_inox
	var guard := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(10.0, 0.6, 0.04)
	guard.mesh = gm
	guard.material_override = cmat["glass"]
	guard.position = Vector3(-8.0, 1.45, -6.8)
	hall.add_child(guard)
	var tray_cols: Array = [Color("#F7F3E8"), Color("#8E4B2A"), Color("#3E8E41"), Color("#5B3A29"), Color("#E9B44C"), Color("#D35400")]
	for i: int in range(6):
		var tray := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(1.3, 0.12, 0.7)
		tray.mesh = tm
		var mt := StandardMaterial3D.new()
		mt.albedo_color = tray_cols[i]
		tray.material_override = mt
		tray.position = Vector3(-12.2 + i * 1.6, 1.06, -7.6)
		hall.add_child(tray)
	var cooker := MeshInstance3D.new()
	var ckm := CylinderMesh.new()
	ckm.top_radius = 0.35
	ckm.bottom_radius = 0.35
	ckm.height = 0.5
	cooker.mesh = ckm
	cooker.material_override = mat_inox
	cooker.position = Vector3(-12.3, 1.25, -8.6)
	hall.add_child(cooker)
	var menu := MeshInstance3D.new()
	var mnm := BoxMesh.new()
	mnm.size = Vector3(6.0, 1.0, 0.08)
	menu.mesh = mnm
	menu.material_override = cmat["orange"]
	menu.position = Vector3(-8.0, 2.85, -9.2)
	hall.add_child(menu)
	# CÓC MART 24H: hộp trắng viền sọc xanh ngọc / hồng / xanh ngọc (màu biển hiệu hư cấu), mặt kính, kệ hàng đầy đồ
	var store: CSGBox3D = hall.get_node("SevenElevenStore")
	var mat_store := StandardMaterial3D.new()
	mat_store.albedo_color = Color("#F4F6F7")
	store.material = mat_store
	var stripe_cols: Array = [Color("#00B2AA"), Color("#FF54A0"), Color("#00B2AA")]
	for i: int in range(3):
		var stripe := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(10.0, 0.14, 0.06)
		stripe.mesh = sm
		var ms := StandardMaterial3D.new()
		ms.albedo_color = stripe_cols[i]
		stripe.material_override = ms
		stripe.position = Vector3(8.0, 2.4 - i * 0.16, -6.44)
		hall.add_child(stripe)
	var front := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(9.6, 2.1, 0.05)
	front.mesh = fm
	front.material_override = cmat["glass"]
	front.position = Vector3(8.0, 1.15, -6.5)
	hall.add_child(front)
	var prod_cols: Array = [Color("#E74C3C"), Color("#3498DB"), Color("#F1C40F"), Color("#2ECC71"), Color("#9B59B6"), Color("#E67E22")]
	for k: int in range(3):
		var shelf := MeshInstance3D.new()
		var shm := BoxMesh.new()
		shm.size = Vector3(9.0, 0.04, 0.7)
		shelf.mesh = shm
		shelf.material_override = cmat["white"]
		shelf.position = Vector3(8.0, 0.55 + k * 0.7, -7.1)
		hall.add_child(shelf)
		for j: int in range(14):
			var prod := MeshInstance3D.new()
			var pdm := BoxMesh.new()
			pdm.size = Vector3(0.42, 0.34, 0.3)
			prod.mesh = pdm
			var mp := StandardMaterial3D.new()
			mp.albedo_color = prod_cols[(j + k) % prod_cols.size()]
			prod.material_override = mp
			prod.position = Vector3(3.8 + j * 0.64, 0.76 + k * 0.7, -7.1)
			hall.add_child(prod)
	var fridge := MeshInstance3D.new()
	var frm := BoxMesh.new()
	frm.size = Vector3(1.2, 2.0, 0.7)
	fridge.mesh = frm
	fridge.material_override = cmat["glass"]
	fridge.position = Vector3(12.3, 1.0, -7.1)
	hall.add_child(fridge)

	# Bàn ăn gỗ chân thép + ghế đẩu + dù cam (PropBuilder). Vị trí thiết kế được dịch nhẹ nếu trùng cột của campus
	# (cột tròn tầng trệt mở đặt theo bề rộng module – v8 đổi lưới cột), để lối đi quanh bàn luôn đủ 0,9 m.
	var columns: Array[Vector2] = _campus_columns(world)
	table_spots.clear()
	var design: Array[Vector3] = [Vector3(-10, 0, 0), Vector3(10, 0, 0), Vector3(-10, 0, 5), Vector3(-4, 0, 5), Vector3(4, 0, 5), Vector3(10, 0, 5), Vector3(-4, 0, 10), Vector3(4, 0, 10), Vector3(-4.0, 0.0, -1.5), Vector3(4.0, 0.0, -1.5)]
	var placed: Array[Vector3] = []
	for p: Vector3 in design:
		var q: Vector3 = _clear_table_spot(p, columns, placed)
		table_spots[p] = q
		placed.append(q)
	var positions: Array[Vector3] = []
	for i: int in range(8):
		positions.append(placed[i])
	for p: Vector3 in positions:
		PropBuilder.build_table(hall, p, Vector3(3.0, 0.76, 1.6))
	_table_list = placed.duplicate()
	var all_tables: Array = placed.duplicate()
	var stool_cols: Array[Color] = [Color("#1F5FA8"), Color("#C0392B"), Color("#27AE60"), Color("#F39C12")]
	var si: int = 0
	for p: Vector3 in all_tables:
		for off: Vector3 in [Vector3(-0.9, 0.0, 1.25), Vector3(0.9, 0.0, 1.25), Vector3(-0.9, 0.0, -1.25), Vector3(0.9, 0.0, -1.25)]:
			PropBuilder.build_stool(hall, p + off, stool_cols[si % stool_cols.size()])
			si += 1
		if p.z >= 4.0:
			PropBuilder.build_umbrella(hall, p)
		elif si % 3 == 0:
			var left_tray: Node3D = PropBuilder.build_tray(hall, "bun" if si % 2 == 0 else "com")
			left_tray.position = p + Vector3(0.6, 0.77, 0.3)
	# Quầy cô căn tin: biển + cô bán hàng
	var lbl := Label3D.new()
	lbl.text = "QUẦY CƠM CÔ BA – CƠM TẤM 35K · MÌ XÀO 30K\n[E] LẤY KHAY"
	lbl.font_size = 34
	lbl.outline_size = 10
	lbl.modulate = Color("#F1C40F")
	lbl.position = Vector3(-8.0, 2.9, -6.6)
	hall.add_child(lbl)
	# Cô Ba đứng sau quầy (CharacterBuilder: áo bếp, tạp dề, mũ bếp, bưng khay) – quay mặt ra sảnh (+Z)
	var cook: Node3D = CharacterBuilder.build({"preset": "cook", "seed": 31, "female": true, "name": "CoBa", "clip": "carry", "height": 0.96})
	cook.position = Vector3(-8.0, 0.0, -9.65)
	cook.rotation.y = PI
	hall.add_child(cook)
	var lbl2 := Label3D.new()
	lbl2.text = "CÓC MART 24H – [E] VÀO MUA COMBO"
	lbl2.font_size = 22
	lbl2.outline_size = 8
	lbl2.modulate = Color("#FFF3FA")
	lbl2.position = Vector3(8.0, 2.95, -6.0)
	hall.add_child(lbl2)
	# Nhóm đứng tụ tập (chướng ngại cứng) tại điểm nghẽn – 3 người thật quay mặt vào nhau tán gẫu
	var gi: int = 0
	for center: Vector3 in CROWDS:
		for k: int in range(3):
			var ang: float = k * TAU / 3.0
			var sb := StaticBody3D.new()
			sb.position = center + Vector3(cos(ang) * 0.7, 0.0, sin(ang) * 0.7)
			hall.add_child(sb)
			var cs := CollisionShape3D.new()
			var cap := CapsuleShape3D.new()
			cap.radius = 0.32
			cap.height = 1.7
			cs.shape = cap
			cs.position = Vector3(0.0, 0.85, 0.0)
			sb.add_child(cs)
			var talker: Node3D = CharacterBuilder.build({"preset": "student" if gi % 4 != 3 else "casual", "seed": 500 + gi * 7, "name": "Talker%d" % gi})
			talker.rotation.y = atan2(cos(ang), sin(ang))
			sb.add_child(talker)
			if k == 0:
				CharacterBuilder.play(talker, "phone")
			gi += 1
		var glbl := Label3D.new()
		glbl.text = "'Ê nghe nói slot 3 nghỉ hả?'"
		glbl.font_size = 20
		glbl.outline_size = 7
		glbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		glbl.position = center + Vector3(0.0, 2.3, 0.0)
		hall.add_child(glbl)

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.position = PLAYER_START
	hall.add_child(player)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.7
	cs.shape = cap
	cs.position = Vector3(0.0, 0.85, 0.0)
	player.add_child(cs)
	_cam_ray = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.UP, 0xFFFFFFFF, [player.get_rid()])

	# Người chơi: CharacterBuilder "player" (áo FPT, ba lô, vòng tay vàng); bước đi do Animator lái theo vận tốc
	player_visual = CharacterBuilder.build({"preset": "player", "seed": 2805, "name": "PlayerVisual", "glasses": false})
	player.add_child(player_visual)

	way_arrow = MeshInstance3D.new()
	way_arrow.name = "WayArrow"
	way_arrow.mesh = _floor_arrow()
	var green := StandardMaterial3D.new()    # the walkers' arrows are yellow
	green.albedo_color = Color("#2BFF88")
	green.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	green.cull_mode = BaseMaterial3D.CULL_DISABLED
	green.no_depth_test = true               # a planter or a table must not hide it
	way_arrow.material_override = green
	way_arrow.position.y = 0.14
	way_arrow.scale = Vector3(1.5, 1.0, 1.2)
	way_arrow.visible = false
	player.add_child(way_arrow)

	tray_mesh = Node3D.new()
	tray_mesh.name = "Trays"
	tray_mesh.position = Vector3(0.0, 1.0, -0.42)
	player_visual.add_child(tray_mesh)


## One person per numbered table (shown while their ticket is open), and the number sign over every table.
func _build_friends() -> void:
	var rows: Array[Dictionary] = ORDERS.duplicate()
	rows.append(VIP_ORDER)
	for o: Dictionary in rows:
		var no: int = int(o["no"])
		var at: Vector3 = table_pos(no)
		var root_n := Node3D.new()
		root_n.name = "Table%dGuest" % no
		root_n.position = at + Vector3(0.0, 0.0, 1.3)
		hall.add_child(root_n)
		var opts: Dictionary = {"preset": "student", "seed": 70 + no * 7, "name": "Friend%d" % no, "clip": "wave"}
		if no == int(VIP_ORDER["no"]):
			opts = {"preset": "lecturer", "seed": 1995, "glasses": true, "name": "MrT", "clip": "wave"}
		var person: Node3D = CharacterBuilder.build(opts)
		root_n.add_child(person)
		var lbl := _label3d("", 30, GameFX.FPT_YELLOW)
		lbl.position = Vector3(0.0, 2.55, 0.0)
		root_n.add_child(lbl)
		friends[no] = {"root": root_n, "person": person, "label": lbl}
		var sign_l := _label3d("BÀN %d" % no, 40, Color("#FFF3FA"))
		sign_l.position = at + Vector3(0.0, 1.35, 0.0)
		hall.add_child(sign_l)


func _label3d(text: String, size: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 10
	l.modulate = color
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	return l


## Where table `no` really stands.
func table_pos(no: int) -> Vector3:
	var p: Vector3 = TABLES[no]
	return table_spots.get(p, p)


## The table's side of the hall, as the camera shows it.
static func side_of(no: int) -> String:
	return "bên phải" if (TABLES[no] as Vector3).x > 0.0 else "bên trái"

# ===========================================================================
# WALKERS: a random route in the open, every change of direction told first
# ===========================================================================
func _add_walkers(count: int) -> void:
	for i: int in count:
		var k: int = npcs.size()
		var root_n := Node3D.new()
		hall.add_child(root_n)
		var walker: Node3D = CharacterBuilder.build({"preset": "student" if rng.randf() < 0.65 else "casual", "seed": 700 + k * 19, "name": "Walker%d" % k})
		root_n.add_child(walker)
		if k % 2 == 0:
			CharacterBuilder.play(walker, "carry")
			var npc_tray: Node3D = PropBuilder.build_tray(root_n, "bun" if k % 4 == 0 else "com")
			npc_tray.position = Vector3(0.0, 1.0, -0.42)
		var arrow := MeshInstance3D.new()
		arrow.mesh = _floor_arrow()
		arrow.visible = false
		hall.add_child(arrow)
		var n: Dictionary = {"node": root_n, "char": walker, "arrow": arrow}
		npcs.append(n)
		_place_walker(n)


func _place_walker(n: Dictionary) -> void:
	var node: Node3D = n["node"]
	var at: Vector3 = _free_point()
	for k: int in 12:
		if player == null or at.distance_to(player.position) > 5.0:
			break
		at = _free_point()
	node.position = at
	n["speed"] = rng.randf_range(1.6, 2.5)
	n["pause"] = rng.randf_range(0.0, 1.2)
	n["go"] = 0.0
	_next_leg(n)


func _free_walker(n: Dictionary) -> void:
	_free_node(n["arrow"])
	_free_node(n["node"])


## The next leg starts after a pause; the last tell_s() of the pause shows where it goes.
func _next_leg(n: Dictionary) -> void:
	var from: Vector3 = (n["node"] as Node3D).position
	var to: Vector3 = _free_point()
	for k: int in 16:
		if from.distance_to(to) > 3.0 and _clear_walk(from, to):
			break
		to = _free_point()
	n["to"] = to
	n["told"] = false
	n["pause"] = maxf(float(n["pause"]), tell_s())
	(n["arrow"] as Node3D).visible = false


func _free_point() -> Vector3:
	for k: int in 20:
		var p := Vector3(rng.randf_range(-13.0, 13.0), 0.0, rng.randf_range(-4.6, 10.8))
		if not _blocked(p) and p.distance_to(COUNTER_FRONT) > 2.0 and p.distance_to(SHOP_FRONT) > 2.0:
			return p
	return Vector3(0.0, 0.0, 0.5)


## Inside a table with its stools, or a group of people standing.
func _blocked(p: Vector3) -> bool:
	for t: Vector3 in _table_list:
		if absf(p.x - t.x) < 1.8 and absf(p.z - t.z) < 1.7:
			return true
	for c: Vector3 in CROWDS:
		if Vector2(p.x - c.x, p.z - c.z).length() < 1.35:
			return true
	return false


func _clear_walk(a: Vector3, b: Vector3) -> bool:
	var n: int = int(ceil(a.distance_to(b) / 0.4))
	for i: int in range(1, n + 1):
		if _blocked(a.lerp(b, float(i) / float(n))):
			return false
	return true


## The arrow on the floor in front of a walker about to set off (one shared mesh, pointing to -Z).
func _floor_arrow() -> ArrayMesh:
	if _arrow_mesh != null:
		return _arrow_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector3 in [Vector3(-0.1, 0, -0.45), Vector3(0.1, 0, -0.45), Vector3(0.1, 0, -1.0), Vector3(-0.1, 0, -0.45), Vector3(0.1, 0, -1.0), Vector3(-0.1, 0, -1.0),
			Vector3(-0.32, 0, -1.0), Vector3(0.32, 0, -1.0), Vector3(0.0, 0, -1.5)]:
		st.set_normal(Vector3.UP)
		st.add_vertex(v)
	_arrow_mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#FFD23F")
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_arrow_mesh.surface_set_material(0, m)
	return _arrow_mesh


func _process_npcs(delta: float) -> void:
	for n: Dictionary in npcs:
		var node: Node3D = n["node"]
		var to: Vector3 = (n["to"] as Vector3) - node.position
		to.y = 0.0
		var arrow: Node3D = n["arrow"]
		if float(n["pause"]) > 0.0:
			n["pause"] = float(n["pause"]) - delta
			CharacterBuilder.set_speed(n["char"], 0.0)
			if not bool(n["told"]) and float(n["pause"]) <= tell_s():
				n["told"] = true
				n["go"] = 0.35                # the arrow stays for the first steps
				CharacterBuilder.look_at_point(n["char"], node.global_position + to.normalized() * 4.0 + Vector3(0.0, 1.5, 0.0))
				arrow.position = node.position + Vector3(0.0, 0.13, 0.0)
				arrow.rotation.y = atan2(-to.x, -to.z)
				arrow.visible = true
		else:
			CharacterBuilder.set_speed(n["char"], float(n["speed"]))
			if arrow.visible:
				n["go"] = float(n["go"]) - delta
				if float(n["go"]) <= 0.0:
					arrow.visible = false
					CharacterBuilder.look_at_point(n["char"], null)
			if to.length() < 0.3:
				n["pause"] = rng.randf_range(0.0, 1.2)
				_next_leg(n)
			else:
				node.position += to.normalized() * float(n["speed"]) * delta
				node.rotation.y = lerp_angle(node.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 8.0))
		if bump_cooldown <= 0.0 and not carry.is_empty() and phase == Phase.SERVE and Vector2(node.position.x - player.position.x, node.position.z - player.position.z).length() < BUMP_R:
			_bump(node)


## A walker knocks the tray: it always tips further, away from them.
func _bump(npc: Node3D) -> void:
	bump_cooldown = 0.7
	bumps += 1
	var side: float = 1.0 if (npc.global_position - player.global_position).dot(player_visual.global_basis.x) > 0.0 else -1.0
	tilt = -side * (absf(tilt) + bump_tilt())
	tray_shake = 1.0
	StageShell.impact(self, "light", {"pos": player.global_position + Vector3(0.0, 1.1, 0.0), "no_hitstop": true})
	GameFX.float_text(self, player.global_position + Vector3(0, 2.1, 0), ["\"Ủa đi kiểu gì vậy?!\"", "\"Xin lỗi xin lỗi!\"", "\"Coi chừng cơm!\"", "\"Ê né ra!\""][randi() % 4], Color.WHITE, 26)

# ===========================================================================
# HUD
# ===========================================================================
func _build_hud() -> void:
	mission_panel.custom_minimum_size = Vector2(620, 0)
	HudSlots.claim(mission_panel, HudSlots.TOP_CENTER, 0, {"fit": true})
	HudSlots.claim(balance_panel, HudSlots.BOTTOM_CENTER, 0)
	balance_title.text = "KHAY CƠM: đi chậm hoặc đứng yên thì khay về thăng bằng"
	balance_bar.value = 50.0
	balance_bar.show_percentage = false
	GameFX.set_bar_color(balance_bar, Color("#2ECC71"))
	balance_hbox.visible = false
	balance_hint = GameFX.make_label("", 13, Color("#BDC3C7"))
	balance_vbox.add_child(balance_hint)

	prompt_panel = PanelContainer.new()
	prompt_panel.custom_minimum_size = Vector2(620, 0)
	prompt_panel.add_theme_stylebox_override("panel", GameFX.make_panel_style(GameFX.FPT_YELLOW))
	hud.add_child(prompt_panel)
	prompt_label = GameFX.make_label("", 16, GameFX.FPT_YELLOW)
	prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt_label.custom_minimum_size = Vector2(590, 0)
	prompt_panel.add_child(prompt_label)
	prompt_panel.visible = false
	HudSlots.claim(prompt_panel, HudSlots.TOP_CENTER, 1, {"fit": true})

	board_panel = PanelContainer.new()
	board_panel.name = "OrderBoard"
	board_panel.custom_minimum_size = Vector2(290, 0)
	board_panel.add_theme_stylebox_override("panel", GameFX.make_panel_style(GameFX.ui_accent()))
	hud.add_child(board_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	board_panel.add_child(vb)
	vb.add_child(GameFX.make_label("PHIẾU GỌI MÓN", 15, GameFX.ui_accent(), HORIZONTAL_ALIGNMENT_LEFT))
	for i: int in BOARD_MAX:
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 1)
		vb.add_child(row)
		var head := GameFX.make_label("", 15, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
		row.add_child(head)
		var note := GameFX.make_label("", 13, Color("#BDC3C7"), HORIZONTAL_ALIGNMENT_LEFT)
		row.add_child(note)
		var bar := GameFX.make_bar(100.0, GameFX.FPT_GREEN, 8)
		bar.show_percentage = false
		row.add_child(bar)
		board_rows.append({"row": row, "head": head, "note": note, "bar": bar, "tone": -1})
	HudSlots.claim(board_panel, HudSlots.TOP_LEFT, 0, {"fit": true})


func _say(text: String, color: Color = GameFX.FPT_YELLOW) -> void:
	prompt_panel.visible = text != ""
	prompt_label.text = text
	prompt_label.add_theme_color_override("font_color", color)


## The board's texts (on a change: a ticket opens, closes, is picked, its tray taken).
func _refresh_board() -> void:
	var target: Dictionary = _wanted()
	for i: int in BOARD_MAX:
		var r: Dictionary = board_rows[i]
		var on: bool = i < board.size()
		(r["row"] as Control).visible = on
		if not on:
			continue
		var t: Dictionary = board[i]
		var head: Label = r["head"]
		head.text = "[%d] Bàn %d · %s" % [i + 1, int(t["no"]), String(t["food"])]
		var sel: bool = not target.is_empty() and is_same(target, t)
		head.add_theme_color_override("font_color", GameFX.FPT_YELLOW if sel else Color.WHITE)
		var bits: PackedStringArray = []
		if bool(t["vip"]):
			bits.append("THẦY T, KHÔNG ĐƯỢC TRỄ")
		if bool(t["soup"]):
			bits.append("nước lèo, dễ sánh")
		if String(t["note"]) != "":
			bits.append("KHÔNG %s" % String(t["note"]).to_upper())
		if _carried(t):
			bits.append("đang bưng, %s" % side_of(int(t["no"])))
		elif sel:
			bits.append("lấy khay ở quầy")
		(r["note"] as Label).text = " · ".join(bits) if not bits.is_empty() else "chờ lấy khay"
		r["tone"] = -1
		var f: Dictionary = friends[int(t["no"])]
		(f["label"] as Label3D).text = "[%d] %s: \"%s của tui đâu?\"" % [i + 1, String(t["friend"]), String(t["food"])]


func _refresh_mission() -> void:
	match phase:
		Phase.SERVE:
			mission_label.text = "CA TRƯA CẤP %d · giao %d/%d · còn %ds%s%s" % [StageShell.level(), orders_done, queue.size(), int(ceil(maxf(0.0, time_left))),
				" · chuỗi boa x%d" % chain if chain > 1 else "", " · mất %d/%d phiếu" % [lost, lost_allowed()]]
		Phase.TO_SHOP:
			mission_label.text = "XONG CA! Ghé Cóc Mart (bên phải) bấm [E] mua đồ ăn · còn %ds" % int(ceil(maxf(0.0, time_left)))

# ===========================================================================
# INPUT
# ===========================================================================
func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	var digit: int = TypingCore.digit_key(event, _held)
	if is_stage_ended:
		return
	if event.is_pressed() and not event.is_echo():
		hold = 0.0
	if digit >= 0:
		_number(digit)
		return
	if event.is_pressed() and not event.is_echo():
		if phase == Phase.SHOP:
			_shop_key(event.physical_keycode)
			return
		match event.physical_keycode:
			KEY_E:
				_interact()


## [1] [2] [3]: one of the three trays while they are on the counter, else the ticket on the board.
func _number(i: int) -> void:
	if phase != Phase.SERVE:
		return
	if not choice.is_empty():
		var t: Dictionary = choice["t"]
		var ok: bool = i == int(choice["right"])
		_close_choice()
		_take_tray(t, ok)
		return
	if i < board.size() and not _carried(board[i]):
		picked = board[i]
		GameFX.play_sfx("tick", -8.0)
		_refresh_board()

func _shop_key(key: int) -> void:
	var cols: int = 4
	match key:
		KEY_LEFT, KEY_A:
			if shop_focus_zone == 0:
				shop_focus_idx = (shop_focus_idx / cols) * cols + ((shop_focus_idx % cols) + cols - 1) % cols
			_refresh_shop_focus()
		KEY_RIGHT, KEY_D:
			if shop_focus_zone == 0:
				shop_focus_idx = (shop_focus_idx / cols) * cols + ((shop_focus_idx % cols) + 1) % cols
			_refresh_shop_focus()
		KEY_UP, KEY_W:
			if shop_focus_zone == 0:
				shop_focus_idx = (shop_focus_idx + shop_cards.size() - cols) % shop_cards.size()
			else:
				basket_focus_idx = maxi(0, basket_focus_idx - 1)
			_refresh_shop_focus()
		KEY_DOWN, KEY_S:
			if shop_focus_zone == 0:
				shop_focus_idx = (shop_focus_idx + cols) % shop_cards.size()
			else:
				basket_focus_idx = mini(basket.size() - 1, basket_focus_idx + 1)
			_refresh_shop_focus()
		KEY_TAB:
			shop_focus_zone = 1 - shop_focus_zone if not basket.is_empty() else 0
			basket_focus_idx = clampi(basket_focus_idx, 0, maxi(0, basket.size() - 1))
			GameFX.play_sfx("tick", -10.0)
			_refresh_shop_focus()
		KEY_ENTER, KEY_KP_ENTER, KEY_E:
			if shop_focus_zone == 0 and shop_focus_idx < SHOP_ITEMS.size():
				add_to_basket(SHOP_ITEMS[shop_focus_idx])
			elif shop_focus_zone == 1:
				remove_from_basket(basket_focus_idx)
				if basket.is_empty():
					shop_focus_zone = 0
				basket_focus_idx = clampi(basket_focus_idx, 0, maxi(0, basket.size() - 1))
				_refresh_shop_focus()
		KEY_BACKSPACE, KEY_DELETE:
			if not basket.is_empty():
				remove_from_basket(basket.size() - 1 if shop_focus_zone == 0 else basket_focus_idx)
				if basket.is_empty():
					shop_focus_zone = 0
				basket_focus_idx = clampi(basket_focus_idx, 0, maxi(0, basket.size() - 1))
				_refresh_shop_focus()
		KEY_SPACE:
			if pay_btn and not pay_btn.disabled:
				_on_pay_pressed()
			else:
				GameFX.play_sfx("error", -6.0)
				if shop_panel:
					var tw := create_tween()
					tw.tween_property(shop_panel, "position:x", shop_panel.position.x + 10.0, 0.05)
					tw.tween_property(shop_panel, "position:x", shop_panel.position.x - 10.0, 0.05)
					tw.tween_property(shop_panel, "position:x", shop_panel.position.x, 0.05)

func _refresh_shop_focus() -> void:
	for i: int in range(shop_cards.size()):
		var c: PanelContainer = shop_cards[i]
		var focused: bool = shop_focus_zone == 0 and i == shop_focus_idx
		c.add_theme_stylebox_override("panel", GameFX.make_panel_style(GameFX.FPT_YELLOW if focused else Color("#2ECC71"), Color(0.12, 0.12, 0.04, 0.98) if focused else Color(0.05, 0.1, 0.08, 0.98), 8))
		c.scale = Vector2(1.04, 1.04) if focused else Vector2.ONE
		c.pivot_offset = c.size * 0.5
	for i: int in range(basket_buttons.size()):
		var b: Button = basket_buttons[i]
		if is_instance_valid(b):
			b.add_theme_color_override("font_color", GameFX.FPT_YELLOW if (shop_focus_zone == 1 and i == basket_focus_idx) else Color.WHITE)

func _interact() -> void:
	match phase:
		Phase.SERVE:
			var p: Vector3 = player.position
			var entry: Dictionary = _deliverable()
			if not entry.is_empty():
				_deliver(entry)
			elif p.distance_to(COUNTER_FRONT) < COUNTER_M:
				_at_counter()
			elif carry.is_empty():
				_say(T_COUNTER, GameFX.FPT_YELLOW)
			else:
				var no: int = int((_next_drop()["t"] as Dictionary)["no"])
				_say("Mang khay tới bàn %d %s, theo mũi tên xanh dưới chân!" % [no, side_of(no)], GameFX.FPT_YELLOW)
		Phase.TO_SHOP:
			if player.position.distance_to(SHOP_FRONT) < SHOP_M:
				_open_shop()
			else:
				_say("Đi tới Cóc Mart (bên phải) rồi bấm [E]!", GameFX.FPT_GREEN)

# ===========================================================================
# PHASE 1: TICKETS
# ===========================================================================
## The shift's tickets: shuffled dishes; from level 2 the soup is one of the first three; notes on level 3+; Mr.T at VIP_AT.
func _deal_tickets() -> void:
	queue.clear()
	board.clear()
	var d: Dictionary = level_data()
	var dishes: Array[Dictionary] = []
	var soup: Dictionary = {}
	for o: Dictionary in ORDERS:
		if bool(o["soup"]):
			soup = o
		else:
			dishes.append(o)
	_shuffle(dishes)
	var n: int = int(d["tickets"]) - (1 if bool(d["vip"]) else 0)
	if bool(d["soup"]):
		dishes.insert(rng.randi_range(0, 2), soup)
	dishes.resize(mini(n, dishes.size()))
	if bool(d["vip"]):
		dishes.insert(mini(VIP_AT, dishes.size()), VIP_ORDER)
	var noted: Array[int] = []
	for i: int in dishes.size():
		noted.append(i)
	_shuffle(noted)
	noted.resize(mini(int(d["notes"]), noted.size()))
	for i: int in dishes.size():
		var t: Dictionary = dishes[i].duplicate()
		t["vip"] = bool(d["vip"]) and int(t["no"]) == int(VIP_ORDER["no"])
		t["patience"] = patience(i, bool(t["vip"]))
		t["left"] = t["patience"]
		t["state"] = Ticket.WAIT
		t["note"] = TOPPINGS[rng.randi() % TOPPINGS.size()] if i in noted else ""
		queue.append(t)


func _shuffle(a: Array) -> void:
	for i: int in range(a.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var v: Variant = a[i]
		a[i] = a[j]
		a[j] = v


func _open_next() -> void:
	if board.size() >= BOARD_MAX:
		return
	for t: Dictionary in queue:
		if int(t["state"]) == Ticket.WAIT:
			t["state"] = Ticket.OPEN
			board.append(t)
			var f: Dictionary = friends[int(t["no"])]
			(f["root"] as Node3D).visible = true
			CharacterBuilder.play(f["person"], "wave")
			if bool(t["vip"]):
				_cut_t = VIP_CUT_S
				GameFX.play_sfx("beep", -2.0)
				_say("THẦY T TỚI BÀN 1! Lấy khay cho thầy trước, thầy chỉ chờ %d giây." % int(t["patience"]), GameFX.FPT_RED)
			_refresh_board()
			return


func _carried(t: Dictionary) -> bool:
	for e: Dictionary in carry:
		if is_same(e["t"], t):
			return true
	return false


## The ticket whose tray the next [E] at the counter takes: the picked one, else the one with the least time left.
func _wanted() -> Dictionary:
	if not picked.is_empty() and int(picked["state"]) == Ticket.OPEN and not _carried(picked):
		return picked
	var best: Dictionary = {}
	for t: Dictionary in board:
		if not _carried(t) and (best.is_empty() or float(t["left"]) < float(best["left"])):
			best = t
	return best


func _at_counter() -> void:
	if carry.size() >= stack_max():
		_say(T_HANDS, GameFX.FPT_YELLOW)
		return
	var t: Dictionary = _wanted()
	if t.is_empty():
		_say(T_NO_TICKET, GameFX.FPT_YELLOW)
	elif String(t["note"]) == "":
		_take_tray(t, true)
	elif choice.is_empty():
		_open_choice(t)


## Three trays on the counter, each lacking one of three toppings; the right one lacks the ticket's note.
func _open_choice(t: Dictionary) -> void:
	var others: Array[String] = []
	for s: String in TOPPINGS:
		if s != String(t["note"]):
			others.append(s)
	_shuffle(others)
	var trio: Array[String] = [String(t["note"]), others[0], others[1]]
	_shuffle(trio)
	var opts: Array[String] = []
	for i: int in 3:
		var on: PackedStringArray = []
		for j: int in 3:
			if j != i:
				on.append(trio[j])
		opts.append("có " + ", ".join(on))
	choice = {"t": t, "opts": opts, "right": trio.find(String(t["note"]))}
	if _choice_nodes.is_empty():
		for i: int in 3:
			var tr: Node3D = PropBuilder.build_tray(hall, "com")
			tr.position = Vector3(-9.3 + i * 1.3, 1.03, -7.05)
			_choice_nodes.append(tr)
			var l := _label3d("", 26, GameFX.FPT_YELLOW)
			l.position = tr.position + Vector3(0.0, 0.42, 0.35)
			hall.add_child(l)
			_choice_labels.append(l)
	var lines: PackedStringArray = []
	for i: int in 3:
		_choice_nodes[i].visible = true
		_choice_labels[i].visible = true
		_choice_labels[i].text = "[%d] %s" % [i + 1, opts[i]]
		lines.append("[%d] %s" % [i + 1, opts[i]])
	GameFX.play_sfx("pop", -4.0)
	_say(T_CHOICE % [int(t["no"]), String(t["note"]).to_upper(), "     ".join(lines)], GameFX.FPT_YELLOW)


func _close_choice() -> void:
	choice = {}
	for n: Node3D in _choice_nodes:
		n.visible = false
	for l: Label3D in _choice_labels:
		l.visible = false


func _take_tray(t: Dictionary, ok: bool) -> void:
	var tr: Node3D = PropBuilder.build_tray(tray_mesh, String(t["kind"]))
	tr.position.y = 0.19 * carry.size()
	carry.append({"t": t, "ok": ok, "node": tr})
	picked = {}
	CharacterBuilder.play(player_visual, "carry")
	GameFX.play_sfx("pop", -2.0)
	var more: String = " Còn một tay: bấm [E] lấy thêm khay nữa cũng được." if carry.size() < stack_max() and not _wanted().is_empty() else ""
	_say(T_TAKEN % [String(t["food"]), int(t["no"]), side_of(int(t["no"])),
		"theo mũi tên xanh" if carry.size() == 1 else "mũi tên xanh chỉ bàn %d trước" % int((_next_drop()["t"] as Dictionary)["no"]), " Nước lèo đầy tô, đi nhẹ thôi!" if bool(t["soup"]) else "", more], GameFX.FPT_GREEN)
	balance_hint.text = "[Shift] đi chậm giữ khay · đứng yên cho khay thẳng lại · [Space] giữ chặt, thẳng nhanh hơn"
	_refresh_board()


## The carried tray to bring first: the one with the least time left ({} = none).
func _next_drop() -> Dictionary:
	var best: Dictionary = {}
	for e: Dictionary in carry:
		if best.is_empty() or float((e["t"] as Dictionary)["left"]) < float((best["t"] as Dictionary)["left"]):
			best = e
	return best


## The tables stand behind the camera when the tray is taken: the arrow at the feet shows the way.
func _point_way() -> void:
	var e: Dictionary = _next_drop()
	way_arrow.visible = not e.is_empty() and phase == Phase.SERVE
	if way_arrow.visible:
		var to: Vector3 = table_pos(int((e["t"] as Dictionary)["no"])) - player.position
		way_arrow.rotation.y = atan2(-to.x, -to.z)


## The carried tray whose table the player stands at ({} = none).
func _deliverable() -> Dictionary:
	for e: Dictionary in carry:
		if player.position.distance_to(table_pos(int((e["t"] as Dictionary)["no"]))) < TABLE_M:
			return e
	return {}


func _drop_entry(e: Dictionary) -> void:
	_free_node(e["node"])
	carry.erase(e)
	for i: int in carry.size():
		(carry[i]["node"] as Node3D).position.y = 0.19 * i
	if carry.is_empty():
		tilt = 0.0
		CharacterBuilder.stop_clip(player_visual)
		balance_hint.text = "Chưa cầm khay: quay lại quầy cô Ba"


func _deliver(e: Dictionary) -> void:
	var t: Dictionary = e["t"]
	var person: Node3D = (friends[int(t["no"])] as Dictionary)["person"]
	var at: Vector3 = person.global_position + Vector3(0.0, 2.1, 0.0)
	if not bool(e["ok"]):
		wrongs += 1
		chain = 0
		_drop_entry(e)
		CharacterBuilder.set_expression(person, "angry")
		GameFX.play_sfx("error", -4.0)
		GameFX.popup("NHẦM KHAY!", GameFX.FPT_RED, 30, 1.0)
		_say(T_WRONG % [String(t["friend"]), String(t["note"]).to_upper()], GameFX.FPT_RED)
		_refresh_board()
		return
	chain += 1
	best_chain = maxi(best_chain, chain)
	orders_done += 1
	var tip: int = tip_for(chain, float(t["left"]) / float(t["patience"]), bool(t["vip"]))
	tips += tip
	score_phase1 += PTS_ORDER + tip
	t["state"] = Ticket.DONE
	_drop_entry(e)
	CharacterBuilder.set_expression(person, "happy")
	GameFX.play_sfx("success")
	GameFX.play_sfx("cash", -6.0)
	GameFX.flash(GameFX.FPT_GREEN, 0.2, 0.3)
	GameFX.float_text(self, at, "+%d boa%s" % [tip, " · chuỗi x%d" % chain if chain > 1 else ""], GameFX.FPT_YELLOW, 40)
	GameFX.popup("GIAO XONG! %s: \"%s\"" % [String(t["friend"]), "Được. Có nghề đó." if bool(t["vip"]) else "Trời ơi cứu tinh!"], GameFX.FPT_GREEN, 26, 1.3)
	_close_ticket(t)
	if orders_done == 2 and not _rushed and phase == Phase.SERVE:
		_rushed = true
		_add_walkers(RUSH_WALKERS)
		GameFX.play_sfx("ring", -6.0)
		_say("Reng reng, tan tiết! Căn tin đông hơn rồi, nhìn mũi tên dưới chân người ta mà né.", GameFX.FPT_YELLOW)


## A ticket leaves the board (served or lost); the next one opens after a moment, the last one ends the shift.
func _close_ticket(t: Dictionary) -> void:
	board.erase(t)
	if not picked.is_empty() and is_same(picked, t):
		picked = {}
	if not choice.is_empty() and is_same(choice["t"], t):
		_close_choice()
	((friends[int(t["no"])] as Dictionary)["root"] as Node3D).visible = false
	_open_t = OPEN_S
	_refresh_board()
	if board.is_empty() and queue.all(func(q: Dictionary) -> bool: return int(q["state"]) != Ticket.WAIT):
		_start_to_shop()


func _forgive() -> bool:
	if free_left <= 0:
		return false
	free_left -= 1
	GameFX.popup(T_FREE, GameFX.FPT_GREEN, 22, 1.6)
	return true


func _lose_ticket(t: Dictionary) -> void:
	t["state"] = Ticket.LOST
	for e: Dictionary in carry.duplicate():
		if is_same(e["t"], t):
			_drop_entry(e)
	GameFX.play_sfx("miss", -2.0)
	_say(T_LOST % [String(t["friend"]), int(t["no"])], GameFX.FPT_RED)
	if bool(t["vip"]):
		lost += 1
		_fail_stage("Thầy T nhìn đồng hồ, gấp khăn giấy lại rồi đứng dậy. Phiếu của thầy chỉ có %d giây, lấy khay cho thầy trước tiên." % int(t["patience"]))
		return
	if not _forgive():
		lost += 1
		chain = 0
	if lost > lost_allowed():
		_fail_stage("Mất %d phiếu, cô Ba lắc đầu: \"Lần sau lẹ lên em!\" Phiếu nào vạch đỏ thì giao trước." % lost)
		return
	_close_ticket(t)


func _process_tickets(delta: float) -> void:
	for t: Dictionary in board.duplicate():
		t["left"] = float(t["left"]) - delta
		if float(t["left"]) <= 0.0:
			_lose_ticket(t)
			if is_stage_ended or phase != Phase.SERVE:
				return
	for i: int in board.size():
		var r: Dictionary = board_rows[i]
		var k: float = float(board[i]["left"]) / float(board[i]["patience"])
		(r["bar"] as ProgressBar).value = k * 100.0
		var tone: int = 0 if k > 0.5 else (1 if k > 0.25 else 2)
		if tone != int(r["tone"]):
			r["tone"] = tone
			var col: Color = [GameFX.FPT_GREEN, GameFX.FPT_YELLOW, GameFX.FPT_RED][tone]
			GameFX.set_bar_color(r["bar"], col)
			((friends[int(board[i]["no"])] as Dictionary)["label"] as Label3D).modulate = col if tone > 0 else Color.WHITE
			if tone == 2:
				GameFX.play_sfx("tick", -4.0)
	if _open_t > 0.0:
		_open_t -= delta
		if _open_t <= 0.0:
			_open_next()
			if board.size() < BOARD_MAX and queue.any(func(q: Dictionary) -> bool: return int(q["state"]) == Ticket.WAIT):
				_open_t = OPEN_S               # two closed at once: the second place fills too

## Cột tròn của campus (CylinderShape3D bán kính < 0,5 m, cao > 3 m) trong hệ toạ độ của sảnh căn tin (x, z)
func _campus_columns(campus_world: Node) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var stack: Array[Node] = [campus_world]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CollisionShape3D:
			var cs := n as CollisionShape3D
			if cs.shape is CylinderShape3D:
				var cyl := cs.shape as CylinderShape3D
				if cyl.radius < 0.5 and cyl.height > 3.0:
					var lp: Vector3 = hall.to_local(cs.global_position)
					if absf(lp.x) < HALL_HALF.x + 4.0 and absf(lp.z) < HALL_HALF.y + 4.0:
						out.append(Vector2(lp.x, lp.z))
		for c: Node in n.get_children():
			stack.append(c)
	return out


## Bàn 3,0 x 1,6 m + 4 ghế đẩu (z ±1,25) cần vùng trống ±(1,5 + 0,9) x ±(1,45 + 0,9) quanh tâm; thử dịch dần ra xa vị trí
## thiết kế (ưu tiên trục x, bước 0,5 m tới 3 m), không đè bàn khác và không ra khỏi sảnh.
func _clear_table_spot(p: Vector3, columns: Array[Vector2], placed: Array[Vector3]) -> Vector3:
	var offsets: Array[Vector2] = [Vector2.ZERO]
	for k: int in range(1, 7):
		var d: float = 0.5 * float(k)
		offsets.append(Vector2(d, 0.0))
		offsets.append(Vector2(-d, 0.0))
	for k: int in range(1, 4):
		var dz: float = 0.5 * float(k)
		for dx: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
			offsets.append(Vector2(dx, dz))
			offsets.append(Vector2(dx, -dz))
	for off: Vector2 in offsets:
		var q := Vector3(p.x + off.x, 0.0, p.z + off.y)
		if absf(q.x) > HALL_HALF.x - 1.6 or absf(q.z) > HALL_HALF.y - 1.2:
			continue
		var ok: bool = true
		for c: Vector2 in columns:
			if absf(c.x - q.x) < 1.5 + 0.9 + 0.34 and absf(c.y - q.z) < 1.45 + 0.9 + 0.34:
				ok = false
				break
		if ok:
			for o: Vector3 in placed:
				if absf(o.x - q.x) < 3.0 + 0.9 and absf(o.z - q.z) < 2.9 + 0.9:
					ok = false
					break
		if ok:
			return q
	return p

func _spill() -> void:
	for e: Dictionary in carry.duplicate():
		_drop_entry(e)
	spills += 1
	tilt = 0.0
	_mop_t = float(Difficulty.pick(MOP_S, EASY_MOP_S))
	if not _forgive():
		chain = 0
	var at: Vector3 = player.global_position
	StageShell.impact(self, "heavy", {"pos": at + Vector3(0.0, 0.4, 0.0)})
	GameFX.play_sfx("miss", -4.0)
	GameFX.flash(GameFX.FPT_RED, 0.3, 0.35)
	GameFX.popup("ĐỔ CƠM! Cô Ba: \"TRỜI ƠI CƠM CỦA TUI!\"", GameFX.FPT_RED, 28, 1.8)
	_say("Đổ rồi! Lau vội cho sạch rồi quay lại quầy lấy khay mới. Phiếu vẫn đang chạy giờ!", GameFX.FPT_RED)
	# Vũng cơm trên sàn
	var puddle := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.6
	pm.bottom_radius = 0.6
	pm.height = 0.03
	puddle.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#F5E6C8")
	puddle.material_override = mat
	puddle.position = player.position + Vector3(0.0, 0.1, -0.6)
	hall.add_child(puddle)
	_puddles.append(puddle)
	_refresh_board()


func _process(delta: float) -> void:
	if is_stage_ended:
		return
	match phase:
		Phase.SERVE, Phase.TO_SHOP:
			if _cut_t > 0.0:
				_vip_cut(delta)
				return
			if hold > 0.0 and _holding(delta):
				return
			time_left -= delta
			_process_walk(delta)
			_process_npcs(delta)
			_process_tray(delta)
			if phase == Phase.SERVE:
				_process_tickets(delta)
			_point_way()
			if is_stage_ended:
				return
			if not choice.is_empty() and player.position.distance_to(COUNTER_FRONT) > COUNTER_M + 0.8:
				_close_choice()
				_say(T_COUNTER, GameFX.FPT_YELLOW)
			_update_camera(delta)
			var s: int = int(ceil(time_left))
			if s != _shown_s:
				_shown_s = s
				_refresh_mission()
			if time_left <= 0.0:
				_fail_stage("HẾT GIỜ NGHỈ TRƯA! Còn phiếu chưa giao, cô Ba lắc đầu: \"Lần sau lẹ lên em!\"" if phase == Phase.SERVE
					else "HẾT GIỜ! Cóc Mart đóng quầy trước khi bạn tới.")
		Phase.SHOP:
			time_left -= delta
			shop_timer_bar.value = time_left / shop_len * 100.0
			if time_left <= 0.0:
				_fail_stage("HẾT GIỜ! Thu ngân Cóc Mart: \"Em ơi 13:00 vào lớp rồi, tính tiền chưa?\"")


## The start of the shift: time to read the line and the board. A key, a step (a direction already held) or a bot ends it.
func _holding(delta: float) -> bool:
	hold = hold - delta if bot.is_empty() else 0.0
	if hold <= 0.0:
		return false
	_process_walk(delta)
	_process_npcs(delta)
	_update_camera(delta)
	if Vector2(player.velocity.x, player.velocity.z).length() > 0.1:
		hold = 0.0
	return true


## Mr.T comes to his table: the camera shows him and every clock stands still.
func _vip_cut(delta: float) -> void:
	_cut_t -= delta
	var at: Vector3 = (friends[int(VIP_ORDER["no"])] as Dictionary)["root"].global_position
	camera.global_position = at + Vector3(-1.1, 1.8, -3.4)
	camera.look_at(at + Vector3(0.0, 1.6, 0.0), Vector3.UP)
	if _cut_t <= 0.0:
		_update_camera(1.0)


func _process_walk(delta: float) -> void:
	var dir := Vector3.ZERO
	var careful: bool = false
	var brace: bool = false
	if bot.is_empty():
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			dir.z -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			dir.z += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			dir.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			dir.x += 1.0
		careful = Input.is_key_pressed(KEY_SHIFT)
		brace = Input.is_key_pressed(KEY_SPACE)
	else:
		dir = bot["dir"]
		careful = bool(bot.get("careful", false))
		brace = bool(bot.get("brace", false))
	_bracing = brace and not carry.is_empty()
	_mop_t = maxf(0.0, _mop_t - delta)
	if _bracing or _mop_t > 0.0:
		dir = Vector3.ZERO
	dir = dir.normalized()
	var speed: float = WALK_SPEED_FREE if carry.is_empty() else (WALK_SPEED * CAREFUL_K if careful else WALK_SPEED)
	player.velocity.x = move_toward(player.velocity.x, dir.x * speed, delta * 30.0)
	player.velocity.z = move_toward(player.velocity.z, dir.z * speed, delta * 30.0)
	player.velocity.y = -1.0
	player.move_and_slide()
	player.global_position.x = clampf(player.global_position.x, -HALL_HALF.x, HALL_HALF.x)
	player.global_position.z = clampf(player.global_position.z, -HALL_HALF.y, HALL_HALF.y)
	if dir != Vector3.ZERO:
		player_visual.rotation.y = lerp_angle(player_visual.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, delta * 12.0))
	CharacterBuilder.set_speed(player_visual, Vector2(player.velocity.x, player.velocity.z).length())
	bump_cooldown = maxf(0.0, bump_cooldown - delta)


## The load of what is carried now.
func load_k() -> float:
	var soup: bool = false
	for e: Dictionary in carry:
		soup = soup or (bool((e["t"] as Dictionary)["soup"]) and bool(level_data()["soup"]))
	return load_factor(carry.size(), soup)


func _process_tray(delta: float) -> void:
	if carry.is_empty():
		if balance_bar.value != 50.0:
			balance_bar.value = 50.0
			GameFX.set_bar_color(balance_bar, GameFX.FPT_GREEN)
		return
	var speed_k: float = Vector2(player.velocity.x, player.velocity.z).length() / WALK_SPEED
	var rate: float = tilt_rate(speed_k, load_k(), _bracing)
	var side: float = signf(tilt) if absf(tilt) > 2.0 else (-1.0 if player.velocity.x > 0.0 else 1.0)   # it lags behind the walk
	tilt = side * clampf(absf(tilt) + rate * delta, 0.0, 100.0)
	tray_shake = maxf(0.0, tray_shake - delta * 3.0)
	tray_mesh.rotation.z = deg_to_rad(tilt * 0.35) + sin(Time.get_ticks_msec() * 0.05) * tray_shake * 0.2
	balance_bar.value = 50.0 + tilt * 0.5
	var danger: float = absf(tilt) / 100.0
	GameFX.set_bar_color(balance_bar, GameFX.FPT_GREEN if danger < 0.5 else (GameFX.FPT_YELLOW if danger < 0.75 else GameFX.FPT_RED))
	if danger >= 0.75 and not _warned:
		balance_hint.add_theme_color_override("font_color", GameFX.FPT_RED)
		GameFX.play_sfx("beep", -8.0)
	elif danger < 0.75 and _warned:
		balance_hint.add_theme_color_override("font_color", Color("#BDC3C7"))
	_warned = danger >= 0.75
	if danger >= 1.0:
		_spill()


func _update_camera(delta: float) -> void:
	# Trong nhà (trần 3.4 m) camera hạ thấp sau lưng; ra hiên camera nâng cao nhìn xuống
	var p: Vector3 = player.global_position
	var indoor: float = clampf((2.6 - p.z) / 2.5, 0.0, 1.0)
	_back = move_toward(_back, 0.0 if carry.is_empty() else 1.0, delta * 1.5)      # the way to the tables is towards the camera
	var offset: Vector3 = Vector3(0.0, 7.5, 7.5).lerp(Vector3(0.0, 2.75, 3.9 + 2.3 * _back), indoor)
	# a campus column between the two would hide the player: the camera comes in front of it
	if indoor > 0.5 and _cam_ray != null:
		_cam_ray.from = p + Vector3(0.0, 1.6, 0.0)
		_cam_ray.to = p + offset
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_cam_ray)
		if not hit.is_empty() and _back > 0.0:     # with a tray: past the column on one side, so the arrow stays in view
			for side: float in [_cam_side, -_cam_side]:
				var beside: Vector3 = offset + Vector3(CAM_ASIDE * side, 0.0, 0.0)
				_cam_ray.to = p + beside
				if get_world_3d().direct_space_state.intersect_ray(_cam_ray).is_empty():
					_cam_side = side
					offset = beside
					hit = {}
					break
			_cam_ray.to = p + offset
		if not hit.is_empty():
			var k: float = maxf(0.3, _cam_ray.from.distance_to(hit["position"]) / _cam_ray.from.distance_to(_cam_ray.to) - 0.12)
			offset = Vector3(0.0, 1.6, 0.0).lerp(offset, k)
	camera.global_position = camera.global_position.lerp(p + offset, minf(1.0, delta * 6.0))
	var look: Vector3 = p + Vector3(0.0, 0.8, -0.5).lerp(Vector3(0.0, 0.9, -3.0), indoor)
	camera.look_at(look, Vector3.UP)

# ===========================================================================
# PHA 2: CÓC MART 24H
# ===========================================================================
func _start_to_shop() -> void:
	phase = Phase.TO_SHOP
	time_left = maxf(time_left, 20.0)
	mission_label.add_theme_color_override("font_color", GameFX.FPT_GREEN)
	_refresh_mission()
	balance_panel.visible = false
	board_panel.visible = false
	_say("Đi tới Cóc Mart bên phải rồi bấm [E]", GameFX.FPT_GREEN)

func _open_shop() -> void:
	phase = Phase.SHOP
	shop_len = shop_time()
	time_left = shop_len
	if StageShell.level() >= 5:
		budget = int(HARD_SHOP["budget"])
		target_energy = int(HARD_SHOP["energy"])
		target_sanity = int(HARD_SHOP["sanity"])
	else:
		budget = [30, 40, 50][rng.randi() % 3]
		target_energy = TARGET_ENERGY
		target_sanity = TARGET_SANITY
	basket.clear()
	_say("")
	_build_shop_ui()
	shop_panel.visible = true
	GameFX.play_sfx("cash", -2.0)
	mission_label.text = "CÓC MART: ngân sách %dk · cần Năng lượng %d và Tinh thần %d" % [budget, target_energy, target_sanity]

func _build_shop_ui() -> void:
	for c: Node in [buy_noodles_btn, buy_drink_btn, finish_shop_btn]:
		c.visible = false
	shop_panel.custom_minimum_size = Vector2(960, 560)
	shop_title.text = "CÓC MART 24H FPTU · NGÂN SÁCH %dk · %d GIÂY" % [budget, int(shop_len)]
	if _shop_body != null:               # a retried shift builds the shelf again
		_shop_body.free()
	shop_cards.clear()
	basket_buttons.clear()
	_shop_body = VBoxContainer.new()
	_shop_body.add_theme_constant_override("separation", 8)
	shop_vbox.add_child(_shop_body)
	shop_timer_bar = GameFX.make_bar(100.0, Color("#E74C3C"), 10)
	_shop_body.add_child(shop_timer_bar)
	var hint := GameFX.make_label("Mục tiêu: NĂNG LƯỢNG ≥ %d và TINH THẦN ≥ %d, không vượt %dk." % [target_energy, target_sanity, budget], 14, Color("#BDC3C7"))
	_shop_body.add_child(hint)
	var keys_hint := GameFX.make_label("[←→↑↓] chọn món · [ENTER] thêm vào giỏ · [BACKSPACE] bỏ món cuối · [TAB] sang giỏ · [SPACE] trả tiền   (chuột: kéo thả / double-click)", 13, GameFX.FPT_YELLOW)
	_shop_body.add_child(keys_hint)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	_shop_body.add_child(hb)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(grid)
	for item: Dictionary in SHOP_ITEMS:
		var card := ShopCard.new()
		card.item = item
		card.stage = self
		card.custom_minimum_size = Vector2(150, 110)
		card.add_theme_stylebox_override("panel", GameFX.make_panel_style(Color("#2ECC71"), Color(0.05, 0.1, 0.08, 0.98), 8))
		card.tooltip_text = "Kéo vào giỏ hoặc double-click"
		var vb := VBoxContainer.new()
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(vb)
		vb.add_child(GameFX.make_label(String(item["name"]), 15, Color.WHITE))
		vb.add_child(GameFX.make_label("%dk" % item["price"], 20, Color("#F1C40F")))
		var stat: PackedStringArray = []
		if int(item["energy"]) != 0:
			stat.append("Năng lượng %+d" % int(item["energy"]))
		if int(item["sanity"]) != 0:
			stat.append("Tinh thần %+d" % int(item["sanity"]))
		vb.add_child(GameFX.make_label("\n".join(stat), 13, Color("#74B9FF")))
		grid.add_child(card)
		shop_cards.append(card)

	var basket_panel := BasketDrop.new()
	basket_panel.stage = self
	basket_panel.custom_minimum_size = Vector2(300, 320)
	basket_panel.add_theme_stylebox_override("panel", GameFX.make_panel_style(GameFX.UI_DEFAULT, Color(0.1, 0.07, 0.03, 0.98), 8))
	hb.add_child(basket_panel)
	var bvb := VBoxContainer.new()
	bvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	basket_panel.add_child(bvb)
	bvb.add_child(GameFX.make_label("GIỎ HÀNG (thả vào đây)", 16, GameFX.ui_accent()))
	basket_list = VBoxContainer.new()
	basket_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bvb.add_child(basket_list)
	totals_label = GameFX.make_label("", 14, Color.WHITE)
	bvb.add_child(totals_label)
	pay_btn = Button.new()
	pay_btn.text = "THANH TOÁN"
	pay_btn.custom_minimum_size = Vector2(0, 44)
	pay_btn.focus_mode = Control.FOCUS_NONE
	pay_btn.pressed.connect(_on_pay_pressed)
	bvb.add_child(pay_btn)
	shop_focus_idx = 0
	shop_focus_zone = 0
	_refresh_basket()
	_refresh_shop_focus()

func add_to_basket(item: Dictionary) -> void:
	if phase != Phase.SHOP:
		return
	var total: int = _basket_total("price") + int(item["price"])
	if total > budget:
		GameFX.play_sfx("error", -4.0)
		GameFX.popup("Thu ngân: 'Thiếu %dk rồi em ơi!'" % (total - budget), GameFX.FPT_RED, 24, 1.0)
		return
	if basket.size() >= BASKET_MAX:
		GameFX.play_sfx("error", -4.0)
		GameFX.popup("Giỏ đầy rồi (tối đa %d món)!" % BASKET_MAX, GameFX.FPT_RED, 22, 0.9)
		return
	basket.append(item)
	GameFX.play_sfx("pop", -4.0)
	_refresh_basket()

func remove_from_basket(idx: int) -> void:
	if idx >= 0 and idx < basket.size():
		basket.remove_at(idx)
		GameFX.play_sfx("tick", -6.0)
		_refresh_basket()

func _basket_total(key: String) -> int:
	var s: int = 0
	for it: Dictionary in basket:
		s += int(it[key])
	return s

func _refresh_basket() -> void:
	for c: Node in basket_list.get_children():
		c.queue_free()
	basket_buttons.clear()
	for i: int in range(basket.size()):
		var it: Dictionary = basket[i]
		var b := Button.new()
		b.text = "%s – %dk  [bỏ]" % [it["name"], it["price"]]
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_remove_idx.bind(i))
		basket_list.add_child(b)
		basket_buttons.append(b)
	var money: int = _basket_total("price")
	var e: int = _basket_total("energy")
	var s: int = _basket_total("sanity")
	var ok: bool = e >= target_energy and s >= target_sanity and money <= budget
	totals_label.text = "%dk / %dk\nNăng lượng %d/%d %s\nTinh thần %d/%d %s" % [money, budget, e, target_energy, "(đủ)" if e >= target_energy else "", s, target_sanity, "(đủ)" if s >= target_sanity else ""]
	totals_label.add_theme_color_override("font_color", Color("#2ECC71") if ok else Color.WHITE)
	pay_btn.disabled = not ok
	pay_btn.text = "THANH TOÁN %dk – ĐỦ COMBO!" % money if ok else "CHƯA ĐỦ CHỈ SỐ / VƯỢT NGÂN SÁCH"

func _remove_idx(i: int) -> void:
	remove_from_basket(i)

func _on_pay_pressed() -> void:
	if phase != Phase.SHOP or pay_btn.disabled:
		return
	for it: Dictionary in basket:
		match str(it["id"]):
			"monster": StageManager.add_item("monster", 1)
			"coffee": StageManager.add_item("coffee", 1)
			"banh_bao": StageManager.add_item("banh_bao", 1)
	_pack_lunch()
	GameFX.play_sfx("cash")
	_complete_stage()


## A class pays in lunch (spec 8.5): what the bag takes of the basket becomes real 12.1 items. A full bag refuses.
func _pack_lunch() -> void:
	bagged.clear()
	bag_refused = 0
	if StageShell.class_id() == "":
		return
	for it: Dictionary in basket:
		var dish: String = String(BAG_DISH.get(String(it["id"]), ""))
		if dish == "":
			continue
		if Buffs.bag_add(dish):
			bagged.append(dish)
		else:
			bag_refused += 1


func _bag_text() -> String:
	if StageShell.class_id() == "":
		return "Quái Thú x%d · Cà phê x%d · Bánh bao x%d" % [StageManager.item_count("monster"), StageManager.item_count("coffee"), StageManager.item_count("banh_bao")]
	var bits: PackedStringArray = []
	if not bagged.is_empty():
		var names: PackedStringArray = []
		for d: String in bagged:
			names.append(String(ShopData.dish(d)["name"]))
		bits.append(T_BAG_IN % ", ".join(names))
	if bag_refused > 0:
		bits.append(T_BAG_LEFT % bag_refused)
	return " · ".join(bits) if not bits.is_empty() else "ăn hết tại quầy, không có món mang đi"

# ===========================================================================
# KẾT THÚC
# ===========================================================================
func _basket_ok() -> bool:
	return _basket_total("price") <= budget and _basket_total("energy") >= target_energy and _basket_total("sanity") >= target_sanity


## The points of the shop: the time left and the money left.
func shop_score() -> int:
	return int(maxf(0.0, time_left) / shop_len * 250.0) + maxi(0, budget - _basket_total("price")) * 8


func serve_score() -> int:
	return score_phase1 + maxi(0, PTS_CLEAN - spills * PTS_SPILL)


func _complete_stage() -> void:
	if is_stage_ended:
		return
	is_stage_ended = true
	has_won = true
	phase = Phase.DONE
	shop_panel.visible = false
	_say("")
	var money_left: int = budget - _basket_total("price")
	var score: int = serve_score() + shop_score()
	var th: Vector3 = rank_thresholds()
	var rank: String = GameFX.rank_for(float(score), th.x, th.y, th.z)
	GameFX.play_sfx("res://assets/audio/victory_fanfare.wav", 2.0)
	GameFX.flash(GameFX.FPT_GREEN, 0.4, 0.5)
	var served_all: bool = orders_done >= queue.size()
	StageShell.finish(StageManager.StageID.STAGE_5_CANTEEN, {"won": true, "rank": rank, "score": score, "host": self,
		"title": "Căn tin · cấp %d" % StageShell.level(),
		"detail": "spills=%d bumps=%d lost=%d wrong=%d tips=%d basket=%d money_left=%d" % [spills, bumps, lost, wrongs, tips, basket.size(), money_left],
		"lines": [["Giao đơn", "%d/%d" % [orders_done, queue.size()], "" if served_all else "không mất phiếu nào"],
			["Tiền boa", "%d · chuỗi dài nhất x%d" % [tips, best_chain], "giao liền mạch, đừng để đứt chuỗi" if best_chain < queue.size() and served_all else ""],
			["Đổ cơm", "%d lần · va người %d lần%s" % [spills, bumps, " · nhầm khay %d lần" % wrongs if wrongs > 0 else ""], "không đổ cơm" if spills > 0 else ""],
			["Cóc Mart", "%d món, còn dư %dk" % [basket.size(), money_left], "mua lẹ hơn" if spills == 0 and served_all else ""],
			["Túi đồ", _bag_text(), ""]],
		"next": func() -> void: StageManager.change_stage(StageManager.StageID.STAGE_6_CAPSTONE)})

func _fail_stage(reason: String) -> void:
	if is_stage_ended:
		return
	is_stage_ended = true
	phase = Phase.DONE
	shop_panel.visible = false
	_say("")
	GameFX.play_sfx("res://assets/audio/absent_gameover.wav", 2.0)
	StageShell.finish(StageManager.StageID.STAGE_5_CANTEEN, {"won": false, "score": score_phase1, "host": self,
		"title": "Căn tin · cấp %d" % StageShell.level(), "detail": reason, "tip": reason,
		"lines": [["Giao đơn", "%d/%d" % [orders_done, queue.size()], ""], ["Đổ cơm", "%d lần" % spills, ""], ["Mất phiếu", "%d" % lost, ""]]})


## Tools (tools/shots): the shift again at level n; the walkers and the tickets from a fixed seed.
func restart_at(n: int, sd: int = 5) -> void:
	StageShell.force_level = n
	rng.seed = sd
	start_session()
	hold = 0.0


## Tools (tools/shots): one posed moment: "choice" the noted trays, "vip" Mr.T sits down, "stack" two trays, "card".
func shot_pose(what: String) -> void:
	restart_at(3 if what == "choice" else 5, 9)
	match what:
		"choice":
			player.position = COUNTER_FRONT
			for t: Dictionary in board:
				if String(t["note"]) != "" and choice.is_empty():
					picked = t
					_at_counter()
		"vip":
			for t: Dictionary in queue:
				if bool(t["vip"]):
					board.erase(board[0])
					t["state"] = Ticket.WAIT
					queue.push_front(t)
					queue.remove_at(queue.rfind(t))
					break
			_open_next()
			_cut_t = 600.0
		"stack":
			for t: Dictionary in board.slice(0, 2):
				_take_tray(t, true)
			player.position = Vector3(-5.0, 0.0, -4.4)
			player_visual.rotation.y = 0.6
		"walkers":
			player.position = Vector3(-1.0, 0.0, 8.0)
			_take_tray(board[0], true)
			for n: Dictionary in npcs:
				n["pause"] = 2.0 + tell_s()
				n["told"] = false
		"card":
			orders_done = queue.size()
			tips = 640
			best_chain = 5
			score_phase1 = 2300
			basket.assign([SHOP_ITEMS[0], SHOP_ITEMS[1]])
			budget = 50
			shop_len = shop_time()
			time_left = 20.0
			_complete_stage()
