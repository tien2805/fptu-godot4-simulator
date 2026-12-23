# File: res://scripts/combat/MeleeEnemy.gd
# One melee enemy of the Phase B fights (spec B-D2): a PS2 rigged person (CharacterBuilder, or the caller's body_fn for
# masks / cardigans) with an archetype from CombatData.ARCHETYPES (courier, clone, dolly) and an AI state machine:
#   APPROACH -> CIRCLE (strafe on a ring around the player, taunt, ask the fight for an attack token)
#   -> ENGAGE (close in) -> WINDUP (light) or TELEGRAPH (red flash 0.5 s, then an unblockable heavy) -> ATTACK -> RECOVER;
#   reactions: BLOCK / DODGE (side-step) against the player's attack, STAGGER (hit), DAZE (stagger meter full, 2.5 s,
#   finisher window), KNOCKDOWN (heavy kick on a staggered enemy, counters... lie 1.2 s + getup 0.9 s), KO (stays down,
#   stars), FLEE then FLED (Dolly at 30 % HP: runs 3 s, then gone), HELD (in the player's finisher), HOLD (ai off: stands
#   in guard; tests), IDLE (fight over: stands down); Phase C: HOWL (stats "howl_at", Sói Xám: once under that HP fraction he
#   howls for HOWL_S, armoured (hits hurt, never interrupt), then fights on with the "howl" buff: multipliers of speed,
#   damage, wind-up, recovery, cooldown, +1 chain) and FINALE (a scripted boss finale: not hostile, not defeated, no AI;
#   the subclass ends it with a knockout: KatanaBoss's broken katana).
#   Wave 7 (plan 2026-11-17-w7-input.md): light_eta() = seconds until a light hit lands; PlayerCombat lights the gold
#   counter cue (set_counter_cue: a gold body overlay, the HUD's gold ring with "[Q]") on the attacker whose light hit lands
#   first inside the counter window. Red (flash) stays "roll", gold is "block now".
#   Stats "glow" (Sói Xám): LED eyes (the body's "LedEye*" meshes, else two built on the head) light up from the start of
#   every wind-up / telegraph until the impact: the tell of each attack.
# The attack token (MeleeFight.request_token / release_token) is held from ENGAGE to the start of RECOVER, so at most
# max_attackers enemies commit at once; hit / daze / knockdown / KO release it. Hits on the player go through
# PlayerCombat.receive_attack at the impact frame (reach + 0.45 m, within 75° of the facing). Strikes from the player come
# in through take_strike(info). No gore: knockouts, stars, groans.
# Usage (MeleeFight does this): var e := MeleeEnemy.new(); e.setup("courier", opts); e.top_level = true; e.position = at;
# parent.add_child(e); e.set_yaw(yaw); e.bind(combat, fight, fight.enemies, combat.fx). The root never rotates: the body
# child carries the yaw (facing -Z). opts: "body" (CharacterBuilder opts merged over the archetype look; rigged
# is forced), "body_fn" (Callable(look: Dictionary) -> rigged Node3D), "label" (name over the head), "stats" (overrides of
# archetype numbers), "seed" (int), "hp_scale" (float), "ai" (false = stands in guard until force_attack: tests, scripted
# beats).
# Per frame: no allocation (the sibling list is the fight's array).
# Q2 feel (plan 2026-10-29-q2-feel.md T2): impact_react(tier, dir) (called by Impact.hit) gives a directional reaction (front /
# back / left / right: the pack's HitRecieve / HitRecieve_2 clips plus a CombatData react_* code pose) and the tier's
# knockback; a knockout hit with the finisher tier is a comic flying tumble (a backflip, one floor bounce, stars). For
# SLAM_ARM_S after a heavy knockback, running into a wall, a table or a car (Impact.surface_of) is a slam: SLAM_DMG, a
# second heavy impact with the surface's sound, a knock-down off it (or a knockout). Throws: take_grab / take_throw (a
# staggered, blocking or recovering enemy; bosses only when staggered): it flies ~3.5 m and lands knocked down; thrown into
# another enemy, both fall.
# Wave 10 fight2 archetypes (CombatData.ARCHETYPES): "armed" holds an ImprovisedWeapon (stats "prop") and every attack is
# a red heavy (stats "always_heavy", the ENEMY_PROP swing); dazed, knocked down or out he drops it (_drop_held: the fight
# adopts it as a pickable prop) and the "unarmed" stats apply. "brute" (stats "poise"): a hit under that damage hurts but
# does not stagger him, unless it breaks the guard (the kick), is a counter or a knock-down. "thrower" (stats "ranged"):
# with the token and the player between "min" and "max" away he lobs a slipper (_lob: a WINDUP, then ENEMY_THROW, then the
# arc; it hits within hit_r of where it lands through receive_attack "ranged": blockable, never a perfect counter, the
# roll's i-frames dodge it); kick_back() (PlayerCombat's heavy) sends it home (CombatData.SLIPPER_BACK).
class_name MeleeEnemy
extends CharacterBody3D

signal ko(enemy: MeleeEnemy)
signal fled(enemy: MeleeEnemy)
signal slammed(enemy: MeleeEnemy, surface: String)

enum St { APPROACH, CIRCLE, ENGAGE, WINDUP, TELEGRAPH, ATTACK, RECOVER, BLOCK, DODGE, STAGGER, DAZE, KNOCKDOWN, KO, FLEE, FLED,
	HOLD, IDLE, HELD, HOWL, FINALE, GRAB }
const ST_NAMES: Array[String] = ["approach", "circle", "engage", "windup", "telegraph", "attack", "recover", "block", "dodge",
	"stagger", "daze", "knockdown", "ko", "flee", "fled", "hold", "idle", "held", "howl", "finale", "grab"]
const GLOW_ON_ENERGY: float = 9.0
const GLOW_OFF_ENERGY: float = 0.8
const GRAVITY: float = 20.0
const TURN_RATE: float = 10.0
const PUSH_DECEL: float = 10.0

var archetype_id: String = "clone"
var stats: Dictionary = {}
var label: String = ""
var body: Node3D
var pose: CombatPose
var combat: PlayerCombat
var director: Object = null
var siblings: Array = []
var fx: WeaponFX
var ai: bool = true
var hp: float = 50.0
var max_hp: float = 50.0
var stagger: float = 0.0
var stagger_max: float = 50.0
var st: int = St.APPROACH
var st_t: float = 0.0
var st_len: float = 0.0
var has_token: bool = false
var attack_kind: String = "light"
var chain_left: int = 0
var hit_done: bool = false
var flash_on: bool = false
## Wave 7: the gold counter cue (PlayerCombat lights it on one attacker at a time while its light hit can be countered).
var cue_on: bool = false
## Wave 10 fight2: a coat under the flash and the cue (Finishers: the cart's flour on a knocked-out foe); null = none.
var coat: Material = null
var yaw: float = 0.0
var push_v: Vector3 = Vector3.ZERO
## Results of this enemy's attacks on the player ("hit", "blocked", "perfect", "dodged", "ignored", "miss"; last 32).
var results: Array[String] = []
var attacks: int = 0
var _t: float = 0.0
var _last_hit_t: float = -99.0
var _think_t: float = 0.5
var _cool_t: float = 0.0
var _circle_dir: float = 1.0
var _slot_angle: float = 0.0
var _taunt_left: float = 0.0
var _hit_t: float = 0.2
var _blocked: bool = false
var _forced: bool = false
var _alt: bool = false
var _getting_up: bool = false
var _side: Vector3 = Vector3.ZERO
var _flee_dir: Vector3 = Vector3.ZERO
var _rng := RandomNumberGenerator.new()
var _meshes: Array[MeshInstance3D] = []
var _settle_t: float = 0.0
var _anim: Node = null                   # the body's animator (set_speed without a node lookup per frame)
var _stuck_t: float = 0.0
## Spawn point (bind): where a stuck / fallen enemy is put back. respawns: how often that happened.
var home: Vector3 = Vector3.ZERO
var respawns: int = 0
## Code poses of the stance and the guard (subclasses: KatanaBoss holds a katana).
var guard_pose: String = "guard"
var block_pose: String = "block"
## LED-eye glow (stats "glow", Sói Xám): lit from the start of every wind-up / telegraph until the impact. glow_t: game time
## it last lit (tests read the lead to the impact).
var glow_on: bool = false
var glow_t: float = -99.0
var glow_nodes: Array[MeshInstance3D] = []
var _glow_mat: StandardMaterial3D = null
## Howl phase (stats "howl_at", Sói Xám): howled once, howls counted (tests).
var howled: bool = false
var howls: int = 0
## Staged (MeleeFight.prepare): spawned before the fight for a villain card; stands in guard, not hostile, takes no hits
## until unstage() (MeleeFight.start).
var staged: bool = false
var _marks := PackedFloat32Array()
static var _flash_mat: StandardMaterial3D = null
static var _cue_mat: StandardMaterial3D = null
## Q2 feel: the last directional reaction ("react_front_head", "react_l_body", ...), slams, throws, the KO tumble.
var last_reaction: String = ""
var reactions: int = 0
var slams: int = 0
var last_slam: String = ""
var throws_taken: int = 0
var tumbling: bool = false
var tumbles: int = 0
var bounces: int = 0
var thrown: bool = false
var _slam_t: float = 0.0
var _launch_vy: float = 0.0
var _flip: float = 0.0
var _flip_rate: float = 0.0
var _was_air: bool = false
var _prev_vy: float = 0.0
## Wave 10 fight2: the ground finisher took this knock-down (one each); pinned = held lying until its impact.
var grounded: bool = false
var _pinned: bool = false
## Wave 10 fight2 archetypes: the armed foe's weapon (null once dropped) and the drops; the brute's body scale; the
## thrower's slipper (built once, hidden between throws), its flight and the counts (tests, sims).
var held: ImprovisedWeapon = null
var drops: int = 0
var body_scale: float = 1.0
## Wave 11 (brute): the game time of the next grab at the earliest; the grabs that held the player (tests, sims).
var grabs: int = 0
var _grab_ready: float = 0.0
var lobs: int = 0
var kicked_back: int = 0
var slip: MeshInstance3D = null
var slip_on: bool = false
var slip_back: bool = false
var _slip_t: float = 0.0
var _slip_len: float = 0.6
var _slip_from: Vector3 = Vector3.ZERO
var _slip_to: Vector3 = Vector3.ZERO
var _slip_fall: bool = false
var _slip_v: Vector3 = Vector3.ZERO
var _slip_floor: float = 0.0
static var _slip_mat: StandardMaterial3D = null
static var _slip_mesh: BoxMesh = null
static var _strap_mat: StandardMaterial3D = null
static var _strap_mesh: BoxMesh = null


