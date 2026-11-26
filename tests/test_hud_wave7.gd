# File: res://tests/test_hud_wave7.gd
# Headless test of the Wave 7 HUD work (stream hud) that test_hud_overlap does not cover:
#   A  StoryRank.next_hint: the line "what the next rank needs" (one criterion's value when one is enough, two names
#      otherwise, the top-rank line at S, "" for an unranked beat); the value it names really reaches the next letter.
#   B  StoryRankCard: holds 8 s (not 2.5), a framed panel inside the screen, "QUA MÔN!" first, the next-rank line, plain
#      text, the dark backdrop, no sagging cue on C.
#   C  StoryFail: a tip for every ranked mission, the tip on the card, "CHẾ ĐỘ DỄ" only from the third fail, the button
#      switches Difficulty to Dễ and retries, the note on Dễ; the card fits the screen with the button.
#   D  Story free roam (FreeRoam in story mode, staged like tools/shots): the story column is top left with the day chip,
#      the objective (the largest plain text) and "Cách N m"; the edge marker tracks the story marker; the distance
#      follows the player; the FPS chip is off; the key strip fades after HINT_STAY_S and returns on a flash hint; the
#      radar keeps the BE6 to FPTU route only for a marker at one end of that road; the phone hides the roam HUD and holds
#      phone-text toasts; the world name labels hide under the map; a mission hold hides the free-roam layer and labels.
#   E  StoryRoam.distance_text.
#   F  The Dễ button restarts from the beat (fix round): three fails of the Day 5 duel in its lair scene, the button, the
#      new mission builds Za Mẫn with the Dễ HP; the fail count is per beat (leaving and coming back keeps it, a win
#      clears it).
#   G  The win under the rank card (fix round): the Day 1 brawl won in story free roam completes the beat and saves it
#      before the card closes (quitting under it keeps the win); under the card no walking, [M], [P] or [F]; the "after"
#      cinematic and the next beat wait until the card closes, then the cinematic plays.
# Run:  godot --headless --path . --script tests/test_hud_wave7.gd
extends SceneTree

const OpsScript: Script = preload("res://tools/shots/shot_ops.gd")

var sd: Node
var sm: Node
var fx: Node
var scene: Node = null
var places: Dictionary = {}
var free_cam: Camera3D = null
var holder: Node3D = null
var ops: RefCounted
var started: bool = false
var done: bool = false
var fails: int = 0
var checks: int = 0
var tmp: Array[String] = []
var retried: int = 0


func _initialize() -> void:
	sd = root.get_node_or_null("StoryDirector")
	sm = root.get_node_or_null("StageManager")
	fx = root.get_node_or_null("GameFX")
	var pid: int = OS.get_process_id()
	tmp = ["user://test_hud_wave7_settings_%d.cfg" % pid, "user://test_hud_wave7_story_%d.cfg" % pid,
		"user://test_hud_wave7_unlocks_%d.cfg" % pid, "user://test_hud_wave7_chapters_%d.cfg" % pid,
		"user://test_hud_wave7_backup_%d.cfg" % pid]
	fx.set("settings_path", tmp[0])
	sd.set("save_path", tmp[1])
	sd.set("nav_enabled", false)
	StoryChapters.unlocks_path = tmp[2]
	StoryChapters.chapters_path = tmp[3]
	StoryChapters.backup_path = tmp[4]
	root.size = Vector2i(1280, 720)
	print("--- TEST HUD WAVE 7 ---")


func frames(n: int) -> void:
	for i: int in range(n):
		await process_frame


func free_camera(_on: bool) -> void:
	pass


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("  ✗ ", msg)


func _process(_d: float) -> bool:
	if done:
		return true
	if not started:
		started = true
		_run()
	return false


