# File: res://tests/test_tutorials.gd
# The safe tutorials (Wave 9 stream dojo, spec 17.2):
#   1. WarmUp: one prompt at a time on Drill (untimed, at once), the banner with the move and its key, "ĐƯỢC!" when it
#      lands, the next after a short gap; the end marks the save flag (StoryDirector.flags).
#   2. A held [Tab] (tab_override) skips it: finished(skipped), the flag set too.
#   3. The Vovinam warm-up's padded partner: a real MeleeFight of one blue clone (AI off), the hero's real punches answer
#      "Đấm ba đòn"; the prompts are spec 17.2's five (MissionStakeout.MELEE_PROMPTS); the forklift's two lines
#      (MissionForklift.FORK_PROMPTS).
#   4. StoryRadio: Anh Duy's "Dịch:" line with a key shows first, at once (before the jargon types), and lights the radio
#      panel's border; a line without a key puts the panel back.
#   5. Day 7: a control card only where the scheme changes (StoryTower.card_scheme), a card for every scheme with its
#      text, the warehouse card carries the forklift lines; the card (StoryTower.build_card) fits the centre column
#      and lets the mouse through (StoryTower's own card, its CARD_S drop and cards_off: tests/test_story_day7.gd).
#   6. The hosts on the real missions (FreeRoam): a manual MissionForklift with opts "warmup": Alexander waits in HOLD,
#      a crate thrown at him and a front ram meanwhile are undone at its end, the held [Tab] ends it and he drives; a
#      retry's fresh boss drives too. A manual MissionStakeout with "warmup": its clock held at 0 while the warm-up runs,
#      from 0 after it, the roam's combat off again, and the warm-up lets go of the roam's PlayerCombat signals.
# Run: bash tools/gdtest.sh tests/test_tutorials.gd <log>
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
var failures: Array[String] = []
var sd: Node
var flags_saved: Dictionary = {}
var _ended: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> bool:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		failures.append(what)
	return ok


func _frames(n: int) -> void:
	for i: int in n:
		await physics_frame


func _secs(s: float) -> void:
	await _frames(int(ceil(s * 60.0)))


func _run() -> void:
	print("--- TEST THE SAFE TUTORIALS ---")
	sd = root.get_node("StoryDirector")
	sd.set("save_path", TmpUser.file("tut_save.cfg"))
	StoryChapters.unlocks_path = TmpUser.file("tut_unlocks.cfg")
	Progress.path = TmpUser.file("tut_profile.cfg")
	flags_saved = (sd.get("flags") as Dictionary).duplicate(true)
	Perks.enabled = false
	await _part_prompts()
	await _part_skip()
	await _part_partner()
	_part_lines()
	_part_radio()
	await _part_cards()
	await _part_hosts()
	sd.set("flags", flags_saved)
	Perks.enabled = true
	TmpUser.cleanup()
	if failures.is_empty():
		print("SUCCESS: tutorial checks passed")
		quit(0)
	else:
		print("FAILED: %d checks: %s" % [failures.size(), str(failures)])
		quit(1)


func _on_end(skipped: bool) -> void:
	_ended.append(skipped)


func _part_prompts() -> void:
	(sd.get("flags") as Dictionary).erase("tut_test")
	var hud := CanvasLayer.new()
	root.add_child(hud)
	var w := WarmUp.new()
	root.add_child(w)
	w.setup({"flag": "tut_test", "title": "THỬ", "hud": hud, "prompts": [
		{"id": "a", "say": "Bước một", "key": "[X]", "need": {"x": 1}},
		{"id": "b", "say": "Bước hai", "key": "[Y] x2", "need": {"y": 2}}]})
	_ended.clear()
	w.finished.connect(_on_end, CONNECT_ONE_SHOT)
	_check(not WarmUp.seen("tut_test"), "a new save has not seen the warm-up")
	w.start()
	await _frames(2)
	_check(w.current_id() == "a", "the first prompt opens at once (no demonstration)")
	_check(w.panel != null and w.panel.visible and w.say_label.text == "Bước một" and w.key_label.text == "[X]",
		"the banner shows the move and its key")
	await _secs(3.0)
	_check(w.current_id() == "a", "untimed: the prompt waits for the move")
	w.note("y")
	await _frames(2)
	_check(w.current_id() == "a", "another move does not answer it")
	w.note("x")
	await _frames(2)
	_check(w.key_label.text == String(WarmUp.T_OK), "the move landed: ĐƯỢC!")
	await _secs(WarmUp.GAP_S + 0.1)
	_check(w.current_id() == "b", "the next prompt after the gap")
	w.note("y")
	await _frames(2)
	_check(w.current_id() == "b" and _ended.is_empty(), "two of it needed: one is not enough")
	w.note("y")
	await _frames(3)
	_check(_ended.is_empty() and w.key_label.text == String(WarmUp.T_OK), "the last move lands: ĐƯỢC! stays a moment")
	await _secs(WarmUp.GAP_S + 0.1)
	_check(_ended == [false], "then finished, not skipped")
	_check(WarmUp.seen("tut_test"), "the save flag is set: it plays once per save")
	_check(int(w.result.get("answered", 0)) == 2 and not w.panel.visible, "the tally: two answered; the banner hides")
	w.queue_free()
	hud.queue_free()
	await _frames(2)


