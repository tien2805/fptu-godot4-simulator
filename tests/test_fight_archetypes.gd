# File: res://tests/test_fight_archetypes.gd
# Wave 10 stream fight2 (plan docs/superpowers/plans/2026-11-26-w10-fight2.md task 6): the three new melee archetypes.
#   armed:   a stool in his right hand; with the AI on every attack is the red telegraph and an unblockable swing from
#            about 2 m (the guard does not stop it); dazed he drops it: on the floor, one of the fight's props, the player
#            picks it up; he fights on unarmed (reach 1.3, not always heavy); a retry frees the dropped stool and he comes
#            back with his own; thrown, he drops it too;
#   brute:   bigger; a jab or an elbow (through the real combat) hurts but does not stagger him (a clone does); the kick,
#            a counter and a throw do; his knock-out tumble keeps his size;
#   thrower: the slipper flies 0.6 s (incoming 1, never the gold counter cue) and hits within 0.8 m where it lands; the
#            guard stops it (even pressed just before it lands: no perfect counter), the roll dodges it, the kick sends it
#            back and it hits him ("TRẢ DÉP!"); with the AI on he backs off to about 6 m and lobs from there, under 2 m he
#            does not; knocked out, a slipper on its way is gone.
#   frame:   five foes with the AI on, the three archetypes beside two clones, then five clones: the physics frame time
#            printed (FRAME lines; the gate is test_combat_perf).
# Run:  bash tools/gdtest.sh tests/test_fight_archetypes.gd
extends SceneTree

const World: Script = preload("res://tests/support/mayhem_world.gd")

var fails: Array[String] = []
var arena: Node3D
var player: ThirdPersonController
var combat: PlayerCombat
var sibs: Array = []
var _seen_popup: String = ""


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("  x ", msg)
	else:
		print("  ok ", msg)


func _initialize() -> void:
	Engine.max_fps = 60
	print("--- TEST FIGHT ARCHETYPES ---")
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await physics_frame


func _enemy(arch: String, at: Vector3, stats: Dictionary = {}, ai: bool = false) -> MeleeEnemy:
	var st: Dictionary = {"block_chance": 0.0, "dodge_chance": 0.0}
	for k: String in stats.keys():
		st[k] = stats[k]
	var n := MeleeEnemy.new()
	n.name = "Arch%s%d" % [arch, sibs.size()]
	n.setup(arch, {"stats": st, "seed": 21 + sibs.size(), "ai": ai})
	n.top_level = true
	n.position = at
	arena.add_child(n)
	var to: Vector3 = player.global_position - at
	n.set_yaw(atan2(-to.x, -to.z))
	n.bind(combat, null, sibs, combat.fx)
	sibs.append(n)
	combat.add_enemy(n)
	return n


func _drop(n: MeleeEnemy) -> void:
	if n and is_instance_valid(n):
		combat.remove_enemy(n)
		sibs.erase(n)
		n.queue_free()


func _reset_player(at: Vector3 = Vector3.ZERO) -> void:
	player.teleport(at, 0.0)
	player.pitch = 0.0
	combat.revive()
	combat.block_override = null


static func _plain(s: String) -> bool:
	for i: int in s.length():
		var c: int = s.unicode_at(i)
		if c > 0x2000 or (c < 0x80 and not (char(c) in " ,.:-[]!0123456789") and not ((c >= 65 and c <= 90) or (c >= 97 and c <= 122))):
			return false
	return true


func _info(kind: String, dmg: float, stagger: float, breaks: bool = false) -> Dictionary:
	return {"kind": kind, "dmg": dmg, "stagger": stagger, "push": 0.2, "breaks_block": breaks, "from": player.global_position}


func _run() -> void:
	await _frames(1)
	arena = Node3D.new()
	arena.name = "Arena"
	root.add_child(arena)
	World.floor_box(arena)
	player = World.player(arena, Vector3.ZERO, 0.0)
	combat = PlayerCombat.new()
	combat.name = "Combat"
	arena.add_child(combat)
	combat.setup({"player": player})
	await _frames(2)
	_data()
	await _armed()
	await _brute()
	await _grab()
	await _grab_env()
	await _thrower()
	await _perf()
	_finish()