## Build the body and the collider (before add_child). See the header for opts.
func setup(arch: String, opts: Dictionary = {}) -> void:
	archetype_id = arch if CombatData.ARCHETYPES.has(arch) else "clone"
	stats = CombatData.archetype(archetype_id).duplicate(true)
	var over: Dictionary = opts.get("stats", {})
	for k: String in over.keys():
		stats[k] = over[k]
	label = String(opts.get("label", stats.get("label", "")))
	ai = bool(opts.get("ai", ai))
	_rng.seed = int(opts.get("seed", hash(archetype_id)))
	max_hp = float(stats["hp"]) * float(opts.get("hp_scale", 1.0))
	hp = max_hp
	stagger_max = float(stats["stagger_max"])
	_circle_dir = 1.0 if _rng.randf() < 0.5 else -1.0
	_think_t = _rng.randf_range(0.3, 0.9)
	collision_layer = 1
	collision_mask = 1
	floor_snap_length = 0.4
	var cs := CollisionShape3D.new()
	cs.name = "Capsule"
	var cap := CapsuleShape3D.new()
	cap.radius = CombatData.ENEMY_RADIUS
	cap.height = CombatData.ENEMY_HEIGHT
	cs.shape = cap
	cs.position = Vector3(0.0, CombatData.ENEMY_HEIGHT * 0.5, 0.0)
	add_child(cs)
	var look: Dictionary = (stats["look"] as Dictionary).duplicate()
	var bo: Dictionary = opts.get("body", {})
	for k2: String in bo.keys():
		look[k2] = bo[k2]
	look["rigged"] = true
	look["name"] = "Body"
	var bf: Callable = opts.get("body_fn", Callable())
	body = bf.call(look) if bf.is_valid() else CharacterBuilder.build(look)
	body.name = "Body"
	add_child(body)
	AnimLibrary.ensure(body)                 # Wave 8: the same baked reactions as the player (hit, fall, getting up)
	pose = CombatPose.attach(body)
	if pose == null:                         # a body without a skeleton: a layer that writes nothing
		pose = CombatPose.new()
		pose.name = "CombatPose"
		add_child(pose)
	for mi: Node in body.find_children("*", "MeshInstance3D", true, false):
		_meshes.append(mi as MeshInstance3D)
	Readability.rim(body, "enemy", true)   # Q3 rim (shell mode: _set_flash owns material_overlay)
	_anim = CharacterBuilder.get_animator(body)
	if bool(stats.get("glow", false)):
		_build_glow()
	if stats.has("howl_at"):
		_marks.append(float(stats["howl_at"]))
	if stats.has("sfx"):
		SwordAudio.warm(stats["sfx"])
	body_scale = float(stats.get("scale", 1.0))
	if body_scale != 1.0:
		body.scale = Vector3.ONE * body_scale
	if stats.has("prop"):
		held = ImprovisedWeapon.new()
		held.setup(String(stats["prop"]))
		add_child(held)
		held.hold(self, body)
	if stats.has("ranged"):
		_build_slipper()


## The LED eyes: the body's own "LedEye*" meshes (a body_fn look), else two small spheres in front of the head; one
## emissive material per enemy, dim until _set_glow(true).
func _build_glow() -> void:
	for n: Node in body.find_children("LedEye*", "MeshInstance3D", true, false):
		glow_nodes.append(n as MeshInstance3D)
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.albedo_color = Color(0.35, 0.02, 0.02)
	_glow_mat.emission_enabled = true
	_glow_mat.emission = Color(1.0, 0.12, 0.06)
	_glow_mat.emission_energy_multiplier = GLOW_OFF_ENERGY
	_glow_mat.set_meta("vice_done", true)    # ViceStyle must not flatten it
	if glow_nodes.is_empty():
		var head: Node3D = (body.get_meta("rig", {}) as Dictionary).get("head") as Node3D
		var sm := SphereMesh.new()
		sm.radius = 0.017
		sm.height = 0.03
		sm.radial_segments = 8
		sm.rings = 4
		for sx: float in [-1.0, 1.0]:
			var mi := MeshInstance3D.new()
			mi.name = "LedEyeL" if sx < 0.0 else "LedEyeR"
			mi.mesh = sm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if head != null:
				mi.position = Vector3(sx * 0.042, 0.12, -(CharacterBuilder.HEAD_R * 1.18 + 0.016))
				head.add_child(mi)
			else:
				mi.position = Vector3(sx * 0.042, 1.62, -0.16)
				body.add_child(mi)
			glow_nodes.append(mi)
	for mi2: MeshInstance3D in glow_nodes:
		mi2.material_override = _glow_mat


## Light (or dim) the LED eyes from a scripted beat (Day 2: eyes in the dark). The next state change sets them again (lit
## for a wind-up / telegraph / howl, dim otherwise), so a staged enemy keeps them as set until the fight starts.
func set_glow(on: bool) -> void:
	_set_glow(on)


## Spawned early for a villain card (MeleeFight.prepare): stand in guard, not hostile, no hits taken, no attacks.
func stage() -> void:
	staged = true
	_release_token()
	_enter(St.IDLE)
	pose.set_pose(guard_pose)


## The fight starts (MeleeFight.start): back to the AI (or HOLD with the AI off).
func unstage() -> void:
	if not staged:
		return
	staged = false
	_enter(St.APPROACH if ai else St.HOLD)


func _set_glow(on: bool) -> void:
	if _glow_mat == null or on == glow_on:
		return
	glow_on = on
	if on:
		glow_t = _t
	_glow_mat.emission_energy_multiplier = GLOW_ON_ENERGY if on else GLOW_OFF_ENERGY
	_glow_mat.albedo_color = Color(1.0, 0.3, 0.22) if on else Color(0.35, 0.02, 0.02)
	for mi: MeshInstance3D in glow_nodes:
		if is_instance_valid(mi):
			mi.scale = Vector3.ONE * (1.7 if on else 1.0)


## HP fractions the boss bar marks with a tick (the howl threshold; KatanaBoss: its phases). Cached: no allocation.
func boss_marks() -> PackedFloat32Array:
	return _marks


## Wire to the player's combat, the token director (MeleeFight; null = always allowed), the shared sibling list and the FX.
func bind(c: PlayerCombat, dir: Object, sibs: Array, effects: WeaponFX) -> void:
	combat = c
	director = dir
	siblings = sibs
	fx = effects
	body.rotation.y = yaw
	home = global_position
	_enter(St.APPROACH if ai else St.HOLD)


func set_yaw(y: float) -> void:
	yaw = y
	if body:
		body.rotation.y = y


func facing_dir() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func state_name() -> String:
	return ST_NAMES[st]


func is_down() -> bool:
	return st == St.KO or st == St.KNOCKDOWN or st == St.FLEE or st == St.FLED


## Still in the fight against the player (not knocked out, fleeing, fled, stood down or in a scripted finale).
func is_hostile() -> bool:
	return st != St.KO and st != St.FLED and st != St.FLEE and st != St.IDLE and st != St.FINALE


func is_ko() -> bool:
	return st == St.KO


## Out of the fight for good (knocked out or fled).
func is_defeated() -> bool:
	return st == St.KO or st == St.FLED


func is_attacking() -> bool:
	return st == St.ENGAGE or st == St.WINDUP or st == St.TELEGRAPH or st == St.ATTACK


func is_dazed() -> bool:
	return st == St.DAZE


## An attack on its way to the player, for the HUD: 0 none, 1 light (wind-up or swing before the impact), 2 heavy
## (telegraph or swing before the impact).
func incoming() -> int:
	if st == St.TELEGRAPH or (st == St.ATTACK and not hit_done and (attack_kind == "heavy" or attack_kind == "grab")):
		return 2
	if st == St.WINDUP or (st == St.ATTACK and not hit_done) or (slip_on and not slip_back):
		return 1                             # Wave 10: a slipper on its way counts until it lands
	return 0


