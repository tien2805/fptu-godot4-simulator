# File: res://tests/test_roam_loading.gd
# Headless test of the free-roam loading card (plan 2026-11-17-w7-travel.md T6; review tech T3).
#   - the tips of both modes are plain text (no emoji or decorative symbols);
#   - show_then puts the card up at once (top layer, one tip of the mode) and runs the scene change only after the card
#     has had WAIT_FRAMES frames to draw; a second card takes the next tip;
#   - the wait before the scene change is safe (review 8): the tree is paused during it and unpaused after, key presses
#     do not reach the game while the card covers the screen, and a scene change made by someone else during the wait is
#     not overridden (the action is dropped, the card leaves);
#   - release frees the card after its hold and fade; release without a card does nothing;
#   - StageManager.go_to_roam: the card is up before FreeRoam is loaded, FreeRoam becomes the scene, and the card is gone
#     soon after the world is built.
# Run:  godot --headless --path . --script tests/test_roam_loading.gd
extends SceneTree

var fails: Array[String] = []


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("  x ", msg)
	else:
		print("  ok ", msg)


static func _plain(t: String) -> bool:
	for i: int in t.length():
		if t.unicode_at(i) >= 0x2190 or t.unicode_at(i) == 0x2026:
			return false
	return true


class Probe extends Node:
	var keys: int = 0

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventKey and (event as InputEventKey).pressed:
			keys += 1


func _initialize() -> void:
	print("--- TEST ROAM LOADING (the loading card of free roam) ---")
	Engine.max_fps = 60
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await process_frame


func _run() -> void:
	for story: bool in [true, false]:
		var bad: int = 0
		for t: String in RoamLoading.tips(story):
			if not _plain(t) or t.length() < 20:
				bad += 1
				print("    not plain: ", t)
		_check(bad == 0 and RoamLoading.tips(story).size() >= 6, "%d %s tips, plain text" % [RoamLoading.tips(story).size(), "story" if story else "free-play"])
	_check(_plain(RoamLoading.T_TITLE) and _plain(RoamLoading.T_SUB) and _plain(RoamLoading.T_WAIT), "the card's own texts are plain")
	# the card first, the action after it has drawn
	var state: Dictionary = {"ran": false, "frame": -1}
	var f0: int = Engine.get_process_frames()
	RoamLoading.show_then(self, func() -> void:
		state["ran"] = true
		state["frame"] = Engine.get_process_frames() - f0, true)
	var card: RoamLoading = RoamLoading.current()
	_check(card != null and card.get_parent() == root and card.layer >= 120 and card.visible, "the card is up at once, on a top layer under the root")
	_check(card != null and card.tip in RoamLoading.TIPS_STORY and card._tip_label.text == card.tip, "it shows one story tip")
	_check(not bool(state["ran"]), "the scene change has not run yet")
	_check(paused, "the tree is paused while the card waits")
	var probe := Probe.new()
	root.add_child(probe)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	root.push_input(key)
	_check(probe.keys == 0, "a key pressed under the card does not reach the game")
	var ignored: Dictionary = {"ran": false}
	RoamLoading.show_then(self, func() -> void: ignored["ran"] = true, true)
	await _frames(6)
	_check(bool(state["ran"]) and int(state["frame"]) >= RoamLoading.WAIT_FRAMES - 1, "it runs %d drawn frames later" % int(state["frame"]))
	_check(not bool(ignored["ran"]), "a second call while waiting is ignored")
	_check(not paused, "the pause is lifted before the scene change")
	_check(RoamLoading.current() == card and not card.releasing, "the card stays until released")
	var tip1: String = card.tip
	RoamLoading.show_card(self, true)
	_check(RoamLoading.current() == card and card.tip != tip1 and card.tip in RoamLoading.TIPS_STORY, "the next card takes the next tip")
	RoamLoading.release()
	await _frames(2)
	_check(RoamLoading.current() != null, "released: still up for its hold frames")
	await _frames(60)
	_check(RoamLoading.current() == null, "then faded out and freed")
	RoamLoading.release()
	_check(RoamLoading.current() == null, "release without a card does nothing")
	root.push_input(key)
	_check(probe.keys == 1, "with no card the key reaches the game")
	probe.queue_free()
	# another scene change made during the wait is not overridden
	var s1 := Node.new()
	s1.name = "SceneOne"
	root.add_child(s1)
	current_scene = s1
	var late: Dictionary = {"ran": false}
	RoamLoading.show_then(self, func() -> void: late["ran"] = true, true)
	var s2 := Node.new()
	s2.name = "SceneTwo"
	root.add_child(s2)
	current_scene = s2          # someone else changed the scene while the card waited
	s1.queue_free()
	await _frames(6)
	_check(not bool(late["ran"]) and current_scene == s2 and not paused, "a scene change made during the wait stands: the card's own is dropped")
	await _frames(60)
	_check(RoamLoading.current() == null, "and the card leaves")
	current_scene = null
	s2.queue_free()
	await _frames(2)
	# through StageManager
	var sm: Node = root.get_node_or_null("StageManager")
	_check(sm != null, "StageManager autoload")
	if sm:
		sm.call("go_to_roam")
		card = RoamLoading.current()
		_check(card != null and card.tip in RoamLoading.TIPS_ROAM, "go_to_roam: the card is up with a free-play tip")
		_check(current_scene == null or current_scene.name != "FreeRoam", "before FreeRoam is loaded")
		var n: int = 0
		while (current_scene == null or current_scene.name != "FreeRoam") and n < 600:
			await process_frame
			n += 1
		_check(current_scene != null and current_scene.name == "FreeRoam" and int(current_scene.get("build_ms")) > 0,
			"FreeRoam is the scene (built in %d ms)" % (int(current_scene.get("build_ms")) if current_scene else -1))
		await _frames(60)
		_check(RoamLoading.current() == null, "the card is gone once the world has drawn")
	_end()


func _end() -> void:
	if fails.is_empty():
		print("SUCCESS: test_roam_loading")
	else:
		print("FAIL: %d checks" % fails.size())
		for f: String in fails:
			print("  - ", f)
	quit(0 if fails.is_empty() else 1)
