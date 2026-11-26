# File: res://scripts/Stage2_Parking.gd
# MÀN 2: "TRỄ HỌC!" (Wave 9 stream dojo, spec 2026-11-17-waves-8-9-master-design.md 8.2). The parking duel is retired
# (the card swipe, the rival, the bay check); the scene opens straight into the run, in the same campus as Màn 1
# (FPTUCampusBuilder at the origin): the three-lane auto-runner along a Path3D from the parked bike's bay, along the
# parking lane, through the back gap and the courtyard, into the glass atrium, up the indoor stairs to Lab 402.
# A designed RUN_TIME s (Dễ: RUN_TIME_EASY):
#   - the first stretch: the obstacle rhythm (students, a lecturer, carts, banners, wet floors), with a line of paper cups
#     marking the safe lane (each one +CUP_S s);
#   - the set piece at the atrium: a class just let out crosses all three lanes; a painted "NHẢY!" strip in front of it:
#     a jump on the strip is a long jump that clears the crowd, any other way through is a stumble;
#   - the stairs: students coming down faster, one janitor's "SÀN ƯỚT" sign hung across to slide under.
#   The runner: RUN_SPEED / SPRINT_SPEED (stamina: the sprint drain over Perks "sprint_time", the regen times
#   "stamina_regen"), on the stairs STAIR_SPEED_K of it (a climb: the stairs are 22-40 s);
#   a student stands until the runner is NPC_WAKE_M away, then walks at him; a jump or a slide must hold from an
#   obstacle's front edge to its middle; a stumble stops him STUMBLE_S (a wet floor SLIP_S) and costs STUMBLE_STAMINA.
#   Tuned with tests/sim_run.gd (sloppy bot, mean fails before the first in-time run, 16 seeds): Thường perks off 1.19,
#   PERKS_ALL=1 0.88 (RUN_TIME 39: at 40 the sprint perks left 0.31); Dễ 0.06; the clean bot 38.5 s, no stumble, rank S.
#   [A/D] lanes, [SPACE] jump, [S] slide, [SHIFT] sprint (stamina), [Q] a carried Quái Thú; the vending machine of Cóc
#   Mart 24h by the bay is a stall: [E] while passing buys a Quái Thú (ShopData "quai_thu" at the stall price, through
#   ShopHost.purchase_dish: stamina full, 3 s of free sprint, the "Hăng máu" buff).
# Where it plays: the free mode (the hub, the KHÁM PHÁ CAMPUS hotspot "CHẠY LÊN LỚP · kỷ lục ...") ends on StageShell's
# card (in time = a pass); in the story, run_first() plays it before the first campus classroom class of a day
# (RUN_CLASSES: Lớp học, the class that reads StageShell.late() / free_misses()): at the door in time "ĐÚNG GIỜ" (+20 CV,
# the class gets one free miss), late "TRỄ 5 PHÚT" (the class starts one life down), [Tab] held WarmUp.HOLD_S skips it
# (no bonus, no penalty); then StoryDirector.launch_class starts the class. The best time is
# Progress stat RECORD_STAT (min).
class_name Stage2_Parking
extends Node3D

signal stage_completed()

@onready var timer_label: Label = $HUD/TopBar/TimerPanel/TimerLabel
@onready var mission_label: Label = $HUD/TopBar/MissionPanel/MissionLabel
@onready var stamina_panel: PanelContainer = $HUD/StaminaPanel
@onready var stamina_bar: ProgressBar = $HUD/StaminaPanel/VBox/StaminaBar
@onready var stamina_label: Label = $HUD/StaminaPanel/VBox/StaminaLabel
@onready var prompt_panel: PanelContainer = $HUD/PromptPanel
@onready var prompt_label: Label = $HUD/PromptPanel/PromptLabel
@onready var modal_overlay: ColorRect = $HUD/ModalOverlay
@onready var env_root: Node3D = $Environment
@onready var target_spot: Area3D = $Environment/TargetParkingSpot
@onready var player_bike: CharacterBody3D = $PlayerBike
@onready var campus_root: Node3D = $Environment/CampusBuildingRoot
@onready var staircase_root: Node3D = $Environment/StaircaseRoot
@onready var hud: CanvasLayer = $HUD

const STAGE_ID: int = 2
const GATE_U: float = FPTUCampusBuilder.WEST_GATE_U       # cổng tây thật (u = 181) = cổng bãi xe máy
const RUN_TIME: float = 39.0
const RUN_TIME_EASY: float = 48.0
const LANE_OFFSET: float = 1.5
const RUN_SPEED: float = 5.0
const SPRINT_SPEED: float = 7.5
const STAIR_NPC_SPEED: float = 4.6       # the stairs: students coming down faster than the 3.2 m/s of the flat
const NPC_SPEED: float = 3.2
const NPC_WAKE_M: float = 10.0           # a student stands chatting until the runner is this close, then walks at him
                                         #   (he meets the runner a few metres before his mark, in the gap its cups show)
const JUMP_DURATION: float = 0.62
const LONG_JUMP_S: float = 1.45          # a jump on the "NHẢY!" strip: long and high enough to clear the crowd
const SLIDE_DURATION: float = 0.68
const STAIR_SPEED_K: float = 0.42        # the stairs: a climb, the path speed is this share of the flat's (run and sprint)
const STUMBLE_S: float = 2.4             # a stumble stops the runner this long (a wet floor: SLIP_S)
const SLIP_S: float = 1.6
const STUMBLE_STAMINA: float = 25.0      # ...and costs this much stamina
const CUPS_PER_GAP: int = 2
const CUP_S: float = 0.3                 # each paper cup gives back this many seconds
const CROWD_HALF: float = 1.8            # the crowd's depth along the route (half), all three lanes
const STRIP_M: float = 5.2               # the strip: 0.8 s at RUN_SPEED in front of the crowd
const CROWD_AFTER_LOBBY_M: float = 8.0   # the crowd crosses this far past the lobby checkpoint (inside the atrium)
const MACHINE_AT := Vector3(167.5, 0.0, 100.9)   # Cóc Mart's vending machine at the canopy edge of row A, facing the lane
const BUY_NEAR_M: float = 6.0            # [E] buys while the runner is this close to the machine
const ON_TIME_CV: int = 20
const END_HOLD_S: float = 1.6            # the story run's "ĐÚNG GIỜ" / "TRỄ 5 PHÚT" banner before the class starts
const RECORD_STAT: String = "run_lab402_best"
const RUN_CLASSES: Array[String] = ["lop_hoc"]   # the classes that read StageShell.late() / free_misses()
const T_TITLE: String = "TRỄ HỌC! CHẠY LÊN LAB 402"
const T_ON_TIME: String = "ĐÚNG GIỜ!"
const T_LATE: String = "TRỄ 5 PHÚT"
const T_SKIP: String = "giữ [Tab] bỏ qua"   # held WarmUp.HOLD_S, as in the warm-ups
const T_TIP: String = "Đi theo hàng ly giấy là làn an toàn; tới sảnh nhảy đúng trên vạch NHẢY!"

var spot_candidates: Array[Vector3] = FPTUCampusBuilder.parking_spot_candidates()
var campus_mats: Dictionary = {}
var run_time: float = RUN_TIME
var time_left: float = RUN_TIME
var elapsed_total: float = 0.0
var is_phase_2: bool = true              # (kept for old readers: the run is the whole stage now)
var is_stage_ended: bool = false
var has_won: bool = false
var on_time: bool = false
var prompt_timer: float = 0.0
var spot_idx: int = 0
var monster_can: Node3D
var machine_offset: float = -1.0         # the route offset beside the vending machine
var bought: bool = false
## Story: the class that follows the run ({} in the free mode): {"class", "level", "xf"}.
var run_for: Dictionary = {}
var _end_t: float = -1.0
## Tests and sims: no card, no class launch, no music.
var sim: bool = false
## Tests and sims: true = the sim holds sprint (Input is not read).
var sprint_override: Variant = null

