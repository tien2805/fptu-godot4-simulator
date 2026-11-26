# File: res://tests/test_mapdata_real.gd
# The real-streets data of the wave "phố thật" (brief docs/superpowers/plans/2026-11-19-real-streets-brief.md step 0,
# plan docs/superpowers/plans/2026-11-19-rs-data.md): the road table (widths, lanes, aprons, verges, medians, the Ring
# Road 3 deck) with the SV13 route corrections, the two guards (every widened carriageway plus kerb stays 0.5 m clear of
# the OSM footprints; no widened road within 45 m of a baked cinematic stage), the median gaps of the opened one-way
# pairs, every landmark key present and inside the map (the route ones near the route), the 15 light-park beds (3 at
# 17 m, 6 at 13 m, 6 at 9 m), the display names (Lumière, Masteri, VinMall, "Hồ Đại Bàng"), and the two helpers:
# PodiumPlan (shares within 3 points over 2000 bays, cells in range, deterministic) and CityProps (palm mesh, multimesh).
# Towers, skins and storeys are in tests/test_mapdata.gd.
# Every check goes through _check() (a failed assert inside _initialize hangs a --script run).
# Run:  bash tools/gdtest.sh tests/test_mapdata_real.gd
extends SceneTree

const KERB_W: float = 0.3
const BUILDING_CLEAR: float = 0.5
const CINE_CLEAR: float = 45.0
const MEDIAN_W: Dictionary = {"planted": 1.5, "barrier": 0.4}
const TAPER_M: float = 15.0
const JUNCTION_M: float = 0.5
## Road vertices OSM itself draws 0.05-1.5 m off a carriageway (not junctions the generator moved): Đường D9's last
## vertex 0.21 m off D2A 1223367840, and the service way 1503296516 running 0.92 m beside D2A 1229275092.
const LOOSE_IN_OSM: Array[int] = [853094913, 1503296516]
const WALK_KINDS: Array[String] = ["tiles", "tiles2", "forecourt", "brick"]
const VERGES: Array[String] = ["palm", "broadleaf", "shade", "none"]
const MEDIANS: Array[String] = ["planted", "barrier", "wide"]
## name -> [width (0 = OSM width kept), lanes (0 = any), walk, walk_kind, verge ("" = absent), verge_gap (0 = absent)]
const TABLE: Dictionary = {
	"Đường N2": [14.0, 4, 4.0, "tiles", "broadleaf", 0.0],                 # SV13.2, SV13.11
	"Đường Anh Đào 5": [8.5, 2, 3.5, "brick", "broadleaf", 8.0],          # SV13.3
	"Đường Hải Đăng": [9.5, 2, 4.0, "tiles", "broadleaf", 0.0],           # SV1, SV13.1
	"Đường Cầu Vồng 2": [8.5, 2, 3.0, "tiles", "broadleaf", 0.0],
	"Đường Cầu Vồng 3": [8.5, 2, 3.0, "tiles", "broadleaf", 0.0],
	"Đại lộ mua sắm Rodeo": [11.0, 2, 5.0, "tiles2", "palm", 8.0],        # SV3.1
	"Đường Anh Đào 2": [10.0, 2, 4.0, "tiles", "broadleaf", 0.0],
	"Masteri Centre Point": [10.0, 2, 4.0, "tiles2", "palm", 0.0],
	"Đường Hoa Giấy": [10.0, 2, 4.0, "tiles", "broadleaf", 0.0],
	"Đường V3": [10.0, 2, 4.0, "tiles", "broadleaf", 0.0],
	"Đường M1": [10.0, 2, 4.0, "tiles", "broadleaf", 0.0],
	"Đường D9": [10.0, 2, 4.0, "tiles", "broadleaf", 0.0],
	"Nguyễn Văn Tăng": [0.0, 0, 3.0, "brick", "", 0.0],                   # SV13.6
	"Đường D2B": [0.0, 0, 3.5, "brick", "", 0.0],                         # SV13.9
	"Cầu Rạch Hầm": [0.0, 0, 3.0, "tiles", "", 0.0],
	"Phước Thiện": [0.0, 0, 3.0, "tiles", "", 0.0],
}
const CV5_JUNCTION: int = 1501789372
const LANDMARK_KEYS: Array[String] = ["vgp_gate", "golden_eagle", "light_park", "light_trees", "central_lawn",
	"mall_entrance", "night_market", "vinbus_depot", "oasis_pool", "oasis_sign", "ginza_block", "opus_site",
	"beach_line", "mall_plaza", "mini_roundabouts", "d2a_arch", "glory_sign", "nvt_junction", "telecom_mast", "d2b_bridge", "d1_gantry"]