static func plain(s: String) -> bool:
	for i: int in s.length():
		var c: int = s.unicode_at(i)
		if c == 0x2026 or (c >= 0x2600 and c <= 0x27BF) or c >= 0x1F000 or (c >= 0x2190 and c <= 0x21FF) or c == 0x2713 or c == 0x2717:
			return false
	return true


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ops = OpsScript.new()
	ops.set("t", self)
	await frames(2)
	_rank_hint()
	await _rank_card()
	await _fail_card()
	await _easy_restart()
	await _card_holds_win()
	_distance_text()
	await _story_roam()
	if scene != null and is_instance_valid(scene):
		await ops.call("close_session")
	Difficulty.set_easy(false)
	for p: String in tmp:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	print("  %d checks" % checks)
	if fails == 0:
		print("✅ SUCCESS: RANK CARD, FAIL CARD, STORY GUIDANCE, KEY STRIP, PHONE AND WORLD LABELS BEHAVE AS WAVE 7 SAYS")
	else:
		print("❌ FAILED: %d checks" % fails)
	done = true
	quit(0 if fails == 0 else 1)


# ---------------------------------------------------------------------------------------------------------------
func _rank_hint() -> void:
	print("  [part] A next-rank hint")
	# d3_gunfight: time [150, 350], dmg [50, 400], fails [0, 2], opt crane
	var ev: Dictionary = StoryRank.evaluate("d3_gunfight", {"time": 150.0, "dmg": 50.0, "fails": 0}, {"crane": true})
	_check(String(ev["letter"]) == "S" and StoryRank.next_hint(ev) == StoryRank.T_TOP, "S: the top-rank line (%s)" % StoryRank.next_hint(ev))
	# a slow but otherwise clean run: time is the one thing to fix
	var slow: Dictionary = StoryRank.evaluate("d3_gunfight", {"time": 340.0, "dmg": 50.0, "fails": 0}, {"crane": true})
	var h: String = StoryRank.next_hint(slow)
	_check(String(slow["letter"]) == "A" and h.begins_with("Lên hạng S: Thời gian dưới "), "A with a slow time: %s -> %s" % [slow["letter"], h])
	var clock: String = h.get_slice("dưới ", 1)
	var secs: float = float(clock.get_slice(":", 0)) * 60.0 + float(clock.get_slice(":", 1))
	var again: Dictionary = StoryRank.evaluate("d3_gunfight", {"time": secs - 1.0, "dmg": 50.0, "fails": 0}, {"crane": true})
	_check(String(again["letter"]) == "S", "the time it names (%s) really reaches S (got %s, score %.1f)" % [clock, again["letter"], float(again["score"])])
	# everything bad: one criterion is not enough, two are named
	var bad: Dictionary = StoryRank.evaluate("d3_gunfight", {"time": 400.0, "dmg": 450.0, "fails": 3}, {"crane": false})
	var hb: String = StoryRank.next_hint(bad)
	_check(String(bad["letter"]) == "C" and hb.begins_with("Lên hạng B: cải thiện ") and hb.contains(" và "), "C: two criteria named (%s)" % hb)
	_check(StoryRank.next_hint({"letter": "B", "lines": []}) == "" and StoryRank.next_hint(StoryRank.evaluate("d0_race", {})) == "", "no hint without a ranked beat")
	for id: String in StoryRank.MISSIONS.keys():
		var e: Dictionary = StoryRank.evaluate(id, {"time": 9999.0, "dmg": 9999.0, "fails": 9, "ko": 0}, {})
		var t: String = StoryRank.next_hint(e)
		_check(t != "" and plain(t) and not t.contains("%"), "%s: a plain hint (%s)" % [id, t])