# --- the run (Path3D through the campus) ---
var run_curve: Curve3D
var run_length: float = 1.0
var run_progress: float = 0.0
var run_speed_cur: float = 0.0
var lane: int = 0
var lane_x: float = 0.0
var runner_body: Node3D
var runner_visual: Node3D
var runner_left_leg: Node3D
var runner_right_leg: Node3D
var runner_left_arm: Node3D
var runner_right_arm: Node3D
var runner_clip: String = ""
var jump_t: float = -1.0
var long_jump: bool = false
var slide_t: float = -1.0
var stumble_timer: float = 0.0
var exhausted_timer: float = 0.0
var free_sprint_timer: float = 0.0
var tab_override: Variant = null          # tests: true / false holds or releases [Tab] (the story run's skip)
var _tab_t: float = 0.0
var heart_sfx_timer: float = 0.0
var stamina: float = 100.0
var stumbles: int = 0
var dodges: int = 0
var cups: int = 0
var obstacles: Array[Dictionary] = []
var cup_list: Array[Dictionary] = []
var checkpoints: Array[Dictionary] = []
var crowd_at: float = -1.0               # the crowd's route offset (its centre)
var stairs_at: float = -1.0              # the stairs start (route offset)
var run_cam: Camera3D
var route_points: Array[Vector3] = []
var hud_run_panel: PanelContainer
var run_progress_bar: ProgressBar
var monster_label: Label
var end_panel: PanelContainer
var end_label: Label


func _ready() -> void:
	modal_overlay.visible = false
	prompt_panel.visible = false
	HudSlots.claim(stamina_panel, HudSlots.BOTTOM_LEFT, 0, {"fit": true})   # the bottom messages never cover the stamina
	HudSlots.claim(prompt_panel, HudSlots.BOTTOM_CENTER, 1, {"fit": true})
	target_spot.visible = false
	target_spot.monitoring = false
	run_for = _story_run()
	run_time = float(Difficulty.pick(RUN_TIME, RUN_TIME_EASY))
	_build_world()
	_park_bike()
	_build_monster_machine()
	_build_run_hud()
	GameFX.upgrade_scene_visuals(self, "morning")
	GameFX.music_play("stage2_parking", 0.35)
	start_run()


## The story's run context (run_first set it) or {}.
func _story_run() -> Dictionary:
	var sm: Node = get_node_or_null("/root/StageManager")
	if sm == null:
		return {}
	var ctx: Variant = sm.get("story_context")
	if ctx is Dictionary and (ctx as Dictionary).has("run"):
		return ((ctx as Dictionary)["run"] as Dictionary).duplicate()
	return {}


## The parked bike stays in its bay under the canopy (the hero just rode in from Màn 1).
func _park_bike() -> void:
	if player_bike == null:
		return
	var sp: Vector3 = spot_candidates[spot_idx]
	player_bike.set("is_controls_locked", true)
	player_bike.global_position = Vector3(sp.x, 0.4, sp.z)
	player_bike.rotation.y = 0.0
	if player_bike.has_method("park"):
		player_bike.call("park")


# ===========================================================================
# STORY: THE RUN BEFORE THE FIRST CLASSROOM CLASS OF A DAY
# ===========================================================================
## Called by StoryClasses._go before it launches class `id` (by path: this script uses autoloads). true = the run starts
## now and launches the class when it ends; false = no run (not a classroom class, no story, not a free beat, or today's
## run is done): the caller launches the class itself.
static func run_first(id: String, lv: int, xf: Variant) -> bool:
	if not (id in RUN_CLASSES):
		return false
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return false
	var sd: Node = tree.root.get_node_or_null("StoryDirector")
	var sm: Node = tree.root.get_node_or_null("StageManager")
	if sd == null or sm == null or not bool(sd.get("active")) or not bool(sd.call("in_free_beat")):
		return false
	if String(sd.get("step")) != StoryMissions.FREE_DAY and bool(sd.call("slot_used")):
		return false                         # launch_class would refuse the class: no run either
	var day: int = int(sd.get("day"))
	var flags: Dictionary = sd.get("flags")
	if int(flags.get("run_day", -1)) == day:
		return false
	flags["run_day"] = day
	sm.set("story_context", {"run": {"class": id, "level": lv, "xf": xf}})
	sm.call("start_stage_from_roam", STAGE_ID, xf)
	return true


# ===========================================================================
# INPUT
# ===========================================================================
func _unhandled_input(event: InputEvent) -> void:
	if is_stage_ended:
		return
	if not (event is InputEventKey and event.is_pressed() and not event.is_echo()):
		return
	match (event as InputEventKey).physical_keycode:
		KEY_A, KEY_LEFT:
			press("left")
		KEY_D, KEY_RIGHT:
			press("right")
		KEY_SPACE, KEY_W, KEY_UP:
			press("jump")
		KEY_S, KEY_DOWN:
			press("slide")
		KEY_Q:
			_try_drink_monster()
		KEY_E:
			try_buy()


## One input of the runner ("left", "right", "jump", "slide"): the keys and the sims call it.
func press(what: String) -> void:
	if is_stage_ended or runner_body == null:
		return
	match what:
		"left":
			if lane > -1:
				lane -= 1
				GameFX.play_sfx("tick", -8.0)
		"right":
			if lane < 1:
				lane += 1
				GameFX.play_sfx("tick", -8.0)
		"jump":
			if jump_t < 0.0 and slide_t < 0.0 and stumble_timer <= 0.0 and exhausted_timer <= 0.0:
				jump_t = 0.0
				long_jump = on_strip()
				GameFX.play_sfx("jump", -6.0, 0.85 if long_jump else 1.0)
				if long_jump:
					GameFX.popup("NHẢY XA!", GameFX.FPT_YELLOW, 30, 0.6)
		"slide":
			if slide_t < 0.0 and jump_t < 0.0 and stumble_timer <= 0.0:
				slide_t = 0.0
				GameFX.play_sfx("slide", -8.0)


## Tools (tools/shots): the runner put a little before `where` ("crowd": the strip in front of the class let out), the
## obstacles near it out of the way.
func shot_at(where: String) -> void:
	if where != "crowd" or crowd_at < 0.0:
		return
	var front: float = crowd_at - CROWD_HALF
	for ob: Dictionary in obstacles:
		if not bool(ob["crowd"]) and absf(float(ob["progress"]) - crowd_at) < 30.0:
			ob["hit"] = true
			(ob["node"] as Node3D).visible = false
	run_progress = front - STRIP_M - 2.0
	run_speed_cur = RUN_SPEED
	lane = 0


## The runner is on the painted "NHẢY!" strip in front of the crowd.
func on_strip() -> bool:
	if crowd_at < 0.0:
		return false
	var front: float = crowd_at - CROWD_HALF
	return run_progress >= front - STRIP_M and run_progress <= front - 0.3


# ===========================================================================
# HUD
# ===========================================================================
func _say(text: String, color: Color = GameFX.FPT_YELLOW, duration: float = 2.5) -> void:
	prompt_panel.visible = true
	prompt_label.text = text
	prompt_label.modulate = color
	prompt_timer = duration


func _build_run_hud() -> void:
	hud_run_panel = GameFX.anchored_panel(hud, Control.PRESET_CENTER_TOP, Vector2(620, 0), 92)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	hud_run_panel.add_child(vb)
	vb.add_child(GameFX.make_label("BÃI XE → LỐI SAU → SÂN TRONG → SẢNH → CẦU THANG → LAB 402", 13, GameFX.FPT_YELLOW))
	run_progress_bar = GameFX.make_bar(0.0, GameFX.ui_accent(), 16)
	vb.add_child(run_progress_bar)
	monster_label = GameFX.make_label("", 13, Color("#BDC3C7"))
	vb.add_child(monster_label)
	_refresh_monster_label()
	end_panel = PanelContainer.new()
	end_panel.add_theme_stylebox_override("panel", GameFX.make_panel_style(GameFX.FPT_YELLOW, Color(0.07, 0.03, 0.13, 0.94)))
	end_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	end_label = GameFX.make_label("", 44, GameFX.FPT_YELLOW, HORIZONTAL_ALIGNMENT_CENTER)
	end_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	end_panel.add_child(end_label)
	end_panel.visible = false
	hud.add_child(end_panel)
	HudSlots.claim(end_panel, HudSlots.BOTTOM_CENTER, 0, {"fit": true})


