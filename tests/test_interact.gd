# File: res://tests/test_interact.gd
# Headless test of Interact (Wave 8 step 0, spec 2.5). On a stand-in roam: an entry in range gives its label and out of
# range nothing; "" labels and a false "when" are not offered; a higher priority wins, then the nearest; on the bike only
# "mounted" entries; refused while wanted, in a mission (and under any HudSlots hold), in a cinematic, with the map or
# the phone open, unless "always"; a side-activity spot (yield_fns) outranks it; press runs the action; remove, clear
# and a freed owner; the gold rim within 12 m. On the real FreeRoam: the hint strip shows "[E] <label>", [E] runs the
# action, and an entry on a stage hotspot wins over the hotspot (precedence of spec 2.5), which then comes back.
# Fix round: a freed rim prop, rims that follow the refusals / when / "" labels and never strip another system's
# rim, a story marker outranks Interact, set_roam for the two-argument calls, FreeRoam's frame keeps the rims.
# Run:  bash tools/gdtest.sh tests/test_interact.gd
extends SceneTree

const StubRoam: Script = preload("res://tests/support/interact_roam.gd")
const WATCHDOG_FRAMES: int = 3000

var fails: Array[String] = []
var frames: int = 0
var phase: int = 0
var wait_until: int = 0
var ran: Array = []
var roam: Node3D
var hs: Area3D
var wait_ms: int = 0
var rim_prop: Node3D


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_interact")


func _process(_d: float) -> bool:
	frames += 1
	if frames > WATCHDOG_FRAMES:
		fails.append("watchdog (phase %d)" % phase)
		_finish()
		return true
	if frames < wait_until or Time.get_ticks_msec() < wait_ms:
		return false
	match phase:
		0:
			_unit()
			phase = 1
		1:
			roam = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate() as Node3D
			roam.set("crowd_enabled", false)
			root.add_child(roam)
			wait_until = frames + 5
			phase = 2
		2:
			_roam_rim_start()
			wait_ms = Time.get_ticks_msec() + 700
			phase = 3
		3:
			_roam_rim_hold()
			wait_ms = Time.get_ticks_msec() + 700
			phase = 4
		4:
			_roam_rim_end()
			_roam_hint()
			wait_until = frames + 20
			phase = 5
		5:
			_roam_hotspot()
			_finish()
			return true
	return false


func _label(t: String) -> Callable:
	return func() -> String: return t


func _at(p: Vector3) -> Callable:
	return func() -> Vector3: return p


func _act(tag: String) -> Callable:
	return func() -> void: ran.append(tag)


