# File: res://tests/test_perks.gd
# Headless test of Perks (Wave 8 step 0, spec 2.2): off by default in a headless run (the baseline of every sim and perf
# test is "no perks"); the shipped table is empty and every key reads neutral (add 0, mul 1, on false), on or off; with a
# test table, a source is active once Progress owns it or a runtime source holds it, add sums, mul multiplies and is
# clamped to the 15 % cap, on switches; the cache follows an unlock at once; enabled = false makes everything neutral
# again.
# Run:  bash tools/gdtest.sh tests/test_perks.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const StubDirector: Script = preload("res://tests/support/ally_director.gd")

var fails: Array[String] = []
var _own_n: int = 0


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_perks")
	call_deferred("_run")


func _neutral(tag: String) -> void:
	for k: String in ["finisher_dmg", "stall_price", "dash_in", ""]:
		_check(Perks.add(k) == 0.0 and Perks.mul(k) == 1.0 and not Perks.on(k), "%s: %s reads neutral" % [tag, k])


## w9-allies: every key of the shipped table, by the kind its read line uses. A multiplier stays inside the cap; an
## additive key is checked against its base (BASES) unless it is an exception (EXEMPT: a story timer, money, a radius,
## a count). A stream that adds a key adds it here.
const MUL_KEYS: Array[String] = ["sprint_time", "stealth_detect", "typing_short_dmg", "typing_time", "focus_refill",
	"food_heal", "buff_time", "photo_steady", "service_time", "wanted_search", "stall_price", "qte_window", "class_pay",
	"wanted_lose", "garage_price",
	# stream shops (garage and food rows, spec 12.1, 12.2): read as multipliers
	"bike_top_speed", "nitro_charge", "regen_rate", "melee_dmg", "dmg_taken", "stamina_regen"]
const ADD_KEYS: Dictionary = {"finisher_dmg": 35.0, "counter_window": 0.3, "throw_dmg": 14.0, "max_hp": 100.0,
	"hack_time": 90.0}
const EXEMPT_ADD: Array[String] = ["class_bonus_cv", "collect_radar_m", "revive_per_day", "class_free_miss",
	"choice_time", "typo_shield",
	# stream shops: free-roam bike only, missions swap their own profile (spec 7.4); +0.15 per tier, +0.45 stacked
	"nitro_time", "drift_charge"]
## Rows whose source starts with one of these only need a "line" (stream shops' garage and food rows).
const LINE_ONLY: Array[String] = ["bike.", "buff."]
const ON_KEYS: Array[String] = ["finisher_21", "card_radar", "class_retake", "stealth_radar", "wanted_radar",
	"campus_star1_safe", "dog_follow", "bike_summon"]