func _refresh_monster_label() -> void:
	if not monster_label:
		return
	var n: int = StageManager.item_count("monster")
	var keys: String = "[A/D] LÀN · [SPACE] NHẢY · [S] TRƯỢT · [SHIFT] SPRINT · [Q] QUÁI THÚ x%d" % n
	monster_label.text = keys + ("   ·   " + T_SKIP if not run_for.is_empty() else "")


# ===========================================================================
# THE WORLD: THE REAL CAMPUS (THE SAME BUILDER AS MÀN 1) + ĐƯỜNG D1 + HUTECH
# ===========================================================================
func _build_world() -> void:
	campus_mats = FPTUCampusBuilder.make_materials()
	var gaps: Array = []
	for sp: Vector3 in spot_candidates:
		gaps.append(Vector2(sp.x, sp.z))
	FPTUCampusBuilder.build_authentic_campus(campus_root, Vector3.ZERO, 0.0, {
		"colliders": true,
		"parking_gaps": gaps,
		"skip_barrier_at": GATE_U,
		"grass": true,
		"palms": GameFX.art_style == "vice"
	})
	FPTUCampusBuilder.build_d1_road_piece(campus_root, FPTUCampusBuilder.ROAD_CENTER_V, -80.0, 300.0, campus_mats, 0.0)
	FPTUCampusBuilder.build_hutech(campus_root, FPTUCampusBuilder.hutech_origin_local(), campus_mats, true)

	# Cổng chính (u = 7, góc ĐN) đóng với xe máy sinh viên: thanh chắn + nón + bảng chỉ sang cổng bãi xe (cổng tây)
	var mg: float = FPTUCampusBuilder.MAIN_GATE_U
	var closure := StaticBody3D.new()
	closure.position = Vector3(mg, 0.0, 1.6)
	campus_root.add_child(closure)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(13.0, 2.0, 0.6)
	cs.shape = bs
	cs.position = Vector3(0.0, 1.0, 0.0)
	closure.add_child(cs)
	var mat_stripe := StandardMaterial3D.new()
	mat_stripe.albedo_color = Color("#E74C3C")
	for i: int in range(6):
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.0, 0.12, 0.12)
		seg.mesh = bm
		seg.material_override = mat_stripe if i % 2 == 0 else campus_mats["white"]
		seg.position = Vector3(-5.0 + i * 2.0, 0.95, 0.0)
		closure.add_child(seg)
	for sx: float in [-1.0, 1.0]:
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.04
		cm.bottom_radius = 0.22
		cm.height = 0.7
		cone.mesh = cm
		cone.material_override = campus_mats["orange"]
		cone.position = Vector3(sx * 4.0, 0.35, -0.6)
		closure.add_child(cone)
	var lbl := Label3D.new()
	lbl.text = "CỔNG CHÍNH: Ô TÔ & KHÁCH\nXE MÁY SINH VIÊN → CỔNG BÃI XE D1 (CUỐI ĐƯỜNG, BÊN PHẢI)"
	lbl.font_size = 22
	lbl.outline_size = 8
	lbl.modulate = Color("#F1C40F")
	lbl.position = Vector3(0.0, 2.1, -0.3)
	lbl.rotation_degrees.y = 180.0
	closure.add_child(lbl)

## Cóc Mart 24h's vending machine at the canopy edge by the bay: a stall of ShopData's "quai_thu" ([E] while passing).
func _build_monster_machine() -> void:
	var m: Dictionary = campus_mats
	var kiosk := Node3D.new()
	kiosk.name = "CocMartMachine"
	kiosk.position = MACHINE_AT
	kiosk.rotation_degrees.y = 180.0 # mặt máy (local +Z) quay về +v: nhìn ra làn xe, lưng tựa mái dãy A
	env_root.add_child(kiosk)
	var body := StaticBody3D.new()
	kiosk.add_child(body)
	var bcol := CollisionShape3D.new()
	var bbox := BoxShape3D.new()
	bbox.size = Vector3(1.2, 2.0, 0.9)
	bcol.shape = bbox
	bcol.position = Vector3(0.0, 1.0, -0.45)
	body.add_child(bcol)
	var cab := MeshInstance3D.new()
	var cbm := BoxMesh.new()
	cbm.size = Vector3(1.1, 1.95, 0.8)
	cab.mesh = cbm
	var mat_cab := StandardMaterial3D.new()
	mat_cab.albedo_color = Color("#1E8449")
	mat_cab.roughness = 0.4
	cab.material_override = mat_cab
	cab.position = Vector3(0.0, 0.98, -0.45)
	kiosk.add_child(cab)
	var glass := MeshInstance3D.new()
	var gbm := BoxMesh.new()
	gbm.size = Vector3(0.9, 1.2, 0.04)
	glass.mesh = gbm
	glass.material_override = m["glass"]
	glass.position = Vector3(0.0, 1.25, -0.03)
	kiosk.add_child(glass)
	var light := MeshInstance3D.new()
	var lbm := BoxMesh.new()
	lbm.size = Vector3(1.0, 0.18, 0.05)
	light.mesh = lbm
	light.material_override = m["lamp"]
	light.position = Vector3(0.0, 1.95, -0.03)
	kiosk.add_child(light)
	var tex: Texture2D = FPTUCampusBuilder.load_texture("coc_mart_sign.png")
	if tex:
		var sign := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.0, 0.3)
		sign.mesh = qm
		var mat_s := StandardMaterial3D.new()
		mat_s.albedo_texture = tex
		mat_s.emission_enabled = true
		mat_s.emission_texture = tex
		mat_s.emission_energy_multiplier = 0.5
		sign.material_override = mat_s
		sign.position = Vector3(0.0, 0.45, -0.03)
		kiosk.add_child(sign)
	monster_can = Node3D.new()
	monster_can.position = Vector3(0.0, 1.4, 0.9)
	kiosk.add_child(monster_can)
	var can := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.22
	cm.bottom_radius = 0.22
	cm.height = 0.62
	can.mesh = cm
	var mat_can := StandardMaterial3D.new()
	mat_can.albedo_color = Color("#27AE60")
	mat_can.emission_enabled = true
	mat_can.emission = Color("#2ECC71") * 1.2
	mat_can.metallic = 0.6
	can.material_override = mat_can
	monster_can.add_child(can)
	var lbl := Label3D.new()
	lbl.text = "CÓC MART 24H · QUÁI THÚ %d CV\n[E] MUA KHI CHẠY NGANG" % _quai_thu_price()
	lbl.font_size = 22
	lbl.outline_size = 8
	lbl.modulate = Color("#2ECC71")
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, 3.2, 0.6)
	kiosk.add_child(lbl)


func _quai_thu_price() -> int:
	return ShopUI.price(int(ShopData.dish("quai_thu").get("price", 35)), "stall")


## [E] beside the vending machine: one Quái Thú at the stall price (ShopHost.purchase_dish: the wallet, the wanted check,
## the "Hăng máu" buff), drunk at once: stamina full and 3 s of free sprint. "" = bought, else the refusal shown.
func try_buy() -> String:
	if bought or is_stage_ended or machine_offset < 0.0 or absf(run_progress - machine_offset) > BUY_NEAR_M:
		return "far"
	if monster_can == null or not is_instance_valid(monster_can):
		return "sold_out"                     # bought in an earlier try of this stage: the machine stays empty
	var why: String = ShopHost.purchase_dish("quai_thu", false, null)
	if why != "":
		GameFX.play_sfx("error", -6.0)
		GameFX.popup(why, Color("#BDC3C7"), 22, 1.2)
		return why
	bought = true
	_drink(true)
	if monster_can and is_instance_valid(monster_can):
		var tw := create_tween()
		tw.tween_property(monster_can, "scale", Vector3(0.01, 0.01, 0.01), 0.3)
		tw.tween_callback(monster_can.queue_free)
		monster_can = null
	return ""