## route landmark -> largest distance (m) from the route BE6 -> FPTU
const ON_ROUTE: Dictionary = {"vgp_gate": 5.0, "d2a_arch": 20.0, "glory_sign": 20.0, "d1_gantry": 5.0,
	"telecom_mast": 60.0, "mall_entrance": 35.0}
const DISPLAYS: Dictionary = {
	1223402501: "Lumière Boulevard - Tower B", 1224010370: "Lumière Boulevard - Tower C",
	1308941543: "Lumière Boulevard - Tower E", 1223402502: "Masteri Centre Point - Tower C",
	1115566351: "VinMall Grand Park", 9100000001: "Tòa văn phòng 45 tầng",
}
const EAGLE_WATER: int = 1503809268

var fails: int = 0
var md: MapData
var world := Rect2()
var route := PackedVector2Array()


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails += 1
		print("FAILED: " + msg)
	return ok


func _initialize() -> void:
	md = MapData.load_default()
	if not _check(md != null, "mapdata.json must load"):
		quit(1)
		return
	world = md.bounds("")
	route = md.route_points(5.0)
	_road_table()
	_guards()
	_medians()
	_landmarks()
	_names()
	_podium_plan()
	_city_props()
	if fails > 0:
		print("FAILED: %d problem(s)" % fails)
		quit(1)
		return
	print("SUCCESS: MAPDATA REAL OK")
	quit(0)


# --- the road table -----------------------------------------------------------------------------------------------------

func _road_table() -> void:
	var seen: Dictionary = {}
	var n_real: int = 0
	for r: Dictionary in md.roads():
		var nm: String = str(r["name"])
		if r.get("real_width", false):
			n_real += 1
		if r.has("walk_kind"):
			_check(WALK_KINDS.has(str(r["walk_kind"])) and float(r.get("walk", 0.0)) >= 3.0, "%d: walk_kind/walk" % int(r["id"]))
		if r.has("verge"):
			_check(VERGES.has(str(r["verge"])), "%d: verge '%s'" % [int(r["id"]), str(r["verge"])])
		if r.has("median"):
			_check(MEDIANS.has(str(r["median"])), "%d: median '%s'" % [int(r["id"]), str(r["median"])])
		if int(r["lanes"]) <= 0:
			continue
		if TABLE.has(nm) and int(r["id"]) != CV5_JUNCTION:
			seen[nm] = int(seen.get(nm, 0)) + 1
			_expect(r, TABLE[nm])
		elif nm == "Đường Cầu Vồng 5":
			seen[nm] = 1
			if int(r["id"]) == CV5_JUNCTION:
				_check(not r.get("real_width", false) and float(r.get("walk", 0.0)) == 3.0, "Cầu Vồng 5 junction way: walk only")
			else:
				_expect(r, [8.5, 2, 3.0, "tiles", "broadleaf", 7.5])                   # SV13.4: the tree tunnel
		elif nm == "Đường D2A":
			seen[nm] = 1
			if bool(r["oneway"]):
				_expect(r, [7.0, 2, 4.0, "tiles", "palm", 0.0])
				_check(str(r.get("median", "")) == "planted" and r.has("pair"), "D2A carriageway %d: planted median, pair" % int(r["id"]))
			else:
				_expect(r, [9.0, 2, 4.0, "tiles", "palm", 0.0])
		elif nm in ["Đường Anh Đào", "Đường Anh Đào 3"]:
			seen[nm] = 1
			var near: bool = str(r.get("walk_kind", "")) == "tiles2"
			_expect(r, [14.0, 4, 5.0, "tiles2" if near else "tiles", "palm" if near else "broadleaf", 0.0])
		elif nm == "Nguyễn Xiển" and r.has("walk"):
			seen[nm] = 1
			_check(float(r["walk"]) == 3.0 and str(r["walk_kind"]) == "forecourt", "Nguyễn Xiển %d: forecourt apron" % int(r["id"]))
			if r.has("median"):
				_check(str(r["median"]) == "barrier" and is_equal_approx(float(r["width"]), 7.0) and r.get("real_width", false),
					"Nguyễn Xiển south %d: 7 m with a barrier" % int(r["id"]))
			else:
				_check(str(r.get("verge", "")) == "none", "Nguyễn Xiển north %d: no verge" % int(r["id"]))
		elif nm.begins_with("Cầu cạn Đường vành đai 3"):
			seen["deck"] = 1
			_check(is_equal_approx(float(r.get("deck_h", 0.0)), 9.0), "Ring Road 3 viaduct %d: deck_h 9" % int(r["id"]))
	for nm2: String in TABLE.keys():
		_check(seen.has(nm2), "road table: '%s' is in the data" % nm2)
	for nm3: String in ["Đường Cầu Vồng 5", "Đường D2A", "Đường Anh Đào", "Nguyễn Xiển", "deck"]:
		_check(seen.has(nm3), "road table: '%s' is in the data" % nm3)
	var shade: int = 0
	for r2: Dictionary in md.roads():
		if str(r2["name"]) == "Nguyễn Xiển" and r2.has("median"):
			shade += 1 if str(r2.get("verge", "")) == "shade" else 0
	_check(shade == 1, "Nguyễn Xiển south: the east carriageway alone has the shade trees (%d)" % shade)
	_check(n_real >= 50, "real widths on at least 50 ways (%d)" % n_real)
	print("  road table: %d real widths, %d named roads" % [n_real, seen.size()])


