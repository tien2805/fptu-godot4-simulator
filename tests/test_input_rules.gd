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
#     the armed cooldown is 0.35 s, a roll out of cover (move_lock) goes where the keys point; an ordinary roll outside a
#     fight (a landing roll, not the combat's dodge) keeps the trigger.
#   D the counter: the window is 0.3 s on Thường and 0.4 s on Dễ (data and behaviour); the gold cue lands on the attacker
#     as the window opens, with one rising tick, and goes off when the hit resolves; of two attackers the one that lands
#     first is gold, then the other (with [Q] held through the first counter); a held block also counters a second
#     attacker 0.05 s later (it used to be a free hit); behind the camera the cue is a gold edge marker. With the player
#     between the camera and the attacker the "[Q]" stands beside the gold ring, clear of the player's head; the amber
#     ring keeps its minimum size at 25 m and the gold one is the bigger. The cue never lies
#     (fix round, review item 2): no cue in a flinch, in a jab whose cancel point comes after the hit, with [Q] held from
#     too early, or before [Q] has re-armed; [Q] pressed in those cases does not counter, and where the cue shows it does.
#   E gun handling: the mouse look is scaled x0.67 at full aim (FOV 50 against 70) and not at all without aim; taking
#     cover slides to the slot over 0.15 s (no jump of a metre in one frame).
#   F legs: aiming or blocking while moving sideways / backwards plays the strafe / back clips, a Ctrl-walk plays Walk,
#     plain running stays Run.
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
var e3: MeleeEnemy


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
	# Wave 7 balance (T5): enemy pressure on Thường only; a boss keeps his own mix; the canteen fight has its own row
	_check(is_equal_approx(CombatData.pressure_k(), 0.8) and is_equal_approx(CombatData.heavy_chance(0.25), 0.375) and is_equal_approx(CombatData.heavy_chance(0.4), 0.55) and is_equal_approx(CombatData.heavy_chance(0.7), 0.7), "Thường: enemies wait x0.8 between attacks; heavy chance x1.5, at most 0.55, never lowered")
	Difficulty.set_easy(true)
	_check(is_equal_approx(CombatData.pressure_k(), 1.0) and is_equal_approx(CombatData.heavy_chance(0.25), 0.25), "Dễ: the old tempo and mix")
	Difficulty.set_easy(false)
	var d4: Dictionary = MissionFight.tuned("d4", "clone")["stats"]
	var d1: Dictionary = MissionFight.tuned("d1", "courier")["stats"]
	_check(is_equal_approx(float(d4.get("tempo", 0.0)), 0.9) and d4.get("heavy_mix", true) == false and not d1.has("tempo"), "the canteen fight keeps a milder pressure of its own; the others take the difficulty's")
	# T10 re-tune: Thường only, Dễ as it was
	var d2t: Array = MissionFight.TUNE["d2"]
	_check(is_equal_approx(SwordData.dmg_scale(), 3.1) and SideVovinam.waves_of("vo_cau").back().size() == 2 and is_equal_approx(float(d2t[0]), 1.6) and is_equal_approx(float(d2t[2]), 1.5), "Thường: the katana hits x3.1 (Wave 8 fix round: 2.6 -> 3.1), a student stands beside vo_cau's master, Sói Xám (d2) hits x1.6 with x1.5 HP")
	Difficulty.set_easy(true)
	var vo_e: Array = SideVovinam.waves_of("vo_cau")
	_check(is_equal_approx(SwordData.dmg_scale(), 1.2) and vo_e.size() == 3 and vo_e[1].size() == 2 and vo_e.back().size() == 1 and is_equal_approx(float(d2t[1]), 1.0) and is_equal_approx(float(d2t[3]), 1.0), "Dễ: the katana x1.2, vo_cau 3 / 2 / the master alone, Sói Xám (d2) x1.0")
	Difficulty.set_easy(false)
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
		"d_window":
			_d_window(t)
		"d_two":
			_d_two(t)
		"d_double":
			_d_double(t)
		"d_gate":
			_d_gate(t)
		"d_edge":
			_d_edge(t)
		"d_pressure":
			_d_pressure(t)
		"e_aim":
			_e_aim(t)
		"e_cover":
			_e_cover(t)
		"f_strafe":
			_f_strafe(t)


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
	if t > 20 and combat.state == PlayerCombat.St.HITSTUN:
		mark["last_hs"] = t
	if t > 21 and not mark.has("roll") and combat.state == PlayerCombat.St.DODGE:
		mark["roll"] = t
		var n: int = t - 20
		# (the hit's short hit-stop runs first, so the frame count varies by a frame or two: the rule is "the next frame")
		_check(n >= 20 and t == int(mark.get("last_hs", -9)) + 1, "the roll starts on the first frame after the 0.35 s flinch (%d frames, flinch to %d)" % [n, int(mark.get("last_hs", -9)) - 20])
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
		combat.fight_active = false              # free roam: the controller's own roll (a landing roll), not the dodge
		mark["shots2"] = dir.shots
		player.dodge_roll(Vector3(1.0, 0.0, 0.0), 0.5, 4.0)
	if t == 102:
		_check(player.move_state == "LAND_ROLL" and combat.state != PlayerCombat.St.DODGE, "test setup: a landing roll, not the combat's (%s)" % player.move_state)
		dir.fire_override = true
	if t == 105:
		_check(player.move_state == "LAND_ROLL" and dir.shots == int(mark["shots2"]) + 1, "a landing roll outside a fight keeps the trigger (%d shot)" % (dir.shots - int(mark["shots2"])))
		dir.fire_override = false
	if t == 130:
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
		_next("d_window")