## The shipped table (w9-allies): 27 rows, metadata on each, every key classified and inside the cap; nothing owned =
## neutral; one owned source = its values, read back through the kind of its key.
func _shipped_table() -> void:
	var t: Dictionary = Perks.TABLE
	var classes: int = 0
	var allies: int = 0
	for src: Variant in t.keys():
		var s: String = String(src)
		classes += 1 if s.begins_with("perk.") else 0
		allies += 1 if s.begins_with("ally.") else 0
		var row: Dictionary = t[src]
		var line_only: bool = LINE_ONLY.any(func(p: String) -> bool: return s.begins_with(p))
		for m: String in Perks.META:
			if line_only and m != "line":
				continue
			_check(row.get(m) is String and String(row[m]) != "", "%s has its %s" % [s, m])
			var txt: String = String(row.get(m, ""))
			_check(not txt.contains("…") and not _has_emoji(txt), "%s %s: no ellipsis character, no emoji" % [s, m])
		for k: Variant in row.keys():
			var key: String = String(k)
			if key in Perks.META:
				continue
			var v: Variant = row[k]
			if key in MUL_KEYS:
				_check(float(v) >= 1.0 - Perks.CAP - 1e-6 and float(v) <= 1.0 + Perks.CAP + 1e-6, "%s.%s x%.2f inside the cap" % [s, key, float(v)])
			elif ADD_KEYS.has(key):
				_check(float(v) <= float(ADD_KEYS[key]) * Perks.CAP + 1e-6, "%s.%s +%.2f is at most 15 %% of %.2f" % [s, key, float(v), float(ADD_KEYS[key])])
			elif key in ON_KEYS:
				_check(v is bool and bool(v), "%s.%s is a switch" % [s, key])
			else:
				_check(key in EXEMPT_ADD, "%s.%s is a key the test knows (MUL_KEYS / ADD_KEYS / ON_KEYS / EXEMPT_ADD)" % [s, key])
	_check(classes == 15, "the fifteen class perks (%d)" % classes)
	_check(allies == 12, "the twelve ally abilities (%d)" % allies)
	_check(Perks.describe("ally.phuc_1") == "Mối ruột (Phúc bậc 1): đồ ăn vỉa hè rẻ hơn 15 %", "describe: name (from): line (%s)" % Perks.describe("ally.phuc_1"))
	_check(Perks.describe("buff.x") == "buff.x", "describe: an unknown source reads as its id")
	Perks.hold("bike.test_po", {"bike_top_speed": 1.05, "line": "Pô độ cấp 1: xe chạy nhanh hơn 5 %"})
	_check(Perks.describe("bike.test_po") == "Pô độ cấp 1: xe chạy nhanh hơn 5 %", "describe: a row without a name reads as its line (%s)" % Perks.describe("bike.test_po"))
	Perks.release("bike.test_po")
	Perks.enabled = true
	Progress.reset_for_test()
	Progress.path = TmpUser.file("perks_shipped.cfg")
	for key: String in MUL_KEYS:
		_check(Perks.mul(key) == 1.0, "nothing owned: mul %s neutral" % key)
	for key2: Variant in ADD_KEYS.keys():
		_check(Perks.add(String(key2)) == 0.0, "nothing owned: add %s neutral" % key2)
	for key3: String in ON_KEYS:
		_check(not Perks.on(key3), "nothing owned: on %s off" % key3)
	var row_i: int = 0
	for src2: Variant in t.keys():
		Progress.reset_for_test()
		row_i += 1
		Progress.path = TmpUser.file("perks_shipped_%d.cfg" % row_i)   # a new file per row: only src2 owned (not the rows before)
		Progress.unlock(String(src2), true)
		var row2: Dictionary = t[src2]
		for k2: Variant in row2.keys():
			var key4: String = String(k2)
			if key4 in Perks.META:
				continue
			var v2: Variant = row2[k2]
			if key4 in MUL_KEYS:
				_check(is_equal_approx(Perks.mul(key4), float(v2)), "%s owned: mul %s = %.2f" % [src2, key4, Perks.mul(key4)])
			elif key4 in ON_KEYS:
				_check(Perks.on(key4), "%s owned: on %s" % [src2, key4])
			else:
				_check(is_equal_approx(Perks.add(key4), float(v2)), "%s owned: add %s = %.2f" % [src2, key4, Perks.add(key4)])
	Progress.reset_for_test()
	Perks.enabled = false


## w9-allies read lines (spec 7.4): Perks on, a fresh registry owning only `src` ("" = nothing owned).
func _own(src: String) -> void:
	Progress.reset_for_test()
	_own_n += 1
	Progress.path = TmpUser.file("perks_reads_%d.cfg" % _own_n)   # a new file each time: the registry reloads from disk
	Perks.reset()
	Perks.enabled = true
	if src != "":
		Progress.unlock(src, true)


## One case per consumer file (each commit of task 6 and 7 adds its own).
func _reads() -> void:
	_read_wanted()
	_own("")
	_check(CommunityService.start_bags() == CommunityService.BAGS, "CommunityService: 8 bags with nothing owned")
	_own("perk.coi_thi_3")
	_check(CommunityService.start_bags() == 7, "CommunityService: Biên bản gọn, 7 bags (%d)" % CommunityService.start_bags())
	_read_choice()
	_read_qte()
	_read_hack()
	_read_combat()
	_read_player_combat()
	_read_stamina()
	_own("")
	var st0: float = MissionStakeout.steady_s()
	_own("perk.coi_thi_1")
	_check(is_equal_approx(MissionStakeout.steady_s(), st0 * 0.85), "MissionStakeout: Coi thi 1, the camera steadies 15 %% sooner")
	_read_mission()
	_read_trace()
	_read_stealth_meters()
	_own("")
	_check(is_equal_approx(MissionSneak.patrol_sight(), HorrorStalker.SIGHT), "MissionSneak: the patrol sight as tuned with nothing owned")
	_own("perk.lop_hoc_5")
	_check(is_equal_approx(MissionSneak.patrol_sight(), HorrorStalker.SIGHT * sqrt(0.85)) and is_equal_approx(MissionSneak.patrol_sight(10.0), 10.0 * sqrt(0.85)), "MissionSneak: Lớp học 5, the guards' cone 15 %% smaller in area (reach x0.92, wave8 balance)")
	_own("")
	var hp0: float = MissionTowerTyping.load_hp()
	_own("perk.do_an_3")
	_check(is_equal_approx(MissionTowerTyping.load_hp(), hp0 / 1.08), "MissionTowerTyping: Đồ án 3, the load 8 %% lighter (%.1f of %.1f)" % [MissionTowerTyping.load_hp(), hp0])
	_own("")
	_check(is_equal_approx(MissionHack.clock_s(90.0), 90.0), "MissionHack: 90 s with nothing owned")
	_own("ally.duy_3")
	_check(is_equal_approx(MissionHack.clock_s(90.0), 100.0), "MissionHack: Hotfix +10 s (%.1f)" % MissionHack.clock_s(90.0))
	_own("perk.do_an_3")
	_check(is_equal_approx(MissionHack.clock_s(90.0), 97.2), "MissionHack: Đồ án 3 +8 %% (%.1f)" % MissionHack.clock_s(90.0))
	Progress.unlock("ally.duy_3", true)
	_check(is_equal_approx(MissionHack.clock_s(90.0), 103.5), "MissionHack: both together stop at +15 %% (%.1f)" % MissionHack.clock_s(90.0))
	_own("")
	_check(TypingCore.damage("lag", true, 2) == 36 and TypingCore.damage("deadline", true, 1) == 48, "TypingCore: damage as tuned with nothing owned")
	_own("perk.do_an_1")
	_check(TypingCore.damage("lag", true, 2) == 41 and TypingCore.damage("bugs", true, 1) == 28, "TypingCore: Đồ án 1, short typed words +15 %% (%d)" % TypingCore.damage("lag", true, 2))
	_check(TypingCore.damage("deadline", true, 1) == 48 and TypingCore.damage("lag", false, 2) == 12, "TypingCore: long words and words not typed unchanged")
	_check(TypingCore.damage("lag", true, 2, false) == 36, "TypingCore: no Đồ án 1 for the story terminal (short_perk false, wave8 balance)")
	_own("")
	var r0: float = BulletTime.refill_rate()
	_own("perk.do_an_5")
	_check(is_equal_approx(BulletTime.refill_rate(), r0 * 1.15), "BulletTime: Đồ án 5 refills Focus 15 %% faster (%.2f)" % BulletTime.refill_rate())
	_own("")
	Perks.enabled = false


