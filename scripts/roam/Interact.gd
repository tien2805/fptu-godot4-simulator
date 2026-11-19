# File: res://scripts/roam/Interact.gd
# One registry for [E] in the open world (Wave 8 step 0, spec 2026-11-17-waves-8-9-master-design.md section 2.5):
# stalls, bus stops, the lift panel, intercoms, dogs, substory people and class markers register here instead of each
# reading KEY_E.
#   var id := Interact.add(owner, func() -> Vector3: return stall.global_position, 2.5,
#           func() -> String: return "Mua bánh mì", func() -> void: _buy(), {"priority": 1, "rim": stall})
#   Interact.remove(id) / Interact.clear(owner)        (entries of a freed owner drop out by themselves, rim and all)
#   Interact.best(player_pos, mounted) -> {}           or {"id", "label", "priority", "dist", "pos", "owner"}
# opts: "priority" (int, default 0: higher wins, then the nearest), "mounted" (false: only on foot; true: also on the
# bike), "when" (Callable -> bool: the entry is offered only while it says true), "always" (true: offered even while the
# refusals below hold), "rim" (a Node3D: gets the gold Readability "pickup" rim while the entry could be offered and the
# player is within RIM_M). A label "" means "not now". The distance is measured in 3D (the room above the lobby is not
# reached from the ground).
#
# FreeRoam calls set_roam(self) in _ready, so best / press / yields / update_rims called without a roam read the
# refusals of the live FreeRoam (a weak reference: a freed roam means "no roam"). _hint_text shows "[E] " + label from
# best(); the KEY_E branch of _unhandled_input runs press(); _physics_process calls rim_tick() every frame, which updates
# the rims at most 4 times a second (its own path: the strip's early returns cannot freeze a rim on). Precedence,
# unchanged for what exists: a story marker's [E] wins (the story layer reads the key first and its hint comes first;
# Interact also yields while StoryRoam.active_marker is set), then a side-activity spot (Interact yields while one is in
# reach: StorySideActivities.near_id, or any Callable in yield_fns, for stream world's SideHost), then Interact, then a
# stage hotspot.
# Refused (unless "always"): wanted state not "free", a story mission or any mission HUD hold (HudSlots.quiet), a
# cinematic (roam.cine_player, StageManager.cinematic_active, a paused tree), the phone or the map open. Rims follow the
# same rules: no rim in a mission, a cinematic, under the phone or the map, nor for a false "when" or a "" label.
# Rims: Interact only takes off a rim it put on. A node another system already rims is left alone (and not counted as
# Interact's); a node that another system re-rims with another kind is not stripped either. Two entries on one node
# share one rim (counted).
# Static only, no autoload identifiers (compiled before the autoloads in tests).
class_name Interact
extends RefCounted

## The gold rim shows within this distance of the player (spec 2.5).
const RIM_M: float = 12.0
## Rims are updated at most this often (s).
const RIM_EVERY_S: float = 0.25
const RIM_KIND: String = "pickup"

## Callables -> bool: true while a side-activity spot (or anything else that outranks Interact) holds [E].
static var yield_fns: Array[Callable] = []

static var _entries: Dictionary = {}   # id -> entry Dictionary
static var _next_id: int = 1
static var _rim_ms: int = -1000000
static var _rim_refs: Dictionary = {}  # instance id of a node Interact rimmed -> entries sharing that rim
static var _roam_ref: WeakRef = null
static var _sm_ref: WeakRef = null
static var _sm_looked: bool = false


