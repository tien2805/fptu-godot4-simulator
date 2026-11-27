# File: res://tests/test_street_layer.gd
# Headless test of StreetLayer (wave "phố thật", stream street; spec 14.6 list): built on the shipped map data,
#   - the layer has its parts (fronts, boards, lightboxes, poles and spans, NVT infill lots, the night market, POI signs);
#   - no ground prop on a carriageway, in a building, in water, within 45 m of a baked cinematic stage or 8 m of a bus
#     stop; no overhead vertex within 45 m of a cinematic stage;
#   - the density sets: "phố thưa" shows 45 to 75 % of "phố đông", the market extras hide;
#   - every cell mesh carries a visibility range; colliders at most MAX_COLLIDERS;
#   - owns_poi: shop kinds in scope only, and as many POI signs as owned POIs; the atlas tables stay inside the atlas.
#   - Wave 10: the scope reaches the campus ring roads, D1 / D2, the corridor side streets and Phước Thiện, never the
#     FPT campus plot; the hard discs (the BE6 site disc of 60 m around BE6Site.center(), every keepout() disc, and two
#     fake discs standing in for the Wave 10 scripts that do not exist yet) hold no ground prop, collider, mesh vertex or
#     POI label; neither does the campus plot.
#   - Wave 10, the Street View items (SV13.6 / 13.8): the coconut stall and the open sheds at NVT "200", the hot-pot
#     restaurant at "312", the sunburst gate at "173 Hàng Tre", each near its spot and on its side of the road.
# Run:  bash tools/gdtest.sh tests/test_street_layer.gd
extends SceneTree

var fails: Array[String] = []
## Keep-clear discs read from the data (not from the layer): [Vector2 centre, float radius].
var keep: Array = []
## Wave 10 hard discs of the build: the BE6 site disc, StreetLayer.keepouts(md) and FAKE_HARD.
var hard: Array = []
## Fake keep-out discs (the mechanism of keepouts(); BE6Home, HideSpots, RoamEvents, GagProps do not exist yet): one on
## the Nguyễn Văn Tăng strip ("263"), one on Đường Số 17 (a corridor side street that Wave 10 brings in).
## review S2: the share of the 25 m / 60 m band's planned slots that must place a prop. Measured in the fix round: 79 %
## (19 of 24) and 83 % (105 of 127); the floor sits 2.5 sigma of the 24-slot band under that, so it holds the street's
## real thinning (narrow fronts, keep-clear refusals) and fails when most placements start to be refused.
const BAND_PLACED_MIN: float = 0.6
const FAKE_HARD: Array = [[Vector2(1258.0, -14.0), 15.0], [Vector2(1400.0, -73.0), 12.0]]


## Wave 10 task 6: people on the stools of about a quarter of the café sets (one or two each, on a set placed by the
## layer), the courier asleep on the NX bike; one MultiMesh per look per cell holding every person of it (base sets
## first), each look three surfaces at most (the flat vertex-colour one first, then the face and the floral cloth; both
## styles), no collision, no shadow, shown to SeatedPeople.VIS_M; each look's soles on the ground (the sleeper's on the
## bike); one look baked cold within 40 ms.
func _sitters_ok(layer: StreetLayer) -> void:
	var s: Dictionary = layer.stats
	var sets: int = int(s.get("set", 0))
	var people: int = int(s.get("sit_people", 0))
	_check(people > sets * 0.15 and people < sets * 0.6, "seated people at about a quarter of the café sets (%d people, %d sets)" % [people, sets])
	_check(int(s.get("sit_sleeper", 0)) == 1, "the courier asleep on the NX bike (%d)" % int(s.get("sit_sleeper", 0)))
	var off_set: int = 0
	var n: int = 0
	var first: Variant = null
	var sleeper: Variant = null
	for key: String in layer._sit.keys():
		for it: Array in layer._sit[key]:
			n += 1
			var o: Vector3 = (it[1] as Transform3D).origin
			var q := Vector2(o.x, o.z)
			var want: String = "bike" if int(it[0]) == SeatedPeople.SLEEPER else "set"
			var near: bool = false
			for e: Array in layer.placed:
				if String(e[1]) == want and (e[0] as Vector2).distance_to(q) < (0.05 if want == "bike" else 0.75):
					near = true
					break
			if not near or _in_hard(q) or _in_keep(q) or _in_plot(q):
				off_set += 1
			if want == "bike":
				sleeper = o
			elif first == null:
				first = o
	print("  seated: %d (first at %s, the sleeper at %s)" % [n, str(first), str(sleeper)])
	_check(n == people and off_set == 0, "every seated person at a stool of a café set or on the bike, out of the keep-clear, hard and plot discs (%d of %d off)" % [off_set, n])
	var per_look: Dictionary = {}   # "key|look" -> [people, base people]
	for key: String in layer._sit.keys():
		for it: Array in layer._sit[key]:
			var wk: String = "%s|%d" % [key, int(it[0])]
			if not per_look.has(wk):
				per_look[wk] = [0, 0]
			(per_look[wk] as Array)[0] = int((per_look[wk] as Array)[0]) + 1
			if bool(it[2]):
				(per_look[wk] as Array)[1] = int((per_look[wk] as Array)[1]) + 1
	var bad_node: int = 0
	var inst: int = 0
	for e: Array in layer.sit_nodes:
		var mmi: MultiMeshInstance3D = e[0]
		var mm: MultiMesh = mmi.multimesh
		inst += mm.instance_count
		var wk: String = "%s|%d" % [String(mmi.get_meta("sit_key", "")), int(mmi.get_meta("look", -9))]
		var w: Array = per_look.get(wk, [-1, -1])
		var mesh: Mesh = mm.mesh
		if mm.instance_count != int(w[0]) or int(e[1]) != int(w[1]) or mesh.get_surface_count() < 1 or mesh.get_surface_count() > 3 \
				or mesh.surface_get_material(0) != SeatedPeople.flat_material() or mmi.get_child_count() != 0 \
				or mmi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or not is_equal_approx(mmi.visibility_range_end, SeatedPeople.VIS_M):
			bad_node += 1
			if bad_node <= 3:
				print("  seated node ", mmi.name, ": ", mm.instance_count, " people (want ", w, "), ", mesh.get_surface_count(), " surfaces")
	_check(layer.sit_nodes.size() == per_look.size() and inst == n, "one seated MultiMesh per look per cell (%d of %d), every person in one (%d of %d)" % [layer.sit_nodes.size(), per_look.size(), inst, n])
	_check(bad_node == 0, "seated MultiMeshes: base first, the flat surface first then the face (and floral), no collision, no shadow, shown to %d m (%d bad)" % [int(SeatedPeople.VIS_M), bad_node])
	var lift_bad: Array = []
	for st: int in range(2):   # the layer's own style, then the other one
		if st == 1:
			CharacterBuilder.ps2 = not CharacterBuilder.ps2
		for k: int in range(-1, SeatedPeople.LOOKS.size()):
			var lk: Array = SeatedPeople.prepare(k)
			var mesh: ArrayMesh = lk[0]
			var lo: float = INF
			for si: int in range(mesh.get_surface_count()):
				for v: Vector3 in mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
					lo = minf(lo, ((lk[1] as Transform3D) * v).y)
			# a stool sitter's soles on the ground; the sleeper's on the bike's floor, above the ground
			var ok: bool = absf(lo) < 0.01 if k != SeatedPeople.SLEEPER else (lo > 0.05 and lo < 0.6)
			var want_sc: int = 3 if String(SeatedPeople.ident(k)["preset"]) == "co_do_bo" else 2
			if not ok or mesh.get_surface_count() != want_sc or mesh.surface_get_material(0) != SeatedPeople.flat_material():
				lift_bad.append("style %d look %d: soles %.3f, %d surfaces" % [st, k, lo, mesh.get_surface_count()])
		if st == 1:
			CharacterBuilder.ps2 = not CharacterBuilder.ps2
	_check(lift_bad.is_empty(), "each seated look in both styles: the flat surface, the face (and the floral cloth), soles on the ground (the sleeper's on the bike) %s" % str(lift_bad))
	# one look baked cold (a commit step of its own in game): within a frame budget of its own
	CrowdImpostors._bake_cache.clear()
	SeatedPeople._looks.clear()
	var t0: int = Time.get_ticks_usec()
	SeatedPeople.prepare(0)
	var prep_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	print("  seated look cold prepare %.1f ms" % prep_ms)
	_check(prep_ms < 40.0, "one seated look bakes and flattens cold in %.1f ms (< 40)" % prep_ms)


