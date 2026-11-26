# File: res://tests/test_tower_kit.gd
# Headless test for TowerKit + TowerSkins (wave "phố thật", stream towers; plan docs/superpowers/plans/
# 2026-11-19-rs-towers.md): builds every skinned building of assets/data/mapdata.json through
# MapBuilder.build_building (the delegate) and checks the TowerKit header contract (TowerKit.contract_problems: three
# surfaces, UV2, flat normals, one atlas row per triangle, never mirrored, roofs up, no label on a skyline building),
# the storey -> row rule (TowerSkins.row_for), the podium (rows 7-8 only below the podium top, a front edge with the
# PodiumPlan cells, a canopy), BE6 (no podium, no canopy, its footprint kept), the BE entrances (a plaque), one
# footprint collider per building, the skins' night material (ViceStyle "skin_" emission on UV2 at sign_energy), that
# Microsoft footprints and lod 2 are never skinned, and the build time. Every check goes through _check().
# Run:  bash tools/gdtest.sh tests/test_tower_kit.gd
extends SceneTree

const BE6_ID: int = 1308943355
const MAX_BUILD_MS: int = 1000        # all 74 skinned buildings at lod 0, materials loaded (150-400 ms; loaded machines vary)

var _done: bool = false
var _frames: int = 0
var _problems: int = 0


func _initialize() -> void:
	var summary: String = _run()
	_done = true
	if _problems > 0 or summary == "":
		print("FAILED: %d problem(s)" % maxi(1, _problems))
		quit(1)
		return
	print("✅ SUCCESS: TOWER KIT OK " + summary)
	quit(0)


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		_problems += 1
		print("FAILED: " + msg)
	return ok


func _run() -> String:
	var md: MapData = MapData.load_default()
	if not _check(md != null, "mapdata.json must load"):
		return ""
	MapBuilder._prepare_road_index(md)
	var world := Node3D.new()
	root.add_child(world)
	var skinned: Array = []
	var seen: Dictionary = {}
	for b: Dictionary in md.buildings():
		var id: int = int(b.get("id", 0))
		if seen.has(id):
			continue
		seen[id] = true
		if MapBuilder.is_msft(b):
			if b.has("skin"):
				_check(not TowerKit.handles(b, {}), "msft %d must never be skinned" % id)
			continue
		if b.has("skin"):
			skinned.append(b)
	_check(skinned.size() >= 70, "at least 70 skinned buildings in the data (got %d)" % skinned.size())
	for skin: String in TowerSkins.SKINS.keys():
		var any: bool = false
		for b: Dictionary in skinned:
			if str(b["skin"]) == skin:
				any = true
				break
		_check(any, "skin %s is used by at least one building" % skin)
	var fake := {"id": 1, "skin": "rainbow", "source": "msft", "outer": []}
	_check(not TowerKit.handles(fake, {}), "a msft footprint is never skinned")
	_check(not TowerKit.handles({"id": 2, "skin": "rainbow"}, {"lod": 2}), "lod 2 keeps the plain boxes")
	_check(not TowerKit.handles({"id": 3, "skin": "nope"}, {}), "an unknown skin is not handled")

	# the atlases load once per skin (about 2 MB each): timed apart from the geometry
	var tl: int = Time.get_ticks_msec()
	MapBuilder.materials()
	for skin: String in TowerSkins.SKINS.keys():
		TowerSkins.material(skin)
	for skin: String in TowerSkins.SKINS.keys():
		ViceStyle.window_emission_texture(ViceStyle.SKIN_PREFIX + skin)
	var ms_tex: int = Time.get_ticks_msec() - tl
	# B2: the skin atlases and emission maps load VRAM-compressed (TowerSkins.load_compressed): S3TC, with mipmaps
	var tex_bytes: int = 0
	for skin: String in TowerSkins.SKINS.keys():
		for t: Texture2D in [TowerSkins.material(skin).albedo_texture, ViceStyle.window_emission_texture(ViceStyle.SKIN_PREFIX + skin)]:
			if not _check(t != null, "%s: atlas and emission map load" % skin):
				continue
			var img: Image = t.get_image()
			_check(img.get_format() in [Image.FORMAT_DXT1, Image.FORMAT_DXT5] and img.has_mipmaps(), "%s: texture S3TC with mipmaps (format %d)" % [skin, img.get_format()])
			tex_bytes += img.get_data_size()
	_check(tex_bytes <= 5 * 1024 * 1024, "skin textures %.2f MB in memory <= 5 MB" % (tex_bytes / 1048576.0))
	var t0: int = Time.get_ticks_msec()
	var built: Array = []
	for b: Dictionary in skinned:
		built.append(MapBuilder.build_building(world, b, {}))
	var ms: int = Time.get_ticks_msec() - t0
	_check(ms <= MAX_BUILD_MS, "build time of the skinned buildings %d ms <= %d" % [ms, MAX_BUILD_MS])

	var fronts: int = 0
	var canopies: int = 0
	var tris: int = 0
	var clear_n: int = 0
	var route: PackedVector2Array = md.route_points(0.0)
	for i: int in range(skinned.size()):
		var b: Dictionary = skinned[i]
		var mi: MeshInstance3D = built[i] as MeshInstance3D
		var tag: String = "%s (%d, %s)" % [MapBuilder.building_node_name(b), int(b["id"]), str(b["skin"])]
		if not _check(mi != null, "%s: built" % tag):
			continue
		_check(mi.has_meta("skin") and str(mi.get_meta("skin")) == str(b["skin"]), "%s: meta skin" % tag)
		_check(int(mi.get_meta("building_id", 0)) == int(b["id"]), "%s: meta building_id" % tag)
		# one parent for every region here: a name used twice (TowerC) gets a generated name the second time
		_check(str(mi.name) == MapBuilder.building_node_name(b) or str(mi.name).begins_with("@"), "%s: node name as MapBuilder (got %s)" % [tag, mi.name])
		for p: String in TowerKit.contract_problems(mi, b):
			_check(false, "%s: %s" % [tag, p])
		_check_collider(mi, tag)
		_check_label(mi, b, tag)
		clear_n += _check_clear(mi, b, tag, route)
		var r: Dictionary = _check_rows(mi, b, tag)
		fronts += int(r["front"])
		canopies += int(r["canopy"])
		tris += int(r["tris"])
	_check(fronts >= 20, "at least 20 skinned podiums show shop cells on a front edge (got %d)" % fronts)
	_check(canopies >= 20, "at least 20 podium canopies (got %d)" % canopies)
	_check(clear_n >= 1000, "the carriageway check saw the low trim of the canopies and entrances (%d vertices)" % clear_n)

	_check_be(world)
	_check_shapes(skinned, built)
	_check_site(world, skinned, built)
	_check_night()
	return "skinned=%d build=%dms atlases=%dms wall_tris=%d fronts=%d canopies=%d clear_checked=%d tex_mb=%.2f" % [skinned.size(), ms, ms_tex, tris, fronts, canopies, clear_n, tex_bytes / 1048576.0]