func _read_hack() -> void:
	var h := StoryHack.new()
	h.manual = true
	root.add_child(h)
	_own("")
	h.start()
	h.combo = 5
	_check(h.type_char("#") == "typo" and h.combo == 0, "StoryHack: a typo resets the combo with nothing owned")
	_own("ally.duy_3")
	h.start()
	h.combo = 5
	h.type_char("#")
	_check(h.combo == 0, "StoryHack: Hotfix's typo shield is Màn 6's, a story typo resets the combo (wave8 balance)")
	h.queue_free()


## A stand-in host (the members StoryMission and StealthTrace read) built from source: no FreeRoam needed.
func _fake_roam() -> Node3D:
	var gs := GDScript.new()
	gs.source_code = "extends Node3D
var combat: PlayerCombat = null
var mounted: bool = false
var blip_sources: Array[Node] = []
"
	gs.reload()
	var r: Node3D = Node3D.new()
	r.set_script(gs)
	root.add_child(r)
	return r


func _read_mission() -> void:
	var r: Node3D = _fake_roam()
	var c := PlayerCombat.new()
	r.set("combat", c)
	r.add_child(c)
	var d: Node = StubDirector.new()
	root.add_child(d)
	d.set("day", 3)
	_own("")
	var m := StoryMission.new()
	m.setup(r, {"id": "perks_test"}, {"manual": true, "director": d})
	r.add_child(m)
	m.begin()
	c.hp = 0.0
	c.state = PlayerCombat.St.DOWN
	c.down.emit()
	_check(m.revives == 0 and c.is_down(), "StoryMission: a knock-out stays a knock-out without Chí cốt")
	m.abort()
	_own("ally.phuc_3")
	var m2 := StoryMission.new()
	m2.setup(r, {"id": "perks_test"}, {"manual": true, "director": d})
	r.add_child(m2)
	m2.begin()
	c.down.emit()
	_check(m2.revives == 1 and not c.is_down() and is_equal_approx(c.hp, StoryMission.REVIVE_HP) and int(m2.stats.get("fails", 0)) == 1 and m2.fails == 1 and int(m2.stats["revives"]) == 1, "StoryMission: Chí cốt pulls the hero up with 40 HP; the rank counts one fail (spec 6.2)")
	_check(m2.state == "running" and int(d.get("week")["revive_day"]) == 3, "StoryMission: the mission goes on; today's revive is used")
	c.state = PlayerCombat.St.DOWN
	c.down.emit()
	_check(m2.revives == 1 and c.is_down(), "StoryMission: once per story day")
	m2.abort()
	d.set("day", 4)
	var m3 := StoryMission.new()
	m3.setup(r, {"id": "perks_test"}, {"manual": true, "director": d})
	r.add_child(m3)
	m3.begin()
	c.down.emit()
	_check(m3.revives == 1, "StoryMission: a new day, a new revive")
	m3.abort()
	_check(not c.down.is_connected(m3._on_player_down), "StoryMission: the hook goes with the mission")
	d.queue_free()
	r.queue_free()


func _read_trace() -> void:
	var r: Node3D = _fake_roam()
	var gs := GDScript.new()
	gs.source_code = "extends StoryMission
