# File: res://scripts/Stage4_Vovinam.gd
# MÀN 4: VÕ ĐƯỜNG VOVINAM (Wave 9 stream dojo, spec 2026-11-17-waves-8-9-master-design.md 8.4).
# The courtyard dojo stays (the master on his podium, eight peers in blue, the tournament banner, the drum on every beat,
# the slow-motion finisher camera); the rhythm lane is gone. The hero fights on the real fight engine: a standalone
# ThirdPersonController and a MeleeFight (bare hands, one attacker at a time, no checkpoints) whose PlayerCombat is the
# one of every street fight, against a padded partner in blue (MeleeEnemy archetype "clone", AI off: the drill drives him
# with force_attack / force_block / force_daze / force_stagger).
# A session is one class level (StageShell.level(); 1 outside a class). Levels 1 to 4 are a Drill (scripts/stage/Drill.gd):
# for each call the master shouts it and shows it on the training dummy for one bar (two beats on the drum), then the
# banner shows the input and the partner feeds the matching attack; the call is answered by the real combat signals
# (hit_landed, countered, finisher, a roll through a red strike, a throw, a chair picked up and swung); a missed call
# comes again once, then counts as a miss. Level 5, the belt exam, comes with its own commit.
# Dễ: the bars 30 % longer (Drill "slow"). The class's free miss forgives one missed call; late ("TRỄ 5 PHÚT") needs one
# call more. The rank: calls answered (first try or on the repeat), how fast, the hits taken (pct(): S 90 %, A 75 %, B 60 %;
# lower fails). The result goes through StageShell.finish; shell_retry() starts the level again in place.
class_name Stage4_Vovinam
extends Node3D

const STAGE_ID: int = 4
const PLAYER_START := Vector3(0.0, 0.12, 2.6)
const PARTNER_AT := Vector3(0.0, 0.12, 0.9)
const CHAIR_AT := Vector3(-1.0, 0.12, 1.9)
const DUMMY_AT := Vector3(1.7, 0.8, -4.0)
const SLOW_EASY: float = 1.3
const DEMO_BEATS: int = 2
const GAP_S: float = 0.45
const FEED_LEAD_BEATS: float = 0.5        # the partner's strike starts half a beat after the banner opens
const DODGE_GRACE_S: float = 0.6          # a red strike that whiffs within this long after a roll counts as rolled through
const RESTRIKE_GAP_S: float = 0.35        # "Đỡ rồi phản!": a punch not countered, the partner punches again after this...
const RESTRIKE_NEED_S: float = 0.9        # ...when the window still has this long (wind-up + impact + a reaction)
const DRUM_DB: float = -3.0
const DRUM_ACCENT_DB: float = 0.0
const RANK_S: float = 90.0
const RANK_A: float = 75.0
const RANK_B: float = 60.0
const REPEAT_CREDIT: float = 0.5          # a call answered on its repeat
const FREE_CREDIT: float = 0.6            # a missed call the class's free miss forgives
const HIT_PCT: float = 1.5                # per hit taken
const HIT_PCT_MAX: float = 12.0
const HOME_NEAR_M: float = 2.4            # the hero farther than this from the partner's mark (a roll, a throw): the
const HOME_STEP_M: float = 1.5            #   partner steps up to this far in front of him for the next call
const MAT_MIN := Vector2(-3.2, -2.6)      # where the partner may stand (x, z): the mat in front of the podium
const MAT_MAX := Vector2(3.2, 3.4)
const SLOW_PCT: float = 25.0              # x the mean answer time (share of the window)
const T_TITLE: String = "MÀN 4 · VÕ ĐƯỜNG VOVINAM"
const T_LEVEL: String = "Cấp %d · %s"
const T_PROGRESS: String = "Đạt %d/%d · cần %d"
const T_FREE: String = "Miễn lỗi: %d"
const T_LATE: String = "Trễ 5 phút: cần thêm 1 lượt"
const T_DEMO: String = "Thầy làm mẫu..."
const T_AGAIN: String = "Làm lại!"
const T_OK: String = "ĐẠT!"
const T_MISS: String = "TRƯỢT"
const T_PARTNER: String = "Đồng môn"
const T_TIP: String = "Nhìn tay thầy trước, banner hiện phím thì làm theo ngay."
const INK := Color("#1B0F33")
const GOLD := Color("#FFD23F")
const CYAN := Color("#8FF6FF")
const GREEN := Color("#9BEA7A")
const RED := Color("#FF5F7E")