func _data() -> void:
	var A: Dictionary = CombatData.ARCHETYPES
	_check(A.has("armed") and A.has("brute") and A.has("thrower"), "the armed, brute and thrower archetypes exist")
	_check(is_equal_approx(float(A["armed"]["reach"]), 1.9) and bool(A["armed"]["always_heavy"]) and CombatData.TELEGRAPH_S >= 0.5,
		"armed: 1.9 m of reach, every swing a heavy behind the 0.5 s red telegraph")
	_check(is_equal_approx(float(A["brute"]["poise"]), 20.0), "brute: no stagger under 20 damage")
	var r: Dictionary = A["thrower"]["ranged"]
	_check(is_equal_approx(float(A["thrower"]["circle_r"]), 6.0) and is_equal_approx(float(r["fly"]), 0.6) and is_equal_approx(float(r["hit_r"]), 0.8),
		"thrower: keeps 6 m, a 0.6 s arc, hits within 0.8 m")
	_check(ImprovisedWeapon.KINDS.has("stool") and String(ImprovisedWeapon.KINDS["stool"]["name"]) == "Ghế đẩu", "the stool prop (Ghế đẩu)")
	_check(_plain(CombatData.T_KICK_BACK) and _plain(String(ImprovisedWeapon.KINDS["stool"]["name"])), "plain texts: '%s'" % CombatData.T_KICK_BACK)


# ---------------------------------------------------------------------------
func _armed() -> void:
	_reset_player()
	var fight := MeleeFight.new()
	fight.name = "ArmedFight"
	arena.add_child(fight)
	fight.setup({"player": player, "combat": combat, "force_unarmed": false, "seed": 3, "street_spots": false})
	fight.add_wave([{"archetype": "armed", "at": Vector3(0.0, 0.0, -2.6), "opts": {"ai": false,
		"stats": {"block_chance": 0.0, "dodge_chance": 0.0, "hp": 400.0, "stagger_max": 999.0, "cooldown": Vector2(0.3, 0.5), "think": Vector2(0.2, 0.4)}}}])
	fight.start()
	await _frames(3)
	var a: MeleeEnemy = fight.enemies[0]
	var st: ImprovisedWeapon = a.held
	_check(st != null and st.kind == "stool" and st.state == "held" and st.model.get_parent() is BoneAttachment3D, "the armed foe holds a stool in his right hand")
	_check(not combat.props.has(st) and combat.prop_target() == null, "his stool is not the player's to pick up")
	# the AI on: every attack red and unblockable, from about 2 m, through the guard
	a.ai = true
	a._to_idle_state()
	combat.block_override = true
	var windups: int = 0
	var tele: int = 0
	var raised: bool = false
	var dists: Array[float] = []
	var n0: int = a.attacks
	var last: int = a.attacks
	for i: int in 900:
		await physics_frame
		if a.st == MeleeEnemy.St.WINDUP:
			windups += 1
		if a.st == MeleeEnemy.St.TELEGRAPH:
			tele += 1
			raised = raised or is_equal_approx(st.swing_u, 0.2)
		if a.attacks != last:
			last = a.attacks
			dists.append(StoryMission.flat(a.global_position, player.global_position))
		combat.hp = maxf(combat.hp, 60.0)
		if a.attacks - n0 >= 3:
			break
	combat.block_override = null
	var res: Array = a.results.slice(a.results.size() - 3)
	_check(a.attacks - n0 >= 3 and windups == 0 and tele >= 3 * 25, "three attacks, every one the red telegraph, no light wind-up (%d attacks, %d telegraph frames)" % [a.attacks - n0, tele])
	_check(res == ["hit", "hit", "hit"], "the guard does not stop them (%s)" % str(res))
	_check(not dists.is_empty() and dists.min() > 1.5, "swung from farther than a clone stands (%s m)" % str(dists))
	_check(raised, "the stool goes up through the telegraph")
	a.ai = false
	a._to_idle_state()
	# dazed: he drops it, the fight adopts it, the player picks it up
	a.force_daze()
	await _frames(2)
	_check(a.held == null and a.drops == 1 and st.state == "ground" and st.can_pick() and st.get_parent() == fight, "dazed, he drops the stool on the floor (the fight's)")
	_check(fight.props.has(st) and combat.props.has(st), "it is one of the fight's props now")
	_check(is_equal_approx(float(a.stats["reach"]), 1.3) and not bool(a.stats["always_heavy"]), "unarmed now: reach 1.3, not always heavy")
	_check(StoryMission.flat(st.global_position, a.global_position) < 1.0, "it lies at his feet")
	player.teleport(st.global_position + Vector3(0.6, 0.0, 0.0), 0.0)
	await _frames(1)
	_check(combat.prop_target() == st, "in reach: the player can pick it up")
	combat._pick_prop(st)
	_check(combat.held_prop == st and st.state == "held" and st.holder == player, "picked up: in the player's hand")
	# a retry: the dropped stool goes, he comes back with his own
	fight.retry()
	await _frames(3)
	var a2: MeleeEnemy = fight.enemies[0]
	_check(combat.held_prop == null and not fight.props.has(st) and fight.props.is_empty(), "a retry takes the dropped stool away")
	_check(a2 != a and a2.held != null and a2.held.state == "held", "and he is back with a stool in hand")
	# thrown: he drops it too
	a2.force_stagger(1.0)
	await _frames(1)
	_check(a2.take_grab(combat) and a2.take_throw(Vector3(1.0, 0.0, 0.0), player.global_position) == "thrown", "test setup: grabbed and thrown")
	await _frames(2)
	_check(a2.held == null and a2.drops == 1 and fight.props.size() == 1, "thrown, he drops it as well")
	fight.stop()
	await _frames(2)
	_check(fight.props.is_empty() and combat.props.filter(func(p: Variant) -> bool: return is_instance_valid(p)).is_empty(), "stop() frees it")
	fight.queue_free()
	await _frames(2)