# ===========================================================================
# THE RUN (Path3D through the real campus)
# ===========================================================================
func _build_route() -> void:
	var sp: Vector3 = spot_candidates[spot_idx]
	var bu: float = FPTUCampusBuilder.back_gap_u()
	var lane_v: float = FPTUCampusBuilder.PARK_LANE_V
	var g: float = 0.1
	var pts: Array[Vector3] = [Vector3(sp.x, g, sp.z)]
	var cp_back: int = -1
	var cp_lobby: int = -1
	var cp_stair: int = -1
	var court: Rect2 = FPTUCampusBuilder.ring_courtyard_rect()
	var door_v: float = FPTUCampusBuilder.ATRIUM_DOOR_V
	if sp.z > FPTUCampusBuilder.PARK_ROW_B:
		var far_end: float = FPTUCampusBuilder.PARK_CX - FPTUCampusBuilder.PARK_HALF_LEN - 3.0
		var back_walk: float = FPTUCampusBuilder.PARK_ROW_B + 3.6
		pts.append(Vector3(sp.x, g, back_walk))
		pts.append(Vector3(far_end, g, back_walk))
		pts.append(Vector3(far_end, g, lane_v))
	else:
		pts.append(Vector3(sp.x, g, lane_v))
	pts.append(Vector3(bu, g, lane_v))
	pts.append(Vector3(bu, g, FPTUCampusBuilder.RING_V1 + 3.0))
	cp_back = pts.size() - 1
	pts.append(Vector3(bu, g, FPTUCampusBuilder.RING_V1 - FPTUCampusBuilder.LONG_D))
	pts.append(Vector3(bu, g, court.end.y - 8.0))
	var sf: Vector3 = FPTUCampusBuilder.stair_foot()
	var hall_x: float = FPTUCampusBuilder.RING_U1 - FPTUCampusBuilder.SIDE_D - 2.5
	pts.append(Vector3(bu + 16.0, g, door_v))
	pts.append(Vector3(hall_x, g, door_v))
	cp_lobby = pts.size() - 1
	pts.append(Vector3(sf.x - 3.0, g, door_v))
	pts.append(Vector3(sf.x, g, door_v))
	var prof: Array[Vector3] = FPTUCampusBuilder.stair_profile()
	for i: int in range(prof.size()):
		pts.append(prof[i] + Vector3(0.0, 0.05, 0.0))
		if i == 0:
			cp_stair = pts.size() - 1
	var door: Vector3 = FPTUCampusBuilder.lab402_door()
	var top_y: float = prof[prof.size() - 1].y + 0.05
	pts.append(Vector3(door.x, top_y, door.z + 0.7))
	route_points = pts
	run_curve = Curve3D.new()
	run_curve.bake_interval = 0.25
	run_curve.up_vector_enabled = false # Chỉ cần vị trí; tắt bake up-vector để tránh lỗi axis tại góc cua 90°
	for p: Vector3 in pts:
		run_curve.add_point(p)
	run_length = run_curve.get_baked_length()
	var lobby_at: float = run_curve.get_closest_offset(pts[cp_lobby])
	stairs_at = run_curve.get_closest_offset(pts[cp_stair])
	crowd_at = minf(lobby_at + CROWD_AFTER_LOBBY_M, stairs_at - CROWD_HALF - 2.0)
	machine_offset = run_curve.get_closest_offset(Vector3(MACHINE_AT.x, g, lane_v))
	checkpoints = [
		{"progress": run_curve.get_closest_offset(pts[cp_back]), "text": "LỐI VÀO SAU – CĂN TIN E2A & CÓC MART. XUYÊN QUA SÂN TRONG!", "done": false},
		{"progress": lobby_at, "text": "SẢNH: CẢ LỚP VỪA TAN RA · NHẢY TRÊN VẠCH NHẢY!", "done": false},
		{"progress": stairs_at, "text": "CẦU THANG TRONG NHÀ · 105 BẬC LÊN LAB 402! BỨT TỐC!", "done": false}
	]


## A new run from the bay (the scene's start; tests and sims call it again).
func start_run() -> void:
	for ob: Dictionary in obstacles:
		if is_instance_valid(ob["node"]):
			(ob["node"] as Node).queue_free()
	for c: Dictionary in cup_list:
		if is_instance_valid(c["node"]):
			(c["node"] as Node).queue_free()
	if runner_body and is_instance_valid(runner_body):
		runner_body.queue_free()
	if run_cam and is_instance_valid(run_cam):
		run_cam.queue_free()
	obstacles.clear()
	cup_list.clear()
	is_stage_ended = false
	has_won = false
	on_time = false
	_end_t = -1.0
	time_left = run_time
	elapsed_total = 0.0
	stamina = 100.0
	run_progress = 0.0
	run_speed_cur = 0.0
	lane = 0
	lane_x = 0.0
	jump_t = -1.0
	long_jump = false
	slide_t = -1.0
	stumble_timer = 0.0
	exhausted_timer = 0.0
	free_sprint_timer = 0.0
	_tab_t = 0.0
	stumbles = 0
	dodges = 0
	cups = 0
	bought = false
	runner_clip = ""
	if end_panel:
		end_panel.visible = false
	mission_label.text = "TRỄ HỌC! LÊN LAB 402 TRƯỚC 07:30 · THEO HÀNG LY GIẤY · NHẢY TRÊN VẠCH NHẢY!"
	mission_label.add_theme_color_override("font_color", GameFX.ui_accent())
	stamina_panel.visible = true
	stamina_label.text = "THỂ LỰC · GIỮ [SHIFT] CHẠY NHANH"
	hud_run_panel.visible = true
	_refresh_monster_label()
	_build_route()
	_spawn_runner()
	_setup_run_camera()
	_spawn_obstacles()
	_spawn_cups()
	GameFX.flash(Color.WHITE, 0.6, 0.5)
	GameFX.play_sfx("whoosh")
	_say("[A/D] ĐỔI LÀN · [SPACE] NHẢY · [S] TRƯỢT · [SHIFT] SPRINT · [E] MUA QUÁI THÚ Ở MÁY CÓC MART", GameFX.ui_accent(), 4.0)


func _spawn_runner() -> void:
	runner_body = Node3D.new()
	runner_body.name = "Runner"
	staircase_root.add_child(runner_body)
	runner_body.global_position = route_points[0]

	# Nhân vật CharacterBuilder (áo polo FPT, ba lô, mặt thật) – bước chạy do Animator lái theo run_speed_cur
	runner_visual = CharacterBuilder.build({"preset": "player", "seed": 2805, "name": "RunnerVisual", "glasses": false})
	runner_body.add_child(runner_visual)
	runner_left_leg = CharacterBuilder.get_pivot(runner_visual, "thigh_l")
	runner_right_leg = CharacterBuilder.get_pivot(runner_visual, "thigh_r")
	runner_left_arm = CharacterBuilder.get_pivot(runner_visual, "shoulder_l")
	runner_right_arm = CharacterBuilder.get_pivot(runner_visual, "shoulder_r")

func _setup_run_camera() -> void:
	run_cam = Camera3D.new()
	run_cam.fov = 72.0
	run_cam.top_level = true
	staircase_root.add_child(run_cam)
	var fr: Dictionary = _path_frame(0.0)
	var fwd: Vector3 = fr["fwd"]
	run_cam.global_position = runner_body.global_position - fwd * 4.8 + Vector3(0.0, 2.4, 0.0)
	run_cam.look_at(runner_body.global_position + Vector3(0.0, 1.0, 0.0) + fwd * 2.5, Vector3.UP)
	run_cam.current = true

func _path_frame(progress: float) -> Dictionary:
	var p: float = clampf(progress, 0.0, run_length)
	var base: Vector3 = run_curve.sample_baked(p)
	var ahead: Vector3 = run_curve.sample_baked(minf(p + 0.8, run_length))
	var behind: Vector3 = run_curve.sample_baked(maxf(p - 0.8, 0.0))
	var fwd: Vector3 = ahead - behind
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = Vector3(0, 0, -1)
	fwd = fwd.normalized()
	var right: Vector3 = fwd.cross(Vector3.UP).normalized()
	return {"pos": base, "fwd": fwd, "right": right}