## Wave 10 task 9: the market's three food trucks with every corner, end and side 0.5 m clear of a carriageway.
func _trucks_ok(layer: StreetLayer) -> void:
	var at: String = String(layer.stats.get("market_truck_at", ""))
	var worst: float = INF
	var n: int = 0
	for e: String in at.split("; ", false):
		var xz: PackedStringArray = e.split(" ")
		var p := Vector2(float(xz[0]), float(xz[1]))
		n += 1
		for t: Vector2 in StreetLayer.truck_points(p):
			var m: float = 0.0
			while m < 3.0 and not MapBuilder._near_carriageway(t, m + 0.05):
				m += 0.05
			worst = minf(worst, m)
	print("  market trucks at %s: the nearest footprint point %.2f m from a carriageway" % [at, worst])
	_check(n == int(layer.stats.get("market_trucks", -1)) and n == 3 and worst >= 0.45, "three market trucks, every footprint point 0.5 m off the kerb (%d, %.2f m)" % [n, worst])


## Wave 10 task 7: finisher_spots() reads the live layer: the bánh mì cart found at its spot; one of each kind found where
## it was placed; every entry a known kind with its prop mesh, within r, nearest first; none in the BE6 disc; nothing at
## r 0; the café sets with people on them and the courier's bike left out; phố thưa only the base instances.
func _finishers_ok(layer: StreetLayer) -> void:
	StreetLayer.set_density("đông")
	var bm: PackedStringArray = String(layer.stats.get("nx_banhmi_at", "0 0")).split(" ")
	var bp := Vector2(float(bm[0]), float(bm[1]))
	var near: Array[Dictionary] = StreetLayer.finisher_spots(bp, 3.0)
	_check(not near.is_empty() and String(near[0]["kind"]) == "cart" and _flat_d((near[0]["xform"] as Transform3D).origin, bp) < 0.6,
		"finisher_spots: the bánh mì cart first at its spot (%s)" % str(near.map(func(f: Dictionary) -> String: return String(f["kind"]))))
	var meshes: Array = []
	for k: String in StreetLayer.FINISHER_KINDS.keys():
		meshes.append(StreetLayer._prop_mesh(k))
	var missing: Array = []
	for k: String in StreetLayer.FINISHER_KINDS.keys():
		var found_kind: bool = false
		var tried: int = 0
		for e: Array in layer.placed:
			if String(e[1]) != k or tried >= 6:
				continue
			tried += 1
			for f: Dictionary in StreetLayer.finisher_spots(e[0], 1.5):
				if String(f["kind"]) == String(StreetLayer.FINISHER_KINDS[k]) and _flat_d((f["xform"] as Transform3D).origin, e[0]) < 0.05:
					found_kind = true
			if found_kind:
				break
		if not found_kind:
			missing.append(k)
	_check(missing.is_empty(), "finisher_spots finds each kind where it was placed (missing %s)" % str(missing))
	var centre: Vector2 = layer.placed[int(layer.placed.size() / 2.0)][0]
	var t0: int = Time.get_ticks_usec()
	var wide: Array[Dictionary] = StreetLayer.finisher_spots(centre, 250.0)
	var wide_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	var bad: int = 0
	var last: float = -1.0
	for f: Dictionary in wide:
		var d: float = _flat_d((f["xform"] as Transform3D).origin, centre)
		if not (String(f["kind"]) in ["bin", "cart", "stools", "bike"]) or not (f["mesh"] in meshes) or d > 250.0 or d < last - 0.001:
			bad += 1
		last = d
	_check(wide.size() > 20 and bad == 0, "finisher_spots: known kinds with their prop mesh, within r, nearest first (%d of %d bad)" % [bad, wide.size()])
	var be6: Vector3 = BE6Site.center()
	_check(StreetLayer.finisher_spots(Vector2(be6.x, be6.z), 50.0).is_empty(), "no finisher spot in the BE6 disc")
	_check(StreetLayer.finisher_spots(centre, 0.0).is_empty(), "finisher_spots at r 0: nothing")
	var taken: int = 0
	for key: String in layer._sit.keys():
		for it: Array in layer._sit[key]:
			var o: Vector3 = (it[1] as Transform3D).origin
			for f: Dictionary in StreetLayer.finisher_spots(Vector2(o.x, o.z), 1.0):
				var fo: Vector3 = (f["xform"] as Transform3D).origin
				if (String(f["kind"]) == "stools" and _flat_d(fo, Vector2(o.x, o.z)) < 0.8 and (StreetLayer._prop_mesh("set") == f["mesh"])) \
						or (String(f["kind"]) == "bike" and int(it[0]) == SeatedPeople.SLEEPER and _flat_d(fo, Vector2(o.x, o.z)) < 0.1):
					taken += 1
	_check(taken == 0, "finisher_spots leaves out the café sets with people and the courier's bike (%d found)" % taken)
	StreetLayer.set_density("thưa")
	var thin: Array[Dictionary] = StreetLayer.finisher_spots(centre, 250.0)
	StreetLayer.set_density("đông")
	_check(thin.size() < wide.size() and thin.size() > 0, "phố thưa: fewer finisher spots (%d of %d)" % [thin.size(), wide.size()])
	var per_kind: Dictionary = {}
	for f: Dictionary in wide:
		per_kind[f["kind"]] = int(per_kind.get(f["kind"], 0)) + 1
	print("  finisher spots: 250 m around %s: %s (%.2f ms), phố thưa %d" % [str(centre), str(per_kind), wide_ms, thin.size()])