var gl: Array = []
func stealth_guards() -> Array:
	return gl
"
	gs.reload()
	var g1 := Node3D.new()
	var g2 := Node3D.new()
	r.add_child(g1)
	r.add_child(g2)
	g1.position = Vector3(5.0, 0.0, 0.0)
	g2.position = Vector3(30.0, 0.0, 0.0)
	_own("")
	var m: StoryMission = StoryMission.new()
	m.set_script(gs)
	m.set("gl", [g1, g2])
	m.setup(r, {"id": "perks_test"}, {"manual": true})
	r.add_child(m)
	m.begin()
	_check(m.find_child("StealthTrace", false, false) == null, "StealthTrace: no trace without Trace")
	m.abort()
	_own("ally.duy_1")
	var m2: StoryMission = StoryMission.new()
	m2.set_script(gs)
	m2.set("gl", [g1, g2])
	m2.setup(r, {"id": "perks_test"}, {"manual": true})
	r.add_child(m2)
	m2.begin()
	var t: StealthTrace = m2.find_child("StealthTrace", false, false) as StealthTrace
	if _check(t != null, "StealthTrace: Trace on a stealth mission"):
		t.focus = r
		t.check()
		_check(t.shown() == 1 and (r.get("blip_sources") as Array).has(t) and t.blips().size() == 2, "StealthTrace: the near guard marked through walls, both on the radar")
		g2.position = Vector3(12.0, 0.0, 0.0)
		t.check()
		_check(t.shown() == 2, "StealthTrace: a guard walking within 20 m gets his marker")
		m2.abort()
		_check(t.blips().is_empty(), "StealthTrace: nothing once the mission is over")
	r.queue_free()


func _read_combat() -> void:
	_own("")
	var pb: float = CombatData.perfect_block_s()
	_own("perk.vovinam_3")
	_check(is_equal_approx(CombatData.perfect_block_s(), pb + 0.04), "CombatData: Vovinam 3 widens the counter window (%.3f from %.3f)" % [CombatData.perfect_block_s(), pb])


func _read_player_combat() -> void:
	var c := PlayerCombat.new()
	_own("")
	c.revive()
	_check(is_equal_approx(c.max_hp, CombatData.PLAYER_HP) and is_equal_approx(c.hp, CombatData.PLAYER_HP), "PlayerCombat: 100 HP with nothing owned")
	_own("perk.can_tin_5")
	c.revive()
	_check(is_equal_approx(c.max_hp, 115.0) and is_equal_approx(c.hp, 115.0), "PlayerCombat: Căn tin 5, a fight starts at 115 HP (%.0f)" % c.max_hp)
	Perks.hold("buff.test_com_tam", {"max_hp": 10.0})
	c.revive()
	_check(is_equal_approx(c.max_hp, 115.0), "PlayerCombat: max_hp stacks only to the 15 %% cap (%.0f)" % c.max_hp)
	Perks.release("buff.test_com_tam")
	c.revive(40.0)
	_check(is_equal_approx(c.hp, 40.0), "PlayerCombat: revive(hp) still sets that hp")
	# review S1: the effective HP (max / damage factor) stays at or under 115 with every survival key; the hit goes
	# through _take_damage (a gunfire hit: no hitstop) on a combat with a player
	var pl := ThirdPersonController.new()
	root.add_child(pl)
	var hc := PlayerCombat.new()
	hc.player = pl
	root.add_child(hc)
	hc.set_physics_process(false)
	_own("")
	hc.revive()
	hc._take_damage(10.0, null, false, true)
	_check(is_equal_approx(hc.hp, 90.0) and is_equal_approx(hc.effective_hp(), 100.0), "PlayerCombat._take_damage: full damage, 100 effective HP with nothing owned (%.1f)" % hc.hp)
	Perks.hold("buff.test_bun_bo", {"dmg_taken": 0.9})
	hc.revive()
	hc._take_damage(10.0, null, false, true)
	_check(is_equal_approx(hc.hp, 91.0) and hc.effective_hp() <= 115.0 + 1e-3, "PlayerCombat._take_damage: Bún bò alone takes 90 %% (%.1f, %.1f effective)" % [hc.hp, hc.effective_hp()])
	_own("perk.can_tin_5")
	Perks.hold("buff.test_bun_bo", {"dmg_taken": 0.85})
	hc.revive()
	hc._take_damage(10.0, null, false, true)
	_check(is_equal_approx(hc.hp, 105.0) and is_equal_approx(hc.effective_hp(), 115.0), "PlayerCombat._take_damage: 115 HP with x0.85 still soaks only 115 (%.1f, %.1f effective)" % [hc.hp, hc.effective_hp()])
	Perks.release("buff.test_bun_bo")
	# MissionBossDark: two missed dodges put him down on Thường, one does not, with every survival combination
	for combo: Array in [["", 1.0], ["", 0.9], ["perk.can_tin_5", 1.0], ["perk.can_tin_5", 0.85]]:
		_own(String(combo[0]))
		if float(combo[1]) < 1.0:
			Perks.hold("buff.test_bun_bo", {"dmg_taken": float(combo[1])})
		hc.revive()
		var hit: float = MissionBossDark.hit_damage(hc, false) * hc.dmg_factor()
		_check(hit < hc.max_hp and hit * 2.0 >= hc.max_hp - 1e-3, "MissionBossDark: two hits down, not one (%s x%.2f: %.1f a hit of %.0f HP)" % [combo[0], float(combo[1]), hit, hc.max_hp])
		Perks.release("buff.test_bun_bo")
	_wolf_heavies(hc, pl)
	_read_strikes(hc, pl)
	hc.queue_free()
	pl.queue_free()
	# review S5: a max_hp change outside a fight applies at once (the frame sees Perks.revision move)
	_own("")
	c.revive()
	var rev0: int = Perks.revision
	Perks.hold("buff.test_com_tam", {"max_hp": 10.0})
	_check(Perks.revision != rev0, "Perks.revision moves on hold")
	c._physics_process(1.0 / 60.0)
	_check(is_equal_approx(c.max_hp, 110.0) and is_equal_approx(c.hp, 100.0), "PlayerCombat: Cơm tấm eaten in free roam raises the max at once (%.0f / %.0f)" % [c.hp, c.max_hp])
	c.hp = 110.0
	Perks.release("buff.test_com_tam")
	c._physics_process(1.0 / 60.0)
	_check(is_equal_approx(c.max_hp, 100.0) and is_equal_approx(c.hp, 100.0), "PlayerCombat: the buff ends: the max drops and hp is clamped (%.0f / %.0f)" % [c.hp, c.max_hp])
	c.free()