func _part_skip() -> void:
	(sd.get("flags") as Dictionary).erase("tut_test_skip")
	var w := WarmUp.new()
	root.add_child(w)
	w.setup({"flag": "tut_test_skip", "prompts": [{"id": "a", "say": "Bước một", "key": "[X]", "need": {"x": 1}}]})
	_ended.clear()
	w.finished.connect(_on_end, CONNECT_ONE_SHOT)
	w.start()
	await _frames(2)
	w.tab_override = true
	await _secs(WarmUp.HOLD_S * 0.5)
	_check(_ended.is_empty(), "a short tap of [Tab] does not skip")
	await _secs(WarmUp.HOLD_S * 0.5 + 0.1)
	_check(_ended == [true], "[Tab] held: skipped")
	_check(WarmUp.seen("tut_test_skip"), "skipped counts as seen")
	w.queue_free()
	await _frames(2)


func _part_partner() -> void:
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(40.0, 1.0, 40.0)
	cs.shape = bs
	cs.position = Vector3(0.0, -0.5, 0.0)
	ground.add_child(cs)
	root.add_child(ground)
	var pl := ThirdPersonController.new()
	pl.name = "Player"
	root.add_child(pl)
	pl.teleport(Vector3.ZERO, 0.0)
	await _frames(5)
	var k: Dictionary = (load("res://scripts/story/missions/MissionStakeout.gd") as GDScript).get_script_constant_map()
	var prompts: Array = k.get("MELEE_PROMPTS", [])
	var hud := CanvasLayer.new()
	root.add_child(hud)
	var w := WarmUp.new()
	root.add_child(w)
	w.setup({"flag": "tut_test_melee", "title": "CHÚ BẢY: Ra đòn thử chú coi.", "hud": hud, "prompts": prompts})
	w.melee(pl, null, Vector3(0.0, 0.0, -1.8))
	_check(w.partner != null and w.combat != null, "the padded partner stands in front of the hero")
	_check(w.partner != null and w.partner.label == WarmUp.T_PARTNER and not w.partner.ai,
		"the partner is the guard trainee, standing still (AI off)")
	w.start()
	await _frames(3)
	_check(w.current_id() == "punch3", "first prompt: Đấm ba đòn")
	for i: int in 3:
		w.combat.light_override = true
		await _secs(0.55)
	await _frames(4)
	_check(w.current_id() != "punch3", "three real punches on the partner answer it")
	await _secs(WarmUp.GAP_S + 0.1)
	_check(w.current_id() == "kick", "then: Đá tạt phá thủ (he raises his guard)")
	var hooked: Array = []
	var cb: PlayerCombat = w.combat
	w.finished.connect(func(_s: bool) -> void: hooked.append(cb.hp_changed.is_connected(w._on_hp_changed)
		or cb.hit_landed.is_connected(w._on_hit_landed) or cb.countered.is_connected(w._on_countered)
		or cb.finisher.is_connected(w._on_finisher)), CONNECT_ONE_SHOT)
	w.tab_override = true
	await _secs(WarmUp.HOLD_S + 0.2)
	_check(w.fight == null and not w.running(), "skipped: the partner and his fight are gone")
	_check(hooked == [false], "at its end the warm-up lets go of the PlayerCombat's signals (no HP floor after it)")
	w.queue_free()
	hud.queue_free()
	pl.queue_free()
	ground.queue_free()
	await _frames(3)


