# File: res://tests/test_story_phone.gd
# Headless test of the story phone (spec A2-D7): threads per sender in SENDERS order with {name} substituted, the unread
# count drops when a thread is shown, evidence slots read "???" until owned, the missions tab shows day / objective / days
# left, player movement and camera input are blocked while it is open (block target controls_enabled) and restored on
# close, [Esc] and [P] close it, the game is not paused.
# Run:  godot --headless --path . --script tests/test_story_phone.gd
extends SceneTree

var fails: Array[String] = []
var frames: int = 0
var sd: Node
var phone: StoryPhone
var target: ThirdPersonController
var layer: CanvasLayer


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("  ✗ ", msg)


func _initialize() -> void:
	print("--- TEST STORY PHONE ---")
	sd = (load("res://scripts/story/StoryDirector.gd") as Script).new()
	sd.name = "PhoneDirector"
	sd.set("nav_enabled", false)
	sd.set("save_path", ("user://test_story_phone_%d.cfg" % OS.get_process_id()))
	root.add_child(sd)
	target = ThirdPersonController.new()
	target.capture_on_click = false
	root.add_child(target)
	layer = CanvasLayer.new()
	root.add_child(layer)
	phone = StoryPhone.new()
	phone.setup(sd, target)
	layer.add_child(phone)


func _process(_d: float) -> bool:
	frames += 1
	if frames < 2:
		return false
	_run()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(("user://test_story_phone_%d.cfg" % OS.get_process_id())))
	if fails.is_empty():
		print("✅ SUCCESS: STORY PHONE (threads, unread, evidence slots, missions, input block)")
		quit(0)
	else:
		print("❌ FAILED: %d issues" % fails.size())
		quit(1)
	return true


## Wave 11 story2: the class group: 3-5 plain lines a day, some after the choices, never unread, kept out of the save.
func _class_chat() -> void:
	var bad: Array[String] = []
	var seen: Dictionary = {}
	for day: int in range(0, 8):
		for ph: String in ["cover", "report"]:
			for br: String in ["take", "refuse"]:
				var ls: Array = ClassChat.of_day(day, {"phuc": ph, "bribe": br} if day > 1 else {})
				if ls.size() < 3 or ls.size() > 5:
					bad.append("day %d: %d lines" % [day, ls.size()])
				for r: Array in ls:
					seen[r[1]] = day
					if String(r[1]).length() > 64 or not ClassChat.NAME_COLORS.has(r[0]):
						bad.append(String(r[1]))
					for i: int in String(r[1]).length():
						if String(r[1]).unicode_at(i) >= 0x2000:
							bad.append("symbol: " + String(r[1]))
	_check(bad.is_empty(), "the class group: 3-5 short plain lines a day (%s)" % str(bad))
	_check(seen.size() >= 34, "no line twice (%d)" % seen.size())
	_check(str(ClassChat.of_day(2, {"phuc": "report"})) != str(ClassChat.of_day(2, {"phuc": "cover"}))
		and str(ClassChat.of_day(7, {"bribe": "take"})) != str(ClassChat.of_day(7, {"bribe": "refuse"})), "it reacts to the choices")
	var n: int = (sd.get("texts") as Array).size()
	var unread: int = int(sd.call("unread_count"))
	phone.open()
	phone.set_tab(0)
	phone.select_thread(ClassChat.NAME)
	var t: String = _texts(phone)
	_check(t.contains("Lớp trưởng") and t.contains("8h thi EOS nha mọi người") and t.contains("đình chỉ 7 ngày"), "Day 1 shows Day 0 and Day 1 with who wrote")
	_check(not t.contains("máy tính bỏ túi"), "and nothing of Day 2 yet")
	_check(phone.find_child("DayHeader0", true, false) != null and phone.find_child("DayHeader1", true, false) != null, "with the day headers")
	_check((sd.get("texts") as Array).size() == n and int(sd.call("unread_count")) == unread, "nothing saved, nothing unread")
	phone.close()


