# File: res://scripts/shops/BusStops.gd
# "VèoBus" (Wave 9 stream shops, spec 2026-11-17-waves-8-9-master-design.md section 12.3), made by ShopHost in every
# mode (story free roam, KHÁM PHÁ CAMPUS, the free days).
#   - Stops: the bus_stop POIs of the map plus the two bus-stop landmarks, a landmark within MERGE_M of a POI being the
#     same stop: 33 stops, ids "s01".."s33" in map order, names "Trạm <display>" (a second stop of the same name gets
#     " 2"). stops(md) is static and cached.
#   - Found by passing within FIND_M (a 4 Hz check, on foot or riding): [done] stop, a soft "ting", the hint
#     "Đã biết trạm: <tên>". The completion group "stop" (ShopHost registers it).
#   - [E] at a found stop (Interact, on foot or on the bike): the panel lists the other found stops nearest first, "Vé 10
#     Cóc Vàng". A ride: refused in a mission (a HUD hold, a story mission, a cinematic) and at two stars or more; at one
#     star, boarding unseen clears the star (seen: refused). The fare (ShopData.BUS_FARE) is spent first; a CARD_S card
#     "VèoBus: A đi B · chậm mà chắc" with a driver line; under the card, FreeRoam.travel_to puts the player at the
#     target stop with the bike parked behind or beside (when the bike was out; FreeRoam.travel_spot), and the clock moves on by the trip (story:
#     StoryTravel.add_clock; free play: clock_offset_min).
# No autoload identifiers here. Work runs at 4 Hz (discovery) or while a ride's card shows.
class_name BusStops
extends Node

const FIND_M: float = 25.0
const USE_M: float = 4.5
const MERGE_M: float = 8.0
const TICK_S: float = 0.25
const CARD_S: float = 2.5
const TRAVEL_AT_S: float = 0.35
const BUS_MPM: float = 500.0          # 30 km/h: metres per minute of a trip
const MIN_TRIP_MIN: int = 4
const T_FOUND: String = "Đã biết trạm: %s"
const T_USE: String = "Đi VèoBus"
const T_TITLE: String = "VÈOBUS"
const T_SUB: String = "Trạm %s · Vé %d Cóc Vàng · %s"
const T_ROW: String = "%s"
const T_DIST: String = "%s km"
const T_RIDE: String = "Lên xe"
const T_NONE: String = "Chưa biết trạm nào khác. Chạy ngang trạm xe buýt để biết thêm."
const T_CARD: String = "VèoBus: %s đi %s · %s"
const T_MISSION: String = "Đang làm nhiệm vụ, không đi xe buýt được."
const T_STARS: String = "Đang bị truy nã gắt quá, tài xế không dám chở!"
const T_SEEN: String = "Bị nhìn thấy rồi, lên xe là bị tóm. Trốn đã!"
const T_REASON: String = "Vé VèoBus"
const T_BLOCKED: String = "Trạm bên kia đang kẹt xe, chưa đi được."
const PIN_COLOR := Color("#7CFF4F")

static var _stops: Array[Dictionary] = []
static var _stops_md: int = 0

var roam: Node3D
var riding: bool = false
var ride_t: float = 0.0
var ride_from: String = ""
var ride_to: String = ""
var travelled: bool = false
var rides: int = 0                   # tests
var last_card: String = ""           # tests: the card's text
var ride_plan: Dictionary = {}
var card: CanvasLayer
var _card_title: Label
var _card_line: Label
var _tick_t: float = 0.0
var _ids: Array[int] = []
var _bike_lock_was: bool = false
var riding_locked_bike: bool = false


## The stops of the map (cached per MapData): {id, name, pos: Vector2}.
static func stops(md: MapData) -> Array[Dictionary]:
	if md == null:
		return []
	if _stops_md == md.get_instance_id() and not _stops.is_empty():
		return _stops
	var raw: Array = []
	for p: Dictionary in md.pois():
		if String(p.get("kind", "")) == "bus_stop":
			raw.append([Vector2(float(p["x"]), float(p["z"])), String(p.get("display", p.get("name", "")))])
	for key: String in ["bus_stop_fpt", "bus_stop_hutech"]:
		var lm: Variant = md.landmark(key)
		if lm is Array and (lm as Array).size() == 2:
			var q := Vector2(float(lm[0]), float(lm[1]))
			var dup: bool = false
			for r: Array in raw:
				if (r[0] as Vector2).distance_to(q) < MERGE_M:
					dup = true
			if not dup:
				raw.append([q, "Trạm VèoBus"])
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	for i: int in raw.size():
		var nm: String = String(raw[i][1])
		seen[nm] = int(seen.get(nm, 0)) + 1
		var label: String = "Trạm " + nm + ("" if int(seen[nm]) == 1 else " %d" % int(seen[nm]))
		out.append({"id": "s%02d" % (i + 1), "name": label, "pos": raw[i][0]})
	_stops = out
	_stops_md = md.get_instance_id()
	return _stops


