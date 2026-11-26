# File: res://scripts/Stage4_Vovinam.gd
# MÀN 4: VÕ ĐƯỜNG VOVINAM (Wave 9 stream dojo, spec 2026-11-17-waves-8-9-master-design.md 8.4).
# The courtyard dojo stays (the master on his podium, eight peers in blue, the tournament banner, the drum on every beat,
# the slow-motion finisher camera); the rhythm lane is gone. The hero fights on the real fight engine: a standalone
# ThirdPersonController and a MeleeFight (bare hands, one attacker at a time, no checkpoints) whose PlayerCombat is the
# one of every street fight, against a padded partner in blue (MeleeEnemy archetype "clone", AI off).
# Task 1 (spike): the host only. The partner feeds a light punch now and then; eight landed hits win the session.
class_name Stage4_Vovinam
extends Node3D

const STAGE_ID: int = 4
const PLAYER_START := Vector3(0.0, 0.12, 2.6)
const PARTNER_AT := Vector3(0.0, 0.12, 0.9)
const SPIKE_HITS: int = 8
const SPIKE_FEED_S: float = 2.6
const T_TITLE: String = "MÀN 4 · VÕ ĐƯỜNG VOVINAM"
const T_PARTNER: String = "Đồng môn"
const INK := Color("#1B0F33")
const GOLD := Color("#FFD23F")
const CYAN := Color("#8FF6FF")

@onready var dummy: Node3D = $Arena/TrainingDummy
@onready var dummy_body: CSGCylinder3D = $Arena/TrainingDummy/DummyBody
@onready var dummy_head: CSGSphere3D = $Arena/TrainingDummy/DummyHead
@onready var mat_pad: CSGBox3D = $Arena/MatPad
@onready var camera: Camera3D = $Camera3D
@onready var hud: CanvasLayer = $HUD

var player: ThirdPersonController
var fight: MeleeFight
var combat: PlayerCombat
var partner: MeleeEnemy
var master: Node3D
var master_model: Node3D
var master_bubble: Label3D
var dummy_mat: StandardMaterial3D
## Tests / sims: no card, no music cues that wait on the clock.
var sim: bool = false
var done: bool = false
var hits: int = 0
var feed_t: float = 0.0
var title_panel: PanelContainer
var title_label: Label
var status_label: Label


func _ready() -> void:
	_apply_mat_texture()
	_build_dummy()
	_build_arena_extras()
	_build_player()
	_build_hud()
	GameFX.upgrade_scene_visuals(self, "noon")
	GameFX.music_play("stage4_vovinam", 0.2)
	CameraDirector.ensure(self)
	start_session()


# ===========================================================================
# THE SESSION
# ===========================================================================
func start_session() -> void:
	done = false
	hits = 0
	feed_t = SPIKE_FEED_S
	Engine.time_scale = 1.0
	if fight != null and is_instance_valid(fight):
		fight.stop()
		fight.queue_free()
	player.teleport(PLAYER_START, 0.0)
	player.controls_enabled = true
	fight = MeleeFight.new()
	fight.name = "DojoFight"
	add_child(fight)
	fight.setup({"player": player, "force_unarmed": true, "max_attackers": 1, "auto_checkpoint": false, "seed": 4})
	combat = fight.combat
	fight.add_wave([_partner_spawn(PARTNER_AT, 0)])
	fight.lost.connect(_on_lost)
	combat.hit_landed.connect(_on_hit_landed)
	fight.start()
	partner = fight.alive()[0] if not fight.alive().is_empty() else null
	_refresh_hud()


