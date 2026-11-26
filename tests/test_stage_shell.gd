# File: res://tests/test_stage_shell.gd
# Headless test of StageShell (Wave 9 stream class, spec 8.0): level() is 1 outside a class and the context's level
# (clamped to 1..5) inside one, force_level wins; free_misses() and late() read the context; the reward table follows
# spec 7.2; finish() reports through StageManager (result "shell": the old ViceResult card is not built), shows the story
# rank card under the stage node with the right headline, letter, lines, next-letter line, Cóc Vàng line and actions in
# each mode (free win / fail / caught, class with "Lên cấp" + the perk line + the grade, a story beat = passive card, no
# keys); an action runs from its key release after the arm time and closes the card; the class level is never raised by
# the shell; impact() runs the Impact recipe.
# Run:  bash tools/gdtest.sh tests/test_stage_shell.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")

var fails: Array[String] = []
var sm: Node
var sd: Node


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_stage_shell")
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"], ["StoryDirector", "res://scripts/story/StoryDirector.gd"]]:
		if not root.has_node(pair[0]):
			var s: Script = load(pair[1])
			var n: Node = s.new()
			n.name = pair[0]
			root.add_child(n)
	call_deferred("_run")


## A stand-in stage: a Node3D with the old card path (HUD/ModalOverlay/Center/Card/Margin/VBox) that the old
## _apply_result_card would decorate.
func _fake_stage() -> Node3D:
	var st := Node3D.new()
	st.name = "FakeStage"
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	st.add_child(hud)
	var path: Array[String] = ["ModalOverlay", "Center", "Card", "Margin", "VBox"]
	var parent: Node = hud
	for i: int in path.size():
		var n: Control = ColorRect.new() if i == 0 else (CenterContainer.new() if i == 1 else (PanelContainer.new() if i == 2 else (MarginContainer.new() if i == 3 else VBoxContainer.new())))
		n.name = path[i]
		parent.add_child(n)
		parent = n
	root.add_child(st)
	return st