func _unit() -> void:
	Interact.reset()
	var stub: Node3D = StubRoam.new()
	stub.name = "StubRoam"
	root.add_child(stub)
	var owner_a := Node.new()
	root.add_child(owner_a)
	var o := Vector3.ZERO
	var id_a: int = Interact.add(owner_a, _at(Vector3(2.0, 0.0, 0.0)), 3.0, _label("Mua bánh mì"), _act("a"))
	_check(String(Interact.best(o, false, stub).get("label", "")) == "Mua bánh mì", "an entry in range gives its label")
	_check(Interact.best(Vector3(10.0, 0.0, 0.0), false, stub).is_empty(), "out of range: nothing")
	_check(Interact.best(Vector3(2.0, 5.0, 0.0), false, stub).is_empty(), "the distance is 3D (a floor above is out of range)")
	Interact.add(owner_a, _at(Vector3(1.0, 0.0, 0.0)), 3.0, _label(""), _act("empty"))
	var cond: Array = [false]
	Interact.add(owner_a, _at(Vector3(0.5, 0.0, 0.0)), 3.0, _label("Khi được"), _act("when"), {"when": func() -> bool: return bool(cond[0])})
	_check(String(Interact.best(o, false, stub)["label"]) == "Mua bánh mì", "an empty label and a false when are skipped")
	cond[0] = true
	_check(String(Interact.best(o, false, stub)["label"]) == "Khi được", "when true: offered, the nearest wins")
	var id_p: int = Interact.add(owner_a, _at(Vector3(2.9, 0.0, 0.0)), 3.0, _label("Ưu tiên"), _act("prio"), {"priority": 2})
	_check(String(Interact.best(o, false, stub)["label"]) == "Ưu tiên", "a higher priority wins over a nearer entry")
	Interact.remove(id_p)
	cond[0] = false
	# mounted
	_check(Interact.best(o, true, stub).is_empty(), "on the bike: on-foot entries are not offered")
	var id_m: int = Interact.add(owner_a, _at(Vector3(0.0, 0.0, 2.0)), 3.0, _label("Trạm xe buýt"), _act("bus"), {"mounted": true})
	_check(String(Interact.best(o, true, stub).get("label", "")) == "Trạm xe buýt", "on the bike: a mounted entry is offered")
	Interact.remove(id_m)
	# refusals
	var id_al: int = Interact.add(owner_a, _at(Vector3(0.0, 0.0, 2.5)), 3.0, _label("Luôn luôn"), _act("always"), {"always": true, "priority": -5})
	var w: Object = stub.get("wanted")
	w.set("state", "chase")
	_check(String(Interact.best(o, false, stub).get("label", "")) == "Luôn luôn", "wanted: refused except an always entry")
	w.set("state", "free")
	stub.set("mission", true)
	_check(String(Interact.best(o, false, stub).get("label", "")) == "Luôn luôn", "a story mission: refused")
	stub.set("mission", false)
	HudSlots.hold(owner_a)
	_check(HudSlots.quiet() and String(Interact.best(o, false, stub).get("label", "")) == "Luôn luôn", "a mission HUD hold: refused")
	HudSlots.drop(owner_a)
	stub.set("cine_player", owner_a)
	_check(String(Interact.best(o, false, stub).get("label", "")) == "Luôn luôn", "a cinematic: refused")
	stub.set("cine_player", null)
	var map := Control.new()
	root.add_child(map)
	stub.set("map_overlay", map)
	_check(String(Interact.best(o, false, stub).get("label", "")) == "Luôn luôn", "the map open: refused")
	map.visible = false
	_check(String(Interact.best(o, false, stub).get("label", "")) == "Mua bánh mì", "the map closed: offered again")
	(stub.get("phone") as Object).set("open", true)
	_check(String(Interact.best(o, false, stub).get("label", "")) == "Luôn luôn", "the phone open: refused")
	(stub.get("phone") as Object).set("open", false)
	Interact.remove(id_al)
	Interact.yield_fns.append(func() -> bool: return true)
	_check(Interact.best(o, false, stub).is_empty(), "a side-activity spot in reach outranks Interact")
	Interact.yield_fns.clear()
	# press
	_check(Interact.press(o, false, stub) and ran == ["a"], "press runs the best action (%s)" % str(ran))
	_check(not Interact.press(Vector3(50.0, 0.0, 0.0), false, stub), "press with nothing in range: false")
	var owner_b := Node.new()
	root.add_child(owner_b)
	Interact.add(owner_b, _at(Vector3(0.2, 0.0, 0.0)), 3.0, _label("Từ chối"), func() -> bool: return false)
	_check(not Interact.press(o, false, stub), "an action returning false does not take the key")
	Interact.clear(owner_b)
	_check(String(Interact.best(o, false, stub)["label"]) == "Mua bánh mì", "clear(owner) removes its entries")
	Interact.remove(id_a)
	_check(Interact.best(o, false, stub).is_empty(), "remove(id)")
	# a freed owner, and the rim
	var prop := Node3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.0, 1.0, 1.0)
	mi.mesh = bm
	prop.add_child(mi)
	root.add_child(prop)
	var owner_c := Node.new()   # never in the tree: freeing it leaves no deferred work behind
	Interact.add(owner_c, _at(Vector3(5.0, 0.0, 0.0)), 2.0, _label("Bảng thang máy"), _act("lift"), {"rim": prop})
	Interact.update_rims(Vector3(5.0 + Interact.RIM_M - 1.0, 0.0, 0.0))
	_check(Readability.rimmed_count(prop) > 0, "the gold rim within 12 m")
	Interact.update_rims(Vector3(5.0 + Interact.RIM_M + 3.0, 0.0, 0.0))
	_check(Readability.rimmed_count(prop) == 0, "no rim beyond 12 m")
	owner_c.free()
	_check(Interact.count() == 2, "a freed owner's entry drops out (%d left: the empty-label and the when entries)" % Interact.count())
	_check(Interact.best(Vector3(5.0, 0.0, 0.0), false, stub).is_empty(), "nothing offered at the freed owner's spot")
	_fix_round(stub, owner_a)
	for n: Node in [stub, owner_a, map, prop]:
		n.queue_free()
	Interact.reset()