# ---------------------------------------------------------------------------
# Wave 11 (spec 16.7): the brute's grab
# ---------------------------------------------------------------------------
func _presses(n: int) -> void:
	for i: int in n:
		combat.light_override = true
		await _frames(3)


## The brute grabs now (forced); true when it holds the player.
func _grab_now(b: MeleeEnemy) -> bool:
	b.force_attack("grab")
	for i: int in 70:
		await physics_frame
		if combat.held_by == b:
			return true
	return false


func _grab() -> void:
	var A: Dictionary = CombatData.ARCHETYPES
	var who: Array[String] = []
	for k: String in A.keys():
		if float((A[k] as Dictionary).get("grab", 0.0)) > 0.0:
			who.append(k)
	_check(who == ["brute"], "only the brute grabs (%s)" % str(who))
	var easy0: bool = Difficulty.easy
	Difficulty.set_easy(true)
	_check(CombatData.grab_presses() == 6, "the mash: 6 presses on Dễ")
	Difficulty.set_easy(false)
	_check(CombatData.grab_presses() == 8, "8 on Thường")
	_check(_plain(CombatData.T_GRAB) and _plain((CombatData.T_GRAB_MASH % 8).replace("·", "")) and _plain(CombatData.T_GRAB_FREE), "plain texts: '%s'" % (CombatData.T_GRAB_MASH % 8))
	_reset_player()
	var b: MeleeEnemy = _enemy("brute", Vector3(0.0, 0.0, -1.3), {"hp": 400.0, "stagger_max": 999.0})
	var c: MeleeEnemy = _enemy("clone", Vector3(1.2, 0.0, 0.2), {"hp": 400.0, "stagger_max": 999.0})
	await _frames(2)
	# the tell, through a held guard
	combat.block_override = true
	b.force_attack("grab")
	var red: int = 0
	for i: int in 90:
		await physics_frame
		if combat.held_by != null:
			break
		if b.flash_on:
			red += 1
			if red == 10:
				_check(b.incoming() == 2, "the grab counts as a red attack on its way")
	_check(red >= 30 and combat.held_by == b and b.state_name() == "grab", "0.5 s of red, then he holds the player through the guard (%d frames, %s)" % [red, b.state_name()])
	combat.block_override = null
	await _frames(2)
	_check(combat.mash_left == 8 and combat.holds == 1 and not b.has_token, "8 presses to go, his turn to attack given to the others")
	combat.fight_active = true   # the HUD shows in a fight only; from here the "no prompt left" check below means something
	for i: int in 3:   # the HUD writes its texts in _process
		await process_frame
	_check(combat.hud.mash_text == CombatData.T_GRAB_MASH % 8, "the prompt says what to press (%s)" % combat.hud.mash_text)
	_check(player.combat_speed_cap == 0.0 and combat.try_dodge() and combat.state != PlayerCombat.St.DODGE and combat.e_action().is_empty() and not combat.roll_ready,
		"held: no walking, no roll, no [E]")
	combat.heavy_override = true
	await _frames(2)
	_check(combat.state == PlayerCombat.St.IDLE, "nor a kick")
	# the others punch
	var hp0: float = combat.hp
	c.force_attack("light")
	await _frames(40)
	_check(combat.hp < hp0 and combat.held_by == b, "a clone's punch lands while he holds (%.0f -> %.0f)" % [hp0, combat.hp])
	# the mash
	await _presses(7)
	_check(combat.held_by == b and combat.mash_left == 1, "7 presses: still held (%d left)" % combat.mash_left)
	await _presses(1)
	_check(combat.held_by == null and combat.holds_broken == 1 and b.state_name() == "stagger", "the 8th tears him loose, the brute reels (%s)" % b.state_name())
	_check(combat.state == PlayerCombat.St.IDLE and combat.hud.mash_text == "" , "free again, no prompt left")
	_check(b.can_be_thrown(), "reeling: a throw can take him")
	# a roll out of the tell
	await _frames(90)
	_reset_player()
	await _frames(2)
	b.place(Vector3(0.0, 0.0, -1.3))
	b.force_attack("grab")
	await _frames(36)
	combat.fight_active = true
	combat.try_dodge()
	await _frames(40)
	_check(combat.held_by == null and combat.holds == 1, "a roll at the end of the tell gets out of it (%s)" % str(b.results.back()))
	# another's heavy knocks him out of the hold
	await _frames(60)
	_reset_player()
	b.place(Vector3(0.0, 0.0, -1.3))
	c.place(Vector3(1.2, 0.0, 0.2))
	await _frames(2)
	_check(await _grab_now(b), "held again")
	c.force_attack("heavy")
	await _frames(60)
	_check(combat.held_by == null and b.state_name() != "grab", "a clone's heavy knocks him out of the hold (%s)" % b.state_name())
	# nobody mashes: the shove
	await _frames(150)
	_reset_player()
	b.place(Vector3(0.0, 0.0, -1.3))
	await _frames(2)
	_check(await _grab_now(b), "held a third time")
	hp0 = combat.hp
	var n: int = 0
	while combat.held_by != null and n < 400:
		await physics_frame
		n += 1
	_check(absf(float(n) / 60.0 - CombatData.GRAB_HOLD_S) < 0.1 and absf(hp0 - combat.hp - float(CombatData.ARCHETYPES["brute"]["light_dmg"])) < 0.01,
		"no press: he lets go after %.1f s with a shove (%.0f damage)" % [float(n) / 60.0, hp0 - combat.hp])
	# he goes down or leaves while holding
	await _frames(90)
	_reset_player()
	b.place(Vector3(0.0, 0.0, -1.3))
	await _frames(2)
	_check(await _grab_now(b), "held a fourth time")
	combat.revive()
	_check(combat.held_by == null, "a retry frees him")
	await _frames(2)
	_check(b.state_name() != "grab", "and the brute lets go (%s)" % b.state_name())
	await _frames(30)
	_check(await _grab_now(b), "held a fifth time")
	b.take_strike(_info("weapon", 999.0, 0.0, true))
	_check(b.is_ko() and combat.held_by == null, "his knockout frees the player")
	_drop(b)
	b = _enemy("brute", Vector3(0.0, 0.0, -1.3), {"hp": 400.0, "stagger_max": 999.0})
	await _frames(2)
	_reset_player()
	_check(await _grab_now(b), "another brute holds him")
	_drop(b)
	await _frames(3)
	_check(combat.held_by == null and player.combat_speed_cap > 100.0, "a brute taken away frees him")
	_drop(c)
	# the AI: grabs, not more often than GRAB_CD_S
	_reset_player()
	b = _enemy("brute", Vector3(0.0, 0.0, -1.6), {"hp": 4000.0, "stagger_max": 9999.0, "grab": 1.0, "cooldown": Vector2(0.2, 0.3), "think": Vector2(0.1, 0.2)}, true)
	combat.god = true
	var at: Array[float] = []
	var others: int = 0
	var was: int = -1
	for i: int in 1500:
		await physics_frame
		if b.st != was and b.st == MeleeEnemy.St.TELEGRAPH and b.attack_kind == "grab":
			at.append(float(i) / 60.0)
		elif b.st != was and (b.st == MeleeEnemy.St.WINDUP or b.st == MeleeEnemy.St.TELEGRAPH):
			others += 1
		was = b.st
		if combat.held_by != null and i % 6 == 0:
			combat.light_override = true
	var gap: float = INF
	for i: int in range(1, at.size()):
		gap = minf(gap, at[i] - at[i - 1])
	_check(at.size() >= 2 and gap >= CombatData.GRAB_CD_S and others >= 2, "the AI grabs every %.0f s at the soonest (%s, %d other attacks)" % [CombatData.GRAB_CD_S, str(at), others])
	combat.god = false
	combat.fight_active = false
	_drop(b)
	_reset_player()
	Difficulty.set_easy(easy0)
	await _frames(2)


