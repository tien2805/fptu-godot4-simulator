# File: res://tests/test_interact.gd
# Headless test of Interact (Wave 8 step 0, spec 2.5). On a stand-in roam: an entry in range gives its label and out of
# range nothing; "" labels and a false "when" are not offered; a higher priority wins, then the nearest; on the bike only
# "mounted" entries; refused while wanted, in a mission (and under any HudSlots hold), in a cinematic, with the map or
# the phone open, unless "always"; a side-activity spot (yield_fns) outranks it; press runs the action; remove, clear
# and a freed owner; the gold rim within 12 m. On the real FreeRoam: the hint strip shows "[E] <label>", [E] runs the
# action, and an entry on a stage hotspot wins over the hotspot (precedence of spec 2.5), which then comes back.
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
	if frames < wait_until:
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
			_roam_hint()
			wait_until = frames + 20
			phase = 3
		3:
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
	for n: Node in [stub, owner_a, map, prop]:
		n.queue_free()
	Interact.reset()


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
		print("SUCCESS: INTERACT (range, priority, mounted, refusals, yield, press, rim, FreeRoam hint and key)")
		quit(0)
	else:
		print("FAILED: %d issues" % fails.size())
		quit(1)