## A prop with one mesh, never in the tree (freeing it leaves no deferred work behind).
func _prop() -> Node3D:
	var prop := Node3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.0, 1.0, 1.0)
	mi.mesh = bm
	prop.add_child(mi)
	return prop


## The review's fix round: freed rim props (S4), rims that follow the refusals and only ever strip their own (S5),
## a story marker outranks Interact (S6), the roam of set_roam (S7).
func _fix_round(stub: Node3D, owner_a: Node) -> void:
	var near := Vector3(5.0, 0.0, 0.0)
	var far := Vector3(5.0 + Interact.RIM_M + 3.0, 0.0, 0.0)
	# S4: the rim prop is freed while rimmed: no script error, the count goes, the entry stays
	var p1: Node3D = _prop()
	var id1: int = Interact.add(owner_a, _at(Vector3(5.0, 0.0, 0.0)), 2.0, _label("Tủ đồ"), _act("p1"), {"rim": p1})
	Interact.update_rims(near, stub)
	_check(Readability.rimmed_count(p1) > 0 and Interact.rims_held() == 1, "the prop is rimmed")
	p1.free()
	Interact.update_rims(near, stub)
	_check(Interact.rims_held() == 0, "a freed rim prop: Interact lets its rim go (%d)" % Interact.rims_held())
	_check(String(Interact.best(near, false, stub).get("label", "")) == "Tủ đồ", "the entry of a freed rim prop is still offered")
	Interact.remove(id1)
	# S5: _prune takes the rim off a freed owner's prop
	var p2: Node3D = _prop()
	var owner_d := Node.new()
	Interact.add(owner_d, _at(Vector3(5.0, 0.0, 0.0)), 2.0, _label("Bảng tin"), _act("p2"), {"rim": p2})
	Interact.update_rims(near, stub)
	_check(Readability.rimmed_count(p2) > 0, "rimmed before the owner goes")
	owner_d.free()
	Interact.count()
	_check(Readability.rimmed_count(p2) == 0 and not p2.is_in_group(Readability.GROUP), "a pruned entry takes its rim off")
	# S5: refusals, "when" and "" labels turn the rim off; "always" keeps it
	var cond: Array = [true]
	var lab: Array = ["Quầy nước"]
	var p3: Node3D = _prop()
	var id3: int = Interact.add(owner_a, _at(Vector3(5.0, 0.0, 0.0)), 2.0, func() -> String: return String(lab[0]), _act("p3"),
			{"rim": p3, "when": func() -> bool: return bool(cond[0])})
	Interact.update_rims(near, stub)
	_check(Readability.rimmed_count(p3) > 0, "an offered entry: rimmed")
	var w: Object = stub.get("wanted")
	w.set("state", "chase")
	Interact.update_rims(near, stub)
	_check(Readability.rimmed_count(p3) == 0, "refused (wanted): no rim")
	w.set("state", "free")
	HudSlots.hold(owner_a)
	Interact.update_rims(near, stub)
	_check(Readability.rimmed_count(p3) == 0, "a mission HUD hold: no rim")
	HudSlots.drop(owner_a)
	stub.set("cine_player", owner_a)
	Interact.update_rims(near, stub)
	_check(Readability.rimmed_count(p3) == 0, "a cinematic: no rim")
	stub.set("cine_player", null)
	Interact.update_rims(near, stub)
	_check(Readability.rimmed_count(p3) > 0, "back in free roam: rimmed again")
	cond[0] = false
	Interact.update_rims(near, stub)
	_check(Readability.rimmed_count(p3) == 0, "when false: no rim")
	cond[0] = true
	lab[0] = ""
	Interact.update_rims(near, stub)
	_check(Readability.rimmed_count(p3) == 0, "label \"\": no rim")
	lab[0] = "Quầy nước"
	Interact.remove(id3)
	_check(Readability.rimmed_count(p3) == 0, "remove takes the rim off")
	var p4: Node3D = _prop()
	var id4: int = Interact.add(owner_a, _at(Vector3(5.0, 0.0, 0.0)), 2.0, _label("Cứu hộ"), _act("p4"), {"rim": p4, "always": true})
	w.set("state", "chase")
	Interact.update_rims(near, stub)
	_check(Readability.rimmed_count(p4) > 0, "an always entry keeps its rim while refused")
	w.set("state", "free")
	Interact.remove(id4)
	# S5: another system's rim is never stripped
	var p5: Node3D = _prop()
	Readability.rim(p5, "enemy")
	var id5: int = Interact.add(owner_a, _at(Vector3(5.0, 0.0, 0.0)), 2.0, _label("Kẻ lạ"), _act("p5"), {"rim": p5})
	Interact.update_rims(near, stub)
	_check(Interact.rims_held() == 0, "a node another system rims is not taken over")
	Interact.update_rims(far, stub)
	Interact.remove(id5)
	_check(p5.is_in_group(Readability.GROUP) and String(p5.get_meta("rim_kind", "")) == "enemy" and Readability.rimmed_count(p5) > 0,
			"another system's rim stays on")
	# S5: two entries on one node share one rim
	var p6: Node3D = _prop()
	var id6a: int = Interact.add(owner_a, _at(Vector3(5.0, 0.0, 0.0)), 2.0, _label("Cửa A"), _act("6a"), {"rim": p6})
	var id6b: int = Interact.add(owner_a, _at(Vector3(5.0, 0.0, 0.0)), 2.0, _label("Cửa B"), _act("6b"), {"rim": p6})
	Interact.update_rims(near, stub)
	Interact.remove(id6a)
	_check(Readability.rimmed_count(p6) > 0, "one of two entries on a node goes: the rim stays")
	Interact.remove(id6b)
	_check(Readability.rimmed_count(p6) == 0, "the last one goes: the rim goes")
	# S5: rim_tick runs update_rims at most every RIM_EVERY_S
	var p7: Node3D = _prop()
	var id7: int = Interact.add(owner_a, _at(Vector3(5.0, 0.0, 0.0)), 2.0, _label("Quạt"), _act("p7"), {"rim": p7})
	Interact._rim_ms = -1000000
	Interact.rim_tick(near, stub)
	_check(Readability.rimmed_count(p7) > 0, "rim_tick updates the rims")
	Interact.rim_tick(far, stub)
	_check(Readability.rimmed_count(p7) > 0, "rim_tick right after: throttled")
	Interact.remove(id7)
	# S6: a story marker in reach outranks Interact
	var id8: int = Interact.add(owner_a, _at(Vector3(5.0, 0.0, 0.0)), 2.0, _label("Hàng rong"), _act("p8"))
	var story: Object = StubRoam.FakeStory.new()
	stub.set("story_roam", story)
	story.set("active_marker", "d1_cong_truong")
	_check(Interact.yields(stub) and Interact.best(near, false, stub).is_empty(), "a story marker in reach: Interact yields")
	story.set("active_marker", "")
	_check(not Interact.yields(stub) and String(Interact.best(near, false, stub).get("label", "")) == "Hàng rong", "no marker: offered again")
	# S7: the roam of set_roam applies to the two-argument calls
	Interact.set_roam(stub)
	_check(Interact.current_roam() == stub, "set_roam: current_roam")
	w.set("state", "chase")
	_check(Interact.best(near, false).is_empty() and Interact.refused(), "best(pos, mounted) applies the set roam's refusals")
	w.set("state", "free")
	story.set("active_marker", "d1_cong_truong")
	_check(Interact.yields() and not Interact.press(near, false), "yields() and press(pos, mounted) read the set roam too")
	story.set("active_marker", "")
	stub.set("story_roam", null)
	var gone := Node.new()
	Interact.set_roam(gone)
	gone.free()
	_check(Interact.current_roam() == null and String(Interact.best(near, false).get("label", "")) == "Hàng rong", "a freed roam: no roam, no refusals")
	Interact.set_roam(null)
	Interact.remove(id8)
	for n: Node3D in [p2, p3, p4, p5, p6, p7]:
		n.free()