## One padded partner in blue: AI off (he stands in guard and only does what the drill asks), too sturdy to knock out,
## his stagger meter out of reach (the drill dazes him when a call needs it), the finisher knocks him down, not out.
func _partner_spawn(at: Vector3, i: int) -> Dictionary:
	return {"archetype": "clone", "at": at,
		"opts": {"ai": false, "label": T_PARTNER, "seed": 4100 + i,
			"body": {"preset": "vovinam", "seed": 4100 + i * 7, "female": false, "backpack": false, "glasses": false},
			"stats": {"hp": 100000.0, "stagger_max": 100000.0, "finisher_ko": false, "heavy_mix": false}}}


func _physics_process(delta: float) -> void:
	if done or fight == null or fight.state != "running" or partner == null or not is_instance_valid(partner):
		return
	feed_t -= delta
	if feed_t <= 0.0:
		feed_t = SPIKE_FEED_S
		partner.force_attack("light")


func _on_hit_landed(target: Node3D, _kind: String, result: String) -> void:
	if done or target != partner or result == "blocked" or result == "ignored" or result == "dodged":
		return
	hits += 1
	_refresh_hud()
	if hits >= SPIKE_HITS:
		_complete_stage()


func _on_lost() -> void:
	_fail_stage("Ngã sấp mặt trên thảm võ.")


# ===========================================================================
# 3D
# ===========================================================================
func _apply_mat_texture() -> void:
	mat_pad.use_collision = true
	var path: String = "res://assets/textures/vovinam_mat.png"
	if FileAccess.file_exists(path):
		var img: Image = GameFX.load_image_any(path)
		if img:
			var tex: ImageTexture = ImageTexture.create_from_image(img)
			var mat := StandardMaterial3D.new()
			mat.albedo_texture = tex
			# W7: a CSG box lays the texture on its top face turned and mirrored for the stage camera (the lettering read
			# upside down, stage_07). The picture goes on a flat quad over the pad instead (a PlaneMesh reads left to right
			# from the camera at +Z); the pad keeps the border blue of the picture on its sides.
			var top := MeshInstance3D.new()
			top.name = "MatTop"
			var pm := PlaneMesh.new()
			pm.size = Vector2(mat_pad.size.x, mat_pad.size.z)
			top.mesh = pm
			top.material_override = mat
			top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			top.position = Vector3(0.0, mat_pad.size.y * 0.5 + 0.004, 0.0)
			mat_pad.add_child(top)
			var side := StandardMaterial3D.new()
			side.albedo_color = img.get_pixel(4, 4)
			mat_pad.material_override = side


## The master's training dummy beside the podium (he shows every call on it).
func _build_dummy() -> void:
	dummy.position = Vector3(1.7, 0.8, -4.0)
	dummy_mat = StandardMaterial3D.new()
	dummy_mat.roughness = 0.8
	dummy_mat.emission_enabled = true
	dummy_mat.emission = Color.WHITE
	dummy_mat.emission_energy_multiplier = 0.0
	dummy_mat.albedo_color = Color(0.92, 0.8, 0.64)
	dummy_mat.albedo_texture = CharacterBuilder._tex("prop_wood.png")
	dummy_mat.uv1_triplanar = true
	dummy_mat.uv1_scale = Vector3(1.5, 1.5, 1.5)
	dummy_body.visible = false
	dummy_head.visible = false
	var dummy_model: Node3D = PropBuilder.build_training_dummy(dummy, dummy_mat)
	dummy_model.position = Vector3(0.0, -0.8, 0.0)