## Review S8: the stand-in enemy PlayerCombat strikes, finishes and throws (records what it got; hp it loses).
func _dummy(at: Vector3) -> Node3D:
	var gs := GDScript.new()
	gs.source_code = "extends Node3D\nvar hp: float = 100.0\nvar got_dmg: float = 0.0\nvar got_kind: String = \"\"\n" \
		+ "func is_hostile() -> bool:\n\treturn true\n" \
		+ "func take_strike(info: Dictionary) -> String:\n\tgot_dmg = float(info[\"dmg\"])\n\thp -= got_dmg\n\treturn \"hit\"\n" \
		+ "func take_finisher_start(_c: Object) -> bool:\n\treturn true\n" \
		+ "func take_finisher(kind: String, _from: Vector3) -> String:\n\tgot_kind = kind\n\thp -= 35.0\n\treturn \"knockdown\"\n" \
		+ "func take_grab(_c: Object) -> bool:\n\treturn true\n" \
		+ "func take_throw(_d: Vector3, _from: Vector3) -> String:\n\thp -= 14.0\n\treturn \"thrown\"\n"
	gs.reload()
	var e := Node3D.new()
	e.set_script(gs)
	root.add_child(e)
	e.global_position = at
	return e


## Review S8: finisher_dmg, throw_dmg, finisher_21, melee_dmg and regen_rate through PlayerCombat's own paths.
## wave8: Sói Xám's heavies count in hits (MissionFight.HEAVY_IN_HITS): through MeleeEnemy._strike they take the same
## share of the bar with every survival combination; a heavy of a d1 courier still shrinks with Bún bò.
func _wolf_heavies(hc: PlayerCombat, pl: ThirdPersonController) -> void:
	var wolf := MeleeEnemy.new()
	wolf.setup("soi_xam", MissionFight.tuned("d2", "soi_xam"))
	root.add_child(wolf)
	wolf.set_physics_process(false)
	wolf.combat = hc
	wolf.global_position = pl.global_position                # under 5 cm: no facing check
	var share: float = float(wolf.stats["heavy_dmg"]) / CombatData.PLAYER_HP
	for combo: Array in [["", 1.0], ["", 0.9], ["perk.can_tin_5", 1.0], ["perk.can_tin_5", 0.85]]:
		_own(String(combo[0]))
		if float(combo[1]) < 1.0:
			Perks.hold("buff.test_bun_bo", {"dmg_taken": float(combo[1])})
		hc.revive()
		pl.move_state = "GROUND"
		wolf.attack_kind = "heavy"
		wolf._strike()
		var took: float = (hc.max_hp - hc.hp) / hc.max_hp
		_check(is_equal_approx(took, share), "MeleeEnemy: Sói Xám's heavy takes %.0f %% of the bar (%s x%.2f: %.1f %%)" % [share * 100.0, combo[0], float(combo[1]), took * 100.0])
		Perks.release("buff.test_bun_bo")
	_check(not (MissionFight.tuned("d1", "courier")["stats"] as Dictionary).has("heavy_in_hits"), "MissionFight: only d2's heavies count in hits")
	_own("")
	hc.revive()
	pl.move_state = "GROUND"
	wolf.queue_free()


