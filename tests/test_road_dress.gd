# File: res://tests/test_road_dress.gd
# Headless test for RoadDress (wave "phố thật", stream roads, plan docs/superpowers/plans/2026-11-19-rs-roads.md R5):
#   - attach(roam) builds once under a stand-in roam (a Node3D with `md`), nothing ticks (no _process / _physics_process);
#   - street trees: broadleaf and shade both exist, at most MAX_BROADLEAF_PER_REGION broadleaf per region, none on a
#     carriageway, within 12 m of a junction disc centre, inside a building or water, within 45 m of a cinematic stage
#     point, inside the campus plot, within 3 m of another tree; shade trees only on `shade` verges; deterministic (two
#     calls on a fresh cache give the same list); street trees are MultiMeshes per 160 m cell with no collider;
#   - medians: planted, barrier and wide pieces exist; the barrier is ONE StaticBody3D of boxes; no median piece over a
#     junction disc or within 45 m of a stage;
#   - mini roundabouts at the landmark points, the belt trees and fence, street-name plates (<= 80, Label3D in
#     world_name_labels, real names, at most 35 m visibility), "30" signs (<= 5), EV posts (20 + 12, screens in vice_neon),
#     the NVT lights; build time printed.
# Run:  bash tools/gdtest.sh tests/test_road_dress.gd
extends SceneTree

class FakeRoam:
	extends Node3D
	var md: MapData = null
	var night_roads: NightRoads = null

var _problems: int = 0


func _initialize() -> void:
	var summary: String = _run()
	if _problems > 0 or summary == "":
		print("FAILED: %d problem(s)" % maxi(1, _problems))
		quit(1)
		return
	print("✅ SUCCESS: ROAD DRESS OK " + summary)
	quit(0)


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		_problems += 1
		print("FAILED: " + msg)
	return ok


