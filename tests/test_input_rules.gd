# File: res://tests/test_input_rules.gd
# Wave 7 stream input (plan docs/superpowers/plans/2026-11-17-w7-input.md): the game never ignores a correct press.
# Headless, in a small arena (a floor, a real ThirdPersonController, a PlayerCombat, MeleeEnemy with the AI off):
#   A Space in a fight: a press during the dodge cooldown, at the end of a roll and in a flinch never hops; it is kept and
#     rolls when the state allows; a press too early in a roll is forgotten (still no hop); outside a fight Space jumps,
#     in a running fight with nobody close it rolls.
#   B clicks: a left click late in a roll starts the jab on the first frame after it; a click too early in the roll is
#     forgotten; a click in a flinch attacks as the flinch ends (and lands); a right click is kept the same way; the latest
#     press wins between a kept click and a kept roll.
#   C the roll with a gun: a pistol in the hand, a fight running: Space rolls, a bullet in the roll is dodged, nothing
#     aims or fires during the roll and the roll keeps its direction, a click late in the roll leaves as one shot after it,
#     the armed cooldown is 0.35 s, a roll out of cover (move_lock) goes where the keys point.
# Counts physics frames (Engine.max_fps = 60).
# Run:  godot --headless --path . --script tests/test_input_rules.gd
extends SceneTree

const World: Script = preload("res://tests/support/mayhem_world.gd")

var fails: Array[String] = []
var frames: int = 0
var phase: String = ""
var t0: int = 0
var started: bool = false
var arena: Node3D
var player: ThirdPersonController
var combat: PlayerCombat
var sibs: Array = []
var e: MeleeEnemy
var mark: Dictionary = {}
var max_y: float = 0.0
var jumped: bool = false
var dir: WeaponDirector
var targets: Array = []


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  ✗ ", msg)
	return ok


func _initialize() -> void:
	Engine.max_fps = 60
	CharacterBuilder.ps2 = true
	CharacterBuilder.toon = false
	CharacterBuilder.head_scale_default = 1.0
	Difficulty.set_easy(false)
	print("--- TEST INPUT RULES (Wave 7) ---")
	_check(is_equal_approx(CombatData.INPUT_BUFFER_S, 0.2) and is_equal_approx(CombatData.DODGE_BUFFER_S, 0.4), "buffers: attacks 0.2 s, the roll 0.4 s")
	_check(CombatData.DODGE_BUFFER_S >= CombatData.DODGE_COOLDOWN + 0.15 and CombatData.DODGE_BUFFER_S >= CombatData.HITSTUN_S + 2.0 / 60.0, "the roll's buffer covers the cooldown and the whole flinch (a press on the very frame of the hit too)")
	physics_frame.connect(_on_physics)


func _next(p: String) -> void:
	phase = p
	t0 = frames
	mark.clear()
	max_y = 0.0
	jumped = false


func _enemy(arch: String, at: Vector3, stats: Dictionary = {}) -> MeleeEnemy:
	var st: Dictionary = {"block_chance": 0.0, "dodge_chance": 0.0}
	for k: String in stats.keys():
		st[k] = stats[k]
	var n := MeleeEnemy.new()
	n.name = "Test%s%d" % [arch, sibs.size()]
	n.setup(arch, {"stats": st, "seed": 7 + sibs.size(), "ai": false, "label": "Thử"})
	n.top_level = true
	n.position = at
	arena.add_child(n)
	var to: Vector3 = player.global_position - at
	n.set_yaw(atan2(-to.x, -to.z))
	n.bind(combat, null, sibs, combat.fx)
	sibs.append(n)
	combat.add_enemy(n)
	return n


func _place(n: MeleeEnemy, at: Vector3) -> void:
	n.global_position = at
	n.push_v = Vector3.ZERO
	n.velocity = Vector3.ZERO
	var to: Vector3 = player.global_position - at
	n.set_yaw(atan2(-to.x, -to.z))


func _reset_player(at: Vector3 = Vector3.ZERO) -> void:
	player.teleport(at, 0.0)
	player.pitch = 0.0
	combat.revive()
	combat.block_override = null
	combat._dodge_cd = 0.0