func _part_hosts() -> void:
	sd.set("flags", {})
	var fr: Node3D = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate()
	fr.set("crowd_enabled", false)
	root.add_child(fr)
	await _frames(20)
	# --- the forklift (Day 3's boss yard) ---
	var yard := LairYard.new()
	yard.build_in(fr)
	var mf := MissionForklift.new()
	fr.add_child(mf)
	mf.setup(fr, StoryMissions.beat("d3_boss"), {"manual": true, "warmup": true, "seed": 7, "level": yard,
		"points": yard.mission_points("forklift")})
	mf.begin()
	await _frames(3)
	var b: ForkliftBoss = mf.fight.boss as ForkliftBoss if mf.fight != null and mf.fight.boss != null else null
	_check(mf.warm != null and b != null and b.state_name() == "hold" and not b.ai,
		"the forklift warm-up runs while Alexander waits in his seat (HOLD)")
	for i: int in 30:
		mf.advance(1.0 / 60.0)
		await _frames(1)
	_check(b != null and b.state_name() == "hold" and mf.warm != null, "half a second in he still waits")
	if b == null or mf.warm == null:
		mf.abort()
		fr.queue_free()
		await _frames(3)
		return
	b.take_crate_hit(b.forklift.global_transform.basis.x)          # a crate on his side while he waits
	var hp_hit: float = b.hp
	var c3: PlayerCombat = mf.fight.combat
	var php0: float = c3.hp
	mf.fight.hit_player(b.forklift, 10.0)                            # a front ram: the player takes 10
	var php_hit: float = c3.hp
	mf.warm.tab_override = true
	await _secs(WarmUp.HOLD_S + 0.3)
	_check(mf.warm == null and b.ai and b.state_name() != "hold", "the held [Tab] ends it: he leaves HOLD and drives (%s)" % b.state_name())
	_check(hp_hit < b.max_hp and is_equal_approx(b.hp, b.max_hp) and b.crate_backs == 0,
		"the crate thrown at him in his seat is undone (%.0f -> %.0f of %.0f)" % [hp_hit, b.hp, b.max_hp])
	_check(php_hit < php0 and c3.hp >= php0, "the front ram's damage is undone (%.0f -> %.0f)" % [php_hit, c3.hp])
	mf.retry()
	await _frames(3)
	var b2: ForkliftBoss = mf.fight.boss as ForkliftBoss if mf.fight.boss != null else null
	_check(b2 != null and b2.ai and b2.state_name() != "hold", "a retry: the fresh boss drives too (%s)" % (b2.state_name() if b2 else "none"))
	mf.abort()
	yard.queue_free()
	await _frames(3)
	# --- the stake-out (Day 1) ---
	sd.set("flags", {})
	var rc: PlayerCombat = fr.get("combat")
	var so := MissionStakeout.new()
	fr.add_child(so)
	so.setup(fr, StoryMissions.beat("d1_stakeout"), {"manual": true, "warmup": true, "seed": 5})
	so.begin()
	await _frames(3)
	_check(so.warm != null and so.phase == "warmup" and rc != null and rc.enabled,
		"the stake-out opens on the Vovinam warm-up (the roam's combat on for it)")
	for i: int in 60:
		so.advance(1.0 / 60.0)
		await _frames(1)
	_check(so.clock == 0.0, "the stake-out's clock is held while the warm-up runs")
	if so.warm == null:
		so.abort()
		fr.queue_free()
		await _frames(3)
		return
	var w2: WarmUp = so.warm
	var hooked: Array = []
	w2.finished.connect(func(_s: bool) -> void: hooked.append(rc.hp_changed.is_connected(w2._on_hp_changed)
		or rc.hit_landed.is_connected(w2._on_hit_landed)), CONNECT_ONE_SHOT)
	w2.tab_override = true
	await _secs(WarmUp.HOLD_S + 0.3)
	_check(so.warm == null and so.phase == "act" and so.clock == 0.0 and not rc.enabled,
		"the held [Tab] ends it: the stake-out from 0, the roam's combat off again")
	_check(hooked == [false], "the warm-up lets go of the roam's PlayerCombat when it ends")
	for i: int in 30:
		so.advance(1.0 / 60.0)
		await _frames(1)
	_check(so.clock > 0.4, "then the stake-out's clock runs (%.2f s)" % so.clock)
	so.abort()
	fr.queue_free()
	await _frames(5)


func _part_lines() -> void:
	var k: Dictionary = (load("res://scripts/story/missions/MissionStakeout.gd") as GDScript).get_script_constant_map()
	var says: Array[String] = []
	for p: Variant in k.get("MELEE_PROMPTS", []):
		says.append(String((p as Dictionary)["say"]))
	_check(says == ["Đấm ba đòn", "Đá tạt phá thủ", "Đỡ rồi phản", "Đòn đỏ không đỡ được", "Hạ gục"],
		"the Vovinam warm-up: spec 17.2's five prompts (%s)" % str(says))
	_check(String(k.get("T_WARM_TITLE", "")).contains("Ra đòn thử chú coi."), "Chú Bảy: Ra đòn thử chú coi.")
	var f: Dictionary = (load("res://scripts/story/missions/MissionForklift.gd") as GDScript).get_script_constant_map()
	var fs: Array[String] = []
	for p2: Variant in f.get("FORK_PROMPTS", []):
		fs.append(String((p2 as Dictionary)["say"]))
	_check(fs == ["Nâng thùng", "Ném vào chồng thùng"], "the forklift warm-up: Nâng thùng, Ném vào chồng thùng")
	_check(String(f.get("WARM_FLAG", "")) == "tut_forklift", "its flag: tut_forklift")


