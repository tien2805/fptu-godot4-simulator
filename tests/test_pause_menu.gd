# File: res://tests/test_pause_menu.gd
# Headless test of the pause menu and quitting (plan 2026-11-17-w7-system.md, task 5):
#   - the pause card is one fixed size on every settings tab and stays inside 1280 x 720 (it used to run past the top
#     and the bottom with the key list open) and inside 1280 x 800 (a 16:10 window with "Lấp đầy màn hình");
#   - CÀI ĐẶT / ĐIỀU KHIỂN open the display tab / the controls tab with the key guide;
#   - resuming puts a mouse that was captured back (so the first click of a fight is not eaten); the buttons that leave
#     the scene do not;
#   - THOÁT GAME asks first; Esc on the question returns to the pause menu; confirming saves the story (position and
#     progress, to a temp file) before closing; the window's close button saves too;
#   - losing the window focus pauses, but not during a cinematic, on the main menu, or when the game runs a --script.
# Run:  bash tools/gdtest.sh tests/test_pause_menu.gd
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
	print("== test_pause_menu")
	call_deferred("_run")


func _frames(n: int) -> void:
	for i: int in n:
		await process_frame


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	sm.call("_input", ev)


func _card_ok(what: String) -> Rect2:
	var card: Control = sm.get("pause_card")
	var r: Rect2 = card.get_global_rect()
	_check(root.get_visible_rect().grow(1.0).encloses(r), "%s: the pause card stays inside the screen (%s in %s)" % [what, str(r), str(root.get_visible_rect())])
	for b: Node in (sm.get("pause_layer") as Node).find_children("*", "Button", true, false):
		var btn: Button = b
		if btn.is_visible_in_tree() and not root.get_visible_rect().grow(1.0).encloses(btn.get_global_rect()):
			_check(false, "%s: button '%s' is off screen (%s)" % [what, btn.text.replace("\n", " "), str(btn.get_global_rect())])
	return r