## Wave 7 counter cue: seconds until this enemy's blockable (light) hit lands, INF when none is on its way. The wind-up
## counts from its first frame; a telegraphed heavy never does (red: roll).
func light_eta() -> float:
	if attack_kind != "light":
		return INF
	if st == St.WINDUP:
		return maxf(st_len - st_t, 0.0) + _next_hit_t()
	if st == St.ATTACK and not hit_done:
		return maxf(_hit_t - st_t, 0.0)
	return INF


## The swing's time from its start to its impact, for a wind-up that has not started it yet (KatanaBoss: its step's).
func _next_hit_t() -> float:
	return float(CombatData.ENEMY_LIGHT["hit"])


# ---------------------------------------------------------------------------
# FRAME
# ---------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	_t += delta
	st_t += delta
	if slip_on or _slip_fall:
		_tick_slipper(delta)
	if st == St.FLED:
		return
	if stagger > 0.0 and st != St.DAZE and _t - _last_hit_t > CombatData.STAGGER_DECAY_DELAY:
		stagger = maxf(0.0, stagger - CombatData.STAGGER_DECAY * delta)
	var p: Node3D = combat.player if combat else null
	var want := Vector3.ZERO
	var face_player: bool = true
	var to_p := Vector3.ZERO
	var dist: float = 99.0
	if p:
		to_p = Vector3(p.global_position.x - global_position.x, 0.0, p.global_position.z - global_position.z)
		dist = to_p.length()
		if dist > 0.01:
			to_p /= dist
	var speed: float = float(stats["speed"])
	match st:
		St.APPROACH:
			if dist <= float(stats["circle_r"]) + 0.3:
				_enter(St.CIRCLE)
			else:
				want = to_p * speed
		St.CIRCLE:
			want = _circle(delta, p, dist)
		St.ENGAGE:
			if dist <= float(stats["reach"]) + 0.15:
				_choose_attack()
			elif st_t >= CombatData.ENGAGE_TIMEOUT:
				_to_idle_state()
			else:
				want = to_p * speed * 1.1
		St.WINDUP:
			if st_t >= st_len:
				_start_attack()
		St.TELEGRAPH:
			if st_t >= CombatData.TELEGRAPH_S:
				_start_attack()
		St.ATTACK:
			face_player = false
			if not hit_done and st_t >= _hit_t:
				if attack_kind == "throw":
					_lob()
				else:
					_strike()
			if st == St.ATTACK and st_t >= st_len:
				_after_attack()
		St.RECOVER, St.BLOCK, St.STAGGER, St.HOWL:
			if st_t >= st_len:
				_to_idle_state()
		St.FINALE:
			face_player = false
		St.DODGE:
			want = _side * CombatData.DODGE_SIDE_SPEED
			if st_t >= st_len:
				_to_idle_state()
		St.DAZE:
			face_player = false
			if st_t >= CombatData.DAZE_S:
				stagger = 0.0
				_to_idle_state()
		St.KNOCKDOWN:
			face_player = false
			if _pinned and st_t >= CombatData.KNOCKDOWN_LIE_S + CombatData.HELD_MAX_S:
				_pinned = false                  # the ground finisher never landed (player hit, fight reset)
			if not _getting_up and st_t >= CombatData.KNOCKDOWN_LIE_S and not _pinned:
				_getting_up = true
				CharacterBuilder.play(body, "getup")
			if st_t >= CombatData.KNOCKDOWN_LIE_S + CombatData.GETUP_S:
				_getting_up = false
				collision_layer = 1
				if _should_flee():
					_start_flee()
				elif _should_howl():
					_start_howl()
				else:
					_to_idle_state()
		St.KO:
			face_player = false
			_settle_t += delta
			if tumbling and _settle_t > 2.5:
				_end_tumble()                # never left the floor (a low ceiling): stop the flip
			if not tumbling and _settle_t > 1.2 and push_v.length_squared() < 0.01 and is_on_floor():
				return                       # lying still: no more physics
		St.FLEE:
			face_player = false
			want = _flee_dir * speed * 1.1
			if want.length_squared() > 0.01:
				_turn_to(atan2(-want.x, -want.z), delta)
			if st_t >= CombatData.FLEE_S:
				_enter(St.FLED)
				visible = false
				collision_layer = 0
				fled.emit(self)
				return
		St.GRAB:
			if combat == null or combat.held_by != self:
				_to_idle_state()             # the hold is over (another's heavy hit, a retry)
			elif st_t >= CombatData.GRAB_HOLD_S:
				_shove()
			else:
				want = to_p * clampf((dist - CombatData.GRAB_GAP_M) * 6.0, -1.5, 1.5)
		St.HELD:
			if st_t >= CombatData.HELD_MAX_S:
				release_hold()               # the finisher never landed (player hit, fight reset)
		St.HOLD, St.IDLE:
			if _taunt_left > 0.0:
				_taunt_left -= delta
				if _taunt_left <= 0.0:
					pose.set_pose(guard_pose)
	if held != null:
		held.swing_u = _swing_u()
	if st == St.APPROACH or st == St.CIRCLE or st == St.ENGAGE or st == St.HOLD or st == St.IDLE:
		want += _separation(p, dist)
	velocity.x = want.x + push_v.x
	velocity.z = want.z + push_v.z
	if _launch_vy > 0.0:
		velocity.y = _launch_vy              # a tumble, a throw or a bounce leaves the floor
		_launch_vy = 0.0
	elif is_on_floor():
		velocity.y = minf(velocity.y, 0.0)
	else:
		velocity.y -= GRAVITY * delta
	_prev_vy = velocity.y
	move_and_slide()
	var air: bool = not is_on_floor()
	if _slam_t > 0.0:
		_slam_t -= delta
		_check_slam()
	if not ((tumbling or thrown) and air):   # a flying body keeps its speed until it lands
		push_v = push_v.move_toward(Vector3.ZERO, PUSH_DECEL * delta)
	if tumbling:
		_tick_tumble(delta, air)
	if thrown and not air and push_v.length_squared() < 0.04:
		thrown = false
	_stuck_check(delta, want, dist)
	if face_player and p and dist > 0.05:
		_turn_to(atan2(-to_p.x, -to_p.z), delta)
	var moving: bool = st == St.APPROACH or st == St.CIRCLE or st == St.ENGAGE or st == St.FLEE or st == St.DODGE
	if _anim:
		_anim.set("speed", Vector2(velocity.x, velocity.z).length() if moving else 0.0)


## Wedged (wants >= 1 m/s, moves < a quarter of it), off the leash or fallen below its spawn point: after STUCK_S (1 s when
## fallen) it is put back at its spawn point; after RESPAWN_MAX of those it counts as knocked out (the wave never hangs).
func _stuck_check(delta: float, want: Vector3, dist: float) -> void:
	if st == St.KO or st == St.FLED or st == St.FLEE or st == St.IDLE or st == St.FINALE:
		_stuck_t = 0.0
		return
	var fallen: bool = global_position.y < home.y - CombatData.FALL_BELOW_M
	var ws: float = Vector2(want.x, want.z).length()
	var wedged: bool = ws >= 1.0 and Vector2(get_real_velocity().x, get_real_velocity().z).length() < ws * 0.25
	if fallen:
		_stuck_t += delta * CombatData.STUCK_S
	elif wedged or dist > CombatData.LEASH_M:
		_stuck_t += delta
	else:
		_stuck_t = maxf(0.0, _stuck_t - delta)
	if _stuck_t < CombatData.STUCK_S:
		return
	_stuck_t = 0.0
	respawns += 1
	if respawns > CombatData.RESPAWN_MAX:
		hp = 0.0
		_knock_out(-facing_dir())
		return
	global_position = home + Vector3(0.0, 0.05, 0.0)
	velocity = Vector3.ZERO
	push_v = Vector3.ZERO
	collision_layer = 1
	_release_token()
	_enter(St.APPROACH if ai else St.HOLD)


func _turn_to(target: float, delta: float) -> void:
	yaw += clampf(wrapf(target - yaw, -PI, PI), -TURN_RATE * delta, TURN_RATE * delta)
	body.rotation.y = yaw


## Strafe on the ring (radius circle_r) around the player; ask for the attack token every think interval.
func _circle(delta: float, p: Node3D, dist: float) -> Vector3:
	if p == null:
		return Vector3.ZERO
	var r: float = float(stats["circle_r"])
	if dist > r + 2.5:
		_enter(St.APPROACH)
		return Vector3.ZERO
	_slot_angle += _circle_dir * float(stats["circle_speed"]) / r * delta
	var tgt: Vector3 = p.global_position + Vector3(sin(_slot_angle), 0.0, cos(_slot_angle)) * r
	var v := Vector3(tgt.x - global_position.x, 0.0, tgt.z - global_position.z)
	var want := Vector3.ZERO
	var l: float = v.length()
	if l > 0.15:
		want = v / l * minf(float(stats["speed"]), maxf(float(stats["circle_speed"]), l * 2.0))
	_think_t -= delta
	_cool_t -= delta
	if _taunt_left > 0.0:
		_taunt_left -= delta
		if _taunt_left <= 0.0:
			pose.set_pose(guard_pose)
	if _think_t <= 0.0:
		var th: Vector2 = stats["think"]
		_think_t = _rng.randf_range(th.x, th.y) * _tempo_k()   # Wave 7: Thường thinks faster
		if _rng.randf() < 0.2:
			_circle_dir = -_circle_dir
		if ai and _cool_t <= 0.0 and combat.can_be_attacked() and _request_token():
			if _can_lob(dist, p):
				_begin_lob()                 # Wave 10 (thrower): from where he stands
			else:
				_enter(St.ENGAGE)
		elif _taunt_left <= 0.0 and _rng.randf() < float(stats["taunt_chance"]):
			_taunt_left = 1.6
			pose.set_pose("taunt", 0.8)
	return want