static func _flat_d(a: Vector3, b: Vector2) -> float:
	return Vector2(a.x - b.x, a.z - b.y).length()


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_street_layer")
	var md: MapData = MapData.load_default()
	if not _check(md != null, "map data loads"):
		_finish(null)
		return
	var hard_in: Array = StreetLayer.keepouts(md)
	hard_in.append_array(FAKE_HARD)
	var layer: StreetLayer = StreetLayer.build(md, [], hard_in)
	var be6: Vector3 = BE6Site.center()
	hard = [[Vector2(be6.x, be6.z), 60.0]]
	hard.append_array(hard_in)
	print("  build_ms %.1f" % layer.build_ms)
	print("  stats ", layer.stats)
	var s: Dictionary = layer.stats
	_check(int(s.get("fronts", 0)) > 300, "fronts found (%d)" % int(s.get("fronts", 0)))
	# Wave 10 task 10: the density band of the spec, one ground set per 25 m of eligible frontage (free >= 1.4 m) on a
	# primary to tertiary road and one per 60 m on the others; the nx / nvt / lane zones are denser on purpose. Each front
	# rounds len / spacing up or down at random (unbiased, variance f (1 - f) of its fraction f), so the total is held to
	# 3 sigma of the summed variance.
	for bk: String in ["band25", "band60"]:
		var bm: float = float(s.get(bk + "_m", 0.0))
		var bn: int = int(s.get(bk + "_sets", 0))
		var nf: int = int(s.get(bk + "_fronts", 0))
		var want: float = 25.0 if bk == "band25" else 60.0
		var tol: float = 3.0 * sqrt(float(s.get(bk + "_var", 0.0))) + 1.0
		print("  %s: %d ground sets on %.2f km of eligible frontage (%d fronts), one per %.1f m (%.1f +- %.1f expected)" % [bk, bn, bm / 1000.0, nf, bm / float(maxi(bn, 1)), bm / want, tol])
		_check(bm > 500.0 and absf(float(bn) - bm / want) <= tol, "one ground set per %.0f m of eligible frontage (%d on %.2f km, %.1f +- %.1f)" % [want, bn, bm / 1000.0, bm / want, tol])
		# review S2: and what lands of it (a slot that placed at least one prop), thinned by the narrow fronts' empty slots
		# and the keep-clear refusals; the floor is BAND_PLACED_MIN of the planned slots
		var bp: int = int(s.get(bk + "_placed", 0))
		print("  %s: %d of the %d slots placed a prop (%.0f %%), one per %.1f m" % [bk, bp, bn, 100.0 * float(bp) / float(maxi(bn, 1)), bm / float(maxi(bp, 1))])
		_check(bp > 0 and float(bp) >= BAND_PLACED_MIN * float(bn), "at least %.0f %% of the %s slots place a prop (%d of %d)" % [BAND_PLACED_MIN * 100.0, bk, bp, bn])
	_check(int(s.get("boards", 0)) > 300, "signboards (%d)" % int(s.get("boards", 0)))
	_check(int(s.get("lightboxes", 0)) > 60, "lightboxes (%d)" % int(s.get("lightboxes", 0)))
	_check(int(s.get("awnings", 0)) > 60, "awnings (%d)" % int(s.get("awnings", 0)))
	_check(int(s.get("poles", 0)) > 60 and int(s.get("spans", 0)) > 50, "poles and spans (%d, %d)" % [int(s.get("poles", 0)), int(s.get("spans", 0))])
	_check(int(s.get("lots", 0)) > 20, "NVT infill lots (%d)" % int(s.get("lots", 0)))
	_check(int(s.get("market_stalls", 0)) == 60 and int(s.get("market_base", 0)) == 40, "night market 60 / 40 stalls")
	# brief item 5, the Nguyễn Xiển east side: 6 umbrella stalls (more than one north of the bridge), a bánh mì cart, the
	# kiosk with its stools, two lottery stands, the shipper's bike
	var nx_want: Dictionary = {"nx_stall": 6, "nx_cart": 1, "nx_kiosk": 1, "nx_lottery": 2, "nx_bike": 1}
	for k: String in nx_want.keys():
		_check(int(s.get(k, 0)) == int(nx_want[k]), "NX east %s: %d (brief %d)" % [k, int(s.get(k, 0)), int(nx_want[k])])
	_check(int(s.get("nx_north_stalls", 0)) >= 2, "NX east stalls north of the bridge (%d)" % int(s.get("nx_north_stalls", 0)))
	_check(int(s.get("nx_kiosk_stools", 0)) >= 2, "plastic stools at the kiosk (%d)" % int(s.get("nx_kiosk_stools", 0)))
	_check(not s.has("nx_dropped"), "no NX east item dropped for want of room")
	_check(int(s.get("colliders", 0)) <= StreetLayer.MAX_COLLIDERS and int(s.get("colliders", 0)) > 10, "colliders within the cap (%d)" % int(s.get("colliders", 0)))
	_check(int(s.get("corners", 0)) >= 3, "NVT junction corners (%d)" % int(s.get("corners", 0)))
	# ground props, independent of the builder: every instance's real footprint (its prop mesh box under the transform
	# handed to the MultiMesh: corners and centre; a headless MultiMesh does not keep its transforms) off every carriageway (MapBuilder's road index, margin 0), outside every map building
	# polygon (all of md.buildings, not the layer's scope-filtered index), out of water, out of every keep-clear disc
	var cine: PackedVector2Array = NightRoads.cine_clear_points()
	_keep_discs(md, cine)
	_index_buildings(md)
	var bad_road: int = 0
	var bad_bld: int = 0
	var bad_water: int = 0
	var bad_keep: int = 0
	var bad_plot: int = 0
	var plot_v: Variant = md.landmark("campus_plot")
	plot = MapBuilder._open(MapData.poly(plot_v)) if plot_v is Array else PackedVector2Array()
	_check(plot.size() >= 3, "the FPT campus plot is in the data")
	# Wave 10 brief item 3, the SV13.6 / 13.8 items: the coconut stall on the north side of NVT "200", two rusty sheds
	# and big trees on its south side, the hot-pot restaurant at "312" with its big tree, the white sunburst gate on the
	# north-east side of "173 Hàng Tre"; each near its Street View spot and on its side of the road (read from the map
	# data, not from the layer)
	_check(not s.has("sv_skipped"), "no SV item skipped (%s)" % str(s.get("sv_skipped", "")))
	# Wave 10 brief item 4 (the 14.6 details): AC units on the upper floors, trà đá racks (with the wifi card) at about a
	# quarter of the stool sets, the nước mía and cá viên chiên carts beside the bánh mì cart
	_check(int(s.get("ac_units", 0)) > 200, "AC units on the upper floors (%d)" % int(s.get("ac_units", 0)))
	var racks: int = int(s.get("tra_da", 0))
	_check(racks >= 20 and racks * 2 <= int(s.get("set", 0)), "trà đá racks at about a quarter of the stool sets (%d racks, %d sets)" % [racks, int(s.get("set", 0))])
	_check(int(s.get("nx_cart_mia", 0)) == 1 and int(s.get("nx_cart_cv", 0)) == 1, "the nước mía and cá viên carts beside the bánh mì cart")
	_sitters_ok(layer)
	_finishers_ok(layer)
	_trucks_ok(layer)
	var sv_want: Dictionary = {"sv_coconut": 1, "sv_shed": 2, "sv_hotpot": 1, "sv_gate": 1, "sv_hotpot_tree": 1}
	for k: String in sv_want.keys():
		_check(int(s.get(k, 0)) == int(sv_want[k]), "SV item %s: %d (want %d)" % [k, int(s.get(k, 0)), int(sv_want[k])])
	_check(int(s.get("sv_tree", 0)) >= 4, "big shade trees at 200 and 312 (%d)" % int(s.get("sv_tree", 0)))
	print("  sv_items ", layer.sv_items)
	var sv_bad: Array = []
	for e: Array in layer.sv_items:
		var kind: String = e[0]
		var p: Vector2 = e[1]
		var ok: bool = true
		match kind:
			"coconut":
				ok = p.distance_to(StreetLayer.SV_200) < 20.0 and _road_side(md, StreetLayer.NVT_NAME, 0, p).dot(Vector2(0.0, -1.0)) > 0.5
			"shed":
				ok = p.distance_to(StreetLayer.SV_200) < 30.0 and _road_side(md, StreetLayer.NVT_NAME, 0, p).dot(Vector2(0.0, 1.0)) > 0.5
			"hotpot":
				ok = p.distance_to(StreetLayer.SV_312) < 25.0
			"gate":
				ok = p.distance_to(StreetLayer.SV_GATE) < 15.0 and _road_side(md, "", StreetLayer.HANG_TRE_ID, p).dot(Vector2(0.7, -0.7)) > 0.5
			"tree":
				ok = p.distance_to(StreetLayer.SV_200) < 40.0 or p.distance_to(StreetLayer.SV_312) < 40.0
		if _in_hard(p) or _in_plot(p) or _in_keep(p):
			ok = false
		if not ok:
			sv_bad.append("%s at %s" % [kind, p])
	_check(sv_bad.is_empty(), "every SV item near its spot, on its side, out of the keep-clear and hard discs %s" % str(sv_bad))
	var n_inst: int = 0
	for key: String in layer._ground.keys():
		var ge: Array = layer._ground[key]
		var bb: AABB = StreetLayer._prop_mesh(key.get_slice("|", 0)).get_aabb()
		var lo: Vector3 = bb.position + Vector3(0.05, 0.0, 0.05)
		var hi: Vector3 = bb.end - Vector3(0.05, 0.0, 0.05)
		for xf: Transform3D in (ge[0] as Array) + (ge[2] as Array):
			n_inst += 1
			var pts: Array = []
			for lp: Vector3 in [Vector3(lo.x, 0.0, lo.z), Vector3(hi.x, 0.0, lo.z), Vector3(lo.x, 0.0, hi.z), Vector3(hi.x, 0.0, hi.z), Vector3((lo.x + hi.x) * 0.5, 0.0, (lo.z + hi.z) * 0.5)]:
				var w: Vector3 = xf * lp
				pts.append(Vector2(w.x, w.z))
			var road: bool = false
			var bld: int = 0
			var kc: bool = false
			for q: Vector2 in pts:
				road = road or MapBuilder._near_carriageway(q, 0.0)
				if bld == 0:
					bld = _building_at(q)
				kc = kc or _in_keep(q)
			if road:
				bad_road += 1
				if bad_road <= 5:
					print("  prop on a carriageway: ", key, " at ", pts[4])
			if bld != 0:
				bad_bld += 1
				if bad_bld <= 5:
					print("  prop in building ", bld, ": ", key, " at ", pts[4])
			if MapBuilder._in_water(pts[4]):
				bad_water += 1
			if kc:
				bad_keep += 1
				if bad_keep <= 5:
					print("  prop in a keep-clear disc: ", key, " at ", pts[4])
			if _in_plot(pts[4]):
				bad_plot += 1
	_check(n_inst > 400 and n_inst == layer.placed.size(), "ground props placed (%d instances, %d placed)" % [n_inst, layer.placed.size()])
	_check(bad_road == 0, "no ground prop footprint on a carriageway (%d)" % bad_road)
	_check(bad_bld == 0, "no ground prop footprint in a map building (%d)" % bad_bld)
	_check(bad_water == 0, "no ground prop in water (%d)" % bad_water)
	_check(bad_keep == 0, "no ground prop footprint in a keep-clear or hard disc (BE6 site, keepout(), fakes) (%d)" % bad_keep)
	_check(bad_plot == 0, "no ground prop in the FPT campus plot (%d)" % bad_plot)
	# colliders, independent of the builder: every box footprint (0.5 m grid of the real shape) off every carriageway
	# (MapBuilder's road index at margin 0) and outside every keep-clear disc of the data
	var col_road: int = 0
	var col_keep: int = 0
	var n_boxes: int = 0
	for bname: String in ["StreetCols", "Infill/InfillCols"]:
		var body: Node = layer.get_node_or_null(bname)
		if not _check(body != null, "%s exists" % bname):
			continue
		for cs: Node in body.get_children():
			var shape := cs as CollisionShape3D
			var box := shape.shape as BoxShape3D
			n_boxes += 1
			var road: bool = false
			var kc: bool = false
			for q: Vector2 in _box_points(shape.transform, box.size):
				road = road or MapBuilder._near_carriageway(q, 0.0)
				kc = kc or _in_keep(q)
			if road:
				col_road += 1
				print("  collider on a carriageway at ", shape.transform.origin, " size ", box.size)
			if kc:
				col_keep += 1
				print("  collider in a keep-clear disc at ", shape.transform.origin, " size ", box.size)
	_check(n_boxes > 20 and col_road == 0, "no collider box touches a carriageway (%d of %d)" % [col_road, n_boxes])
	_check(col_keep == 0, "no collider box in a keep-clear disc (%d of %d)" % [col_keep, n_boxes])
	# every mesh vertex of the layer (cells, infill, market) clear of the cinematic stages; no low (< 2.4 m) overhead
	# triangle 0.3 m inside a carriageway (you would ride through it)
	var near_cine: int = 0
	var in_hard_v: int = 0
	var in_plot_v: int = 0
	var low_on_road: int = 0
	var meshes: Array = []
	_collect(layer, meshes)
	for n: Node in meshes:
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var xf: Transform3D = _world_xf(mi, layer)
			for si: int in range(mi.mesh.get_surface_count()):
				var v: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
				var idx: PackedInt32Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_INDEX] if mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				for i: int in range(v.size()):
					var w: Vector3 = xf * v[i]
					var wq := Vector2(w.x, w.z)
					for c: Vector2 in cine:
						if wq.distance_to(c) < 45.0:
							near_cine += 1
					if _in_hard(wq):
						in_hard_v += 1
						if in_hard_v <= 3:
							print("  vertex in a hard disc: ", n.name, " ", w)
					if _in_plot(wq):
						in_plot_v += 1
				if n.name.begins_with("Cell_") and idx.is_empty():
					for i: int in range(0, v.size() - 2, 3):
						var ct: Vector3 = xf * ((v[i] + v[i + 1] + v[i + 2]) / 3.0)
						if ct.y < 2.4 and MapBuilder._near_carriageway(Vector2(ct.x, ct.z), -0.3):
							low_on_road += 1
							if low_on_road <= 5:
								print("  low triangle on a carriageway at ", ct)
	_check(low_on_road == 0, "no low overhead triangle on a carriageway (%d)" % low_on_road)
	# POI sign labels: 45 m from every stage; the post-mounted boards (label below 3 m) off the carriageways and outside
	# every map building
	var lab_cine: int = 0
	var lab_hard: int = 0
	var post_bad: int = 0
	var posts: int = 0
	for n: Node in meshes:
		if n is Label3D:
			var lp: Vector3 = (n as Label3D).position
			var q := Vector2(lp.x, lp.z)
			for c: Vector2 in cine:
				if q.distance_to(c) < 45.0:
					lab_cine += 1
			if _in_hard(q) or _in_plot(q):
				lab_hard += 1
			if lp.y < 3.0:
				posts += 1
				var bad: bool = MapBuilder._near_carriageway(q, 0.3) or _building_at(q) != 0
				if bad:
					post_bad += 1
					print("  post-mounted POI board on a road or in a building: ", (n as Label3D).text, " ", q)
	_check(lab_cine == 0, "no POI label within 45 m of a cinematic stage (%d)" % lab_cine)
	_check(post_bad == 0, "post-mounted POI boards on clear ground (%d of %d)" % [post_bad, posts])
	_check(near_cine == 0, "no overhead vertex within 45 m of a cinematic stage (%d)" % near_cine)
	_check(in_hard_v == 0, "no mesh vertex in a hard disc (BE6 site, keepout(), fakes) (%d)" % in_hard_v)
	_check(in_plot_v == 0, "no mesh vertex in the FPT campus plot (%d)" % in_plot_v)
	_check(lab_hard == 0, "no POI label in a hard disc or the campus plot (%d)" % lab_hard)
	# visibility ranges
	var no_range: int = 0
	var n_geo: int = 0
	for n: Node in meshes:
		if n is GeometryInstance3D:
			n_geo += 1
			var gi := n as GeometryInstance3D
			if gi.visibility_range_end <= 0.0 or gi.visibility_range_end > 300.0:   # brief: visibility 300 m
				no_range += 1
	_check(n_geo > 20 and no_range == 0, "every mesh has a visibility range (%d of %d without)" % [no_range, n_geo])
	# density sets
	StreetLayer.set_density("đông")
	var dense: int = layer.visible_ground_count()
	var bulbs_dense: int = _visible_bulb_verts(layer)
	StreetLayer.set_density("thưa")
	var thin: int = layer.visible_ground_count()
	var share: float = float(thin) / float(maxi(dense, 1))
	_check(share >= 0.45 and share <= 0.75, "phố thưa shows %d of %d ground props (%.2f)" % [thin, dense, share])
	var sit_bad: int = 0
	var sit_hidden: int = 0
	for e: Array in layer.sit_nodes:
		var mm: MultiMesh = (e[0] as MultiMeshInstance3D).multimesh
		if mm.visible_instance_count != int(e[1]):
			sit_bad += 1
		sit_hidden += mm.instance_count - int(e[1])
	_check(sit_bad == 0 and sit_hidden > 0, "phố thưa hides the seated people of the extra sets only (%d hidden, %d wrong)" % [sit_hidden, sit_bad])
	_check(layer.market_extra != null and not layer.market_extra.visible, "phố thưa hides the market extras")
	# in phố thưa every string light still shown hangs over a stall still shown (within 2.5 m of its geometry)
	var stall_cells: Dictionary = {}
	var bulb_pts: Array = []
	var mk: Array = []
	_collect(layer.market, mk)
	for n: Node in mk:
		if n is MeshInstance3D and _shown(n, layer.market):
			var v: PackedVector3Array = (n as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for w: Vector3 in v:
				if n.name.contains("Bulbs"):
					bulb_pts.append(Vector2(w.x, w.z))
				elif w.y < 2.0:
					stall_cells[Vector2i(floori(w.x), floori(w.z))] = true
	var floating: int = 0
	for q: Vector2 in bulb_pts:
		var ok: bool = false
		for dx: int in range(-3, 4):
			for dz: int in range(-3, 4):
				if stall_cells.has(Vector2i(floori(q.x) + dx, floori(q.y) + dz)):
					ok = true
		if not ok:
			floating += 1
	_check(bulb_pts.size() > 0 and floating == 0, "phố thưa: no string light without its stall (%d of %d bulb vertices)" % [floating, bulb_pts.size()])
	# and the lights thin with the stalls: one string per stall or truck shown
	var units: int = int(s.get("market_stalls", 0)) + int(s.get("market_trucks", 0))
	var units_thin: int = int(s.get("market_base", 0)) + int(s.get("market_trucks", 0))
	_check(bulb_pts.size() * units == bulbs_dense * units_thin, "phố thưa shows the string lights of %d of %d stalls (%d of %d bulb vertices)" % [units_thin, units, bulb_pts.size(), bulbs_dense])
	StreetLayer.set_density("đông")
	_check(layer.market_extra.visible, "phố đông shows the market extras")
	_check(not StreetLayer.set_density("x"), "unknown density set refused")
	# the LookSwitch row ([Shift+F10]): pick "street" reaches the live layer, never saved headless
	_check(LookSwitch.pick("street", "thưa", false) and StreetLayer.density_set == "thưa" and not layer.market_extra.visible, "LookSwitch picks phố thưa")
	_check(LookSwitch.describe("street") == "LOOK · phố thưa · bớt quán xá", "street label: %s" % LookSwitch.describe("street"))
	_check(not LookSwitch.pick("street", "x", false), "LookSwitch refuses an unknown street set")
	_check(LookSwitch.pick("street", "đông", false) and layer.market_extra.visible, "LookSwitch picks phố đông")
	_check(LookSwitch.has_row("street") and String((LookSwitch._rows["street"] as Dictionary)["default"]) == StreetLayer.DENSITY_DEFAULT, "the street row is a LookSwitch row (add_row from StreetLayer), same default")
	var row_sets: Dictionary = (LookSwitch._rows["street"] as Dictionary)["sets"]
	_check(row_sets.keys() == StreetLayer.DENSITY_SETS.keys(), "the look row lists the density sets")
	# [Shift+F10] until [F10] drives the street row, then [F10] cycles the density (the key node's own cycle)
	LookSwitch.drive = LookSwitch.DRIVE_AUTO
	var guard: int = 0
	while LookSwitch.drive != "street" and guard < 10:
		LookSwitch.next_drive()
		guard += 1
	var ls := LookSwitch.new()
	ls.cycle()
	_check(StreetLayer.density_set == "thưa" and not layer.market_extra.visible, "[Shift+F10] to the street row, then [F10] thins the street")
	ls.cycle()
	_check(StreetLayer.density_set == "đông" and layer.market_extra.visible, "[F10] again: phố đông")
	ls.free()
	LookSwitch.drive = LookSwitch.DRIVE_AUTO
	# Wave 10: the sign energy follows every night set ([F10] on the night row), through the street row's apply_fn
	var night0: String = LookSwitch.night_set
	var atlas: StandardMaterial3D = StreetLayer.atlas_material()
	for nid: String in LookSwitch.NIGHT_SETS.keys():
		LookSwitch.pick("night", nid, false)
		var want: float = float((LookSwitch.NIGHT_SETS[nid] as Dictionary)["signs"])
		_check(is_equal_approx(ViceStyle.sign_energy, want) and is_equal_approx(atlas.emission_energy_multiplier, ViceStyle.sign_energy),
			"night set %s: the sign atlas at the sign energy (%.2f, want %.2f)" % [nid, atlas.emission_energy_multiplier, want])
		_check(StreetLayer._bulb_mat != null and is_equal_approx(StreetLayer._bulb_mat.emission_energy_multiplier, StreetLayer.BULB_K * want),
			"night set %s: the market bulbs follow (%.2f)" % [nid, StreetLayer._bulb_mat.emission_energy_multiplier if StreetLayer._bulb_mat else -1.0])
	LookSwitch.pick("night", night0, false)
	_check(layer.market != null and layer.market.is_in_group(&"vice_neon") and not layer.market.visible, "the market is night only (vice_neon, hidden)")
	# POIs
	var owned: int = 0
	var owned_faked: int = 0   # owned by owns_poi but inside a fake hard disc (+ the board reach): the layer signs it not
	var wrong: int = 0
	for p: Dictionary in md.pois():
		if StreetLayer.owns_poi(p, md):
			owned += 1
			if StreetLayer._in_discs(Vector2(float(p.get("x", 0.0)), float(p.get("z", 0.0))), FAKE_HARD, StreetLayer.POI_FRONT_M + 3.0):
				owned_faked += 1
			if not StreetLayer.SHOP_KINDS.has(str(p.get("kind", ""))):
				wrong += 1
		elif str(p.get("kind", "")) == "bus_stop" and StreetLayer.owns_poi(p, md):
			wrong += 1
	_check(owned >= 10 and wrong == 0, "owned POIs are shops in scope (%d owned)" % owned)
	_check(int(s.get("poi_signs", 0)) == owned - owned_faked, "one sign per owned POI (%d signs, %d owned, %d inside a fake disc)" % [int(s.get("poi_signs", 0)), owned, owned_faked])
	var be6_poi: int = 0
	for p: Dictionary in md.pois():
		if StreetLayer.owns_poi(p, md) and Vector2(float(p.get("x", 0.0)), float(p.get("z", 0.0))).distance_to(hard[0][0]) < 60.0 + StreetLayer.POI_FRONT_M + 3.0:
			be6_poi += 1
	_check(be6_poi == 0, "no POI near the BE6 site disc is owned (its floating label stays; home's) (%d)" % be6_poi)
	_check(not StreetLayer.owns_poi({"kind": "university", "x": 0.0, "z": 0.0, "display": "x"}, md), "a university is never owned")
	# scope
	_check(StreetLayer.in_scope(Vector2(3910.0, -409.0), md), "VGP centre in scope")
	_check(StreetLayer.in_scope(Vector2(2034.0, -155.0), md), "NVT junction in scope")
	_check(not StreetLayer.in_scope(Vector2(-2000.0, 2000.0), md), "far away out of scope")
	# Wave 10: every primary, tertiary and residential way (points on the way's centre line, from the map data)
	var wide: Dictionary = {"Đường D1 (campus ring)": Vector2(-483.0, -334.0), "Đường D2": Vector2(27.0, 386.0),
		"Phước Thiện": Vector2(3728.0, -738.0), "Đường Nguyễn Văn Thạnh (corridor side street)": Vector2(1936.0, -249.0),
		"Đường N3 (campus residential)": Vector2(296.0, -187.0), "Đường Số 17": Vector2(1400.0, -73.0)}
	for nm: String in wide.keys():
		_check(StreetLayer.in_scope(wide[nm], md), "%s in scope" % nm)
	var plot_c: Vector2 = Vector2.ZERO
	for q: Vector2 in plot:
		plot_c += q / float(plot.size())
	_check(plot.size() < 3 or not StreetLayer.in_scope(plot_c, md), "the FPT campus plot is out of scope")
	# atlas tables
	var tab_ok: bool = true
	for t: Array in [StreetLayer.WORDS_NX, StreetLayer.WORDS_NVT, StreetLayer.WORDS_VGP]:
		for e: Array in t:
			if int(e[0]) < 0 or int(e[0]) >= StreetLayer.BOARDS or int(e[1]) >= StreetLayer.BOARDS or int(e[3]) < 0 or int(e[3]) >= StreetLayer.LIGHTBOXES:
				tab_ok = false
	_check(tab_ok, "sign tables inside the atlas")
	var rect_ok: bool = true
	for r: Rect2 in [StreetLayer.R_STENCIL_P, StreetLayer.R_CART_MIA, StreetLayer.R_CART_CV, StreetLayer.R_GATE,
			StreetLayer.R_COCONUT, StreetLayer.R_WIFI, StreetLayer.R_AC, StreetLayer.R_HOTPOT, StreetLayer._nat(7)]:
		var px: Rect2 = r if r.size.x > 1.0 else Rect2(r.position * StreetLayer.ATLAS_PX, r.size * StreetLayer.ATLAS_PX)
		if px.position.x < 0.0 or px.position.y < 1024.0 or px.end.x > StreetLayer.ATLAS_PX.x or px.end.y > StreetLayer.ATLAS_PX.y:
			rect_ok = false
	_check(rect_ok, "the Wave 10 cells inside the new atlas strip (y 1024 .. 1280)")
	var tex: Texture2D = StreetLayer.atlas_material().albedo_texture
	_check(tex != null and tex.get_width() == 2048 and tex.get_height() == 1280, "atlas loads 2048 x 1280")
	# texture memory: S3TC where the compressor exists (both atlases about 2.8 MB), else the RGBA8 fallback (about 14 MB)
	var img := Image.load_from_file("res://assets/textures/street_signs.png")
	StreetLayer.compress_image(img)
	print("  atlas format %d compressed %s, both atlases %.2f MB" % [img.get_format(), str(img.is_compressed()), float(StreetLayer._atlas_bytes) / 1048576.0])
	_check(img.has_mipmaps() and img.get_width() == 2048, "compress_image keeps the size and makes mipmaps")
	_check(not img.is_compressed() or StreetLayer._atlas_bytes < 4 * 1048576, "compressed atlases under 4 MB (%d bytes)" % StreetLayer._atlas_bytes)
	_check(StreetLayer.atlas_material().has_meta("vice_soft_emitter") and not StreetLayer.atlas_material().emission_enabled, "atlas is a soft emitter, off by day")
	layer.free()
	# Wave 10 task 9: a layer freed while its worker builds (leaving the scene during the build) waits a few ms in
	# PREDELETE (the abort flag, checked between phases, buildings, fronts, streets and cells), not the rest of the build.
	# queue_free is the game's path (free() refuses an object a worker is inside); it goes at the end of the first frame,
	# about 0.6 s into a build of 1.6 s or more, and the wait is read back in _process.
	var doomed: StreetLayer = StreetLayer.attach(null) as StreetLayer
	OS.delay_msec(600)
	StreetLayer.predelete_wait_ms = -1.0
	doomed.queue_free()
	# the attach path: the data on a worker, the commit sliced over frames from the layer's own _process (then off)
	sliced = StreetLayer.attach(null) as StreetLayer
	root.add_child(sliced)


var sliced: StreetLayer = null
var frames: int = 0


func _process(_delta: float) -> bool:
	if sliced == null:
		return false
	frames += 1
	if not sliced.is_built() and frames < 3000:
		return false
	var st: Dictionary = sliced.stats
	var wait_ms: float = StreetLayer.predelete_wait_ms
	print("  freed about 600 ms into its worker build: PREDELETE waited %.1f ms" % wait_ms)
	_check(wait_ms >= 0.0 and wait_ms < 60.0, "a layer freed mid-build waits under 60 ms for its worker (%.1f ms)" % wait_ms)
	print("  attach: build_ms %s main_ms %s commit_frames %s commit_worst_ms %s" % [st.get("build_ms"), st.get("main_ms"), st.get("commit_frames"), st.get("commit_worst_ms")])
	_check(sliced.is_built(), "attach builds the layer")
	_check(int(st.get("commit_frames", 0)) > 3, "the commit is sliced over frames (%d)" % int(st.get("commit_frames", 0)))
	_check(float(st.get("commit_worst_ms", 99.0)) < 16.0, "no commit frame over 16 ms headless (worst %.2f ms, target 8)" % float(st.get("commit_worst_ms", 99.0)))
	_check(not sliced.is_processing(), "the layer stops processing once committed")
	_check(sliced.get_node_or_null("StreetCols") != null and sliced.get_node("Overhead").get_child_count() == int(st.get("cells", -1)), "every cell committed")
	_finish(sliced)
	sliced = null
	return true


## True when n and every parent below `top` are visible (the market itself is night only, so it is not asked).
func _shown(n: Node, top: Node) -> bool:
	var q: Node = n
	while q != null and q != top:
		if q is Node3D and not (q as Node3D).visible:
			return false
		q = q.get_parent()
	return true


## Vertices of the market's string lights shown now.
func _visible_bulb_verts(layer: StreetLayer) -> int:
	var mk: Array = []
	_collect(layer.market, mk)
	var n: int = 0
	for m: Node in mk:
		if m is MeshInstance3D and m.name.contains("Bulbs") and _shown(m, layer.market):
			n += ((m as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return n


var bld_polys: Array = []          # [Rect2, PackedVector2Array, int id]
var bld_hash: Dictionary = {}      # Vector2i (32 m) -> Array[int]


## Every map building as MapBuilder builds its walls, hashed by 32 m cell: OSM outlines as stored, Microsoft footprints
## as MapBuilder.msft_footprints clips them (off the roads and footways; the raw outline reaches over the pavement).
func _index_buildings(md: MapData) -> void:
	var msft_regions: Dictionary = {}
	for b: Dictionary in md.buildings():
		if MapBuilder.is_msft(b):
			msft_regions[str(b.get("region", ""))] = true
			continue
		_add_bld(MapBuilder._open(MapData.poly(b.get("outer", []))), int(b.get("id", 0)))
	for region: String in msft_regions.keys():
		for e: Array in MapBuilder.msft_footprints(md, region):
			for piece: PackedVector2Array in e[1]:
				_add_bld(piece, int((e[0] as Dictionary).get("id", 0)))


func _add_bld(o: PackedVector2Array, id: int) -> void:
	if o.size() < 3:
		return
	var bb: Rect2 = MapBuilder._bbox(o)
	var i: int = bld_polys.size()
	bld_polys.append([bb.grow(0.01), o, id])
	for gx: int in range(floori(bb.position.x / 32.0), floori(bb.end.x / 32.0) + 1):
		for gy: int in range(floori(bb.position.y / 32.0), floori(bb.end.y / 32.0) + 1):
			var k := Vector2i(gx, gy)
			if not bld_hash.has(k):
				bld_hash[k] = []
			(bld_hash[k] as Array).append(i)


## The id of the map building whose polygon holds q, 0 for none.
func _building_at(q: Vector2) -> int:
	for i: int in bld_hash.get(Vector2i(floori(q.x / 32.0), floori(q.y / 32.0)), []):
		if (bld_polys[i][0] as Rect2).has_point(q) and Geometry2D.is_point_in_polygon(q, bld_polys[i][1]):
			return int(bld_polys[i][2])
	return 0


## The keep-clear discs of the data: the baked cinematic stages 45 m, bus stops 8 m, the spawn 30 m, the side-activity
## starts 8 m.
func _keep_discs(md: MapData, cine: PackedVector2Array) -> void:
	keep.clear()
	for c: Vector2 in cine:
		keep.append([c, 45.0])
	for p: Dictionary in md.pois():
		if str(p.get("kind", "")) == "bus_stop":
			keep.append([Vector2(float(p.get("x", 0.0)), float(p.get("z", 0.0))), 8.0])
	var sp: Transform3D = md.spawn_transform()
	keep.append([Vector2(sp.origin.x, sp.origin.z), 30.0])
	for s: Dictionary in StorySideActivities.spots():
		var at: Variant = s.get("at")
		if at is Vector3:
			keep.append([Vector2((at as Vector3).x, (at as Vector3).z), 8.0])
	keep.append_array(hard)


var plot: PackedVector2Array = PackedVector2Array()


## Unit vector from the nearest point of the map road (named nm, or with the id) to p.
func _road_side(md: MapData, nm: String, id: int, p: Vector2) -> Vector2:
	var best: float = INF
	var out := Vector2.ZERO
	for r: Dictionary in md.roads():
		if (nm != "" and str(r.get("name", "")) != nm) or (id != 0 and int(r.get("id", 0)) != id):
			continue
		var pts: PackedVector2Array = MapData.poly(r.get("points", []))
		for i: int in range(pts.size() - 1):
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])
			if q.distance_to(p) < best:
				best = q.distance_to(p)
				out = (p - q).normalized()
	return out


func _in_hard(q: Vector2) -> bool:
	for e: Array in hard:
		if q.distance_to(e[0]) < float(e[1]):
			return true
	return false


func _in_plot(q: Vector2) -> bool:
	return plot.size() >= 3 and Geometry2D.is_point_in_polygon(q, plot)


func _in_keep(q: Vector2) -> bool:
	for e: Array in keep:
		if q.distance_to(e[0]) < float(e[1]):
			return true
	return false


## Footprint points of a box shape (local x and z, 0.5 m grid) in map coordinates.
func _box_points(xf: Transform3D, size: Vector3) -> Array:
	var out: Array = []
	var nx: int = maxi(2, ceili(size.x / 0.5))
	var nz: int = maxi(2, ceili(size.z / 0.5))
	for i: int in range(nx + 1):
		for k: int in range(nz + 1):
			var wp: Vector3 = xf * Vector3(size.x * (float(i) / float(nx) - 0.5), 0.0, size.z * (float(k) / float(nz) - 0.5))
			out.append(Vector2(wp.x, wp.z))
	return out


## A node's transform relative to the layer (the layer sits at the origin).
func _world_xf(n: Node3D, layer: Node3D) -> Transform3D:
	var xf: Transform3D = n.transform
	var p: Node = n.get_parent()
	while p != null and p != layer:
		if p is Node3D:
			xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


func _collect(n: Node, out: Array) -> void:
	out.append(n)
	for c: Node in n.get_children():
		_collect(c, out)


func _finish(layer: Node) -> void:
	if layer != null:
		layer.free()
	if fails.is_empty():
		print("SUCCESS test_street_layer")
	else:
		print("FAIL test_street_layer: ", fails.size())
	quit(0 if fails.is_empty() else 1)