## B1: every low trim vertex outside the footprint (canopies, the entrance slab and posts, the hoarding) stays clear of
## every carriageway by TowerKit.CANOPY_CLEAR_M, and 2 m off the BE6 -> FPTU route line (BE2 stands at its metre 3).
## Returns the number of vertices checked.
func _check_clear(mi: MeshInstance3D, b: Dictionary, tag: String, route: PackedVector2Array) -> int:
	var outer: PackedVector2Array = MapData.poly(b.get("outer", []))
	var v: PackedVector3Array = (mi.mesh as ArrayMesh).surface_get_arrays(2)[Mesh.ARRAY_VERTEX]
	var bad: int = 0
	var near_route: int = 0
	var n: int = 0
	var worst := Vector2.ZERO
	for p3: Vector3 in v:
		if p3.y > 5.0:
			continue
		var p := Vector2(p3.x, p3.z)
		if Geometry2D.is_point_in_polygon(p, outer) or _dist_ring(p, outer) < 0.05:
			continue
		n += 1
		if MapBuilder._near_carriageway(p, TowerKit.CANOPY_CLEAR_M - 0.01):
			bad += 1
			worst = p
		for i: int in range(route.size() - 1):
			if Geometry2D.get_closest_point_to_segment(p, route[i], route[i + 1]).distance_to(p) < 2.0:
				near_route += 1
				break
	_check(bad == 0, "%s: no low trim within %.1f m of a carriageway (%d vertices, e.g. %s)" % [tag, TowerKit.CANOPY_CLEAR_M, bad, worst])
	_check(near_route == 0, "%s: no low trim within 2 m of the BE6 -> FPTU route (%d vertices)" % [tag, near_route])
	return n


func _dist_ring(p: Vector2, ring: PackedVector2Array) -> float:
	var d: float = INF
	for i: int in range(ring.size()):
		d = minf(d, Geometry2D.get_closest_point_to_segment(p, ring[i], ring[(i + 1) % ring.size()]).distance_to(p))
	return d