func _rank_card() -> void:
	print("  [part] B rank card")
	_check(is_equal_approx(StoryRankCard.HOLD_S, 8.0), "the card holds 8 s (%.1f)" % StoryRankCard.HOLD_S)
	var ev: Dictionary = StoryRank.evaluate("d3_gunfight", {"time": 340.0, "dmg": 260.0, "fails": 1, "ko": 9}, {"crane": true})
	var probe := CanvasLayer.new()          # stands for a HUD layer under the card
	probe.layer = 3
	root.add_child(probe)
	var c: StoryRankCard = StoryRankCard.make(ev, "Đấu súng ở bến", "B")
	c.manual = true
	root.add_child(c)
	await frames(4)
	_check(probe.offset.y > 10000.0 and probe.visible, "the HUD layers under the card are moved off screen, not hidden (%s)" % probe.offset)
	var vp := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	_check(c.panel != null and vp.encloses(c.panel.get_global_rect()) and c.panel.get_global_rect().size.x >= 500.0, "a framed panel inside the screen (%s)" % (c.panel.get_global_rect() if c.panel else Rect2()))
	var labels: Array[String] = []
	for l: Node in c.find_children("*", "Label", true, false):
		labels.append((l as Label).text)
	_check(labels.size() > 3 and labels[0] == "QUA MÔN!", "the positive line comes first (%s)" % str(labels))
	_check(labels.has(c.next_text) and c.next_text.begins_with("Lên hạng "), "the next-rank line is on the card (%s)" % c.next_text)
	_check(labels.has("Thời gian: 5:40"), "the criteria lines (%s)" % str(c.line_texts))
	var bad: Array[String] = []
	for s: String in c.texts():
		if not plain(s):
			bad.append(s)
	_check(bad.is_empty(), "plain text (%s)" % str(bad))
	var dim: ColorRect = c.get_node_or_null("Dim") as ColorRect
	_check(dim != null and dim.color.a >= 0.6, "the world is dimmed behind the card (alpha %.2f)" % (dim.color.a if dim else 0.0))
	c.step(7.9)
	_check(c.is_open, "still open after 7.9 s")
	c.step(0.2)
	_check(not c.is_open, "closes by itself after 8 s")
	_check(probe.offset == Vector2.ZERO, "the HUD layers are back when the card closes (%s)" % probe.offset)
	await frames(2)
	# a card freed without closing: the manager brings the layers back
	var c2: StoryRankCard = StoryRankCard.make(ev, "x", "")
	c2.manual = true
	root.add_child(c2)
	await frames(2)
	_check(probe.offset.y > 10000.0, "a second card moves the layers again")
	c2.free()
	await frames(3)
	_check(probe.offset == Vector2.ZERO, "a freed card leaves no layer off screen (%s)" % probe.offset)
	probe.queue_free()
	# fix round: the attack clicks still going when the fight is won do not close the card on its first frame
	var c3: StoryRankCard = StoryRankCard.make(ev, "x", "")
	c3.manual = true
	root.add_child(c3)
	await frames(1)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	c3._input(click)
	var up: InputEventMouseButton = click.duplicate()
	up.pressed = false
	c3._input(up)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	c3._input(key)
	var key_up: InputEventKey = key.duplicate()
	key_up.pressed = false
	c3._input(key_up)
	_check(c3.is_open, "a click and [E] in the first %.1f s do not close the card" % StoryRankCard.ARM_S)
	c3.step(StoryRankCard.ARM_S + 0.05)
	c3._input(click)
	c3._input(up)
	_check(not c3.is_open, "after %.1f s a click closes it" % StoryRankCard.ARM_S)
	await frames(2)
	_check(StoryRankCard.card_cue("C").get_length() <= StoryRankCard.card_cue("B").get_length() + 0.01, "C plays one plain note, no sagging pair")


