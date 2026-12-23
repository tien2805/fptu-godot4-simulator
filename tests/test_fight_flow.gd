# File: res://tests/test_fight_flow.gd
# Wave 10 stream fight2 (plan docs/superpowers/plans/2026-11-26-w10-fight2.md, spec 16.5 / 16.7): a fight with a flow.
#   A. FlowMeter: +1 per gain, back to 0 on a hit taken and after 2.5 s without a gain, the best kept, reached counted once
#      per crossing of the threshold (x8 on Dễ, x12 on Thường: FlowMeter.threshold_now()), disabled = nothing counts;
#   B. in a fight: a landed light climbs the flow, a blocked one does not, a hit taken drops it; the HUD shows "x3" beside
#      the HP bar while a fight runs; full, [E] (a real key press, consumed) is the flow takedown "[E] Hạ nhanh" on the foe
#      who is up: knocked out at FLOW_IMPACT, the flow spent, "HẠ NHANH"; a boss and Dolly are never its foe; a dazed foe
#      gets the finisher, not the flow takedown; the rank card's "Chuỗi tốt nhất" line (weight 0, the letter unchanged);
#   C. the ground finisher "[E] Giáng chỏ" on a foe lying after a knock-down: he stays down until it lands (past his lie),
#      30 damage over 40 % HP, a knockout where he lies under it (no tumble), a boss never on Thường, on Dễ he only takes
#      the damage; one per knock-down;
#   D. the environmental finishers (Finishers): the gold rim on a marked object only while a foe is dazed, "[E] Úp thùng
#      rác" next to a bin (he goes in legs up, the bin spent until a reset), a wall behind him, the sleeper hold from behind
#      (Z z z), the plain finisher in front with nothing near, Dolly's knock-down by the cart (the finisher's outcome), never
#      a boss; a stool stack scatters and stacks again on reset; the street contract through a stub (proxies at a free-roam
#      fight's start, freed at its end), none without the static; a dazed boss lights no rim; the teaching fight's lock
#      (teach_until_ko: the plain "[E] Hạ gục" and no rim until the fight's first knockout); the real StreetLayer: a
#      free-roam fight at the bánh mì cart takes the street's spots, a fight while a story mission runs or under a
#      StoryMission takes none, a spot 3 m above or below the fight is skipped;
#   E. the [E] order with all of them in reach: flow > env > finisher > throw > ground > prop > nothing;
#   F. while a Drill runs (Drill.any_running): the flow off (nothing counts, no takedown), no ground finisher, no
#      environmental finisher and no gold rim (the sleeper hold from behind is the plain finisher); its stop gives them back.
# Counts physics frames (Engine.max_fps = 60).
# Run:  bash tools/gdtest.sh tests/test_fight_flow.gd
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
var e2: MeleeEnemy
var mark: Dictionary = {}


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL: ", msg)
	else:
		print("  ok: ", msg)
	return ok


func _initialize() -> void:
	Engine.max_fps = 60
	print("--- TEST FIGHT FLOW ---")
	_meter_checks()
	physics_frame.connect(_on_physics)


static func _plain(s: String) -> bool:
	for i: int in s.length():
		var c: int = s.unicode_at(i)
		if c > 0x2000 or (c < 0x80 and not (char(c) in " ,.:-[]!0123456789%") and not ((c >= 65 and c <= 90) or (c >= 97 and c <= 122))):
			return false
	return true


# ---------------------------------------------------------------------------
# A: the meter alone
# ---------------------------------------------------------------------------
func _meter_checks() -> void:
	_check(FlowMeter.THRESHOLD == 8 and FlowMeter.THRESHOLD_HARD == 12 and is_equal_approx(FlowMeter.IDLE_S, 2.5), "the flow takedown at x8 on Dễ, x12 on Thường; the flow drops after 2.5 s idle")
	_check(FlowMeter.threshold_now() == 12 and FlowMeter.new().threshold == 12, "Thường: x12")
	Difficulty.set_easy(true)
	_check(FlowMeter.threshold_now() == 8 and FlowMeter.new().threshold == 8, "Dễ: x8")
	Difficulty.set_easy(false)
	var m := FlowMeter.new()
	for i: int in 3:
		m.add()
	_check(m.count == 3 and m.best == 3 and not m.full(), "three gains: x3 (best 3)")
	m.hit_taken()
	_check(m.count == 0 and m.best == 3, "a hit taken drops it to 0, the best stays")
	m.add()
	m.tick(2.4)
	_check(m.count == 1, "2.4 s idle keeps it")
	m.tick(0.2)
	_check(m.count == 0, "2.5 s idle drops it")
	var th: int = m.threshold
	for i2: int in th:
		m.add()
	_check(th == FlowMeter.THRESHOLD_HARD and m.full() and m.reached == 1 and m.best == th, "%d gains on Thường: full, reached once" % th)
	m.add()
	_check(m.reached == 1 and m.count == th + 1, "past the threshold it does not count as reached again")
	m.spend()
	_check(m.count == 0 and not m.full() and m.best == th + 1, "spent: back to 0, the best stays")
	for i3: int in th:
		m.add()
	_check(m.reached == 2, "reaching it again counts")
	m.reset_fight()
	_check(m.count == 0 and m.best == 0 and m.reached == 0, "a new fight starts from 0")
	m.enabled = false
	m.add(10)
	_check(m.count == 0 and not m.full(), "disabled: nothing counts")
	for s: String in [CombatData.T_FLOW_PROMPT, CombatData.T_FLOW, CombatData.T_FLOW_COUNT % 12]:
		_check(_plain(s), "plain text: '%s'" % s)
	_check(CombatData.T_FLOW_COUNT % 12 == "x12", "shown as x12")