func _separation(p: Node3D, dist: float) -> Vector3:
	var s := Vector3.ZERO
	var gp: Vector3 = global_position
	for o: Variant in siblings:
		if o == self or not is_instance_valid(o):
			continue
		var e: MeleeEnemy = o
		if e.st == St.FLED or e.st == St.KO:
			continue
		var dx: float = gp.x - e.global_position.x
		var dz: float = gp.z - e.global_position.z
		var l: float = sqrt(dx * dx + dz * dz)
		if l < CombatData.SEPARATION_M and l > 0.01:
			var k: float = (CombatData.SEPARATION_M - l) * 2.5 / l
			s.x += dx * k
			s.z += dz * k
	if p and st != St.ENGAGE and dist < 1.0 and dist > 0.01:     # keep off the player unless closing in to attack
		s.x += (gp.x - p.global_position.x) / dist * (1.0 - dist) * 3.0
		s.z += (gp.z - p.global_position.z) / dist * (1.0 - dist) * 3.0
	return s


func _request_token() -> bool:
	if has_token:
		return true
	if director == null or bool(director.call("request_token", self)):
		has_token = true
	return has_token


func _release_token() -> void:
	if has_token and director != null:
		director.call("release_token", self)
	has_token = false


func _enter(s: int, length: float = 0.0) -> void:
	if st == St.GRAB and s != St.GRAB and combat != null:
		combat.let_go(self)                  # Wave 11: whatever ends his grab frees the player
	st = s
	st_t = 0.0
	st_len = length
	if s != St.TELEGRAPH and s != St.ATTACK:
		_set_flash(false)
	if _glow_mat != null:
		if s == St.WINDUP or s == St.TELEGRAPH:
			_set_glow(true)
		elif s != St.ATTACK:
			_set_glow(false)
	match s:
		St.APPROACH, St.ENGAGE, St.HOLD:
			pose.set_pose(guard_pose)
		St.WINDUP:
			pose.set_pose("jab_windup_l" if _alt else "jab_windup_r")   # the side of the coming punch
		St.CIRCLE:
			if _taunt_left <= 0.0:
				pose.set_pose(guard_pose)
			if combat and combat.player:
				var d: Vector3 = global_position - combat.player.global_position
				_slot_angle = atan2(d.x, d.z)
		St.BLOCK:
			pose.set_pose(block_pose)
		St.TELEGRAPH:
			pose.set_pose("windup")
			_set_flash(true)
		St.DAZE:
			pose.set_pose("stunned", 1.2)
		St.DODGE:
			pose.set_pose("dodge_lean", 0.0, length)
		St.IDLE:
			pose.set_pose("taunt", 0.8)
		St.HOWL:
			pose.set_pose("howl", 0.6)
		St.GRAB:
			pose.set_pose("grab_down", 1.0)
		St.ATTACK, St.STAGGER, St.KNOCKDOWN, St.FLEE, St.HELD, St.FINALE:
			pose.clear()
		St.KO, St.FLED:
			pose.reset()


## Back to the neutral state after a timed one: HOLD with the AI off, else CIRCLE (APPROACH when far); token released.
func _to_idle_state() -> void:
	_release_token()
	if st == St.RECOVER:
		var cd: Vector2 = stats["cooldown"]
		_cool_t = _rng.randf_range(cd.x, cd.y) * _tempo_k()    # Wave 7: ... and comes back sooner
	_forced = false
	if not ai:
		_enter(St.HOLD)
		return
	_enter(St.CIRCLE)


func _choose_attack() -> void:
	if _wants_grab():
		attack_kind = "grab"                 # Wave 11 (brute)
		chain_left = 0
		_begin_attack()
		return
	# Wave 7: on Thường the rank and file throw more red heavies (CombatData.HEAVY_MIX). Not a boss (his telegraphed
	# heavies are his openings, his chains are his pressure), and not where a fight says so (stats "heavy_mix": false).
	var hc: float = float(stats["heavy_chance"])
	if not bool(stats.get("boss", false)) and bool(stats.get("heavy_mix", true)):
		hc = CombatData.heavy_chance(hc)
	attack_kind = "heavy" if _rng.randf() < hc or bool(stats.get("always_heavy", false)) else "light"   # Wave 10: armed
	chain_left = int(stats["chain"]) - 1 if attack_kind == "light" else 0
	_begin_attack()


## Wave 11 (brute, stats "grab" = the chance): he goes for a grab now. Not in a Drill, not while somebody holds the player.
func _wants_grab() -> bool:
	var k: float = float(stats.get("grab", 0.0))
	if k <= 0.0 or _t < _grab_ready or combat == null or not combat.can_be_held() or Drill.any_running():
		return false
	return _rng.randf() < k


func _begin_attack() -> void:
	_blocked = false
	if attack_kind == "heavy" or attack_kind == "grab":
		_enter(St.TELEGRAPH)
	else:
		_enter(St.WINDUP, float(stats["windup"]))


## Wave 7: the factor on this enemy's think and cooldown times: the fight's own value (stats "tempo"), else the
## difficulty's (CombatData.pressure_k(): Thường presses harder). Bosses included (the sims were tuned with it); only the
## heavy mix of _choose_attack skips them.
func _tempo_k() -> float:
	return float(stats["tempo"]) if stats.has("tempo") else CombatData.pressure_k()


## Tests / scripted beats: attack now ("light", "heavy" or "combo": the archetype's whole light chain), without a token.
func force_attack(kind: String) -> void:
	if not is_hostile() or st == St.DAZE or st == St.KNOCKDOWN or st == St.HELD:
		return
	_forced = true
	if kind == "throw":                      # Wave 10 (thrower): a slipper now
		if slip != null and not slip_on:
			_begin_lob()
		return
	attack_kind = "light" if kind == "combo" else kind
	chain_left = int(stats["chain"]) - 1 if kind == "combo" else 0
	_begin_attack()


## Tests / scripted beats: raise the guard for secs.
func force_block(secs: float) -> void:
	if not is_hostile() or st == St.DAZE or st == St.KNOCKDOWN or st == St.HELD:
		return
	_release_token()
	_enter(St.BLOCK, secs)


## Wave 9 (dojo, Drill): dazed now, the stagger meter full ([E] finishes him). Not while down or held.
func force_daze() -> void:
	if not is_hostile() or st == St.KNOCKDOWN or st == St.HELD:
		return
	stagger = stagger_max
	_daze()


## Wave 9 (dojo, Drill): reeling for secs (a throw can grab him). Not while dazed, down or held.
func force_stagger(secs: float) -> void:
	if not is_hostile() or st == St.DAZE or st == St.KNOCKDOWN or st == St.HELD:
		return
	_stagger_for(secs)


## Wave 9 (dojo, Drill): back on his spot between two calls (hits push him away), facing the player, standing in guard.
## Not while down, held, knocked out or fled (the caller waits for the get-up).
func place(at: Vector3) -> void:
	if st == St.KNOCKDOWN or st == St.HELD or st == St.KO or st == St.FLED or st == St.FLEE or tumbling or thrown:
		return
	global_position = at
	velocity = Vector3.ZERO
	push_v = Vector3.ZERO
	home = at
	_stuck_t = 0.0
	var p: Node3D = combat.player if combat else null
	if p:
		var d := Vector3(p.global_position.x - at.x, 0.0, p.global_position.z - at.z)
		if d.length() > 0.05:
			set_yaw(atan2(-d.x, -d.z))


## Down, held, flying or knocked out: place() would not move him now.
func is_busy() -> bool:
	return st == St.KNOCKDOWN or st == St.HELD or st == St.KO or tumbling or thrown


func _start_attack() -> void:
	var p: Node3D = combat.player if combat else null
	_enter(St.ATTACK)
	hit_done = false
	var a: Dictionary = CombatData.ENEMY_HEAVY if attack_kind == "heavy" else (CombatData.ENEMY_LIGHT_ALT if _alt else CombatData.ENEMY_LIGHT)
	if attack_kind == "throw":
		a = CombatData.ENEMY_THROW           # Wave 10: the thrower's lob
	elif attack_kind == "grab":
		a = CombatData.ENEMY_GRAB            # Wave 11: the brute's grab
		_grab_ready = _t + CombatData.GRAB_CD_S
	elif attack_kind == "heavy" and held != null:
		a = CombatData.ENEMY_PROP            # ... the armed foe's swing
	_alt = not _alt
	_hit_t = float(a["hit"])
	st_len = maxf(float(a["dur"]) / float(stats.get("attack_speed", 1.0)), _hit_t + 0.05)   # quicker follow-through (Sói Xám)
	if attack_kind == "heavy" or attack_kind == "grab":
		_set_flash(true)                     # still red until the impact
	CombatData.play_clip(body, String(a["clip"]), float(a["dur"]), float(a["from"]), float(a["hit_at"]), float(a["hit"]))
	if p:
		var d := Vector3(p.global_position.x - global_position.x, 0.0, p.global_position.z - global_position.z)
		if d.length() > 0.05:
			set_yaw(atan2(-d.x, -d.z))
		var gap: float = d.length() - float(stats["reach"]) + 0.2
		if gap > 0.05 and attack_kind != "throw":
			push_v = facing_dir() * minf(sqrt(2.0 * PUSH_DECEL * minf(gap, 0.8)), 4.0)