func _run() -> void:
	Progress.reset_for_test()
	Progress.path = TmpUser.file("shell_profile.cfg")
	sm = root.get_node("StageManager")
	sd = root.get_node("StoryDirector")
	sm.set("story_context", {})
	# ---- level, free misses, late, rewards
	_check(StageShell.level() == 1 and StageShell.class_id() == "" and StageShell.mode_for(3) == "free", "outside a class: level 1, free mode")
	sm.set("story_context", {"class": "lop_hoc", "level": 3})
	_check(StageShell.level() == 3 and StageShell.class_id() == "lop_hoc" and StageShell.mode_for(3) == "class", "a class context: its level and the class mode")
	sm.set("story_context", {"class": "lop_hoc", "level": 9})
	_check(StageShell.level() == 5, "the level is clamped to 5")
	StageShell.force_level = 2
	_check(StageShell.level() == 2, "force_level wins")
	StageShell.force_level = 0
	sm.set("story_context", {"class": "lop_hoc", "level": 1, "free_misses": 1, "late": true})
	_check(StageShell.free_misses() == 1 and StageShell.late(), "free_misses and late read the context")
	sm.set("story_context", {})
	_check(StageShell.free_misses() == 0 and not StageShell.late(), "no context: no free miss, not late")
	# the rewards come from stream week's StoryClasses (one table); without it there is no reward at all
	var has_classes: bool = ResourceLoader.exists(StageShell.CLASSES_PATH)
	var rw: Dictionary = StageShell.reward("vovinam", 3)
	if has_classes:
		_check(String(rw.get("id", "")) == "perk.vovinam_3" and String(rw.get("kind", "")) == "perk" and String(rw.get("name", "")) == "Phản đòn chuẩn", "reward vovinam 3 = perk Phản đòn chuẩn (StoryClasses)")
		_check(String(StageShell.reward("can_tin", 4).get("kind", "")) == "item" and StageShell.reward("can_tin", 6).is_empty(), "items on 2 and 4, nothing out of range")
	else:
		_check(rw.is_empty(), "no StoryClasses: no reward")
	_check(StageShell.reward("", 1).is_empty(), "no class: no reward")
	_check(StageShell.grade_points("A") == 3.5 and StageShell.num_vi(3.5) == "3,5", "grade points and the decimal comma")
	_check(Difficulty.easy == StageShell.easy(), "easy() = Difficulty.easy")

	# ---- free mode, a win with a next stage
	var st: Node3D = _fake_stage()
	var nexted: Array = [false]
	var card: StoryRankCard = StageShell.finish(3, {"won": true, "score": 777, "rank": "A", "host": st,
		"lines": [["Kiên nhẫn còn", "2/3", "không mất lượt nào"], ["Yêu cầu", "10/10", ""]], "title": "Lớp học",
		"next": func() -> void: nexted[0] = true})
	await process_frame
	var r: Dictionary = (sm.get("run_stats") as Dictionary).get(3, {})
	_check(bool(r.get("shell", false)) and String(r.get("result", "")) == "win" and int(r.get("score", 0)) == 777, "finish reports through StageManager (shell result)")
	_check(st.find_child("ViceResult", true, false) == null, "a shell result skips the old ViceResult card")
	_check(card != null and card.get_parent() == st and card.is_open, "the card is a child of the stage node")
	var last: Dictionary = StageShell.last
	_check(String(last.get("mode", "")) == "free" and String(last.get("headline", "")) == "QUA MÔN!", "free win: QUA MÔN!")
	var texts: Array[String] = card.texts()
	_check(texts.has("Kiên nhẫn còn: 2/3") and texts.has("Lên hạng S: không mất lượt nào") and texts.has("+30 Cóc Vàng"), "criterion lines, next letter, coins (%s)" % str(texts))
	_check(last["actions"] == ["[Enter] MÀN TIẾP", "[R] CHƠI LẠI", "[V] CHỌN MÀN"], "free win actions (%s)" % str(last["actions"]))
	_check((card.get_node("Centre/Panel/Box/Row/LetterCol") as Control).visible, "a win shows the letter")
	_check(card.run_action("Enter") and bool(nexted[0]) and not card.is_open, "[Enter] runs MÀN TIẾP and closes the card")
	await process_frame
	# ---- retry in place: a host with shell_retry() gets it instead of a reload; the card shows the mouse while open
	var gs := GDScript.new()
	gs.source_code = "extends Node3D\nvar retries: int = 0\nfunc shell_retry() -> void:\n\tretries += 1\n"
	gs.reload()
	var host2: Node3D = gs.new()
	root.add_child(host2)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var captured_ok: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED   # headless may not keep a captured mode
	var card2: StoryRankCard = StageShell.finish(3, {"won": true, "score": 500, "rank": "B", "host": host2, "lines": []})
	await process_frame
	_check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "an actions card shows the mouse")
	_check((card2.get_node("Dim") as Control).mouse_filter == Control.MOUSE_FILTER_STOP, "an actions card takes the clicks outside its buttons")
	_check(card2.run_action("R") and int(host2.get("retries")) == 1, "[R] calls the host's shell_retry (no reload)")
	_check(StageShell.retry_in_place() and int(host2.get("retries")) == 2, "retry_in_place(): the last host restarts in place")
	if captured_ok:
		_check(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "closing the card restores the captured mouse")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var card3: StoryRankCard = StageShell.finish(1, {"won": true, "score": 500, "rank": "B", "host": host2, "lines": [], "headline": "PRESENT!"})
	await process_frame
	_check(String(StageShell.last["headline"]) == "PRESENT!" and card3.texts().has("PRESENT!"), "info headline replaces the headline outside the story")
	card3.skip()
	host2.queue_free()
	await process_frame
	var plain := Node3D.new()
	root.add_child(plain)
	StageShell.finish(3, {"won": true, "score": 1, "rank": "C", "host": plain, "lines": []})
	await process_frame
	_check(not StageShell.retry_in_place(), "retry_in_place(): false for a stage without shell_retry")
	if is_instance_valid(StageShell.last_card):
		StageShell.last_card.skip()
	plain.queue_free()
	await process_frame
	# ---- free mode: a fail, then caught
	var retried: Array = [0]
	card = StageShell.finish(3, {"won": false, "score": 0, "host": st, "lines": [["Kiên nhẫn còn", "0/3", ""]],
		"tip": "Mẹo: nhìn đầu cô trước khi lấy điện thoại", "retry": func() -> void: retried[0] += 1})
	await process_frame
	_check(String(StageShell.last["headline"]) == "TRƯỢT MÔN" and StageShell.last["actions"] == ["[Enter] THỬ LẠI", "[V] CHỌN MÀN"], "free fail: TRƯỢT MÔN, THỬ LẠI first (%s)" % str(StageShell.last["actions"]))
	_check(not (card.get_node("Centre/Panel/Box/Row/LetterCol") as Control).visible and card.texts().has("Mẹo: nhìn đầu cô trước khi lấy điện thoại"), "a fail hides the letter and shows the tip")
	_check(not card.texts().has("+10 Cóc Vàng") and int(((sm.get("run_stats") as Dictionary)[3] as Dictionary).get("coins", -1)) == 0, "no coins on a fail")
	# a key press in the first ARM_S seconds never acts; one after it acts on its release
	var kp := InputEventKey.new()
	kp.physical_keycode = KEY_ENTER
	kp.pressed = true
	card._input(kp)
	var kr := InputEventKey.new()
	kr.physical_keycode = KEY_ENTER
	kr.pressed = false
	card._input(kr)
	_check(card.is_open and retried[0] == 0, "an early press does not act")
	await create_timer(StoryRankCard.ARM_S + 0.1).timeout
	card._input(kp)
	_check(card.is_open, "the press arms, the release acts")
	card._input(kr)
	_check(not card.is_open and retried[0] == 1 and card.acted == "Enter", "[Enter] release runs THỬ LẠI")
	await process_frame
	card = StageShell.finish(7, {"won": false, "caught": true, "host": st, "lines": []})
	await process_frame
	_check(String(StageShell.last["headline"]) == "BỊ BẮT", "caught: BỊ BẮT")
	card.skip()
	# ---- from a campus hotspot: VỀ CAMPUS
	sm.set("return_to_roam", true)
	card = StageShell.finish(5, {"won": true, "rank": "B", "score": 10, "host": st, "lines": []})
	await process_frame
	_check(StageShell.last["actions"] == ["[Enter] VỀ CAMPUS", "[R] CHƠI LẠI"], "from the campus: VỀ CAMPUS (%s)" % str(StageShell.last["actions"]))
	_check(not (sm.get("roam_return_layer") is CanvasLayer and (sm.get("roam_return_layer") as CanvasLayer).visible), "the plain VỀ CAMPUS layer stays hidden under the card")
	card.skip()
	sm.set("return_to_roam", false)
	# ---- class mode
	Progress.set_level("class.vovinam", 2)
	sm.set("story_context", {"class": "vovinam", "level": 3})
	card = StageShell.finish(4, {"won": true, "rank": "A", "score": 500, "host": st, "lines": [["Đòn trúng", "9/10", "10/10"]]})
	await process_frame
	var ex: Array = StageShell.last["extra"]
	_check(String(StageShell.last["mode"]) == "class" and ex.has("Lên cấp 3") and (ex.has("MỞ NĂNG LỰC: Phản đòn chuẩn") or not has_classes) and ex.has("Điểm buổi học: A (3,5)"), "class pass lines (%s)" % str(ex))
	_check(card.title_text == "Võ đường Vovinam · cấp 3/5", "class title (%s)" % card.title_text)
	_check(StageShell.last["actions"] == ["[Enter] VỀ", "[R] CHƠI LẠI"], "class pass actions (%s)" % str(StageShell.last["actions"]))
	_check(Progress.level("class.vovinam") == 2, "the shell never raises the level itself")
	card.skip()
	Progress.set_level("class.vovinam", 3)
	card = StageShell.finish(4, {"won": true, "rank": "S", "score": 900, "host": st, "lines": []})
	await process_frame
	_check((StageShell.last["extra"] as Array).has("Ôn lại cấp 3") and card.texts().has(StageShell.T_TOP), "a level already passed: Ôn lại; S: top line")
	card.skip()
	card = StageShell.finish(4, {"won": false, "host": st, "lines": []})
	await process_frame
	_check((StageShell.last["extra"] as Array).has("Chưa qua cấp 3. Thử lại ngay, không mất buổi.") and StageShell.last["actions"] == ["[Enter] THỬ LẠI", "[V] VỀ"], "class fail lines and actions")
	card.skip()
	sm.set("story_context", {"class": "lop_hoc", "level": 1})
	StageShell.class_lines_fn = func(_sid: int, _res: Dictionary, _info: Dictionary) -> Array: return ["GPA tuần: 3,0 (2 buổi)"]
	card = StageShell.finish(3, {"won": true, "rank": "B", "host": st, "lines": []})
	await process_frame
	_check((StageShell.last["extra"] as Array).has("GPA tuần: 3,0 (2 buổi)"), "class_lines_fn replaces the class lines")
	StageShell.class_lines_fn = Callable()
	card.skip()
	# ---- a story beat: passive card, the story's own layer has the buttons
	sd.call("reset_state")
	sm.set("story_context", {"beat": "d0_exam", "stage": 7, "replay": "seg_d0_exam"})
	card = StageShell.finish(7, {"won": false, "host": st, "lines": [["Bắt đúng", "3/5", ""]]})
	await process_frame
	_check(String(StageShell.last["mode"]) == "story" and card.passive and card.actions.is_empty() and String(StageShell.last["headline"]) == "TOANG!", "story beat: passive card, TOANG!")
	var rl: Variant = sd.get("result_layer")
	_check(rl is CanvasLayer and (rl as CanvasLayer).visible, "the story's result layer shows its buttons")
	card.step(60.0)
	_check(card.is_open, "a passive card has no clock")
	if rl is CanvasLayer:
		(rl as CanvasLayer).visible = false
	sm.set("story_context", {})
	sd.call("reset_state")
	# ---- impact
	var hit: Dictionary = StageShell.impact(st, "light", {"no_sound": true})
	_check(String(hit.get("tier", "")) == "light", "impact runs the recipe")
	_check(StageShell.impact(null, "light").is_empty(), "impact on nothing is a no-op")
	st.queue_free()
	for i: int in 10:
		await process_frame
	Engine.time_scale = 1.0
	_end()


func _end() -> void:
	Progress.reset_for_test()
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS: test_stage_shell")
		quit(0)
	else:
		print("FAILED: test_stage_shell (%d)" % fails.size())
		quit(1)