# ---------------------------------------------------------------------------
func _next(p: String) -> void:
	phase = p
	t0 = frames
	mark.clear()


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


static func _key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)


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
		combat.setup({"player": player})
		e = _enemy("clone", Vector3(0.0, 0.0, -1.3), {"hp": 400.0, "stagger_max": 999.0})
		_next("flow")
		return
	var t: int = frames - t0
	if frames == 9000:
		_check(false, "watchdog: stuck in phase %s (%s)" % [phase, str(mark)])
		_finish()
		return
	match phase:
		"flow":
			_flow(t)
		"takedown":
			_takedown(t)
		"ground":
			_ground(t)
		"env":
			_env(t)
		"order":
			_order(t)
		"drill":
			_drill(t)
		"rank":
			_rank()


# ---------------------------------------------------------------------------
# B: the flow in a fight
# ---------------------------------------------------------------------------
func _flow(t: int) -> void:
	if t == 2:
		combat.fight_active = true
		combat.flow.reset_fight()
	if t == 5 or t == 30 or t == 55:
		combat.light_override = true
	if t == 90:
		_check(combat.flow.count == 3 and combat.results_of("jab").size() + combat.results_of("cross").size() + combat.results_of("elbow").size() == 3,
			"three landed lights: x3 (%d)" % combat.flow.count)
		_check(combat.hud.flow_shown and combat.hud.flow_text == "x3", "the HUD shows x3 beside the HP bar (%s)" % combat.hud.flow_text)
		e.force_block(2.0)
	if t == 95:
		combat.light_override = true
	if t == 130:
		_check(combat.flow.count == 3 and combat.results_of("jab").has("blocked"), "a blocked jab does not climb it (x%d)" % combat.flow.count)
		e.force_attack("light")
	if t == 175:
		_check(combat.flow.count == 0 and combat.flow.resets >= 1, "a hit taken drops it to 0 (x%d)" % combat.flow.count)
		_check(combat.flow.best == 3, "the best of the fight stays (x%d)" % combat.flow.best)
		_next("takedown")


func _takedown(t: int) -> void:
	if t == 1:
		_reset_player()
		e.global_position = Vector3(0.0, 0.0, -1.3)
		e.push_v = Vector3.ZERO
		combat.flow.count = combat.flow.threshold - 1
		combat.flow.add()                    # x12 on Thường: full
		_check(combat.flow.full(), "x%d: full" % combat.flow.count)
	if t == 3:
		_check(combat.flow_target() == e and String(combat.e_action().get("kind", "")) == "flow", "the foe who is up is the flow takedown's (%s)" % str(combat.e_action()))
		_check(combat.hud.e_kind == "flow" and combat.hud.e_text == CombatData.T_FLOW_PROMPT and combat.hud.e_node == e, "'%s' shows over him" % CombatData.T_FLOW_PROMPT)
		mark["ec"] = combat.e_consumed
		_key(KEY_E, true)
	if t == 4:
		_key(KEY_E, false)
	if t == 6:
		_check(combat.e_consumed == int(mark["ec"]) + 1, "the E press is consumed")
		_check(combat.state == PlayerCombat.St.FINISHER and combat._fin_kind == "flow" and combat.flow.count == 0, "the takedown runs and spends the flow")
		_check(e.state_name() == "held", "the foe is held (%s)" % e.state_name())
	if t == 6 + int(CombatData.FLOW_IMPACT * 60.0) + 3:
		_check(e.is_ko() and combat.takedowns == 1, "knocked out at the impact (%s)" % e.state_name())
		_check(combat.hud.popup_text == CombatData.T_FLOW, "'%s'" % CombatData.T_FLOW)
	if t == 6 + int(CombatData.FLOW_S * 60.0) + 40:
		_check(combat.state == PlayerCombat.St.IDLE, "back to idle after %.2f s (and the slow motion)" % CombatData.FLOW_S)
		_drop(e)
		e = _enemy("soi_xam", Vector3(0.0, 0.0, -1.4), {"hp": 400.0})
		e2 = _enemy("dolly", Vector3(1.2, 0.0, -1.0), {"hp": 400.0})
	if t == 6 + int(CombatData.FLOW_S * 60.0) + 44:
		_full_flow()                          # set in the frame of the check: a hit taken in between cannot drop it
		_check(combat.flow.full() and combat.flow_target() == null, "a boss and Dolly are never the flow takedown's foe (%s)" % str(combat.e_action()))
		_drop(e)
		_drop(e2)
		e = _enemy("clone", Vector3(0.0, 0.0, -1.3), {"hp": 400.0})
		e.force_daze()
		e2 = _enemy("clone", Vector3(0.0, 0.0, -6.0), {"hp": 400.0})
	if t == 6 + int(CombatData.FLOW_S * 60.0) + 48:
		_full_flow()
		_check(String(combat.e_action().get("kind", "")) == "finisher" and combat.e_action().get("target") == e,
			"a dazed foe gets the finisher, not the flow takedown (%s)" % str(combat.e_action()))
		e2.global_position = Vector3(1.0, 0.0, -1.0)
	if t == 6 + int(CombatData.FLOW_S * 60.0) + 50:
		_full_flow()
		e2.global_position = Vector3(1.0, 0.0, -1.0)
		_check(String(combat.e_action().get("kind", "")) == "flow" and combat.e_action().get("target") == e2,
			"with a foe up in reach too, the full flow takes him first (%s)" % str(combat.e_action()))
		_drop(e)
		_drop(e2)
		_next("ground")