## [fraction of the route, lanes, kind]: the first stretch's rhythm (each gap has its paper cups in a free lane), two on
## the way to the atrium, the crowd (at crowd_at, built apart), the stairs: students coming down, one janitor's sign.
const OBSTACLES: Array = [
	[0.05, [0], "npc"], [0.09, [1], "teacher"], [0.13, [-1, 0], "cart"], [0.175, [-1], "npc"],
	[0.215, [-1, 0, 1], "banner"], [0.26, [-1, 0, 1], "puddle"], [0.305, [0], "npc"], [0.345, [0, 1], "cart"],
	[0.385, [-1], "teacher"], [0.44, [1], "npc"], [0.50, [-1, 0], "cart"],
]
const STAIR_OBSTACLES: Array = [
	[0.1, [0], "npc"], [0.2, [-1], "npc"], [0.3, [1], "npc"], [0.4, [-1, 0], "npc"], [0.5, [0, 1], "npc"],
	[0.62, [-1, 0, 1], "sign"], [0.72, [-1], "npc"], [0.8, [0, 1], "npc"], [0.88, [1], "npc"], [0.95, [-1, 0], "npc"],
]


func _spawn_obstacles() -> void:
	obstacles.clear()
	for item: Array in OBSTACLES:
		_add_obstacle(clampf(float(item[0]) * run_length, 5.0, run_length - 3.0), item[1], String(item[2]))
	_add_obstacle(crowd_at, [-1, 0, 1], "crowd")
	var stair_len: float = run_length - stairs_at
	for item: Array in STAIR_OBSTACLES:
		_add_obstacle(clampf(stairs_at + float(item[0]) * stair_len, stairs_at + 2.0, run_length - 3.0), item[1],
			String(item[2]), true)


func _add_obstacle(prog: float, lanes: Array, type: String, stairs: bool = false) -> void:
	var node: Node3D = _make_obstacle_node(type, lanes)
	staircase_root.add_child(node)
	var ob: Dictionary = {
		"type": type, "progress": prog, "lanes": lanes, "node": node,
		"hit": false, "dodged": false, "active": type != "npc", "stairs": stairs,
		"low": type in ["cart", "puddle"], "high": type in ["banner", "sign"], "crowd": type == "crowd",
		"half_len": CROWD_HALF if type == "crowd" else (0.9 if type in ["cart", "puddle"] else 0.65),
		"body": node.get_child(0) if type == "npc" else null
	}
	_place_obstacle(ob)
	obstacles.append(ob)


## The paper cups: three per gap of the first stretch, in a lane the next obstacle leaves free.
func _spawn_cups() -> void:
	cup_list.clear()
	var prev: float = 6.0
	var prev_lane: int = 0
	for item: Array in OBSTACLES:
		var at: float = clampf(float(item[0]) * run_length, 5.0, run_length - 3.0)
		var lanes: Array = item[1]
		var free_lane: int = prev_lane
		if lanes.size() < 3:
			for l: int in [0, -1, 1]:
				if not (l in lanes):
					free_lane = l
					break
		for k: int in range(CUPS_PER_GAP):
			var p: float = lerpf(prev, at - 2.0, (float(k) + 1.0) / float(CUPS_PER_GAP + 1))
			var node: Node3D = _make_cup()
			staircase_root.add_child(node)
			var c: Dictionary = {"progress": p, "lane": free_lane, "node": node, "taken": false}
			var fr: Dictionary = _path_frame(p)
			node.global_position = fr["pos"] + fr["right"] * (float(free_lane) * LANE_OFFSET) + Vector3(0.0, 0.25, 0.0)
			cup_list.append(c)
		prev = at + 2.0
		prev_lane = free_lane


func _make_cup() -> Node3D:
	var root := Node3D.new()
	var cup := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.11
	cm.bottom_radius = 0.08
	cm.height = 0.22
	cup.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#F4F1EA")
	mat.emission_enabled = true
	mat.emission = Color("#FFD23F") * 0.35
	cup.material_override = mat
	root.add_child(cup)
	return root


func _lanes_center(lanes: Array) -> float:
	var s: float = 0.0
	for l: int in lanes:
		s += float(l)
	return (s / float(lanes.size())) * LANE_OFFSET

func _place_obstacle(ob: Dictionary) -> void:
	var fr: Dictionary = _path_frame(ob["progress"])
	var node: Node3D = ob["node"]
	node.global_position = fr["pos"] + fr["right"] * _lanes_center(ob["lanes"])
	var fwd: Vector3 = fr["fwd"]
	var face_dir: Vector3 = -fwd if ob["type"] in ["npc"] else fwd
	node.rotation.y = atan2(-face_dir.x, -face_dir.z)