func _expect(r: Dictionary, e: Array) -> void:
	var id: int = int(r["id"])
	var nm: String = str(r["name"])
	if float(e[0]) > 0.0:
		_check(r.get("real_width", false) and is_equal_approx(float(r["width"]), float(e[0])),
			"%s %d: width %.1f (got %s)" % [nm, id, float(e[0]), str(r["width"])])
	else:
		_check(not r.get("real_width", false), "%s %d: OSM width kept" % [nm, id])
	if int(e[1]) > 0:
		_check(int(r["lanes"]) == int(e[1]), "%s %d: %d lanes (got %d)" % [nm, id, int(e[1]), int(r["lanes"])])
	_check(is_equal_approx(float(r.get("walk", -1.0)), float(e[2])) and str(r.get("walk_kind", "")) == str(e[3]),
		"%s %d: walk %.1f %s (got %s %s)" % [nm, id, float(e[2]), str(e[3]), str(r.get("walk")), str(r.get("walk_kind"))])
	_check(str(r.get("verge", "")) == str(e[4]), "%s %d: verge '%s' (got '%s')" % [nm, id, str(e[4]), str(r.get("verge", ""))])
	if float(e[5]) > 0.0:
		_check(is_equal_approx(float(r.get("verge_gap", 0.0)), float(e[5])), "%s %d: verge_gap %.1f" % [nm, id, float(e[5])])
	else:
		_check(not r.has("verge_gap"), "%s %d: default verge gap" % [nm, id])


# --- the two guards ------------------------------------------------------------------------------------------------------

func _guards() -> void:
	var osm: Array = []
	for b: Dictionary in md.buildings():
		if str(b.get("source", "")) != "msft":
			var p: PackedVector2Array = MapData.poly(b["outer"])
			osm.append([b, p, _rect(p)])
	var cine: PackedVector2Array = NightRoads.cine_clear_points()
	_check(cine.size() >= 20, "cinematic stage points (%d)" % cine.size())
	var worst_b: float = 1e9
	var worst_c: float = 1e9
	for r: Dictionary in md.roads():
		if not r.get("real_width", false):
			continue
		var pts: PackedVector2Array = MapData.poly(r["points"])
		var w: float = float(r["width"])
		var reach: float = w * 0.5 + KERB_W + BUILDING_CLEAR
		var rr: Rect2 = _rect(pts).grow(reach + 1.0)
		for e: Array in osm:
			if not rr.intersects(e[2]):
				continue
			var d: float = _poly_dist(pts, e[1])
			worst_b = minf(worst_b, d - reach)
			_check(d >= reach - 0.05, "%s %d (%.1f m) is %.2f m from building %d, needs %.2f" % [str(r["name"]), int(r["id"]), w, d,
				int(e[0]["id"]), reach])
		for c: Vector2 in cine:
			var dc: float = _line_dist(pts, c) - w * 0.5
			worst_c = minf(worst_c, dc)
			_check(dc >= CINE_CLEAR, "%s %d comes %.1f m from the cinematic stage point %s" % [str(r["name"]), int(r["id"]), dc, str(c)])
	print("  guards: footprint margin %.2f m, nearest cinematic stage %.1f m" % [worst_b, worst_c])


