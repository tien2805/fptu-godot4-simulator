# File: res://tests/test_mapdata.gd
# The shipped map data (assets/data/mapdata.json from tools/osm_to_mapdata.py): counts, BE6, the campus plot, the spawn,
# the route, the campus bounds; and the towers of the real-streets pass (plan docs/superpowers/plans/2026-11-19-rs-data.md,
# brief step 0 items 1 to 4 and 7): the 17 restored VGP towers (region vinhomes, skyline), at least 57 tower or beverly
# buildings in the vinhomes region (40 before), a skin on every building=apartments inside the VGP landuse area, the
# storeys of item 2, the office tower. The road table, the guards and the landmarks are in tests/test_mapdata_real.gd.
# Every check goes through _check() (a failed assert inside _initialize hangs a --script run).
# Run:  bash tools/gdtest.sh tests/test_mapdata.gd
extends SceneTree

const RESTORED: Array[int] = [1223235999, 1223236001, 1223236003, 1223236005, 1223236006, 1223236007, 1223263919,
	1223353340, 1223353809, 1223353810, 1223353811, 1223353812, 1223353813, 1223353814, 1223353815, 1224010370, 1308941543]
const VGP_AREA: int = 1223373335
const SKINS: Array[String] = ["beverly", "oasis", "solari", "glory", "rainbow", "origami", "masteri", "lumiere", "opus",
	"mall", "ginza", "office"]
## id -> [levels, height] (OSM tags win; brief step 0 item 2)
const LEVELS: Dictionary = {
	1223236007: [25, 80.0], 1223235999: [25, 80.0], 1223236001: [35, 112.0], 1223263919: [25, 80.0],   # S1.01 S3.03 S3.05 S8.03
	1224010370: [28, 89.6], 1223353340: [30, 96.0], 1308941543: [32, 102.4],                             # Lumière C D E
	1223236010: [30, 96.0], 1223236006: [30, 96.0], 1223236003: [35, 112.0],                             # S1.02, S1.07 (untagged), S2.05
	1115566351: [5, 28.0], 819758680: [7, 28.0], 1502828961: [4, 16.0],                                  # VinMall, F-Town 3, Ginza
	1526347097: [33, 105.6], 1308943355: [30, 96.0], 1237980740: [39, 124.8], 1223137339: [31, 99.2],    # OS1, BE6, GH3, Masteri A
	9100000001: [45, 144.0],
}

var fails: int = 0


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails += 1
		print("FAILED: " + msg)
	return ok


func _initialize() -> void:
	var md: MapData = MapData.load_default()
	if not _check(md != null, "mapdata.json must load"):
		quit(1)
		return
	_check(md.roads().size() > 500, "roads")
	_check(md.roads("campus").size() > 100, "campus roads")
	_check(md.buildings("vinhomes").size() >= 40, "vinhomes buildings")
	var be6: Array = md.buildings("vinhomes").filter(func(b: Dictionary) -> bool: return b["name"] == "Tòa BE6")
	_check(be6.size() == 1 and int(be6[0]["levels"]) >= 20, "BE6 present with levels")
	if be6.size() == 1:
		var b6: Dictionary = be6[0]
		_check(int(b6["levels"]) == 30 and is_equal_approx(float(b6["height"]), 96.0) and str(b6.get("skin", "")) == "beverly"
			and int(b6.get("podium", -1)) == 0 and not b6.has("skyline"), "BE6: 30 storeys, skin beverly, no podium (Wave 10's)")
		var c6: Variant = md.landmark("be6_center")
		_check(c6 is Array and Vector2(float(c6[0]), float(c6[1])).distance_to(Vector2(3910.58, -409.06)) < 0.05, "BE6 centre unchanged")
	var plot: PackedVector2Array = MapData.poly(md.landmark("campus_plot"))
	_check(plot.size() == 8 and plot[0] == plot[7], "campus plot closed polygon")
	var sp: Transform3D = md.spawn_transform()
	_check(sp.origin.distance_to(Vector3(3893.2, 0.0, -424.2)) < 1.0, "spawn origin")
	_check(md.route_points().size() > 100 and absf(md.route_length() - 5478.0) < 50.0, "route")
	var b: Rect2 = md.bounds("campus")
	_check(b.size.x > 500.0 and b.has_point(Vector2(0.0, 0.0)), "campus bounds contain origin")
	_towers(md)
	if fails > 0:
		print("FAILED: %d problem(s)" % fails)
		quit(1)
		return
	print("SUCCESS: MAPDATA OK roads=%d buildings=%d" % [md.roads().size(), md.buildings().size()])
	quit(0)