func _make_obstacle_node(type: String, lanes: Array) -> Node3D:
	var root := Node3D.new()
	match type:
		"npc", "teacher":
			var is_teacher: bool = type == "teacher"
			var person: Node3D = CharacterBuilder.build({"preset": "lecturer" if is_teacher else "student", "seed": obstacles.size() * 17 + lanes.size() * 5 + (3 if is_teacher else 0), "name": "Person"})
			root.add_child(person)
			CharacterBuilder.set_speed(person, 1.1 if is_teacher else 0.0)   # a student walks once he wakes
			if is_teacher:
				CharacterBuilder.play(person, "carry")
				var book := MeshInstance3D.new()
				var bkm := BoxMesh.new()
				bkm.size = Vector3(0.26, 0.05, 0.34)
				book.mesh = bkm
				var mb := StandardMaterial3D.new()
				mb.albedo_color = Color("#E67E22")
				book.material_override = mb
				book.position = Vector3(0.0, 1.02, -0.3)
				book.rotation.x = 0.35
				root.add_child(book)
			var lbl := Label3D.new()
			lbl.text = "Cô đi chậm..." if is_teacher else "Ê né ra!!"
			lbl.font_size = 22
			lbl.outline_size = 8
			lbl.modulate = Color("#FFFFFF")
			lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lbl.position = Vector3(0.0, 2.15, 0.0)
			root.add_child(lbl)
		"cart":
			var w: float = LANE_OFFSET * float(lanes.size()) - 0.2
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("#F1C40F")
			var box := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(w, 0.85, 1.0)
			box.mesh = bm
			box.material_override = mat
			box.position = Vector3(0.0, 0.55, 0.0)
			root.add_child(box)
			var mat_w := StandardMaterial3D.new()
			mat_w.albedo_color = Color("#2C3E50")
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					var wh := MeshInstance3D.new()
					var wm := CylinderMesh.new()
					wm.top_radius = 0.12
					wm.bottom_radius = 0.12
					wm.height = 0.08
					wh.mesh = wm
					wh.material_override = mat_w
					wh.rotation_degrees = Vector3(0, 0, 90)
					wh.position = Vector3(sx * (w * 0.45), 0.12, sz * 0.4)
					root.add_child(wh)
			var mop := MeshInstance3D.new()
			var mm := CylinderMesh.new()
			mm.top_radius = 0.03
			mm.bottom_radius = 0.03
			mm.height = 1.6
			mop.mesh = mm
			mop.position = Vector3(w * 0.3, 1.2, 0.0)
			mop.rotation_degrees = Vector3(0, 0, 12)
			root.add_child(mop)
			var lbl := Label3D.new()
			lbl.text = "XE DỌN VỆ SINH – NHẢY QUA!"
			lbl.font_size = 20
			lbl.outline_size = 8
			lbl.modulate = Color("#F1C40F")
			lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lbl.position = Vector3(0.0, 1.8, 0.0)
			root.add_child(lbl)
		"banner":
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("#8E44AD")
			var cloth := MeshInstance3D.new()
			var cm := BoxMesh.new()
			cm.size = Vector3(5.6, 0.55, 0.06)
			cloth.mesh = cm
			cloth.material_override = mat
			cloth.position = Vector3(0.0, 1.15, 0.0)
			root.add_child(cloth)
			var mat_pole := StandardMaterial3D.new()
			mat_pole.albedo_color = Color("#7F8C8D")
			for sx: float in [-1.0, 1.0]:
				var pole := MeshInstance3D.new()
				var pm := CylinderMesh.new()
				pm.top_radius = 0.05
				pm.bottom_radius = 0.05
				pm.height = 2.2
				pole.mesh = pm
				pole.material_override = mat_pole
				pole.position = Vector3(sx * 2.9, 1.1, 0.0)
				root.add_child(pole)
			var lbl := Label3D.new()
			lbl.text = "CLB F-CODE TUYỂN THÀNH VIÊN – TRƯỢT [S] DƯỚI BĂNG RÔN!"
			lbl.font_size = 18
			lbl.outline_size = 7
			lbl.modulate = Color("#FFFFFF")
			lbl.position = Vector3(0.0, 1.15, 0.05)
			root.add_child(lbl)
			var lbl2 := lbl.duplicate() as Label3D
			lbl2.rotation_degrees.y = 180.0
			lbl2.position.z = -0.05
			root.add_child(lbl2)
		"puddle":
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.3, 0.6, 0.95, 0.55)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.roughness = 0.05
			mat.metallic = 0.5
			var water := MeshInstance3D.new()
			var wm := CylinderMesh.new()
			wm.top_radius = 2.4
			wm.bottom_radius = 2.4
			wm.height = 0.04
			water.mesh = wm
			water.material_override = mat
			water.position = Vector3(0.0, 0.03, 0.0)
			root.add_child(water)
			var sign := MeshInstance3D.new()
			var sm := PrismMesh.new()
			sm.size = Vector3(0.5, 0.7, 0.4)
			sign.mesh = sm
			var ms := StandardMaterial3D.new()
			ms.albedo_color = Color("#F1C40F")
			sign.material_override = ms
			sign.position = Vector3(2.6, 0.35, 0.0)
			root.add_child(sign)
			var lbl := Label3D.new()
			lbl.text = "SÀN ƯỚT – NHẢY QUA!"
			lbl.font_size = 18
			lbl.outline_size = 7
			lbl.modulate = Color("#F1C40F")
			lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lbl.position = Vector3(2.6, 1.1, 0.0)
			root.add_child(lbl)
		"crowd":
			# a class just let out: a loose band of students crossing all three lanes, the "NHẢY!" strip painted before it
			for i: int in range(7):
				var s: Node3D = CharacterBuilder.build({"preset": "student", "seed": 700 + i * 13, "name": "Crowd%d" % i})
				s.position = Vector3(-3.2 + float(i) * 1.05, 0.0, (float(i % 3) - 1.0) * 0.9)
				s.rotation.y = PI * 0.5 if i % 2 == 0 else -PI * 0.5
				CharacterBuilder.set_speed(s, 1.3)
				root.add_child(s)
			var strip := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(LANE_OFFSET * 3.0 + 0.4, 0.02, STRIP_M)
			strip.mesh = sm
			var mst := StandardMaterial3D.new()
			mst.albedo_color = Color("#FFD23F")
			mst.emission_enabled = true
			mst.emission = Color("#FFD23F") * 0.5
			strip.material_override = mst
			strip.position = Vector3(0.0, 0.02, CROWD_HALF + 0.3 + STRIP_M * 0.5)
			root.add_child(strip)
			var sl := Label3D.new()
			sl.text = "NHẢY!"
			sl.font_size = 96
			sl.outline_size = 16
			sl.modulate = Color("#1B0F33")
			sl.rotation_degrees.x = -90.0
			sl.position = Vector3(0.0, 0.05, CROWD_HALF + 0.3 + STRIP_M * 0.5)
			root.add_child(sl)
			var lbl := Label3D.new()
			lbl.text = "CẢ LỚP VỪA TAN · NHẢY TRÊN VẠCH!"
			lbl.font_size = 22
			lbl.outline_size = 8
			lbl.modulate = Color("#FFD23F")
			lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lbl.position = Vector3(0.0, 2.4, 0.0)
			root.add_child(lbl)
		"sign":
			# the janitor's "SÀN ƯỚT" sign hung across the stairs on a mop handle: slide under it
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("#F1C40F")
			var board := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(5.0, 0.6, 0.06)
			board.mesh = bm
			board.material_override = mat
			board.position = Vector3(0.0, 1.15, 0.0)
			root.add_child(board)
			var lbl := Label3D.new()
			lbl.text = "SÀN ƯỚT · TRƯỢT [S] BÊN DƯỚI!"
			lbl.font_size = 20
			lbl.outline_size = 7
			lbl.modulate = Color("#1B0F33")
			lbl.position = Vector3(0.0, 1.15, 0.05)
			root.add_child(lbl)
			var lbl2 := lbl.duplicate() as Label3D
			lbl2.rotation_degrees.y = 180.0
			lbl2.position.z = -0.05
			root.add_child(lbl2)
			var janitor: Node3D = CharacterBuilder.build({"preset": "student", "seed": 911, "name": "Janitor"})
			janitor.position = Vector3(2.9, 0.0, 0.4)
			root.add_child(janitor)
	return root


# ===========================================================================
# THE MAIN LOOP
# ===========================================================================
func _process(delta: float) -> void:
	if _end_t >= 0.0:
		_end_t -= delta
		if _end_t < 0.0:
			_launch_class()
		return
	if is_stage_ended:
		return
	if not run_for.is_empty():
		var held: bool = bool(tab_override) if tab_override != null else Input.is_physical_key_pressed(KEY_TAB)
		_tab_t = _tab_t + delta if held else 0.0
		if _tab_t >= WarmUp.HOLD_S:
			skip_run()
			return
	time_left -= delta
	elapsed_total += delta
	_update_clock()
	if prompt_timer > 0.0:
		prompt_timer -= delta
		if prompt_timer <= 0.0:
			prompt_panel.visible = false
	if monster_can and is_instance_valid(monster_can):
		monster_can.rotate_y(delta * 2.0)
		monster_can.position.y = 1.4 + sin(Time.get_ticks_msec() * 0.004) * 0.15
	_process_run(delta)
	if time_left <= 0.0 and not is_stage_ended:
		if run_for.is_empty():
			_fail_stage("07:30! GIẢNG VIÊN ĐÓNG CỬA LAB 402 NGAY TRƯỚC MŨI BẠN.")
		else:
			_end_story_run(false)


func _update_clock() -> void:
	var game_sec: int = 29 * 60 - int(ceil(maxf(0.0, time_left)))
	timer_label.text = "07:%02d:%02d · CÒN %ds" % [game_sec / 60, game_sec % 60, int(ceil(maxf(0.0, time_left)))]
	if time_left < 8.0:
		var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.015)
		timer_label.modulate = Color(1.0, 0.35 + pulse * 0.3, 0.35)
	else:
		timer_label.modulate = Color.WHITE