# --- the medians ---------------------------------------------------------------------------------------------------------

func _medians() -> void:
	var by_id: Dictionary = {}
	for r: Dictionary in md.roads():
		by_id[int(r["id"])] = r
	var n: int = 0
	for r: Dictionary in md.roads():
		if not r.has("median"):
			continue
		n += 1
		var kind: String = str(r["median"])
		# S3: a median only on a carriageway of two lanes or more; `pair` only when mutual; `wide` may stand one-sided
		_check(int(r["lanes"]) >= 2 and bool(r["oneway"]), "%d: median '%s' on a one-way carriageway of 2+ lanes" % [int(r["id"]), kind])
		if not r.has("pair"):
			_check(kind == "wide", "%d: a %s median needs its pair" % [int(r["id"]), kind])
			continue
		var o: Dictionary = by_id.get(int(r["pair"]), {})
		if not _check(not o.is_empty() and str(o.get("median", "")) == kind and bool(o["oneway"]) and int(o.get("pair", -1)) == int(r["id"]),
				"%d: median '%s' with a mutual one-way partner of the same kind" % [int(r["id"]), kind]):
			continue
		var a: PackedVector2Array = MapData.poly(r["points"])
		var b: PackedVector2Array = MapData.poly(o["points"])
		var ha: Vector2 = (a[a.size() - 1] - a[0]).normalized()
		var hb: Vector2 = (b[b.size() - 1] - b[0]).normalized()
		_check(ha.dot(hb) <= -0.7, "%d and %d run opposite ways" % [int(r["id"]), int(o["id"])])
		if not MEDIAN_W.has(kind):
			continue
		var need: float = float(MEDIAN_W[kind]) * 0.7
		var worst: float = 1e9
		var la: float = _length(a)
		var lb: float = _length(b)
		var joins_a: PackedFloat32Array = _joins(a, int(r["id"]))      # the shift tapers to 0 around every junction
		var joins_b: PackedFloat32Array = _joins(b, int(o["id"]))
		var m: float = TAPER_M
		while m <= la - TAPER_M:
			var q: Vector2 = _at(a, m)
			var pr: Vector2 = _project(b, q)           # [distance, metres along b]
			if pr.y >= TAPER_M and pr.y <= lb - TAPER_M and pr.x < 40.0 and _clear_of(joins_a, m) and _clear_of(joins_b, pr.y):
				worst = minf(worst, pr.x - (float(r["width"]) + float(o["width"])) * 0.5 - 2.0 * KERB_W)
			m += 5.0
		if worst < 1e8:
			_check(worst >= need, "%s %d: inner kerbs %.2f m apart, the %s median needs %.2f" % [str(r["name"]), int(r["id"]), worst, kind, need])
	_check(n >= 30, "carriageways with a median (%d)" % n)
	# S2: opening a median never pulls a carriageway off a junction. Every other road's vertex within 1.5 m of a moved
	# carriageway lies on it, except the two that OSM itself draws off the line.
	var loose: Array[String] = []
	for r: Dictionary in md.roads():
		if not r.has("median_w"):
			continue
		var a: PackedVector2Array = MapData.poly(r["points"])
		var ra: Rect2 = _rect(a).grow(1.5)
		for o: Dictionary in md.roads():
			if int(o["id"]) == int(r["id"]):
				continue
			for v: Vector2 in MapData.poly(o["points"]):
				if not ra.has_point(v):
					continue
				var d: float = _line_dist(a, v)
				if d > 0.05 and d < 1.5 and not LOOSE_IN_OSM.has(int(o["id"])):
					loose.append("%d (%s) %.2f m off %d" % [int(o["id"]), str(o["name"]), d, int(r["id"])])
	_check(loose.is_empty(), "junctions on the moved carriageways still link: %s" % ", ".join(loose))