func _on_physics() -> void:
	frames += 1
	if not started:
		started = true
		arena = Node3D.new()
		arena.name = "Arena"
		root.add_child(arena)
		World.floor_box(arena)
		player = World.player(arena, Vector3.ZERO, 0.0)
		combat = PlayerCombat.new()
		combat.name = "Combat"
		arena.add_child(combat)
		dir = World.director(arena, player, targets)
		combat.setup({"player": player, "weapons": dir})
		_check(dir.unarmed_owner == combat and dir.current == WeaponData.Slot.UNARMED, "test setup: Tay không belongs to the combat")
		e = _enemy("clone", Vector3(0.0, 0.0, -2.0), {"hp": 9000.0, "stagger_max": 9999.0})
		_next("a_cooldown")
		return
	var t: int = frames - t0
	if player:
		max_y = maxf(max_y, player.global_position.y)
		if player.move_state == "JUMP" or player.move_state == "AIR":
			jumped = true
	if frames == 6000:
		_check(false, "watchdog: stuck in phase %s (%s)" % [phase, str(mark)])
		_finish()
		return
	match phase:
		"a_cooldown":
			_a_cooldown(t)
		"a_late":
			_a_late(t)
		"a_early":
			_a_early(t)
		"a_flinch":
			_a_flinch(t)
		"a_free":
			_a_free(t)
		"b_roll":
			_b_roll(t)
		"b_flinch":
			_b_flinch(t)
		"b_latest":
			_b_latest(t)
		"c_gun":
			_c_gun(t)
		"c_cover":
			_c_cover(t)


# ---------------------------------------------------------------------------
# A: Space in a fight
# ---------------------------------------------------------------------------
## Space during the 0.15 s cooldown after a roll: no hop, the press is kept, the second roll starts when the cooldown ends.
func _a_cooldown(t: int) -> void:
	if t == 1:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -2.0))
	if t == 20:
		player.jump_override = true
	if t == 21:
		_check(combat.state == PlayerCombat.St.DODGE and player.move_state == "LAND_ROLL", "Space 2 m from a hostile rolls (%s)" % player.move_state)
	if t > 21 and not mark.has("end") and combat.state == PlayerCombat.St.IDLE:
		mark["end"] = t
		_check(combat._dodge_cd > 0.0, "test setup: the roll just ended, the cooldown runs (%.2f)" % combat._dodge_cd)
		player.jump_override = true              # Space inside the cooldown
	if mark.has("end") and t == int(mark["end"]) + 1:
		_check(player.move_state == "GROUND" and combat._buf_dodge_t > -90.0, "Space during the cooldown: no hop, the press is kept (%s)" % player.move_state)
	if mark.has("end") and not mark.has("again") and t > int(mark["end"]) + 1 and combat.state == PlayerCombat.St.DODGE:
		mark["again"] = t
		var waited: int = t - int(mark["end"])
		_check(waited >= 9 and waited <= 11, "the kept press rolls when the 0.15 s cooldown ends (%d frames)" % waited)
		_check(combat.buffered_dodges == 1 and combat.invuln_left > 0.3, "it is a full roll: invulnerable again")
	if t == 140:
		_check(mark.has("again"), "the second roll came out")
		_check(not jumped and max_y < 0.05, "the player never left the floor (max y %.3f)" % max_y)
		_next("a_late")


## Space in the last 0.1 s of a roll (the old jump buffer turned it into a jump when the roll ended).
func _a_late(t: int) -> void:
	if t == 1:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -2.0))
		mark["n"] = combat.buffered_dodges
	if t == 20:
		player.jump_override = true
	if t == 20 + 25:
		_check(combat.state == PlayerCombat.St.DODGE, "test setup: still rolling at 0.42 s")
		player.jump_override = true
	if t > 46 and not mark.has("idle") and combat.state == PlayerCombat.St.IDLE:
		mark["idle"] = t
	if mark.has("idle") and not mark.has("again") and combat.state == PlayerCombat.St.DODGE:
		mark["again"] = t
	if t == 140:
		_check(mark.has("again") and combat.buffered_dodges == int(mark["n"]) + 1, "Space late in a roll: a second roll after the cooldown")
		_check(not jumped and max_y < 0.05, "no jump when the first roll ends (max y %.3f)" % max_y)
		_next("a_early")