# ---------------------------------------------------------------------------
# D: the counter window and its cue
# ---------------------------------------------------------------------------
## One light attack per round: the cue, and a block pressed `mark["press_at"]` seconds before the impact.
## Rounds: Thường 0.27 s (perfect), Thường 0.37 s (too early: a plain block, and no cue: the held press cannot counter),
## Dễ 0.37 s (perfect).
func _d_window(t: int) -> void:
	if t == 1:
		_check(is_equal_approx(CombatData.perfect_block_s(), 0.3) and is_equal_approx(CombatData.BLOCK_REARM_S, 0.3), "Thường: the counter window is 0.3 s, re-arm 0.3 s")
		Difficulty.set_easy(true)
		_check(is_equal_approx(CombatData.perfect_block_s(), 0.4), "Dễ: the counter window is 0.4 s")
		Difficulty.set_easy(false)
		_check(ImpactAudio.is_cue("counter_tick") and ImpactAudio.synth("counter_tick").get_length() < 0.15, "the counter tick is a short synthesized cue")
		combat.fight_active = true
		mark["round"] = 0
		mark["rt"] = t
	var rounds: Array = [[false, 0.27, "perfect", true], [false, 0.37, "blocked", false], [true, 0.37, "perfect", true]]
	var ri: int = int(mark["round"])
	if ri >= rounds.size():
		Difficulty.set_easy(false)
		combat.block_override = null
		_next("d_two")
		return
	var rd: Array = rounds[ri]
	var k: int = t - int(mark["rt"])
	if k == 1:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -1.2))
		Difficulty.set_easy(bool(rd[0]))
		combat.block_override = false
		for key: String in ["cue_at", "pressed", "done", "n", "ticks", "cues", "lied"]:
			mark.erase(key)
	if k == 40:
		_check(e.st == MeleeEnemy.St.HOLD and combat.cue_enemy == null and not e.cue_on and is_inf(e.light_eta()), "round %d: no attack, no cue" % ri)
		mark["n"] = e.results.size()
		mark["ticks"] = combat.cue_ticks
		mark["cues"] = combat.cues.count("counter_tick")
		e.force_attack("light")
	if k > 40 and not mark.has("done"):
		var eta: float = e.light_eta()
		var win: float = CombatData.perfect_block_s()
		if combat.cue_enemy == e and not bool(rd[3]):
			mark["lied"] = eta
		if not mark.has("cue_at") and bool(rd[3]):
			if combat.cue_enemy == e:
				mark["cue_at"] = eta
				_check(eta <= win + 1e-4 and eta > win - 1.5 / 60.0, "round %d: the cue lands as the %.1f s window opens (%.3f s to the hit)" % [ri, win, eta])
				_check(e.cue_on and combat.cue_ticks == int(mark["ticks"]) + 1, "... the attacker glows gold, one tick")
			else:
				_check(eta > win - 1.5 / 60.0 or is_inf(eta), "round %d: no cue before the window (%.3f s to the hit)" % [ri, eta])
		if ri == 0 and not mark.has("key") and combat.hud.cue_shown and combat.hud.cue_ring_r > 0.0:
			mark["key"] = true                   # the player stands between the camera and the attacker (review item 13)
			var cam: Camera3D = player.get_viewport().get_camera_3d()
			var ph: Vector2 = cam.unproject_position(player.global_position + Vector3(0.0, CombatHUD.RING_Y, 0.0))
			var ra: Vector2 = cam.unproject_position(e.global_position + Vector3(0.0, CombatHUD.RING_Y, 0.0))
			var pr: float = (cam.unproject_position(player.global_position + Vector3(0.0, CombatHUD.RING_Y, 0.0) + cam.global_transform.basis.x * 0.3) - ph).length()
			var key: Vector2 = combat.hud.cue_key_at
			_check(absf(ra.x - ph.x) < pr, "test setup: the attacker's ring is over the player's head on screen (%.0f px apart)" % absf(ra.x - ph.x))
			_check((key - ph).length() >= pr + CombatHUD.KEY_GAP - 0.5 and (key - ra).length() <= 2.0 * (combat.hud.cue_ring_r + CombatHUD.KEY_GAP + pr), "the [Q] stands beside the gold ring, clear of the player's head (%.0f px from it, head %.0f px; %.0f px from the ring)" % [(key - ph).length(), pr, (key - ra).length()])
		if not mark.has("pressed") and eta <= float(rd[1]) + 1e-4:
			mark["pressed"] = true
			combat.block_override = true
		if e.results.size() > int(mark["n"]):
			mark["done"] = k
			_check(e.results.back() == String(rd[2]), "round %d (%s, block pressed %.2f s before the hit): %s (got %s)" % [ri, "Dễ" if bool(rd[0]) else "Thường", float(rd[1]), String(rd[2]), e.results.back()])
			_check(mark.has("cue_at") == bool(rd[3]) and not mark.has("lied"), "round %d: %s (%s)" % [ri, "the cue showed before the hit" if bool(rd[3]) else "no cue: [Q] held from 0.37 s cannot counter", str(mark.get("lied", ""))])
			if ri == 0:
				_check(mark.has("key"), "round 0: the HUD drew the gold ring on screen and placed its [Q]")
			_check(is_equal_approx(combat.hp, 100.0), "no damage")
	if mark.has("done") and k == int(mark["done"]) + 3:
		_check(combat.cue_enemy == null and not e.cue_on, "round %d: the cue goes off when the hit has resolved" % ri)
		_check(combat.cue_ticks == int(mark["ticks"]) + (1 if bool(rd[3]) else 0), "%s for the whole attack (%d)" % ["one tick" if bool(rd[3]) else "no tick", combat.cue_ticks - int(mark["ticks"])])
		combat.block_override = false
	if mark.has("done") and k == int(mark["done"]) + 90:
		mark["round"] = ri + 1
		mark["rt"] = t
	if k == 400:
		_check(false, "round %d never resolved (%s)" % [ri, str(mark)])
		mark["round"] = rounds.size()


