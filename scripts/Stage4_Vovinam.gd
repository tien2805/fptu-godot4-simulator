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
# comes again once, then counts as a miss. Level 5 is the belt exam (spar, then the #21 finisher as five tells).
# Dễ: the bars 30 % longer (Drill "slow"). The class's free miss (Linh: "lỗi đầu tiên của buổi không bị tính") forgives
# the session's first mistake: a call redone then counts as answered first time, a call missed as answered (FREE_CREDIT
# in the score); late ("TRỄ 5 PHÚT") needs one call more. The pass: the count the HUD shows ("Đạt X/N · cần P", the
# forgiven miss included) and gate_pct() >= RANK_B (the repeats and the hits, never the answer times). The rank: calls answered (first try or on the repeat), how fast, the hits taken (pct(): S 90 %, A 75 %, B 60 %;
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
const HEAVY_NEED_S: float = 1.1           # "Lăn né!": a red strike that landed comes again when the window has this long
                                          #   (the red tell + the impact + a reaction: on Dễ's longer bars)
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
const HP_FLOOR: float = 0.35               # the drill's padded partner never knocks the hero out: under this share of his
const HP_BACK: float = 0.6                 #   HP the master steps in ("Thở đi!") and he is back to this share
const T_TITLE: String = "MÀN 4 · VÕ ĐƯỜNG VOVINAM"
const T_LEVEL: String = "Cấp %d · %s"
const T_PROGRESS: String = "Đạt %d/%d · cần %d"
const T_FREE: String = "Miễn lỗi: %d"
const T_FORGIVEN: String = "Lỗi này được miễn."
const T_LATE: String = "Trễ 5 phút: cần thêm 1 lượt"
const T_DEMO: String = "Thầy làm mẫu..."
const T_AGAIN: String = "Làm lại!"
const T_OK: String = "ĐẠT!"
const T_MISS: String = "TRƯỢT"
const T_PARTNER: String = "Đồng môn"
const T_TIP: String = "Nhìn tay thầy trước, banner hiện phím thì làm theo ngay."
const T_SPAR: String = "Đối luyện: còn %d người"
const T_TELLS: String = "Đòn 21: %d/%d · cần %d"
## The pass check's reason (gate_pct): the score without the answer times and what cost it (T_WHY_*, joined by ", ").
const T_SCORE: String = "Điểm %d %%, cần %d %%: %s."
const T_WHY_MISSED: String = "%d lượt hụt"
const T_WHY_REDONE: String = "%d lượt phải làm lại"
const T_WHY_HITS: String = "%d lần bị đánh trúng"
const T_WHY_SPAR_HITS: String = "%d lần bị đánh trúng khi đối luyện"
const T_HUD_REDONE: String = " · làm lại %d"
const T_HUD_ID: String = " · %s %d/%d"         # a level's per-call pass count (level 2: the counters)
const T_ID_SHORT: Dictionary = {"counter": "phản đòn", "dodge": "lăn né", "dodge_throw": "né rồi quật"}
const T_HUD_SPAR_HITS: String = " · trúng đòn %d/%d"
const T_WHY_SPAR_MAX: String = "Bị trúng %d đòn khi đối luyện, tối đa %d."
const SPAR_HITS_EASY: int = 2
const T_HUD_HITS: String = " · trúng đòn %d"
const T_BREATHE: String = "THẦY: Dừng! Thở đi, rồi làm tiếp."
const T_EXAMINER: String = "Huynh trưởng"
const T_TIP_EXAM: String = "Đối luyện: đỡ đòn vàng, lăn đòn đỏ. Đòn 21: nhìn huynh trưởng, bấm đúng phím trong 0,9 giây."
# Level 5, the belt exam: the spar (three partners, two at once), then the #21 finisher as five tells on the examiner.
const SPAR_AT: Array[Vector3] = [Vector3(-2.4, 0.12, -0.4), Vector3(0.0, 0.12, -1.0), Vector3(2.4, 0.12, -0.4)]
## Thường: the spar partners fight like the trained students of the street Vovinam fights (SideVovinam.STUDENT: quicker,
## more often, harder, a guard); Dễ: the plain clone.
const SPAR_STUDENT: Dictionary = {"light_dmg": 14.0, "heavy_dmg": 30.0, "windup": 0.24, "think": Vector2(0.35, 0.9),
	"cooldown": Vector2(0.5, 1.2), "heavy_chance": 0.35, "block_chance": 0.3, "chain": 2, "stagger_max": 75.0}