func _towers(md: MapData) -> void:
	var by_id: Dictionary = {}
	for bd: Dictionary in md.buildings():
		by_id[int(bd["id"])] = bd
	# item 1: the 17 restored towers
	var n_sky: int = 0
	for id: int in RESTORED:
		var bd: Dictionary = by_id.get(id, {})
		if _check(not bd.is_empty(), "restored tower %d present" % id):
			_check(str(bd["region"]) == "vinhomes" and bool(bd.get("skyline", false)) and str(bd["style"]) == "tower"
				and str(bd["kind"]) == "apartments", "restored tower %d: vinhomes, skyline, tower" % id)
			_check(not str(bd.get("skin", "")).is_empty(), "restored tower %d has a skin" % id)
	for bd: Dictionary in md.buildings():
		if bool(bd.get("skyline", false)):
			n_sky += 1
	_check(n_sky == 18, "17 restored towers + the office tower carry skyline (%d)" % n_sky)
	var n_tall: int = 0
	for bd: Dictionary in md.buildings("vinhomes"):
		if str(bd["style"]) in ["tower", "beverly"]:
			n_tall += 1
	_check(n_tall >= 57, "at least 57 tower or beverly buildings in the vinhomes region (%d)" % n_tall)
	# item 3: every apartment tower inside the VGP landuse area has a skin, podium and crown
	var vgp := PackedVector2Array()
	for a: Dictionary in md.areas():
		if int(a["id"]) == VGP_AREA:
			vgp = MapData.poly(a["outer"])
	_check(vgp.size() > 10, "the VGP landuse area is in the data")
	var n_apart: int = 0
	var n_skin: int = 0
	for bd: Dictionary in md.buildings():
		var sk: String = str(bd.get("skin", ""))
		if sk != "":
			n_skin += 1
			_check(SKINS.has(sk), "%d: known skin '%s'" % [int(bd["id"]), sk])
			_check(bd.has("podium") and bd.has("crown"), "%d: podium and crown with the skin" % int(bd["id"]))
		if str(bd["kind"]) != "apartments" or vgp.is_empty():
			continue
		var pts: PackedVector2Array = MapData.poly(bd["outer"])
		var c := Vector2.ZERO
		for i: int in range(pts.size() - 1):
			c += pts[i]
		c /= float(maxi(1, pts.size() - 1))
		if Geometry2D.is_point_in_polygon(c, vgp):
			n_apart += 1
			_check(sk != "", "apartment tower %d (%s) inside VGP has a skin" % [int(bd["id"]), str(bd["name"])])
	_check(n_apart >= 69, "apartment towers inside VGP (%d)" % n_apart)
	# the skin table of the brief, by name
	for bd: Dictionary in md.buildings():
		var nm: String = str(bd["name"])
		var sk2: String = str(bd.get("skin", ""))
		if nm.begins_with("Tòa BE"):
			_check(sk2 == "beverly", "%s skin beverly" % nm)
		elif nm in ["BS11", "BS12", "BS15", "BS16"]:
			_check(sk2 == "oasis", "%s skin oasis" % nm)
		elif nm in ["BS7", "BS8", "BS9", "BS10"]:
			_check(sk2 == "solari", "%s skin solari" % nm)
		elif nm.begins_with("GH"):
			_check(sk2 == "glory" and str(bd["crown"]) == "gold_band", "%s skin glory, gold band" % nm)
		elif nm.begins_with("Tòa OS"):
			_check(sk2 == "opus" and str(bd["crown"]) == "site" and int(bd["podium"]) == 0, "%s skin opus" % nm)
	for id2: int in [1223137339, 1308941553, 1308941542, 1243138600, 1223402502]:
		_check(str(by_id.get(id2, {}).get("skin", "")) == "masteri", "%d skin masteri" % id2)
	for id3: int in [1308941544, 1223402501, 1224010370, 1223353340, 1308941543]:
		var l: Dictionary = by_id.get(id3, {})
		_check(str(l.get("skin", "")) == "lumiere" and int(l.get("podium", -1)) == 1 and str(l.get("crown", "")) == "led", "%d skin lumiere" % id3)
	_check(str(by_id.get(1115566351, {}).get("skin", "")) == "mall" and int(by_id.get(1115566351, {}).get("podium", -1)) == 0, "VinMall skin mall")
	_check(str(by_id.get(1502828961, {}).get("skin", "")) == "ginza", "the Ginza block skin ginza")
	_check(str(by_id.get(819758680, {}).get("skin", "")) == "office" and str(by_id.get(819758680, {}).get("style", "")) == "tower", "F-Town 3 skin office, style tower")
	# item 2: storeys and heights
	for id4: int in LEVELS.keys():
		var e: Array = LEVELS[id4]
		var bd4: Dictionary = by_id.get(id4, {})
		_check(not bd4.is_empty() and int(bd4["levels"]) == int(e[0]) and absf(float(bd4["height"]) - float(e[1])) < 0.05,
			"%d: %d storeys, %.1f m (got %s, %s)" % [id4, int(e[0]), float(e[1]), str(bd4.get("levels")), str(bd4.get("height"))])
	for bd5: Dictionary in md.buildings():
		if str(bd5.get("skin", "")) == "origami" and int(bd5["id"]) != 1223263919:
			var lv: int = int(bd5["levels"])
			_check(lv == 22 + int(bd5["id"]) % 5, "origami %s: 22 + id %% 5 storeys (%d)" % [str(bd5["name"]), lv])
		if str(bd5.get("skin", "")) == "origami":
			_check(str(bd5["crown"]) == "step3", "origami %s: crown step3" % str(bd5["name"]))
	# item 7: the office tower
	var off: Dictionary = by_id.get(9100000001, {})
	if _check(not off.is_empty(), "the office tower is in the data"):
		_check(str(off["source"]) == "synthetic" and str(off["display"]) == "Tòa văn phòng 45 tầng" and str(off["skin"]) == "office"
			and str(off["style"]) == "tower" and bool(off.get("skyline", false)) and absf(float(off["area"]) - 1280.0) < 1.0, "the office tower record")
	print("  towers: %d skinned, %d tall in vinhomes, %d apartment towers in VGP, %d skyline" % [n_skin, n_tall, n_apart, n_sky])
