# File: res://scripts/roam/Interact.gd
# One registry for [E] in the open world (Wave 8 step 0, spec 2026-11-17-waves-8-9-master-design.md section 2.5):
# stalls, bus stops, the lift panel, intercoms, dogs, substory people and class markers register here instead of each
# reading KEY_E.
#   var id := Interact.add(owner, func() -> Vector3: return stall.global_position, 2.5,
#           func() -> String: return "Mua bánh mì", func() -> void: _buy(), {"priority": 1, "rim": stall})
#   Interact.remove(id) / Interact.clear(owner)        (entries of a freed owner drop out by themselves)
#   Interact.best(player_pos, mounted, roam) -> {}     or {"id", "label", "priority", "dist", "pos", "owner"}
# opts: "priority" (int, default 0: higher wins, then the nearest), "mounted" (false: only on foot; true: also on the
# bike), "when" (Callable -> bool: the entry is offered only while it says true), "always" (true: offered even while the
# refusals below hold), "rim" (a Node3D: gets the gold Readability "pickup" rim while the player is within RIM_M).
# A label "" means "not now". The distance is measured in 3D (the room above the lobby is not reached from the ground).
#
# FreeRoam: _hint_text shows "[E] " + label (from poll(), which also updates the rims at most 4 times a second) and the
# KEY_E branch of _unhandled_input runs press(). Precedence, unchanged for what exists: a story marker's [E] wins (the
# story layer reads the key first and its hint comes first), then a side-activity spot (Interact yields while one is in
# reach: StorySideActivities.near_id, or any Callable in yield_fns, for stream world's SideHost), then Interact, then a
# stage hotspot.
# Refused (unless "always"): wanted state not "free", a story mission or any mission HUD hold (HudSlots.quiet), a
# cinematic (roam.cine_player, StageManager.cinematic_active, a paused tree), the phone or the map open.
# Static only, no autoload identifiers (compiled before the autoloads in tests).
class_name Interact
extends RefCounted

## The gold rim shows within this distance of the player (spec 2.5).
const RIM_M: float = 12.0
## Rims are updated at most this often (s).
const RIM_EVERY_S: float = 0.25

## Callables -> bool: true while a side-activity spot (or anything else that outranks Interact) holds [E].
static var yield_fns: Array[Callable] = []

static var _entries: Dictionary = {}   # id -> entry Dictionary
static var _next_id: int = 1
static var _rim_ms: int = -1000000


static func add(owner: Node, pos_fn: Callable, radius: float, label_fn: Callable, action_fn: Callable, opts: Dictionary = {}) -> int:
	var id: int = _next_id
	_next_id += 1
	_entries[id] = {
		"id": id, "owner": owner, "pos_fn": pos_fn, "radius": radius, "label_fn": label_fn, "action_fn": action_fn,
		"priority": int(opts.get("priority", 0)), "mounted": bool(opts.get("mounted", false)),
		"when": opts.get("when", Callable()), "always": bool(opts.get("always", false)),
		"rim": opts.get("rim", null), "rimmed": false,
	}
	return id


static func remove(id: int) -> void:
	if _entries.has(id):
		_unrim(_entries[id])
		_entries.erase(id)


## Removes every entry of owner.
static func clear(owner: Node) -> void:
	for id: Variant in _entries.keys():
		if _entries[id]["owner"] == owner:
			remove(int(id))


## Entries alive (a freed owner's entries are dropped first).
static func count() -> int:
	_prune()
	return _entries.size()


## Tests: forget everything.
static func reset() -> void:
	for id: Variant in _entries.keys():
		_unrim(_entries[id])
	_entries.clear()
	yield_fns.clear()
	_rim_ms = -1000000


static func _prune() -> void:
	for id: Variant in _entries.keys():
		var e: Dictionary = _entries[id]
		if not is_instance_valid(e["owner"]) or not (e["pos_fn"] as Callable).is_valid():
			_entries.erase(id)


## true while the world refuses [E] entries (see the header); null roam = never.
static func refused(roam: Node) -> bool:
	if roam == null or not is_instance_valid(roam):
		return false
	if roam.is_inside_tree() and roam.get_tree().paused:
		return true
	var wd: Variant = roam.get("wanted") if "wanted" in roam else null
	if wd is Object and is_instance_valid(wd) and String((wd as Object).get("state")) != "free":
		return true
	if roam.has_method("story_mission_active") and bool(roam.call("story_mission_active")):
		return true
	if HudSlots.quiet():
		return true
	if "cine_player" in roam and roam.get("cine_player") != null:
		return true
	var sm: Node = roam.get_node_or_null("/root/StageManager") if roam.is_inside_tree() else null
	if sm != null and bool(sm.get("cinematic_active")):
		return true
	var map: Variant = roam.get("map_overlay") if "map_overlay" in roam else null
	if map is CanvasItem and is_instance_valid(map) and (map as CanvasItem).visible:
		return true
	return _phone_open(roam)