const SPAR_PAR_S: float = 9.0             # the spar's time for the full time share of the exam's rank
const SPAR_HITS_ZERO: float = 6.0         # hits taken in the spar that leave nothing of its hits share
const EXAM_TELL_W: float = 50.0           # the exam's rank: the tells 50 %, the hits taken in the spar 30 %, its time 20 %
const EXAM_HITS_W: float = 30.0
const EXAM_TIME_W: float = 20.0
const TELL_GAP_S: float = 0.6
const LEAN_RAD: float = 0.3
const CINE_S: float = 2.6                 # the kept #21 cinematic (game time, the slow motion stretches it)
## The five tells of the #21 (spec 8.4): 0.9 s each (x 1.3 on Dễ), one retry each, no demonstration.
const TELLS: Dictionary = {
	"tell_a": {"say": "Nghiêng trái!", "key": "[A]", "need": {"key_a": 1}, "secs": 0.9, "pose": "lean_l"},
	"tell_d": {"say": "Nghiêng phải!", "key": "[D]", "need": {"key_d": 1}, "secs": 0.9, "pose": "lean_r"},
	"tell_space": {"say": "Nhấc chân!", "key": "[Space]", "need": {"key_space": 1}, "secs": 0.9, "pose": "leg"},
	"tell_q": {"say": "Nó chụp tới!", "key": "[Q]", "need": {"key_q": 1}, "secs": 0.9, "pose": "grab"},
	"tell_e": {"say": "Sơ hở!", "key": "[E]", "need": {"key_e": 1}, "secs": 0.9, "pose": "open"},
}
const TELL_KEYS: Dictionary = {KEY_A: "key_a", KEY_LEFT: "key_a", KEY_D: "key_d", KEY_RIGHT: "key_d", KEY_SPACE: "key_space",
	KEY_Q: "key_q", KEY_E: "key_e"}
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
		"then": {"throw": 1}, "beats": 5, "feed": "heavy", "demo": "roll", "fed": true},
}
## The levels (spec 8.4). "pass": calls to answer; "pass_id": per call id as well (both on the HUD); level 5
## "spar_hits_max": the hits the spar may land on the hero (Dễ: SPAR_HITS_EASY more; one more fails the exam at once).
## Fix round B1/B2 (the pass on the HUD's counts, the latency in the rank only; sim_dojo perks off and on): level 1
## every call (spec 6 of 8), level 2 all six counters (spec 5), level 3 8 of 10 (spec 7) with 3 of the 4 rolls, level 4
## all three "Né rồi quật", level 5 at most SPAR_HITS_MAX hits in the spar.
const LEVELS: Array[Dictionary] = [
	{"name": "Đai vàng", "bpm": 100.0, "pass": 8,
		"calls": ["punch3", "punch3", "kick", "punch3", "kick", "kick", "finish", "finish"]},
	{"name": "Đỡ rồi phản", "bpm": 104.0, "pass": 8, "pass_id": {"counter": 6},
		"calls": ["counter", "counter", "counter", "punch3", "counter", "kick", "counter", "finish", "counter", "punch3"]},
	{"name": "Đòn đỏ thì né", "bpm": 100.0, "pass": 8, "pass_id": {"dodge": 3},
		"calls": ["dodge", "counter", "dodge", "punch3", "counter", "dodge", "counter", "punch3", "dodge", "counter"]},
	{"name": "Quật và đồ nghề", "bpm": 108.0, "pass": 6, "pass_id": {"dodge_throw": 3},
		"calls": ["throw", "throw", "chair", "throw", "dodge_throw", "chair", "dodge_throw", "dodge_throw"]},
	{"name": "Thi lên đai", "bpm": 108.0, "spar": true, "pass": 4, "spar_hits_max": 2,
		"tells": ["tell_a", "tell_d", "tell_space", "tell_q", "tell_e"]},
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
## The session's mistakes in order (the call index of each first failed try), and how each ended (B2: free misses).
var _errs: Array[int] = []
var _redone: Dictionary = {}               # call index -> true: answered on its repeat
var _lost: Dictionary = {}                 # call index -> true: missed for good
var won: bool = false
var phase: String = ""                    # "drill" | "spar" | "tells" | "cine" | "done"
var last_result: Dictionary = {}
var props: Array = []
# level 5
var examiner: MeleeEnemy
var spar_s: float = 0.0
var spar_hits: int = 0
var _spar_t0: float = 0.0
var _cine_t: float = -1.0
# the partner's feed and the polled counters (no signal for these)
var _feed_t: float = -1.0
var _feed_kind: String = ""
var _attacks_seen: int = 0
var _throws_seen: int = 0
var _picks_seen: int = 0
var _roll_t: float = -99.0
var _clock: float = 0.0
var _hp_seen: float = 0.0
var _exam_body: Node3D = null             # level 5: the examiner's body, built with the spar (N1)
var _fed_hit: bool = false                 # the partner's fed strike of the open call landed (the next strike resolves it)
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
	_errs.clear()
	_redone.clear()
	_lost.clear()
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
	if bool(cfg.get("spar", false)):
		_start_spar()
	else:
		_start_drill()
	_refresh_hud()


func _cleanup() -> void:
	_clear_props()
	if drill != null and is_instance_valid(drill):
		drill.stop()
		drill.queue_free()
	drill = null
	if combat != null and is_instance_valid(combat):
		combat.enabled = false                 # its last frame must not set a guard on the hero (S1)
		if combat.pose != null and is_instance_valid(combat.pose):
			combat.pose.queue_free()           # on the hero's model, not under the fight: it would outlive it
		combat.pose = null
	if _exam_body != null and is_instance_valid(_exam_body) and not _exam_body.is_inside_tree():
		_exam_body.free()
	_exam_body = null
	if fight != null and is_instance_valid(fight):
		fight.stop()
		fight.queue_free()
	fight = null
	partner = null
	examiner = null
	spar_s = 0.0
	spar_hits = 0
	_cine_t = -1.0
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
	elif not easy:
		o["stats"] = SPAR_STUDENT.duplicate()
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
# LEVEL 5: THE BELT EXAM
# ===========================================================================
## The spar: three partners in blue with the AI of the street fights, two at a time. Then the examiner (AI off) for the
## #21's tells.
func _start_spar() -> void:
	phase = "spar"
	fight.max_attackers = 2
	var w: Array = []
	for i: int in SPAR_AT.size():
		w.append(_partner_spawn(SPAR_AT[i], 1 + i, true))
	fight.add_wave(w)
	var ex: Dictionary = _partner_spawn(PARTNER_AT, 9, false, T_EXAMINER)
	var look: Dictionary = (CombatData.archetype("clone")["look"] as Dictionary).duplicate()
	var bo: Dictionary = ex["opts"]["body"]
	for k: String in bo.keys():
		look[k] = bo[k]
	look["rigged"] = true
	look["name"] = "Body"
	_exam_body = CharacterBuilder.build(look)
	(ex["opts"] as Dictionary)["body_fn"] = _take_exam_body
	fight.add_wave([ex])
	fight.wave_cleared.connect(_on_wave_cleared)
	fight.wave_started.connect(_on_wave_started)
	fight.enemy_ko.connect(_on_spar_ko)
	fight.start()
	_spar_t0 = _clock
	master_bubble.text = "THẦY: Thi lên đai! Đối luyện!"
	_set_banner("ĐỐI LUYỆN!", "hạ cả ba đồng môn", false)


## The examiner's body built in _start_spar (MeleeEnemy's body_fn; a fresh one if it is gone).
func _take_exam_body(look: Dictionary) -> Node3D:
	var b: Node3D = _exam_body if _exam_body != null and is_instance_valid(_exam_body) else CharacterBuilder.build(look)
	_exam_body = null
	return b


func _on_spar_ko(_e: MeleeEnemy) -> void:
	_refresh_hud()


func _on_wave_cleared(i: int) -> void:
	if i != 0 or phase != "spar":
		return
	spar_s = _clock - _spar_t0
	master_bubble.text = "THẦY: Huynh trưởng lên! Đòn 21!"
	_set_banner("ĐÒN CHÂN KẸP CỔ SỐ 21", "nhìn huynh trưởng, bấm đúng phím", false)


## The examiner is in: the hero squares up in front of him, the controls lock, the five tells start.
func _on_wave_started(i: int) -> void:
	if i != 1 or phase != "spar":
		return
	examiner = fight.alive()[0] if not fight.alive().is_empty() else null
	partner = examiner
	if examiner == null:
		return
	player.teleport(PLAYER_START, 0.0)
	player.controls_enabled = false
	combat.enabled = false
	examiner.place(PARTNER_AT)
	phase = "tells"
	var calls: Array = []
	for id: Variant in cfg["tells"]:
		var c: Dictionary = (TELLS[String(id)] as Dictionary).duplicate(true)
		c["id"] = String(id)
		calls.append(c)
	drill = Drill.new()
	drill.name = "Tells"
	add_child(drill)
	drill.setup({"calls": calls, "bpm": float(cfg["bpm"]), "slow": SLOW_EASY if easy else 1.0, "demo_beats": 0,
		"gap_s": TELL_GAP_S, "repeat": true})
	drill.beat.connect(_on_beat)
	drill.opened.connect(_on_tell_opened)
	drill.answered.connect(_on_answered)
	drill.missed.connect(_on_missed)
	drill.finished.connect(_on_tells_finished)
	drill.start()
	_refresh_hud()


func _on_tell_opened(c: Dictionary) -> void:
	master_bubble.text = "THẦY: %s" % String(c.get("say", ""))
	_set_banner(String(c.get("say", "")).to_upper(), String(c.get("key", "")), true)
	_tell_pose(String(c.get("pose", "")))
	_refresh_hud()


## The examiner shows the tell: a lean (the body tilted), the lifted leg (the heavy wind-up), the grab (the fist pulled
## back), the opening (reeling).
func _tell_pose(p: String) -> void:
	if examiner == null or not is_instance_valid(examiner) or examiner.body == null:
		return
	examiner.body.rotation.z = 0.0
	match p:
		"lean_l", "lean_r":
			examiner.pose.set_pose("dodge_lean")
			examiner.body.rotation.z = LEAN_RAD if p == "lean_l" else -LEAN_RAD
		"leg":
			examiner.pose.set_pose("windup")
		"grab":
			examiner.pose.set_pose("jab_windup_r")
		"open":
			examiner.pose.set_pose("stunned", 1.2)
		_:
			examiner.pose.set_pose("guard")


func _unhandled_input(event: InputEvent) -> void:
	if phase != "tells":
		return
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo or not TELL_KEYS.has(k.physical_keycode):
		return
	tell_key(String(TELL_KEYS[k.physical_keycode]))
	get_viewport().set_input_as_handled()


## A key during a tell ("key_a", "key_d", "key_space", "key_q", "key_e"): the right one answers it, any other loses it
## (tests and sims call this).
func tell_key(k: String) -> void:
	if phase != "tells" or drill == null or not drill.is_open():
		return
	if (drill.current().get("need", {}) as Dictionary).has(k):
		drill.note(k)
	else:
		drill.close_miss()


## The exam's rank percentage: the tells EXAM_TELL_W (first try 1, on the retry REPEAT_CREDIT, forgiven FREE_CREDIT,
## less SLOW_PCT % x the mean answer time as in pct()), the hits taken in the spar EXAM_HITS_W (none = all of it,
## SPAR_HITS_ZERO = nothing), the spar's time against SPAR_PAR_S EXAM_TIME_W.
static func exam_pct(t: Dictionary, forgiven: int, hits: int, secs: float) -> float:
	var n: float = maxf(float(t.get("calls", 1)), 1.0)
	var first: float = float(t.get("first_try", 0))
	var rep: float = float(t.get("answered", 0)) - first
	var credit: float = (first + rep * REPEAT_CREDIT + float(forgiven) * FREE_CREDIT) / n \
		- SLOW_PCT / 100.0 * float(t.get("latency", 0.0)) / n
	var p: float = EXAM_TELL_W * clampf(credit, 0.0, 1.0) \
		+ EXAM_HITS_W * clampf(1.0 - float(hits) / SPAR_HITS_ZERO, 0.0, 1.0) \
		+ EXAM_TIME_W * clampf(SPAR_PAR_S / maxf(secs, 1.0), 0.0, 1.0)
	return clampf(p, 0.0, 100.0)


func _on_tells_finished(t: Dictionary) -> void:
	_tell_pose("")
	var fg: Array[int] = forgiveness()
	var forgiven: int = fg[0]
	var tf: Dictionary = forgiven_tally(t, fg[1])
	var ok: bool = int(t["answered"]) + forgiven >= need_calls()
	var why: String = "Đòn 21: đạt %d/%d thế, cần %d." % [int(t["answered"]) + forgiven, int(t["calls"]), need_calls()]
	var p: float = exam_pct(tf, forgiven, spar_hits, spar_s)
	var g: float = exam_gate_pct(tf, forgiven, spar_hits)
	if g < RANK_B and ok:
		ok = false
		why = score_why(g, tf, forgiven, 0, spar_hits)
	if ok:
		p = maxf(p, RANK_B)                    # a pass is at least B: the answer times only move it up the ranks
	last_result = {"won": ok, "pct": p, "rank": rank_of(p) if ok else "C", "tally": t, "forgiven": forgiven,
		"forgiven_redo": fg[1], "why": why}
	if ok:
		_finisher_success()
	else:
		_fail_stage(why)


## The kept #21 cinematic: slow motion, the flash, the master's shout, the examiner falls, the stage camera orbits.
func _finisher_success() -> void:
	phase = "cine"
	_cine_t = CINE_S
	if banner_panel:
		banner_panel.visible = false
	GameFX.slow_motion(0.28, 1.5)
	GameFX.flash(Color.WHITE, 0.7, 0.5)
	GameFX.shake(0.9)
	GameFX.play_sfx("explode")
	GameFX.play_sfx("res://assets/audio/crash_bump.wav", 4.0, 0.7)
	master_bubble.text = "THẦY: TUYỆT KỸ SỐ 21!!!"
	var target: Node3D = examiner if examiner != null and is_instance_valid(examiner) else dummy
	GameFX.float_text(self, target.global_position + Vector3(0, 2.6, 0), "ĐÒN CHÂN KẸP CỔ SỐ 21!!!", GOLD, 64, 2.0)
	if player.model:
		CharacterBuilder.play(player.model, "kick", 0.6)
	var tw := create_tween()
	if examiner != null and is_instance_valid(examiner) and examiner.body != null:
		examiner.set_physics_process(false)
		examiner.body.rotation.z = 0.0
		tw.tween_property(examiner.body, "rotation:x", deg_to_rad(-84.0), 0.5).set_trans(Tween.TRANS_BOUNCE) \
			.set_ease(Tween.EASE_OUT)
	else:
		tw.tween_property(dummy, "rotation_degrees:x", -88.0, 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	camera.global_transform = player.camera.global_transform
	camera.fov = player.camera.fov
	camera.make_current()
	var at: Vector3 = target.global_position
	var cam_tw := create_tween()
	cam_tw.tween_property(camera, "global_position", at + Vector3(2.2, 1.9, 3.2), 0.9).set_ease(Tween.EASE_OUT)
	cam_tw.tween_property(camera, "global_position", at + Vector3(-2.6, 1.6, 2.8), 1.5)
	cam_tw.parallel().tween_property(camera, "fov", 42.0, 1.2)


func _process(delta: float) -> void:
	if _cine_t < 0.0:
		return
	_cine_t -= delta
	var target: Node3D = examiner if examiner != null and is_instance_valid(examiner) else dummy
	if camera.global_position.distance_squared_to(target.global_position) > 0.01:
		camera.look_at(target.global_position + Vector3(0, 0.6, 0), Vector3.UP)
	if _cine_t <= 0.0:
		_cine_t = -1.0
		_complete_stage()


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
	if drill != null and drill.again:
		_redone[drill.index] = true
	_feed_t = -1.0
	if phase == "tells":
		_tell_pose("")
	_float(T_OK, GREEN)
	GameFX.play_sfx("success", -6.0)
	master_bubble.text = "THẦY: Tốt!"
	_set_banner(String(c.get("say", "")).to_upper(), T_OK, false)
	_refresh_hud()


func _on_missed(c: Dictionary, final: bool) -> void:
	var spared: bool = false                # the session's first mistake with a free miss left (B2)
	if drill != null:
		if not drill.again:
			_errs.append(drill.index)
			spared = _errs.size() <= free_left
		if final:
			_lost[drill.index] = true
	_feed_t = -1.0
	if phase == "tells":
		_tell_pose("")
	_float(T_MISS if final else T_AGAIN, RED)
	GameFX.play_sfx("error", -8.0)
	master_bubble.text = "THẦY: %s" % (T_AGAIN if not final else "Chưa được.")
	if spared:
		master_bubble.text += " " + T_FORGIVEN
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
	var hit: bool = hp < _hp_seen - 0.01
	_hp_seen = hp
	if hit and phase == "spar":
		spar_hits += 1
		_refresh_hud()
		if spar_hits > spar_hits_max() and last_result.is_empty():
			last_result = {"won": false, "pct": 0.0, "rank": "C", "tally": {},
				"why": T_WHY_SPAR_MAX % [spar_hits, spar_hits_max()]}
			_fail_stage.call_deferred(String(last_result["why"]))   # after the damage call that landed it
	elif hit and drill != null:
		drill.note("hit_taken")
		_refresh_hud.call_deferred()           # after _close_fed_miss may take a fed hit back
		_fed_hit = drill.is_open() and bool(drill.current().get("fed", false))
		if phase == "drill" and hp < combat.max_hp * HP_FLOOR:
			combat.hp = combat.max_hp * HP_BACK   # (in the damage call: it never reaches 0)
			_hp_seen = combat.hp
			master_bubble.text = T_BREATHE
			combat.hp_changed.emit(combat.hp)


func _on_lost() -> void:
	if phase == "spar" and last_result.is_empty():
		last_result = {"won": false, "pct": 0.0, "rank": "C", "tally": {}, "why": "Thua đối luyện."}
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
	var landed: bool = _fed_hit
	_fed_hit = false
	var c: Dictionary = drill.current()
	match String(c.get("feed", "")):
		"light":
			if r == "perfect":
				return
			if drill.time_left() > RESTRIKE_NEED_S:
				_feed_kind = "light"
				_feed_t = RESTRIKE_GAP_S
			else:
				_close_fed_miss(landed)
		"heavy":
			if (r == "dodged" or r == "miss") and _clock - _roll_t <= DODGE_GRACE_S:
				drill.note("dodge")
				if drill.is_open() and not (c.get("then", {}) as Dictionary).is_empty():
					partner.force_stagger(maxf(drill.time_left(), 0.3))
			elif drill.is_open() and (c.get("then", {}) as Dictionary).is_empty() and drill.time_left() > HEAVY_NEED_S:
				_feed_kind = "heavy"
				_feed_t = RESTRIKE_GAP_S
			else:
				_close_fed_miss(landed)


## A fed strike closed its call as a miss: when it landed, that hit is the miss itself, not one more hit taken.
func _close_fed_miss(landed: bool) -> void:
	if landed and drill.hits_taken > 0:
		drill.hits_taken -= 1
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


## The free misses spent so far: [calls missed that count as answered, calls redone that count as first try] (the first
## free_left mistakes of the session, B2).
func forgiveness() -> Array[int]:
	var fm: int = 0
	var fr: int = 0
	for i: int in mini(free_left, _errs.size()):
		if _redone.has(_errs[i]):
			fr += 1
		elif _lost.has(_errs[i]):
			fm += 1
	return [fm, fr]


## The forgiven misses per call id (a level's "pass_id" counts them: the forgiven call counts as answered).
func forgiven_ids() -> Dictionary:
	var out: Dictionary = {}
	if drill == null:
		return out
	for i: int in mini(free_left, _errs.size()):
		var k: int = _errs[i]
		if _lost.has(k) and not _redone.has(k) and k < drill.calls.size():
			var id: String = String(drill.calls[k].get("id", ""))
			out[id] = int(out.get(id, 0)) + 1
	return out


## The tally with the forgiven repeats as first tries (what pct() and the gate read).
static func forgiven_tally(t: Dictionary, redo_forgiven: int) -> Dictionary:
	var t2: Dictionary = t.duplicate()
	t2["first_try"] = mini(int(t.get("first_try", 0)) + redo_forgiven, int(t.get("answered", 0)))
	return t2


## The pass check (B1): pct() without the answer times, so a pass rests on what the HUD counts (calls answered, the
## repeats, the hits taken); the answer times count in the rank only.
static func gate_pct(t: Dictionary, forgiven: int = 0) -> float:
	var t2: Dictionary = t.duplicate()
	t2["latency"] = 0.0
	return pct(t2, forgiven)


## The exam's pass check: exam_pct() without the tells' answer times and with the spar's time at par.
static func exam_gate_pct(t: Dictionary, forgiven: int, hits: int) -> float:
	var t2: Dictionary = t.duplicate()
	t2["latency"] = 0.0
	return exam_pct(t2, forgiven, hits, SPAR_PAR_S)


## The fail reason of the pass check: the score and only the causes that cost it (missed, redone, hits).
static func score_why(g: float, t: Dictionary, forgiven: int, hits: int, spar_hits: int) -> String:
	var parts: PackedStringArray = []
	var missed: int = int(t.get("missed", 0)) - forgiven
	var redone: int = int(t.get("answered", 0)) - int(t.get("first_try", 0))
	if missed > 0:
		parts.append(T_WHY_MISSED % missed)
	if redone > 0:
		parts.append(T_WHY_REDONE % redone)
	if hits > 0:
		parts.append(T_WHY_HITS % hits)
	if spar_hits > 0:
		parts.append(T_WHY_SPAR_HITS % spar_hits)
	return T_SCORE % [int(g), int(RANK_B), ", ".join(parts) if not parts.is_empty() else T_WHY_MISSED % 0]


static func rank_of(p: float) -> String:
	if p >= RANK_S:
		return "S"
	if p >= RANK_A:
		return "A"
	if p >= RANK_B:
		return "B"
	return "C"


## Level 5: the hits the spar may land (the level's "spar_hits_max", Dễ SPAR_HITS_EASY more).
func spar_hits_max() -> int:
	return int(cfg.get("spar_hits_max", 99)) + (SPAR_HITS_EASY if easy else 0)


## The calls a pass needs: the level's count, one more when late, never more than the calls.
func need_calls() -> int:
	var n: int = (cfg.get("tells", cfg.get("calls", [])) as Array).size()
	return mini(int(cfg.get("pass", 0)) + (1 if late else 0), n)


func _judge_drill(t: Dictionary) -> void:
	var fg: Array[int] = forgiveness()
	var forgiven: int = fg[0]
	var tf: Dictionary = forgiven_tally(t, fg[1])
	var ok: bool = int(t["answered"]) + forgiven >= need_calls()
	var why: String = "Đạt %d/%d lượt, cần %d." % [int(t["answered"]) + forgiven, int(t["calls"]), need_calls()]
	var pid: Dictionary = cfg.get("pass_id", {})
	var fid: Dictionary = forgiven_ids()
	for id: Variant in pid.keys():
		var got: Array = (t["by_id"] as Dictionary).get(id, [0, 0])
		var n_ok: int = int(got[0]) + int(fid.get(String(id), 0))
		if n_ok < int(pid[id]):
			ok = false
			why = "%s đạt %d/%d, cần %d." % [String((CALLS[String(id)] as Dictionary)["say"]), n_ok, int(got[1]),
				int(pid[id])]
	var p: float = pct(tf, forgiven)
	var g: float = gate_pct(tf, forgiven)
	if g < RANK_B and ok:
		ok = false
		why = score_why(g, tf, forgiven, int(t.get("hits_taken", 0)), 0)
	if ok:
		p = maxf(p, RANK_B)                    # a pass is at least B: the answer times only move it up the ranks
	last_result = {"won": ok, "pct": p, "rank": rank_of(p) if ok else "C", "tally": t, "forgiven": forgiven,
		"forgiven_redo": fg[1], "why": why}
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
	if phase == "spar" and fight != null and is_instance_valid(fight):
		progress_label.text = T_SPAR % fight.alive().size()
		if cfg.has("spar_hits_max"):
			progress_label.text += T_HUD_SPAR_HITS % [spar_hits, spar_hits_max()]
	elif phase == "tells" and drill != null:
		progress_label.text = T_TELLS % [drill.n_answered + forgiveness()[0], drill.calls.size(), need_calls()]
	elif drill != null:
		progress_label.text = T_PROGRESS % [drill.n_answered + forgiveness()[0], (cfg.get("calls", []) as Array).size(),
			need_calls()]
		var pid: Dictionary = cfg.get("pass_id", {})
		if not pid.is_empty():
			var fid: Dictionary = forgiven_ids()
			for id: Variant in pid.keys():
				var got: Array = drill.by_id.get(id, [0, 0])
				progress_label.text += T_HUD_ID % [String(T_ID_SHORT.get(String(id), String(id))),
					int(got[0]) + int(fid.get(String(id), 0)), int(pid[id])]
		var redone: int = drill.n_answered - drill.n_first - forgiveness()[1]
		if redone > 0:
			progress_label.text += T_HUD_REDONE % redone
		if drill.hits_taken > 0:
			progress_label.text += T_HUD_HITS % drill.hits_taken
	var notes: PackedStringArray = []
	if free_left > 0:
		notes.append(T_FREE % maxi(0, free_left - _errs.size()))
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
	if bool(cfg.get("spar", false)):
		return [["Đối luyện", "%d giây" % int(spar_s) if spar_s > 0.0 else "chưa xong", ""],
			["Bị đánh trúng", "%d/%d lần" % [spar_hits, spar_hits_max()], ""],
			["Đòn 21", "%d/%d thế" % [int(t.get("answered", 0)) + int(last_result.get("forgiven", 0)), int(t.get("calls", 5))], ""],
			["Điểm thi", "%d %%" % int(p), next_need]]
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
		"title": "Võ đường · %s" % String(cfg.get("name", "")), "lines": _lines(), "detail": reason,
		"tip": T_TIP_EXAM if bool(cfg.get("spar", false)) else T_TIP,
		"next": func() -> void: StageManager.change_stage(StageManager.StageID.STAGE_5_CANTEEN)})


func _end_fight() -> void:
	if drill != null and is_instance_valid(drill):
		drill.stop()
	_feed_t = -1.0
	_cine_t = -1.0
	if banner_panel:
		banner_panel.visible = false
	if player:
		player.controls_enabled = false


## StageShell's retry ([R] / THỬ LẠI): the level again in place (the courtyard and the cast stay built).
func shell_retry() -> void:
	start_session()


## Tools (tools/shots): the session again at level n (StageShell.force_level for the restart only).
func restart_at(n: int) -> void:
	var was: int = StageShell.force_level
	StageShell.force_level = n
	start_session()
	StageShell.force_level = was


## Tools (tools/shots): one blast on every spar partner still up (a few, some frames apart, end level 5's spar).
func shot_blast() -> void:
	if fight == null or phase != "spar":
		return
	for e: Variant in fight.alive():
		if is_instance_valid(e) and e != examiner:
			(e as MeleeEnemy).take_hit({"kind": "blast"})