## Two attackers 0.1 s apart, no block: the first to land is gold; its hit's flinch covers the second one's window, and
## a [Q] press cannot block in a flinch, so the second is never gold (review item 2: the cue never lies); never both.
func _d_two(t: int) -> void:
	if t == 1:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -1.2))
		e3 = _enemy("clone", Vector3(1.2, 0.0, 0.0), {"hp": 9000.0, "stagger_max": 9999.0})
		combat.block_override = false
		combat.god = true
	if t == 40:
		mark["ticks"] = combat.cue_ticks
		mark["order"] = []
		mark["both"] = false
		mark["rings"] = 0
		mark["fl"] = 0
		e.force_attack("light")
	if t == 46:
		e3.force_attack("light")
	if t > 40 and t < 120:
		var order: Array = mark["order"]
		var cur: String = "e" if combat.cue_enemy == e else ("e3" if combat.cue_enemy == e3 else "")
		if cur != "" and (order.is_empty() or String(order.back()) != cur):
			order.append(cur)
		if e.cue_on and e3.cue_on:
			mark["both"] = true
		if combat.state == PlayerCombat.St.HITSTUN and e3.light_eta() <= CombatData.perfect_block_s():
			mark["fl"] = int(mark["fl"]) + 1
			_check(combat.cue_enemy != e3 and not e3.cue_on, "in the flinch the second attacker is not gold (%.3f s to its hit)" % e3.light_eta())
		if combat.cue_enemy == e and e3.incoming() == 1:
			mark["rings"] = maxi(int(mark["rings"]), combat.hud.light_rings)
			if combat.hud.light_ring_r > 0.0:
				mark["amber_r"] = combat.hud.light_ring_r
			_check(not e3.cue_on, "the later attacker is not gold while the first still is")
	if t == 120:
		_check(mark["order"] == ["e"] and int(mark["fl"]) >= 3, "two attackers, no block: the cue is on the first only; the second lands in the flinch (%s, %d frames)" % [str(mark["order"]), int(mark["fl"])])
		_check(not bool(mark["both"]) and combat.cue_ticks == int(mark["ticks"]) + 1, "never two gold attackers; one tick (%d)" % (combat.cue_ticks - int(mark["ticks"])))
		_check(int(mark["rings"]) == 1 and combat.hud.visible, "the HUD rings the other light attack in amber meanwhile (%d)" % int(mark["rings"]))
		var cam: Camera3D = player.get_viewport().get_camera_3d()
		var far3: Vector3 = cam.global_position - cam.global_transform.basis.z * 25.0
		var far_r: float = CombatHUD.ring_px(cam, far3, cam.unproject_position(far3), CombatHUD.LIGHT_RING_M, CombatHUD.LIGHT_RING_MIN)
		_check(float(mark.get("amber_r", 0.0)) >= CombatHUD.LIGHT_RING_MIN and is_equal_approx(far_r, CombatHUD.LIGHT_RING_MIN) and CombatHUD.CUE_RING_MIN > CombatHUD.LIGHT_RING_MIN and CombatHUD.CUE_RING_M > CombatHUD.LIGHT_RING_M, "the amber ring is at least %.0f px (%.1f px here, %.1f px at 25 m); the gold one is always the bigger" % [CombatHUD.LIGHT_RING_MIN, float(mark.get("amber_r", 0.0)), far_r])
		_check(combat.cue_enemy == null and not e.cue_on and not e3.cue_on, "no cue left when both have resolved")
		combat.god = false
		_next("d_double")


