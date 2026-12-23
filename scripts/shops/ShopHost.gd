# File: res://scripts/shops/ShopHost.gd
# The shops in the open world (Wave 9 stream shops, spec 2026-11-17-waves-8-9-master-design.md sections 12.0 to 12.3),
# a RoamExtras system (story free roam, KHÁM PHÁ CAMPUS, the free days).
#   - Places (ShopData.PLACES): the ten food places and the two garage branches, each a small code-built front (a cart
#     with an awning and string lights, the Cóc Mart counter, an open garage shed) with its sign (the names of
#     StreetNames, spec 18.3). Placement (place_all, cached per roam): the anchor, then the nearest point on rings
#     RING_STEP m apart that is at least NightRoads.CINE_CLEAR + 1 m from every baked cinematic stage point (spec 2.7),
#     outside BE6Site's keep-clear circles, GAP_M from the other shops, on dry ground (FreeRoam.free_spot_at at the
#     front, the centre and the sides), off every road (a road's half width + ROAD_CLEAR_M) and facing the nearest road
#     within ROAD_NEAR_M (the Cóc Mart counter stands at the campus shop door, facing out of the building).
#   - [E]: an Interact entry per place (food: on foot; the garage: also on the bike), the gold rim within 12 m, the
#     panel (ShopUI). Refused while wanted ("Đang bị truy nã, chủ quán đóng cửa rồi!"). "Ăn ngay" closes the panel and
#     plays the eat clip for EAT_S at the stall; "Mang đi" puts the dish in the bag. Trà đá pins the nearest lost card not
#     found yet on the map ("Hóng chuyện"), or tells a prank still to do when every card is found.
#   - Radar blips (FreeRoam.blip_sources, rebuilt at 4 Hz): the places within BLIP_M, the found bus stops, the Trà đá pin.
#   - Map pins: map_pins(), square pins with the shop names and the found stops (green). They reach the [M] map only
#     through FreeRoam._sync_map_hotspots (stream week's file, one line for the integrator): any list set from outside
#     is undone by that sync at the HUD rate, and each round trip redraws the map's static layer.
#   - The buff chips (TOP_LEFT order 3, a roam claim: quiet in a mission) and, when a mission takes the HUD while a buff
#     runs, the start line "Đang có: ..." for Buffs.LINE_S.
#   - VèoBus (BusStops, a child), the garage's looks on the free-roam bike (Garage.apply_looks), the completion groups
#     "dish" (13), "garage" (9) and "stop" (33), their lists, and the bag section of the "Hồ sơ" page.
#   - Wave 11 (stream shops2): "Shop Đồ Si Tuyển" and its fitting booth (Outfits; the booth's [E] stays while wanted, for
#     "Thay đồ cắt đuôi"), "Sạp Đồ Chơi Ba Trợn" (PrankTools.shop_rows), the groups "outfit" (8), "hat" (6) and "room"
#     (16, DecorShop), and keepout(): the discs StreetLayer leaves free for the three new fronts.
# Every system here runs at 4 Hz or on a signal; nothing is allocated per frame. No autoload identifiers here.
class_name ShopHost
extends Node

const TICK_S: float = 0.25
const RING_STEP: int = 2
const MAX_R: int = 150
const GAP_M: float = 12.0
const CARD_GAP_M: float = 8.0             # from every lost student card (Collectibles): the card's label is not the shop's
const ROAD_CLEAR_M: float = 1.6
const ROAD_NEAR_M: float = 22.0
const ROAD_SCAN_M: float = 260.0
const FRONT_M: float = 1.9
const USE_M: float = 2.8
const BLIP_M: float = 140.0
const STOP_BLIP_M: float = 90.0
const EAT_S: float = 1.5
const AWAY_M: float = 7.0
const KEEP: Dictionary = {"si_tuyen": Vector2(3030.9, -391.6), "fitting_booth": Vector2(3560.8, -234.5), "ba_tron": Vector2(1955.5, -79.5)}
const KEEP_R: float = 4.5
const DISH_TOTAL: int = 13
const GARAGE_TOTAL: int = 9
const STOP_TOTAL: int = 33
const GROUP_ORDER: Array = [["dish", "Thực đơn", 70], ["garage", "Tiệm sửa xe", 71], ["stop", "Trạm VèoBus", 72]]
## w11-shops2: what is owned of the clothes, the accessories and the room's things (counted by their unlocks).
const OWN_GROUPS: Array = [["outfit", "Quần áo", 73], ["hat", "Phụ kiện", 74], ["room", "Đồ trang trí phòng", 75]]
const T_FOOD_USE: String = "Ghé %s"
const T_GARAGE_USE: String = "Vào %s"
const T_BOOTH_USE: String = "Vào phòng thử đồ"
const T_FOOD_SUB: String = "Ăn ngay để hồi máu và có bùa · mang đi bỏ túi (3 món) · không tốn buổi"
const T_EAT: String = "Ăn ngay"
const T_CARRY: String = "Mang đi"
const T_EATEN: String = "Ngon!"
const T_BAGGED: String = "Đã bỏ túi. Ăn trong tab Hồ sơ của điện thoại."
const T_HEAL: String = "Hồi %d máu."
const T_HEAL_FULL: String = "Hồi đầy máu."
const T_BUFF: String = " Bùa \"%s\": %s (%d phút)."
const T_MISSION: String = "Đang làm nhiệm vụ, quán chưa bán."
const T_AWAY: String = "Đi xa quán rồi."
## The pin is on the radar always, on the [M] map only once FreeRoam._sync_map_hotspots appends map_pins() (the
## integrator's line): hong_chuyen() picks the text that is true now.
const T_HONG_CARD: String = "Cô Sáu: nghe nói có tấm thẻ sinh viên rớt quanh đây, cô chỉ lên radar rồi đó."
const T_HONG_CARD_MAP: String = "Cô Sáu: nghe nói có tấm thẻ sinh viên rớt quanh đây, cô ghim lên bản đồ rồi đó."
const T_HONG_PRANK: String = "Cô Sáu: thẻ thì tụi bây nhặt hết rồi. Mà nghe nói có đứa định %s..."
const T_HONG_NONE: String = "Cô Sáu: dạo này khu mình yên quá, chẳng có gì để hóng."
const T_HONG_PIN: String = "Hóng"
const T_DISH_ROW: String = "  %s"
const T_DISH_NOT: String = "  ??? (chưa ăn)"
const HONG_COLOR := Color("#FF4FA3")
const GARAGE_COLOR := Color("#3FF2FF")

## The fronts' draw cost (review S7): the parts of a front merge into two meshes (one that casts shadows, one for the
## small parts that do not), one surface per shared material; every mesh and sign fades out by VIS_END_M. Tests turn
## merge_fronts off to count the unmerged draws.
const VIS_END_M: float = 120.0
const VIS_MARGIN_M: float = 10.0
const SMALL_MAX_M: float = 0.5          # a part whose largest side is under this, or ...
const THIN_M: float = 0.1               # ... whose thinnest side is under this, casts no shadow
static var merge_fronts: bool = true
static var _mats: Dictionary = {}       # "color|glow" -> the shared material
static var _placed: Dictionary = {}       # roam instance id -> {place id -> {"pos": Vector3, "yaw": float, "front": Vector3}}
static var _wired: bool = false