static func stop(md: MapData, id: String) -> Dictionary:
	for s: Dictionary in stops(md):
		if String(s["id"]) == id:
			return s
	return {}


static func found(id: String) -> bool:
	return Progress.done("stop", id)


func setup(r: Node3D) -> void:
	roam = r
	name = "BusStops"
	var md: MapData = r.get("md")
	for s: Dictionary in stops(md):
		var sid: String = String(s["id"])
		var p: Vector2 = s["pos"]
		var at := Vector3(p.x, 0.0, p.y)
		_ids.append(Interact.add(self, func() -> Vector3: return at, USE_M,
			func() -> String: return T_USE if BusStops.found(sid) else "",
			open_panel.bind(sid), {"priority": 1, "mounted": true}))


func _exit_tree() -> void:
	for id: int in _ids:
		Interact.remove(id)
	_ids.clear()
	if riding:
		_end_ride()


func md() -> MapData:
	return roam.get("md") if roam != null and is_instance_valid(roam) else null


# ---------------------------------------------------------------------------
# Discovery (4 Hz)
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	if riding:
		_ride_tick(delta)
		return
	_tick_t -= delta
	if _tick_t > 0.0:
		return
	_tick_t = TICK_S
	if roam == null or not is_instance_valid(roam) or roam.get("cine_player") != null:
		return
	var p: Vector3 = roam.call("roam_position")
	discover_at(Vector2(p.x, p.z))


## Marks every stop within FIND_M of q as found (with the ting and the hint). Returns how many were new.
func discover_at(q: Vector2) -> int:
	var n: int = 0
	for s: Dictionary in stops(md()):
		var sid: String = String(s["id"])
		if found(sid) or (s["pos"] as Vector2).distance_squared_to(q) > FIND_M * FIND_M:
			continue
		if Progress.mark("stop", sid):
			n += 1
			ShopSfx.play_ui(self, "ting", -6.0)
			if roam.has_method("flash_hint"):
				roam.call("flash_hint", T_FOUND % String(s["name"]))
	return n


## Shots and tests: every stop found at once (no ting, no hint). Returns how many were new.
func discover_all() -> int:
	var n: int = 0
	for s: Dictionary in stops(md()):
		if Progress.mark("stop", String(s["id"])):
			n += 1
	return n


# ---------------------------------------------------------------------------
# The ride
# ---------------------------------------------------------------------------
## Why a ride cannot start now ("" = it can). Pure: the star rule's clearing happens in ride().
func refusal() -> String:
	if riding:
		return T_MISSION                      # an [E] under the card
	if HudSlots.quiet() or roam.get("cine_player") != null:
		return T_MISSION
	if roam.has_method("story_mission_active") and bool(roam.call("story_mission_active")):
		return T_MISSION
	var sm: Node = get_node_or_null("/root/StageManager")
	if sm != null and bool(sm.get("cinematic_active")):
		return T_MISSION
	var w: Variant = roam.get("wanted")
	if w is Object and is_instance_valid(w):
		var stars: int = int(w.get("stars"))
		if stars >= 2 or String(w.get("state")) != "free":
			return T_STARS
		if stars == 1 and bool(w.get("seen")):
			return T_SEEN
	return ""


## The other found stops, nearest first: [{id, name, dist}].
func destinations(from_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var a: Dictionary = stop(md(), from_id)
	if a.is_empty():
		return out
	for s: Dictionary in stops(md()):
		var sid: String = String(s["id"])
		if sid == from_id or not found(sid):
			continue
		out.append({"id": sid, "name": String(s["name"]), "dist": (s["pos"] as Vector2).distance_to(a["pos"])})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["dist"]) < float(y["dist"]))
	return out