## Two attackers 0.05 s apart, [Q] pressed and held 0.2 s before the first hit: both are countered, and the cue goes from
## the first to the second (the held press still covers the second hit).
func _d_double(t: int) -> void:
	if t == 1:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -1.2))
		_place(e3, Vector3(1.2, 0.0, 0.0))
		combat.block_override = false
	if t == 60:
		_check(e.st == MeleeEnemy.St.HOLD and e3.st == MeleeEnemy.St.HOLD, "test setup: both stand in guard (%s, %s)" % [e.state_name(), e3.state_name()])
		mark["n"] = e.results.size()
		mark["n3"] = e3.results.size()
		mark["ticks"] = combat.cue_ticks
		mark["order"] = []
		mark["both"] = false
		e.force_attack("light")
	if t == 63:
		e3.force_attack("light")
	if t > 60 and t < 140 and mark.has("order"):
		var order: Array = mark["order"]
		var cur: String = "e" if combat.cue_enemy == e else ("e3" if combat.cue_enemy == e3 else "")
		if cur != "" and (order.is_empty() or String(order.back()) != cur):
			order.append(cur)
		if e.cue_on and e3.cue_on:
			mark["both"] = true
	if t > 60 and not mark.has("pressed") and e.light_eta() <= 0.2:
		mark["pressed"] = true
		combat.block_override = true
	if not mark.has("done") and mark.has("n") and e.results.size() > int(mark["n"]) and e3.results.size() > int(mark["n3"]):
		mark["done"] = t
		_check(e.results.back() == "perfect", "the first attacker is countered (%s)" % e.results.back())
		_check(e3.results.back() == "perfect", "the second, 0.05 s later, inside the counter-strike with [Q] still held: countered too (%s)" % e3.results.back())
		_check(is_equal_approx(combat.hp, 100.0), "no damage from either (%.1f)" % combat.hp)
	if t == 200:
		_check(mark.has("done"), "both attacks resolved")
		_check(mark["order"] == ["e", "e3"] and not bool(mark["both"]) and combat.cue_ticks == int(mark["ticks"]) + 2, "[Q] held: the cue is on the first, then on the second, never both, one tick each (%s, %d)" % [str(mark["order"]), combat.cue_ticks - int(mark["ticks"])])
		combat.block_override = null
		combat.remove_enemy(e3)
		sibs.erase(e3)
		e3.queue_free()
		_next("d_gate")