func _fail_card() -> void:
	print("  [part] C fail card")
	for id: String in StoryRank.MISSIONS.keys():
		if id == "d4_escape":
			continue                          # the Night Building has its own fail flow
		if id in StoryFail.NEVER_FAIL:
			_check(not StoryFail.TIPS.has(id), "no tip for %s, which never fails" % id)
			continue
		var tip: String = String(StoryFail.TIPS.get(id, ""))
		_check(tip != "" and plain(tip) and tip.length() <= 140, "a short plain tip for %s (%d)" % [id, tip.length()])
		_check(not tip.contains("khom") and not tip.contains("gọi thêm"), "the tip of %s uses the game's words (%s)" % [id, tip])
	Difficulty.set_easy(false)
	StoryFail.clear_fails()
	var card := StoryFail.new()
	root.add_child(card)
	card.retry_pressed.connect(func() -> void: retried += 1)
	var m := StoryMission.new()
	m.beat = {"id": "d3_gunfight", "title": "Đấu súng ở bến"}
	root.add_child(m)
	StoryFail.note_fail("d3_gunfight")
	StoryFail.note_fail("d3_gunfight")
	m.fails = 9                               # the node's own count no longer decides (it reset on leaving)
	card.show_fail("TOANG!", "Trúng đạn gục rồi!", m)
	await frames(3)
	_check(card.tip_label.text == "Mẹo: " + String(StoryFail.TIPS["d3_gunfight"]) and card.tip_label.is_visible_in_tree(), "the tip of the mission shows (%s)" % card.tip_label.text)
	_check(not card.easy_button.visible and not card.easy_note.visible, "no Chế độ Dễ offer on the second fail")
	card.press_retry()
	StoryFail.note_fail("d3_gunfight")
	card.show_fail("TOANG!", "Trúng đạn gục rồi! Lý do dài để thẻ phải xuống dòng: bảo vệ rọi đèn pin đúng lúc bạn thò đầu ra khỏi container.", m)
	await frames(4)
	var vp := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	_check(card.easy_button.is_visible_in_tree() and card.easy_button.text.contains("CHẾ ĐỘ DỄ"), "the third fail offers Chế độ Dễ")
	var under := CanvasLayer.new()
	under.layer = 4
	root.add_child(under)
	card.visible = false
	card.show_fail("TOANG!", "Trúng đạn gục rồi!", m)
	_check(under.offset.y > 10000.0, "the fail card clears the HUD layers under it")
	card.visible = false
	_check(under.offset == Vector2.ZERO, "hiding the fail card (as the story does on a retry) brings them back")
	under.queue_free()
	card.show_fail("TOANG!", "Trúng đạn gục rồi!", m)
	await frames(2)
	var inside: bool = true
	for n: Node in card.find_children("*", "Control", true, false):
		var ctl: Control = n
		if ctl.is_visible_in_tree() and (ctl is Button or ctl is PanelContainer) and not vp.encloses(ctl.get_global_rect()):
			inside = false
	_check(inside, "the card with three buttons fits the screen")
	var r0: int = retried
	card.press_easy()
	_check(Difficulty.easy and retried == r0 + 1 and not card.visible, "the button switches to Dễ and retries when no host restarts (easy %s, retried %d)" % [Difficulty.easy, retried - r0])
	StoryFail.note_fail("d3_gunfight")
	card.show_fail("TOANG!", "x", m)
	await frames(2)
	_check(not card.easy_button.visible and card.easy_note.is_visible_in_tree(), "on Dễ already: a note, no button")
	card.show_fail("TOANG!", "x")
	_check(card.tip_label.text == "Mẹo: " + StoryFail.TIP_DEFAULT, "no mission: the default tip")
	card.press_retry()
	Difficulty.set_easy(false)
	fx.call("set_easy_mode", false, false)
	card.queue_free()
	m.queue_free()
	StoryFail.clear_fails()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await frames(2)


## The lair scene's running mission, waited for up to `secs`.
func _lair_mission(secs: float) -> StoryMission:
	var left: float = secs
	while left > 0.0:
		if scene != null and is_instance_valid(scene):
			var m: Variant = scene.get("mission_node")
			if m is StoryMission and is_instance_valid(m) and (m as StoryMission).state == "running":
				return m
		await create_timer(0.25).timeout
		left -= 0.25
	return null