func _build_arena_extras() -> void:
	# Thầy võ trên bục
	master = Node3D.new()
	master.name = "Master"
	master.position = Vector3(0.0, 0.0, -4.6)
	$Arena.add_child(master)
	var mat_red := StandardMaterial3D.new()
	mat_red.albedo_color = Color("#C0392B")
	var podium := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(2.2, 0.4, 1.4)
	podium.mesh = pm
	podium.material_override = mat_red
	podium.position = Vector3(0.0, 0.2, 0.0)
	master.add_child(podium)
	var pb := StaticBody3D.new()
	var pcs := CollisionShape3D.new()
	var pbs := BoxShape3D.new()
	pbs.size = pm.size
	pcs.shape = pbs
	pcs.position = podium.position
	pb.add_child(pcs)
	master.add_child(pb)
	master_model = CharacterBuilder.build({"preset": "master", "seed": 5, "name": "MasterModel", "clip": "guard", "height": 1.04})
	master_model.position = Vector3(0.0, 0.4, 0.0)
	master_model.rotation.y = PI
	master.add_child(master_model)
	master_bubble = Label3D.new()
	master_bubble.text = "THẦY: Nghiêm! Lễ!"
	master_bubble.font_size = 40
	master_bubble.outline_size = 12
	master_bubble.modulate = Color.WHITE
	master_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	master_bubble.position = Vector3(0.0, 2.7, 0.0)
	master.add_child(master_bubble)

	# Hàng đồng môn áo xanh đứng nghiêm xem thi (người thật, tay chắp sau lưng)
	for i: int in range(8):
		var s: Node3D = CharacterBuilder.build({"preset": "vovinam", "seed": 400 + i * 11, "name": "Peer%d" % i, "clip": "guard"})
		s.position = Vector3(-7.0 + i * 2.0, 0.0, -7.5)
		s.rotation.y = PI
		$Arena.add_child(s)

	# SÂN VÕ ĐẶT GIỮA NỬA SÂN LÁT GẠCH CỦA SÂN TRONG CAMPUS THẬT: toàn bộ vòng nhà, hồ sen, cóc vàng bao quanh
	var cm: Dictionary = FPTUCampusBuilder.make_materials()
	# tâm nửa sân lát gạch (phía sảnh trống đồng) của sân trong v8 = gốc sân võ
	var court: Rect2 = FPTUCampusBuilder.ring_courtyard_rect()
	var arena_c := Vector3(court.position.x + court.size.x * 0.25, 0.0, court.position.y + court.size.y * 0.5)
	var world := Node3D.new()
	world.name = "CampusWorld"
	world.position = -arena_c
	$Arena.add_child(world)
	FPTUCampusBuilder.build_authentic_campus(world, Vector3.ZERO, 0.0, {"grass": true, "palms": GameFX.art_style == "vice"})
	FPTUCampusBuilder.build_hutech(world, FPTUCampusBuilder.hutech_origin_local(), cm)
	FPTUCampusBuilder.build_d1_road_piece(world, -13.0, -80.0, 300.0, cm, 0.0)
	# Nắng từ phía sau lưng người xem để thảm võ không bị bóng cánh nhà che
	$DirectionalLight3D.rotation_degrees = Vector3(-62.0, 20.0, 0.0)
	# Băng rôn giải đấu treo trên hiên cột cánh trước + cờ Vovinam hai bên
	var mat_banner := StandardMaterial3D.new()
	mat_banner.albedo_color = Color("#0055A5")
	var banner := MeshInstance3D.new()
	var bnm := BoxMesh.new()
	bnm.size = Vector3(11.0, 1.3, 0.08)
	banner.mesh = bnm
	banner.material_override = mat_banner
	# treo trên hiên cột cánh trước (mặt sân trong của cánh trước = RING_V0 + LONG_D), 0,6 m trước mặt cột
	var banner_z: float = (FPTUCampusBuilder.RING_V0 + FPTUCampusBuilder.LONG_D) - arena_c.z + 0.6
	banner.position = Vector3(0.0, 3.0, banner_z)
	$Arena.add_child(banner)
	var bl := Label3D.new()
	bl.text = "GIẢI VOVINAM FPTU – ĐÒN CHÂN KẸP CỔ #21\nCLB VOVINAM ĐẠI HỌC FPT TP.HCM"
	bl.font_size = 34
	bl.outline_size = 8
	bl.modulate = Color("#FFD100")
	bl.position = Vector3(0.0, 3.0, banner_z + 0.06)
	$Arena.add_child(bl)
	var mat_flag_b := StandardMaterial3D.new()
	mat_flag_b.albedo_color = Color("#0055A5")
	var mat_flag_y := StandardMaterial3D.new()
	mat_flag_y.albedo_color = Color("#FFD100")
	for fx: float in [-10.0, 10.0]:
		var pole := MeshInstance3D.new()
		var plm := CylinderMesh.new()
		plm.top_radius = 0.05
		plm.bottom_radius = 0.07
		plm.height = 5.0
		pole.mesh = plm
		pole.material_override = cm["steel"]
		pole.position = Vector3(fx, 2.5, -9.5)
		$Arena.add_child(pole)
		for k: int in range(2):
			var flag := MeshInstance3D.new()
			var fm := BoxMesh.new()
			fm.size = Vector3(1.4, 0.45, 0.03)
			flag.mesh = fm
			flag.material_override = mat_flag_b if k == 0 else mat_flag_y
			flag.position = Vector3(fx + 0.72, 4.6 - k * 0.5, -9.5)
			$Arena.add_child(flag)