## FreeRoam sets itself as Interact's roam, and its physics frame keeps the rims (fix round S5, S7).
func _roam_rim_start() -> void:
	_check(Interact.current_roam() == roam, "FreeRoam calls Interact.set_roam(self)")
	var p: CharacterBody3D = roam.get("player")
	rim_prop = _prop()
	roam.add_child(rim_prop)
	rim_prop.global_position = p.global_position + Vector3(4.0, 0.0, 0.0)
	var at: Vector3 = rim_prop.global_position
	Interact.add(rim_prop, _at(at), 2.0, _label("Máy bán nước"), _act("vend"), {"rim": rim_prop})


func _roam_rim_hold() -> void:
	_check(Readability.rimmed_count(rim_prop) > 0, "FreeRoam's frame puts the rim on")
	HudSlots.hold(rim_prop)


func _roam_rim_end() -> void:
	_check(Readability.rimmed_count(rim_prop) == 0, "a mission HUD hold in FreeRoam: the rim goes off")
	HudSlots.drop(rim_prop)
	Interact.clear(rim_prop)


func _roam_hint() -> void:
	var p: CharacterBody3D = roam.get("player")
	var at: Vector3 = p.global_position + Vector3(1.5, 0.0, 0.0)
	Interact.add(roam, _at(at), 3.0, _label("Thử nghiệm"), _act("roam"))
	var txt: String = String(roam.call("_hint_text"))
	_check(txt == "[E] Thử nghiệm", "FreeRoam's strip shows [E] + label (%s)" % txt)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_E
	ev.pressed = true
	roam.call("_unhandled_input", ev)
	_check(ran.has("roam"), "[E] in FreeRoam runs the action")
	Interact.clear(roam)
	# stand on a stage hotspot for the next phase
	var hl: Array = roam.get("hotspots")
	if _check(not hl.is_empty(), "FreeRoam has stage hotspots"):
		hs = hl[0]
		(p as Object).call("teleport", hs.global_position, 0.0)