## Space 0.05 s into a roll would have to wait 0.6 s: forgotten after 0.4 s, and still no hop.
func _a_early(t: int) -> void:
	if t == 1:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -2.0))
		mark["n"] = combat.buffered_dodges
	if t == 20:
		player.jump_override = true
	if t == 23:
		player.jump_override = true
	if t == 24:
		_check(combat._buf_dodge_t > -90.0, "the early press is kept at first")
	if t == 23 + 26:
		_check(combat._buf_dodge_t < -90.0 and combat.state == PlayerCombat.St.DODGE, "... and forgotten after 0.4 s, before the roll ends")
	if t == 120:
		_check(combat.buffered_dodges == int(mark["n"]) and combat.state == PlayerCombat.St.IDLE, "a press older than the buffer does not roll later")
		_check(not jumped and max_y < 0.05, "and it never hops (max y %.3f)" % max_y)
		_next("a_flinch")


## Space in hit-stun, pressed on the very frame of the hit: no hop; the roll comes out when the 0.35 s flinch ends.
func _a_flinch(t: int) -> void:
	if t == 1:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -2.0))
		mark["n"] = combat.buffered_dodges
	if t == 20:
		_check(combat.receive_attack(e, {"damage": 5.0}) == "hit" and combat.state == PlayerCombat.St.HITSTUN, "test setup: a light hit flinches the player")
		player.jump_override = true              # the dodge that came a moment too late
	if t == 21:
		_check(combat.state == PlayerCombat.St.HITSTUN and player.move_state == "GROUND" and combat._buf_dodge_t > -90.0, "Space in a flinch: no hop, the press is kept (%s)" % player.move_state)
	if t > 21 and not mark.has("roll") and combat.state == PlayerCombat.St.DODGE:
		mark["roll"] = t
		var n: int = t - 20
		_check(n >= 20 and n <= 23, "the roll starts as the 0.35 s flinch ends (%d frames)" % n)
	if t == 100:
		_check(mark.has("roll") and combat.buffered_dodges == int(mark["n"]) + 1, "the kept roll came out of the flinch (%s, %d vs %d)" % [str(mark), combat.buffered_dodges, int(mark.get("n", -1))])
		_check(not jumped and max_y < 0.05, "no hop in the flinch (max y %.3f)" % max_y)
		_next("a_free")


## Outside a fight Space is a jump; in a running fight with nobody close it is the roll.
func _a_free(t: int) -> void:
	if t == 1:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -12.0))
	if t == 20:
		_check(not combat.in_fight(), "test setup: nobody within 6 m, no fight running")
		player.jump_override = true
	if t == 21:
		_check(player.move_state == "JUMP" and combat.state != PlayerCombat.St.DODGE and combat._buf_dodge_t < -90.0, "outside a fight Space jumps (%s)" % player.move_state)
	if t == 80:
		_check(player.move_state == "GROUND", "test setup: landed")
		combat.fight_active = true
		player.jump_override = true
	if t == 81:
		_check(combat.state == PlayerCombat.St.DODGE and player.move_state == "LAND_ROLL", "a fight runs, the enemies are 12 m away: Space still rolls (%s)" % player.move_state)
		var back := Vector3(sin(player.yaw), 0.0, cos(player.yaw))
		var v := Vector3(player.velocity.x, 0.0, player.velocity.z)
		_check(v.length() > 3.0 and v.normalized().dot(back) > 0.9, "with no key and nobody close the roll goes back from the camera's view")
	if t == 140:
		combat.fight_active = false
		_next("b_roll")