func _read_strikes(hc: PlayerCombat, _pl: ThirdPersonController) -> void:
	var front := Vector3(0.0, 0.0, -1.0)   # the player faces -Z
	for case: Array in [["", 65.0, 86.0, "sweep"], ["perk.vovinam_1", 60.0, 86.0, "sweep"], ["perk.vovinam_5", 65.0, 84.0, "21"]]:
		_own(String(case[0]))
		hc.revive()
		hc.last_fn = func(_e: Object) -> bool: return true
		hc.finishers = 1                                     # an odd count: a sweep (no hip-throw pose needed)
		var e: Node3D = _dummy(front)
		hc._start_finisher(e)
		hc.state_t = CombatData.FINISHER_IMPACT
		hc._finishing()
		_check(is_equal_approx(float(e.get("hp")), float(case[1])) and String(e.get("got_kind")) == String(case[3]), "PlayerCombat finisher %s: the enemy at %.0f HP, kind %s (%.0f, %s)" % [case[0], float(case[1]), case[3], float(e.get("hp")), e.get("got_kind")])
		hc._to_idle()
		var e2: Node3D = _dummy(front)
		hc._start_throw(e2)
		hc.state_t = CombatData.THROW_IMPACT
		hc._throwing()
		_check(is_equal_approx(float(e2.get("hp")), float(case[2])), "PlayerCombat throw %s: the enemy at %.0f HP (%.0f)" % [case[0], float(case[2]), float(e2.get("hp"))])
		hc._to_idle()
		e.queue_free()
		e2.queue_free()
	hc.last_fn = Callable()
	# melee_dmg: a jab on the strike target
	for mul: float in [1.0, 1.1]:
		_own("")
		if mul > 1.0:
			Perks.hold("buff.test_melee", {"melee_dmg": mul})
		hc.revive()
		var e3: Node3D = _dummy(front)
		hc.state = PlayerCombat.St.LIGHT
		hc.move = CombatData.LIGHT[0]
		hc.strike_target = e3
		hc._resolve_hit()
		_check(is_equal_approx(float(e3.get("got_dmg")), float(CombatData.LIGHT[0]["dmg"]) * mul), "PlayerCombat: a jab deals x%.2f (%.1f)" % [mul, float(e3.get("got_dmg"))])
		hc.strike_target = null
		hc._to_idle()
		e3.queue_free()
		Perks.release("buff.test_melee")
	# regen_rate: one second of regeneration after the delay
	for mul2: float in [1.0, 1.15]:
		_own("")
		if mul2 > 1.0:
			Perks.hold("buff.test_banh_mi", {"regen_rate": mul2})
		hc.revive(50.0)
		hc.since_damage = 99.0
		hc.blocked_fn = func() -> bool: return true          # the frame does nothing but the bookkeeping
		hc._physics_process(1.0)
		_check(is_equal_approx(hc.hp, 50.0 + CombatData.REGEN_RATE * mul2), "PlayerCombat: regeneration x%.2f (%.1f)" % [mul2, hc.hp])
		Perks.release("buff.test_banh_mi")
	hc.blocked_fn = Callable()


func _read_stamina() -> void:
	var p := ThirdPersonController.new()
	p.horizontal_speed = 6.0
	_own("")
	p.stamina = 1.0
	p._update_stamina(1.0, true)
	var drain0: float = 1.0 - p.stamina
	_own("perk.lop_hoc_3")
	p.stamina = 1.0
	p._update_stamina(1.0, true)
	_check(is_equal_approx(1.0 - p.stamina, drain0 / 1.15), "ThirdPersonController: Lớp học 3, the sprint lasts 15 %% longer")
	_own("")
	p.stamina = 0.2
	p._update_stamina(5.0, false)          # the regeneration delay
	var s0: float = p.stamina
	p._update_stamina(0.5, false)
	var regen0: float = p.stamina - s0
	Perks.hold("buff.test_nuoc_mia", {"stamina_regen": 1.15})
	p.stamina = s0
	p._update_stamina(0.5, false)
	_check(regen0 > 0.0 and is_equal_approx(p.stamina - s0, regen0 * 1.15), "ThirdPersonController: Nước mía, stamina back 15 %% faster (%.4f from %.4f)" % [p.stamina - s0, regen0])
	Perks.release("buff.test_nuoc_mia")
	p.free()


