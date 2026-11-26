# File: res://tests/test_fight_reach.gd
# Headless test of Wave 8 stream fight task 6 (spec 16.6: reach, getting up, a second block key), on a real
# ThirdPersonController + PlayerCombat + MeleeEnemy (ai off) on a flat floor:
#   A  dash-in: the opener at a locked enemy 4 m off slides in (12 m/s, at most 0.2 s), its hit frame comes that much
#      later and lands; no slide past him; 4 m in all at most; an enemy in reach or out by less than 0.9 m gets no dash; one
#      whose red flash is on gets none either; a hit 0.05 s into a dash stops it (no 12 m/s slide: under 0.5 m after);
#   B  tech roll: a heavy knock-down, [Space] pressed early is kept and rolls the player up at 0.5 s on the floor (the dodge
#      roll, its i-frames), up well before the 2.4 s of lying and getting up; without a press the "[Space] lăn dậy" popup
#      shows once when the roll opens; a fall from height keeps the whole time (no tech);
#   C  the block keys: [Q] always; [F] only in a melee fight with empty hands (then the press is swallowed, so the bike's
#      refusal hint does not flash per press); the sword QTE's parry takes [F] too.
# Counts physics frames (Engine.max_fps = 60).
# Run:  godot --headless --path . --script tests/test_fight_reach.gd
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
var dir: WeaponDirector
var targets: Array = []
var sibs: Array = []
var e: MeleeEnemy
var mark: Dictionary = {}
var probe: KeyProbe


## Counts the [F] presses that reach _unhandled_input (FreeRoam's bike key lives there).
class KeyProbe:
	extends Node
	var f_presses: int = 0

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_F and (event as InputEventKey).pressed:
			f_presses += 1


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  x ", msg)
	else:
		print("  ok ", msg)
	return ok


func _initialize() -> void:
	Engine.max_fps = 60
	CharacterBuilder.ps2 = true
	CharacterBuilder.toon = false
	CharacterBuilder.head_scale_default = 1.0
	Difficulty.set_easy(false)
	print("--- TEST FIGHT REACH (Wave 8, spec 16.6) ---")
	_check(is_equal_approx(CombatData.DASH_GAP_M, 0.9) and is_equal_approx(CombatData.DASH_SPEED, 12.0) and is_equal_approx(CombatData.DASH_MAX_S, 0.2)
		and is_equal_approx(CombatData.DASH_TOTAL_M, 4.0) and is_equal_approx(ThirdPersonController.TECH_AFTER_S, 0.5), "the spec numbers: gap 0.9 m, 12 m/s, 0.2 s, 4 m, the tech after 0.5 s")
	_check(CombatData.T_CONTROLS.contains("[F]") and SwordData.T_CONTROLS.contains("[F]") and CombatData.T_CONTROLS_PROP.contains("[F]"), "the fight hints name [F]")
	physics_frame.connect(_on_physics)


func _next(p: String) -> void:
	phase = p
	t0 = frames
	mark.clear()
	print("  [phase] ", p)


func _enemy(at: Vector3) -> MeleeEnemy:
	var n := MeleeEnemy.new()
	n.name = "Reach%d" % sibs.size()
	n.setup("clone", {"stats": {"block_chance": 0.0, "dodge_chance": 0.0, "hp": 9000.0, "stagger_max": 9999.0}, "seed": 7 + sibs.size(), "ai": false, "label": "Thử"})
	n.top_level = true
	n.position = at
	arena.add_child(n)
	n.bind(combat, null, sibs, combat.fx)
	sibs.append(n)
	combat.add_enemy(n)
	_place(n, at)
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
	player.input_override = null
	combat.revive()
	combat.block_override = null
	combat._dodge_cd = 0.0


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _on_physics() -> void:
	frames += 1
	if not started:
		started = true
		arena = Node3D.new()
		arena.name = "Arena"
		root.add_child(arena)
		World.floor_box(arena, 400.0)
		player = World.player(arena, Vector3.ZERO, 0.0)
		combat = PlayerCombat.new()
		combat.name = "Combat"
		arena.add_child(combat)
		dir = World.director(arena, player, targets)
		combat.setup({"player": player, "weapons": dir})
		probe = KeyProbe.new()
		probe.name = "KeyProbe"
		root.add_child(probe)
		e = _enemy(Vector3(0.0, 0.0, -4.0))
		combat.fight_active = true
		_next("a_dash")
		return
	var t: int = frames - t0
	if frames == 4000:
		_check(false, "watchdog: stuck in phase %s (%s)" % [phase, str(mark)])
		_finish()
		return
	match phase:
		"a_dash":
			_a_dash(t)
		"a_near":
			_a_near(t)
		"a_flash":
			_a_flash(t)
		"a_hit":
			_a_hit(t)
		"b_tech":
			_b_tech(t)
		"b_popup":
			_b_popup(t)
		"b_fall":
			_b_fall(t)
		"c_keys":
			_c_keys(t)