func open_panel(from_id: String) -> bool:
	var host: Node = get_parent()
	if host == null or not host.has_method("ui"):
		return false
	var ui: ShopUI = host.call("ui")
	if ui.is_open():
		return false
	var why: String = refusal()
	if why != "":
		if roam.has_method("flash_hint"):
			roam.call("flash_hint", why)
		return true
	var a: Dictionary = stop(md(), from_id)
	return ui.open(roam, T_TITLE, T_SUB % [String(a.get("name", "")).trim_prefix("Trạm "), ShopData.BUS_FARE,
		StreetNames.BUS_SLOGAN], _rows.bind(from_id, ui), refusal)


func _rows(from_id: String, ui: ShopUI) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var fare: int = ShopData.BUS_FARE
	for d: Dictionary in destinations(from_id):
		var km: String = (T_DIST % String.num(float(d["dist"]) / 1000.0, 1)).replace(".", ",")
		out.append({"title": String(d["name"]), "right": km, "desc": "Một chuyến VèoBus tới %s, khoảng %d phút." % [
			String(d["name"]), trip_minutes(float(d["dist"]))], "price": "Vé %d Cóc Vàng" % fare,
			"actions": [{"key": "enter", "label": T_RIDE, "fn": func() -> String:
				return ride(from_id, String(d["id"]))}]})
	if out.is_empty():
		out.append({"title": T_NONE, "right": "", "desc": "", "price": "", "dim": true, "actions": []})
	return out


## Where a ride would put the player and the bike (FreeRoam.travel_spot, the w7 trip skip: a dry spot near the stop
## and, when the bike is out, a spot for it behind or beside, probed with the bike's capsule). {} or ok false = no spot.
func plan_for(from_id: String, to_id: String) -> Dictionary:
	var a: Dictionary = stop(md(), from_id)
	var b: Dictionary = stop(md(), to_id)
	if b.is_empty() or roam == null or not roam.has_method("travel_spot"):
		return {}
	var bp: Vector2 = b["pos"]
	var dir: Vector2 = (bp - (a["pos"] as Vector2)).normalized() if not a.is_empty() else Vector2(0.0, -1.0)
	var yaw: float = atan2(-dir.x, -dir.y)
	return roam.call("travel_spot", Transform3D(Basis(Vector3.UP, yaw), Vector3(bp.x, 0.0, bp.y)))


static func trip_minutes(dist_m: float) -> int:
	return maxi(MIN_TRIP_MIN, int(round(dist_m / BUS_MPM)))


## Rides from one found stop to another. "" when the ride started (the card shows), else why not (nothing spent).
## The ride owns the controls: it closes the shop panel first (ShopUI.close gives them back), then locks the player and,
## when mounted, the bike until the card goes; the dismount under the card (travel_to) does not unlock them.
func ride(from_id: String, to_id: String) -> String:
	if riding:
		return T_MISSION
	var why: String = refusal()
	if why != "":
		return why
	var a: Dictionary = stop(md(), from_id)
	var b: Dictionary = stop(md(), to_id)
	if a.is_empty() or b.is_empty() or not found(to_id) or from_id == to_id:
		return T_NONE
	if Progress.wallet() < ShopData.BUS_FARE:
		return ShopUI.T_SHORT
	var plan: Dictionary = plan_for(from_id, to_id)
	if not bool(plan.get("ok", false)):
		return T_BLOCKED                      # nowhere to stand at the other stop: nothing spent
	if not Progress.spend(ShopData.BUS_FARE, T_REASON):
		return ShopUI.T_SHORT
	ride_plan = plan
	var w: Variant = roam.get("wanted")
	if w is Object and is_instance_valid(w) and int(w.get("stars")) == 1:
		w.call("clear")                       # boarding unseen at one star: the bus loses them
	riding = true
	travelled = false
	ride_t = 0.0
	ride_from = from_id
	ride_to = to_id
	rides += 1
	var host: Node = get_parent()
	if host != null and host.has_method("ui"):
		var ui: ShopUI = host.call("ui")
		if ui != null and ui.is_open():
			ui.close()
	_lock(true)
	_show_card(String(a["name"]).trim_prefix("Trạm "), String(b["name"]).trim_prefix("Trạm "))
	return ""