func _run() -> String:
	var md: MapData = MapData.load_default()
	if not _check(md != null, "map data loads"):
		return ""
	var roam := FakeRoam.new()
	roam.md = md
	root.add_child(roam)
	# what FreeRoam has done before RoamExtras attaches: MapBuilder built the regions (materials, road and palm index),
	# so the time below is what RoadDress adds to the world build (street_trees() included: only RoadDress needs it)
	var tw: int = Time.get_ticks_msec()
	MapBuilder.materials()
	MapBuilder._prepare_road_index(md)
	MapBuilder._prepare_palm_index(md)
	roam.night_roads = NightRoads.new()   # FreeRoam builds its lamps before RoamExtras attaches RoadDress
	roam.add_child(roam.night_roads)
	roam.night_roads.build(md, ["vinhomes", "corridor", "campus"], MapData.poly(md.landmark("campus_plot")))
	print("warm-up: %d ms (NightRoads %d lamps)" % [Time.get_ticks_msec() - tw, roam.night_roads.lamp_count()])
	var t0: int = Time.get_ticks_msec()
	var d: RoadDress = RoadDress.attach(roam) as RoadDress
	var ms: int = Time.get_ticks_msec() - t0
	if not _check(d != null and d.get_parent() == roam, "attach() builds a RoadDress under the roam"):
		return ""
	_check(not d.is_processing() and not d.is_physics_processing(), "RoadDress does not tick")
	print("road dress: %d ms (build_ms %.0f), counts %s, parts %s" % [ms, d.build_ms, str(d.counts), str(d.part_ms)])

	# --- street trees -----------------------------------------------------------------------
	var trees: Array = RoadDress.street_trees(md)
	RoadDress._trees_md = null
	var again: Array = RoadDress.street_trees(md)
	_check(trees.size() == again.size(), "street_trees is deterministic (%d vs %d)" % [trees.size(), again.size()])
	var same: bool = trees.size() == again.size()
	if same:
		for i: int in range(trees.size()):
			if (trees[i][0] as Vector3) != (again[i][0] as Vector3) or absf(float(trees[i][4]) - float(again[i][4])) > 1e-5:
				same = false
				break
	_check(same, "street_trees gives the same bases and heights twice")
	var by_id: Dictionary = {}
	for r: Dictionary in md.roads():
		by_id[int(r.get("id", 0))] = r
	var broad_per_region: Dictionary = {}
	var n_shade: int = 0
	var bad_road: int = 0
	var bad_disc: int = 0
	var bad_cine: int = 0
	var bad_shade: int = 0
	var bad_gap: int = 0
	var bad_bld: int = 0
	var cine: Array = NightRoads.cine_clear_points()
	var plot: PackedVector2Array = MapData.poly(md.landmark("campus_plot"))
	var bad_plot: int = 0
	var seen: Dictionary = {}
	for t: Array in trees:
		var p3: Vector3 = t[0]
		var p := Vector2(p3.x, p3.z)
		var kind: String = t[1]
		if kind == "broadleaf":
			broad_per_region[t[3]] = int(broad_per_region.get(t[3], 0)) + 1
		else:
			n_shade += 1
			if str((by_id.get(int(t[2]), {}) as Dictionary).get("verge", "")) != "shade":
				bad_shade += 1
		if MapBuilder._near_carriageway(p, 0.9):
			bad_road += 1
		for dc: Array in MapBuilder._discs:
			if p.distance_to(dc[0]) < RoadDress.TREE_JUNCTION_CLEAR - 0.01:
				bad_disc += 1
				break
		for k: Vector2 in cine:
			if p.distance_to(k) < RoadDress.TREE_CINE_CLEAR - 0.01:
				bad_cine += 1
				break
		if plot.size() >= 3 and Geometry2D.is_point_in_polygon(p, plot):
			bad_plot += 1
		for bi: int in MapBuilder._palm_bld_hash.get(MapBuilder._cell(p), []):
			var b: Array = MapBuilder._palm_bld[bi]
			if (b[1] as Rect2).has_point(p) and Geometry2D.is_point_in_polygon(p, b[0]):
				bad_bld += 1
				break
		var key := Vector2i(int(floor(p.x / 4.0)), int(floor(p.y / 4.0)))
		for dx: int in [-1, 0, 1]:
			for dy: int in [-1, 0, 1]:
				for q: Vector2 in seen.get(Vector2i(key.x + dx, key.y + dy), []):
					if q.distance_to(p) < RoadDress.TREE_MIN_GAP - 0.01:
						bad_gap += 1
		if not seen.has(key):
			seen[key] = []
		(seen[key] as Array).append(p)
	# fix round S2: the diamond gate box (key + the spot rs-landmarks slides the gate to) keeps every tree, belt tree,
	# plate, sign and EV post out
	var gate: PackedVector2Array = RoadDress.gate_keepout(md)
	var gate_hits: int = 0
	var gate_pts: Array = []
	for t: Array in trees:
		gate_pts.append(Vector2((t[0] as Vector3).x, (t[0] as Vector3).z))
	gate_pts.append_array(Array(d.belt_points))
	for pl: Array in d.plates:
		gate_pts.append(Vector2((pl[0] as Vector3).x, (pl[0] as Vector3).z))
	for v3: Vector3 in d.speed_signs:
		gate_pts.append(Vector2(v3.x, v3.z))
	for v3: Vector3 in d.ev_posts:
		gate_pts.append(Vector2(v3.x, v3.z))
	for gp: Vector2 in gate_pts:
		if Geometry2D.is_point_in_polygon(gp, gate):
			gate_hits += 1
	var moved: Vector2 = (gate[0] + gate[1] + gate[2] + gate[3]) * 0.25 if gate.size() == 4 else Vector2.ZERO
	print("gate box: centre %s, %d dress points inside" % [str(moved), gate_hits])
	var gk: Array = md.landmark("vgp_gate")   # the key moved with rs-landmarks B2 (the gate stands on it now)
	var gkey := Vector2(float(gk[0]), float(gk[1]))
	var gfwd := Vector2(-sin(deg_to_rad(float(gk[2]))), -cos(deg_to_rad(float(gk[2]))))
	_check(gate.size() == 4 and Geometry2D.is_point_in_polygon(gkey, gate), "the gate box covers the vgp_gate key %s" % str(gkey))
	_check(gate.size() == 4 and Geometry2D.is_point_in_polygon(gkey + gfwd * 22.0, gate), "the gate box covers the forecourt 22 m along Cau Vong 5")
	_check(gate_hits == 0, "%d trees / plates / signs / posts in the diamond gate box" % gate_hits)
	var n_broad: int = 0
	for reg: String in broad_per_region.keys():
		n_broad += int(broad_per_region[reg])
		_check(int(broad_per_region[reg]) <= RoadDress.MAX_BROADLEAF_PER_REGION, "%s: %d broadleaf trees (cap %d)" % [reg, broad_per_region[reg], RoadDress.MAX_BROADLEAF_PER_REGION])
	print("street trees: %d broadleaf %s, %d shade" % [n_broad, str(broad_per_region), n_shade])
	_check(n_broad > 100, "broadleaf street trees exist (%d)" % n_broad)
	_check(n_shade > 10, "shade rain trees exist (%d)" % n_shade)
	_check(bad_road == 0, "%d street trees on a carriageway" % bad_road)
	_check(bad_disc == 0, "%d street trees within 12 m of a junction" % bad_disc)
	_check(bad_cine == 0, "%d street trees within %.0f m of a cinematic stage (the palms' keep zone)" % [bad_cine, RoadDress.TREE_CINE_CLEAR])
	_check(bad_plot == 0, "%d street trees inside the campus plot" % bad_plot)
	_check(bad_bld == 0, "%d street trees inside a building" % bad_bld)
	_check(bad_shade == 0, "%d shade trees off a shade verge" % bad_shade)
	_check(bad_gap == 0, "%d street trees closer than %.0f m to another" % [bad_gap, RoadDress.TREE_MIN_GAP])
	var cells: int = 0
	var inst: int = 0
	for c: Node in d.get_children():
		if c is MultiMeshInstance3D and String(c.name).begins_with("StreetTrees_"):
			cells += 1
			inst += (c as MultiMeshInstance3D).multimesh.instance_count
			_check((c as MultiMeshInstance3D).visibility_range_end <= RoadDress.TREE_RANGE + 0.1, "%s visibility <= 450 m" % c.name)
	_check(cells > 0 and inst == n_broad + n_shade, "street trees in %d cell MultiMeshes (%d instances, want %d)" % [cells, inst, n_broad + n_shade])
	# fix round B1: the grass pits are RoadDress's (free roam only), each wholly on its road's paved apron
	var bad_pit: int = 0
	for q: PackedVector2Array in d.tree_pits:
		var pc: Vector2 = (q[0] + q[2]) * 0.5
		var near_r: Dictionary = {}
		var edge: float = INF
		for t: Array in trees:
			if (Vector2((t[0] as Vector3).x, (t[0] as Vector3).z)).distance_to(pc) < 0.01:
				near_r = by_id.get(int(t[2]), {})
				break
		if not near_r.is_empty():
			edge = MapBuilder._dist_polyline2(pc, MapData.poly(near_r["points"])) - float(near_r.get("width", 6.0)) * 0.5
		var walk: float = float(near_r.get("walk", MapBuilder.APRON_W)) if not near_r.is_empty() else 0.0
		if near_r.is_empty() or edge - RoadDress.TREE_PIT_M * 0.5 < 0.0 or edge + RoadDress.TREE_PIT_M * 0.5 > MapBuilder.KERB_W + walk + 0.3:
			bad_pit += 1
	print("tree pits: %d" % d.tree_pits.size())
	_check(d.tree_pits.size() > 50 and d.tree_pits.size() <= n_broad, "tree pits under the broadleaf trees (%d)" % d.tree_pits.size())
	_check(bad_pit == 0, "%d tree pits off their road's apron (bare ground or the carriageway)" % bad_pit)

	# --- medians ----------------------------------------------------------------------------
	var kinds: Dictionary = {}
	var bad_med: int = 0
	for mq: Array in d.median_quads:
		kinds[mq[1]] = int(kinds.get(mq[1], 0)) + 1
		var q: PackedVector2Array = mq[0]
		var c: Vector2 = (q[0] + q[1] + q[2] + q[3]) * 0.25
		if MapBuilder._disc_edge_dist(c) < 0.0:
			bad_med += 1
		for k: Vector2 in cine:
			if c.distance_to(k) < RoadDress.CINE_CLEAR - 0.5:
				bad_med += 1
				break
	print("medians: %s" % str(kinds))
	for k: String in ["planted", "barrier", "wide"]:
		_check(int(kinds.get(k, 0)) > 0, "median kind %s has pieces" % k)
	_check(bad_med == 0, "%d median pieces in a junction or near a stage" % bad_med)
	# fix round S1: every `wide` way is one-sided; the two halves meet on the centre line (the far edge eb of a piece
	# lies on the far edge of a piece of another way), and every D1 way with an antiparallel namesake gets its half
	var wide_eb: Dictionary = {}   # 8 m cell -> Array[[Vector2, way id]]
	var wide_ways: Dictionary = {}
	for mq: Array in d.median_quads:
		if mq[1] != "wide":
			continue
		wide_ways[int(mq[2])] = true
		var e: Vector2 = ((mq[0] as PackedVector2Array)[2] + (mq[0] as PackedVector2Array)[3]) * 0.5
		var ck := Vector2i(int(floor(e.x / 8.0)), int(floor(e.y / 8.0)))
		if not wide_eb.has(ck):
			wide_eb[ck] = []
		(wide_eb[ck] as Array).append([e, int(mq[2])])
	var n_wide: int = 0
	var met: int = 0
	for ck: Vector2i in wide_eb.keys():
		for ent: Array in wide_eb[ck]:
			n_wide += 1
			var found: bool = false
			for dx: int in [-1, 0, 1]:
				for dz: int in [-1, 0, 1]:
					for o: Array in wide_eb.get(Vector2i(ck.x + dx, ck.y + dz), []):
						if int(o[1]) != int(ent[1]) and (o[0] as Vector2).distance_to(ent[0]) < RoadDress.MEDIAN_STEP_M:
							found = true
			if found:
				met += 1
	var n_wide_roads: int = 0
	var long_empty: int = 0
	for r: Dictionary in md.roads():
		if str(r.get("median", "")) == "wide":
			n_wide_roads += 1
			if not wide_ways.has(int(r["id"])):
				var rp: PackedVector2Array = MapData.poly(r["points"])
				var rl: float = 0.0
				for i: int in range(rp.size() - 1):
					rl += rp[i].distance_to(rp[i + 1])
				var free_pts: int = 0
				var rs: PackedVector2Array = MapBuilder._resample(rp, RoadDress.MEDIAN_STEP_M)
				for q: Vector2 in rs:
					if MapBuilder._disc_edge_dist(q) > 0.5 and RoadDress._clear_of(q, RoadDress._context(md)):
						free_pts += 1
				print("  wide way %d (%s, pair %s) has no median piece: %.0f m from %s, %d of %d samples clear of discs / plot / stages" % [int(r["id"]), str(r.get("name", "")), str(r.get("pair", "-")), rl, str(rp[0]), free_pts, rs.size()])
				if rl >= 100.0:
					long_empty += 1
	print("wide medians: %d of %d ways, %d of %d pieces meet the other half" % [wide_ways.size(), n_wide_roads, met, n_wide])
	_check(wide_ways.size() * 4 >= n_wide_roads * 3 and long_empty == 0, "wide medians fill from %d of %d D1 ways (%d ways of 100 m or more without one)" % [wide_ways.size(), n_wide_roads, long_empty])
	_check(n_wide > 0 and met * 10 >= n_wide * 9, "wide median halves meet on the centre line (%d of %d pieces)" % [met, n_wide])
	var bad_mpalm: int = 0
	var xfs: Array = d.median_palms
	if true:
		for x: Transform3D in xfs:
			var pp := Vector2(x.origin.x, x.origin.z)
			for o: Transform3D in xfs:
				if o != x and Vector2(o.origin.x, o.origin.z).distance_to(pp) < 4.0:
					bad_mpalm += 1
			if MapBuilder._near_carriageway(pp, 0.5):
				bad_mpalm += 1
	_check(xfs.size() > 10 and bad_mpalm == 0, "%d median palms, %d doubled (both halves) or on a carriageway" % [xfs.size(), bad_mpalm])
	var bodies: int = 0
	for c: Node in d.find_children("*", "StaticBody3D", true, false):
		bodies += 1
	_check(bodies == 1 and d.barrier_body != null and d.barrier_body.get_child_count() > 0, "one StaticBody3D (the barrier) of box shapes, got %d bodies" % bodies)

	# fix round S4: no median piece on a carriageway
	var med_on_road: int = 0
	for mq: Array in d.median_quads:
		var q: PackedVector2Array = mq[0]
		if MapBuilder._near_carriageway((q[0] + q[1] + q[2] + q[3]) * 0.25, -0.1):
			med_on_road += 1
			print("  median piece on a carriageway: %s way %d at %s" % [str(mq[1]), int(mq[2]), str((q[0] + q[1] + q[2] + q[3]) * 0.25)])
	_check(med_on_road == 0, "%d median pieces on a carriageway" % med_on_road)
	# fix round S4: the belt trees stand off every carriageway (1.5 m) and outside every building
	var belt_bad: int = 0
	for bp: Vector2 in d.belt_points:
		if MapBuilder._near_carriageway(bp, RoadDress.TREE_ROAD_CLEAR - 0.01):
			belt_bad += 1
		for bi: int in MapBuilder._palm_bld_hash.get(MapBuilder._cell(bp), []):
			var b: Array = MapBuilder._palm_bld[bi]
			if (b[1] as Rect2).has_point(bp) and Geometry2D.is_point_in_polygon(bp, b[0]):
				belt_bad += 1
				break
	_check(belt_bad == 0, "%d belt trees on a road or in a building" % belt_bad)
	# fix round S4: palms and broadleaf trees never share a verge. The free-roam palms on a broadleaf / shade / none
	# verge stand only within PALM_CINE_KEEP_M of a stage (it keeps what it was baked with), the street trees only
	# beyond TREE_CINE_CLEAR, the same constant (checked above)
	_check(is_equal_approx(RoadDress.TREE_CINE_CLEAR, MapBuilder.PALM_CINE_KEEP_M), "one keep zone for palms and street trees")
	var palm_bad: int = 0
	var palm_n: int = 0
	var lane_roads: Array = []
	for r: Dictionary in md.roads():
		if int(r.get("lanes", 0)) > 0 and not bool(r.get("bridge", false)):
			var rp: PackedVector2Array = MapData.poly(r["points"])
			lane_roads.append([rp, MapBuilder._bbox(rp).grow(20.0), str(r.get("verge", ""))])
	for reg: String in ["vinhomes", "corridor"]:
		for p3: Vector3 in MapBuilder.palm_points(md, reg, {"palms": true}):
			palm_n += 1
			var pp := Vector2(p3.x, p3.z)
			var best: float = INF
			var verge: String = ""
			for lr: Array in lane_roads:
				if not (lr[1] as Rect2).has_point(pp):
					continue
				var dd: float = MapBuilder._dist_polyline2(pp, lr[0])
				if dd < best:
					best = dd
					verge = lr[2]
			if verge in MapBuilder.NO_PALM_VERGES and not MapBuilder._near_point(pp, cine, MapBuilder.PALM_CINE_KEEP_M):
				palm_bad += 1
	print("free-roam palms: %d, %d on a tree verge outside a stage's keep zone" % [palm_n, palm_bad])
	_check(palm_n > 100 and palm_bad == 0, "%d palms on a broadleaf / shade / none verge outside a stage's keep zone" % palm_bad)

	# --- the rest ---------------------------------------------------------------------------
	var lm: Variant = md.landmark("mini_roundabouts")
	_check(d.roundabouts.size() == (lm as Array).size() if lm is Array else d.roundabouts.size() == 0, "a mini roundabout at every landmark point (%d)" % d.roundabouts.size())
	_check(d.belt_points.size() > 50, "the Ring Road 3 belt has trees (%d)" % d.belt_points.size())
	_check(d.fence_quads.size() > 20, "the Ring Road 3 fence has pieces (%d)" % d.fence_quads.size())
	_check(d.plates.size() > 10 and d.plates.size() <= RoadDress.MAX_PLATES, "street-name plates %d (10..%d)" % [d.plates.size(), RoadDress.MAX_PLATES])
	var labels: int = 0
	var bad_lab: int = 0
	var bad_thirty: int = 0
	var names: Dictionary = {}
	for r: Dictionary in md.roads():
		names[str(r.get("name", "")).to_upper()] = true
	for l: Node in d.find_children("*", "Label3D", true, false):
		var lab: Label3D = l as Label3D
		if lab.text == "30":
			if not lab.is_in_group(&"world_name_labels") or lab.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF:
				bad_thirty += 1
			continue
		labels += 1
		if not lab.is_in_group(&"world_name_labels") or lab.visibility_range_end > RoadDress.PLATE_RANGE + 0.1 or not names.has(lab.text):
			bad_lab += 1
	_check(bad_thirty == 0, "%d \"30\" labels outside world_name_labels or without a fade" % bad_thirty)
	var nvt_g: Node = d.get_node_or_null("NVTLightsGreen")
	_check(nvt_g != null and nvt_g.is_in_group(ViceStyle.NEON_GROUP) and not (nvt_g as Node3D).visible, "the NVT green lens glows at night only (vice_neon, hidden by day)")
	_check(labels == d.plates.size() * 2 and bad_lab == 0, "plate labels: %d (want %d), %d off the rules" % [labels, d.plates.size() * 2, bad_lab])
	# fix round S3: every plate, sign and EV post keeps 1.2 m from a street tree and from a lamp base
	var furn: Array = []
	for pl: Array in d.plates:
		furn.append(Vector2((pl[0] as Vector3).x, (pl[0] as Vector3).z))
	for v3: Vector3 in d.speed_signs:
		furn.append(Vector2(v3.x, v3.z))
	for v3: Vector3 in d.ev_posts:
		furn.append(Vector2(v3.x, v3.z))
	var bad_furn: int = 0
	for fp: Vector2 in furn:
		for t: Array in trees:
			if Vector2((t[0] as Vector3).x, (t[0] as Vector3).z).distance_to(fp) < RoadDress.FURNITURE_CLEAR - 0.01:
				bad_furn += 1
		for lb: Vector3 in roam.night_roads.lamp_base:
			if Vector2(lb.x, lb.z).distance_to(fp) < RoadDress.FURNITURE_CLEAR - 0.01:
				bad_furn += 1
	_check(furn.size() > 40 and bad_furn == 0, "%d of %d plates / signs / EV posts within 1.2 m of a tree or a lamp base" % [bad_furn, furn.size()])
	_check(d.speed_signs.size() >= 1 and d.speed_signs.size() <= RoadDress.SPEED_SIGNS, "30 signs %d (1..%d)" % [d.speed_signs.size(), RoadDress.SPEED_SIGNS])
	_check(int(d.counts.get("ev_haidang", 0)) == RoadDress.EV_HAIDANG, "EV posts on Hai Dang %d (want %d)" % [int(d.counts.get("ev_haidang", 0)), RoadDress.EV_HAIDANG])
	_check(int(d.counts.get("ev_d2a", 0)) == RoadDress.EV_D2A, "EV posts on D2A %d (want %d)" % [int(d.counts.get("ev_d2a", 0)), RoadDress.EV_D2A])
	var scr: Node = d.get_node_or_null("EVScreens")
	_check(scr != null and scr.is_in_group(ViceStyle.NEON_GROUP), "EV screens in vice_neon")
	_check(d.get_node_or_null("NVTLights") != null, "the Nguyen Van Tang lights stand")
	var n_mmi: int = d.find_children("*", "MultiMeshInstance3D", true, false).size()
	var n_mi: int = d.find_children("*", "MeshInstance3D", true, false).size()
	print("road dress nodes: %d MultiMeshInstance3D, %d MeshInstance3D, %d Label3D" % [n_mmi, n_mi, labels])
	roam.queue_free()
	return "%d ms, %d broadleaf, %d shade, %d median pieces, %d plates, %d EV posts" % [ms, n_broad, n_shade, d.median_quads.size(), d.plates.size(), d.ev_posts.size()]