static func _phone_open(roam: Node) -> bool:
	var phones: Array = []
	if "phone" in roam:
		phones.append(roam.get("phone"))
	var sr: Variant = roam.get("story_roam") if "story_roam" in roam else null
	if sr is Object and is_instance_valid(sr) and "phone" in (sr as Object):
		phones.append((sr as Object).get("phone"))
	for ph: Variant in phones:
		if ph is Object and is_instance_valid(ph) and (ph as Object).has_method("is_open") and bool((ph as Object).call("is_open")):
			return true
	return false


## true while a side-activity spot outranks Interact (StorySideActivities.near_id, or a yield_fns entry).
static func yields(roam: Node) -> bool:
	for f: Callable in yield_fns:
		if f.is_valid() and bool(f.call()):
			return true
	if roam == null or not ("story_roam" in roam):
		return false
	var sr: Variant = roam.get("story_roam")
	if not (sr is Object) or not is_instance_valid(sr):
		return false
	var sa: Variant = (sr as Object).get("side_activities")
	return sa is Object and is_instance_valid(sa) and String((sa as Object).get("near_id")) != "" and (sa as Object).get("current") == null


## The entry [E] would run now: in range, allowed in this state, the highest priority, then the nearest. {} = none.
static func best(player_pos: Vector3, mounted: bool, roam: Node = null) -> Dictionary:
	_prune()
	if _entries.is_empty():
		return {}
	var no: bool = refused(roam)
	if not no and yields(roam):
		return {}
	var out: Dictionary = {}
	for e: Dictionary in _entries.values():
		if no and not bool(e["always"]):
			continue
		if mounted and not bool(e["mounted"]):
			continue
		var w: Callable = e["when"]
		if w.is_valid() and not bool(w.call()):
			continue
		var pv: Variant = (e["pos_fn"] as Callable).call()
		if not (pv is Vector3):
			continue
		var d: float = player_pos.distance_to(pv)
		if d > float(e["radius"]):
			continue
		var pr: int = int(e["priority"])
		if not out.is_empty() and (pr < int(out["priority"]) or (pr == int(out["priority"]) and d >= float(out["dist"]))):
			continue
		var lf: Callable = e["label_fn"]
		var label: String = String(lf.call()) if lf.is_valid() else ""
		if label == "":
			continue
		out = {"id": int(e["id"]), "label": label, "priority": pr, "dist": d, "pos": pv, "owner": e["owner"]}
	return out


## best() for the hint strip, plus the gold rims (at most every RIM_EVERY_S).
static func poll(player_pos: Vector3, mounted: bool, roam: Node = null) -> Dictionary:
	var now: int = Time.get_ticks_msec()
	if now - _rim_ms >= int(RIM_EVERY_S * 1000.0):
		_rim_ms = now
		update_rims(player_pos)
	return best(player_pos, mounted, roam)


## Runs the action of best(); true when an entry took the key.
static func press(player_pos: Vector3, mounted: bool, roam: Node = null) -> bool:
	var b: Dictionary = best(player_pos, mounted, roam)
	if b.is_empty() or not _entries.has(int(b["id"])):
		return false
	var a: Callable = _entries[int(b["id"])]["action_fn"]
	if not a.is_valid():
		return false
	var r: Variant = a.call()
	return not (r is bool) or bool(r)


## The gold "pickup" rim on every entry's "rim" node within RIM_M of the player, off beyond it.
static func update_rims(player_pos: Vector3) -> void:
	_prune()
	for e: Dictionary in _entries.values():
		var rn: Variant = e["rim"]
		if not (rn is Node3D) or not is_instance_valid(rn):
			continue
		var pv: Variant = (e["pos_fn"] as Callable).call()
		var near: bool = pv is Vector3 and player_pos.distance_to(pv) <= RIM_M
		if near and not bool(e["rimmed"]):
			Readability.rim(rn as Node3D, "pickup")
			e["rimmed"] = true
		elif not near and bool(e["rimmed"]):
			_unrim(e)


static func _unrim(e: Dictionary) -> void:
	var rn: Variant = e["rim"]
	if bool(e["rimmed"]) and rn is Node and is_instance_valid(rn):
		Readability.unrim(rn as Node)
	e["rimmed"] = false