## Impact frame: the player within reach + 0.45 m and 75° of the facing gets the hit through PlayerCombat.receive_attack.
func _strike() -> void:
	hit_done = true
	_set_flash(false)
	_set_glow(false)
	attacks += 1
	var r: String = "miss"
	var p: Node3D = combat.player if combat else null
	if p:
		var d := Vector3(p.global_position.x - global_position.x, 0.0, p.global_position.z - global_position.z)
		var l: float = d.length()
		var in_reach: bool = l <= float(stats["reach"]) + 0.45 and (l < 0.05 or facing_dir().dot(d / l) >= cos(deg_to_rad(75.0))) and _clear_to(p)
		if in_reach and attack_kind == "grab":
			r = combat.receive_grab(self)
			if r == "held":
				grabs += 1
				_release_token()                 # the others punch while he holds
				_enter(St.GRAB)
		elif in_reach:
			var heavy: bool = attack_kind == "heavy"
			var dmg: float = float(stats["heavy_dmg"] if heavy else stats["light_dmg"])
			if heavy and bool(stats.get("heavy_in_hits", false)):
				dmg *= combat.effective_hp() / CombatData.PLAYER_HP   # wave8: counted in hits (MissionFight.HEAVY_IN_HITS)
			r = combat.receive_attack(self, {"damage": dmg, "heavy": heavy, "kind": attack_kind})
	results.append(r)
	if results.size() > 32:
		results.pop_front()
	if r == "blocked":
		_blocked = true
	elif r == "miss" or r == "dodged":
		combat._cue("swish", global_position + Vector3(0.0, 1.2, 0.0), -6.0)


## Wave 11: the player tore loose (PlayerCombat's mash): the brute reels, open to the kick, a throw or the finisher.
func grab_broken(from: Vector3) -> void:
	_stagger_for(CombatData.GRAB_STUN_S)
	push_v = WeaponMath.flat_dir(global_position - from) * sqrt(2.0 * PUSH_DECEL * 0.4)


## Wave 11: nobody tore loose in GRAB_HOLD_S: he shoves the player off (his light hit, no block against it).
func _shove() -> void:
	var c: PlayerCombat = combat
	_enter(St.RECOVER, float(stats["recover"]))   # lets go of him
	results.append(c.receive_attack(self, {"damage": float(stats["light_dmg"]), "heavy": false, "unblockable": true, "kind": "shove"}))
	if results.size() > 32:
		results.pop_front()


## Nothing solid between this enemy's chest and the player's (walls, props); people and bodies do not count.
func _clear_to(p: Node3D) -> bool:
	if not is_inside_tree():
		return true
	var rq := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 1.3, 0.0), p.global_position + Vector3(0.0, 1.3, 0.0))
	rq.exclude = [get_rid(), (p as CollisionObject3D).get_rid()] if p is CollisionObject3D else [get_rid()]
	rq.collide_with_areas = false
	var h: Dictionary = get_world_3d().direct_space_state.intersect_ray(rq)
	return h.is_empty() or h["collider"] is CharacterBody3D


func _after_attack() -> void:
	var last: String = results.back() if not results.is_empty() else "miss"
	if attack_kind == "light" and chain_left > 0 and (last == "hit" or last == "blocked"):
		chain_left -= 1
		_enter(St.WINDUP, CombatData.CHAIN_WINDUP)
		return
	_release_token()
	_enter(St.RECOVER, float(stats["recover"]) + (CombatData.BLOCKED_RECOVER_ADD if _blocked else 0.0))


## The player started an attack on this enemy (impact in eta s): with the AI on, a free enemy may block or side-step.
func on_player_attack(_kind: String, eta: float) -> void:
	if not ai or not (st == St.APPROACH or st == St.CIRCLE or st == St.ENGAGE):
		return
	var r: float = _rng.randf()
	var dc: float = float(stats["dodge_chance"])
	if r < dc:
		_release_token()
		var p: Node3D = combat.player
		var away: Vector3 = WeaponMath.flat_dir(global_position - p.global_position)
		_side = Vector3(-away.z, 0.0, away.x) * (1.0 if _rng.randf() < 0.5 else -1.0) * 0.8 + away * 0.6
		_side = _side.normalized()
		_enter(St.DODGE, maxf(CombatData.DODGE_SIDE_S, eta + 0.1))
	elif r < dc + float(stats["block_chance"]):
		force_block(eta + 0.35)


# ---------------------------------------------------------------------------
# HIT
# ---------------------------------------------------------------------------
## A strike from the player. info: "kind" (jab | cross | elbow | heavy | counter | weapon), "dmg", "stagger", "push" (m),
## "breaks_block", "stun" (stagger seconds), "knockdown", "from". Returns "ignored" | "dodged" | "blocked" | "guard_break" |
## "hit" | "daze" | "knockdown" | "ko" | "flee".
func take_strike(info: Dictionary) -> String:
	if staged or st == St.KO or st == St.FLED or st == St.FLEE or st == St.KNOCKDOWN or st == St.FINALE:
		return "ignored"
	if st == St.DODGE:
		return "dodged"
	var from: Vector3 = info.get("from", global_position - facing_dir())
	var away: Vector3 = WeaponMath.flat_dir(global_position - from)
	_last_hit_t = _t
	var dmg: float = float(info.get("dmg", 8.0))
	var push: float = float(info.get("push", 0.3))
	var kind: String = String(info.get("kind", "jab"))
	if st == St.BLOCK:
		if not bool(info.get("breaks_block", false)):
			stagger = minf(stagger_max - 1.0, stagger + CombatData.BLOCK_CHIP_STAGGER)
			push_v = away * sqrt(2.0 * PUSH_DECEL * 0.2)
			return "blocked"
		hp -= dmg * 0.5
		stagger = minf(stagger_max, stagger + float(info.get("stagger", 20.0)))
		push_v = away * sqrt(2.0 * PUSH_DECEL * push)
		var r0: String = _after_damage(away)
		if r0 != "":
			return r0
		_stagger_for(CombatData.GUARD_BREAK_S)
		return "guard_break"
	if st == St.DAZE:
		dmg *= 1.25
	hp -= dmg
	push_v = away * sqrt(2.0 * PUSH_DECEL * push)
	var r: String = _after_damage(away)
	if r != "":
		return r
	if st == St.DAZE or st == St.HELD or st == St.HOWL:
		return "hit"                         # dazed / held / howling (armoured): hurt, not interrupted
	stagger += float(info.get("stagger", 15.0))
	if stagger >= stagger_max:
		stagger = stagger_max
		_daze()
		return "daze"
	if bool(info.get("knockdown", false)) or (kind == "heavy" and st == St.STAGGER):
		_knockdown(away)
		return "knockdown"
	if st == St.TELEGRAPH or _armored():
		return "hit"                         # armoured wind-up: the heavy still comes (dodge it)
	if dmg < float(stats.get("poise", 0.0)) and not bool(info.get("breaks_block", false)) and kind != "counter":
		return "hit"                         # Wave 10 (brute): a light hit hurts, it does not stop him
	_stagger_for(float(info.get("stun", CombatData.STAGGER_S)))
	return "hit"


## Hits that do not interrupt (besides a telegraph): none here; KatanaBoss armours its wind-ups and swings.
func _armored() -> bool:
	return false


## HP checks after damage: flee threshold (Dolly), knockout or the howl threshold (Sói Xám). "" = still fighting.
func _after_damage(away: Vector3) -> String:
	if _should_flee():
		hp = maxf(hp, 1.0)
		_start_flee()
		return "flee"
	if hp <= 0.0:
		hp = 0.0
		_knock_out(away)
		return "ko"
	if _should_howl() and st != St.HELD:
		_start_howl()
		return "howl"
	return ""


func _should_howl() -> bool:
	return not howled and stats.has("howl_at") and hp <= max_hp * float(stats["howl_at"])


## The howl (Sói Xám): stops, howls for HOWL_S (armoured, eyes lit, the howl cue and the archetype's line), and the "howl"
## buff applies at once: float / Vector2 stats are multiplied, int stats (chain) get the value added.
func _start_howl() -> void:
	howled = true
	howls += 1
	_release_token()
	stagger = 0.0
	push_v = Vector3.ZERO
	_enter(St.HOWL, CombatData.HOWL_S)
	CharacterBuilder.stop_clip(body)
	_set_glow(true)
	var buff: Dictionary = stats.get("howl", {})
	for k: String in buff.keys():
		if not stats.has(k):
			continue
		var v: Variant = stats[k]
		if v is int:
			stats[k] = int(v) + int(buff[k])
		elif v is Vector2:
			stats[k] = (v as Vector2) * float(buff[k])
		else:
			stats[k] = float(v) * float(buff[k])
	if combat:
		combat._cue("howl", global_position + Vector3(0.0, 1.6, 0.0), 2.0)
		if combat.hud and stats.has("howl_line"):
			combat.hud.popup(String(stats["howl_line"]), CombatHUD.WARN)