## Review item 2: the cue shows only while a [Q] press would counter. One light attack per round (0.45 s from its start
## to the hit), the player in god mode, [Q] pressed where the round says; the hit's result shows whether it countered.
## The jab keeps its timing but whiffs (reach cut for the test: a jab that lands staggers the attacker and cancels its punch).
##   flinch    the player is hit 0.25 s before the attack lands: no cue in the flinch; [Q] pressed in it: "hit".
##   swing     a jab started 0.2 s before the hit (its cancel point, 0.24 s, comes after the hit): no cue; [Q]: "hit".
##   swing_ok  a jab started with the attack (its cancel point 0.21 s before the hit): the cue shows in the swing; [Q]
##             pressed 0.25 s before the hit: "perfect".
##   held      [Q] held from before the attack: no cue at any time; "blocked".
##   rearm     [Q] let go as the attack starts: no cue until BLOCK_REARM_S has passed, then the cue; [Q] at it: "perfect".
func _d_gate(t: int) -> void:
	var rounds: Array = [["flinch", "hit"], ["swing", "hit"], ["swing_ok", "perfect"], ["held", "blocked"], ["rearm", "perfect"]]
	if t == 1:
		mark.clear()
		mark["round"] = 0
		mark["rt"] = t
		combat.fight_active = true
	var ri: int = int(mark["round"])
	if ri >= rounds.size():
		combat.god = false
		combat.block_override = null
		combat.light_moves = CombatData.LIGHT
		_next("d_edge")
		return
	var rn: String = String(rounds[ri][0])
	var k: int = t - int(mark["rt"])
	var win: float = CombatData.perfect_block_s()
	if k == 1:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -1.2))
		combat.god = true
		combat.block_override = rn == "held" or rn == "rearm"
		var jab: Dictionary = (CombatData.LIGHT[0] as Dictionary).duplicate()
		jab["reach"] = -1.0
		combat.light_moves = [jab]
		for key: String in ["n", "ticks", "lied", "pressed", "done", "seen", "cued", "hit_me", "jab"]:
			mark.erase(key)
	if k == 40:
		mark["n"] = e.results.size()
		mark["ticks"] = combat.cue_ticks
		mark["seen"] = 0
		if rn == "rearm":
			combat.block_override = false
		if rn == "swing_ok":
			combat.light_override = true
		e.force_attack("light")
	if k > 40 and not mark.has("done") and mark.has("n"):
		var eta: float = e.light_eta()
		var cued: bool = combat.cue_enemy == e
		if cued:
			mark["cued"] = true
		match rn:
			"flinch":
				if not mark.has("hit_me") and eta <= 0.25:
					mark["hit_me"] = true
					combat.receive_attack(e, {"damage": 5.0})
				elif mark.has("hit_me") and combat.state == PlayerCombat.St.HITSTUN and eta <= win:
					mark["seen"] = int(mark["seen"]) + 1
					if cued:
						mark["lied"] = eta
					if not mark.has("pressed"):
						mark["pressed"] = true
						combat.block_override = true
			"swing":
				if not mark.has("jab") and eta <= 0.2:
					mark["jab"] = true
					combat.light_override = true
				elif mark.has("jab") and combat.state == PlayerCombat.St.LIGHT and combat.state_t > 0.001 and eta <= win:   # (the cue is read one frame late)
					mark["seen"] = int(mark["seen"]) + 1
					if cued:
						mark["lied"] = eta
					if not mark.has("pressed"):
						mark["pressed"] = true
						combat.block_override = true
			"swing_ok":
				if combat.state == PlayerCombat.St.LIGHT and eta <= win and cued:
					mark["seen"] = int(mark["seen"]) + 1
				if not mark.has("pressed") and eta <= 0.25:
					mark["pressed"] = true
					combat.block_override = true
			"held":
				if eta <= win:
					mark["seen"] = int(mark["seen"]) + 1
					if cued:
						mark["lied"] = eta
			"rearm":
				var rearmed: bool = combat._t - combat._q_release_t >= CombatData.BLOCK_REARM_S
				if eta <= win and not rearmed:
					mark["seen"] = int(mark["seen"]) + 1
					if cued:
						mark["lied"] = eta
				if not mark.has("pressed") and cued:
					mark["pressed"] = true
					combat.block_override = true
		if e.results.size() > int(mark["n"]):
			mark["done"] = k
			var want: String = String(rounds[ri][1])
			_check(e.results.back() == want, "%s: [Q] gives %s (got %s)" % [rn, want, e.results.back()])
			_check(int(mark["seen"]) >= 3 and not mark.has("lied"), "%s: %s (%d frames%s)" % [rn, "the cue showed in the swing" if rn == "swing_ok" else "no cue while [Q] cannot counter", int(mark["seen"]), "" if not mark.has("lied") else ", gold at %.3f s" % float(mark["lied"])])
			if rn == "rearm" or rn == "swing_ok":
				_check(mark.has("cued") and combat.cue_ticks == int(mark["ticks"]) + 1, "%s: the cue showed once it was true, one tick (%d)" % [rn, combat.cue_ticks - int(mark["ticks"])])
	if mark.has("done") and k == int(mark["done"]) + 3:
		combat.block_override = false
	if mark.has("done") and k == int(mark["done"]) + 90:
		mark["round"] = ri + 1
		mark["rt"] = t
	if k == 400:
		_check(false, "%s never resolved (%s)" % [rn, str(mark)])
		mark["round"] = rounds.size()