var roam: Node3D
var nodes: Dictionary = {}                # place id -> Node3D (the front)
var interact_ids: Array[int] = []
var ui_node: ShopUI
var bus: BusStops
var hud_layer: CanvasLayer
var chip_holder: Control
var chip_label: Label
var line_label: Label
var hong_pin: Variant = null              # Vector2 of the Trà đá pin, null when none
var hong_card: int = -1
var eating: bool = false
var blip_cache: Array[Dictionary] = []
var _tick_t: float = 0.0
var _chip_rev: int = -1
var _quiet_was: bool = false
var _line_t: float = 0.0
var _eat_t: float = 0.0
var _eat_controls: bool = true


static func attach(r: Node3D) -> Node:
	if r == null or r.get("player") == null or not r.has_method("free_spot_at") or r.get("md") == null:
		return null
	var h := ShopHost.new()
	h.name = "ShopHost"
	h.roam = r
	r.add_child(h)
	h._setup()
	return h


## The completion groups, the lists and the bag section (ProfilePage asks every RoamExtras script; idempotent).
static func register_groups() -> void:
	for g: Array in GROUP_ORDER:
		var total: int = DISH_TOTAL if g[0] == "dish" else (GARAGE_TOTAL if g[0] == "garage" else STOP_TOTAL)
		Progress.register_group(String(g[0]), String(g[1]), total, int(g[2]))
	for o: Array in OWN_GROUPS:
		var ids: Array[String] = own_ids(String(o[0]))
		Progress.register_group(String(o[0]), String(o[1]), ids.size(), int(o[2]), ShopHost.count_own.bind(String(o[0])))
	ProfilePage.set_detail("dish", ShopHost.dish_list)
	ProfilePage.set_detail("garage", ShopHost.garage_list)
	ProfilePage.add_section(40, Buffs.bag_section)
	Garage.register_levels()


## The ids for sale of an OWN_GROUPS group (the milestone's coat is a gift, not counted).
static func own_ids(group: String) -> Array[String]:
	return DecorShop.ids() if group == "room" else Outfits.sold(group)


static func count_own(group: String) -> int:
	var n: int = 0
	for id: String in own_ids(group):
		if Progress.has(id):
			n += 1
	return n


## StreetLayer.KEEPOUT_SCRIPTS: [centre, radius] of the ground the three Wave 11 fronts and their customers stand on
## (KEEP: where place_all puts them; tests/test_shops.gd holds the table to it).
static func keepout(_m: MapData) -> Array:
	var out: Array = []
	for id: String in KEEP:
		out.append([KEEP[id], KEEP_R])
	return out


func _setup() -> void:
	register_groups()
	Buffs.ensure_ticker()
	ui_node = ShopUI.new()
	add_child(ui_node)
	var src: Variant = roam.get("blip_sources")
	if src is Array:
		(src as Array).append(self)
	var spots: Dictionary = place_all(roam)
	for p: Dictionary in ShopData.PLACES:
		var id: String = String(p["id"])
		if not spots.has(id):
			continue
		var s: Dictionary = spots[id]
		var n: Node3D = build_front(p, s)
		roam.add_child(n)
		nodes[id] = n
		var front: Vector3 = s["front"]
		var garage: bool = String(p["kind"]) == "garage"
		interact_ids.append(Interact.add(self, func() -> Vector3: return front, USE_M,
			_use_label.bind(p), open_place.bind(id), {"priority": 1, "mounted": garage, "rim": n}))
	bus = BusStops.new()
	add_child(bus)
	bus.setup(roam)
	_build_hud()
	Garage.apply_looks(roam.get("bike") as PlayerBike)
	Outfits.hold_perk()
	var pl: Variant = roam.get("player")
	if pl is Object and is_instance_valid(pl) and (pl as Object).get("model") is Node3D and not Outfits.look(Outfits.current(), Outfits.hat()).is_empty():
		Outfits.apply_player((pl as Object).get("model"), Outfits.current(), Outfits.hat())   # the rider is built dressed


func ui() -> ShopUI:
	return ui_node


func _exit_tree() -> void:
	for id: int in interact_ids:
		Interact.remove(id)
	interact_ids.clear()
	if eating:
		_eat_done()
	var src: Variant = roam.get("blip_sources") if roam != null and is_instance_valid(roam) else null
	if src is Array:
		(src as Array).erase(self)


# ---------------------------------------------------------------------------
# Placement
# ---------------------------------------------------------------------------
## The anchor of a place on the map (y 0).
static func anchor(p: Dictionary, r: Node) -> Vector3:
	var at: Variant = p["at"]
	if at is Vector2:
		return Vector3((at as Vector2).x, 0.0, (at as Vector2).y)
	var s: String = String(at)
	if s.begins_with("be6:"):
		return BE6Site.raw(s.trim_prefix("be6:"))
	if s == "gate":
		var g := Vector2(16.1, 99.5)
		var out: Vector2 = g + g.normalized() * 12.0
		return Vector3(out.x, 0.0, out.y)
	if s == "campus_shop":
		return _campus_xf(r) * Vector3(FPTUCampusBuilder.back_gap_u() - 12.0, 0.0, FPTUCampusBuilder.RING_V1 + 2.6)
	return Vector3.ZERO


static func _campus_xf(r: Node) -> Transform3D:
	var v: Variant = r.get("campus_xf") if r != null else null
	return v if v is Transform3D else FPTUCampusBuilder.real_plot_transform()


## Every place's spot for this roam (cached): {place id -> {"pos", "yaw", "front", "moved"}}.
static func place_all(r: Node) -> Dictionary:
	if r == null or not is_instance_valid(r):
		return {}
	var key: int = r.get_instance_id()
	if _placed.has(key):
		return _placed[key]
	_placed.clear()
	var out: Dictionary = {}
	var taken: Array[Vector3] = []
	var cards: Array[Vector3] = Collectibles.positions(r)
	var md: MapData = r.get("md")
	for p: Dictionary in ShopData.PLACES:
		var a: Vector3 = anchor(p, r)
		var counter: bool = String(p.get("style", "")) == "counter"
		var segs: Array = [] if counter else _segments(md, Vector2(a.x, a.z))
		var face_out: Vector3 = (_campus_xf(r).basis * Vector3(0.0, 0.0, 1.0)).normalized() if counter else Vector3.ZERO
		var s: Dictionary = _search(p, a, r, taken, segs, face_out, cards)
		if s.is_empty():
			push_warning("ShopHost: no spot for %s near %s" % [String(p["id"]), str(a)])
			continue
		s["moved"] = Vector2(a.x, a.z).distance_to(Vector2((s["pos"] as Vector3).x, (s["pos"] as Vector3).z))
		out[String(p["id"])] = s
		taken.append(s["pos"])
	_placed[key] = out
	return out


## Road segments within ROAD_SCAN_M of q: [a: Vector2, b: Vector2, half width].
static func _segments(md: MapData, q: Vector2) -> Array:
	var out: Array = []
	if md == null:
		return out
	for rd: Dictionary in md.roads():
		if int(rd.get("lanes", 2)) <= 0:
			continue
		var pts: PackedVector2Array = MapData.poly(rd.get("points", []))
		var half: float = float(rd.get("width", 6.0)) * 0.5
		for i: int in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			if Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q) <= ROAD_SCAN_M:
				out.append([a, b, half])
	return out