func _check_collider(mi: MeshInstance3D, tag: String) -> void:
	var bodies: int = 0
	var concave: int = 0
	for c: Node in mi.get_children():
		if c is StaticBody3D:
			bodies += 1
			for cs: Node in c.get_children():
				if cs is CollisionShape3D and (cs as CollisionShape3D).shape is ConcavePolygonShape3D:
					concave += 1
	_check(bodies == 1 and concave == 1, "%s: one StaticBody3D with one ConcavePolygonShape3D (got %d / %d)" % [tag, bodies, concave])
	# N5: a plant room on the roof (the trim surface's PLANT_ROOM box) is in the collider too
	var pv: Array = TowerKit.unindexed((mi.mesh as ArrayMesh).surface_get_arrays(2))
	var cols: PackedColorArray = pv[Mesh.ARRAY_COLOR]
	var top_y: float = -INF
	for i: int in range(cols.size()):
		if cols[i].is_equal_approx(TowerKit.PLANT_ROOM):
			top_y = maxf(top_y, (pv[Mesh.ARRAY_VERTEX] as PackedVector3Array)[i].y)
	if top_y > -INF and concave == 1:
		var shape: ConcavePolygonShape3D = null
		for c: Node in mi.get_children():
			if c is StaticBody3D:
				shape = (c.get_child(0) as CollisionShape3D).shape as ConcavePolygonShape3D
		var hy: float = -INF
		for f: Vector3 in shape.get_faces():
			hy = maxf(hy, f.y)
		_check(absf(hy - top_y) < 0.01 or hy > top_y, "%s: the plant room is in the collider (top %.2f, collider %.2f)" % [tag, top_y, hy])


func _check_label(mi: MeshInstance3D, b: Dictionary, tag: String) -> void:
	var labels: int = 0
	for c: Node in mi.get_children():
		if c is Label3D and c.name != "Plaque":
			labels += 1
	var named: bool = str(b.get("display", "")) != "" or str(b.get("name", "")) != ""
	if bool(b.get("skyline", false)):
		_check(labels == 0, "%s: a skyline building has no floating label" % tag)
	elif str(b["skin"]) == "mall":
		_check(labels == 0, "%s: the mall has no floating label (landmarks draws its name on the canopy)" % tag)
	elif named:
		_check(labels == 1, "%s: one floating name label (got %d)" % [tag, labels])