## The cue enemy behind the camera: an amber edge marker before the window, gold (kind 3) inside it.
func _d_edge(t: int) -> void:
	if t == 1:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, 5.5))        # behind the camera (3.2 m behind the player)
	if t == 40:
		e.force_attack("light")
		mark["kinds"] = []
	if t > 40 and t < 90 and combat.hud.edge_markers == 1:
		var kinds: Array = mark["kinds"]
		var kd: int = combat.hud.edge_kind[0]
		if kinds.is_empty() or int(kinds.back()) != kd:
			kinds.append(kd)
	if t == 90:
		_check(mark["kinds"] == [1, 3], "behind the camera: an amber edge marker, then the gold one as the window opens (%s)" % str(mark["kinds"]))
		combat.fight_active = false
		_next("d_pressure")


## Wave 7 balance: the enemy's own rolls. 2000 attack choices with heavy_chance 0.3: about 45 % heavies on Thường, 30 % on Dễ
## and for a boss; "heavy_mix" false keeps 30 %; the tempo factor is the fight's own when its stats carry one.
func _d_pressure(t: int) -> void:
	if t != 1:
		if t == 3:
			_next("e_aim")
		return
	var rows: Array = [[false, {}, 0.45], [true, {}, 0.3], [false, {"boss": true}, 0.3], [false, {"heavy_mix": false}, 0.3]]
	for row: Array in rows:
		Difficulty.set_easy(bool(row[0]))
		var n := MeleeEnemy.new()
		var st: Dictionary = {"heavy_chance": 0.3}
		st.merge(row[1])
		n.setup("clone", {"stats": st, "seed": 99, "ai": false})
		var heavies: int = 0
		for i: int in 2000:
			n._choose_attack()
			if n.attack_kind == "heavy":
				heavies += 1
		var share: float = float(heavies) / 2000.0
		_check(absf(share - float(row[2])) < 0.04, "%s %s: %.0f %% of the attacks are heavies (about %.0f %%)" % ["Dễ" if bool(row[0]) else "Thường", str(row[1]), share * 100.0, float(row[2]) * 100.0])
		_check(is_equal_approx(n._tempo_k(), 1.0 if bool(row[0]) else 0.8), "... and its time between attacks x%.1f" % n._tempo_k())
		n.free()
	Difficulty.set_easy(false)
	var own := MeleeEnemy.new()
	own.setup("clone", {"stats": {"tempo": 0.9}, "seed": 5, "ai": false})
	_check(is_equal_approx(own._tempo_k(), 0.9), "a fight's own tempo wins over the difficulty's")
	own.free()