## The road clearance at c: {"ok": off every road and one within ROAD_NEAR_M, "to": the nearest edge point}.
static func _road_check(c: Vector2, segs: Array) -> Dictionary:
	var best: float = INF
	var to := Vector2.ZERO
	for sg: Array in segs:
		var cp: Vector2 = Geometry2D.get_closest_point_to_segment(c, sg[0], sg[1])
		var d: float = cp.distance_to(c)
		if d < float(sg[2]) + ROAD_CLEAR_M:
			return {"ok": false}
		var edge: float = d - float(sg[2])
		if edge < best:
			best = edge
			to = cp
	return {"ok": best <= ROAD_NEAR_M, "to": to}


static func _search(p: Dictionary, a: Vector3, r: Node, taken: Array[Vector3], segs: Array, face_out: Vector3,
		cards: Array[Vector3] = []) -> Dictionary:
	var wide: bool = String(p.get("kind", "")) in ["garage", "clothes"]
	var half_w: float = 2.0 if wide else 1.1
	var depth: float = 1.6 if wide else (0.9 if String(p.get("kind", "")) == "booth" else 0.6)
	for rad: int in range(0, MAX_R + 1, RING_STEP):
		var n: int = 1 if rad == 0 else maxi(12, int(ceil(TAU * float(rad) / 2.5)))
		for k: int in n:
			var ang: float = TAU * float(k) / float(n)
			var c: Vector3 = a + Vector3(cos(ang) * float(rad), 0.0, sin(ang) * float(rad))
			if Collectibles.near_cine(c) or BE6Site.in_keep_clear(c):
				continue
			var close: bool = false
			for t: Vector3 in taken:
				if Vector2(t.x, t.z).distance_squared_to(Vector2(c.x, c.z)) < GAP_M * GAP_M:
					close = true
					break
			for cp: Vector3 in cards:
				if Vector2(cp.x, cp.z).distance_squared_to(Vector2(c.x, c.z)) < CARD_GAP_M * CARD_GAP_M:
					close = true
					break
			if close:
				continue
			var f: Vector3 = face_out
			var road_at := Vector2.INF
			if face_out == Vector3.ZERO:
				var rc: Dictionary = _road_check(Vector2(c.x, c.z), segs)
				if not bool(rc["ok"]):
					continue
				var to: Vector2 = rc["to"]
				road_at = to
				f = Vector3(to.x - c.x, 0.0, to.y - c.z)
				if f.length_squared() < 0.01:
					continue
				f = f.normalized()
			var rt := Vector3(-f.z, 0.0, f.x)
			var ok: bool = true
			var fy: float = 0.0
			for probe: Vector3 in [c, c + f * FRONT_M, c + rt * half_w, c - rt * half_w, c - f * depth]:
				var s: Variant = r.call("free_spot_at", Vector3(probe.x, 0.0, probe.z), 0.0)
				if not (s is Vector3) or absf((s as Vector3).y) > 0.9:
					ok = false
					break
				if probe == c:
					fy = (s as Vector3).y
			if not ok:
				continue
			if road_at != Vector2.INF and not _clear_line(r, c + f * FRONT_M, Vector3(road_at.x, 0.0, road_at.y), fy):
				continue                                 # the road is behind a wall (a shophouse row): no customer comes
			var pos := Vector3(c.x, fy, c.z)
			return {"pos": pos, "yaw": atan2(-f.x, -f.z), "front": pos + f * FRONT_M}
	return {}


## Nothing solid between the customer spot and the road at knee and head height.
static func _clear_line(r: Node, from: Vector3, to: Vector3, fy: float) -> bool:
	var n3: Node3D = r as Node3D
	if n3 == null or not n3.is_inside_tree():
		return true
	var space: PhysicsDirectSpaceState3D = n3.get_world_3d().direct_space_state
	var excl: Array[RID] = []
	for k: String in ["player", "bike"]:
		var o: Variant = r.get(k)
		if o is CollisionObject3D:
			excl.append((o as CollisionObject3D).get_rid())
	for h: float in [0.6, 1.6]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(from.x, fy + h, from.z), Vector3(to.x, fy + h, to.z))
		q.exclude = excl
		q.collide_with_areas = false
		if not space.intersect_ray(q).is_empty():
			return false
	return true


# ---------------------------------------------------------------------------
# The fronts (code-built)
# ---------------------------------------------------------------------------
## The front of a place at its spot: a StaticBody3D "Shop_<id>" (its -Z faces the customer), with its sign.
static func build_front(p: Dictionary, s: Dictionary) -> Node3D:
	var body := StaticBody3D.new()
	body.name = "Shop_" + String(p["id"])
	body.position = s["pos"]
	body.rotation.y = float(s["yaw"])
	var col := Color(String(p.get("color", "#FF4FA3")))
	match String(p.get("style", "cart")):
		"garage":
			_build_garage(body, String(p["name"]), col)
		"counter":
			_build_counter(body, String(p["name"]), col)
		"clothes":
			_build_clothes(body, String(p["name"]), col)
		"booth":
			_build_booth(body, String(p["name"]), col)
		"toys":
			_build_toys(body, String(p["name"]), col)
		_:
			_build_cart(body, String(p["name"]), col)
	if merge_fronts:
		_merge(body)
	return body


## One material per colour and glow, shared by every front (the merge groups surfaces by material). A colour with
## alpha below 1 is the glass: alpha-blended.
static func _mat(col: Color, glow: float = 0.0) -> StandardMaterial3D:
	var key: String = "%s|%.2f" % [col.to_html(true), glow]
	var have: Variant = _mats.get(key)
	if have is StandardMaterial3D:
		return have
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.7
	if col.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
		m.set_meta("vice_done", true)
	_mats[key] = m
	return m