## Metres along `line` of every point where another road's vertex lies on it (within JUNCTION_M): the junctions.
func _joins(line: PackedVector2Array, id: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var rr: Rect2 = _rect(line).grow(JUNCTION_M)
	for o: Dictionary in md.roads():
		if int(o["id"]) == id:
			continue
		for v: Vector2 in MapData.poly(o["points"]):
			if rr.has_point(v):
				var pr: Vector2 = _project(line, v)
				if pr.x <= JUNCTION_M:
					out.append(pr.y)
	return out


func _clear_of(joins: PackedFloat32Array, m: float) -> bool:
	for j: float in joins:
		if absf(j - m) < TAPER_M:
			return false
	return true


# --- the landmarks -------------------------------------------------------------------------------------------------------

func _landmarks() -> void:
	for k: String in LANDMARK_KEYS:
		var v: Variant = md.landmark(k)
		if not _check(v != null, "landmark '%s' present" % k):
			continue
		if k == "ginza_block":
			_check(_building(int(v)) != null, "ginza_block is a building id")
			continue
		if k == "nvt_junction":
			var j: Dictionary = v
			_check(_inside(j["centre"]) and _inside(j["lights"]) and _route_dist(j["centre"]) < 10.0, "nvt_junction centre and lights")
			var corners: Dictionary = j["corners"]
			for q: String in ["ne", "nw", "se", "sw"]:
				_check(corners.has(q) and _building(int(corners[q])) != null, "nvt_junction corner %s is a building" % q)
			continue
		_check(_all_inside(v), "landmark '%s' inside the map %s" % [k, str(world)])
		if ON_ROUTE.has(k):
			var d: float = _route_dist(v)
			_check(d <= float(ON_ROUTE[k]), "landmark '%s' %.1f m from the route (max %.0f)" % [k, d, float(ON_ROUTE[k])])
	var fb: Variant = md.landmark("footbridge")
	_check(fb == null or (fb is Array and (fb as Array).size() == 2 and _all_inside(fb)), "footbridge absent or two points")
	var mr: Array = md.landmark("mini_roundabouts")
	_check(mr.size() == 4, "four mini roundabouts")
	for e: Array in mr:
		_check(e.size() == 3 and float(e[2]) >= 2.5 and float(e[2]) <= 7.0 and _route_dist(e) < 10.0, "mini roundabout %s on the route" % str(e))
		# S4: the island stays clear (a kerb width) of every named road's ribbon, drawn with flat ends as MapBuilder does;
		# the 14 m N2 / Anh Đào ways end on the loop ring, 5.5-5.9 m from the centre
		var c := Vector2(float(e[0]), float(e[1]))
		for r: Dictionary in md.roads():
			if str(r["name"]) == "" or int(r["lanes"]) <= 0:
				continue
			var p: PackedVector2Array = MapData.poly(r["points"])
			if not _rect(p).grow(20.0).has_point(c):
				continue
			var gap: float = _ribbon_dist(p, float(r["width"]) * 0.5, c) - float(e[2])
			_check(gap >= KERB_W, "mini roundabout %s: island %.2f m into %s %d" % [str(e), -gap, str(r["name"]), int(r["id"])])
	var br: Array = md.landmark("d2b_bridge")
	_check(br.size() == 4 and _route_dist([br[0], br[1]]) < 5.0 and _route_dist([br[2], br[3]]) < 5.0, "the D2B bridge on the route")
	for k2: String in ["vinbus_depot", "night_market"]:
		var bx: Array = md.landmark(k2)
		_check(bx.size() == 4 and float(bx[0]) < float(bx[2]) and float(bx[1]) < float(bx[3]), "%s is [x0, z0, x1, z1]" % k2)
	# S5: the mall plaza [x, z, yaw, width, depth] in front of the entrance, free of road aprons and footprints
	var mp: Array = md.landmark("mall_plaza")
	var me: Array = md.landmark("mall_entrance")
	if _check(mp.size() == 5 and float(mp[3]) >= 40.0 and float(mp[4]) >= 10.0 and is_equal_approx(float(mp[2]), float(me[2]))
			and Vector2(float(mp[0]), float(mp[1])).distance_to(Vector2(float(me[0]), float(me[1]))) < 0.1, "mall_plaza at the entrance, 40 m wide"):
		var out: Vector2 = Vector2(0.0, -1.0).rotated(-deg_to_rad(float(mp[2])))     # -Z turned by yaw: the outward normal
		var across := Vector2(-out.y, out.x)
		var o := Vector2(float(mp[0]), float(mp[1]))
		var mall: Variant = _building(1115566351)
		_check(mall != null and not Geometry2D.is_point_in_polygon(o + out * 2.0, MapData.poly((mall as Dictionary)["outer"]))
			and Geometry2D.is_point_in_polygon(o - out * 2.0, MapData.poly((mall as Dictionary)["outer"])), "mall_entrance yaw points out of the mall")
		for k: float in [-0.5, 0.0, 0.5]:
			for t: float in [0.5, float(mp[4])]:
				var q: Vector2 = o + across * float(mp[3]) * k + out * t
				for r: Dictionary in md.roads():
					if int(r["lanes"]) > 0:
						var rp: PackedVector2Array = MapData.poly(r["points"])
						if _rect(rp).grow(40.0).has_point(q):
							_check(_line_dist(rp, q) >= float(r["width"]) * 0.5 + KERB_W + float(r.get("walk", 3.0)) - 0.05,
								"mall plaza point %s on %s's apron" % [str(q), str(r["name"])])
				var inside: bool = false
				for b: Dictionary in md.buildings():
					if int(b["id"]) != 1115566351 and Geometry2D.is_point_in_polygon(q, MapData.poly(b["outer"])):
						inside = true
				_check(not inside, "mall plaza point %s inside a footprint" % str(q))
	var gate: Array = md.landmark("vgp_gate")
	_check(gate.size() == 3, "vgp_gate [x, z, yaw]")
	var eagle: Array = md.landmark("golden_eagle")
	var lake: Dictionary = {}
	for w: Dictionary in md.water():
		if int(w["id"]) == EAGLE_WATER:
			lake = w
	_check(not lake.is_empty() and lake.has("outer") and Geometry2D.is_point_in_polygon(Vector2(float(eagle[0]), float(eagle[1])),
		MapData.poly(lake["outer"])), "the Golden Eagle stands in its lake")
	var bl: Array = md.landmark("beach_line")
	_check(bl.size() >= 2 and _length(MapData.poly(bl)) >= 60.0, "beach_line is a polyline of 60 m or more")
	_check((md.landmark("opus_site") as Array).size() >= 4, "opus_site polygon")
	# the light park: 15 beds, 3 at 17 m, 6 at 13 m, 6 at 9 m
	var beds: Array = md.landmark("light_trees")
	var by_h: Dictionary = {}
	for t: Array in beds:
		by_h[int(round(float(t[3])))] = int(by_h.get(int(round(float(t[3]))), 0)) + 1
		_check(t.size() == 4 and float(t[2]) > 0.0 and _inside(t), "light tree bed %s" % str(t))
	_check(beds.size() == 15 and int(by_h.get(17, 0)) == 3 and int(by_h.get(13, 0)) == 6 and int(by_h.get(9, 0)) == 6,
		"15 light tree beds, 3 at 17 m, 6 at 13 m, 6 at 9 m (%s)" % str(by_h))


func _all_inside(v: Variant) -> bool:
	if v is Array and (v as Array).size() >= 2 and not ((v as Array)[0] is Array):
		return _inside(v)
	if v is Array:
		for e: Variant in (v as Array):
			if not _all_inside(e):
				return false
		return (v as Array).size() > 0
	return false


func _inside(p: Array) -> bool:
	return world.grow(1.0).has_point(Vector2(float(p[0]), float(p[1])))


func _route_dist(p: Array) -> float:
	var q := Vector2(float(p[0]), float(p[1]))
	return _line_dist(route, q)


func _building(id: int) -> Variant:
	for b: Dictionary in md.buildings():
		if int(b["id"]) == id:
			return b
	return null


# --- the names -----------------------------------------------------------------------------------------------------------

func _names() -> void:
	for id: int in DISPLAYS.keys():
		var b: Variant = _building(id)
		_check(b != null and str((b as Dictionary).get("display", "")) == str(DISPLAYS[id]), "%d displays '%s'" % [id, str(DISPLAYS[id])])
	var lake: String = ""
	for w: Dictionary in md.water():
		if int(w["id"]) == EAGLE_WATER:
			lake = str(w.get("display", ""))
	_check(lake == "Hồ Đại Bàng", "the Golden Eagle lake displays 'Hồ Đại Bàng' (got '%s')" % lake)


# --- the helpers ---------------------------------------------------------------------------------------------------------

func _podium_plan() -> void:
	_check(PodiumPlan.WEIGHTS.reduce(func(a: int, b: int) -> int: return a + b, 0) == 100, "PodiumPlan weights sum to 100")
	var count: Dictionary = {}
	var n: int = 0
	for b: Dictionary in md.buildings():
		if str(b.get("skin", "")) == "" or n >= 2000:
			continue
		for edge: int in range(4):
			for bay: int in range(8):
				if n >= 2000:
					break
				var k: String = PodiumPlan.bay_kind(int(b["id"]), edge, bay)
				_check(k == PodiumPlan.bay_kind(int(b["id"]), edge, bay), "bay_kind is deterministic")
				count[k] = int(count.get(k, 0)) + 1
				n += 1
	_check(n == 2000, "2000 bays over the skinned towers (%d)" % n)
	var shares: Array[String] = []
	for i: int in range(PodiumPlan.KINDS.size()):
		var kind: String = PodiumPlan.KINDS[i]
		var pct: float = 100.0 * float(count.get(kind, 0)) / float(maxi(1, n))
		shares.append("%s %.1f" % [kind, pct])
		_check(absf(pct - float(PodiumPlan.WEIGHTS[i])) <= 3.0, "PodiumPlan %s share %.1f %% vs %d %%" % [kind, pct, PodiumPlan.WEIGHTS[i]])
	var ranges: Dictionary = {"drinks": [0, 2], "shops": [3, 4], "services": [5, 6], "food": [7, 7], "nonsense": [3, 4]}
	for kind2: String in ranges.keys():
		var lo: int = int(ranges[kind2][0])
		var hi: int = int(ranges[kind2][1])
		var hit: Dictionary = {}
		for s: int in range(-20, 20):
			var c: int = PodiumPlan.cell_of(kind2, s)
			_check(c >= lo and c <= hi, "cell_of(%s, %d) = %d in %d..%d" % [kind2, s, c, lo, hi])
			hit[c] = true
		_check(hit.size() == hi - lo + 1, "cell_of(%s) reaches every cell of its kind" % kind2)
	# S6: bays(b) on the raw JSON ring: one entry per edge, the bays fill the edge, the normal points out
	var n_edges: int = 0
	var n_bays: int = 0
	for b: Dictionary in md.buildings():
		if str(b.get("skin", "")) == "":
			continue
		var ring: PackedVector2Array = MapData.poly(b["outer"])
		var es: Array = PodiumPlan.bays(b)
		_check(es.size() == ring.size() - 1, "%d: one bays() entry per edge" % int(b["id"]))
		for e: Dictionary in es:
			var i: int = int(e["edge"])
			var length: float = ring[i].distance_to(ring[i + 1])
			n_edges += 1
			n_bays += int(e["count"])
			_check(int(e["count"]) == floori(length / PodiumPlan.BAY_M) and absf(float(e["count"]) * float(e["width"]) - (length if int(e["count"]) > 0 else 0.0)) < 0.01,
				"%d edge %d: %d bays fill %.2f m" % [int(b["id"]), i, int(e["count"]), length])
			if int(e["count"]) == 0:
				continue
			var nrm: Vector2 = e["normal"]
			var mid: Vector2 = PodiumPlan.bay_mid(e, int(e["count"]) / 2)
			_check(absf(nrm.length() - 1.0) < 0.001 and not Geometry2D.is_point_in_polygon(mid + nrm * 0.05, ring)
				and Geometry2D.is_point_in_polygon(mid - nrm * 0.05, ring), "%d edge %d: the normal points out" % [int(b["id"]), i])
			var c: int = PodiumPlan.cell_for(int(b["id"]), i, 0)
			_check(c == PodiumPlan.cell_of(PodiumPlan.bay_kind(int(b["id"]), i, 0), PodiumPlan.seed_of(int(b["id"]), i, 0)), "cell_for = cell_of(bay_kind, seed_of)")
	_check(n_bays > 1000, "bays over the skinned towers (%d on %d edges)" % [n_bays, n_edges])
	print("  podium plan over %d bays: %s; bays(): %d bays on %d edges" % [n, ", ".join(shares), n_bays, n_edges])


func _city_props() -> void:
	var m5: ArrayMesh = CityProps.date_palm_mesh(5.0)
	_check(m5 != null and m5.get_surface_count() == 1 and m5.surface_get_name(0) == "date_palm", "date palm: one surface")
	_check(CityProps.date_palm_mesh(5.04) == m5, "date palm meshes are cached per 0.1 m")
	var aabb: AABB = m5.get_aabb()
	_check(absf(aabb.position.y) < 0.05 and absf(aabb.end.y - 5.0) < 0.2 and aabb.size.x > 3.0, "date palm 5 m: base at 0, crown spread (%s)" % str(aabb))
	var tall: ArrayMesh = CityProps.date_palm_mesh(20.0)
	_check(absf(tall.get_aabb().end.y - 8.0) < 0.3, "date palm height clamped to 8 m")
	_check(m5.surface_get_material(0) == CityProps.material(), "date palm uses the shared material")
	_check(CityProps.material().vertex_color_is_srgb, "the props' vertex colours are read as sRGB")
	var xf: Array = []
	for i: int in range(12):
		xf.append(Transform3D(Basis(), Vector3(float(i) * 9.0, 0.0, 0.0)))
	var root := Node3D.new()
	var near: MultiMeshInstance3D = CityProps.multimesh(root, m5, xf, 100.0)
	var far: MultiMeshInstance3D = CityProps.multimesh(null, m5, xf, 400.0)
	_check(near.get_parent() == root and near.multimesh.instance_count == 12 and is_equal_approx(near.visibility_range_end, 100.0),
		"multimesh: 12 instances under the parent, range 100 m")
	if DisplayServer.get_name() != "headless":      # the headless dummy renderer keeps no instance buffer
		_check(near.multimesh.get_instance_transform(11).origin.is_equal_approx(Vector3(99.0, 0.0, 0.0)), "multimesh keeps the transforms")
	_check(near.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and near.get_child_count() == 0, "a near field casts from itself")
	var sh: MultiMeshInstance3D = far.get_node_or_null("Shadow") as MultiMeshInstance3D
	_check(far.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and sh != null and sh.multimesh == far.multimesh
		and sh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and is_equal_approx(sh.visibility_range_end, CityProps.SHADOW_MAX_M),
		"a far field: no shadow from the node, a shared shadows-only child up to 120 m")
	_check(far.get_parent() == null, "multimesh with no parent stays loose")
	far.free()
	root.free()


# --- geometry ------------------------------------------------------------------------------------------------------------

static func _rect(p: PackedVector2Array) -> Rect2:
	var r := Rect2(p[0], Vector2.ZERO)
	for v: Vector2 in p:
		r = r.expand(v)
	return r


static func _length(p: PackedVector2Array) -> float:
	var s: float = 0.0
	for i: int in range(p.size() - 1):
		s += p[i].distance_to(p[i + 1])
	return s


static func _at(p: PackedVector2Array, m: float) -> Vector2:
	var acc: float = 0.0
	for i: int in range(p.size() - 1):
		var l: float = p[i].distance_to(p[i + 1])
		if acc + l >= m and l > 0.0:
			return p[i].lerp(p[i + 1], (m - acc) / l)
		acc += l
	return p[p.size() - 1]


## Vector2(distance from q to the polyline, metres along it of the closest point).
static func _project(p: PackedVector2Array, q: Vector2) -> Vector2:
	var best := Vector2(1e18, 0.0)
	var acc: float = 0.0
	for i: int in range(p.size() - 1):
		var c: Vector2 = Geometry2D.get_closest_point_to_segment(q, p[i], p[i + 1])
		var d: float = q.distance_to(c)
		if d < best.x:
			best = Vector2(d, acc + p[i].distance_to(c))
		acc += p[i].distance_to(p[i + 1])
	return best


static func _line_dist(p: PackedVector2Array, q: Vector2) -> float:
	return _project(p, q).x


## Distance from q to the ribbon of half width hw along the polyline, with flat ends (MapBuilder._emit_ribbon).
static func _ribbon_dist(p: PackedVector2Array, hw: float, q: Vector2) -> float:
	var best: float = 1e18
	for i: int in range(p.size() - 1):
		var l: float = p[i].distance_to(p[i + 1])
		if l <= 0.0:
			continue
		var u: Vector2 = (p[i + 1] - p[i]) / l
		var along: float = (q - p[i]).dot(u)
		var side: float = absf((q - p[i]).cross(u))
		best = minf(best, Vector2(maxf(0.0, maxf(-along, along - l)), maxf(0.0, side - hw)).length())
	return best


## Smallest distance between a polyline and a polygon outline (0 when a polyline vertex is inside).
static func _poly_dist(line: PackedVector2Array, poly: PackedVector2Array) -> float:
	for v: Vector2 in line:
		if Geometry2D.is_point_in_polygon(v, poly):
			return 0.0
	var d: float = 1e18
	for i: int in range(line.size() - 1):
		for j: int in range(poly.size() - 1):
			if Geometry2D.segment_intersects_segment(line[i], line[i + 1], poly[j], poly[j + 1]) != null:
				return 0.0
			var pr: PackedVector2Array = Geometry2D.get_closest_points_between_segments(line[i], line[i + 1], poly[j], poly[j + 1])
			d = minf(d, pr[0].distance_to(pr[1]))
	return d