## Review S8: stealth_detect in the stake-out's suspicion and the back room's meter.
func _read_stealth_meters() -> void:
	for case: Array in [["", 1.0], ["perk.lop_hoc_5", 0.85]]:
		_own(String(case[0]))
		var so := MissionStakeout.new()
		so.add_suspicion(10.0)
		_check(is_equal_approx(so.suspicion, 10.0 * float(case[1])), "MissionStakeout: suspicion +10 fills %.1f (%.2f)" % [10.0 * float(case[1]), so.suspicion])
		so.add_suspicion(-20.0)
		_check(so.suspicion == 0.0, "MissionStakeout: a cooling is not scaled")
		so.free()
		var br := MissionBackroom.new()
		var g := Node3D.new()
		var pl := ThirdPersonController.new()
		root.add_child(g)
		root.add_child(pl)
		pl.global_position = Vector3(0.0, 0.0, -3.0)         # in front of the guard (he looks down -Z), 3 m
		br.guard = g
		br.player = pl
		br.guard_tag = Label3D.new()
		br._sight_check(0.1)
		_check(is_equal_approx(br.sus, 0.1 / br.see_grace() * float(case[1])), "MissionBackroom: in sight 0.1 s fills %.3f (%.3f)" % [0.1 / br.see_grace() * float(case[1]), br.sus])
		br.guard_tag.free()
		br.free()
		g.queue_free()
		pl.queue_free()


func _read_qte() -> void:
	var q := SwordQTE.new()
	root.add_child(q)
	_own("")
	q.start(SwordQTE.PROMPTS, 0.9)
	_check(is_equal_approx(q.window, 0.9), "SwordQTE: the window as the duel sets it with nothing owned")
	_own("ally.linh_2")
	q.start(SwordQTE.PROMPTS, 0.9)
	_check(is_equal_approx(q.window, 0.9 * 1.15), "SwordQTE: Linh 2 widens it 15 %% (%.3f)" % q.window)
	q.queue_free()


func _read_choice() -> void:
	var def: Dictionary = (CineTimeline.load_slot("cine_d1_choice").choice_def as Dictionary).duplicate(true)
	def["record"] = false
	_own("")
	var c0: StoryChoice = StoryChoice.open(root, def, true)
	_check(is_equal_approx(c0.timeout, StoryChoice.TIMEOUT), "StoryChoice: 10 s with nothing owned")
	c0.queue_free()
	_own("ally.linh_2")
	var c: StoryChoice = StoryChoice.open(root, def.duplicate(true), true)
	c.step(12.0)
	_check(is_equal_approx(c.timeout, 15.0) and not c.timed_out and is_equal_approx(c.remaining(), 3.0), "StoryChoice: Linh 2 gives 5 more seconds (%.1f)" % c.timeout)
	c.step(3.5)
	_check(c.timed_out, "StoryChoice: and still times out after them")
	c.queue_free()
	paused = false


func _read_wanted() -> void:
	var w := WantedDirector.new()
	root.add_child(w)
	w.set_physics_process(false)
	w.is_campus_fn = func(_p: Vector3) -> bool: return true
	w.setup({"is_campus_fn": w.is_campus_fn})
	w.stars = 2
	_own("")
	var lose0: float = w.lose_s()
	var r0: float = w.search_radius()
	_check(is_equal_approx(lose0, 20.0) and is_equal_approx(r0, 40.0), "WantedDirector: nothing owned, LOSE_S and SEARCH_R as tuned")
	_own("ally.duy_2")
	_check(is_equal_approx(w.lose_s(), 20.0 * 0.85), "WantedDirector: Camera phường loses stars 15 %% sooner (%.2f)" % w.lose_s())
	_own("perk.coi_thi_5")
	_check(is_equal_approx(w.search_radius(), 40.0 * 0.85), "WantedDirector: Coi thi 5 shrinks the search circle (%.2f)" % w.search_radius())
	w.stars = 1
	_own("")
	_check(not w.star1_safe() and is_equal_approx(w.lose_s(), 12.0), "WantedDirector: one star on campus is a real chase without Người nhà")
	_own("ally.bay_1")
	_check(w.star1_safe() and is_equal_approx(w.lose_s(), 6.0), "WantedDirector: Người nhà, a telling-off that fades twice as fast (%.2f)" % w.lose_s())
	w.stars = 2
	_check(not w.star1_safe(), "WantedDirector: Người nhà only covers the first star")
	w.stars = 1
	w.is_campus_fn = func(_p: Vector3) -> bool: return false
	_check(not w.star1_safe(), "WantedDirector: Người nhà only on campus")
	_own("ally.duy_2")
	var o := Officer.new()
	w._officers.append(o)
	w.add_child(o)
	o.global_position = Vector3(3.0, 0.0, 4.0)
	_check(w.blips().size() == 1 and w.blips()[0]["pos"] == Vector2(3.0, 4.0), "WantedDirector: Camera phường shows the pursuers on the radar")
	_own("")
	_check(w.blips().is_empty(), "WantedDirector: no pursuer blips without Camera phường")
	w.queue_free()
	_read_wanted_safe()