# ---------------------------------------------------------------------------
# A: the dash-in
# ---------------------------------------------------------------------------
func _a_dash(t: int) -> void:
	if t == 1:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -4.0))
	elif t == 20:
		mark["hp"] = e.hp
		mark["d0"] = combat.dashes
		mark["from"] = player.global_position
		combat.light_override = true
	elif t == 22:
		_check(combat.state == PlayerCombat.St.LIGHT and combat.dashes == int(mark["d0"]) + 1 and combat.dash_left > 0.0 and is_zero_approx(combat.state_t),
			"A: the opener at a locked enemy 4 m off dashes in, the move's clock waiting (dash %.2f s)" % combat.dash_left)
		_check(combat.dash_left <= CombatData.DASH_MAX_S + 1e-4, "A: at most 0.2 s of dash")
	elif t > 20 and t < 60:
		mark["min_d"] = minf(float(mark.get("min_d", 99.0)), _flat(player.global_position, e.global_position))
		if not mark.has("hit_t") and e.hp < float(mark["hp"]):
			mark["hit_t"] = t - 20
	elif t == 60:
		var ht: int = int(mark.get("hit_t", -1))
		var no_dash_hit: int = int(round(float(CombatData.LIGHT[0]["hit"]) * 60.0))
		_check(ht > 0, "A: the jab lands after the dash (it would whiff from 4 m: the lunge alone covers 1.2 m)")
		_check(ht >= no_dash_hit + 8 and ht <= no_dash_hit + 16, "A: its hit frame comes the dash time later (%d frames, %d without a dash)" % [ht, no_dash_hit])
		var travel: float = _flat(player.global_position, mark["from"])
		_check(travel <= CombatData.DASH_TOTAL_M + 0.05 and float(mark["min_d"]) > 0.6, "A: no slide past him, 4 m at most (moved %.2f m, closest %.2f m)" % [travel, float(mark["min_d"])])
		_next("a_near")


func _a_near(t: int) -> void:
	if t == 1:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -2.2))      # out of the jab's 1.5 m reach by 0.7 m: under the 0.9 m gap
	elif t == 40:
		mark["d0"] = combat.dashes
		mark["hp"] = e.hp
		combat.light_override = true
	elif t == 42:
		_check(combat.state == PlayerCombat.St.LIGHT and combat.dashes == int(mark["d0"]) and is_zero_approx(combat.dash_left), "A: out of reach by less than 0.9 m: the old lunge, no dash")
	elif t == 70:
		_check(e.hp < float(mark["hp"]), "A: the lunge still lands it")
		_next("a_flash")


func _a_flash(t: int) -> void:
	if t == 1:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -4.0))
	elif t == 40:
		e._set_flash(true)                    # a telegraphed heavy is coming: never dash into it
		mark["d0"] = combat.dashes
		combat.light_override = true
	elif t == 42:
		_check(combat.state == PlayerCombat.St.LIGHT and combat.dashes == int(mark["d0"]) and is_zero_approx(combat.dash_left), "A: no dash at an enemy whose red flash is on")
	elif t == 70:
		e._set_flash(false)
		_next("a_hit")