func _run() -> void:
	sm = root.get_node_or_null("StageManager")
	sd = root.get_node_or_null("StoryDirector")
	if not _check(sm != null and sd != null, "autoloads"):
		quit(1)
		return
	root.size = Vector2i(1280, 720)
	var scene := Node3D.new()
	scene.name = "FakeStage"
	root.add_child(scene)
	current_scene = scene
	sm.set("quit_enabled", false)
	_check(not bool(sm.get("focus_pause")), "a --script run does not pause on focus loss (tests, the screenshot tool)")

	# --- layout: one size on every tab, inside the screen
	sm.call("pause_game")
	await _frames(3)
	_check(bool(sm.call("is_paused")) and paused, "pause_game pauses")
	var panel: Node = sm.get("pause_settings_box")
	var r0: Rect2 = _card_ok("display tab")
	_check(String(panel.get("current")) == "display", "the pause menu opens on the display tab")
	for tab: String in ["audio", "controls", "gameplay", "display"]:
		sm.call("open_pause_tab", tab)
		await _frames(2)
		var r: Rect2 = _card_ok(tab + " tab")
		_check(r.size.is_equal_approx(r0.size), "%s tab: the card keeps its size (%s, was %s)" % [tab, str(r.size), str(r0.size)])
	var layer: Node = sm.get("pause_layer")
	(layer.find_child("PauseControls", true, false) as Button).pressed.emit()
	await _frames(2)
	var guide: Control = sm.get("pause_controls_scroll")
	_check(String(panel.get("current")) == "controls" and guide.is_visible_in_tree() and guide.find_child("GuideHeading", true, false) != null,
		"ĐIỀU KHIỂN shows the controls tab with the key guide")
	_check(guide.size.y <= float(sm.get("PAUSE_CONTROLS_MAX_H")) + 1.0, "the guide scrolls inside the fixed page height (%.0f)" % guide.size.y)
	(layer.find_child("PauseSettings", true, false) as Button).pressed.emit()
	_check(String(panel.get("current")) == "display", "CÀI ĐẶT shows the display tab")
	for nm: String in ["TIẾP TỤC", "VỀ MENU CHÍNH", "THOÁT GAME"]:
		var found: bool = false
		for b: Node in layer.find_children("*", "Button", true, false):
			if (b as Button).is_visible_in_tree() and (b as Button).text.contains(nm):
				found = true
		_check(found, "the button %s is visible with the settings open" % nm)
	root.size = Vector2i(1280, 800)   # 16:10
	await _frames(3)
	_card_ok("16:10 window")
	root.size = Vector2i(1280, 720)
	await _frames(2)

	# --- resume: a captured mouse comes back
	sm.call("resume_game")
	_check(not paused and not bool(sm.call("is_paused")) and not bool(sm.get("mouse_restored")), "resume: a free mouse stays free")
	sm.call("pause_game")
	sm.set("_pause_mouse_mode", Input.MOUSE_MODE_CAPTURED)   # as if the pause began in a fight (headless has no real capture)
	sm.call("resume_game")
	_check(bool(sm.get("mouse_restored")), "resume: a mouse captured before the pause is captured again")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	sm.call("pause_game")
	sm.set("_pause_mouse_mode", Input.MOUSE_MODE_CAPTURED)
	sm.call("resume_game", false)
	_check(not bool(sm.get("mouse_restored")), "leaving through a menu button does not capture the mouse")
	_key(KEY_ESCAPE)
	_check(bool(sm.call("is_paused")), "Esc pauses")
	_key(KEY_ESCAPE)
	_check(not bool(sm.call("is_paused")), "Esc resumes")

	# --- quit: confirm first, autosave, then close
	var save: String = TmpUser.file("story_save.cfg")
	sd.set("save_path", save)
	sd.set("nav_enabled", false)
	StoryChapters.unlocks_path = TmpUser.file("unlocks.cfg")
	StoryChapters.chapters_path = TmpUser.file("chapters.cfg")
	StoryChapters.backup_path = TmpUser.file("backup.cfg")
	sd.call("new_story", {"female": false, "name": "Test"})
	_check(bool(sd.get("active")) and FileAccess.file_exists(save), "a story is running, saved to the temp file")
	var saves0: int = int(sd.get("saves"))
	sm.call("pause_game")
	await _frames(2)
	var confirm: Control = sm.get("pause_confirm")
	(layer.find_child("PauseQuit", true, false) as Button).pressed.emit()
	await _frames(2)
	_check(confirm.visible and not bool(sm.get("last_quit")) and int(sd.get("saves")) == saves0, "THOÁT GAME asks first: nothing saved or closed yet")
	var focus: Control = root.gui_get_focus_owner()
	_check(focus != null and focus.name == "QuitStay", "the safe answer has the focus (%s)" % str(focus))
	var qy: Button = confirm.find_child("QuitYes", true, false) as Button
	var qs: Button = confirm.find_child("QuitStay", true, false) as Button
	var trapped: bool = qy != null and qs != null
	for pair: Array in [[qy, qs], [qs, qy]]:
		if not trapped:
			break
		var b: Control = pair[0]
		for side: Side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			trapped = trapped and b.find_valid_focus_neighbor(side) == pair[1]
		trapped = trapped and b.find_next_valid_focus() == pair[1] and b.find_prev_valid_focus() == pair[1]
	_check(trapped, "the question's two buttons keep the keyboard focus: every arrow and Tab goes to the other one")
	_key(KEY_ESCAPE)
	_check(not confirm.visible and bool(sm.call("is_paused")), "Esc on the question goes back to the pause menu")
	(layer.find_child("PauseQuit", true, false) as Button).pressed.emit()
	(confirm.find_child("QuitStay", true, false) as Button).pressed.emit()
	_check(not confirm.visible and not bool(sm.get("last_quit")), "Ở LẠI closes the question")
	(layer.find_child("PauseQuit", true, false) as Button).pressed.emit()
	(confirm.find_child("QuitYes", true, false) as Button).pressed.emit()
	_check(bool(sm.get("last_quit")) and int(sd.get("saves")) == saves0 + 1 and not bool(sd.get("active")), "confirming saves the story, then quits (saves %d -> %d)" % [saves0, int(sd.get("saves"))])
	_check(not (sd.call("read_save", save) as Dictionary).is_empty(), "the save on disk is readable")
	sm.call("resume_game")
	# the window's close button
	sd.call("load_game")
	saves0 = int(sd.get("saves"))
	sm.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	_check(int(sd.get("saves")) == saves0 + 1, "closing the window saves the story too")
	sd.call("reset_state")
	sm.set("last_quit", false)
	sm.call("quit_game")
	_check(bool(sm.get("last_quit")), "quit without a story: nothing to save, still quits")

	# --- focus loss
	sm.set("focus_pause", true)
	sm.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(bool(sm.call("is_paused")), "losing the window focus pauses the game")
	sm.call("resume_game")
	sm.set("cinematic_active", true)
	sm.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not bool(sm.call("is_paused")), "no focus pause during a cinematic (Esc is hold-to-skip there)")
	sm.set("cinematic_active", false)
	paused = true   # something else already holds the game (a fail card, a choice)
	sm.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not bool(sm.call("is_paused")), "no pause menu on top of a game that is already held")
	paused = false
	sm.set("focus_pause", false)
	sm.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not bool(sm.call("is_paused")), "focus_pause off: no pause")

	# restore
	sd.call("reset_state")
	sd.set("save_path", String(sd.get("SAVE_PATH")))
	sd.set("nav_enabled", true)
	StoryChapters.unlocks_path = StoryChapters.UNLOCKS_PATH
	StoryChapters.chapters_path = StoryChapters.CHAPTERS_PATH
	StoryChapters.backup_path = StoryChapters.BACKUP_PATH
	scene.queue_free()
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS test_pause_menu")
		quit(0)
	else:
		print("FAILED test_pause_menu: %d" % fails.size())
		quit(1)