## call id -> the master's shout, the input line, what answers it, the window (beats), the partner's feed, the demo.
const CALLS: Dictionary = {
	"punch3": {"say": "Đấm ba đòn!", "key": "chuột trái x3", "need": {"light": 3}, "beats": 3, "feed": "", "demo": "punch"},
	"kick": {"say": "Đá tạt!", "key": "chuột phải phá thủ", "need": {"guard_break": 1}, "beats": 2, "feed": "guard",
		"demo": "kick"},
	"finish": {"say": "Hạ gục!", "key": "[E] khi nó choáng", "need": {"finisher": 1}, "beats": 2, "feed": "daze",
		"demo": "finish"},
	"counter": {"say": "Đỡ rồi phản!", "key": "[Q] khi viền vàng sáng", "need": {"counter": 1}, "beats": 4,
		"feed": "light", "demo": "block", "fed": true},
	"dodge": {"say": "Lăn né!", "key": "[Space] khi đòn đỏ", "need": {"dodge": 1}, "beats": 3, "feed": "heavy",
		"demo": "roll", "fed": true},
	"throw": {"say": "Quật!", "key": "[E] khi nó loạng choạng", "need": {"throw": 1}, "beats": 3, "feed": "stagger",
		"demo": "throw"},
	"chair": {"say": "Nhặt ghế!", "key": "[E] nhặt ghế rồi đánh 2 cái", "need": {"pick": 1}, "then": {"prop_hit": 2},
		"beats": 7, "feed": "chair", "demo": "chair"},
	"dodge_throw": {"say": "Né rồi quật!", "key": "[Space] né đòn đỏ, rồi [E]", "need": {"dodge": 1},
		"then": {"throw": 1}, "beats": 5, "feed": "heavy", "demo": "roll"},
}
## The levels (spec 8.4). "pass": calls to answer; "pass_id": per call id as well.
const LEVELS: Array[Dictionary] = [
	{"name": "Đai vàng", "bpm": 100.0, "pass": 6,
		"calls": ["punch3", "punch3", "kick", "punch3", "kick", "kick", "finish", "finish"]},
	{"name": "Đỡ rồi phản", "bpm": 104.0, "pass": 8, "pass_id": {"counter": 5},
		"calls": ["counter", "counter", "counter", "punch3", "counter", "kick", "counter", "finish", "counter", "punch3"]},
	{"name": "Đòn đỏ thì né", "bpm": 104.0, "pass": 7,
		"calls": ["dodge", "counter", "dodge", "punch3", "counter", "dodge", "counter", "punch3", "dodge", "counter"]},
	{"name": "Quật và đồ nghề", "bpm": 100.0, "pass": 6,
		"calls": ["throw", "throw", "chair", "throw", "dodge_throw", "chair", "dodge_throw", "dodge_throw"]},
]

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
var drill: Drill
var master: Node3D
var master_model: Node3D
var master_bubble: Label3D
var dummy_mat: StandardMaterial3D
## Tests / sims: no card; rng_seed 0 = a random partner AI seed.
var sim: bool = false
var rng_seed: int = 0
var lvl: int = 1
var cfg: Dictionary = {}
var easy: bool = false
var late: bool = false
var free_left: int = 0
var done: bool = false
var won: bool = false
var phase: String = ""                    # "drill" | "done"
var last_result: Dictionary = {}
var props: Array = []
# the partner's feed and the polled counters (no signal for these)
var _feed_t: float = -1.0
var _feed_kind: String = ""
var _attacks_seen: int = 0
var _throws_seen: int = 0
var _picks_seen: int = 0
var _roll_t: float = -99.0
var _clock: float = 0.0
var _hp_seen: float = 0.0
# HUD
var title_panel: PanelContainer
var level_label: Label
var progress_label: Label
var note_label: Label
var banner_panel: PanelContainer
var banner_say: Label
var banner_key: Label
var banner_bar: ProgressBar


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
## A new session at StageShell.level() (tests call it again for the next sim run).
func start_session() -> void:
	_cleanup()
	lvl = clampi(StageShell.level(), 1, LEVELS.size())
	cfg = LEVELS[lvl - 1]
	easy = StageShell.easy()
	late = StageShell.late()
	free_left = StageShell.free_misses()
	done = false
	won = false
	last_result = {}
	_clock = 0.0
	Engine.time_scale = 1.0
	camera.current = false
	player.teleport(PLAYER_START, 0.0)
	player.controls_enabled = true
	player.camera.make_current()
	fight = MeleeFight.new()
	fight.name = "DojoFight"
	add_child(fight)
	fight.setup({"player": player, "force_unarmed": true, "max_attackers": 1, "auto_checkpoint": false,
		"seed": rng_seed if rng_seed != 0 else randi() % 100000})
	combat = fight.combat
	combat.revive()
	_hp_seen = combat.hp
	combat.hit_landed.connect(_on_hit_landed)
	combat.countered.connect(_on_countered)
	combat.finisher.connect(_on_finisher)
	combat.hp_changed.connect(_on_hp_changed)
	fight.lost.connect(_on_lost)
	_throws_seen = combat.throws
	_picks_seen = combat.prop_picks
	_start_drill()
	_refresh_hud()