## The real street (StreetLayer built off the tree, as test_street_layer does): a free-roam fight at the bánh mì cart.
func _street_real() -> void:
	var md: MapData = MapData.load_default()
	if not _check(md != null, "map data loads"):
		return
	var layer: StreetLayer = StreetLayer.build(md, [], StreetLayer.keepouts(md))
	StreetLayer.set_density("đông")
	var bm: PackedStringArray = String(layer.stats.get("nx_banhmi_at", "")).split(" ")
	var near: Array[Dictionary] = StreetLayer.finisher_spots(Vector2(float(bm[0]), float(bm[1])), 2.0) if bm.size() >= 2 else []
	if _check(not near.is_empty() and String(near[0]["kind"]) == "cart", "the real street: the bánh mì cart is a finisher spot (%s)" % str(bm)):
		var cart: Vector3 = (near[0]["xform"] as Transform3D).origin
		var at := Vector3(cart.x + 1.2, cart.y, cart.z)
		var stub := Node.new()
		stub.set_script(load("res://tests/support/fight_roam_stub.gd"))
		stub.name = "RoamStub"
		arena.add_child(stub)
		var mf := MeleeFight.new()
		arena.add_child(mf)
		mf.setup({"player": player, "combat": combat})
		mf.roam = stub
		mf.add_wave([{"archetype": "clone", "at": Vector3(0.0, 0.0, -8.0), "opts": {"ai": false}}])
		player.teleport(at, 0.0)
		mf.start()
		var kinds: Array = mf.env.spots.map(func(d: Dictionary) -> String: return String(d["kind"]))
		_check(mf.street_spots and kinds.has("cart") and mf.env.spots.all(func(d: Dictionary) -> bool: return bool(d["proxy"])),
			"a free-roam fight at the cart: the street's spots as proxies (%s)" % str(kinds))
		mf.stop()
		stub.set("mission", true)
		player.teleport(at, 0.0)
		mf.start()
		_check(not mf.street_spots and mf.env.spots.is_empty(), "while a story mission runs: no street spot (%d)" % mf.env.spots.size())
		mf.stop()
		mf.queue_free()
		stub.set("mission", false)
		var story := StoryMission.new()
		var mf2 := MeleeFight.new()
		story.add_child(mf2)
		mf2.roam = stub
		_check(not mf2.free_roam_fight(), "a fight under a StoryMission: no street spots, its roam free or not")
		story.free()
		var f := Finishers.new()
		arena.add_child(f)
		f.setup(combat)
		var n_at: int = f.street_proxies(at)
		f.clear_proxies()
		var n_up: int = f.street_proxies(at + Vector3(0.0, Finishers.STREET_DY + 0.5, 0.0))
		var n_dn: int = f.street_proxies(at - Vector3(0.0, Finishers.STREET_DY + 0.5, 0.0))
		_check(n_at > 0 and n_up == 0 and n_dn == 0, "a spot %.0f m above or below the fight is skipped (%d at, %d above, %d below)" % [Finishers.STREET_DY, n_at, n_up, n_dn])
		f.clear_proxies()
		f.queue_free()
		stub.queue_free()
	layer.free()


## The flow full now, in the frame of the check that needs it.
func _full_flow() -> void:
	combat.flow.count = 0
	combat.flow.add(combat.flow.threshold)


# ---------------------------------------------------------------------------
# C: the ground finisher
# ---------------------------------------------------------------------------
func _knock(n: MeleeEnemy) -> String:
	return n.take_strike({"kind": "heavy", "dmg": 0.0, "stagger": 0.0, "knockdown": true, "push": 0.0, "breaks_block": true,
		"from": player.global_position})