## Wave 11 (spec 16.7 "dazed or grabbed"): a foe held for a throw next to a marked object: [E] again takes its finisher.
func _grab_env() -> void:
	_reset_player()
	var fin := Finishers.new()
	arena.add_child(fin)
	fin.setup(combat)
	combat.env_fin = fin
	combat.fight_active = true
	var bin: Node3D = Finishers.build("bin")
	arena.add_child(bin)
	bin.global_position = Vector3(0.0, 0.0, -2.7)
	fin.add_spot("bin", bin)
	var e: MeleeEnemy = _enemy("clone", Vector3(0.0, 0.0, -1.2), {"hp": 100.0})
	await _frames(2)
	e.force_stagger(5.0)
	_check(String(combat.e_action().get("kind", "")) == "throw" and fin.lit_count() == 0, "a reeling foe by a bin: the throw first, no rim")
	combat.finisher_override = true
	await _frames(4)
	var act: Dictionary = combat.e_action()
	_check(combat.state == PlayerCombat.St.THROW and String(act.get("kind", "")) == "env" and String(act.get("env", "")) == "bin" and act.get("target") == e,
		"held for the throw: [E] is the bin's finisher (%s)" % str(act))
	await process_frame
	await process_frame
	_check(combat.hud.e_text == CombatData.T_ENV_PROMPT["bin"] and fin.lit_count() > 0, "its prompt and the gold rim show (%s, %d)" % [combat.hud.e_text, fin.lit_count()])
	await _frames(12)
	combat.finisher_override = true
	await _frames(3)
	_check(combat.state == PlayerCombat.St.FINISHER and combat.env_done == 1 and e.state_name() == "held", "[E] again starts it (%s)" % e.state_name())
	for i: int in 90:
		await physics_frame
		if e.is_ko():
			break
	_check(e.is_ko() and int(fin.played.get("bin", 0)) == 1, "knocked out into the bin")
	await _frames(60)
	_drop(e)
	# the bin spent: a plain throw, on time
	_reset_player()
	e = _enemy("clone", Vector3(0.0, 0.0, -1.2), {"hp": 100.0})
	await _frames(2)
	e.force_stagger(5.0)
	combat.finisher_override = true
	await _frames(4)
	_check(combat.state == PlayerCombat.St.THROW and combat.e_action().is_empty(), "the bin is spent: nothing more on [E] during the throw")
	await _frames(18)
	_check(e.thrown or e.state_name() == "knockdown", "the throw lets go at its usual time (%s)" % e.state_name())
	await _frames(120)
	_drop(e)
	# one press only near a fresh bin: still a throw, a moment later
	fin.reset()
	_reset_player()
	e = _enemy("clone", Vector3(0.0, 0.0, -1.2), {"hp": 100.0})
	await _frames(2)
	e.force_stagger(5.0)
	combat.finisher_override = true
	await _frames(50)
	_check(e.state_name() == "knockdown" and combat.env_done == 1, "one [E] only: the throw (%s)" % e.state_name())
	await _frames(60)
	_drop(e)
	combat.env_fin = null
	combat.fight_active = false
	fin.queue_free()
	bin.queue_free()
	_reset_player()
	await _frames(2)