## Review S8: Người nhà's one star on campus: no catch check and no spawn budget (the real chase has both).
func _read_wanted_safe() -> void:
	var gs := GDScript.new()
	gs.source_code = "extends WantedDirector\nvar catch_calls: int = 0\nfunc _check_catch(_d: float) -> void:\n\tcatch_calls += 1\n"
	gs.reload()
	for case: Array in [["", 1, true], ["ally.bay_1", 0, false]]:
		_own(String(case[0]))
		var w: WantedDirector = WantedDirector.new()
		w.set_script(gs)
		root.add_child(w)
		w.set_physics_process(false)
		w.is_campus_fn = func(_p: Vector3) -> bool: return true
		w.setup({"is_campus_fn": w.is_campus_fn})
		w.stars = 1
		w.spawning = false                                  # tick() itself spawns nobody here
		w.tick(0.1)
		_check(int(w.get("catch_calls")) == int(case[1]), "WantedDirector %s: the catch check runs %d time(s) (%d)" % [case[0], int(case[1]), int(w.get("catch_calls"))])
		w.spawning = true
		w._spawn_budget = 0
		w._maintain()
		_check((w._spawn_budget > 0) == bool(case[2]), "WantedDirector %s: spawns %s" % [case[0], "budgeted" if bool(case[2]) else "none"])
		w._spawn_budget = 0
		w.queue_free()


static func _has_emoji(s: String) -> bool:
	for i: int in s.length():
		var c: int = s.unicode_at(i)
		if c >= 0x1F000 or (c >= 0x2600 and c <= 0x27BF):
			return true
	return false


func _run() -> void:
	_check(not Perks.enabled, "headless: Perks.enabled is false by default")
	_shipped_table()
	_reads()
	# w9-shops: the food buffs and the top-speed tiers are multipliers within 10 % each (spec 12.1, 12.2)
	var shop_ok: bool = true
	for src: Variant in Perks.TABLE.keys():
		if String(src).begins_with("buff.") or String(src).begins_with("bike.po_"):
			for key: Variant in (Perks.TABLE[src] as Dictionary).keys():
				var v: Variant = Perks.TABLE[src][key]
				if (v is float) and key != "max_hp" and absf(float(v) - 1.0) > 0.1 + 1e-6:
					shop_ok = false
	_check(shop_ok, "the food and top-speed multipliers are within 10 %")
	Perks.table = {}   # the mechanism on an empty table, as in Wave 8
	_neutral("off")
	Perks.enabled = true
	_neutral("on, empty table")
	_check(Perks.active_sources().is_empty(), "no active source")
	# a test table on a temp registry
	Progress.reset_for_test()
	Progress.path = TmpUser.file("perks_profile.cfg")
	Perks.table = {
		"perk.a": {"finisher_dmg": 2.0, "stall_price": 0.9},
		"perk.b": {"finisher_dmg": 1.5, "stall_price": 0.8, "dash_in": true},
		"buff.tra_da": {"stamina_regen": 0.1},
	}
	_neutral("test table, nothing owned")
	Progress.unlock("perk.a")
	_check(is_equal_approx(Perks.add("finisher_dmg"), 2.0) and is_equal_approx(Perks.mul("stall_price"), 0.9), "an owned source counts at once (cache follows the unlock)")
	_check(not Perks.on("dash_in"), "a switch of a source not owned is off")
	Progress.unlock("perk.b")
	_check(is_equal_approx(Perks.add("finisher_dmg"), 3.5), "add sums the sources (%.2f)" % Perks.add("finisher_dmg"))
	_check(is_equal_approx(Perks.mul("stall_price"), 1.0 - Perks.CAP), "mul is clamped to the 15 %% cap (%.3f)" % Perks.mul("stall_price"))
	_check(Perks.on("dash_in"), "on: a true value switches on")
	_check(Perks.add("stamina_regen") == 0.0, "a runtime source is off until held")
	Perks.hold("buff.tra_da")
	_check(is_equal_approx(Perks.add("stamina_regen"), 0.1), "hold: the table's row counts")
	Perks.hold("buff.banh_mi", {"stamina_regen": 0.05})
	_check(is_equal_approx(Perks.add("stamina_regen"), 0.15), "hold with values")
	_check(Perks.active_sources() == PackedStringArray(["buff.banh_mi", "buff.tra_da", "perk.a", "perk.b"]), "active sources (%s)" % str(Perks.active_sources()))
	Perks.release("buff.tra_da")
	Perks.release("buff.banh_mi")
	_check(Perks.add("stamina_regen") == 0.0, "release turns it off")
	Perks.enabled = false
	_neutral("off with owned sources")
	_check(Perks.active_sources().is_empty(), "off: no active source")
	Perks.reset()
	Perks.enabled = false
	Progress.path = Progress.PATH
	Progress.reset_for_test()
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS: PERKS (neutral by default, sources, cap, runtime holds)")
		quit(0)
	else:
		print("FAILED: %d issues" % fails.size())
		quit(1)