func _ground(t: int) -> void:
	if t == 1:
		_reset_player()
		combat.flow.reset_fight()
		e = _enemy("clone", Vector3(0.0, 0.0, -1.4), {"hp": 100.0})
		_check(_knock(e) == "knockdown", "the foe is knocked down")
	if t == 60:                               # 1 s into his 1.2 s lie: the impact lands after it would have ended
		_check(combat.ground_target() == e and String(combat.e_action().get("kind", "")) == "ground", "a foe lying in reach is the ground finisher's (%s)" % str(combat.e_action()))
		_check(combat.hud.e_kind == "ground" and combat.hud.e_text == CombatData.T_GROUND_PROMPT, "'%s' shows over him" % CombatData.T_GROUND_PROMPT)
		combat.finisher_override = true
	if t == 62:
		_check(combat.state == PlayerCombat.St.FINISHER and combat._fin_kind == "ground" and combat.grounds == 1, "the ground finisher runs")
	if t == 61 + int(CombatData.GROUND_IMPACT * 60.0) - 3:
		_check(e.state_name() == "knockdown" and not e.get("_getting_up"), "he stays down until it lands (%.2f s into his lie)" % (float(t) / 60.0))
	if t == 61 + int(CombatData.GROUND_IMPACT * 60.0) + 4:
		_check(is_equal_approx(e.hp, 100.0 - CombatData.GROUND_DMG) and e.state_name() == "knockdown", "over 40 %% HP: %d damage, still down (hp %.0f, %s)" % [int(CombatData.GROUND_DMG), e.hp, e.state_name()])
		_check(combat.hud.popup_text == CombatData.T_GROUND and combat.flow.count == 1, "'%s', the flow climbs" % CombatData.T_GROUND)
		_check(not e.can_be_grounded() and combat.ground_target() == null, "one ground finisher per knock-down")
	if t == 61 + int(CombatData.GROUND_S * 60.0) + 30:
		_check(combat.state == PlayerCombat.St.IDLE, "back to idle after %.1f s" % CombatData.GROUND_S)
		_drop(e)
		e = _enemy("clone", Vector3(0.0, 0.0, -1.4), {"hp": 100.0})
		e.hp = 35.0
		_knock(e)
		combat.finisher_override = true
	if t == 61 + int(CombatData.GROUND_S * 60.0) + 31 + int(CombatData.GROUND_IMPACT * 60.0) + 4:
		_check(e.is_ko() and not e.tumbling, "under 40 %% HP: knocked out where he lies (%s, tumbling %s)" % [e.state_name(), str(e.tumbling)])
	if t == 61 + int(CombatData.GROUND_S * 60.0) * 2 + 80:
		_check(combat.state == PlayerCombat.St.IDLE, "idle again")
		_drop(e)
		e = _enemy("clone", Vector3(0.0, 0.0, -1.4), {"hp": 100.0, "boss": true})
		e.hp = 35.0
		_knock(e)
		_check(not e.can_be_grounded() and combat.ground_target() == null, "Thường: a boss lying is never the ground finisher's")
		Difficulty.set_easy(true)                # Dễ: he is, and only takes the damage
		_check(e.can_be_grounded(), "Dễ: a boss lying is the ground finisher's")
		combat.finisher_override = true
	if t == 61 + int(CombatData.GROUND_S * 60.0) * 2 + 81 + int(CombatData.GROUND_IMPACT * 60.0) + 4:
		_check(not e.is_ko() and is_equal_approx(e.hp, 5.0), "Dễ: a boss under 40 %% takes the damage, no knockout (hp %.0f, %s)" % [e.hp, e.state_name()])
		Difficulty.set_easy(false)
	if t == 61 + int(CombatData.GROUND_S * 60.0) * 3 + 120:
		_drop(e)
		_next("env")


# ---------------------------------------------------------------------------
# D: the environmental finishers (a step machine: each step waits for its condition or STEP_MAX frames)
# ---------------------------------------------------------------------------
const STEP_MAX: int = 240
var fin: Finishers
var bin: Node3D
var wall: StaticBody3D
var step: int = 0
var step_t: int = 0


func _go(s: int) -> void:
	step = s
	step_t = frames


func _wait(ok: bool, what: String) -> bool:
	if ok:
		return true
	if frames - step_t > STEP_MAX:
		_check(false, "timed out waiting: " + what)
		_go(step + 1)
	return false