# ---------------------------------------------------------------------------
# B: clicks during a roll and a flinch
# ---------------------------------------------------------------------------
## A left click 0.08 s before a roll ends is the jab on the first idle frame; a click 0.42 s before the end is forgotten.
func _b_roll(t: int) -> void:
	if t == 1:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -2.0))
		mark["n"] = combat.buffered_attacks
	if t == 20:
		player.jump_override = true
	if t == 25:
		combat.light_override = true             # 0.08 s into the roll: 0.42 s to wait, more than the 0.2 s buffer
	if t == 26:
		_check(combat.state == PlayerCombat.St.DODGE and combat._buf_attack == "light", "a click during the roll is kept, the roll goes on")
	if t > 26 and not mark.has("end1") and combat.state != PlayerCombat.St.DODGE:
		mark["end1"] = t
		_check(combat.state == PlayerCombat.St.IDLE and combat.buffered_attacks == int(mark["n"]), "a click older than 0.2 s when the roll ends is forgotten (state %d)" % combat.state)
	if t == 100:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -2.0))
		player.jump_override = true
	if t == 100 + 25:
		_check(combat.state == PlayerCombat.St.DODGE, "test setup: still rolling at 0.42 s")
		combat.light_override = true             # 0.08 s before the roll ends
	if t > 126 and not mark.has("end2") and combat.state != PlayerCombat.St.DODGE:
		mark["end2"] = t
		_check(combat.state == PlayerCombat.St.LIGHT and combat.combo_i == 0, "a click late in the roll: the jab starts on the first frame after it (state %d)" % combat.state)
		_check(combat.buffered_attacks == int(mark["n"]) + 1, "it came out of the buffer")
	if t == 200:
		_check(mark.has("end1") and mark.has("end2"), "both rolls ended")
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -2.0))
		player.jump_override = true
	if t == 200 + 26:
		combat.heavy_override = true             # the right button late in a roll
	if t > 227 and not mark.has("end3") and combat.state != PlayerCombat.St.DODGE:
		mark["end3"] = t
		_check(combat.state == PlayerCombat.St.HEAVY, "a right click late in the roll: the kick starts after it (state %d)" % combat.state)
	if t == 300:
		_check(mark.has("end3"), "the third roll ended")
		_next("b_flinch")


## A click 0.2 s into the 0.35 s flinch: the jab starts as the flinch ends and lands on the enemy in reach.
func _b_flinch(t: int) -> void:
	if t == 1:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -1.3))
		mark["n"] = combat.buffered_attacks
		mark["s"] = combat.strikes.size()
	if t == 20:
		_check(combat.receive_attack(e, {"damage": 5.0}) == "hit", "test setup: a light hit flinches the player")
		_place(e, Vector3(0.0, 0.0, -1.3))
	if t == 32:
		_check(combat.state == PlayerCombat.St.HITSTUN, "test setup: still flinching at 0.2 s")
		combat.light_override = true
	if t > 32 and not mark.has("out") and combat.state != PlayerCombat.St.HITSTUN:
		mark["out"] = t
		_check(combat.state == PlayerCombat.St.LIGHT and t - 20 <= 23, "a click in the flinch: the jab starts as the flinch ends (state %d, %d frames)" % [combat.state, t - 20])
	if t == 80:
		var res: Array[String] = combat.results_of("jab")
		_check(mark.has("out") and combat.buffered_attacks == int(mark["n"]) + 1 and not res.is_empty() and res.back() == "hit", "the kept jab lands (%s)" % str(res))
		_next("b_latest")


## The latest press wins: Space then a click in one flinch attacks (no roll); a click then Space rolls (no attack).
func _b_latest(t: int) -> void:
	if t == 1:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -1.3))
		mark["a"] = combat.buffered_attacks
		mark["d"] = combat.buffered_dodges
	if t == 20:
		combat.receive_attack(e, {"damage": 5.0})
	if t == 28:
		player.jump_override = true
	if t == 34:
		combat.light_override = true
	if t == 70:
		_check(combat.buffered_attacks == int(mark["a"]) + 1 and combat.buffered_dodges == int(mark["d"]), "Space, then a click: the click wins (attacks %d, rolls %d)" % [combat.buffered_attacks - int(mark["a"]), combat.buffered_dodges - int(mark["d"])])
	if t == 100:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -1.3))
		combat.receive_attack(e, {"damage": 5.0})
	if t == 110:
		combat.light_override = true
	if t == 114:
		player.jump_override = true
	if t == 150:
		_check(combat.buffered_attacks == int(mark["a"]) + 1 and combat.buffered_dodges == int(mark["d"]) + 1, "a click, then Space: the roll wins (attacks %d, rolls %d)" % [combat.buffered_attacks - int(mark["a"]), combat.buffered_dodges - int(mark["d"])])
		_check(not jumped and max_y < 0.05, "no hop anywhere in it (max y %.3f)" % max_y)
		_next("c_gun")