func _run() -> void:
	sd.call("new_story", {"female": true, "name": "Thảo Vy"})
	sd.call("complete_step", "d0_cold")          # the cold open
	sd.call("complete_step", "d0_wake")          # Phúc's text
	sd.call("add_text", "Số lạ", "…")
	sd.call("add_text", "Mr.T", "{name} ơi, em lên phòng 311 nhé.")
	_check(int(sd.call("unread_count")) == 3, "three unread texts")
	_check(phone.thread_names() == PackedStringArray(["Mr.T", "Phúc", "Số lạ", ClassChat.NAME]), "threads in SENDERS order, the class group last: %s" % str(phone.thread_names()))
	_check(not phone.is_open() and not phone.visible and target.controls_enabled, "closed at start, controls on")
	phone.open()
	_check(phone.is_open() and phone.visible and not target.controls_enabled, "open blocks player input")
	_check(not paused, "the game is not paused by the phone")
	_check(phone.thread == "Mr.T" and int(sd.call("unread_count", "Mr.T")) == 0, "opens on the newest unread thread (Mr.T) and marks it read")
	_check(int(sd.call("unread_count")) == 2, "two unread left")
	var all_text: String = _texts(phone)
	_check(all_text.contains("Thảo Vy ơi, em lên phòng 311 nhé."), "Mr.T's text with {name} substituted")
	phone.select_thread("Phúc")
	_check(_texts(phone).contains("Ê!!! Thi EOS 8h đó, 7h05 rồi!!!") and int(sd.call("unread_count", "Phúc")) == 0, "Phúc's thread shown and read")
	phone.set_tab(1)
	var ev: PackedStringArray = phone.evidence_texts()
	_check(ev.size() == 7 and ev[0] == "E1 · ???" and ev[6] == "E7 · ???", "all evidence slots locked: %s" % str(ev))
	sd.call("add_evidence", "E1")
	phone.refresh()
	ev = phone.evidence_texts()
	_check(ev[0] == "E1 · " + StoryMissions.evidence_name("E1") and ev[1] == "E2 · ???", "E1 unlocked, E2 still ???")
	_check(_texts(phone).contains("E2 · ???") and _texts(phone).contains("E1 · " + StoryMissions.evidence_name("E1")), "evidence tab lists locked and owned slots")
	phone.set_tab(2)
	var mt: String = _texts(phone)
	_check(mt.contains("NGÀY 0 · THI EOS") and mt.contains(String(sd.get("objective"))), "missions tab: day chip + objective")
	sd.call("add_text", "Số lạ", "Lần nữa.")
	sd.call("advance_day", 1)
	phone.refresh()
	_check(_texts(phone).contains("Còn 7 ngày"), "missions tab shows the days left on Day 1")
	_check(int(sd.call("unread_count")) == 0, "a new day marks the old days' texts read (the badge counts today's only)")
	sd.call("add_text", "Phúc", "Hôm nay gặp nha.")
	_check(int(sd.call("unread_count")) == 1, "today's new text is the only unread one")
	phone.set_tab(0)
	phone.select_thread("Phúc")
	_check(phone.find_child("DayHeader0", true, false) != null and phone.find_child("DayHeader1", true, false) != null, "the thread shows day headers (Ngày 0, Ngày 1)")
	phone.close()
	_class_chat()
	phone.open()
	phone.set_tab(2)
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	phone._input(esc)
	_check(not phone.is_open() and target.controls_enabled, "Esc closes and restores input")
	phone.open()
	var pk := InputEventKey.new()
	pk.physical_keycode = KEY_P
	pk.pressed = true
	phone._input(pk)
	_check(not phone.is_open() and target.controls_enabled, "P closes")
	target.controls_enabled = false
	phone.open()
	phone.close()
	_check(not target.controls_enabled, "close restores the previous input state (it was off)")
	target.controls_enabled = true


func _texts(n: Node) -> String:
	var out: PackedStringArray = []
	for l: Node in n.find_children("*", "Label", true, false):
		if not l.is_queued_for_deletion():
			out.append((l as Label).text)
	for b: Node in n.find_children("*", "Button", true, false):
		if not b.is_queued_for_deletion():
			out.append((b as Button).text)
	return "\n".join(out)