func _env(t: int) -> void:
	var st: int = frames - step_t
	if t == 1:
		_reset_player()
		fin = Finishers.new()
		arena.add_child(fin)
		fin.setup(combat)
		combat.env_fin = fin
		bin = Finishers.build("bin")
		arena.add_child(bin)
		bin.global_position = Vector3(1.6, 0.0, -1.3)
		var sp: Dictionary = fin.add_spot("bin", bin)
		_check(not sp.is_empty() and (sp["shells"] as Array).size() == 2 and fin.lit_count() == 0, "a bin marked: two hidden rim shells")
		var sh: MeshInstance3D = (sp["shells"] as Array)[0]
		_check(sh.material_override == Readability.rim_material("pickup"), "the shells wear the one pickup rim (no new colour)")
		for k: String in Finishers.SPOT_KINDS + ["wall", "behind"]:
			_check(CombatData.T_ENV_PROMPT.has(k) and CombatData.T_ENV.has(k) and _plain(String(CombatData.T_ENV_PROMPT[k])) and _plain(String(CombatData.T_ENV[k])),
				"plain texts for %s: '%s' / '%s'" % [k, CombatData.T_ENV_PROMPT.get(k, ""), CombatData.T_ENV.get(k, "")])
		_check(_plain(Finishers.T_ZZZ), "plain text: '%s'" % Finishers.T_ZZZ)
		e = _enemy("clone", Vector3(0.0, 0.0, -1.3), {"hp": 100.0})
		_go(1)
		return
	match step:
		1:
			if st == 20:
				_check(not fin.lit and fin.lit_count() == 0, "no rim while nobody is dazed")
				_check(String(combat.e_action().get("kind", "")) == "", "[E] does nothing at a foe who is up")
				e.force_daze()
				_go(2)
		2:
			if st == 20:
				_check(fin.lit and fin.lit_count() == 2, "the gold rim lights while a foe is dazed (%d)" % fin.lit_count())
				var act: Dictionary = combat.e_action()
				_check(String(act.get("kind", "")) == "env" and String(act.get("env", "")) == "bin" and act.get("target") == e,
					"a dazed foe 1.2 m from the bin's edge: the bin finisher (%s)" % str(act))
				_check(combat.hud.e_kind == "env" and combat.hud.e_text == CombatData.T_ENV_PROMPT["bin"] and combat.hud.finisher_node == e,
					"'%s' shows over him (%s)" % [CombatData.T_ENV_PROMPT["bin"], combat.hud.e_text])
				combat.finisher_override = true
				_go(3)
		3:
			if st == 3:
				_check(combat.state == PlayerCombat.St.FINISHER and combat._fin_kind == "env" and combat._env_kind == "bin" and combat.env_done == 1,
					"the bin finisher runs")
				_check(e.state_name() == "held", "he is held (%s)" % e.state_name())
				_go(4)
		4:
			if _wait(e.is_ko(), "the bin knockout"):
				_check(not e.tumbling and int(fin.played.get("bin", 0)) == 1, "the finisher's knockout, the bin's beat, no tumble")
				_check(combat.hud.popup_text == CombatData.T_ENV["bin"], "'%s' (%s)" % [CombatData.T_ENV["bin"], combat.hud.popup_text])
				_go(5)
		5:
			if st == 40:
				var b: Node3D = e.body
				_check(b.transform.basis.y.y < -0.9 and b.global_position.y > 1.5, "in the bin head first, legs up (up.y %.2f, feet at %.2f m)" % [b.transform.basis.y.y, b.global_position.y])
				_check(WeaponMath.flat(b.global_position, bin.global_position) < 0.15, "over the bin (%.2f m)" % WeaponMath.flat(b.global_position, bin.global_position))
				_check(bool(fin.spots[0]["used"]) and fin.lit_count() == 0, "the bin is spent: its rim stays off")
				var hang: int = 0
				for sd: Dictionary in combat.fx.cine._stars:   # Wave 11 (fight2 M4): his KO stars do not hang where his head was
					hang += 1 if sd["actor"] == e else 0
				_check(hang == 0, "no star node left at his old head height (%d sets)" % hang)
				_go(6)
		6:
			if _wait(combat.state == PlayerCombat.St.IDLE, "idle after the bin"):
				_drop(e)
				_reset_player()
				wall = StaticBody3D.new()
				wall.name = "Wall"
				var cs := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				bs.size = Vector3(6.0, 3.0, 0.3)
				cs.shape = bs
				wall.add_child(cs)
				wall.position = Vector3(0.0, 1.5, -3.0)    # placed before it enters the tree (never over the player)
				arena.add_child(wall)
				e = _enemy("clone", Vector3(0.0, 0.0, -1.8), {"hp": 100.0})
				e.force_daze()
				_go(7)
		7:
			if st == 3:
				fin.forget()
				_check(fin.env_of(e) == "wall" and String(combat.e_action().get("env", "")) == "wall", "a wall 1.05 m behind him: shoved into it (%s, %s)" % [fin.env_of(e), str(combat.e_action())])
				_check(combat.hud.e_text == CombatData.T_ENV_PROMPT["wall"], "'%s'" % CombatData.T_ENV_PROMPT["wall"])
				combat.finisher_override = true
				_go(8)
		8:
			if _wait(e.is_ko(), "the wall knockout"):
				_check(int(fin.played.get("wall", 0)) == 1 and not e.tumbling and combat.cues.has("slam"), "the wall's beat (the slam)")
				_go(9)
		9:
			if st == 20:
				_check(e.global_position.z < -2.3, "against the wall (z %.2f)" % e.global_position.z)
				_go(10)
		10:
			if _wait(combat.state == PlayerCombat.St.IDLE, "idle after the wall"):
				_drop(e)
				_reset_player()
				wall.queue_free()
				e = _enemy("clone", Vector3(0.0, 0.0, -1.3), {"hp": 100.0})
				e.force_daze()
				_go(11)
		11:
			if st == 3:
				fin.forget()
				e.set_yaw(PI)                        # facing the player
				_check(fin.env_of(e) == "" and String(combat.e_action().get("kind", "")) == "finisher", "in front of him, no object, no wall: the plain finisher")
				e.set_yaw(0.0)                       # his back to the player
				_check(fin.env_of(e) == "behind" and combat.hud != null, "behind him: the sleeper hold (%s)" % fin.env_of(e))
				combat.finisher_override = true
				_go(12)
		12:
			if st == 3:
				_check(combat.pose == null or combat.pose.pose_name == "grab", "the hold's grab pose (%s)" % (combat.pose.pose_name if combat.pose else "-"))
			if _wait(e.is_ko(), "the sleeper knockout"):
				var z: Node = fin.find_child("Zzz", false, false)
				_check(z is Label3D and (z as Label3D).text == Finishers.T_ZZZ and int(fin.played.get("behind", 0)) == 1, "Z z z over him")
				_go(13)
		13:
			if _wait(combat.state == PlayerCombat.St.IDLE, "idle after the hold"):
				_drop(e)
				_reset_player()
				var cart := Node3D.new()
				cart.name = "Cart"
				var mi := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(1.0, 0.9, 0.6)
				mi.mesh = bm
				cart.add_child(mi)
				arena.add_child(cart)
				cart.global_position = Vector3(1.5, 0.0, -1.3)
				fin.add_spot("cart", cart, 0.6)
				e = _enemy("dolly", Vector3(0.0, 0.0, -1.3), {"hp": 100.0})
				e.force_daze()
				_go(14)
		14:
			if st == 3:
				_check(String(combat.e_action().get("env", "")) == "cart", "Dolly dazed by the bánh mì cart: its finisher")
				combat.finisher_override = true
			if st > 3 and _wait(e.state_name() == "knockdown", "Dolly's knock-down"):
				_check(not e.is_ko() and is_equal_approx(e.hp, 100.0 - CombatData.FINISHER_DMG) and e.coat == null and int(fin.played.get("cart", 0)) == 1,
					"Dolly: the finisher's knock-down and damage, the cart's puff, no flour on her (hp %.0f)" % e.hp)
				_go(15)
		15:
			if _wait(combat.state == PlayerCombat.St.IDLE, "idle after Dolly"):
				_drop(e)
				_reset_player()
				e = _enemy("soi_xam", Vector3(0.0, 0.0, -1.3), {"hp": 400.0})
				e.force_daze()
				fin.reset()
				_go(16)
		16:
			if st == 3:
				_check(not bool(fin.spots[0]["used"]), "a reset: the bin is ready again")
				_check(e.is_dazed() and fin.env_of(e) == "" and String(combat.e_action().get("kind", "")) == "finisher", "a boss next to the bin: the plain finisher")
				_drop(e)
				e = _enemy("clone", Vector3(0.6, 0.0, -1.3), {"hp": 100.0})
				fin.play("cart", e, player.global_position, "ko")
				var mi0: MeshInstance3D = e.body.find_children("*", "MeshInstance3D", true, false)[0]
				_check(e.coat == Finishers.flour_material() and mi0.material_overlay == Finishers.flour_material(), "a knockout by the cart: flour all over him")
				e.set_counter_cue(true)
				e.set_counter_cue(false)
				_check(mi0.material_overlay == Finishers.flour_material(), "the flour stays under the cue")
				_drop(e)
				var stools: Node3D = Finishers.build("stools")
				arena.add_child(stools)
				stools.global_position = Vector3(6.0, 0.0, 6.0)
				var sp: Dictionary = fin.add_spot("stools", stools)
				mark["sp"] = sp
				mark["rest0"] = (sp["parts"] as Array)[0].transform
				_check((sp["parts"] as Array).size() == 5, "a stack of five stools")
				fin._scatter(sp, Vector3.RIGHT)
				_go(17)
		17:
			if st == 30:
				var sp: Dictionary = mark["sp"]
				var s0: Node3D = (sp["parts"] as Array)[0]
				_check(not s0.transform.is_equal_approx(mark["rest0"]), "the stack scatters")
				fin.reset()
				_check(s0.transform.is_equal_approx(mark["rest0"]), "a reset stacks it again")
				Finishers.street_path = "res://tests/support/mayhem_world.gd"
				_check(Finishers.street_spots(Vector3.ZERO, 30.0).is_empty(), "a street without finisher_spots: none, no error")
				Finishers.street_path = "res://tests/support/nope.gd"
				_check(Finishers.street_spots(Vector3.ZERO, 30.0).is_empty(), "no street script: none")
				Finishers.street_path = "res://tests/support/street_spots_stub.gd"
				var before: int = fin.spots.size()
				_check(fin.street_proxies(Vector3(10.0, 0.0, 10.0)) == 2 and fin.spots.size() == before + 2, "the street's bin and bike as proxies (an unknown kind skipped)")
				var px: Dictionary = fin.spots[fin.spots.size() - 2]
				_check(bool(px["proxy"]) and String(px["kind"]) == "bin" and (px["root"] as MeshInstance3D).global_position.is_equal_approx(Vector3(12.0, 0.0, 10.0))
					and not (px["root"] as MeshInstance3D).visible, "the proxy sits on the street's bin, hidden")
				fin.clear_proxies()
				_check(fin.spots.size() == before, "the proxies go at the end")
				var mf := MeleeFight.new()
				mf.name = "StreetFight"
				arena.add_child(mf)
				mf.setup({"player": player, "combat": combat, "street_spots": true})
				mf.add_wave([{"archetype": "clone", "at": Vector3(0.0, 0.0, -8.0), "opts": {"ai": false}}])
				mf.start()
				_check(combat.env_fin == mf.env and mf.env.spots.size() == 2, "a free-roam fight: the street's objects at its start (%d)" % mf.env.spots.size())
				mf.stop()
				_check(combat.env_fin == null and mf.env.spots.is_empty(), "freed when it ends")
				mf.queue_free()
				var mf2 := MeleeFight.new()
				arena.add_child(mf2)
				mf2.setup({"player": player, "combat": combat})
				mf2.add_wave([{"archetype": "clone", "at": Vector3(0.0, 0.0, -8.0)}])
				mf2.start()
				_check(mf2.env.spots.is_empty() and combat.env_fin == mf2.env, "no roam: no street objects")
				mf2.stop()
				mf2.queue_free()
				Finishers.street_path = "res://scripts/roam/StreetLayer.gd"
				combat.env_fin = null
				combat.fight_active = true
				_go(18)
		18:
			if st == 2:
				for n: Variant in [e, e2]:
					if is_instance_valid(n):
						_drop(n as MeleeEnemy)
				e = _enemy("soi_xam", Vector3(0.0, 0.0, -1.3), {"hp": 400.0})
				e.force_daze()
				_go(19)
		19:
			if st == int(Finishers.TICK_S * 60.0) + 6:
				_check(e.is_dazed() and fin.env_of(e) == "" and not fin.lit and fin.lit_count() == 0,
					"a dazed boss by the bin: no environmental finisher, no rim (%d lit)" % fin.lit_count())
				_drop(e)
				var mf := MeleeFight.new()
				mf.name = "TeachFight"
				arena.add_child(mf)
				mf.setup({"player": player, "combat": combat})
				mf.add_wave([{"archetype": "clone", "at": Vector3(0.0, 0.0, -8.0), "opts": {"ai": false}}])
				mf.start()
				mf.env.teach_until_ko = true
				var b := Finishers.build("bin")
				arena.add_child(b)
				b.global_position = Vector3(-1.6, 0.0, -1.3)
				mf.env.add_spot("bin", b)
				mark["mf"] = mf
				mark["bin"] = b
				e = _enemy("clone", Vector3(0.0, 0.0, -1.3), {"hp": 100.0})
				e.force_daze()
				_go(20)
		20:
			if st == int(Finishers.TICK_S * 60.0) + 6:
				var mf: MeleeFight = mark["mf"]
				var act: Dictionary = combat.e_action()
				_check(String(act.get("kind", "")) == "finisher" and act.get("target") == e and combat.hud.e_text == CombatData.T_FINISHER_PROMPT
					and mf.env.lit_count() == 0, "the teaching fight before its first knockout: a dazed courier by the bin shows '%s', no rim (%s, %d lit)"
					% [CombatData.T_FINISHER_PROMPT, str(act), mf.env.lit_count()])
				mf.ko_total = 1
				_go(21)
		21:
			if st == int(Finishers.TICK_S * 60.0) + 6:
				var mf: MeleeFight = mark["mf"]
				var act: Dictionary = combat.e_action()
				_check(String(act.get("kind", "")) == "env" and String(act.get("env", "")) == "bin" and mf.env.lit_count() > 0,
					"after the first knockout the bin finisher and its rim are open (%s, %d lit)" % [str(act), mf.env.lit_count()])
				_drop(e)
				mf.stop()
				mf.queue_free()
				(mark["bin"] as Node).queue_free()
				_go(22)
		22:
			if st == 2:
				_street_real()
				_go(23)
		23:
			if st == 5:
				_reset_player()
				combat.env_fin = null
				combat.fight_active = true
				_next("order")