func _should_flee() -> bool:
	var fa: float = float(stats["flee_at"])
	return fa > 0.0 and hp <= max_hp * fa


func _stagger_for(secs: float) -> void:
	_release_token()
	_enter(St.STAGGER, secs)
	CharacterBuilder.play(body, "flinch" if _rng.randf() < 0.5 else "hit_b", minf(secs + 0.1, 0.6))


func _daze() -> void:
	_drop_held()
	_release_token()
	_enter(St.DAZE)
	CharacterBuilder.stop_clip(body)
	if fx:
		fx.stars(self, CombatData.DAZE_S)
	if combat:
		combat._cue("groan", global_position + Vector3(0.0, 1.5, 0.0), -4.0)


func _knockdown(away: Vector3) -> void:
	_drop_held()
	_release_token()
	_enter(St.KNOCKDOWN)
	_getting_up = false
	grounded = false
	_pinned = false
	collision_layer = 0
	push_v = away * 3.0
	set_yaw(atan2(away.x, away.z))        # faces the hit: falls on the back away from it
	CharacterBuilder.play(body, "knockdown")
	if combat:
		combat._cue("body_fall", global_position + Vector3(0.0, 0.3, 0.0))


## The one place a knockout is finalised: the Q3 rim leaves the body here (a retry spawns fresh, rimmed enemies).
func _knock_out(away: Vector3) -> void:
	_drop_held()
	Readability.unrim(body)
	_release_token()
	_enter(St.KO)
	_settle_t = 0.0
	collision_layer = 0
	push_v = away * 3.5
	set_yaw(atan2(away.x, away.z))
	CharacterBuilder.play(body, "knockdown")
	CharacterBuilder.set_expression(body, "pain")
	if fx:
		fx.stars(self, CombatData.KO_STARS_S)
	if combat:
		combat._cue("groan", global_position + Vector3(0.0, 1.0, 0.0), -2.0)
		combat._cue("body_fall", global_position + Vector3(0.0, 0.3, 0.0), -2.0)
	ko.emit(self)


func _start_flee() -> void:
	_release_token()
	_enter(St.FLEE)
	collision_layer = 0
	var p: Node3D = combat.player if combat else null
	_flee_dir = WeaponMath.flat_dir(global_position - p.global_position) if p else -facing_dir()
	CharacterBuilder.stop_clip(body)


## PlayerCombat starts a finisher on this (dazed) enemy: it is held until take_finisher. false = not possible.
func take_finisher_start(_c: Object) -> bool:
	if st != St.DAZE:
		return false
	_release_token()
	_enter(St.HELD)
	return true


## Wave 11: an environmental finisher starts: on a dazed foe, or on one the player holds for a throw (take_grab).
func take_env_start(c: Object) -> bool:
	if st == St.HELD:
		st_t = 0.0                           # HELD_MAX_S counts from here
		return true
	return take_finisher_start(c)


## Wave 10 fight2: the flow takedown can take him now: hostile and up (not dazed, down, held, howling or flying), not a
## boss, and a finisher knocks him out (finisher_ko: Dolly's flight stays hers).
func can_take_flow() -> bool:
	if staged or not is_hostile() or bool(stats.get("boss", false)) or not bool(stats["finisher_ko"]):
		return false
	return st != St.DAZE and st != St.KNOCKDOWN and st != St.HELD and st != St.HOWL and st != St.GRAB and not tumbling and not thrown


## PlayerCombat starts the flow takedown: held at once (take_finisher knocks him out). false = not possible.
func take_flow_start(_c: Object) -> bool:
	if not can_take_flow():
		return false
	_release_token()
	_enter(St.HELD)
	CharacterBuilder.stop_clip(body)
	return true


## Wave 10 fight2: the ground finisher can take him: lying after a knock-down (landed, not getting up yet, not taken by
## one already this knock-down). A boss only on Dễ: on Thường the sloppy bot's every-perk d2 duel fell to 0.50 fails with
## it (0.81 before Wave 10), the elbow keeping Sói Xám down and taking 30 HP a knock-down.
func can_be_grounded() -> bool:
	if bool(stats.get("boss", false)) and not Difficulty.easy:
		return false
	return not staged and st == St.KNOCKDOWN and not _getting_up and not grounded and not thrown and not tumbling \
		and st_t < CombatData.KNOCKDOWN_LIE_S - 0.05


## PlayerCombat starts the ground finisher: he stays down until take_ground (HELD_MAX_S past his lie lets him up).
func take_ground_start(_c: Object) -> bool:
	if not can_be_grounded():
		return false
	grounded = true
	_pinned = true
	return true


## The ground finisher's impact: a knockout under GROUND_KO_FRAC of his HP (not a boss, nor a foe a finisher does not knock
## out), else GROUND_DMG through the strike's checks (a knockout at 0 HP, Dolly's flight, a howl). He stays lying.
## Returns "ko" | "hit" | "flee" | "howl" | "ignored".
func take_ground(from: Vector3) -> String:
	_pinned = false
	if st != St.KNOCKDOWN:
		return "ignored"
	var away: Vector3 = WeaponMath.flat_dir(global_position - from)
	stagger = 0.0
	_last_hit_t = _t
	var r: String = ""
	if not bool(stats.get("boss", false)) and bool(stats["finisher_ko"]) and hp <= max_hp * CombatData.GROUND_KO_FRAC:
		hp = 0.0
		_knock_out(away)
		r = "ko"
	else:
		r = _env_damage(CombatData.GROUND_DMG, away)
	if st == St.KO:
		push_v = Vector3.ZERO
		_hold_lying()                        # already on the floor: no second fall
		return "ko"
	return "hit" if r == "" else r


## The fall clip on its last frame (a knockout of a foe already lying keeps him lying).
func _hold_lying() -> void:
	var ap: AnimationPlayer = AnimLibrary.player_of(body)
	if ap != null and ap.current_animation != "":
		ap.seek(ap.current_animation_length, true)


## A finisher that will not land lets the held enemy go (it fights on, the stagger meter emptied).
func release_hold() -> void:
	_pinned = false                          # Wave 10: a ground finisher that will not land lets him get up
	if st != St.HELD:
		return
	stagger = 0.0
	_to_idle_state()


## The finisher's impact ("throw" | "sweep"): knocked out (archetypes with finisher_ko) or FINISHER_DMG + knockdown (Dolly;
## she flees after getting up when under her flee threshold). Returns "ko" | "knockdown" | "ignored".
func take_finisher(_kind: String, from: Vector3) -> String:
	if st != St.HELD and st != St.DAZE:
		return "ignored"
	var away: Vector3 = WeaponMath.flat_dir(global_position - from)
	stagger = 0.0
	if bool(stats["finisher_ko"]):
		hp = 0.0
		_knock_out(away)
		push_v = away * 5.0
		return "ko"
	hp = maxf(1.0, hp - CombatData.FINISHER_DMG)
	_knockdown(away)
	return "knockdown"


## Phase W duck type (a weapon in a fight that does not force unarmed): bullets / melee / bonk / blasts hurt like a heavy
## strike that breaks the guard; scares, stink and sonic do nothing. Returns "knocked_out" | "stumble" | "none".
func take_hit(info: Dictionary) -> String:
	if not is_hostile():
		return "none"
	var kind: String = String(info.get("kind", "melee"))
	if kind == "scare" or kind == "stink" or kind == "sonic":
		return "none"
	var big: bool = kind == "blast" or kind == "pellet"
	var r: String = take_strike({"kind": "weapon", "dmg": 40.0 if big else 25.0, "stagger": 30.0, "push": 1.5 if big else 0.6,
		"breaks_block": true, "knockdown": big, "from": info.get("from", global_position)})
	return "knocked_out" if r == "ko" else ("none" if r == "ignored" else "stumble")


# ---------------------------------------------------------------------------
# Q2 FEEL: reactions, knockback, the KO tumble, slams, throws
# ---------------------------------------------------------------------------
## Impact.hit calls this after take_strike resolved the hit. tier "light" | "heavy" | "finisher", dir = attacker -> this.
## Returns the reaction: "react_front_head" / "react_l_body" / ... (stagger), "knockdown", "daze", "tumble", "ko" or "".
func impact_react(tier: String, dir: Vector3, _opts: Dictionary = {}) -> String:
	var parried: bool = String(_opts.get("result", "")) == "parried"   # _parried keeps its own 0.6 m push
	var away: Vector3 = WeaponMath.flat_dir(dir)
	if away.length_squared() < 0.01:
		away = -facing_dir()
	match st:
		St.KO:
			if tier == "finisher" and not tumbling:
				_start_tumble(away)
				return "tumble"
			return "ko"
		St.KNOCKDOWN:
			if tier != "light" and not thrown:
				push_v = away * _knock_speed(Impact.knock(tier))
				_slam_t = CombatData.SLAM_ARM_S
			return "knockdown"
		St.STAGGER:
			var r: String = _directional(away, tier)
			if tier != "light" and not parried:
				push_v = away * _knock_speed(Impact.knock(tier))
				_slam_t = CombatData.SLAM_ARM_S
			return r
		St.DAZE:
			if tier != "light":
				push_v = away * _knock_speed(0.5)   # stays inside the finisher's reach
			return "daze"
		St.HELD, St.BLOCK, St.FINALE:
			return ""
	if tier == "heavy" and is_hostile():         # armoured (a wind-up, a swing, a howl): a heavy hit still shoves him back
		var sp: float = _knock_speed(CombatData.ARMOR_PUSH)
		if push_v.length() < sp:
			push_v = away * sp
		return "pushed"
	return ""