func _cleanup() -> void:
	_clear_props()
	if drill != null and is_instance_valid(drill):
		drill.stop()
		drill.queue_free()
	drill = null
	if fight != null and is_instance_valid(fight):
		fight.stop()
		fight.queue_free()
	fight = null
	partner = null
	_feed_t = -1.0
	phase = ""
	if master_bubble:
		master_bubble.text = "THẦY: Nghiêm! Lễ!"


func _start_drill() -> void:
	phase = "drill"
	fight.add_wave([_partner_spawn(PARTNER_AT, 0, false)])
	fight.start()
	partner = fight.alive()[0] if not fight.alive().is_empty() else null
	_attacks_seen = partner.attacks if partner else 0
	var calls: Array = []
	for id: Variant in cfg["calls"]:
		var c: Dictionary = (CALLS[String(id)] as Dictionary).duplicate(true)
		c["id"] = String(id)
		calls.append(c)
	drill = Drill.new()
	drill.name = "Drill"
	add_child(drill)
	drill.setup({"calls": calls, "bpm": float(cfg["bpm"]), "slow": SLOW_EASY if easy else 1.0, "demo_beats": DEMO_BEATS,
		"gap_s": GAP_S, "repeat": true, "feed": _feed, "hold": _partner_busy})
	drill.beat.connect(_on_beat)
	drill.shown.connect(_on_shown)
	drill.opened.connect(_on_opened)
	drill.answered.connect(_on_answered)
	drill.missed.connect(_on_missed)
	drill.finished.connect(_on_drill_finished)
	drill.start()


## A padded partner in blue. Drill partners (AI off) stand in guard and only do what the drill asks: too sturdy to knock
## out, the stagger meter out of reach (the drill dazes him when a call needs it), the finisher knocks him down, not out.
## Spar partners (AI on) fight like the clones of the street fights.
func _partner_spawn(at: Vector3, i: int, ai_on: bool, label: String = T_PARTNER) -> Dictionary:
	var o: Dictionary = {"ai": ai_on, "label": label, "seed": (rng_seed if rng_seed != 0 else 4100) + i,
		"body": {"preset": "vovinam", "seed": 4100 + i * 7, "female": false, "backpack": false, "glasses": false}}
	if not ai_on:
		o["stats"] = {"hp": 100000.0, "stagger_max": 100000.0, "finisher_ko": false, "heavy_mix": false}
	return {"archetype": "clone", "at": at, "opts": o}


## The partner's mark for the next call: his own mark, or, when the hero ended farther than HOME_NEAR_M from it (a roll,
## a throw), HOME_STEP_M in front of the hero towards it (on the mat).
static func home_for(hero: Vector3) -> Vector3:
	var to := Vector3(PARTNER_AT.x - hero.x, 0.0, PARTNER_AT.z - hero.z)
	if to.length() <= HOME_NEAR_M:
		return PARTNER_AT
	var at: Vector3 = Vector3(hero.x, PARTNER_AT.y, hero.z) + to.normalized() * HOME_STEP_M
	return Vector3(clampf(at.x, MAT_MIN.x, MAT_MAX.x), PARTNER_AT.y, clampf(at.z, MAT_MIN.y, MAT_MAX.y))