# ---------------------------------------------------------------------------
# E: the [E] order (PlayerCombat.e_action): flow > env > finisher > throw > ground > prop, then nothing (the table flip)
# ---------------------------------------------------------------------------
var foes: Dictionary = {}
var tray: ImprovisedWeapon


func _order(t: int) -> void:
	if t == 1:
		_reset_player()
		fin.reset()
		combat.env_fin = fin
		combat.fight_active = true
		foes["up"] = _enemy("clone", Vector3(0.0, 0.0, -1.2), {"hp": 100.0})
		foes["dazed"] = _enemy("clone", Vector3(0.6, 0.0, -1.3), {"hp": 100.0})
		foes["reeling"] = _enemy("clone", Vector3(-1.0, 0.0, -0.9), {"hp": 100.0})
		foes["lying"] = _enemy("clone", Vector3(-1.2, 0.0, 0.5), {"hp": 100.0})
		(foes["dazed"] as MeleeEnemy).force_daze()
		(foes["reeling"] as MeleeEnemy).force_stagger(5.0)
		_knock(foes["lying"])
		tray = ImprovisedWeapon.new()
		tray.setup("tray")
		tray.top_level = true
		tray.position = Vector3(0.3, 0.0, 0.3)
		arena.add_child(tray)
		combat.add_prop(tray)
		combat.flow.count = combat.flow.threshold - 1
		combat.flow.add()
	if t == 4:
		var got: Array[String] = []
		var want: Array[String] = ["flow:up", "env:dazed", "finisher:dazed", "throw:reeling", "ground:lying", "prop:tray", ""]
		for i: int in want.size():
			var act: Dictionary = combat.e_action()
			var k: String = String(act.get("kind", ""))
			var who: String = ""
			for n: String in foes.keys():
				if act.get("target") == foes[n]:
					who = n
			if act.get("target") == tray:
				who = "tray"
			got.append(k + ":" + who if k != "" else "")
			match i:                             # take away what won, so the next one shows
				0:
					combat.flow.spend()
				1:
					for sp: Dictionary in fin.spots:   # every object spent: the plain finisher on the same foe
						sp["used"] = true
				2:
					_drop(foes["dazed"])
				3:
					_drop(foes["reeling"])
				4:
					_drop(foes["lying"])
				5:
					combat.remove_prop(tray)
		_check(got == want, "[E] order flow > env > finisher > throw > ground > prop > nothing: %s" % str(got))
		_drop(foes["up"])
		tray.queue_free()
		combat.env_fin = null
		_next("drill")