func _roam_hotspot() -> void:
	if hs == null:
		return
	_check(roam.get("active_hotspot") == hs, "standing on a stage hotspot")
	var t0: String = String(roam.call("_hint_text"))
	_check(t0.begins_with("[E] Chơi"), "no entry: the hotspot's [E] (%s)" % t0)
	var p: CharacterBody3D = roam.get("player")
	Interact.add(roam, _at(p.global_position), 3.0, _label("Bàn karaoke"), _act("karaoke"))
	var t1: String = String(roam.call("_hint_text"))
	_check(t1 == "[E] Bàn karaoke", "an Interact entry wins over the stage hotspot (%s)" % t1)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_E
	ev.pressed = true
	roam.call("_unhandled_input", ev)
	_check(ran.has("karaoke") and roam.is_inside_tree(), "[E] runs the entry, no stage starts")
	Interact.clear(roam)
	_check(String(roam.call("_hint_text")).begins_with("[E] Chơi"), "the hotspot's [E] comes back")


func _finish() -> void:
	Interact.reset()
	if roam and is_instance_valid(roam):
		roam.queue_free()
	if fails.is_empty():
		print("SUCCESS: INTERACT (range, priority, mounted, refusals, yield, press, rim ownership and refusals, set_roam, FreeRoam hint, key and rims)")
		quit(0)
	else:
		print("FAILED: %d issues" % fails.size())
		quit(1)