## Drill "hold": the partner is still down or flying after a throw: the demonstration waits for his get-up.
func _partner_busy() -> bool:
	return partner != null and is_instance_valid(partner) and partner.is_busy()


# ===========================================================================
# THE DRILL'S SIGNALS
# ===========================================================================
func _on_beat(i: int) -> void:
	GameFX.play_sfx("drum", DRUM_ACCENT_DB if i == 1 else DRUM_DB, 1.0 if i == 1 else 0.92)


func _on_shown(c: Dictionary, again: bool) -> void:
	_clear_props()
	if partner != null and is_instance_valid(partner):
		partner.place(home_for(player.global_position))
	master_bubble.text = "THẦY: %s" % String(c.get("say", ""))
	_master_demo(String(c.get("demo", "")))
	_set_banner(String(c.get("say", "")).to_upper(), T_AGAIN if again else T_DEMO, false)
	_refresh_hud()


func _on_opened(c: Dictionary) -> void:
	_set_banner(String(c.get("say", "")).to_upper(), String(c.get("key", "")), true)


## The partner feeds the open call (Drill "feed"; n > 0 = again, untimed calls only).
func _feed(c: Dictionary, _n: int) -> void:
	if partner == null or not is_instance_valid(partner):
		return
	_attacks_seen = partner.attacks
	match String(c.get("feed", "")):
		"guard":
			partner.force_block(drill.window_s(c) + 0.2)
		"daze":
			partner.force_daze()
		"stagger":
			partner.force_stagger(drill.window_s(c))
		"light", "heavy":
			_feed_kind = String(c["feed"])
			_feed_t = drill.beat_s() * FEED_LEAD_BEATS
		"chair":
			var off: Vector3 = CHAIR_AT - PARTNER_AT
			var at := Vector3(partner.global_position.x + off.x, CHAIR_AT.y, partner.global_position.z + off.z)
			var ch: ImprovisedWeapon = fight.add_prop("chair", at, 0.4)
			if ch != null:
				props.append(ch)


func _on_answered(c: Dictionary) -> void:
	_feed_t = -1.0
	_float(T_OK, GREEN)
	GameFX.play_sfx("success", -6.0)
	master_bubble.text = "THẦY: Tốt!"
	_set_banner(String(c.get("say", "")).to_upper(), T_OK, false)
	_refresh_hud()


func _on_missed(c: Dictionary, final: bool) -> void:
	_feed_t = -1.0
	_float(T_MISS if final else T_AGAIN, RED)
	GameFX.play_sfx("error", -8.0)
	master_bubble.text = "THẦY: %s" % (T_AGAIN if not final else "Chưa được.")
	_set_banner(String(c.get("say", "")).to_upper(), T_MISS if final else T_AGAIN, false)
	_refresh_hud()


func _on_drill_finished(t: Dictionary) -> void:
	_judge_drill(t)


# ===========================================================================
# THE GAME EVENTS
# ===========================================================================
func _on_hit_landed(target: Node3D, kind: String, result: String) -> void:
	if drill == null or target != partner or result == "blocked" or result == "ignored" or result == "dodged":
		return
	if kind == "jab" or kind == "cross" or kind == "elbow":
		drill.note("light")
	elif kind == "heavy" and result == "guard_break":
		drill.note("guard_break")
	elif kind.begins_with("prop_"):
		drill.note("prop_hit")


func _on_countered(e: Node3D) -> void:
	if drill != null and e == partner:
		drill.note("counter")


func _on_finisher(e: Node3D) -> void:
	if drill != null and e == partner:
		drill.note("finisher")


func _on_hp_changed(hp: float) -> void:
	if hp < _hp_seen - 0.01 and drill != null:
		drill.note("hit_taken")
	_hp_seen = hp


func _on_lost() -> void:
	_fail_stage("Ngã sấp mặt trên thảm võ.")