func _key_tap(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	root.push_input(ev)
	var up: InputEventKey = ev.duplicate()
	up.pressed = false
	root.push_input(up)


func _card_holds_win() -> void:
	print("  [part] G the win is saved before the rank card; nothing starts under it")
	var ok: bool = await ops.call("open_session", {"scene": "story", "beat": "d1_brawl", "history": true})
	_check(ok, "the story session opens on the Day 1 brawl")
	if not ok:
		return
	var roam: Node3D = ops.get("roam")
	var sr: StoryRoam = ops.get("sr")
	await create_timer(0.5).timeout
	sr._toasts.clear()
	sr.toast("Linh: Cẩn thận nha.")             # fix round: a toast begun before the mission
	if sr.mission_node == null:
		sr.start_mission(StoryMissions.beat("d1_brawl"))
	await frames(3)
	var m: StoryMission = sr.mission_node
	_check(m != null and m.state == "running", "the brawl runs")
	_check(not sr.toast_panel.visible and sr._toasts.size() == 1 and String(sr._toasts[0][0]).begins_with("Linh"), "a toast begun before the mission is cleared when it starts, the text waits for after (%d queued)" % sr._toasts.size())
	_check(CombatHUD.CTL_FONT >= 13, "the HP panel's key line is at least 13 px (%d)" % CombatHUD.CTL_FONT)
	if m == null:
		await ops.call("close_session")
		return
	var saves0: int = int(sd.get("saves"))
	m.opts["manual_replay"] = false            # a real run: the card holds `done` (the shots session skips replays)
	StoryRankCard.skip_all = false
	m.finish({})
	StoryRankCard.skip_all = true
	_check(m.rank_card != null and m.rank_card.is_open, "the rank card holds the win")
	_check(String(sd.get("step")) == "d1_corridor" and int(sd.get("saves")) > saves0, "the beat is completed and saved while the card shows (step %s)" % sd.get("step"))
	var saved: Dictionary = sd.call("read_save", String(sd.get("save_path")))
	_check(String(saved.get("step", "")) == "d1_corridor" and bool((saved.get("flags", {}) as Dictionary).get("d1_key", false)), "the save on disk is past the brawl: quitting under the card keeps the win (%s)" % saved.get("step", ""))
	var player: ThirdPersonController = roam.get("player")
	_check(not player.controls_enabled, "no walking under the card")
	var map: Control = roam.get("map_overlay")
	for code: Key in [KEY_M, KEY_P, KEY_F]:
		_key_tap(code)
	await frames(3)
	_check(not map.visible and not sr.phone.is_open() and not bool(roam.get("mounted")), "[M], [P] and [F] do nothing under the card (map %s, phone %s, bike %s)" % [map.visible, sr.phone.is_open(), roam.get("mounted")])
	await create_timer(1.0).timeout
	_check(roam.get("cine_player") == null and sr.markers.is_empty() and sr.busy and m.rank_card != null and m.rank_card.is_open, "the after cinematic and the next beat wait for the card (cine %s, markers %d)" % [roam.get("cine_player"), sr.markers.size()])
	m.rank_card.skip()
	await frames(4)
	_check(roam.get("cine_player") != null and sr.running == "d1_brawl", "closing the card plays the after cinematic (running %s)" % sr.running)
	_check(String(sd.get("step")) == "d1_corridor", "the beat completed once (step %s)" % sd.get("step"))
	await ops.call("close_session")


func _easy_restart() -> void:
	print("  [part] F the Dễ button restarts the mission from its beat")
	Difficulty.set_easy(false)
	StoryFail.clear_fails()
	var ok: bool = await ops.call("open_session", {"scene": "lair", "beat": "d5_duel"})
	_check(ok, "the Day 5 basement opens on the duel")
	if not ok:
		return
	var host: Node = scene
	var m: StoryMission = await _lair_mission(20.0)
	_check(m is MissionDuel, "the duel runs in the basement")
	if not (m is MissionDuel):
		await ops.call("close_session")
		return
	var hp0: float = (m as MissionDuel).duel.boss.max_hp
	for i: int in range(3):
		m.fail("test")
		await frames(2)
		if i < 2:
			host.call("retry_mission")
			await frames(2)
	var card: StoryFail = host.get("fail_ui")
	_check(StoryFail.fail_count("d5_duel") == 3 and card != null and card.easy_button.is_visible_in_tree(), "three fails offer Chế độ Dễ (count %d)" % StoryFail.fail_count("d5_duel"))
	card.press_easy()
	await frames(3)
	var m2: StoryMission = host.get("mission_node")
	_check(Difficulty.easy and m2 != null and m2 != m and m2.state == "running", "the button starts a new mission from the beat (easy %s, state %s)" % [Difficulty.easy, m2.state if m2 else "none"])
	if m2 is MissionDuel and (m2 as MissionDuel).duel != null and (m2 as MissionDuel).duel.boss != null:
		var ratio: float = (m2 as MissionDuel).duel.boss.max_hp / maxf(hp0, 1.0)
		var want: float = SwordData.HP_SCALE_EASY / SwordData.HP_SCALE
		_check(absf(ratio - want) < 0.03, "the restarted duel has the Dễ HP (ratio %.2f, Dễ %.2f)" % [ratio, want])
	else:
		_check(false, "the restarted duel has a boss")
	_check(m2 != null and int(m2.stats.get("fails", 0)) == 3 and m2.fails == 3, "the restart keeps the earlier tries for the rank")
	_check(StoryFail.fail_count("d5_duel") == 3, "the restart is not a fail")
	# leave to the open world and come back: the count stays
	host.call("abort_mission")
	await frames(3)
	await ops.call("close_session")
	_check(StoryFail.fail_count("d5_duel") == 3, "leaving keeps the count")
	Difficulty.set_easy(false)
	ok = await ops.call("open_session", {"scene": "lair", "beat": "d5_duel"})
	var m3: StoryMission = await _lair_mission(20.0) if ok else null
	_check(m3 != null and m3.fails == 0, "back in the basement, a new mission node")
	if m3 != null:
		m3.fail("test")
		await frames(2)
		var card3: StoryFail = scene.get("fail_ui")
		_check(StoryFail.fail_count("d5_duel") == 4 and card3 != null and card3.easy_button.is_visible_in_tree(), "the first fail after coming back offers Dễ (count %d)" % StoryFail.fail_count("d5_duel"))
		scene.call("retry_mission")
		await frames(2)
		StoryRankCard.skip_all = false
		m3.finish({})
		StoryRankCard.skip_all = true
		_check(StoryFail.fail_count("d5_duel") == 0, "a win clears the count")
		# fix round, the lair side of part G: the win is saved under the card, the lair's next beat waits for it
		_check(m3.rank_card != null and m3.rank_card.is_open and String(sd.get("step")) != "d5_duel", "in the lair too the beat completes under the card (step %s)" % sd.get("step"))
		await create_timer(0.6).timeout
		_check(scene.get("cine_player") == null and bool(scene.get("busy")) and scene.get("mission_node") == m3, "the lair's next beat waits for the card")
		m3.rank_card.skip()
		await frames(4)
		_check(scene.get("mission_node") == null and (scene.get("cine_player") != null or bool(scene.get("left")) or float(scene.get("_run_t")) >= 0.0), "closing the card runs the lair's next beat")
	await ops.call("close_session")
	Difficulty.set_easy(false)
	fx.call("set_easy_mode", false, false)
	StoryFail.clear_fails()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _distance_text() -> void:
	print("  [part] E distance text")
	_check(StoryRoam.distance_text(-1.0) == "" and StoryRoam.distance_text(7.4) == "7 m" and StoryRoam.distance_text(99.4) == "99 m", "metres under 100")
	_check(StoryRoam.distance_text(324.0) == "320 m" and StoryRoam.distance_text(996.0) == "1000 m", "tens of metres under 1 km (%s, %s)" % [StoryRoam.distance_text(324.0), StoryRoam.distance_text(996.0)])
	_check(StoryRoam.distance_text(1240.0) == "1,2 km" and StoryRoam.distance_text(5500.0) == "5,5 km", "kilometres with a comma")


func _story_roam() -> void:
	print("  [part] D story free roam")
	var ok: bool = await ops.call("open_session", {"scene": "story", "beat": "d4_canteen", "history": true})
	_check(ok, "the story session opens")
	if not ok:
		return
	var roam: Node3D = ops.get("roam")
	var sr: StoryRoam = ops.get("sr")
	var vh: ViceHUD = roam.get("vice_hud")
	var consts: Dictionary = (roam.get_script() as Script).get_script_constant_map()
	var stay_s: float = float(consts["HINT_STAY_S"]) + float(consts["HINT_FADE_S"])
	await create_timer(0.8).timeout
	await frames(3)
	HudSlots.layout_now()
	var step: String = String(sd.get("step"))
	_check(sr.markers.has(step), "the beat has a marker (%s)" % step)
	# the story column, top left
	var col: Rect2 = vh.story_column.get_global_rect()
	_check(vh.story_column.is_visible_in_tree() and col.position.x <= 30.0 and col.position.y <= 24.0 and col.size.x <= 330.0, "the story column is top left, 300 px wide (%s)" % col)
	_check(vh.day_label.text.begins_with("NGÀY 4") and not vh.day_label.text.contains("Tin nhắn"), "the day chip is short (%s)" % vh.day_label.text)
	_check(vh.objective_label.is_visible_in_tree() and vh.objective_label.get_theme_font_size("font_size") >= 18, "the objective is 18 px")
	_check(sr.goal_m > 0.0 and vh.distance_label.is_visible_in_tree() and vh.distance_label.text == "Cách " + StoryRoam.distance_text(sr.goal_m), "the distance under the objective (%s, %.0f m)" % [vh.distance_label.text, sr.goal_m])
	_check(sr.guide != null and sr.guide.is_tracked(sr.markers[step]), "the edge marker tracks the story marker")
	# the distance follows the player
	var d0: float = sr.goal_m
	var mp: Vector3 = (sr.markers[step] as Node3D).global_position
	(roam.get("player") as Node3D).call("teleport", mp + Vector3(30.0, 0.0, 0.0), 0.0)
	await create_timer(0.8).timeout
	await frames(3)
	_check(absf(sr.goal_m - 30.0) < 3.0 and vh.distance_label.text == "Cách 30 m", "30 m from the marker (%.1f, was %.0f, label %s)" % [sr.goal_m, d0, vh.distance_label.text])
	_check(sr.guide.is_on(sr.markers[step]), "the marker arrow is on at 30 m")
	(roam.get("player") as Node3D).call("teleport", mp + Vector3(6.0, 0.0, 0.0), 0.0)
	await create_timer(0.4).timeout
	_check(not sr.guide.is_on(sr.markers[step]), "no arrow or diamond right at the marker")
	# FPS chip, radar route
	_check(not (roam.get("stats_holder") as Control).visible, "the FPS chip is off by default")
	var route: PackedVector2Array = (roam.get("md") as MapData).route_points(40.0)
	var near_end: bool = Vector2(mp.x, mp.z).distance_to(route[route.size() - 1]) <= StoryRoam.ROUTE_END_M or Vector2(mp.x, mp.z).distance_to(route[0]) <= StoryRoam.ROUTE_END_M
	_check((vh.radar.route.size() >= 2) == near_end, "the radar keeps the BE6 to FPTU route only for a marker at one end of it (marker at an end: %s, route %d points)" % [near_end, vh.radar.route.size()])
	# key strip: fades, returns on a flash hint
	var hint: Label = roam.get("hint_label")
	var panel: Control = hint.get_parent() as Control
	(roam.get("player") as Node3D).call("teleport", mp + Vector3(40.0, 0.0, 0.0), 0.0)
	roam.set("_hint_mode_shown", "")
	await create_timer(0.5).timeout
	_check(panel.is_visible_in_tree() and hint.text.contains("[WASD]"), "the key list shows after a mode change (%s)" % hint.text.left(30))
	# fix round: the strip breaks only between items, never inside "[F] xe máy"
	var lines_ok: bool = true
	var hf: Font = hint.get_theme_font("font")
	var hfs: int = hint.get_theme_font_size("font_size")
	for line: String in hint.text.split("\n"):
		lines_ok = lines_ok and hf.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, hfs).x <= hint.size.x
	_check(lines_ok and hint.text.contains("[F] xe máy"), "the key strip breaks only at a separator, each line fits (%s)" % hint.text.c_escape())
	roam.set("_hint_age", stay_s + 0.2)
	await create_timer(0.5).timeout
	_check(not panel.visible or not hint.text.contains("[WASD]"), "the key list is gone after %.0f s (%s)" % [stay_s, hint.text.left(30)])
	roam.call("flash_hint", "Nhiệm vụ này phải đi bộ, không gọi xe được")
	await create_timer(0.3).timeout
	_check(panel.is_visible_in_tree() and is_equal_approx(panel.modulate.a, 1.0) and hint.text.begins_with("Nhiệm vụ này"), "a flash hint brings the strip back")
	# the phone hides the roam HUD and holds phone texts
	sr._toasts.clear()
	sr._toast_t = 0.0
	sr.toast_panel.visible = false
	sr.phone.open()
	await create_timer(0.5).timeout
	_check(not vh.visible and not panel.is_visible_in_tree(), "the open phone hides the roam HUD and the key strip (hud %s, strip %s)" % [vh.visible, panel.is_visible_in_tree()])
	sr.toast("Linh: Trưa ra căn tin nhé.")
	_check(not sr.toast_panel.visible, "a phone text waits while the phone is open")
	# fix round: a waiting phone text does not hold back a toast that need not wait, queued after it
	sr.toast("Đã tới nơi.", "")
	sr.toast("Linh: Nhớ mang thẻ sinh viên.")
	sr.toast("Bằng chứng mới E9: thử nghiệm", "")
	sr._toast_t = 0.01
	await frames(3)
	_check(sr.toast_label.text.begins_with("Bằng chứng mới") and sr._toasts.size() == 2, "the toast queued behind a waiting phone text shows (%s, %d queued)" % [sr.toast_label.text.left(20), sr._toasts.size()])
	sr._toast_t = 0.01
	await frames(3)
	sr.phone.close()
	await create_timer(0.5).timeout
	_check(vh.visible and sr.toast_panel.visible, "closing the phone brings the HUD back and shows the text")
	# world name labels under the map
	var labels: Array = get_nodes_in_group(MapBuilder.LABEL_GROUP)
	_check(labels.size() > 5, "the world has name labels (%d)" % labels.size())
	var sizes_ok: bool = true
	var ranges_ok: bool = true
	var n_bld: int = 0
	var odd: Array[String] = []
	for l: Variant in labels:
		var l3: Label3D = l
		if l3.get_parent().has_meta("beat") or l3.get_parent().has_meta("class") or l3.name == "Plaque":
			continue                            # a story or class marker's title and [E] (in the group only to hide with it); a tower door's code plaque (TowerKit._add_plaque)
		var em: float = l3.pixel_size * float(l3.font_size)
		if l3.font_size == 48:                  # a building name: about 1.3 m, from 15 m to 90 m, fading at both ends
			n_bld += 1
			sizes_ok = sizes_ok and em > 1.1 and em < 1.5
			ranges_ok = ranges_ok and absf(l3.visibility_range_begin - 15.0) < 3.0 and absf(l3.visibility_range_end - 90.0) < 10.0 \
				and l3.visibility_range_begin_margin > 0.0 and l3.visibility_range_end_margin > 0.0 \
				and l3.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			if not (em > 1.1 and em < 1.5):
				odd.append("%s %.2f" % [l3.get_path(), em])
		elif em > 0.5:                          # a POI sign: street furniture, small
			odd.append("%s %.2f" % [l3.get_path(), em])
	sizes_ok = odd.is_empty()
	_check(n_bld > 0 and sizes_ok, "building names about 1.3 m tall, POI signs small (%d building names; %s)" % [n_bld, str(odd.slice(0, 4))])
	_check(ranges_ok, "building names show from about 15 m to 90 m and fade at both ends")
	roam.call("toggle_map")
	_check(not (labels[0] as Node3D).visible, "the map hides the world name labels at once")
	var mk: Node3D = sr.markers.get(step, null)
	var mk_label: Label3D = mk.get_node_or_null("Title") as Label3D if mk else null
	_check(mk_label != null and not mk_label.visible, "the open map hides the story marker's labels too")
	var late := MapBuilder.as_world_label(Label3D.new())
	_check(not late.visible, "a name label built while the map is open starts hidden")
	late.free()
	roam.call("toggle_map")
	await create_timer(0.5).timeout
	_check((labels[0] as Node3D).visible, "closing the map shows them again")
	# a mission hold: the free-roam layer and the labels go
	var holder_node := Node.new()
	root.add_child(holder_node)
	HudSlots.hold(holder_node)
	await create_timer(0.5).timeout
	HudSlots.layout_now()
	_check(not vh.top_column.visible and not vh.story_column.visible and not vh.area_column.visible, "a mission hold hides the clock / money column, the story column and the place name")
	_check(vh.radar.is_visible_in_tree(), "the radar stays")
	vh.set_stars(2, "CÔNG AN ĐỂ Ý")
	await frames(3)
	HudSlots.layout_now()
	var star_r: Rect2 = vh.stars.get_global_rect()
	_check(vh.stars.is_visible_in_tree() and vh.stars_label.is_visible_in_tree() and star_r.position.y < 200.0 and star_r.end.x > 900.0, "the wanted stars and their label stay in a mission, top right (%s)" % star_r)
	_check(HudSlots.problems().is_empty(), "the stars overlap nothing (%s)" % str(HudSlots.problems()))
	vh.set_stars(0)
	_check(not (labels[0] as Node3D).visible, "no world name labels during a mission")
	roam.set("_hint_mode_shown", "")
	await create_timer(0.5).timeout
	_check(not panel.is_visible_in_tree(), "no free-roam key list during a mission (%s)" % hint.text.left(24))
	holder_node.free()
	await create_timer(0.5).timeout
	_check(vh.top_column.visible and vh.story_column.visible and (labels[0] as Node3D).visible, "everything is back after the mission")