func _show_card(from_name: String, to_name: String) -> void:
	if card == null:
		card = CanvasLayer.new()
		card.name = "BusCard"
		card.layer = 90
		add_child(card)
		var bg := ColorRect.new()
		bg.color = Color(0.05, 0.03, 0.1, 0.96)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(bg)
		var box := VBoxContainer.new()
		box.set_anchors_preset(Control.PRESET_CENTER)
		box.grow_horizontal = Control.GROW_DIRECTION_BOTH
		box.grow_vertical = Control.GROW_DIRECTION_BOTH
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 14)
		card.add_child(box)
		_card_title = Buffs.label("", 26, Color("#7CFF4F"))
		_card_title.name = "CardTitle"
		_card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_card_title.autowrap_mode = TextServer.AUTOWRAP_OFF
		box.add_child(_card_title)
		_card_line = Buffs.label("", 17, Color("#F4F1FF"))
		_card_line.name = "CardLine"
		_card_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_card_line.autowrap_mode = TextServer.AUTOWRAP_OFF
		box.add_child(_card_line)
	last_card = T_CARD % [from_name, to_name, StreetNames.BUS_SLOGAN]
	_card_title.text = last_card
	_card_line.text = ShopData.DRIVER_LINES[randi() % ShopData.DRIVER_LINES.size()]
	card.visible = true
	HudSlots.curtain(card, true)


func _ride_tick(delta: float) -> void:
	ride_t += delta
	if not travelled and ride_t >= TRAVEL_AT_S:
		travelled = true
		_arrive()
	if ride_t >= CARD_S:
		_end_ride()


## Under the card: the player at the target stop, the bike parked beside it, the clock moved on.
func _arrive() -> void:
	if roam == null or not is_instance_valid(roam):
		return
	var a: Dictionary = stop(md(), ride_from)
	var b: Dictionary = stop(md(), ride_to)
	if b.is_empty():
		return
	var bp: Vector2 = b["pos"]
	var plan: Dictionary = ride_plan if not ride_plan.is_empty() else plan_for(ride_from, ride_to)
	if bool(plan.get("ok", false)):
		roam.call("travel_to", plan)
		_lock(true)                           # dismount_bike gave the player the controls back
	var mins: int = trip_minutes((bp - (a["pos"] as Vector2)).length() if not a.is_empty() else 0.0)
	var sr: Variant = roam.get("story_roam")
	var tr: Variant = (sr as Object).get("travel") if sr is Object and is_instance_valid(sr) else null
	if tr is Object and is_instance_valid(tr) and tr.has_method("add_clock"):
		tr.call("add_clock", mins)
	else:
		roam.set("clock_offset_min", int(roam.get("clock_offset_min")) + mins)
		var hud: Variant = roam.get("vice_hud")
		if hud is Object and is_instance_valid(hud) and roam.has_method("clock_text"):
			hud.call("set_clock", roam.call("clock_text"))


func _end_ride() -> void:
	riding = false
	ride_plan = {}
	if card != null:
		HudSlots.curtain(card, false)
		card.visible = false
	_lock(false)


## on: the player's controls off and, when mounted, the bike locked. off: the player back (not when mounted), the bike's
## lock as it was before the ride.
func _lock(on: bool) -> void:
	if roam == null or not is_instance_valid(roam):
		return
	var pl: Variant = roam.get("player")
	var bk: Variant = roam.get("bike")
	var mounted: bool = bool(roam.get("mounted"))
	if pl is Object and is_instance_valid(pl):
		(pl as Object).set("controls_enabled", false if on else not mounted)
	if bk is Object and is_instance_valid(bk):
		if on and mounted:
			if not riding_locked_bike:
				_bike_lock_was = bool((bk as Object).get("is_controls_locked"))
				riding_locked_bike = true
			(bk as Object).set("is_controls_locked", true)
		elif not on and riding_locked_bike:
			(bk as Object).set("is_controls_locked", _bike_lock_was)
			riding_locked_bike = false


## Map pins of the found stops (small green circles, no label).
func map_pins() -> Array:
	var out: Array = []
	for s: Dictionary in stops(md()):
		if found(String(s["id"])):
			out.append([s["pos"], PIN_COLOR])
	return out


## Radar blips of the found stops within `r` m.
func blips_near(q: Vector2, r: float, out: Array[Dictionary]) -> void:
	for s: Dictionary in stops(md()):
		if found(String(s["id"])) and (s["pos"] as Vector2).distance_squared_to(q) <= r * r:
			out.append({"pos": s["pos"], "color": PIN_COLOR, "shape": "circle"})