## Merges the MeshInstance3D parts of a front (direct children, not in the tree yet) into "FrontMesh" (casts shadows)
## and "FrontSmall" (no shadow), one surface per material, then gives every mesh and sign the visibility range.
static func _merge(body: Node3D) -> void:
	var groups: Dictionary = {"FrontMesh": {}, "FrontSmall": {}}
	var parts: Array[MeshInstance3D] = []
	for c: Node in body.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			parts.append(c as MeshInstance3D)
	for mi: MeshInstance3D in parts:
		var size: Vector3 = mi.mesh.get_aabb().size * mi.scale.abs()
		var small: bool = maxf(size.x, maxf(size.y, size.z)) < SMALL_MAX_M or minf(size.x, minf(size.y, size.z)) < THIN_M 			or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat: Material = mi.material_override
		var g: Dictionary = groups["FrontSmall" if small else "FrontMesh"]
		if not g.has(mat):
			g[mat] = []
		(g[mat] as Array).append(mi)
	for gname: String in groups:
		var g2: Dictionary = groups[gname]
		if g2.is_empty():
			continue
		var am := ArrayMesh.new()
		for mat2: Variant in g2:
			var st := SurfaceTool.new()
			for mi2: MeshInstance3D in g2[mat2]:
				for si: int in mi2.mesh.get_surface_count():
					st.append_from(mi2.mesh, si, mi2.transform)
			st.commit(am)
			am.surface_set_material(am.get_surface_count() - 1, mat2 as Material)
		var out := MeshInstance3D.new()
		out.name = gname
		out.mesh = am
		out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if gname == "FrontMesh" 			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(out)
	for mi3: MeshInstance3D in parts:
		body.remove_child(mi3)
		mi3.free()
	for c2: Node in body.get_children():
		if c2 is GeometryInstance3D:
			var gi := c2 as GeometryInstance3D
			gi.visibility_range_end = VIS_END_M
			gi.visibility_range_end_margin = VIS_MARGIN_M
			gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			if gi is Label3D:
				gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Draws of a front: {"draws": surfaces + signs, "shadow": surfaces that cast shadows, "nodes": geometry nodes,
## "ranged": geometry nodes with a visibility range}.
static func draw_stats(body: Node) -> Dictionary:
	var out: Dictionary = {"draws": 0, "shadow": 0, "nodes": 0, "ranged": 0}
	for c: Node in body.find_children("*", "GeometryInstance3D", true, false):
		var gi := c as GeometryInstance3D
		var n: int = (gi as MeshInstance3D).mesh.get_surface_count() if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null else 1
		out["draws"] += n
		out["nodes"] += 1
		if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			out["shadow"] += n
		if gi.visibility_range_end > 0.0:
			out["ranged"] += 1
	return out


static func _collide(body: StaticBody3D, pos: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = pos
	body.add_child(cs)


static func _sign(parent: Node3D, pos: Vector3, text: String, size: int, col: Color, w: float) -> Label3D:
	var board: MeshInstance3D = CharacterBuilder._box(parent, pos + Vector3(0.0, 0.0, 0.04), Vector3(w, 0.5, 0.06), _mat(Color("#1B0F33")))
	board.name = "SignBoard"
	var l := Label3D.new()
	l.name = "Sign"
	l.text = text
	l.font_size = size
	l.pixel_size = 0.0042
	l.modulate = col.lightened(0.25)
	l.outline_size = 10
	l.outline_modulate = Color("#1B0F33")
	l.position = pos + Vector3(0.0, 0.0, -0.005)
	l.rotation_degrees.y = 180.0          # readable from the customer's side (-Z)
	l.width = w / l.pixel_size
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


static func _build_cart(body: StaticBody3D, title: String, col: Color) -> void:
	var paint: StandardMaterial3D = _mat(col)
	var white: StandardMaterial3D = _mat(Color("#F4F1FF"))
	var dark: StandardMaterial3D = _mat(Color("#2A2233"))
	var glass: StandardMaterial3D = _mat(Color(0.75, 0.9, 1.0, 0.5))
	CharacterBuilder._box(body, Vector3(0.0, 0.6, 0.0), Vector3(1.9, 0.9, 0.9), paint).name = "Cart"
	CharacterBuilder._box(body, Vector3(0.0, 1.07, 0.0), Vector3(2.0, 0.05, 1.0), white)
	CharacterBuilder._box(body, Vector3(0.0, 1.33, 0.1), Vector3(1.6, 0.45, 0.55), glass).name = "Glass"
	for sx: float in [-0.75, 0.75]:
		var w: MeshInstance3D = CharacterBuilder._cyl(body, Vector3(sx, 0.26, 0.48), 0.26, 0.26, 0.08, dark)
		w.rotation_degrees.x = 90.0
	for corner: Vector2 in [Vector2(-1.05, -0.6), Vector2(1.05, -0.6), Vector2(-1.05, 0.55), Vector2(1.05, 0.55)]:
		CharacterBuilder._box(body, Vector3(corner.x, 1.7, corner.y), Vector3(0.05, 2.2, 0.05), dark)
	for k: int in 6:
		var x: float = -1.0 + 0.4 * float(k) + 0.2
		CharacterBuilder._box(body, Vector3(x, 2.82, -0.02), Vector3(0.4, 0.05, 1.45), paint if k % 2 == 0 else white).rotation_degrees.x = -6.0
	for k3: int in 6:                          # the striped valance along the customer side
		var vx: float = -1.0 + 0.4 * float(k3) + 0.2
		CharacterBuilder._box(body, Vector3(vx, 2.66, -0.74), Vector3(0.4, 0.26, 0.03), paint if k3 % 2 == 0 else white).name = "Valance%d" % k3
	var bulb: StandardMaterial3D = _mat(Color("#FFE9A8"), 2.2)
	_lamp(body, Vector3(0.0, 2.45, -0.5), Color("#FFD9A0"))
	for k2: int in 7:
		var bl: MeshInstance3D = CharacterBuilder._box(body, Vector3(-1.05 + 0.35 * float(k2), 2.7, -0.72), Vector3(0.07, 0.07, 0.07), bulb)
		bl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sign(body, Vector3(0.0, 3.2, -0.6), title, 56, col, 2.4)
	for sx2: float in [-1.0, 1.0]:
		CharacterBuilder._cyl(body, Vector3(sx2, 0.22, -1.35), 0.17, 0.17, 0.44, _mat(Color("#E04F5F"))).name = "Stool"
	_collide(body, Vector3(0.0, 0.7, 0.0), Vector3(1.9, 1.4, 0.95))


## One small warm light per front (no shadow, faded out with distance, so far shops cost nothing).
static func _lamp(body: Node3D, pos: Vector3, col: Color) -> void:
	var l := OmniLight3D.new()
	l.name = "ShopLamp"
	l.light_color = col
	l.omni_range = 5.5
	l.light_energy = 0.9
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	l.distance_fade_length = 15.0
	l.position = pos
	body.add_child(l)


static func _build_counter(body: StaticBody3D, title: String, col: Color) -> void:
	var paint: StandardMaterial3D = _mat(col)
	var teal: StandardMaterial3D = _mat(Color("#2EC4B6"))
	CharacterBuilder._box(body, Vector3(0.0, 0.55, 0.0), Vector3(2.4, 1.1, 0.7), paint).name = "Counter"
	CharacterBuilder._box(body, Vector3(0.0, 1.13, 0.0), Vector3(2.5, 0.06, 0.8), teal)
	CharacterBuilder._box(body, Vector3(-0.6, 1.35, 0.1), Vector3(0.5, 0.38, 0.4), _mat(Color("#3FF2FF"), 0.6)).name = "Fridge"
	_sign(body, Vector3(0.0, 2.2, -0.3), title, 60, col, 2.4)
	for sx: float in [-1.15, 1.15]:
		CharacterBuilder._box(body, Vector3(sx, 1.6, -0.3), Vector3(0.05, 1.3, 0.05), _mat(Color("#2A2233")))
	_collide(body, Vector3(0.0, 0.6, 0.0), Vector3(2.4, 1.2, 0.75))


static func _build_garage(body: StaticBody3D, title: String, col: Color) -> void:
	var wall: StandardMaterial3D = _mat(Color("#D9D2C3"))
	var dark: StandardMaterial3D = _mat(Color("#2A2233"))
	var tyre: StandardMaterial3D = _mat(Color("#151515"))
	CharacterBuilder._box(body, Vector3(0.0, 1.5, 1.6), Vector3(4.0, 3.0, 0.15), wall).name = "BackWall"
	for sx: float in [-2.0, 2.0]:
		CharacterBuilder._box(body, Vector3(sx, 1.5, 0.75), Vector3(0.15, 3.0, 1.7), wall)
		_collide(body, Vector3(sx, 1.5, 0.75), Vector3(0.15, 3.0, 1.7))
	_collide(body, Vector3(0.0, 1.5, 1.6), Vector3(4.0, 3.0, 0.15))
	var roof: MeshInstance3D = CharacterBuilder._box(body, Vector3(0.0, 3.1, 0.6), Vector3(4.6, 0.1, 2.6), _mat(col.darkened(0.2)))
	roof.rotation_degrees.x = 5.0
	for k: int in 3:
		var t: MeshInstance3D = CharacterBuilder._torus(body, Vector3(1.4, 0.12 + 0.2 * float(k), 1.0), 0.18, 0.36, tyre)
		t.name = "Tyre%d" % k
	CharacterBuilder._box(body, Vector3(-1.3, 0.6, 1.2), Vector3(0.9, 1.2, 0.5), _mat(Color("#C0392B"))).name = "Toolbox"
	CharacterBuilder._box(body, Vector3(0.0, 0.05, 0.6), Vector3(3.8, 0.04, 1.8), dark)
	_sign(body, Vector3(0.0, 3.55, -0.65), title, 60, col, 3.6)
	_slogan(body, Vector3(0.0, 2.75, -0.7), ShopData.GARAGE_SLOGAN)
	var bulb: StandardMaterial3D = _mat(Color("#BFF6FF"), 2.0)
	CharacterBuilder._box(body, Vector3(0.0, 2.92, 1.0), Vector3(2.4, 0.05, 0.08), bulb).name = "Tube"
	_lamp(body, Vector3(0.0, 2.7, 0.2), Color("#DDF6FF"))


static func _slogan(body: Node3D, pos: Vector3, text: String) -> void:
	var slogan := Label3D.new()
	slogan.name = "Slogan"
	slogan.text = text
	slogan.font_size = 36
	slogan.pixel_size = 0.004
	slogan.modulate = Color("#FFE14D")
	slogan.outline_size = 8
	slogan.outline_modulate = Color("#1B0F33")
	slogan.position = pos
	slogan.rotation_degrees.y = 180.0
	body.add_child(slogan)


## The clothes shop (spec 12.4): an open stall under a striped awning, two rails of second-hand shirts, a table with a
## pile, a dummy in a floral shirt.
static func _build_clothes(body: StaticBody3D, title: String, col: Color) -> void:
	var wall: StandardMaterial3D = _mat(Color("#F3E3EE"))
	var dark: StandardMaterial3D = _mat(Color("#2A2233"))
	var metal: StandardMaterial3D = _mat(Color("#B9BCC6"))
	var cloths: Array[Color] = [Color("#E4572E"), Color("#3FB8AF"), Color("#F2C14E"), Color("#5B8DEF"), Color("#F4F1FF"), Color("#7BC950"), Color("#C77DFF")]
	CharacterBuilder._box(body, Vector3(0.0, 1.4, 1.55), Vector3(4.0, 2.8, 0.1), wall).name = "BackWall"
	_collide(body, Vector3(0.0, 1.4, 1.55), Vector3(4.0, 2.8, 0.12))
	CharacterBuilder._box(body, Vector3(0.0, 0.03, 0.6), Vector3(4.0, 0.05, 2.0), _mat(Color("#8C6E8F")))
	for sx: float in [-1.95, 1.95]:
		CharacterBuilder._box(body, Vector3(sx, 1.4, -0.35), Vector3(0.07, 2.8, 0.07), dark)
	for k: int in 8:                              # the striped awning
		CharacterBuilder._box(body, Vector3(-1.75 + 0.5 * float(k), 2.85, 0.45), Vector3(0.5, 0.05, 2.3), _mat(col) if k % 2 == 0 else wall).rotation_degrees.x = -6.0
	for rail: Array in [[Vector3(-1.0, 1.65, 1.15), 1.6, 0], [Vector3(1.05, 1.65, 1.15), 1.5, 3]]:
		var c: Vector3 = rail[0]
		var w: float = rail[1]
		CharacterBuilder._box(body, c, Vector3(w, 0.035, 0.035), metal)
		for sx2: float in [-0.5, 0.5]:
			CharacterBuilder._box(body, Vector3(c.x + sx2 * w, 0.83, c.z), Vector3(0.035, 1.66, 0.035), metal)
		for i: int in 9:                           # shirts on hangers, side on
			var cm: StandardMaterial3D = _mat(cloths[(i * 2 + int(rail[2])) % cloths.size()])
			var x: float = c.x - w * 0.42 + w * 0.105 * float(i)
			CharacterBuilder._box(body, Vector3(x, c.y - 0.38, c.z), Vector3(0.06, 0.62, 0.4), cm)
			CharacterBuilder._box(body, Vector3(x, c.y - 0.16, c.z), Vector3(0.05, 0.2, 0.62), cm)
	CharacterBuilder._box(body, Vector3(0.0, 0.42, 0.05), Vector3(1.5, 0.06, 0.6), _mat(Color("#A9743F"))).name = "Table"
	for sx3: float in [-0.65, 0.65]:
		CharacterBuilder._box(body, Vector3(sx3, 0.21, 0.05), Vector3(0.06, 0.42, 0.5), dark)
	for i2: int in 7:                             # the pile on the table
		CharacterBuilder._box(body, Vector3(-0.5 + 0.17 * float(i2), 0.5 + 0.05 * float(i2 % 3), 0.05 + 0.08 * float(i2 % 2)), Vector3(0.34, 0.1, 0.3),
			_mat(cloths[i2 % cloths.size()]), Vector3(0.0, 0.5 * float(i2), 0.0))
	_collide(body, Vector3(0.0, 0.35, 0.05), Vector3(1.5, 0.7, 0.6))
	# the dummy
	var skin: StandardMaterial3D = _mat(Color("#EBD8C3"))
	CharacterBuilder._cyl(body, Vector3(1.6, 0.35, 0.0), 0.03, 0.16, 0.7, dark)
	CharacterBuilder._cyl(body, Vector3(1.6, 1.0, 0.0), 0.2, 0.15, 0.62, _mat(Color("#FF8A5B"))).name = "Dummy"
	CharacterBuilder._cyl(body, Vector3(1.6, 1.37, 0.0), 0.05, 0.05, 0.12, skin)
	CharacterBuilder._sphere(body, Vector3(1.6, 1.5, 0.0), 0.11, skin)
	_sign(body, Vector3(0.0, 3.6, -0.6), title, 60, col, 3.4)
	_slogan(body, Vector3(0.0, 3.14, -0.68), ShopData.CLOTHES_SLOGAN)
	var bulb: StandardMaterial3D = _mat(Color("#FFE9A8"), 2.2)
	for k2: int in 7:
		CharacterBuilder._box(body, Vector3(-1.8 + 0.6 * float(k2), 2.72, -0.66), Vector3(0.07, 0.07, 0.07), bulb)
	_lamp(body, Vector3(0.0, 2.4, 0.2), Color("#FFE3C4"))


## The fitting booth (spec 12.4): a curtained cabin with a mirror and a small rail.
static func _build_booth(body: StaticBody3D, title: String, col: Color) -> void:
	var frame: StandardMaterial3D = _mat(Color("#2A2233"))
	var cloth: StandardMaterial3D = _mat(col)
	var fold: StandardMaterial3D = _mat(col.darkened(0.22))
	CharacterBuilder._box(body, Vector3(0.0, 1.1, 0.85), Vector3(1.6, 2.2, 0.06), cloth).name = "Back"
	for sx: float in [-0.8, 0.8]:
		CharacterBuilder._box(body, Vector3(sx, 1.1, 0.2), Vector3(0.05, 2.2, 1.3), cloth)
		CharacterBuilder._box(body, Vector3(sx, 1.12, -0.45), Vector3(0.07, 2.24, 0.07), frame)
	CharacterBuilder._box(body, Vector3(0.0, 2.24, 0.2), Vector3(1.7, 0.06, 1.42), frame)
	for k: int in 7:                              # the curtain, drawn two thirds
		CharacterBuilder._box(body, Vector3(-0.72 + 0.15 * float(k), 1.13, -0.43 + (0.03 if k % 2 == 0 else -0.02)), Vector3(0.15, 2.0, 0.04), cloth if k % 2 == 0 else fold)
	CharacterBuilder._box(body, Vector3(0.45, 1.2, 0.8), Vector3(0.5, 1.5, 0.03), _mat(Color("#CFE9F5"), 0.15)).name = "Mirror"
	CharacterBuilder._box(body, Vector3(1.15, 0.8, -0.1), Vector3(0.04, 1.6, 0.04), frame)
	CharacterBuilder._box(body, Vector3(1.15, 1.6, 0.1), Vector3(0.04, 0.04, 0.7), frame)
	for i: int in 4:
		CharacterBuilder._box(body, Vector3(1.15, 1.25, -0.15 + 0.17 * float(i)), Vector3(0.42, 0.6, 0.05), _mat([Color("#3FB8AF"), Color("#F2C14E"), Color("#F4F1FF"), Color("#E4572E")][i]))
	_collide(body, Vector3(0.0, 1.1, 0.2), Vector3(1.65, 2.2, 1.35))
	_sign(body, Vector3(0.0, 2.65, -0.48), title, 48, col, 2.3)
	_slogan(body, Vector3(0.0, 2.33, -0.52), ShopData.BOOTH_SLOGAN)
	_lamp(body, Vector3(0.0, 2.1, -0.9), Color("#FFD9E8"))


## The toy stall (spec 12.5): the cart's canopy over a stepped shelf of toys, balloons on a post, the leaf blower and the
## feather dusters hung at the side.
static func _build_toys(body: StaticBody3D, title: String, col: Color) -> void:
	var paint: StandardMaterial3D = _mat(col)
	var white: StandardMaterial3D = _mat(Color("#F4F1FF"))
	var dark: StandardMaterial3D = _mat(Color("#2A2233"))
	var hues: Array[Color] = [Color("#E4572E"), Color("#5B8DEF"), Color("#F2C14E"), Color("#C77DFF"), Color("#3FB8AF"), Color("#FF6FB5")]
	for step: int in 3:
		CharacterBuilder._box(body, Vector3(0.0, 0.35 + 0.28 * float(step), -0.25 + 0.3 * float(step)), Vector3(2.0, 0.06, 0.32), white)
		CharacterBuilder._box(body, Vector3(0.0, 0.17 + 0.14 * float(step), -0.1 + 0.3 * float(step)), Vector3(1.96, 0.34 + 0.28 * float(step), 0.05), paint)
		for i: int in 7:
			var at := Vector3(-0.84 + 0.28 * float(i), 0.45 + 0.28 * float(step), -0.25 + 0.3 * float(step))
			var m: StandardMaterial3D = _mat(hues[(i + step * 2) % hues.size()])
			match (i + step) % 3:
				0:
					CharacterBuilder._sphere(body, at, 0.085, m)          # balls
				1:                                                     # water guns
					CharacterBuilder._box(body, at + Vector3(0.0, 0.02, 0.0), Vector3(0.2, 0.07, 0.05), m)
					CharacterBuilder._box(body, at + Vector3(0.05, -0.05, 0.0), Vector3(0.05, 0.1, 0.045), dark)
				_:
					CharacterBuilder._cyl(body, at, 0.05, 0.07, 0.15, m)  # powder tins
	for corner: Vector2 in [Vector2(-1.08, -0.6), Vector2(1.08, -0.6), Vector2(-1.08, 0.6), Vector2(1.08, 0.6)]:
		CharacterBuilder._box(body, Vector3(corner.x, 1.4, corner.y), Vector3(0.05, 2.8, 0.05), dark)
	for k: int in 6:
		CharacterBuilder._box(body, Vector3(-0.95 + 0.38 * float(k), 2.82, 0.0), Vector3(0.38, 0.05, 1.45), paint if k % 2 == 0 else white).rotation_degrees.x = -6.0
	for d: int in 3:                              # feather dusters on the left post
		CharacterBuilder._cyl(body, Vector3(-1.2, 1.5, -0.45 + 0.24 * float(d)), 0.012, 0.012, 0.5, _mat(Color("#8A5A32")))
		CharacterBuilder._sphere(body, Vector3(-1.2, 1.15, -0.45 + 0.24 * float(d)), 0.09, _mat(hues[(d * 2) % hues.size()]), Vector3(1.0, 2.0, 1.0))
	CharacterBuilder._cyl(body, Vector3(1.22, 1.35, -0.3), 0.06, 0.09, 0.6, _mat(Color("#F28C28")), Vector3(1.1, 0.0, 0.0))   # the blower
	CharacterBuilder._box(body, Vector3(1.22, 1.5, 0.0), Vector3(0.2, 0.24, 0.26), _mat(Color("#F28C28")))
	for b: int in 5:                              # balloons
		var bp := Vector3(1.05 + 0.16 * float(b % 2), 2.25 + 0.2 * float(b), 0.75 + 0.14 * float((b * 2) % 3))
		CharacterBuilder._sphere(body, bp, 0.15, _mat(hues[b % hues.size()]), Vector3(1.0, 1.2, 1.0))
	CharacterBuilder._cyl(body, Vector3(1.1, 1.5, 0.8), 0.008, 0.008, 1.9, white)
	var bulb: StandardMaterial3D = _mat(Color("#FFE9A8"), 2.2)
	for k2: int in 7:
		CharacterBuilder._box(body, Vector3(-1.05 + 0.35 * float(k2), 2.7, -0.7), Vector3(0.07, 0.07, 0.07), bulb).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sign(body, Vector3(0.0, 3.25, -0.6), title, 50, col, 2.7)
	_lamp(body, Vector3(0.0, 2.45, -0.5), Color("#FFE3A0"))
	_collide(body, Vector3(0.0, 0.7, 0.05), Vector3(2.1, 1.4, 1.0))


# ---------------------------------------------------------------------------
# The panel
# ---------------------------------------------------------------------------
func _use_label(p: Dictionary) -> String:
	if ui_node.is_open() or eating or bus.riding:
		return ""
	match String(p["kind"]):
		"garage":
			return T_GARAGE_USE % String(p["name"])
		"booth":
			return T_BOOTH_USE
	return T_FOOD_USE % String(p["name"])


## Why a place's panel closes (or does not open): wanted, a mission, a cinematic, walked away. The booth serves a chased
## player too ("Thay đồ cắt đuôi"), but nobody once he is caught (review S3: the stamp, the cutscene, the punishment).
func _closes(place_id: String) -> String:
	var w: String = ShopUI.wanted_refusal(roam)
	if w != "" and (String(ShopData.place(place_id).get("kind", "")) != "booth" or String((roam.get("wanted") as Object).get("state")) != "free"):
		return w
	if HudSlots.quiet() or roam.get("cine_player") != null:
		return T_MISSION
	if roam.has_method("story_mission_active") and bool(roam.call("story_mission_active")):
		return T_MISSION
	var s: Dictionary = place_all(roam).get(place_id, {})
	if not s.is_empty() and roam.has_method("roam_position"):
		var q: Vector3 = roam.call("roam_position")
		if q.distance_to(s["front"]) > AWAY_M:
			return T_AWAY
	return ""


## [E] at a place: the panel (food or garage). true = the key was used.
func open_place(place_id: String) -> bool:
	if ui_node.is_open() or eating:
		return false
	var p: Dictionary = ShopData.place(place_id)
	if p.is_empty():
		return false
	match String(p["kind"]):
		"garage":
			return ui_node.open(roam, String(p["name"]), ShopData.GARAGE_SLOGAN, Garage.rows.bind(_bike_fn), _closes.bind(place_id))
		"clothes":
			return ui_node.open(roam, String(p["name"]), Outfits.T_SUB, Outfits.rows.bind(_roam_fn), _closes.bind(place_id))
		"toys":
			return ui_node.open(roam, String(p["name"]), PrankTools.T_SHOP_SUB, PrankTools.shop_rows, _closes.bind(place_id))
		"booth":
			return ui_node.open(roam, String(p["name"]), Outfits.T_BOOTH_SUB, Outfits.booth_rows.bind(_roam_fn), _closes.bind(place_id))
	return ui_node.open(roam, String(p["name"]), T_FOOD_SUB, food_rows.bind(place_id), _closes.bind(place_id))


func _bike() -> PlayerBike:
	var b: Variant = roam.get("bike")
	return b as PlayerBike if b is PlayerBike and is_instance_valid(b) else null


func _bike_fn() -> PlayerBike:
	return _bike()


func _roam_fn() -> Node:
	return roam


## The screenshot tool (tools/shots): puts the player at a place's counter, facing it.
func shot_stand(place_id: String) -> void:
	var s: Dictionary = place_all(roam).get(place_id, {})
	var pl: Variant = roam.get("player")
	if s.is_empty() or not (pl is Node3D):
		return
	var d: Vector3 = (s["pos"] as Vector3) - (s["front"] as Vector3)
	(pl as Node3D).call("teleport", (s["front"] as Vector3) + Vector3(0.0, 0.1, 0.0), atan2(-d.x, -d.z))


## Shots: dresses the hero (the shot tool's throwaway profile). "" = his own.
func shot_wear(outfit: String, hat: String) -> void:
	for id: String in [outfit, hat]:
		if id != "":
			Progress.unlock(id, true)
	Outfits.wear(Outfits.SLOT, outfit, roam)
	Outfits.wear(Outfits.HAT_SLOT, hat, roam)


## The rows of a food place.
func food_rows(place_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var p: Dictionary = ShopData.place(place_id)
	for did: Variant in p.get("sells", []):
		var d: Dictionary = ShopData.dish(String(did))
		var price: int = ShopUI.price(int(d["price"]), "stall")
		var acts: Array = [{"key": "enter", "label": T_EAT, "done": T_EATEN, "fn": buy_dish.bind(String(did), false, place_id)}]
		if bool(d["carry"]):
			acts.append({"key": "tab", "label": T_CARRY, "done": T_BAGGED, "fn": buy_dish.bind(String(did), true, place_id)})
		out.append({"title": String(d["name"]), "right": ShopData.money(price), "desc": dish_text(String(did)),
			"price": ShopUI.T_PRICE % ShopData.money(price), "actions": acts, "id": String(did)})
	return out


## The description of a dish with what it does.
static func dish_text(did: String) -> String:
	var d: Dictionary = ShopData.dish(did)
	var t: String = String(d["desc"])
	var heal: int = int(d["heal"])
	if heal < 0:
		t += " " + T_HEAL_FULL
	elif heal > 0:
		t += " " + T_HEAL % heal
	var bid: String = String(d["buff"])
	if bid != "":
		var b: Dictionary = ShopData.buff(bid)
		t += T_BUFF % [String(b["name"]), String(b["desc"]), int(float(b["secs"]) / 60.0)]
	return t


## Buys a dish: eaten now (heal, buff, the eat clip, the panel closes) or carried (the bag). "" = done, else why not.
func buy_dish(did: String, carry: bool, place_id: String = "") -> String:
	var res: String = ShopHost.purchase_dish(did, carry, roam)
	if res != "" or carry:
		return res
	if did == "tra_da":
		hong_chuyen()
	_eat_show(place_id)
	return res


## The purchase rule of a dish (tests drive it without a world): the wallet first; a carried dish also needs a profile
## that can be saved and a free bag slot, and is put in the bag (read back from disk) before the money moves.
static func purchase_dish(did: String, carry: bool, r: Node) -> String:
	var d: Dictionary = ShopData.dish(did)
	if d.is_empty():
		return ShopUI.T_EMPTY
	var w: String = ShopUI.wanted_refusal(r)
	if w != "":
		return w
	var price: int = ShopUI.price(int(d["price"]), "stall")
	if Progress.wallet() < price:
		return ShopUI.T_SHORT
	if carry:
		if not bool(d["carry"]):
			return ShopUI.T_EMPTY
		if Buffs.bag_free() <= 0:
			return Buffs.T_BAG_FULL
		if not ShopUI.writable():
			return ShopUI.T_NOSAVE
		var before: int = Buffs.bag_free()
		var slots0: PackedStringArray = Buffs.bag()
		if not Buffs.bag_add(did) or not _bag_kept(did, before):
			Buffs.bag_undo(slots0)                  # the dish leaves the bag in memory too: nothing carried for free
			return ShopUI.T_NOSAVE
		Progress.spend(price, String(d["name"]))
		return ""
	if not Progress.spend(price, String(d["name"])):
		return ShopUI.T_SHORT
	Buffs.eat(did, r)
	return ""


## The bag on disk holds one more `did` than before (the equip write went through).
static func _bag_kept(did: String, free_before: int) -> bool:
	var rd: Dictionary = SaveFile.read(Progress.path, Progress.judge)
	var cfg: Variant = rd.get("cfg")
	if not (cfg is ConfigFile):
		return false
	var n: int = 0
	for i: int in Buffs.BAG_SLOTS:
		if String((cfg as ConfigFile).get_value("equip", Buffs.bag_slot(i), "")) != "":
			n += 1
	return Buffs.BAG_SLOTS - n == free_before - 1


func _eat_show(place_id: String) -> void:
	if ui_node.is_open():
		ui_node.close()
	var pl: Node3D = roam.get("player")
	if pl == null or bool(roam.get("mounted")):
		return
	eating = true
	_eat_t = EAT_S
	_eat_controls = bool(pl.get("controls_enabled"))
	pl.set("controls_enabled", false)
	var s: Dictionary = place_all(roam).get(place_id, {})
	var model: Variant = pl.get("model")
	if model is Node3D:
		if not s.is_empty():
			var d: Vector3 = (s["pos"] as Vector3) - pl.global_position
			if Vector2(d.x, d.z).length_squared() > 0.01:
				(model as Node3D).rotation.y = atan2(-d.x, -d.z) - pl.rotation.y
		CharacterBuilder.play(model as Node3D, "eat", EAT_S)
	ShopSfx.play_ui(self, "eat", -6.0)


func _eat_done() -> void:
	eating = false
	var pl: Object = roam.get("player") if roam != null and is_instance_valid(roam) else null
	if pl != null and is_instance_valid(pl):
		pl.set("controls_enabled", not bool(roam.get("mounted")))
		var model: Variant = pl.get("model")
		if model is Node3D:
			CharacterBuilder.stop_clip(model as Node3D)


## true when the [M] map's list holds a pin at p after FreeRoam's own sync (no redraw when unchanged): only then does a
## text say "bản đồ".
func pin_on_map(p: Vector2) -> bool:
	if roam == null or not is_instance_valid(roam) or not roam.has_method("_sync_map_hotspots"):
		return false
	var mo: Variant = roam.get("map_overlay")
	if not (mo is Object) or not is_instance_valid(mo):
		return false
	roam.call("_sync_map_hotspots")
	for h: Variant in (mo as Object).get("hotspot_pts"):
		if h is Array and not (h as Array).is_empty() and (h as Array)[0] is Vector2 and ((h as Array)[0] as Vector2).distance_to(p) < 0.01:
			return true
	return false


## "Hóng chuyện" (Trà đá): the nearest lost card not found yet is pinned (radar, and the map once it is hooked); with
## every card found, a prank tip.
func hong_chuyen() -> String:
	var q: Vector3 = roam.call("roam_position")
	var best: int = -1
	var bd: float = INF
	var pos: Array[Vector3] = Collectibles.positions(roam)
	for i: int in pos.size():
		if Collectibles.found(i):
			continue
		var d: float = Vector2(pos[i].x, pos[i].z).distance_squared_to(Vector2(q.x, q.z))
		if d < bd:
			bd = d
			best = i
	var line: String = T_HONG_NONE
	if best >= 0:
		hong_card = best
		hong_pin = Vector2(pos[best].x, pos[best].z)
		line = T_HONG_CARD_MAP if pin_on_map(hong_pin) else T_HONG_CARD
	else:
		for pr: Dictionary in MischiefBook.PRANKS:
			if not Progress.done("prank", String(pr["id"])):
				var pl_line: String = String(pr["line"])
				line = T_HONG_PRANK % (pl_line.left(1).to_lower() + pl_line.substr(1))   # names keep their capitals
				break
	if roam.has_method("flash_hint"):
		roam.call("flash_hint", line)
	return line


# ---------------------------------------------------------------------------
# 4 Hz: blips, chips, the start line, the eat clip's end
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	if eating:
		_eat_t -= delta
		if _eat_t <= 0.0:
			_eat_done()
	_tick_t -= delta
	if _tick_t > 0.0:
		return
	_tick_t = TICK_S
	if roam == null or not is_instance_valid(roam):
		return
	_tick_blips()
	_tick_hud()
	if hong_card >= 0 and Collectibles.found(hong_card):
		hong_card = -1
		hong_pin = null


func _tick_blips() -> void:
	blip_cache.clear()
	if roam.get("cine_player") != null:
		return
	var p: Vector3 = roam.call("roam_position")
	var q := Vector2(p.x, p.z)
	var spots: Dictionary = place_all(roam)
	for pl: Dictionary in ShopData.PLACES:
		var s: Variant = spots.get(String(pl["id"]))
		if s == null:
			continue
		var at := Vector2((s["pos"] as Vector3).x, (s["pos"] as Vector3).z)
		if at.distance_squared_to(q) <= BLIP_M * BLIP_M:
			var garage: bool = String(pl["kind"]) == "garage"
			blip_cache.append({"pos": at, "color": GARAGE_COLOR if garage else Color(String(pl["color"])),
				"shape": "square" if garage else "circle"})
	if bus != null:
		bus.blips_near(q, STOP_BLIP_M, blip_cache)
	if hong_pin is Vector2:
		blip_cache.append({"pos": hong_pin, "color": HONG_COLOR, "shape": "diamond"})


## FreeRoam.blip_sources.
func blips() -> Array[Dictionary]:
	return blip_cache


func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "ShopHUD"
	hud_layer.layer = 4
	add_child(hud_layer)
	chip_holder = Control.new()
	chip_holder.name = "ChipHolder"
	chip_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	chip_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip_holder.visible = false
	hud_layer.add_child(chip_holder)
	chip_label = Buffs.label("", 14, Buffs.GOLD)
	chip_label.name = "BuffChips"
	chip_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	chip_holder.add_child(chip_label)
	HudSlots.claim(chip_label, HudSlots.TOP_LEFT, 3, {"roam": true, "fit": true})
	line_label = Buffs.label("", 15, Buffs.GOLD)
	line_label.name = "BuffStartLine"
	line_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	line_label.visible = false
	hud_layer.add_child(line_label)
	HudSlots.claim(line_label, HudSlots.TOP_LEFT, 3, {"fit": true})


func _tick_hud() -> void:
	var quiet: bool = HudSlots.quiet()
	var covered: bool = roam.get("cine_player") != null or (roam.has_method("phone_open") and bool(roam.call("phone_open")))
	var mo: Variant = roam.get("map_overlay")
	if mo is Control and (mo as Control).visible:
		covered = true
	chip_holder.visible = not Buffs.active.is_empty() and not covered
	if chip_holder.visible and Buffs.revision != _chip_rev:
		_chip_rev = Buffs.revision
		chip_label.text = "   ".join(Buffs.chip_texts())
	if quiet and not _quiet_was and not Buffs.active.is_empty():
		line_label.text = Buffs.start_line()
		line_label.visible = true
		_line_t = Buffs.LINE_S
	_quiet_was = quiet
	if _line_t > 0.0:
		_line_t -= TICK_S
		if _line_t <= 0.0 or covered:
			line_label.visible = false
			_line_t = 0.0


## The shops' map pins: [pos, colour, name, "square", false] per place, the found stops, the Trà đá pin. Built on each
## call (the places are cached by place_all): FreeRoam._sync_map_hotspots appends them, and the map redraws its static
## layer only when the list changes.
func map_pins() -> Array:
	var out: Array = []
	var spots: Dictionary = place_all(roam)
	for pl: Dictionary in ShopData.PLACES:
		var s: Variant = spots.get(String(pl["id"]))
		if s == null:
			continue
		var garage: bool = String(pl["kind"]) == "garage"
		out.append([Vector2((s["pos"] as Vector3).x, (s["pos"] as Vector3).z), GARAGE_COLOR if garage else Color(String(pl["color"])),
			String(pl["name"]), "square", false])
	if bus != null:
		out.append_array(bus.map_pins())
	if hong_pin is Vector2:
		out.append([hong_pin, HONG_COLOR, T_HONG_PIN, "square", false])
	return out


# ---------------------------------------------------------------------------
# The completion lists (ProfilePage details)
# ---------------------------------------------------------------------------
static func dish_list(list: VBoxContainer, _phone: StoryPhone) -> void:
	for did: String in ShopData.DISH_ORDER:
		var on: bool = Progress.done("dish", did)
		list.add_child(Buffs.label(T_DISH_ROW % String(ShopData.dish(did)["name"]) if on else T_DISH_NOT, 13,
			Buffs.TEXT if on else Buffs.MUTED))


static func garage_list(list: VBoxContainer, _phone: StoryPhone) -> void:
	for line: String in ShopData.LINES.keys():
		list.add_child(Buffs.label("  %s: cấp %d/3" % [String(ShopData.LINES[line][1]), Garage.tier_of(line)], 13, Buffs.TEXT))