func _physics_process(delta: float) -> void:
	if done:
		return
	_clock += delta
	if combat == null or not is_instance_valid(combat):
		return
	if combat.is_dodging():
		_roll_t = _clock
	if drill == null or not drill.is_open():
		_update_bar()
		return
	if combat.throws > _throws_seen:
		drill.note("throw", combat.throws - _throws_seen)
	_throws_seen = combat.throws
	if combat.prop_picks > _picks_seen:
		drill.note("pick", combat.prop_picks - _picks_seen)
	_picks_seen = combat.prop_picks
	if partner != null and is_instance_valid(partner):
		if _feed_t >= 0.0:
			_feed_t -= delta
			if _feed_t < 0.0:
				partner.force_attack(_feed_kind)
		if partner.attacks > _attacks_seen:
			_attacks_seen = partner.attacks
			_on_partner_strike(String(partner.results.back()) if not partner.results.is_empty() else "miss")
	_update_bar()


## The partner's fed strike resolved: a punch not countered (the signal came first) comes again while the window has
## time, then the counter call is lost; a red
## strike rolled through answers the roll and leaves him reeling (throwable) for the rest of a "Né rồi quật!".
func _on_partner_strike(r: String) -> void:
	var c: Dictionary = drill.current()
	match String(c.get("feed", "")):
		"light":
			if r == "perfect":
				return
			if drill.time_left() > RESTRIKE_NEED_S:
				_feed_kind = "light"
				_feed_t = RESTRIKE_GAP_S
			else:
				drill.close_miss()
		"heavy":
			if (r == "dodged" or r == "miss") and _clock - _roll_t <= DODGE_GRACE_S:
				drill.note("dodge")
				if drill.is_open() and not (c.get("then", {}) as Dictionary).is_empty():
					partner.force_stagger(maxf(drill.time_left(), 0.3))
			else:
				drill.close_miss()


# ===========================================================================
# THE RESULT
# ===========================================================================
## The rank percentage of a drill (spec 8.4: calls answered, time, hits taken): a call answered first try counts 1,
## on its repeat REPEAT_CREDIT, a forgiven miss FREE_CREDIT; minus HIT_PCT per hit taken (at most HIT_PCT_MAX) and
## SLOW_PCT x the mean answer time (a share of the window; a miss counts as the whole window).
static func pct(t: Dictionary, forgiven: int = 0) -> float:
	var n: float = maxf(float(t.get("calls", 1)), 1.0)
	var first: float = float(t.get("first_try", 0))
	var rep: float = float(t.get("answered", 0)) - first
	var credit: float = first + rep * REPEAT_CREDIT + float(forgiven) * FREE_CREDIT
	var p: float = 100.0 * credit / n - minf(HIT_PCT * float(t.get("hits_taken", 0)), HIT_PCT_MAX) \
		- SLOW_PCT * float(t.get("latency", 0.0)) / n
	return clampf(p, 0.0, 100.0)


static func rank_of(p: float) -> String:
	if p >= RANK_S:
		return "S"
	if p >= RANK_A:
		return "A"
	if p >= RANK_B:
		return "B"
	return "C"


## The calls a pass needs: the level's count, one more when late, never more than the calls.
func need_calls() -> int:
	return mini(int(cfg.get("pass", 0)) + (1 if late else 0), (cfg.get("calls", []) as Array).size())


func _judge_drill(t: Dictionary) -> void:
	var forgiven: int = mini(free_left, int(t["missed"]))
	var ok: bool = int(t["answered"]) + forgiven >= need_calls()
	var why: String = "Đạt %d/%d lượt, cần %d." % [int(t["answered"]) + forgiven, int(t["calls"]), need_calls()]
	var pid: Dictionary = cfg.get("pass_id", {})
	for id: Variant in pid.keys():
		var got: Array = (t["by_id"] as Dictionary).get(id, [0, 0])
		if int(got[0]) < int(pid[id]):
			ok = false
			why = "%s đạt %d/%d, cần %d." % [String((CALLS[String(id)] as Dictionary)["say"]), int(got[0]), int(got[1]),
				int(pid[id])]
	var p: float = pct(t, forgiven)
	if p < RANK_B:
		ok = false
	last_result = {"won": ok, "pct": p, "rank": rank_of(p) if ok else "C", "tally": t, "forgiven": forgiven, "why": why}
	if ok:
		_complete_stage()
	else:
		_fail_stage(why)