## Fix round (review S2): hit 0.05 s into the dash: the dash and its velocity stop (the light hit's own 2.5 m/s push stays).
func _a_hit(t: int) -> void:
	if t == 1:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -4.0))
	elif t == 40:
		mark["d0"] = combat.dashes
		combat.light_override = true
	elif t > 40 and t < 50 and not mark.has("dash_f") and combat.dash_left > 0.0:
		mark["dash_f"] = t
	elif mark.has("dash_f") and not mark.has("hit_at") and t == int(mark["dash_f"]) + 3:
		mark["hit_at"] = player.global_position
		mark["r"] = combat.receive_attack(e, {"damage": 5.0, "heavy": false})
		_check(String(mark["r"]) == "hit" and is_zero_approx(combat.dash_left), "A: a hit 0.05 s into the dash lands and ends it (%s, %.2f s left)" % [str(mark["r"]), combat.dash_left])
	elif t == 90:
		_check(combat.dashes == int(mark["d0"]) + 1 and mark.has("hit_at"), "A: the hit-in-dash case ran (dash %s)" % str(mark.has("dash_f")))
		if mark.has("hit_at"):
			var moved: float = _flat(player.global_position, mark["hit_at"])
			_check(moved < 0.5, "A: no slide after a hit in the dash (moved %.2f m)" % moved)
		combat.revive()
		_next("b_tech")


# ---------------------------------------------------------------------------
# B: the tech roll
# ---------------------------------------------------------------------------
func _b_tech(t: int) -> void:
	if t == 1:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -1.5))
	elif t == 30:
		mark["techs"] = combat.techs
		mark["p0"] = combat.hud.popups
		var r: String = combat.receive_attack(e, {"damage": 10.0, "heavy": true})
		_check(r == "hit" and player.is_knocked_down() and combat.state == PlayerCombat.St.HITSTUN, "B: a heavy hit knocks the player down (%s)" % r)
		mark["down_f"] = frames
	elif t == 48:                            # 0.3 s on the floor: too early, the press is kept
		_check(not player.can_tech(), "B: no tech roll in the first 0.5 s")
		_check(combat.try_dodge() and combat.techs == int(mark["techs"]), "B: [Space] at 0.3 s is kept (no hop, no roll yet)")
	elif t > 48 and t < 200 and not mark.has("tech_f") and combat.techs > int(mark["techs"]):
		mark["tech_f"] = frames
		_check(combat.state == PlayerCombat.St.DODGE and player.move_state == "LAND_ROLL" and combat.invuln_left > 0.0, "B: the kept press rolls the player up (the dodge roll, its i-frames)")
	elif t > 48 and t < 200 and mark.has("tech_f") and not mark.has("up_f") and player.move_state == "GROUND" and combat.state == PlayerCombat.St.IDLE:
		mark["up_f"] = frames
	elif t == 200:
		var tf: int = int(mark.get("tech_f", -1)) - int(mark["down_f"])
		var uf: int = int(mark.get("up_f", -1)) - int(mark["down_f"])
		_check(tf >= 29 and tf <= 33, "B: the roll starts at 0.5 s on the floor (%d frames)" % tf)
		_check(uf > 0 and uf < 75, "B: standing and free to act after %.2f s (lying and getting up: %.1f s)" % [float(uf) / 60.0, ThirdPersonController.SPLAT_TIME + ThirdPersonController.GETUP_TIME])
		_check(combat.hud.popups == int(mark["p0"]), "B: no \"%s\" popup for a press already kept" % CombatData.T_TECH)
		_next("b_popup")


func _b_popup(t: int) -> void:
	if t == 1:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -1.5))
	elif t == 40:
		mark["p0"] = combat.hud.popups
		mark["techs"] = combat.techs
		combat.receive_attack(e, {"damage": 10.0, "heavy": true})
	elif t == 73:
		_check(combat.hud.popups == int(mark["p0"]) + 1 and combat.hud.popup_text == CombatData.T_TECH, "B: no press: \"%s\" shows when the roll opens (%s)" % [CombatData.T_TECH, combat.hud.popup_text])
	elif t == 80:
		_check(combat.hud.popups == int(mark["p0"]) + 1, "B: once per knock-down")
		_check(combat.try_dodge() and combat.techs == int(mark["techs"]) + 1 and combat.state == PlayerCombat.St.DODGE, "B: [Space] at 0.67 s techs at once")
	elif t == 130:
		_check(not player.is_knocked_down() and combat.state == PlayerCombat.St.IDLE, "B: up again")
		_next("b_fall")