# ---------------------------------------------------------------------------
# C: the roll with a gun
# ---------------------------------------------------------------------------
func _c_gun(t: int) -> void:
	if t == 1:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -14.0))      # a gunfight: nobody within the melee dodge range
		dir.equip(WeaponData.Slot.PISTOL)
		dir.fire_override = false
		dir.aim_override = false
		combat.fight_active = true
	if t == 20:
		_check(dir.current == WeaponData.Slot.PISTOL and not combat._can_act() and combat._can_dodge(), "a pistol in the hand: no melee moves, but the roll is allowed")
		mark["shots"] = dir.shots
		player.input_override = Vector2(1.0, 0.0)    # to the right of the camera (yaw 0: +X)
		player.jump_override = true
	if t == 21:
		_check(combat.state == PlayerCombat.St.DODGE and player.move_state == "LAND_ROLL", "Space with a gun in a running fight rolls (%s)" % player.move_state)
		_check(combat.receive_attack(e, {"damage": 16.0, "unblockable": true}) == "dodged" and is_equal_approx(combat.hp, 100.0), "a bullet during the roll is dodged")
		player.input_override = Vector2.ZERO
		dir.aim_override = true                  # right mouse held through the roll
		dir.fire_override = true                 # ... and the trigger, 0.4 s before the roll ends
	if t == 24:
		dir.fire_override = false
	if t == 35:
		var v := Vector3(player.velocity.x, 0.0, player.velocity.z)
		_check(not dir.aiming and not player.aiming, "nothing aims during the roll")
		_check(v.length() > 2.0 and v.normalized().dot(Vector3(1.0, 0.0, 0.0)) > 0.95, "the roll keeps its direction with the aim held (%s)" % str(v))
		_check(dir.shots == int(mark["shots"]), "no shot leaves during the roll (%d)" % (dir.shots - int(mark["shots"])))
	if t == 20 + 26:
		_check(combat.state == PlayerCombat.St.DODGE, "test setup: still rolling at 0.43 s")
		dir.fire_override = true                 # a click 0.07 s before the roll ends
	if t == 20 + 28:
		dir.fire_override = false
	if t > 48 and not mark.has("end") and combat.state != PlayerCombat.St.DODGE:
		mark["end"] = t
		_check(is_equal_approx(combat._dodge_cd, CombatData.DODGE_COOLDOWN_ARMED) and is_equal_approx(CombatData.DODGE_COOLDOWN_ARMED, 0.35), "the armed roll's cooldown is 0.35 s (%.2f)" % combat._dodge_cd)
	if mark.has("end") and t == int(mark["end"]) + 3:
		_check(dir.shots == int(mark["shots"]) + 1, "the click late in the roll leaves as one shot after it (%d)" % (dir.shots - int(mark["shots"])))
		_check(dir.aiming and player.aiming, "the aim comes back after the roll")
	if t == 100:
		_check(mark.has("end") and not jumped and max_y < 0.05, "the armed roll never hops (max y %.3f)" % max_y)
		dir.aim_override = false
		_next("c_cover")


## Crouched in cover the controller reads no movement (move_lock): the roll still goes where the keys point.
func _c_cover(t: int) -> void:
	if t == 1:
		_reset_player()
		combat.fight_active = true
	if t == 20:
		player.move_lock = true
		player.input_override = Vector2(-1.0, 0.0)
	if t == 22:
		_check(player.input_dir.length() < 0.01, "test setup: move_lock zeroes the movement input")
		player.jump_override = true
	if t == 23:
		var v := Vector3(player.velocity.x, 0.0, player.velocity.z)
		_check(combat.state == PlayerCombat.St.DODGE and v.length() > 3.0 and v.normalized().dot(Vector3(-1.0, 0.0, 0.0)) > 0.95, "a roll out of cover goes where the keys point (%s)" % str(v))
		player.move_lock = false                 # (PlayerCover leaves the slot when the roll starts)
		player.input_override = null
	if t == 90:
		dir.equip(WeaponData.Slot.UNARMED)
		dir.fire_override = null
		dir.aim_override = null
		combat.fight_active = false
		_finish()


func _finish() -> void:
	Engine.time_scale = 1.0
	Difficulty.set_easy(false)
	if fails.is_empty():
		print("✅ SUCCESS: INPUT RULES (Space never hops in a fight, the kept roll, clicks kept through a roll and a flinch, the roll with a gun)")
		quit(0)
	else:
		print("❌ FAILED: %d issues" % fails.size())
		quit(1)