# ===========================================================================
# 3D
# ===========================================================================
func _apply_mat_texture() -> void:
	mat_pad.use_collision = true
	# the courtyard floor around the mat (the campus here has no colliders): a roll off the mat lands on the tiles
	var ground := StaticBody3D.new()
	ground.name = "CourtFloor"
	var gcs := CollisionShape3D.new()
	var gbs := BoxShape3D.new()
	gbs.size = Vector3(80.0, 1.0, 80.0)
	gcs.shape = gbs
	gcs.position = Vector3(0.0, -0.5, 0.0)
	ground.add_child(gcs)
	add_child(ground)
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
	dummy.position = DUMMY_AT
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


## The master shows the call on the dummy: he turns to it, plays the move, the dummy rocks and flashes, he turns back.
func _master_demo(demo: String) -> void:
	if master_model == null:
		return
	var clip: String = String({"punch": "punch", "kick": "kick", "finish": "kick_l", "block": "punch_l", "roll": "kick",
		"throw": "punch", "chair": "punch"}.get(demo, ""))
	if clip == "":
		return
	var face: float = atan2(DUMMY_AT.x - master.position.x, DUMMY_AT.z - master.position.z)
	var tw := create_tween()
	tw.tween_property(master_model, "rotation:y", face, 0.15)
	tw.tween_callback(_master_clip.bind(clip))
	tw.tween_interval(0.3)
	tw.tween_callback(_dummy_hit)
	tw.tween_interval(0.35)
	tw.tween_property(master_model, "rotation:y", PI, 0.2)


func _master_clip(clip: String) -> void:
	if is_instance_valid(master_model):
		CharacterBuilder.play(master_model, clip, 0.6)