func _b_fall(t: int) -> void:
	if t == 1:
		combat.fight_active = false
		_reset_player(Vector3(60.0, 16.0, 0.0))
		mark["techs"] = combat.techs
	elif t > 1 and not mark.has("land_f") and player.move_state == "SPLAT":
		mark["land_f"] = frames
	elif mark.has("land_f") and frames - int(mark["land_f"]) == 45:
		_check(not player.can_tech(), "B: a fall from height: no tech roll (0.75 s on the floor)")
		combat.try_dodge()
		_check(combat.techs == int(mark["techs"]) and player.move_state == "SPLAT", "B: [Space] does not get the player up from a fall")
	elif mark.has("land_f") and frames - int(mark["land_f"]) == 120:
		_check(player.move_state == "SPLAT", "B: a fall keeps the whole time down (still down at 2.0 s)")
		combat.fight_active = true
		_next("c_keys")
	elif t == 400:
		_check(false, "B: test setup: the 16 m fall ends in a SPLAT (state %s)" % player.move_state)
		combat.fight_active = true
		_next("c_keys")


# ---------------------------------------------------------------------------
# C: the block keys
# ---------------------------------------------------------------------------
func _c_keys(t: int) -> void:
	if t == 1:
		_reset_player()
		_place(e, Vector3(0.0, 0.0, -3.0))
	elif t == 20:
		_check(combat.f_blocks(), "C: a melee fight with empty hands: [F] blocks")
		mark["f0"] = probe.f_presses
		_key(KEY_F, true)
	elif t == 22:
		_check(combat._block_keys() and combat.blocking, "C: [F] held in a melee fight: the guard is up")
		_check(probe.f_presses == int(mark["f0"]), "C: the press is swallowed there (the bike key never sees it)")
		_key(KEY_F, false)
	elif t == 24:
		_check(not combat.blocking, "C: [F] released: the guard drops")
		combat.fight_active = false
		mark["f1"] = probe.f_presses
		_key(KEY_F, true)
	elif t == 26:
		_check(not combat._block_keys() and probe.f_presses == int(mark["f1"]) + 1, "C: outside a fight [F] is not a block key and reaches the rest of the game (the bike)")
		_key(KEY_F, false)
		combat.fight_active = true
		dir.equip(WeaponData.Slot.PISTOL)
	elif t == 30:
		_check(not combat.f_blocks(), "C: a weapon in the hand: [F] keeps its other uses (the Day 3 forklift)")
		dir.equip(WeaponData.Slot.UNARMED)
		_key(KEY_Q, true)
	elif t == 32:
		_check(combat._block_keys(), "C: [Q] still blocks")
		_key(KEY_Q, false)
		var q := SwordQTE.new()
		q.manual = true
		root.add_child(q)
		mark["qte"] = q
	elif t == 34:
		var q2: SwordQTE = mark["qte"]
		q2.start(SwordQTE.PROMPTS, 0.9)
		combat.fight_active = false            # nothing swallows [F] here: the QTE's own key map (in a duel: test_katana_qte)
		_key(KEY_F, true)                      # fix round S1: a real event through the tree, not a direct _unhandled_input call
		_key(KEY_F, false)
		_check(q2.index == 1 and q2.results.size() == 1 and q2.results[0] == "hit", "C: the sword QTE's [Q] GẠT takes [F] too (index %d, %s)" % [q2.index, str(q2.results)])
		combat.fight_active = true
		q2.queue_free()
		_finish()


func _finish() -> void:
	physics_frame.disconnect(_on_physics)
	if probe and is_instance_valid(probe):
		probe.free()
	if arena and is_instance_valid(arena):
		arena.free()
	if fails.is_empty():
		print("SUCCESS: FIGHT REACH (dash-in, tech roll, a fall keeps its time, the [F] and fourth-button block keys)")
	else:
		print("FAILED: %d issues" % fails.size())
		for f: String in fails:
			print("  - ", f)
	quit(0 if fails.is_empty() else 1)