## Atlas rows of the wall triangles against TowerSkins.row_for storey by storey; podium rows only below the podium top.
func _check_rows(mi: MeshInstance3D, b: Dictionary, tag: String) -> Dictionary:
	var res: Dictionary = {"front": 0, "canopy": 0, "tris": 0}
	var mesh: ArrayMesh = mi.mesh as ArrayMesh
	if mesh == null or mesh.get_surface_count() != 3:
		return res
	var skin: String = str(b["skin"])
	var s: Dictionary = TowerSkins.SKINS[skin]
	var levels: int = MapBuilder._building_levels(b)
	var height: float = MapBuilder._building_height(b)
	var podium: int = clampi(int(b.get("podium", 0)), 0, maxi(0, levels - 1))
	if int(b["id"]) == BE6_ID:
		podium = 0
	var ys: PackedFloat32Array = TowerKit._storey_ys(s, levels, height)
	var allowed: Dictionary = {}   # storey -> rows
	for k: int in range(levels):
		var rows: Dictionary = {TowerSkins.row_for(skin, k, levels, podium): true}
		if k < podium:
			rows[7] = true
			rows[8] = true
		if int(s["short_row"]) >= 0:
			rows[int(s["short_row"])] = true
		if int(s["east_row"]) >= 0:
			rows[int(s["east_row"])] = true
		if int(s["swatch"]) >= 0:
			rows[int(s["swatch"])] = true
		if k == 0 and float(s["arcade_m"]) > 0.0:
			rows[7] = true
		allowed[k] = rows
	var arr: Array = TowerKit.unindexed(mesh.surface_get_arrays(0))
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var off: int = 0
	var podium_rows_high: int = 0
	var bay_off: int = 0
	var bays: Array = PodiumPlan.bays(b)
	var row7: int = 0
	for t: int in range(0, v.size(), 3):
		var cy: float = (v[t].y + v[t + 1].y + v[t + 2].y) / 3.0
		var k: int = levels - 1
		for j: int in range(levels):
			if cy < ys[j + 1]:
				k = j
				break
		var lo: float = minf(uv[t].y, minf(uv[t + 1].y, uv[t + 2].y))
		var row: int = int(floor(lo * TowerSkins.ROWS + 0.001))
		var hi: float = maxf(uv[t].y, maxf(uv[t + 1].y, uv[t + 2].y))
		var white: bool = skin == "beverly" and hi <= TowerKit.WHITE_V1 + 1e-4
		if not (allowed[k] as Dictionary).has(row) and not white:
			off += 1
		if row >= 7 and k >= podium and not (k == 0 and float(s["arcade_m"]) > 0.0):
			podium_rows_high += 1
		if row == 7 and k < podium:
			row7 += 1
			# PodiumPlan counting (review rs-data S6): the shop drawn in a bay is cell_for(id, data edge, bay)
			var cmid: Vector3 = (v[t] + v[t + 1] + v[t + 2]) / 3.0
			var p2 := Vector2(cmid.x, cmid.z)
			var cell: int = int(floor((uv[t].x + uv[t + 1].x + uv[t + 2].x) / 3.0 * 8.0))
			var hit: bool = false
			for e: Dictionary in bays:
				var ea: Vector2 = e["a"]
				var eb: Vector2 = e["b"]
				var d: Vector2 = (eb - ea).normalized()
				var tt: float = d.dot(p2 - ea)
				if int(e["count"]) > 0 and absf(d.cross(p2 - ea)) < 0.3 and tt >= 0.0 and tt <= ea.distance_to(eb):
					var j: int = mini(int(e["count"]) - 1, int(floor(tt / float(e["width"]))))
					hit = cell == PodiumPlan.cell_for(int(b["id"]), int(e["edge"]), j)
					break
			if not hit:
				bay_off += 1
	res["tris"] = v.size() / 3
	_check(off == 0, "%s: %d wall triangles on an atlas row the storey does not use" % [tag, off])
	_check(podium_rows_high == 0, "%s: %d podium-row triangles above the podium" % [tag, podium_rows_high])
	_check(bay_off == 0, "%s: %d shop-sign triangles off their PodiumPlan bay cell" % [tag, bay_off])
	if podium > 0 and row7 > 0:
		res["front"] = 1
	# canopy: parapet-surface triangles at TowerKit.CANOPY_Y, outside the footprint
	var outer: PackedVector2Array = MapData.poly(b["outer"])
	var pa: Array = TowerKit.unindexed(mesh.surface_get_arrays(2))
	var pv: PackedVector3Array = pa[Mesh.ARRAY_VERTEX]
	var outside_low: int = 0
	for t: int in range(0, pv.size(), 3):
		var c: Vector3 = (pv[t] + pv[t + 1] + pv[t + 2]) / 3.0
		if c.y < height - 0.5 and not Geometry2D.is_point_in_polygon(Vector2(c.x, c.z), outer):
			outside_low += 1
	if podium > 0 and outside_low > 0:
		res["canopy"] = 1
	if podium == 0 and int(b["id"]) != TowerKit._first_opus_id():   # the first Opus tower carries the site hoarding
		_check(outside_low == 0, "%s: no podium, so no canopy (%d low trim triangles outside the footprint)" % [tag, outside_low])
	return res


## BE6 (no podium, no canopy, no plaque) and the BE entrances (a plaque with the code facing out).
func _check_be(world: Node3D) -> void:
	var be6: MeshInstance3D = world.find_child("BE6", false, false) as MeshInstance3D
	if _check(be6 != null and be6.has_meta("skin"), "BE6 is skinned"):
		_check(be6.get_node_or_null("Plaque") == null, "BE6 has no entrance plaque")
		var h: float = be6.mesh.get_aabb().size.y
		_check(h >= 90.0 and h <= 100.0, "BE6 height 90..100 (got %.1f)" % h)
	for code: String in TowerKit.ENTRANCE_CODES:
		var mi: MeshInstance3D = world.find_child(code, false, false) as MeshInstance3D
		if not _check(mi != null, "%s is built" % code):
			continue
		var pl: Label3D = mi.get_node_or_null("Plaque") as Label3D
		if _check(pl != null, "%s carries the entrance plaque" % code):
			_check(pl.text == code, "%s plaque reads its code (got %s)" % [code, pl.text])
			_check(pl.is_in_group(MapBuilder.LABEL_GROUP), "%s plaque is a world label" % code)