func _process_run(delta: float) -> void:
	if not runner_body or is_stage_ended:
		return
	if stumble_timer > 0.0:
		stumble_timer -= delta
	if exhausted_timer > 0.0:
		exhausted_timer -= delta
		heart_sfx_timer -= delta
		if heart_sfx_timer <= 0.0:
			heart_sfx_timer = 0.5
			GameFX.play_sfx("heart", -2.0)
		if exhausted_timer <= 0.0:
			GameFX.clear_vignette()
			stamina = maxf(stamina, 28.0)
	free_sprint_timer = maxf(0.0, free_sprint_timer - delta)
	var sprint_held: bool = bool(sprint_override) if sprint_override != null else Input.is_key_pressed(KEY_SHIFT)
	var sprinting: bool = false
	if sprint_held and stumble_timer <= 0.0 and exhausted_timer <= 0.0 and (stamina > 0.0 or free_sprint_timer > 0.0):
		sprinting = true
		if free_sprint_timer <= 0.0:
			stamina -= 24.0 / Perks.mul("sprint_time") * delta
			if stamina <= 0.0:
				stamina = 0.0
				_trigger_exhausted()
				sprinting = false
	else:
		stamina = minf(100.0, stamina + 9.0 * Perks.mul("stamina_regen") * delta)
	stamina_bar.value = stamina
	GameFX.set_bar_color(stamina_bar, GameFX.FPT_GREEN if stamina > 40.0 else (GameFX.FPT_YELLOW if stamina > 15.0 else GameFX.FPT_RED))
	var target_speed: float = SPRINT_SPEED if sprinting else RUN_SPEED
	if stairs_at >= 0.0 and run_progress >= stairs_at:
		target_speed *= STAIR_SPEED_K
	if exhausted_timer > 0.0:
		target_speed *= 0.5
	if stumble_timer > 0.0:
		target_speed = 0.0
	run_speed_cur = move_toward(run_speed_cur, target_speed, delta * (14.0 if target_speed > run_speed_cur else 30.0))
	run_progress = minf(run_progress + run_speed_cur * delta, run_length)
	if jump_t >= 0.0:
		jump_t += delta / (LONG_JUMP_S if long_jump else JUMP_DURATION)
		if jump_t >= 1.0:
			jump_t = -1.0
			long_jump = false
	if slide_t >= 0.0:
		slide_t += delta / SLIDE_DURATION
		if slide_t >= 1.0:
			slide_t = -1.0
	_update_runner_transform(delta, sprinting)
	_update_obstacles(delta)
	_update_cups()
	_update_checkpoints()
	_update_run_camera(delta)
	run_progress_bar.value = run_progress / run_length * 100.0
	if machine_offset >= 0.0 and not bought and monster_can != null and absf(run_progress - machine_offset) <= BUY_NEAR_M \
			and prompt_timer <= 0.0:
		_say("[E] MUA QUÁI THÚ %d CV · ĐẦY THỂ LỰC · HĂNG MÁU" % _quai_thu_price(), GameFX.FPT_GREEN, 0.4)
	if run_progress >= run_length - 0.4:
		if run_for.is_empty():
			_complete_stage()
		else:
			_end_story_run(true)


func _trigger_exhausted() -> void:
	exhausted_timer = 2.5
	heart_sfx_timer = 0.0
	GameFX.set_vignette(0.85, Color(0.9, 0.08, 0.08), 2.0)
	GameFX.popup("HỤT HƠI! CHẠY CHẬM LẠI 2.5s... (Quái Thú: [Q])", GameFX.FPT_RED, 28, 1.6)
	GameFX.shake(0.3)

## [Q]: a carried Quái Thú (StageManager item "monster", from Cóc Mart).
func _try_drink_monster() -> void:
	if StageManager.consume_item("monster"):
		_drink(false)
		_refresh_monster_label()
	else:
		GameFX.play_sfx("error", -6.0)
		GameFX.popup("KHÔNG CÓ QUÁI THÚ! (Mua ở máy Cóc Mart cạnh bãi xe: [E] khi chạy ngang)", Color("#BDC3C7"), 22, 1.2)


func _drink(buff: bool) -> void:
	stamina = 100.0
	exhausted_timer = 0.0
	free_sprint_timer = 3.0
	GameFX.clear_vignette()
	GameFX.play_sfx("cash")
	GameFX.flash(GameFX.FPT_GREEN, 0.3, 0.3)
	GameFX.popup("QUÁI THÚ! ĐẦY THỂ LỰC, 3 GIÂY SPRINT MIỄN PHÍ%s" % (" · HĂNG MÁU 3 PHÚT" if buff else ""), GameFX.FPT_GREEN, 30, 1.4)


func _update_runner_transform(delta: float, sprinting: bool) -> void:
	var fr: Dictionary = _path_frame(run_progress)
	lane_x = lerpf(lane_x, float(lane) * LANE_OFFSET, delta * 10.0)
	var jump_h: float = 0.0
	if jump_t >= 0.0:
		jump_h = (1.8 if long_jump else 1.15) * sin(PI * clampf(jump_t, 0.0, 1.0))
	runner_body.global_position = fr["pos"] + fr["right"] * lane_x + Vector3(0.0, jump_h, 0.0)
	var fwd: Vector3 = fr["fwd"]
	var target_yaw: float = atan2(-fwd.x, -fwd.z)
	runner_body.rotation.y = lerp_angle(runner_body.rotation.y, target_yaw, delta * 10.0)
	var target_rot_x: float = 0.0
	var target_y: float = 0.0
	var clip: String = ""
	if slide_t >= 0.0:
		target_rot_x = -0.55
		target_y = -0.42
		clip = "slide"
	elif jump_t >= 0.0:
		clip = "jump"
	elif stumble_timer > 0.35:
		target_rot_x = 0.6
		target_y = -0.2
		clip = "flinch"
	runner_visual.rotation.x = lerpf(runner_visual.rotation.x, target_rot_x, delta * 14.0)
	runner_visual.rotation.z = lerpf(runner_visual.rotation.z, -(float(lane) * LANE_OFFSET - lane_x) * 0.35, delta * 10.0)
	runner_visual.position.y = lerpf(runner_visual.position.y, target_y, delta * 12.0)
	var moving: bool = run_speed_cur > 0.5 and jump_t < 0.0 and slide_t < 0.0
	CharacterBuilder.set_speed(runner_visual, run_speed_cur * 0.55 if moving else 0.0)
	CharacterBuilder.set_param(runner_visual, "run", 0.5 if sprinting else 0.2)
	if clip != runner_clip:
		runner_clip = clip
		if clip == "":
			CharacterBuilder.stop_clip(runner_visual)
		else:
			CharacterBuilder.play(runner_visual, clip)


func _update_obstacles(delta: float) -> void:
	for ob: Dictionary in obstacles:
		if ob["hit"]:
			continue
		var node: Node3D = ob["node"]
		match ob["type"]:
			"npc":
				if not ob["active"]:
					if ob["progress"] - run_progress < NPC_WAKE_M:
						ob["active"] = true
						CharacterBuilder.set_speed(ob["body"], 2.6)
				else:
					ob["progress"] -= (STAIR_NPC_SPEED if bool(ob["stairs"]) else NPC_SPEED) * delta
					_place_obstacle(ob)
					if ob["progress"] < run_progress - 4.0:
						ob["hit"] = true
						node.queue_free()
						continue
			"teacher":
				ob["progress"] = minf(ob["progress"] + 1.1 * delta, run_length - 2.0)
				_place_obstacle(ob)
		var dp: float = ob["progress"] - run_progress
		if bool(ob["dodged"]):
			continue
		# in its lane and its depth: the jump / slide must hold from the front edge to the middle (then it is cleared)
		if absf(dp) < float(ob["half_len"]) and (lane in ob["lanes"]):
			var safe: bool = false
			if bool(ob["crowd"]):
				safe = long_jump and jump_t >= 0.0
			elif ob["low"] and jump_t >= 0.08 and jump_t < 0.95:
				safe = true
			elif ob["high"] and slide_t >= 0.05 and slide_t < 0.95:
				safe = true
			if safe:
				if dp <= 0.0:
					ob["dodged"] = true
					dodges += 1
					GameFX.popup("NHẢY QUA CẢ LỚP!" if bool(ob["crowd"]) else "NÉ ĐẸP!", GameFX.FPT_YELLOW, 24, 0.5)
					GameFX.play_sfx("pop", -6.0, 1.3)
				continue
			_stumble(ob)


## The paper cups: one in the runner's lane as he passes is +CUP_S s.
func _update_cups() -> void:
	for c: Dictionary in cup_list:
		if c["taken"]:
			continue
		var dp: float = float(c["progress"]) - run_progress
		if dp < -1.0:
			c["taken"] = true
			(c["node"] as Node3D).visible = false
			continue
		if absf(dp) < 0.6 and lane == int(c["lane"]) and jump_t < 0.0:
			c["taken"] = true
			cups += 1
			time_left += CUP_S
			(c["node"] as Node3D).visible = false
			GameFX.play_sfx("tick", -10.0, 1.6)