# ---------------------------------------------------------------------------
func _brute() -> void:
	_reset_player()
	var b: MeleeEnemy = _enemy("brute", Vector3(0.0, 0.0, -1.3), {"hp": 400.0, "stagger_max": 999.0})
	var c: MeleeEnemy = _enemy("clone", Vector3(3.0, 0.0, -1.3), {"hp": 400.0, "stagger_max": 999.0})
	await _frames(2)
	_check(is_equal_approx(b.body.scale.x, 1.15) and is_equal_approx(b.body_scale, 1.15), "a brute is bigger (x%.2f)" % b.body.scale.x)
	var r: String = c.take_strike(_info("jab", 8.0, 16.0))
	_check(r == "hit" and c.st == MeleeEnemy.St.STAGGER, "a clone flinches at a jab (%s)" % c.state_name())
	var hp0: float = b.hp
	r = b.take_strike(_info("jab", 8.0, 16.0))
	_check(r == "hit" and b.st != MeleeEnemy.St.STAGGER and b.hp < hp0, "a jab hurts the brute, he does not flinch (%s)" % b.state_name())
	r = b.take_strike(_info("elbow", 14.0 * 1.3, 30.0))
	_check(r == "hit" and b.st != MeleeEnemy.St.STAGGER, "nor at an elbow with a damage perk (%s)" % b.state_name())
	# through the real combat: three lights, no flinch
	hp0 = b.hp
	for i: int in 3:
		combat.light_override = true
		for k: int in 22:
			await physics_frame
			if b.st == MeleeEnemy.St.STAGGER:
				break
	_check(b.hp < hp0 and b.st != MeleeEnemy.St.STAGGER and combat.results_of("jab").has("hit"), "the player's punches land, he keeps standing (%s)" % b.state_name())
	await _frames(20)
	r = b.take_strike(_info("heavy", 18.0, 40.0, true))
	_check(r == "hit" and b.st == MeleeEnemy.St.STAGGER, "the kick staggers him (%s, %s)" % [r, b.state_name()])
	_check(b.can_be_thrown() and b.take_grab(combat) and b.take_throw(Vector3(0.0, 0.0, -1.0), player.global_position) == "thrown", "staggered, a throw takes him")
	await _frames(int((CombatData.KNOCKDOWN_LIE_S + CombatData.GETUP_S) * 60.0) + 30)
	r = b.take_strike(_info("counter", 12.0, 45.0))
	_check(r == "hit" and b.st == MeleeEnemy.St.STAGGER, "a counter staggers him (%s)" % b.state_name())
	await _frames(30)
	b.take_strike(_info("heavy", 999.0, 0.0, true))
	b.impact_react("finisher", Vector3(0.0, 0.0, -1.0))
	await _frames(20)
	_check(b.tumbling and absf(b.body.transform.basis.get_scale().x - 1.15) < 0.02, "his knock-out tumble keeps his size (x%.2f)" % b.body.transform.basis.get_scale().x)
	_drop(b)
	_drop(c)
	await _frames(2)