# ---------------------------------------------------------------------------
# E: gun handling
# ---------------------------------------------------------------------------
## The mouse look under the aim zoom.
func _e_aim(t: int) -> void:
	if t != 1:
		if t == 5:
			_next("e_cover")
		return
	_reset_player()
	_place(e, Vector3(0.0, 0.0, -14.0))
	var want: float = tan(deg_to_rad(ThirdPersonController.AIM_FOV) * 0.5) / tan(deg_to_rad(CameraRules.FOOT_FOV) * 0.5)
	player.aim_blend = 0.0
	_check(is_equal_approx(player.aim_sens_k(), 1.0), "not aiming: the mouse look is unscaled")
	player.aim_blend = 1.0
	_check(absf(player.aim_sens_k() - want) < 0.001 and absf(want - 0.666) < 0.01, "full aim (FOV 50 against 70): the mouse look x%.3f" % player.aim_sens_k())
	player.aim_blend = 0.5
	_check(absf(player.aim_sens_k() - lerpf(1.0, want, 0.5)) < 0.001, "half way into the aim: half way between")
	player.aim_blend = 1.0
	player.yaw = 0.3 + 0.1
	player.pitch = -0.2 + 0.06
	player._scale_look(0.3, -0.2)
	_check(absf(player.yaw - (0.3 + 0.1 * want)) < 1e-4 and absf(player.pitch - (-0.2 + 0.06 * want)) < 1e-4, "the look change of one event is scaled (yaw %.4f, pitch %.4f)" % [player.yaw, player.pitch])
	# the real path: the same mouse motion event with and without the aim, through _unhandled_input
	var mode0: int = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := InputEventMouseMotion.new()
		mm.relative = Vector2(120.0, -40.0)
		player.yaw = 0.0
		player.pitch = 0.0
		player.aim_blend = 0.0
		player._unhandled_input(mm)
		var d0 := Vector2(player.yaw, player.pitch)
		player.yaw = 0.0
		player.pitch = 0.0
		player.aim_blend = 1.0
		player._unhandled_input(mm)
		var d1 := Vector2(player.yaw, player.pitch)
		_check(d0.length() > 0.05 and absf(d1.x / d0.x - want) < 0.001 and absf(d1.y / d0.y - want) < 0.001, "a mouse motion event turns the view x0.67 while aiming (%s against %s)" % [str(d1), str(d0)])
	else:
		print("  (the mouse cannot be captured headless: the event path of the aim scaling is not exercised)")
	Input.mouse_mode = mode0
	player.aim_blend = 0.0
	player.yaw = 0.0
	player.pitch = 0.0


## Taking cover slides to the slot.
func _e_cover(t: int) -> void:
	if t == 1:
		_reset_player()
		var map := CoverMap.new()
		map.add_marker(Vector3(1.2, 0.0, 0.0), Vector3(1.0, 0.0, 0.0), 1.0)
		var pc := PlayerCover.new()
		pc.name = "TestCover"
		arena.add_child(pc)
		pc.setup(player, map, dir, combat, {})
		mark["pc"] = pc
		mark["max_step"] = 0.0
		mark["prev"] = player.global_position
	if not mark.has("pc"):
		return
	var cov: PlayerCover = mark["pc"]
	if t == 10:
		_check(not cov.in_cover, "test setup: not in cover yet")
		cov.hold_override = true
	if t >= 10 and t <= 60:
		var p: Vector3 = player.global_position
		var step: float = Vector2(p.x - (mark["prev"] as Vector3).x, p.z - (mark["prev"] as Vector3).z).length()
		mark["max_step"] = maxf(float(mark["max_step"]), step)
		mark["prev"] = p
		if cov.in_cover and not mark.has("in"):
			mark["in"] = t
		if cov.in_cover and cov.slide_left > 0.0 and not mark.has("aim_ok"):
			var tp: Vector3 = cov.target_point()
			mark["aim_ok"] = true
			_check(Vector2(tp.x - 1.2, tp.z).length() < 0.01 and Vector2(p.x - 1.2, p.z).length() > 0.2, "during the slide enemy fire already aims at the slot (the old snap's balance is kept)")
		if mark.has("in") and not mark.has("there") and Vector2(p.x - 1.2, p.z).length() < 0.01:
			mark["there"] = t
	if t == 60:
		_check(mark.has("in") and mark.has("there") and mark.has("aim_ok"), "Ctrl held 1.2 m from a slot: in cover, on the slot (%s)" % str(mark))
		if mark.has("in") and mark.has("there"):
			var n: int = int(mark["there"]) - int(mark["in"])
			_check(n >= 6 and n <= 11, "the way to the slot takes about 0.15 s (%d frames)" % n)
		_check(float(mark["max_step"]) < 0.4 and float(mark["max_step"]) > 0.05, "a slide, not a jump: the longest step in one frame is %.2f m of the 1.2 m" % float(mark["max_step"]))
		_check(player.move_lock and cov.hidden(), "crouched in cover, walking locked")
		cov.hold_override = false
	if t == 64:
		_check(not cov.in_cover and not player.move_lock, "Ctrl released: out of cover")
		cov.queue_free()
		_next("f_strafe")