func _stumble(ob: Dictionary) -> void:
	ob["hit"] = true
	stumbles += 1
	var type: String = ob["type"]
	var is_slip: bool = type == "puddle"
	stumble_timer = SLIP_S if is_slip else STUMBLE_S
	run_speed_cur = 0.0
	jump_t = -1.0
	long_jump = false
	slide_t = -1.0
	stamina = maxf(0.0, stamina - STUMBLE_STAMINA)
	GameFX.shake(0.55)
	GameFX.flash(GameFX.FPT_RED, 0.3, 0.3)
	GameFX.play_sfx("thud")
	var msg: String
	match type:
		"npc": msg = "VẤP SINH VIÊN! 'Ủa đi đứng kiểu gì vậy?!'"
		"teacher": msg = "ĐỤNG CÔ! 'Em chạy đâu mà dữ vậy?!' -%d thể lực" % int(STUMBLE_STAMINA)
		"cart": msg = "ĐÂM XE ĐẨY! Xô chậu đổ hết..."
		"banner": msg = "DÍNH BĂNG RÔN! Quấn cổ luôn rồi!"
		"crowd": msg = "LẠC GIỮA CẢ LỚP! Phải nhảy trên vạch NHẢY!"
		"sign": msg = "ĐỤNG BIỂN SÀN ƯỚT! Phải trượt [S] bên dưới!"
		_: msg = "TRƯỢT SÀN ƯỚT! 'Đã bảo có biển rồi mà!'"
	GameFX.popup(msg, GameFX.FPT_RED, 24, 1.1)
	GameFX.float_text(self, runner_body.global_position + Vector3(0, 2.2, 0), "VẤP!" if not is_slip else "TRƯỢT!", GameFX.FPT_RED, 48)
	if type == "crowd":
		# he bumps into the class and stops at its front, then walks through it (hit once, the crowd stays)
		run_progress = maxf(0.0, float(ob["progress"]) - float(ob["half_len"]) - 0.2)
		return
	var node: Node3D = ob["node"]
	if type in ["npc", "teacher"] and is_instance_valid(node):
		var tw := create_tween()
		tw.tween_property(node, "position", node.position + node.global_transform.basis.x * 2.5, 0.5)
		tw.tween_property(node, "scale", Vector3(0.01, 0.01, 0.01), 0.2)
		tw.tween_callback(node.queue_free)


func _update_checkpoints() -> void:
	for cp: Dictionary in checkpoints:
		if cp["done"]:
			continue
		if run_progress >= float(cp["progress"]):
			cp["done"] = true
			GameFX.play_sfx("res://assets/audio/checkpoint_bell.wav", -2.0)
			GameFX.popup(cp["text"], GameFX.FPT_YELLOW, 28, 1.5)


func _update_run_camera(delta: float) -> void:
	if not run_cam or not runner_body:
		return
	var fr: Dictionary = _path_frame(run_progress)
	var fwd: Vector3 = fr["fwd"]
	var rp: Vector3 = runner_body.global_position
	var desired: Vector3 = rp - fwd * 4.8 + Vector3(0.0, 2.4, 0.0)
	run_cam.global_position = run_cam.global_position.lerp(desired, delta * 6.0)
	var look_target: Vector3 = rp + Vector3(0.0, 1.0, 0.0) + fwd * 2.5
	if run_cam.global_position.distance_squared_to(look_target) > 0.01:
		run_cam.look_at(look_target, Vector3.UP)
	var target_fov: float = 72.0 + (run_speed_cur / SPRINT_SPEED) * 10.0
	run_cam.fov = lerpf(run_cam.fov, target_fov, delta * 4.0)

# ===========================================================================
# THE END
# ===========================================================================
## The best time (Progress stat RECORD_STAT, the smallest): true when this one is a new record.
func _keep_record(secs: float) -> bool:
	var best: float = Progress.stat(RECORD_STAT)
	if best > 0.0 and secs >= best:
		return false
	Progress.add_stat(RECORD_STAT, secs - best)
	return true


static func rank_for(spare: float, n_stumbles: int) -> String:
	if spare >= 6.0 and n_stumbles == 0:
		return "S"
	if spare >= 3.0 and n_stumbles <= 1:
		return "A"
	return "B"


func _lines() -> Array:
	return [["Thời gian", "%s giây" % StageShell.num_vi(elapsed_total), ""],
		["Vấp ngã", "%d lần" % stumbles, ""],
		["Ly giấy", "%d (+%s giây)" % [cups, StageShell.num_vi(float(cups) * CUP_S)], ""]]


func _complete_stage() -> void:
	if is_stage_ended:
		return
	is_stage_ended = true
	has_won = true
	on_time = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameFX.clear_vignette()
	var record: bool = _keep_record(elapsed_total) if elapsed_total > 0.5 else false
	if sim:
		return
	GameFX.play_sfx("res://assets/audio/victory_fanfare.wav", 2.0)
	GameFX.flash(GameFX.FPT_GREEN, 0.4, 0.5)
	var rank: String = rank_for(maxf(0.0, time_left), stumbles)
	StageShell.finish(STAGE_ID, {"won": true, "rank": rank, "score": int(maxf(0.0, time_left) * 50.0) + cups * 10,
		"host": self, "title": "Chạy lên lớp" + (" · KỶ LỤC MỚI" if record else ""), "lines": _lines(),
		"detail": "time=%.1f stumbles=%d dodges=%d cups=%d" % [elapsed_total, stumbles, dodges, cups],
		"next": func() -> void: StageManager.change_stage(StageManager.StageID.STAGE_3_CLASSROOM)})
	stage_completed.emit()


func _fail_stage(reason: String) -> void:
	if is_stage_ended:
		return
	is_stage_ended = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameFX.clear_vignette()
	if sim:
		return
	GameFX.play_sfx("res://assets/audio/absent_gameover.wav", 2.0)
	StageShell.finish(STAGE_ID, {"won": false, "rank": "C", "score": 0, "host": self, "title": "Chạy lên lớp",
		"lines": _lines(), "detail": "%s (%d %%)" % [reason, int(run_progress / maxf(run_length, 1.0) * 100.0)], "tip": T_TIP,
		"next": func() -> void: StageManager.change_stage(StageManager.StageID.STAGE_3_CLASSROOM)})


## StageShell's retry: the run again in place (the campus stays built).
func shell_retry() -> void:
	start_run()


## The story run ends: in time "ĐÚNG GIỜ" (+ON_TIME_CV, one free miss in the class), else "TRỄ 5 PHÚT" (late); the
## banner holds END_HOLD_S, then the class starts.
func _end_story_run(in_time: bool) -> void:
	if is_stage_ended:
		return
	is_stage_ended = true
	has_won = in_time
	on_time = in_time
	GameFX.clear_vignette()
	if in_time:
		_keep_record(elapsed_total)
		Progress.earn(ON_TIME_CV, "Đúng giờ")
		run_for["extras"] = {"free_misses": 1}
		GameFX.play_sfx("success", -2.0)
	else:
		run_for["extras"] = {"late": true}
		GameFX.play_sfx("error", -4.0)
	end_label.text = ("%s +%d CV · được miễn 1 lỗi" % [T_ON_TIME, ON_TIME_CV]) if in_time else ("%s · vào lớp bị trừ 1 mạng" % T_LATE)
	end_label.add_theme_color_override("font_color", GameFX.FPT_GREEN if in_time else GameFX.FPT_RED)
	end_panel.visible = true
	_end_t = END_HOLD_S


## [Tab] held WarmUp.HOLD_S in the story run: straight to the class, no bonus, no penalty.
func skip_run() -> void:
	if run_for.is_empty() or is_stage_ended:
		return
	is_stage_ended = true
	run_for["extras"] = {}
	_launch_class()


func _launch_class() -> void:
	_end_t = -1.0
	if sim:
		return
	var sm: Node = get_node_or_null("/root/StageManager")
	var sd: Node = get_node_or_null("/root/StoryDirector")
	if sm:
		sm.set("story_context", {})
	var ok: bool = sd != null and bool(sd.call("launch_class", String(run_for.get("class", "")), int(run_for.get("level", -1)),
		run_for.get("xf", null), run_for.get("extras", {})))
	if not ok and sm:
		sm.call("go_to_roam")