# ---------------------------------------------------------------------------
func _lob_and_wait(th: MeleeEnemy, during: Callable = Callable()) -> String:
	th.force_attack("throw")
	var k: int = 0
	while not th.slip_on and k < 60:
		await physics_frame
		k += 1
	var f0: int = 0
	while th.slip_on and f0 < 120:
		if during.is_valid():
			during.call(f0)
		await physics_frame
		f0 += 1
	await _frames(1)
	return "%s:%d" % [String(th.results.back()) if not th.results.is_empty() else "", f0]


func _thrower() -> void:
	_reset_player()
	var th: MeleeEnemy = _enemy("thrower", Vector3(0.0, 0.0, -6.0), {"hp": 400.0, "stagger_max": 999.0})
	await _frames(2)
	_check(th.slip != null and not th.slip.visible, "the slipper is hidden until he throws it")
	th.force_attack("throw")
	_check(th.st == MeleeEnemy.St.WINDUP and th.attack_kind == "throw" and is_inf(th.light_eta()), "the lob winds up (no gold counter cue: light_eta INF)")
	var k: int = 0
	while not th.slip_on and k < 60:
		await physics_frame
		k += 1
	_check(th.slip_on and th.slip.visible and th.incoming() == 1 and combat.cue_enemy != th, "in the air: incoming 1, not the counter cue")
	var f0: int = 0
	while th.slip_on and f0 < 120:
		await physics_frame
		f0 += 1
	await _frames(1)
	_check(absi(f0 - 36) <= 3 and th.results.back() == "hit" and combat.hp <= CombatData.PLAYER_HP - 8.0, "it flies 0.6 s and hits the player standing there (%d frames, %s, hp %.0f)" % [f0, th.results.back(), combat.hp])
	_check(th.lobs == 1 and th.incoming() == 0, "one lob, nothing incoming after it")
	await _frames(40)
	# the guard, pressed just before it lands: blocked, no perfect counter
	_reset_player()
	var hp1: float = combat.hp
	var s: String = await _lob_and_wait(th, func(f: int) -> void:
		if f == 31:
			combat.block_override = true)
	_check(s.begins_with("blocked") and is_equal_approx(combat.hp, hp1) and combat.state != PlayerCombat.St.COUNTER and not combat.results_of("enemy").has("perfect"),
		"blocked even pressed 5 frames before it lands; never a perfect counter (%s)" % s)
	combat.block_override = null
	await _frames(40)
	# the roll
	_reset_player()
	s = await _lob_and_wait(th, func(f: int) -> void:
		if f == 20:
			combat.try_dodge())
	_check((s.begins_with("dodged") or s.begins_with("miss")) and is_equal_approx(combat.hp, CombatData.PLAYER_HP), "the roll gets out of it (%s)" % s)
	await _frames(60)
	# the kick sends it back
	_reset_player()
	var hp2: float = th.hp
	_seen_popup = ""
	s = await _lob_and_wait(th, func(f: int) -> void:
		if f == 2:
			combat.heavy_override = true
		if th.slip_back and _seen_popup == "":
			_seen_popup = combat.hud.popup_text)
	_check(th.kicked_back == 1 and combat.kickbacks == 1 and _seen_popup == CombatData.T_KICK_BACK, "the kick meets it: '%s' (%s)" % [CombatData.T_KICK_BACK, _seen_popup])
	_check(is_equal_approx(combat.hp, CombatData.PLAYER_HP), "the kicker takes nothing (hp %.0f)" % combat.hp)
	k = 0
	while th.slip_back and k < 60:
		await physics_frame
		k += 1
	await _frames(2)
	_check(th.hp < hp2 and th.st == MeleeEnemy.St.STAGGER, "back home it hits him (%s, hp %.0f)" % [th.state_name(), th.hp])
	await _frames(40)
	# the AI: he backs off to his ring and lobs from there; under 2 m he does not lob
	_reset_player()
	th.global_position = Vector3(0.0, 0.0, -3.0)
	_check(not th._can_lob(1.5, player) and th._can_lob(4.0, player), "under 2 m he punches, from 4 m he lobs")
	th.ai = true
	th._to_idle_state()
	var lobs0: int = th.lobs
	var far: float = 0.0
	for i: int in 300:
		await physics_frame
		far = maxf(far, StoryMission.flat(th.global_position, player.global_position))
		combat.hp = maxf(combat.hp, 60.0)
	_check(far >= 5.0 and th.lobs > lobs0, "with the AI on he backs off to %.1f m and lobs (%d)" % [far, th.lobs - lobs0])
	th.ai = false
	th._to_idle_state()
	await _frames(60)
	# knocked out with one in the air: it is gone
	th.force_attack("throw")
	k = 0
	while not th.slip_on and k < 60:
		await physics_frame
		k += 1
	th.take_strike(_info("heavy", 999.0, 0.0, true))
	await _frames(3)
	_check(th.is_ko() and not th.slip_on and not th.slip.visible, "knocked out, his slipper never lands")
	_drop(th)
	await _frames(2)