# ---------------------------------------------------------------------------
# F: a Drill running
# ---------------------------------------------------------------------------
var drill: Drill
var bin2: Node3D


func _drill(t: int) -> void:
	if t == 1:
		_reset_player()
		combat.env_fin = fin
		combat.fight_active = true
		combat.flow.reset_fight()
		bin2 = Finishers.build("bin")
		arena.add_child(bin2)
		bin2.global_position = Vector3(1.3, 0.0, -1.2)
		fin.add_spot("bin", bin2)
		foes.clear()
		foes["up"] = _enemy("clone", Vector3(0.0, 0.0, -1.2), {"hp": 100.0})
		foes["lying"] = _enemy("clone", Vector3(-1.0, 0.0, 0.6), {"hp": 100.0})
		_knock(foes["lying"])
		drill = Drill.new()
		drill.name = "TestDrill"
		drill.auto_tick = false
		arena.add_child(drill)
		drill.setup({"calls": [{"id": "fin", "say": "Hạ gục!", "key": "E", "need": {"finisher": 1}, "beats": 0}], "demo_beats": 0})
		_check(not Drill.any_running(), "no drill runs before start()")
		drill.start()
	if t == 3:
		_check(Drill.any_running(), "a drill runs")
		combat.flow.add(combat.flow.threshold)
		_check(combat.flow.count == 0 and not combat.flow.enabled and combat.flow_target() == null, "no flow while it runs (x%d)" % combat.flow.count)
		_check(combat.ground_target() == null and combat.e_action().is_empty(), "no ground finisher on the foe lying (%s)" % str(combat.e_action()))
		(foes["up"] as MeleeEnemy).force_daze()
	if t == 22:                                  # past a rim tick (TICK_S)
		_check(fin.env_of(foes["up"]) == "" and String(combat.e_action().get("kind", "")) == "finisher", "a dazed foe by a bin: the plain finisher (%s)" % str(combat.e_action()))
		(foes["up"] as MeleeEnemy).set_yaw(0.0)  # his back to the player
		_check(fin.env_of(foes["up"]) == "" and String(combat.e_action().get("kind", "")) == "finisher", "behind him: still the plain finisher, no sleeper hold")
		_check(fin.lit_count() == 0, "no gold rim while it runs (%d)" % fin.lit_count())
		drill.stop()
	if t == 42:
		_check(not Drill.any_running(), "stopped: no drill runs")
		_check(fin.env_of(foes["up"]) == "bin" and String(combat.e_action().get("kind", "")) == "env", "the bin finisher is back (%s)" % str(combat.e_action()))
		_check(fin.lit_count() >= 2, "the gold rims are back (%d)" % fin.lit_count())
		_check(combat.ground_target() == foes["lying"], "the ground finisher is back")
		combat.flow.add(combat.flow.threshold)
		_check(combat.flow.enabled and combat.flow.count == combat.flow.threshold, "the flow counts again (x%d)" % combat.flow.count)
		combat.flow.reset_fight()
		drill.start()                            # a drill freed while it runs does not stay counted
		_check(Drill.any_running(), "a drill runs again")
		drill.queue_free()
	if t == 44:
		_check(not Drill.any_running(), "a drill freed while running: none runs")
		_check(combat.flow.enabled, "the flow is back on after it")
		_drop(foes["up"])
		_drop(foes["lying"])
		bin2.queue_free()
		combat.env_fin = null
		_next("rank")


func _rank() -> void:
	var stats: Dictionary = {"time": 70.0, "dmg": 120.0, "fails": 0}
	var a: Dictionary = StoryRank.evaluate("d1_brawl", stats, {})
	var b: Dictionary = StoryRank.evaluate("d1_brawl", stats, {"best_flow": 11})
	var line: Dictionary = {}
	for l: Dictionary in b["lines"]:
		if String(l["key"]) == "flow":
			line = l
	_check(not line.is_empty() and String(line["label"]) == "Chuỗi tốt nhất" and String(line["value"]) == "x11" and float(line["weight"]) == 0.0,
		"the rank card's best flow line: %s" % str(line))
	_check(String(a["letter"]) == String(b["letter"]) and is_equal_approx(float(a["score"]), float(b["score"])), "it does not change the letter")
	_check(StoryRank.next_hint(b) == StoryRank.next_hint(a), "the next-rank hint skips it")
	_finish()


func _finish() -> void:
	if fails.is_empty():
		print("SUCCESS: fight flow (meter, the flow takedown at x12 (x8 on Dễ), HUD x12, ground finisher, environmental finishers, [E] order, drill gating, rank line)")
	else:
		print("FAILED: %d checks" % fails.size())
	quit(0 if fails.is_empty() else 1)