func _dummy_hit() -> void:
	if dummy_mat:
		dummy_mat.emission_energy_multiplier = 1.6
	GameFX.play_sfx("res://assets/audio/crash_bump.wav", -8.0, 1.4)
	var tw := create_tween()
	tw.tween_property(dummy, "rotation_degrees:x", -14.0, 0.08)
	tw.tween_property(dummy, "rotation_degrees:x", 0.0, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(dummy_mat, "emission_energy_multiplier", 0.0, 0.3)


func _float(text: String, col: Color) -> void:
	var at: Vector3 = partner.global_position if partner != null and is_instance_valid(partner) else PARTNER_AT
	GameFX.float_text(self, at + Vector3(0.0, 2.3, 0.0), text, col, 52, 0.9)


func _clear_props() -> void:
	if combat != null and is_instance_valid(combat) and combat.held_prop != null:
		combat.drop_prop()
	for p: Variant in props:
		if is_instance_valid(p):
			if combat != null and is_instance_valid(combat):
				combat.remove_prop(p)
			(p as Node).queue_free()
	props.clear()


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
	v.add_child(_lab(T_TITLE, 14, CYAN))
	level_label = _lab("", 22, GOLD)
	level_label.add_theme_font_override("font", GameFX.vice_font(0.7, 0.18))
	v.add_child(level_label)
	progress_label = _lab("", 15, Color(0.92, 0.92, 0.96))
	v.add_child(progress_label)
	note_label = _lab("", 14, CYAN)
	v.add_child(note_label)
	hud.add_child(title_panel)
	HudSlots.claim(title_panel, HudSlots.TOP_LEFT, 0, {"fit": true})
	banner_panel = _panel(GOLD)
	banner_panel.custom_minimum_size = Vector2(560.0, 0.0)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 2)
	banner_panel.add_child(bv)
	banner_say = _lab("", 50, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	banner_say.add_theme_font_override("font", GameFX.vice_font(0.9, 0.24))
	banner_say.add_theme_color_override("font_outline_color", INK)
	banner_say.add_theme_constant_override("outline_size", 12)
	bv.add_child(banner_say)
	banner_key = _lab("", 24, CYAN, HORIZONTAL_ALIGNMENT_CENTER)
	bv.add_child(banner_key)
	banner_bar = GameFX.make_bar(0.0, GOLD, 10)
	bv.add_child(banner_bar)
	banner_panel.visible = false
	hud.add_child(banner_panel)
	HudSlots.claim(banner_panel, HudSlots.BOTTOM_CENTER, 0, {"fit": true})


func _set_banner(say: String, key: String, live: bool) -> void:
	if banner_panel == null:
		return
	banner_panel.visible = true
	banner_say.text = say
	banner_key.text = key
	banner_say.modulate = Color(1, 1, 1, 1.0 if live else 0.55)
	banner_key.add_theme_color_override("font_color", CYAN if live else Color(0.85, 0.85, 0.9))
	banner_bar.visible = live


func _update_bar() -> void:
	if banner_bar == null or not banner_bar.visible or drill == null:
		return
	var c: Dictionary = drill.current()
	var w: float = drill.window_s(c) if not c.is_empty() else 0.0
	banner_bar.value = clampf(drill.time_left() / w, 0.0, 1.0) * banner_bar.max_value if w > 0.0 and drill.is_open() else 0.0


func _refresh_hud() -> void:
	if level_label == null:
		return
	level_label.text = T_LEVEL % [lvl, String(cfg.get("name", ""))]
	if drill != null:
		progress_label.text = T_PROGRESS % [drill.n_answered, (cfg.get("calls", []) as Array).size(), need_calls()]
	var notes: PackedStringArray = []
	if free_left > 0:
		notes.append(T_FREE % free_left)
	if late:
		notes.append(T_LATE)
	note_label.text = "   ·   ".join(notes)
	note_label.visible = not notes.is_empty()


# ===========================================================================
# END
# ===========================================================================
func _lines() -> Array:
	var t: Dictionary = last_result.get("tally", {})
	var p: float = float(last_result.get("pct", 0.0))
	var i: int = StageShell.LETTERS.find(String(last_result.get("rank", "C")))
	var next_need: String = "%d %%" % int([RANK_S, RANK_S, RANK_A, RANK_B][i]) if i > 0 else ""
	return [["Lượt đạt", "%d/%d" % [int(t.get("answered", 0)) + int(last_result.get("forgiven", 0)), int(t.get("calls", 0))], ""],
		["Bị đánh trúng", "%d lần" % int(t.get("hits_taken", 0)), ""],
		["Điểm buổi tập", "%d %%" % int(p), next_need]]


func _complete_stage() -> void:
	if done:
		return
	if last_result.is_empty():
		var t: Dictionary = drill.tally() if drill != null else {}
		var p0: float = maxf(pct(t), RANK_B) if not t.is_empty() else RANK_A
		last_result = {"won": true, "pct": p0, "rank": rank_of(p0), "tally": t, "forgiven": 0}
	done = true
	won = true
	phase = "done"
	Engine.time_scale = 1.0
	_end_fight()
	if sim:
		return
	GameFX.play_sfx("res://assets/audio/victory_fanfare.wav", 2.0)
	var p: float = float(last_result["pct"])
	StageShell.finish(STAGE_ID, {"won": true, "rank": String(last_result["rank"]), "score": int(p * 10.0), "host": self,
		"title": "Võ đường · %s" % String(cfg.get("name", "")), "lines": _lines(),
		"detail": "level=%d pct=%d tally=%s" % [lvl, int(p), str(last_result.get("tally", {}))],
		"next": func() -> void: StageManager.change_stage(StageManager.StageID.STAGE_5_CANTEEN)})


func _fail_stage(reason: String) -> void:
	if done:
		return
	if last_result.is_empty() or bool(last_result.get("won", false)):
		last_result = {"won": false, "pct": 0.0, "rank": "C", "tally": drill.tally() if drill != null else {}, "why": reason}
	done = true
	won = false
	phase = "done"
	Engine.time_scale = 1.0
	_end_fight()
	if sim:
		return
	GameFX.play_sfx("res://assets/audio/absent_gameover.wav", 2.0)
	StageShell.finish(STAGE_ID, {"won": false, "rank": "C", "score": 0, "host": self,
		"title": "Võ đường · %s" % String(cfg.get("name", "")), "lines": _lines(), "detail": reason, "tip": T_TIP,
		"next": func() -> void: StageManager.change_stage(StageManager.StageID.STAGE_5_CANTEEN)})


func _end_fight() -> void:
	if drill != null and is_instance_valid(drill):
		drill.stop()
	_feed_t = -1.0
	if banner_panel:
		banner_panel.visible = false
	if player:
		player.controls_enabled = false


## StageShell's retry ([R] / THỬ LẠI): the level again in place (the courtyard and the cast stay built).
func shell_retry() -> void:
	start_session()