## The hero in the blue suit with the yellow belt, on the real controller (its own camera follows him).
func _build_player() -> void:
	player = ThirdPersonController.new()
	player.name = "Player"
	player.character_opts = {"preset": "vovinam", "rigged": true, "seed": 2805, "name": "PlayerModel", "glasses": false}
	player.capture_on_click = true
	add_child(player)
	player.teleport(PLAYER_START, 0.0)
	player.camera.make_current()


# ===========================================================================
# HUD
# ===========================================================================
func _panel(border: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", GameFX.make_panel_style(border, Color(0.07, 0.03, 0.13, 0.94)))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## A HUD label without autowrap (HudSlots "fit" sizes panels to their minimum size).
func _lab(text: String, size: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l: Label = GameFX.make_label(text, size, col, align)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


func _build_hud() -> void:
	title_panel = _panel(GOLD)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	title_panel.add_child(v)
	title_label = _lab(T_TITLE, 16, CYAN)
	v.add_child(title_label)
	status_label = _lab("", 22, GOLD)
	status_label.add_theme_font_override("font", GameFX.vice_font(0.7, 0.18))
	v.add_child(status_label)
	hud.add_child(title_panel)
	HudSlots.claim(title_panel, HudSlots.TOP_LEFT, 0, {"fit": true})


func _refresh_hud() -> void:
	if status_label:
		status_label.text = "Đòn trúng: %d/%d" % [hits, SPIKE_HITS]


# ===========================================================================
# END
# ===========================================================================
func _complete_stage() -> void:
	if done:
		return
	done = true
	Engine.time_scale = 1.0
	if fight:
		fight.stop()
	player.controls_enabled = false
	if sim:
		return
	StageShell.finish(STAGE_ID, {"won": true, "rank": "B", "score": hits * 100, "host": self, "title": "Võ đường",
		"lines": [["Đòn trúng", "%d/%d" % [hits, SPIKE_HITS], ""]], "detail": "spike hits=%d" % hits,
		"next": func() -> void: StageManager.change_stage(StageManager.StageID.STAGE_5_CANTEEN)})


func _fail_stage(reason: String) -> void:
	if done:
		return
	done = true
	Engine.time_scale = 1.0
	if fight:
		fight.stop()
	player.controls_enabled = false
	if sim:
		return
	StageShell.finish(STAGE_ID, {"won": false, "rank": "C", "score": hits * 100, "host": self, "title": "Võ đường",
		"lines": [["Đòn trúng", "%d/%d" % [hits, SPIKE_HITS], ""]], "detail": reason, "tip": reason,
		"next": func() -> void: StageManager.change_stage(StageManager.StageID.STAGE_5_CANTEEN)})


## StageShell's retry ([R] / THỬ LẠI): the session again in place (the courtyard and the cast stay built).
func shell_retry() -> void:
	start_session()