# ---------------------------------------------------------------------------
# F: legs
# ---------------------------------------------------------------------------
func _anim() -> String:
	var an: Node = CharacterBuilder.get_animator(player.model)
	var ap: AnimationPlayer = an.get("player") as AnimationPlayer if an else null
	return String(ap.current_animation) if ap else ""


func _param(key: String) -> float:
	var an: Node = CharacterBuilder.get_animator(player.model)
	return float((an.get("params") as Dictionary).get(key, 0.0)) if an else 0.0


## The legs: strafe / back clips while aiming or blocking, Walk for a Ctrl-walk, Run otherwise.
func _f_strafe(t: int) -> void:
	if t == 1:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -14.0))
		var an: Node = CharacterBuilder.get_animator(player.model)
		var ap: AnimationPlayer = an.get("player") as AnimationPlayer
		_check(ap.has_animation("Run_Left") and ap.has_animation("Run_Right") and ap.has_animation("Run_Back"), "the player's body has the three strafe clips")
		dir.equip(WeaponData.Slot.PISTOL)
		dir.fire_override = false
		dir.aim_override = true                  # the body faces the camera (yaw 0: -Z)
		player.input_override = Vector2(1.0, 0.0)
	if t == 40:
		_check(player.aiming and absf(_param("move_angle") - PI * 0.5) < 0.4 and _anim() == "Run_Right", "aiming, moving right: Run_Right (%s, angle %.2f)" % [_anim(), _param("move_angle")])
		player.input_override = Vector2(-1.0, 0.0)
	if t == 80:
		_check(absf(_param("move_angle") + PI * 0.5) < 0.4 and _anim() == "Run_Left", "aiming, moving left: Run_Left (%s, angle %.2f)" % [_anim(), _param("move_angle")])
		player.input_override = Vector2(0.0, 1.0)
	if t == 120:
		_check(absf(absf(_param("move_angle")) - PI) < 0.4 and _anim() == "Run_Back", "aiming, backing up: Run_Back (%s, angle %.2f)" % [_anim(), _param("move_angle")])
		player.input_override = Vector2(0.0, -1.0)
	if t == 160:
		_check(absf(_param("move_angle")) < 0.4 and _anim() == "Run", "aiming, moving forward: the forward clip (%s)" % _anim())
		dir.aim_override = false
		dir.equip(WeaponData.Slot.UNARMED)
		player.input_override = Vector2(1.0, 0.0)
	if t == 200:
		_check(not player.aiming and is_zero_approx(_param("move_angle")) and _anim() == "Run", "not aiming, running right: the body turns that way, Run (%s)" % _anim())
		player.walk_override = true
	if t == 240:
		_check(absf(player.horizontal_speed - ThirdPersonController.WALK_SPEED) < 0.2 and _param("walk") > 0.5 and _anim() == "Walk", "a Ctrl-walk at 1.7 m/s plays Walk (%s, %.2f m/s)" % [_anim(), player.horizontal_speed])
		player.walk_override = false
		player.input_override = Vector2.ZERO
	if t == 260:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -2.0))       # a lock target in front
		combat.block_override = true
		player.input_override = Vector2(1.0, 0.0)
	if t == 300:
		_check(combat.blocking and player.strafe_facing and _anim() == "Run_Right", "blocking toward the lock target, stepping right: Run_Right (%s, angle %.2f)" % [_anim(), _param("move_angle")])
		combat.block_override = null
		player.input_override = null
	if t == 305:
		_check(not player.strafe_facing, "guard down: the legs follow the way again")
		dir.fire_override = null
		dir.aim_override = null
		_finish()


func _finish() -> void:
	Engine.time_scale = 1.0
	Difficulty.set_easy(false)
	if fails.is_empty():
		print("✅ SUCCESS: INPUT RULES (Space never hops in a fight, the kept roll, clicks kept through a roll and a flinch, the roll with a gun, the counter window and its gold cue, aim sensitivity, the cover slide, strafe clips)")
		quit(0)
	else:
		print("❌ FAILED: %d issues" % fails.size())
		quit(1)