# ---------------------------------------------------------------------------
# The frame cost (printed, not a gate: the perf gate is test_combat_perf): a fight of five foes with the AI on, the
# player in god mode, three archetypes beside two clones and then five clones; the physics frame time over 300 frames.
func _perf_fight(archs: Array) -> Array[float]:
	_reset_player()
	combat.god = true
	var fight := MeleeFight.new()
	fight.name = "PerfFight"
	arena.add_child(fight)
	fight.setup({"player": player, "combat": combat, "force_unarmed": false, "seed": 9, "street_spots": false})
	var w: Array = []
	for i: int in archs.size():
		var ang: float = TAU * float(i) / float(archs.size())
		w.append({"archetype": archs[i], "at": Vector3(sin(ang) * 3.5, 0.0, -cos(ang) * 3.5), "opts": {"ai": true}})
	fight.add_wave(w)
	fight.start()
	await _frames(60)
	var ms: Array[float] = []
	for i: int in 300:
		await physics_frame
		ms.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	fight.stop()
	await _frames(2)
	fight.queue_free()
	combat.god = false
	await _frames(2)
	ms.sort()
	return [ms[int(ms.size() * 0.5)], ms[int(ms.size() * 0.95)]]


func _perf() -> void:
	var a: Array[float] = await _perf_fight(["armed", "brute", "thrower", "clone", "clone"])
	var b: Array[float] = await _perf_fight(["clone", "clone", "clone", "clone", "clone"])
	print("  FRAME archetypes (armed, brute, thrower + 2 clones, AI on): %.2f ms median, %.2f ms p95 per physics frame" % [a[0], a[1]])
	print("  FRAME five clones (AI on): %.2f ms median, %.2f ms p95 per physics frame" % [b[0], b[1]])
	_check(a[0] > 0.0 and b[0] > 0.0, "the frame times were measured")


func _finish() -> void:
	Engine.time_scale = 1.0
	if arena and is_instance_valid(arena):
		arena.free()
	if fails.is_empty():
		print("SUCCESS: FIGHT ARCHETYPES (armed: red swings, drops and pickup; brute: poise; thrower: the slipper, block, roll, kick back)")
		quit(0)
	else:
		print("FAILED: %d issues" % fails.size())
		quit(1)