static func add(owner: Node, pos_fn: Callable, radius: float, label_fn: Callable, action_fn: Callable, opts: Dictionary = {}) -> int:
	var id: int = _next_id
	_next_id += 1
	_entries[id] = {
		"id": id, "owner": owner, "pos_fn": pos_fn, "radius": radius, "label_fn": label_fn, "action_fn": action_fn,
		"priority": int(opts.get("priority", 0)), "mounted": bool(opts.get("mounted", false)),
		"when": opts.get("when", Callable()), "always": bool(opts.get("always", false)),
		"rim": opts.get("rim", null), "rimmed": false, "rim_id": 0,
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


## Tests: forget everything (the roam too).
static func reset() -> void:
	for id: Variant in _entries.keys():
		_unrim(_entries[id])
	_entries.clear()
	_rim_refs.clear()
	yield_fns.clear()
	_rim_ms = -1000000
	_roam_ref = null
	_sm_ref = null
	_sm_looked = false


## FreeRoam calls it in _ready: the roam whose refusals apply when a call passes no roam. null forgets it.
static func set_roam(roam: Node) -> void:
	_roam_ref = weakref(roam) if roam != null else null


## The roam set by set_roam, or null (none set, or freed).
static func current_roam() -> Node:
	if _roam_ref == null:
		return null
	var r: Variant = _roam_ref.get_ref()
	return r as Node if is_instance_valid(r) and r is Node else null


static func _prune() -> void:
	for id: Variant in _entries.keys():
		var e: Dictionary = _entries[id]
		if not is_instance_valid(e["owner"]) or not (e["pos_fn"] as Callable).is_valid():
			_unrim(e)
			_entries.erase(id)


static func _stage_manager() -> Node:
	if _sm_ref != null:
		var n: Variant = _sm_ref.get_ref()
		if is_instance_valid(n) and n is Node:
			return n as Node
		_sm_ref = null
		_sm_looked = false
	if _sm_looked:
		return null
	_sm_looked = true
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	var sm: Node = ml.root.get_node_or_null("StageManager") if ml != null else null
	if sm != null:
		_sm_ref = weakref(sm)
	return sm


## true while the world refuses [E] entries (see the header); null roam = the roam of set_roam; none = never.
static func refused(roam: Node = null) -> bool:
	if roam == null:
		roam = current_roam()
	if roam == null or not is_instance_valid(roam):
		return false
	if roam.is_inside_tree() and roam.get_tree().paused:
		return true
	var wd: Variant = roam.get("wanted") if "wanted" in roam else null
	if is_instance_valid(wd) and wd is Object and String((wd as Object).get("state")) != "free":
		return true
	if roam.has_method("story_mission_active") and bool(roam.call("story_mission_active")):
		return true
	if HudSlots.quiet():
		return true
	if "cine_player" in roam and is_instance_valid(roam.get("cine_player")):
		return true
	var sm: Node = _stage_manager() if roam.is_inside_tree() else null
	if sm != null and bool(sm.get("cinematic_active")):
		return true
	var map: Variant = roam.get("map_overlay") if "map_overlay" in roam else null
	if is_instance_valid(map) and map is CanvasItem and (map as CanvasItem).visible:
		return true
	return _phone_open(roam)


static func _phone_open(roam: Node) -> bool:
	var phones: Array = []
	if "phone" in roam:
		phones.append(roam.get("phone"))
	var sr: Variant = roam.get("story_roam") if "story_roam" in roam else null
	if is_instance_valid(sr) and sr is Object and "phone" in (sr as Object):
		phones.append((sr as Object).get("phone"))
	for ph: Variant in phones:
		if is_instance_valid(ph) and ph is Object and (ph as Object).has_method("is_open") and bool((ph as Object).call("is_open")):
			return true
	return false


## true while something outranks Interact: a story marker the player stands at (StoryRoam.active_marker), a
## side-activity spot (StorySideActivities.near_id) or a yield_fns entry. null roam = the roam of set_roam.
static func yields(roam: Node = null) -> bool:
	for f: Callable in yield_fns:
		if f.is_valid() and bool(f.call()):
			return true
	if roam == null:
		roam = current_roam()
	if roam == null or not is_instance_valid(roam) or not ("story_roam" in roam):
		return false
	var sr: Variant = roam.get("story_roam")
	if not is_instance_valid(sr) or not (sr is Object):
		return false
	if "active_marker" in (sr as Object) and String((sr as Object).get("active_marker")) != "":
		return true
	var sa: Variant = (sr as Object).get("side_activities") if "side_activities" in (sr as Object) else null
	return is_instance_valid(sa) and sa is Object and String((sa as Object).get("near_id")) != "" and (sa as Object).get("current") == null


## The entry [E] would run now: in range, allowed in this state, the highest priority, then the nearest. {} = none.
## null roam = the roam of set_roam (FreeRoam), so the two-argument call applies the refusals.
static func best(player_pos: Vector3, mounted: bool, roam: Node = null) -> Dictionary:
	_prune()
	if _entries.is_empty():
		return {}
	if roam == null:
		roam = current_roam()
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


## FreeRoam's _physics_process calls it every frame: update_rims at most every RIM_EVERY_S.
static func rim_tick(player_pos: Vector3, roam: Node = null) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _rim_ms < int(RIM_EVERY_S * 1000.0):
		return
	_rim_ms = now
	update_rims(player_pos, roam)


## The gold "pickup" rim on the "rim" node of every entry that could be offered now (not refused unless "always",
## "when" true, a label) within RIM_M of the player; off otherwise. null roam = the roam of set_roam.
static func update_rims(player_pos: Vector3, roam: Node = null) -> void:
	_prune()
	if roam == null:
		roam = current_roam()
	var no: bool = refused(roam)
	for e: Dictionary in _entries.values():
		var rn: Variant = e["rim"]
		if not is_instance_valid(rn) or not (rn is Node3D):
			_unrim(e)   # a freed rim node: only the count goes
			continue
		var want: bool = not no or bool(e["always"])
		if want:
			var pv: Variant = (e["pos_fn"] as Callable).call()
			want = pv is Vector3 and player_pos.distance_to(pv) <= RIM_M
		if want:
			var w: Callable = e["when"]
			want = not w.is_valid() or bool(w.call())
		if want:
			var lf: Callable = e["label_fn"]
			want = lf.is_valid() and String(lf.call()) != ""
		if want and not bool(e["rimmed"]):
			_rim(e)
		elif not want and bool(e["rimmed"]):
			_unrim(e)


static func _rim(e: Dictionary) -> void:
	var rn: Node3D = e["rim"]
	var iid: int = rn.get_instance_id()
	if _rim_refs.has(iid):
		_rim_refs[iid] = int(_rim_refs[iid]) + 1   # another entry of Interact's already rims this node
	elif rn.is_in_group(Readability.GROUP):
		return   # another system's rim: left alone, and not Interact's to take off
	else:
		Readability.rim(rn, RIM_KIND)
		_rim_refs[iid] = 1
	e["rimmed"] = true
	e["rim_id"] = iid


static func _unrim(e: Dictionary) -> void:
	if not bool(e["rimmed"]):
		return
	e["rimmed"] = false
	var iid: int = int(e["rim_id"])
	var left: int = int(_rim_refs.get(iid, 0)) - 1
	if left > 0:
		_rim_refs[iid] = left
		return
	_rim_refs.erase(iid)
	var rn: Variant = e["rim"]
	if is_instance_valid(rn) and rn is Node and (rn as Node).is_in_group(Readability.GROUP) \
			and String((rn as Node).get_meta("rim_kind", "")) == RIM_KIND:
		Readability.unrim(rn as Node)


## Tests: how many nodes Interact holds a rim on.
static func rims_held() -> int:
	return _rim_refs.size()