static func _knock_speed(d: float) -> float:
	return sqrt(2.0 * PUSH_DECEL * maxf(d, 0.0))


## The reaction pose and clip by where the hit came from (front, back, left, right) in this enemy's frame.
func _directional(away: Vector3, tier: String) -> String:
	var from: Vector3 = -away
	var f: float = from.dot(facing_dir())
	var r: float = from.dot(Vector3(cos(yaw), 0.0, -sin(yaw)))
	var pname: String = "react_front" if f > 0.55 else ("react_back" if f < -0.45 else ("react_r" if r > 0.0 else "react_l"))
	var head: bool = pname == "react_front" and tier == "light" and _rng.randf() < 0.6
	CharacterBuilder.play(body, "flinch" if head else "hit_b", minf(maxf(st_len, 0.3) + 0.1, 0.6))
	pose.set_pose(pname, 0.0, CombatData.REACT_S * (1.0 if tier == "light" else 1.35))
	last_reaction = pname + ("_head" if head else "_body")
	reactions += 1
	return last_reaction


## The knockout's comic flying tumble along `away`: up and back, one backflip in the air, a floor bounce, then lying still.
func _start_tumble(away: Vector3) -> void:
	if st != St.KO:
		return                               # only a knockout tumbles (never a finale, a knock-down or a flight)
	tumbling = true
	tumbles += 1
	bounces = 0
	_was_air = false
	push_v = away * CombatData.TUMBLE_BACK
	_launch_vy = CombatData.TUMBLE_UP
	_flip = 0.0
	_flip_rate = TAU / (2.0 * CombatData.TUMBLE_UP / GRAVITY)   # one full flip over the flight
	_slam_t = CombatData.SLAM_ARM_S + 0.3
	if combat:
		combat._cue("whoosh_down", global_position + Vector3(0.0, 1.2, 0.0), -4.0)


func _tick_tumble(delta: float, air: bool) -> void:
	if air:
		_was_air = true
		if bounces == 0:
			_flip += _flip_rate * delta
	elif _was_air:
		_was_air = false
		_flip = roundf(_flip / TAU) * TAU
		var at: Vector3 = global_position
		if bounces == 0 and absf(_prev_vy) > 2.0:
			bounces += 1
			_launch_vy = absf(_prev_vy) * CombatData.TUMBLE_BOUNCE
			Impact.particles(self, "dust_ring", at, Vector3.UP, 0.9, fx)
			if combat:
				combat._cue("body_fall", at + Vector3(0.0, 0.3, 0.0))
		else:
			if combat:
				combat._cue("body_fall", at + Vector3(0.0, 0.3, 0.0), -4.0)
			_end_tumble()
			return
	_pose_tumble()


func _end_tumble() -> void:
	tumbling = false
	_flip = 0.0
	if body:
		body.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * body_scale), Vector3.ZERO)


## The body turned by the flip about its hips (CombatData.TUMBLE_PIVOT), the yaw kept.
func _pose_tumble() -> void:
	if body == null:
		return
	var b := (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, _flip)).scaled(Vector3.ONE * body_scale)
	body.transform = Transform3D(b, CombatData.TUMBLE_PIVOT - b * CombatData.TUMBLE_PIVOT)


## While a knockback is armed (_slam_t): running into a wall / table / car faster than SLAM_SPEED is a slam; a thrown
## body running into another enemy knocks it down too.
func _check_slam() -> void:
	var hv := Vector3(push_v.x, 0.0, push_v.z)
	var sp: float = hv.length()
	if sp < CombatData.SLAM_SPEED:
		return
	hv /= sp
	for i: int in get_slide_collision_count():
		var c: KinematicCollision3D = get_slide_collision(i)
		var n: Vector3 = c.get_normal()
		if absf(n.y) > 0.7 or n.dot(hv) > -0.35:
			continue                         # the floor, or not into it
		var col: Object = c.get_collider()
		if col is MeleeEnemy:
			if thrown and col != self:
				_bowl(col as MeleeEnemy, c.get_position(), hv)
				return
			continue
		if col is CharacterBody3D:
			continue                         # the player, people
		_slam(col, c.get_position(), WeaponMath.flat_dir(n))
		return


func _slam(col: Object, at: Vector3, n: Vector3) -> void:
	_slam_t = 0.0
	slams += 1
	var surface: String = Impact.surface_of(col)
	last_slam = surface
	var into: Vector3 = -n if n.length_squared() > 0.01 else -facing_dir()
	var was_ko: bool = st == St.KO
	if tumbling:
		_end_tumble()
	push_v = Vector3.ZERO
	thrown = false
	var tier: String = "heavy"
	if was_ko:
		hp = 0.0
	else:
		var r: String = _env_damage(CombatData.SLAM_DMG, n)   # flee, knockout, howl (KatanaBoss: bend, phases) as for a strike
		if r == "ko":
			tier = "finisher"
		elif r == "":
			_knockdown(n)                    # falls off it and gets up
	var last: bool = tier == "finisher" and st == St.KO and combat != null and combat.is_last(self)
	Impact.hit(self, tier, {"pos": Vector3(at.x, global_position.y + 1.1, at.z), "dir": into, "fx": fx,
		"cues": [[String(Impact.SLAM_CUE.get(surface, "slam")), 1.0]], "last": last, "orbit_target": self})
	if combat and combat.hud:
		combat.hud.popup(String(CombatData.T_SLAM.get(surface, CombatData.T_SLAM["wall"])), CombatHUD.GOLD)
	slammed.emit(self, surface)


## A thrown body into another enemy: that one goes down as well.
func _bowl(other: MeleeEnemy, at: Vector3, hv: Vector3) -> void:
	_slam_t = 0.0
	slams += 1
	last_slam = "enemy"
	thrown = false
	push_v = hv * 1.0
	if other.is_hostile() and not other.staged:
		other.take_strike({"kind": "heavy", "dmg": CombatData.THROW_DMG * 0.6, "stagger": 40.0, "knockdown": true, "push": 1.2,
			"breaks_block": true, "from": global_position})
	Impact.hit(self, "heavy", {"pos": Vector3(at.x, global_position.y + 1.1, at.z), "dir": hv, "fx": fx, "cues": [["body", 0.0]]})
	if combat and combat.hud:
		combat.hud.popup(String(CombatData.T_SLAM["enemy"]), CombatHUD.GOLD)
	slammed.emit(self, "enemy")


## Q2: damage from a slam or a throw runs the same checks as a strike's (MeleeEnemy._after_damage: flee, knockout, the
## howl; subclasses add theirs in _on_env_damage). Returns _after_damage's result ("" = still fighting).
func _env_damage(dmg: float, away: Vector3) -> String:
	hp -= dmg
	_last_hit_t = _t
	var r: String = _after_damage(away)
	_on_env_damage(r)
	return r


## Subclass hook after slam / throw damage (KatanaBoss: the katana bends, the phases).
func _on_env_damage(_r: String) -> void:
	pass


## [E] near this enemy can grab it now: staggered, blocking or recovering (a boss only when staggered).
func can_be_thrown() -> bool:
	if staged or not is_hostile():
		return false
	if bool(stats.get("boss", false)):
		return st == St.STAGGER
	return st == St.STAGGER or st == St.BLOCK or st == St.RECOVER


## PlayerCombat grabs it for a throw: held until take_throw (HELD_MAX_S lets it go otherwise). false = not possible.
func take_grab(_c: Object) -> bool:
	if not can_be_thrown():
		return false
	_release_token()
	_enter(St.HELD)
	CharacterBuilder.stop_clip(body)
	return true


## The throw's release along dir: THROW_DMG, it flies (about 3.5 m) and lands knocked down; at 0 HP a knockout tumble.
## Returns "thrown" | "ko" | "ignored".
func take_throw(dir: Vector3, from: Vector3) -> String:
	if st != St.HELD and not can_be_thrown():
		return "ignored"
	var d: Vector3 = WeaponMath.flat_dir(dir)
	if d.length_squared() < 0.01:
		d = WeaponMath.flat_dir(global_position - from)
	throws_taken += 1
	stagger = 0.0
	var r: String = _env_damage(CombatData.THROW_DMG, d)   # held: a howl waits for the get-up (KNOCKDOWN end)
	if r == "ko":
		if st == St.KO:
			_start_tumble(d)
		return "ko"
	if r != "":
		return r                             # "flee" (Dolly runs off) / "howl"
	_knockdown(d)
	push_v = d * CombatData.THROW_SPEED
	_launch_vy = CombatData.THROW_UP
	thrown = true
	_slam_t = 1.0
	return "thrown"