func _part_radio() -> void:
	_check(StoryRadio.has_key("Giữ [X] đứng im"), "has_key: a bracketed key")
	_check(StoryRadio.has_key("Lên xe nâng [F]. Khi nó SƠ HỞ hoặc giơ càng, húc vào hông."), "has_key: [F] mid-sentence")
	_check(StoryRadio.has_key("giữ E bật cầu dao"), "has_key: giữ + one letter")
	_check(not StoryRadio.has_key("Chạy đi, nhanh lên!"), "has_key: no key")
	_check(not StoryRadio.has_key("Giữ Bình tĩnh"), "has_key: a capital word is not a key")
	var pc := PanelContainer.new()
	var base := StyleBoxFlat.new()
	base.border_color = Color("#3FF2FF")
	pc.add_theme_stylebox_override("panel", base)
	var lbl := Label.new()
	pc.add_child(lbl)
	root.add_child(pc)
	var r := StoryRadio.new()
	root.add_child(r)
	r.say(lbl, "anh_duy", "Bro chill, mannequin mode on, freeze như NPC lag đi e!", "Giữ [X] đứng im.")
	_check(r.key_first, "a keyed Dịch: the instruction comes first")
	_check(lbl.text.begins_with("Dịch: Giữ [X] đứng im.") and lbl.visible_characters > "Dịch: Giữ [X] đứng im.".length(),
		"the Dịch line shows at once, before the jargon types (%d chars shown)" % lbl.visible_characters)
	var sb: StyleBox = pc.get_theme_stylebox("panel")
	_check(sb is StyleBoxFlat and (sb as StyleBoxFlat).border_color == StoryRadio.KEY_BORDER, "the radio panel is lit")
	r.say(lbl, "anh_duy", "Ok ngon, vô rồi đó.", "Vào được rồi.")
	_check(not r.key_first and lbl.text.begins_with(StoryRadio.prefix("anh_duy")), "no key: the usual order")
	_check(pc.get_theme_stylebox("panel") == base, "the panel is back to its own style")
	r.say(lbl, "linh", "Giữ [X] đi.", "Giữ [X] đứng im.")
	_check(not r.key_first and lbl.text.begins_with(StoryRadio.prefix("linh")), "only Anh Duy's instructions move first")
	r.queue_free()
	pc.queue_free()


func _part_cards() -> void:
	var tasks: Array = StoryTower.MISSION_SCRIPTS.keys()
	var all_ok: bool = true
	for t: Variant in tasks:
		if StoryTower.card_scheme(String(t), "") == "":
			all_ok = false
	_check(all_ok, "every Day 7 floor has a control scheme and a card")
	_check(StoryTower.card_scheme("lasers", "foot") == "", "the same scheme as the last floor: no card (the lasers after the mannequins)")
	_check(StoryTower.card_scheme("boss_saber", "dark") == "sword", "a change of scheme: its card (the saber after the blackout)")
	_check(StoryTower.card_scheme("warehouse", "bike") == "forklift", "the warehouse after the parking deck: the forklift card")
	var texts_ok: bool = true
	for sch: Variant in StoryTower.CONTROL_CARDS.keys():
		var d: Dictionary = StoryTower.CONTROL_CARDS[sch]
		for key: String in ["name", "nick", "joke"]:
			var s: String = String(d.get(key, ""))
			if s == "" or s.contains("…"):
				texts_ok = false
			for i: int in s.length():
				if s.unicode_at(i) >= 0x2190 and s.unicode_at(i) != 0x00B7:   # arrows, symbols, emoji
					texts_ok = false
	_check(texts_ok, "every card: a name, a key line and a tip, plain text")
	var fk: Dictionary = StoryTower.CONTROL_CARDS["forklift"]
	_check(String(fk["nick"]).begins_with("Nâng thùng") and String(fk["joke"]).begins_with("Ném vào chồng thùng"),
		"the warehouse card carries the forklift lines")
	var host := CanvasLayer.new()
	root.add_child(host)
	var card: PanelContainer = StoryTower.build_card(StoryTower.CONTROL_CARDS["forklift"])
	host.add_child(card)
	await process_frame
	_check(card.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the control card lets the mouse through (a HUD panel)")
	var nm: Label = card.find_child("Name", true, false) as Label
	_check(nm != null and nm.text == "XE NÂNG", "its title: XE NÂNG")
	var w: float = 0.0
	for sch2: Variant in StoryTower.CONTROL_CARDS.keys():
		var c2: PanelContainer = StoryTower.build_card(StoryTower.CONTROL_CARDS[sch2])
		host.add_child(c2)
		w = maxf(w, c2.get_combined_minimum_size().x)
	_check(w <= 620.0, "every card fits HudSlots' 620 px centre column (%d px)" % int(w))
	host.queue_free()
	await process_frame