## T4 shapes: a square's corners round into CORNER_SEGS arcs (not sharp), Beverly towers (not BE6) carry rounded
## corners, every Origami "step3" tower has its three terraces, Ginza its dormers above the roof line.
func _check_shapes(skinned: Array, built: Array) -> void:
	var sq := PackedVector2Array([Vector2(0, 0), Vector2(20, 0), Vector2(20, 20), Vector2(0, 20)])
	var rr: Array = TowerKit._round_corners(sq)
	var ring: PackedVector2Array = rr[0]
	var sharp: PackedByteArray = rr[1]
	_check(ring.size() == 4 * (TowerKit.CORNER_SEGS + 1) and sharp.count(1) == 4, "a 20 m square rounds all four corners, a run starting at each arc (%d points, %d sharp)" % [ring.size(), sharp.count(1)])
	_check(absf(absf(MapBuilder._signed_area(ring)) - 400.0) < 10.0, "rounding keeps the footprint (area %.1f)" % absf(MapBuilder._signed_area(ring)))
	var steps: int = 0
	var rounded: int = 0
	var dormers: int = 0
	var lumi: int = 0
	for i: int in range(skinned.size()):
		var b: Dictionary = skinned[i]
		var mi: MeshInstance3D = built[i] as MeshInstance3D
		if mi == null:
			continue
		var skin: String = str(b["skin"])
		var tag: String = "%s (%d)" % [MapBuilder.building_node_name(b), int(b["id"])]
		var h: float = MapBuilder._building_height(b)
		if str(b.get("crown", "")) == "step3" and (b.get("inner", []) as Array).is_empty():
			var ys: Dictionary = {}
			var rv: PackedVector3Array = TowerKit.unindexed((mi.mesh as ArrayMesh).surface_get_arrays(1))[Mesh.ARRAY_VERTEX]
			for v: Vector3 in rv:
				ys[snappedf(v.y, 0.1)] = true
			if _check(ys.size() >= 4, "%s: step3 roof at 4 heights (3 terraces + the top), got %d" % [tag, ys.size()]):
				steps += 1
		if skin == "beverly" and int(b["id"]) != BE6_ID:
			var outer: PackedVector2Array = MapBuilder._open(MapData.poly(b["outer"]))
			if (TowerKit._round_corners(outer)[1] as PackedByteArray).count(0) > 0:
				rounded += 1
		if skin == "mall":
			var wa: Array = TowerKit.unindexed((mi.mesh as ArrayMesh).surface_get_arrays(0))
			var wuv: PackedVector2Array = wa[Mesh.ARRAY_TEX_UV]
			var wuv2: PackedVector2Array = wa[Mesh.ARRAY_TEX_UV2]
			var wv: PackedVector3Array = wa[Mesh.ARRAY_VERTEX]
			var pleats: int = 0
			var east: int = 0
			# S3: the pleats only on the two corner sections at the south-west corner, clear of the entrance canopy
			var mo: PackedVector2Array = MapBuilder._open(MapData.poly(b["outer"]))
			var sw: Vector2 = mo[0]
			for q: Vector2 in mo:
				if q.y - q.x > sw.y - sw.x:
					sw = q
			var canopy: Array = TowerKit._mall_canopy()
			var far: int = 0
			var on_canopy: int = 0
			for t: int in range(0, wuv.size(), 3):
				var r: int = int(floor(wuv[t].y * TowerSkins.ROWS + 0.001))
				if r == int(TowerSkins.SKINS["mall"]["swatch"]) and wuv2[t].y < 0.126 and wuv2[t + 1].y < 0.126 and wuv2[t + 2].y < 0.126:
					pleats += 1
					for q: int in range(3):
						var p2 := Vector2(wv[t + q].x, wv[t + q].z)
						if p2.distance_to(sw) > TowerKit.PLEAT_SECTION_M + TowerKit.PLEAT_OUT + 0.1:
							far += 1
						if TowerKit._near_canopy(canopy, [p2]):
							on_canopy += 1
				if r == int(TowerSkins.SKINS["mall"]["east_row"]):
					east += 1
			_check(pleats >= 100, "%s: pleat pyramids on the swatch row, UV2 in the night-line row (%d triangles)" % [tag, pleats])
			_check(far == 0, "%s: pleats only on the corner sections at %s (%d vertices farther)" % [tag, sw, far])
			_check(not canopy.is_empty() and on_canopy == 0, "%s: pleats clear of the mall_plaza canopy (%d vertices)" % [tag, on_canopy])
			_check(east > 0, "%s: the plain east part on its row (%d triangles)" % [tag, east])
			var pv: PackedVector3Array = TowerKit.unindexed((mi.mesh as ArrayMesh).surface_get_arrays(2))[Mesh.ARRAY_VERTEX]
			var raised: bool = false
			for v: Vector3 in pv:
				raised = raised or v.y > h + TowerKit.MALL_RAISED_H - 0.01
			_check(raised, "%s: the raised parapet over the middle of the longest face" % tag)
		if skin == "beverly":
			_check_beverly_strips(mi, b, tag)
		if skin == "lumiere":
			lumi += 1
			_check_lumi(mi, b, tag)
		if skin == "ginza":
			var wv: PackedVector3Array = (mi.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var above: int = 0
			for v: Vector3 in wv:
				if v.y > h + 0.5:
					above += 1
			if _check(above > 0, "%s: Ginza dormers stand above the roof line" % tag):
				dormers += 1
	_check(steps >= 1, "at least one Origami step3 tower (got %d)" % steps)
	_check(rounded >= 1, "at least one Beverly tower with rounded corners (got %d)" % rounded)
	_check(dormers == 1, "the Ginza block has dormers (got %d)" % dormers)
	_check(lumi >= 4, "the Lumière towers are skinned (got %d)" % lumi)
	print("shapes: step3=%d rounded=%d ginza=%d" % [steps, rounded, dormers])


## S4: Beverly's white corner frames (the white band of row 0) only at the main corners, and on every one.
func _check_beverly_strips(mi: MeshInstance3D, b: Dictionary, tag: String) -> void:
	var outer: PackedVector2Array = MapBuilder._open(MapData.poly(b["outer"]))
	var flags: PackedByteArray = TowerKit._corner_flags(outer)
	var corners: Array = []
	for i: int in range(outer.size()):
		if flags[i] == 1:
			corners.append(outer[i])
	var wa: Array = TowerKit.unindexed((mi.mesh as ArrayMesh).surface_get_arrays(0))
	var wv: PackedVector3Array = wa[Mesh.ARRAY_VERTEX]
	var wuv: PackedVector2Array = wa[Mesh.ARRAY_TEX_UV]
	var far: int = 0
	var n: int = 0
	var hit: Dictionary = {}
	var reach: float = TowerKit.BEVERLY_STRIP_M if int(b["id"]) == BE6_ID else TowerKit.CORNER_R
	for t: int in range(0, wv.size(), 3):
		if maxf(wuv[t].y, maxf(wuv[t + 1].y, wuv[t + 2].y)) > TowerKit.WHITE_V1 + 1e-4:
			continue
		n += 1
		var c3: Vector3 = (wv[t] + wv[t + 1] + wv[t + 2]) / 3.0
		var c2 := Vector2(c3.x, c3.z)
		var best: int = -1
		var bd: float = INF
		for ci: int in range(corners.size()):
			var d: float = c2.distance_to(corners[ci])
			if d < bd:
				bd = d
				best = ci
		if bd > reach + 0.05:
			far += 1
		else:
			hit[best] = true
	_check(n > 0 and far == 0, "%s: white corner frames only at the main corners (%d of %d farther than %.1f m)" % [tag, far, n, reach])
	_check(hit.size() == corners.size(), "%s: a white frame on every main corner (%d of %d)" % [tag, hit.size(), corners.size()])


## S2: the LED corner line (emission column 0) only on the first metres from a main corner, and on every main corner.
func _check_lumi(mi: MeshInstance3D, b: Dictionary, tag: String) -> void:
	var outer: PackedVector2Array = MapBuilder._open(MapData.poly(b["outer"]))
	var flags: PackedByteArray = TowerKit._corner_flags(outer)
	var corners: Array = []
	for i: int in range(outer.size()):
		if flags[i] == 1:
			corners.append(outer[i])
	var wa: Array = TowerKit.unindexed((mi.mesh as ArrayMesh).surface_get_arrays(0))
	var wv: PackedVector3Array = wa[Mesh.ARRAY_VERTEX]
	var wuv2: PackedVector2Array = wa[Mesh.ARRAY_TEX_UV2]
	var far: int = 0
	var col0: int = 0
	var hit: Dictionary = {}
	for t: int in range(0, wv.size(), 3):
		var xmax: float = maxf(wuv2[t].x, maxf(wuv2[t + 1].x, wuv2[t + 2].x))
		var ymin: float = minf(wuv2[t].y, minf(wuv2[t + 1].y, wuv2[t + 2].y))
		if xmax > 0.125 + 1e-4 or ymin >= 7.0 / 8.0 - 1e-4:
			continue
		var c3: Vector3 = (wv[t] + wv[t + 1] + wv[t + 2]) / 3.0
		var c2 := Vector2(c3.x, c3.z)
		var best: int = -1
		var bd: float = INF
		for ci: int in range(corners.size()):
			var d: float = c2.distance_to(corners[ci])
			if d < bd:
				bd = d
				best = ci
		col0 += 1
		if bd > 2.05:
			far += 1
		else:
			hit[best] = true
	_check(corners.size() >= 4, "%s: at least 4 main corners (got %d)" % [tag, corners.size()])
	_check(col0 > 0 and far == 0, "%s: LED column-0 triangles only within 2 m of a main corner (%d of %d far)" % [tag, far, col0])
	_check(hit.size() == corners.size(), "%s: an LED line on every main corner (%d of %d)" % [tag, hit.size(), corners.size()])


## T6 the Opus One site: no facade over the top SITE_OPEN_STOREYS storeys (slabs and columns only), two cranes (one
## MultiMesh, one BoxShape3D per mast) clear of the baked cinematic stages, the blue hoarding by the road.
func _check_site(world: Node3D, skinned: Array, built: Array) -> void:
	var opus: int = 0
	for i: int in range(skinned.size()):
		var b: Dictionary = skinned[i]
		var mi: MeshInstance3D = built[i] as MeshInstance3D
		if str(b["skin"]) != "opus" or mi == null:
			continue
		opus += 1
		var levels: int = MapBuilder._building_levels(b)
		var ys: PackedFloat32Array = TowerKit._storey_ys(TowerSkins.SKINS["opus"], levels, MapBuilder._building_height(b))
		var y_open: float = ys[levels - TowerKit.SITE_OPEN_STOREYS]
		var arr: Array = TowerKit.unindexed((mi.mesh as ArrayMesh).surface_get_arrays(0))
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var facade: int = 0
		var frame: int = 0
		for t: int in range(0, v.size(), 3):
			var cy: float = (v[t].y + v[t + 1].y + v[t + 2].y) / 3.0
			if cy <= y_open + 0.01:
				continue
			if int(floor(uv[t].y * TowerSkins.ROWS + 0.001)) == int(TowerSkins.SKINS["opus"]["swatch"]):
				frame += 1
			else:
				facade += 1
		_check(facade == 0 and frame > 0, "%d: the top %d storeys are an open frame (%d facade, %d frame triangles)" % [int(b["id"]), TowerKit.SITE_OPEN_STOREYS, facade, frame])
	_check(opus == 4, "four Opus towers (got %d)" % opus)
	var cranes: MultiMeshInstance3D = world.get_node_or_null("Cranes") as MultiMeshInstance3D
	var cine: PackedVector2Array = NightRoads.cine_clear_points()
	if _check(cranes != null, "the Opus cranes are built (one MultiMeshInstance3D)"):
		_check(cranes.multimesh.instance_count >= 40, "crane sections: %d" % cranes.multimesh.instance_count)
		_check(world.find_children("Cranes", "MultiMeshInstance3D", false, false).size() == 1, "one crane MultiMesh")
	var masts: StaticBody3D = world.get_node_or_null("CraneMasts") as StaticBody3D
	if _check(masts != null and masts.get_child_count() == 2, "two crane mast colliders"):
		for cs: Node in masts.get_children():
			var p: Vector3 = (cs as CollisionShape3D).position
			_check((cs as CollisionShape3D).shape is BoxShape3D, "a mast collider is a box")
			for q: Vector2 in cine:
				_check(q.distance_to(Vector2(p.x, p.z)) >= TowerKit.CINE_CLEAR_M, "mast %s clear of the cinematic stage at %s" % [p, q])
			# N3: off the roads, outside every building
			var p2 := Vector2(p.x, p.z)
			_check(not MapBuilder._near_carriageway(p2, 3.0), "mast %s 3 m or more from a carriageway" % p)
			var inside: int = 0
			for bb: Dictionary in MapData.load_default().buildings():
				if Geometry2D.is_point_in_polygon(p2, MapData.poly(bb.get("outer", []))):
					inside += 1
			_check(inside == 0, "mast %s inside no building (%d)" % [p, inside])
	# hoarding: blue trim triangles near the ground of the first Opus tower
	var first: MeshInstance3D = null
	for i: int in range(skinned.size()):
		if int(skinned[i]["id"]) == TowerKit._first_opus_id():
			first = built[i]
	if _check(first != null, "the first Opus tower is built"):
		var pa: Array = TowerKit.unindexed((first.mesh as ArrayMesh).surface_get_arrays(2))
		var cols: PackedColorArray = pa[Mesh.ARRAY_COLOR]
		var blue: int = 0
		for c: Color in cols:
			if c.is_equal_approx(TowerKit.HOARDING):
				blue += 1
		_check(blue >= 24, "the blue hoarding stands on the site edges by a road (%d vertices)" % blue)
		# S6: Màn 1's detail pass (lod 0, no colliders) gets the skin only: closed to the top, no cranes, no hoarding
		var md: MapData = MapData.load_default()
		var fb: Dictionary = {}
		for x: Dictionary in md.buildings():
			if int(x.get("id", 0)) == TowerKit._first_opus_id():
				fb = x
		var m1 := Node3D.new()
		world.add_child(m1)
		var mm: MeshInstance3D = MapBuilder.build_building(m1, fb, {"colliders": false}) as MeshInstance3D
		if _check(mm != null, "Màn 1 builds the first Opus tower"):
			var ma: Array = TowerKit.unindexed((mm.mesh as ArrayMesh).surface_get_arrays(0))
			var mv: PackedVector3Array = ma[Mesh.ARRAY_VERTEX]
			var muv: PackedVector2Array = ma[Mesh.ARRAY_TEX_UV]
			var h: float = MapBuilder._building_height(fb)
			var top_facade: int = 0
			var frame_tris: int = 0
			for t: int in range(0, mv.size(), 3):
				var row: int = int(floor(muv[t].y * TowerSkins.ROWS + 0.001))
				if row == int(TowerSkins.SKINS["opus"]["swatch"]):
					frame_tris += 1
				elif (mv[t].y + mv[t + 1].y + mv[t + 2].y) / 3.0 > h - 3.5:
					top_facade += 1
			_check(top_facade > 0 and frame_tris == 0, "Màn 1: the Opus tower is closed to the top (%d top facade, %d frame triangles)" % [top_facade, frame_tris])
			var mcols: PackedColorArray = TowerKit.unindexed((mm.mesh as ArrayMesh).surface_get_arrays(2))[Mesh.ARRAY_COLOR]
			var mblue: int = 0
			for c: Color in mcols:
				if c.is_equal_approx(TowerKit.HOARDING):
					mblue += 1
			_check(mblue == 0, "Màn 1: no hoarding (%d blue vertices)" % mblue)
			_check(m1.get_node_or_null("Cranes") == null and m1.get_node_or_null("CraneMasts") == null, "Màn 1: no cranes")


## The skin materials at night: ViceStyle lights the "skin_" emission map on UV2 at sign_energy.
func _check_night() -> void:
	for skin: String in TowerSkins.SKINS.keys():
		var m: StandardMaterial3D = TowerSkins.material(skin)
		_check(m.albedo_texture != null, "skin %s: atlas loads" % skin)
		_check(str(m.get_meta(ViceStyle.FACADE_META, "")) == "skin_" + skin, "skin %s: meta facade_style" % skin)
		_check(ViceStyle.window_emission_texture("skin_" + skin) != null, "skin %s: emission map loads" % skin)
		ViceStyle._window_light(m, 1.0)
		_check(m.emission_enabled and m.emission_on_uv2, "skin %s: night emission on UV2" % skin)
		_check(absf(m.emission_energy_multiplier - ViceStyle.sign_energy) < 0.001, "skin %s: lit at sign_energy" % skin)
		ViceStyle._window_light(m, 0.0)
		_check(not m.emission_enabled, "skin %s: no emission by day" % skin)
	# LookSwitch "tòa" B tints, A restores
	TowerSkins.set_look("B")
	var mb: StandardMaterial3D = TowerSkins.material("rainbow")
	_check(mb.detail_enabled and mb.albedo_color.r < 0.99, "look B tints the skins")
	TowerSkins.set_look("A")
	_check(not mb.detail_enabled and mb.albedo_color == Color.WHITE, "look A is the table as drawn")
	# the LookSwitch row "tòa": pick applies it, [Shift+F10] moves [F10] from auto to the row and back, defaults kept
	_check(LookSwitch.extra_set("toa") == "A" and LookSwitch.drive == LookSwitch.DRIVE_AUTO, "LookSwitch defaults: tòa A, F10 auto")
	_check(LookSwitch.pick("toa", "B", false) and TowerSkins.look == "B" and mb.detail_enabled, "LookSwitch tòa B tints the skins")
	_check(LookSwitch.describe("toa") == "LOOK · tòa B · nắng chiều", "describe tòa (got %s)" % LookSwitch.describe("toa"))
	_check(not LookSwitch.pick("toa", "Z", false), "an unknown tòa set is refused")
	# the other streams' rows (phố, ...) follow tòa: walk the cycle back to auto
	var first_row: String = LookSwitch.next_drive()
	var steps: int = 1
	while LookSwitch.drive != LookSwitch.DRIVE_AUTO and steps <= LookSwitch.row_keys().size():
		LookSwitch.next_drive()
		steps += 1
	_check(first_row == "toa" and LookSwitch.drive == LookSwitch.DRIVE_AUTO and steps == LookSwitch.row_keys().size() + 1, "Shift+F10 cycles auto -> tòa -> (the other rows) -> auto")
	LookSwitch.pick("toa", "A", false)
	_check(TowerSkins.look == "A" and not mb.detail_enabled, "LookSwitch tòa A restores the table")


## Watchdog: if _initialize aborts before quit(), do not idle forever.
func _process(_delta: float) -> bool:
	if _done:
		return true
	_frames += 1
	if _frames > 3:
		print("FAILED: test aborted before completion (see errors above)")
		quit(2)
		return true
	return false