# ---------------------------------------------------------------------------
# WAVE 10 ARCHETYPES: the armed foe's weapon, the thrower's slipper
# ---------------------------------------------------------------------------
## The held weapon's swing for ImprovisedWeapon.swing_u: raised through the red telegraph, down through the impact.
func _swing_u() -> float:
	if st == St.TELEGRAPH:
		return 0.2
	if st == St.ATTACK and attack_kind == "heavy":
		if not hit_done:
			return 0.25 + 0.35 * clampf(st_t / maxf(_hit_t, 0.01), 0.0, 1.0)
		return 0.6 + 0.4 * clampf((st_t - _hit_t) / maxf(st_len - _hit_t, 0.01), 0.0, 1.0)
	return 0.0


## The armed foe lets go of his weapon: on the floor in front of him, pickable (the fight adopts it: MeleeFight.adopt_prop),
## and he fights on with the archetype's "unarmed" stats.
func _drop_held() -> void:
	if held == null or not is_instance_valid(held):
		held = null
		return
	var p: ImprovisedWeapon = held
	held = null
	drops += 1
	var un: Dictionary = stats.get("unarmed", {})
	for k: String in un.keys():
		stats[k] = un[k]
	var at: Vector3 = global_position + facing_dir() * 0.6 if is_inside_tree() else position
	p.drop_at(at, yaw)
	if director != null and director.has_method("adopt_prop"):
		director.call("adopt_prop", p)
	elif combat:
		combat.add_prop(p)
	if combat:
		combat._cue(String(p.data()["hit_cue"]), at + Vector3(0.0, 0.3, 0.0), -6.0)


## The thrower may lob now: a slipper in hand, the player between the ranged "min" and "max", nothing solid between.
func _can_lob(dist: float, p: Node3D) -> bool:
	if slip == null or slip_on or p == null:
		return false
	var r: Dictionary = stats["ranged"]
	return dist >= float(r.get("min", 2.0)) and dist <= float(r.get("max", 9.0)) and _clear_to(p)


func _begin_lob() -> void:
	attack_kind = "throw"
	chain_left = 0
	_blocked = false
	_enter(St.WINDUP, float(stats["windup"]))


## The release (ENEMY_THROW's "hit"): the slipper flies toward where the player stands now, on a "fly"-second arc.
func _lob() -> void:
	hit_done = true
	attacks += 1
	var p: Node3D = combat.player if combat else null
	if p == null or slip == null:
		return
	lobs += 1
	var r: Dictionary = stats["ranged"]
	_slip_from = global_position + Vector3(0.0, 1.5, 0.0) + facing_dir() * 0.35
	_slip_to = p.global_position + Vector3(0.0, 1.0, 0.0)
	_slip_floor = p.global_position.y + 0.02
	_slip_len = float(r.get("fly", 0.6))
	_slip_t = 0.0
	slip_on = true
	slip_back = false
	_slip_fall = false
	slip.global_position = _slip_from
	slip.visible = true
	combat._cue("swish", _slip_from, -4.0)


## The slipper's flight (only while one flies or falls): the arc out, the way back after a kick (it homes in on him),
## then a short fall to the floor and gone.
func _tick_slipper(delta: float) -> void:
	_slip_t += delta
	if _slip_fall:
		_slip_v.y -= GRAVITY * delta
		var q: Vector3 = slip.global_position + _slip_v * delta
		if q.y <= _slip_floor:
			q.y = _slip_floor
			_slip_v = Vector3.ZERO
		slip.global_position = q
		if _slip_t >= 0.9:
			_slip_end()
		return
	if not slip_back and not is_hostile():
		_slip_end()                          # down or out before it landed: it never hits
		return
	if slip_back:
		_slip_to = global_position + Vector3(0.0, 1.2, 0.0)
	var u: float = clampf(_slip_t / maxf(_slip_len, 0.01), 0.0, 1.0)
	var pos: Vector3 = _slip_from.lerp(_slip_to, u)
	pos.y += sin(u * PI) * CombatData.SLIPPER_ARC_M * (0.4 if slip_back else 1.0)
	slip.global_position = pos
	slip.rotation.x += delta * 14.0
	if u < 1.0:
		return
	if slip_back:
		_slip_home()
	else:
		_slip_land()


## The arc's end: the player within hit_r of it takes the hit through receive_attack ("ranged": the guard stops it, never a
## perfect counter; the roll's i-frames dodge it).
func _slip_land() -> void:
	var p: Node3D = combat.player if combat else null
	var r: Dictionary = stats["ranged"]
	var res: String = "miss"
	if p != null and Vector2(p.global_position.x - _slip_to.x, p.global_position.z - _slip_to.z).length() <= float(r.get("hit_r", 0.8)):
		res = combat.receive_attack(self, {"damage": float(r.get("dmg", 9.0)), "kind": "ranged", "ranged": true})
	results.append(res)
	if results.size() > 32:
		results.pop_front()
	if res == "hit":
		combat._cue("punch", _slip_to, -2.0)
	_slip_drop(WeaponMath.flat_dir(_slip_to - _slip_from))


## Kicked back, it reaches him: SLIPPER_BACK through the player's own strike (the flow, the impact, the result).
func _slip_home() -> void:
	if combat != null and combat.player != null:
		var info: Dictionary = CombatData.SLIPPER_BACK.duplicate()
		info["from"] = combat.player.global_position
		combat._strike(self, info)
	_slip_floor = global_position.y + 0.02
	_slip_drop(WeaponMath.flat_dir(_slip_to - _slip_from))


func _slip_drop(dir: Vector3) -> void:
	slip_on = false
	slip_back = false
	_slip_fall = true
	_slip_t = 0.0
	_slip_v = -dir * 1.2 + Vector3(0.0, 2.0, 0.0)


func _slip_end() -> void:
	slip_on = false
	slip_back = false
	_slip_fall = false
	if slip:
		slip.visible = false


## PlayerCombat's heavy (the kick) at its impact, from pp facing fwd: a slipper of this thrower on its way down within
## SLIPPER_KICK_M in front goes back to him. true = kicked back.
func kick_back(pp: Vector3, fwd: Vector3) -> bool:
	if not slip_on or slip_back or slip == null or _slip_t < _slip_len * 0.4:
		return false
	var sp: Vector3 = slip.global_position
	var d := Vector3(sp.x - pp.x, 0.0, sp.z - pp.z)
	var l: float = d.length()
	if l > CombatData.SLIPPER_KICK_M or (l > 0.3 and fwd.dot(d / l) < 0.0):
		return false
	kicked_back += 1
	slip_back = true
	_slip_from = sp
	_slip_t = 0.0
	_slip_len = CombatData.SLIPPER_BACK_S
	return true


## The slipper: a blue rubber flip-flop with a white strap (one mesh and material for every thrower), hidden until a lob.
func _build_slipper() -> void:
	if _slip_mesh == null:
		_slip_mesh = BoxMesh.new()
		_slip_mesh.size = Vector3(0.1, 0.03, 0.26)
		_slip_mat = StandardMaterial3D.new()
		_slip_mat.albedo_color = Color("#2E86C1")
		_slip_mat.roughness = 0.7
		_slip_mat.emission_enabled = true
		_slip_mat.emission = Color("#5DADE2")
		_slip_mat.emission_energy_multiplier = 0.6
		_strap_mesh = BoxMesh.new()
		_strap_mesh.size = Vector3(0.11, 0.03, 0.03)
		_strap_mat = StandardMaterial3D.new()
		_strap_mat.albedo_color = Color("#F4F6F7")
	slip = MeshInstance3D.new()
	slip.name = "Slipper"
	slip.mesh = _slip_mesh
	slip.material_override = _slip_mat
	slip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slip.top_level = true
	slip.visible = false
	add_child(slip)
	var strap := MeshInstance3D.new()
	strap.name = "Strap"
	strap.mesh = _strap_mesh
	strap.material_override = _strap_mat
	strap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strap.position = Vector3(0.0, 0.025, -0.04)
	slip.add_child(strap)


## The fight is over (player down / fight stopped): stand down, no more attacks.
func stand_down() -> void:
	if st == St.KO or st == St.FLED or st == St.FLEE or st == St.FINALE:
		return
	_release_token()
	_enter(St.IDLE)


func _set_flash(on: bool) -> void:
	if on == flash_on:
		return
	flash_on = on
	_apply_overlay()


## Wave 7: the gold counter cue on (or off) this attacker's body. PlayerCombat owns it (cue_enemy); the red flash of a
## telegraphed heavy wins over it.
func set_counter_cue(on: bool) -> void:
	if on == cue_on:
		return
	cue_on = on
	_apply_overlay()


## Wave 10 fight2: a coat over the body (Finishers: the cart's flour), kept under the flash and the cue.
func set_coat(m: Material) -> void:
	coat = m
	_apply_overlay()


## The body's additive overlay: red while a heavy is telegraphed, else gold while the counter cue is on, else the coat or
## none (the Q3 rim lives on shell meshes, so it is not touched).
func _apply_overlay() -> void:
	var m: Material = coat
	if flash_on:
		if _flash_mat == null:
			_flash_mat = _overlay_mat(Color(0.95, 0.08, 0.05, 0.7))
		m = _flash_mat
	elif cue_on:
		if _cue_mat == null:
			_cue_mat = _overlay_mat(Color(Readability.PROMPT, 0.6))   # Q3 colours: yellow = a prompt
		m = _cue_mat
	for mi: MeshInstance3D in _meshes:
		if is_instance_valid(mi):
			mi.material_overlay = m


static func _overlay_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = col
	m.set_meta("vice_done", true)
	return m
