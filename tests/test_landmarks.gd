# File: res://tests/test_landmarks.gd
# Headless test of stream landmarks of the wave "phố thật" (plan docs/superpowers/plans/2026-11-19-rs-landmarks.md,
# brief 2026-11-19-real-streets-brief.md "Stream landmarks"): Landmarks.build(MapData) on the shipped map.
#   A. Every landmark of the brief and of the SV13 route list is built at its key (or the stated fallback).
#   B. The rules for all of them: no collider in a carriageway plus its apron or on a footway, none within 8 m of a story
#      anchor or bus stop, nothing within 45 m of a baked cinematic stage, at most 40 collision shapes, at most 5 TextMesh
#      texts, every mesh with a visibility range, the night overlays in group vice_neon and hidden at build, nothing
#      processing (no script ticks), shader animation on TIME only, the plain texts.
#   C. Per landmark: the gate (24 m span, 7.7 m under the beam, pylons clear of footprints) ...
#   D. The atlas contract: Landmarks.ATLAS_CELLS equals CELLS of generate_landmark_textures.py; the textures exist at
#      1024 and 512 px.
# Run:  bash tools/gdtest.sh tests/test_landmarks.gd
extends SceneTree

var fails: Array[String] = []
var lm: Landmarks


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("  x ", msg)
	else:
		print("  ok ", msg)


func _initialize() -> void:
	print("== test_landmarks")
	var md: MapData = MapData.load_default()
	_check(md != null, "map data loads")
	if md == null:
		_finish()
		return
	lm = Landmarks.build(md)
	print("  build_ms = %d, colliders = %d, texts = %s" % [lm.build_ms, lm.collider_count, str(lm.texts)])
	_bf_prepare(md)
	_landmarks_present(md)
	_rules()
	_gate(md)
	_mall(md)
	_arch(md)
	_glory(md)
	_eagle()
	_oasis()
	_depot()
	_lumiere()
	_rainbow()
	_route_pieces(md)
	_keepout(md)
	_atlas()
	_glow_follows_f10()
	_finish()


func _finish() -> void:
	if lm != null and is_instance_valid(lm):
		lm.free()
	if fails.is_empty():
		print("SUCCESS test_landmarks")
	else:
		print("FAIL test_landmarks: %d" % fails.size())
		for f: String in fails:
			print("   - ", f)
	quit(0 if fails.is_empty() else 1)


# ---------------------------------------------------------------------------------------------------------------- A
const EXPECTED: Array[String] = ["Gate", "MallFront", "D2AArch", "D2AHoarding", "GlorySign", "GoldenEagle",
	"EagleName", "EaglePalms", "Oasis", "OasisPalms", "OasisSign", "Depot", "DepotFence",
	"Lumiere", "LumierePalm", "Falls0", "Falls1", "RainbowPlaza",
	"BeverlyIsland", "BeverlyIslandPalms", "TelecomMast", "D1Gantry"]


func _landmarks_present(_md: MapData) -> void:
	for n: String in EXPECTED:
		_check(lm.get_node_or_null(n) != null, "landmark %s is built" % n)


# ---------------------------------------------------------------------------------------------------------------- B
func _rules() -> void:
	_check(lm.collider_count <= Landmarks.MAX_COLLIDERS, "at most %d collision shapes (%d)" % [Landmarks.MAX_COLLIDERS, lm.collider_count])
	_check(lm.texts.size() <= Landmarks.TEXT_MAX, "at most %d TextMesh texts (%d)" % [Landmarks.TEXT_MAX, lm.texts.size()])
	_check(lm.build_ms < 400, "built in %d ms (budget 150 ms in free roam; 400 here, headless and shared)" % lm.build_ms)
	var bad_text: Array[String] = []
	for s: String in lm.texts:
		for i: int in range(s.length()):
			var u: int = s.unicode_at(i)
			if u > 0x24F and not (u >= 0x1E00 and u <= 0x1EFF):
				bad_text.append(s)
				break
	_check(bad_text.is_empty(), "texts are plain letters (no emoji or symbols): %s" % str(bad_text))
	var shapes: int = 0
	var bad_col: Array[String] = []
	var bad_vis: Array[String] = []
	var bad_cine: Array[String] = []
	var bad_glow: Array[String] = []
	var ticking: Array[String] = []
	var index_disagrees: Array[String] = []
	var stack: Array[Node] = [lm]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for ch: Node in n.get_children():
			stack.append(ch)
		if n is CollisionShape3D:
			shapes += 1
			var cs := n as CollisionShape3D
			var w: Vector3 = _wx(cs).origin
			var p := Vector2(w.x, w.z)
			var samples: PackedVector2Array = _footprint(cs)
			var worst: float = INF
			var inside: bool = false
			for q: Vector2 in samples:     # the brute-force checker over MapData, not the landmarks' index
				var bf: float = _bf_road_gap(q)
				worst = minf(worst, bf)
				if absf(minf(bf, 4.0) - lm.road_gap(q, 4.0)) > 0.01 or absf(minf(_bf_building_gap(q), 6.0) - lm.building_gap(q, 6.0)) > 0.01:
					index_disagrees.append("%s at (%.1f, %.1f)" % [str(lm.get_path_to(cs)), q.x, q.y])
				if _bf_building_gap(q, Landmarks.EAGLE_PLINTH_ID) < 0.0:
					inside = true
			var why: String = ""
			if worst < 0.0:
				why += " on a road, apron or footway (%.1f m)" % worst
			if inside:
				why += " inside a building footprint"
			if lm.anchor_gap(p) < Landmarks.ANCHOR_CLEAR_M:
				why += " near an anchor (%.1f m)" % lm.anchor_gap(p)
			if lm.cine_gap(p) < Landmarks.CINE_CLEAR_M:
				why += " near a stage (%.1f m)" % lm.cine_gap(p)
			if why != "":
				bad_col.append("%s at (%.1f, %.1f)%s" % [str(lm.get_path_to(cs)), p.x, p.y, why])
		if n is GeometryInstance3D:
			var gi := n as GeometryInstance3D
			if gi.visibility_range_end <= 0.0:
				bad_vis.append(str(lm.get_path_to(gi)))
			var lb := AABB()
			if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
				lb = (gi as MeshInstance3D).mesh.get_aabb()
			elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh != null:
				lb = (gi as MultiMeshInstance3D).multimesh.get_aabb()     # the palm groves
			if lb.size != Vector3.ZERO:
				var bb: AABB = _wx(gi) * lb
				var rect := Rect2(Vector2(bb.position.x, bb.position.z), Vector2(bb.size.x, bb.size.z))
				for q: Vector2 in NightRoads.cine_clear_points():
					var cl := Vector2(clampf(q.x, rect.position.x, rect.end.x), clampf(q.y, rect.position.y, rect.end.y))
					if cl.distance_to(q) < Landmarks.CINE_CLEAR_M:
						bad_cine.append("%s (%.1f m)" % [str(lm.get_path_to(gi)), cl.distance_to(q)])
						break
			if String(gi.name).begins_with("Glow") or String(gi.name).ends_with("Glow"):
				if not gi.is_in_group(&"vice_neon") or gi.visible:
					bad_glow.append(str(lm.get_path_to(gi)))
	_check(shapes == lm.collider_count, "collider count matches the shapes (%d)" % shapes)
	_check(bad_col.is_empty(), "every collider is off the roads, footways and footprints (checked on MapData directly), 8 m from anchors, 45 m from stages: %s" % str(bad_col))
	_check(index_disagrees.is_empty(), "the landmarks' map index agrees with the brute-force checker at every collider: %s" % str(index_disagrees))
	_check(lm.unindexed_queries == 0, "no map query reached past the index (%d)" % lm.unindexed_queries)
	_check(bad_vis.is_empty(), "every mesh has a visibility range: %s" % str(bad_vis))
	_check(bad_cine.is_empty(), "no mesh within 45 m of a baked cinematic stage: %s" % str(bad_cine))
	_check(bad_glow.is_empty(), "night overlays are in vice_neon and hidden at build: %s" % str(bad_glow))
	var src: String = FileAccess.get_file_as_string("res://scripts/city/Landmarks.gd")
	for fn: String in ["func _process(", "func _physics_process(", "set_process(true", "set_physics_process(true"]:
		if src.contains(fn):
			ticking.append(fn)
	_check(not src.is_empty() and ticking.is_empty(), "nothing processes per frame (no _process / _physics_process in the script): %s" % str(ticking))


# The independent checker: plain distances over every road and building of MapData (no grid, no site filter).
var _bf_roads: Array = []    # [PackedVector2Array, clearance (half carriageway + kerb + apron, or half ribbon), Rect2]
var _bf_blds: Array = []     # [PackedVector2Array, Rect2, id]


func _bf_prepare(md: MapData) -> void:
	for rd: Dictionary in md.roads():
		var pts: PackedVector2Array = MapData.poly(rd.get("points", []))
		if pts.size() < 2:
			continue
		var clear: float = float(rd.get("width", 4.0)) * 0.5
		if int(rd.get("lanes", 0)) > 0:
			clear += float(rd.get("walk", Landmarks.APRON_DEFAULT)) + Landmarks.KERB_W
		var r := Rect2(pts[0], Vector2.ZERO)
		for q: Vector2 in pts:
			r = r.expand(q)
		_bf_roads.append([pts, clear, r.grow(clear)])
	for b: Dictionary in md.buildings():
		var ring: PackedVector2Array = MapData.poly(b.get("outer", []))
		if ring.size() < 3:
			continue
		var r := Rect2(ring[0], Vector2.ZERO)
		for q: Vector2 in ring:
			r = r.expand(q)
		_bf_blds.append([ring, r, int(b.get("id", 0))])


## Clearance from p to the nearest road surface (negative = on it); INF far from every road.
func _bf_road_gap(p: Vector2) -> float:
	var best: float = INF
	for r: Array in _bf_roads:
		if not (r[2] as Rect2).grow(10.0).has_point(p):
			continue
		var pts: PackedVector2Array = r[0]
		for i: int in range(pts.size() - 1):
			best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])) - float(r[1]))
	return best


## Distance from p to the nearest building wall (negative inside), skipping building `skip`; INF far from all.
func _bf_building_gap(p: Vector2, skip: int = -1) -> float:
	var best: float = INF
	for b: Array in _bf_blds:
		if int(b[2]) == skip or not (b[1] as Rect2).grow(10.0).has_point(p):
			continue
		var ring: PackedVector2Array = b[0]
		var d: float = INF
		for i: int in range(ring.size()):
			d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, ring[i], ring[(i + 1) % ring.size()])))
		if Geometry2D.is_point_in_polygon(p, ring):
			d = -d
		best = minf(best, d)
	return best


## The transform of n in the map frame (the Landmarks node sits at the origin; works outside the tree).
func _wx(n: Node3D) -> Transform3D:
	var t: Transform3D = n.transform
	var p: Node = n.get_parent()
	while p != null and p is Node3D:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t


## Map points covering a collision shape's footprint (a grid of at most 1.5 m on boxes, a ring on cylinders).
func _footprint(cs: CollisionShape3D) -> PackedVector2Array:
	var out := PackedVector2Array()
	var xf: Transform3D = _wx(cs)
	if cs.shape is BoxShape3D:
		var s: Vector3 = (cs.shape as BoxShape3D).size
		var nx: int = maxi(1, ceili(s.x / 1.5))
		var nz: int = maxi(1, ceili(s.z / 1.5))
		for i: int in range(nx + 1):
			for j: int in range(nz + 1):
				var w: Vector3 = xf * Vector3(-s.x * 0.5 + s.x * float(i) / float(nx), 0.0, -s.z * 0.5 + s.z * float(j) / float(nz))
				out.append(Vector2(w.x, w.z))
	elif cs.shape is CylinderShape3D:
		var r: float = (cs.shape as CylinderShape3D).radius
		out.append(Vector2(xf.origin.x, xf.origin.z))
		for k: int in range(8):
			var a: float = TAU * float(k) / 8.0
			out.append(Vector2(xf.origin.x + cos(a) * r, xf.origin.z + sin(a) * r))
	else:
		out.append(Vector2(xf.origin.x, xf.origin.z))
	return out


# ---------------------------------------------------------------------------------------------------------------- C
func _gate(md: MapData) -> void:
	var f: Node3D = lm.get_node_or_null("Gate")
	if f == null:
		return
	var g: Array = md.landmark("vgp_gate")
	var key := Vector2(float(g[0]), float(g[1]))
	var at := Vector2(f.position.x, f.position.z)
	var slide: float = float(f.get_meta("gate_slide_m", -1.0))
	print("  gate at (%.1f, %.1f), slid %.1f m along Cầu Vồng 5 from the key" % [at.x, at.y, slide])
	_check(slide == 0.0 and at.distance_to(key) < 0.01, "the gate stands at vgp_gate, no slide (%.1f m off)" % at.distance_to(key))
	var a: Vector2 = Landmarks.map_point(f, Vector3(-Landmarks.GATE_HALF_SPAN, 0, 0))
	var b: Vector2 = Landmarks.map_point(f, Vector3(Landmarks.GATE_HALF_SPAN, 0, 0))
	_check(absf(a.distance_to(b) - 24.0) < 0.01, "pylons 24 m apart")
	_check(_bf_building_gap(a) >= Landmarks.GATE_PYLON_CLEAR and _bf_building_gap(b) >= Landmarks.GATE_PYLON_CLEAR, "both pylons clear of footprints (MapData directly: %.1f, %.1f m)" % [_bf_building_gap(a), _bf_building_gap(b)])
	var rd: Dictionary = lm.nearest_road(at)
	_check(not rd.is_empty() and int(rd["id"]) == 1034992776 and float(rd["dist"]) < 1.0, "the gate spans Cầu Vồng 5 on its centreline")
	_check(Landmarks.GATE_GEM_Y - Landmarks.GATE_BEAM.y * 0.5 >= 7.69, "7.7 m clear under the beam")
	_check(lm.texts.has("VINHOMES GRAND PARK"), "VINHOMES GRAND PARK on the beam")
	var t: MeshInstance3D = f.get_node_or_null("TextOut") as MeshInstance3D
	_check(t != null and f.get_node_or_null("TextIn") != null, "the name on both faces")
	if t != null:
		var bb: AABB = t.mesh.get_aabb()
		var wide: float = bb.size.x * t.transform.basis.x.length()
		_check(bb.size.y > 0.9 and bb.size.y < 1.6 and wide > 8.0 and wide < 17.0, "letters about 1.1 m tall, the name fits between the caps (%s, %.1f m wide)" % [str(bb.size), wide])
	_check(f.get_node_or_null("Glow") != null, "the facets glow at night")


func _mall(_md: MapData) -> void:
	var f: Node3D = lm.get_node_or_null("MallFront")
	if f == null:
		return
	var depth: float = float(f.get_meta("plaza_depth_m", 0.0))
	var dz: float = float(f.get_meta("canopy_depth_m", 0.0))
	print("  mall plaza %.0f m deep, canopy %.0f m" % [depth, dz])
	_check(depth >= 6.0, "the mall plaza is at least 6 m deep (%.0f)" % depth)
	var out_p: Vector2 = Landmarks.map_point(f, Vector3(0, 0, -3.0))
	var in_p: Vector2 = Landmarks.map_point(f, Vector3(0, 0, 3.0))
	_check(lm.building_gap(out_p, 6.0) > 0.0 and lm.building_gap(in_p, 6.0) <= 0.0, "the canopy hangs outside the mall, its back on the wall")
	_check(lm.texts.has("VinMall Grand Park"), "VinMall Grand Park over the canopy")
	var t: MeshInstance3D = f.get_node_or_null("Text") as MeshInstance3D
	if t != null:
		_check(absf(t.mesh.get_aabb().size.y - Landmarks.MALL_TEXT_H) < 1.0, "the mall letters about 2.4 m tall (%.2f)" % t.mesh.get_aabb().size.y)
	_check(f.get_node_or_null("Atlas") != null, "the poster banners on the wall")
	var col: StaticBody3D = f.get_node_or_null("Col") as StaticBody3D
	_check(col != null and col.get_child_count() == 4, "four canopy columns collide")


func _arch(md: MapData) -> void:
	var f: Node3D = lm.get_node_or_null("D2AArch")
	if f == null:
		return
	var a: Array = md.landmark("d2a_arch")
	var at := Vector2(f.position.x, f.position.z)
	var slid: float = float(f.get_meta("slide_m", -1.0))
	print("  arch at (%.1f, %.1f), slid %.0f m" % [at.x, at.y, slid])
	_check(at.distance_to(Vector2(float(a[0]), float(a[1]))) <= 12.0, "the arch within 12 m of d2a_arch")
	_check(slid >= 0.0, "both arch posts found clear ground")
	var mall: Node3D = lm.get_node_or_null("MallFront")
	if mall != null:
		var dz: float = float(mall.get_meta("canopy_depth_m", 0.0))
		var near: float = INF
		for k: int in range(4):
			var x: float = lerpf(-Landmarks.MALL_CANOPY_W * 0.5 + 1.5, Landmarks.MALL_CANOPY_W * 0.5 - 1.5, float(k) / 3.0)
			var col: Vector2 = Landmarks.map_point(mall, Vector3(x, 0, -dz + 0.6))
			for sx: float in [-Landmarks.ARCH_HALF, Landmarks.ARCH_HALF]:
				near = minf(near, col.distance_to(Landmarks.map_point(f, Vector3(sx, 0, 0))))
		_check(near >= 3.0, "the arch posts stand clear of the mall canopy columns (%.1f m)" % near)
	var h: Node3D = lm.get_node_or_null("D2AHoarding")
	if h != null:
		print("  hoarding: %d runs, %.0f m" % [int(h.get_meta("runs", 0)), float(h.get_meta("metres", 0.0))])
		_check(float(h.get_meta("metres", 0.0)) >= 30.0, "at least 30 m of ivy hoarding on D2A")


func _glory(md: MapData) -> void:
	var f: Node3D = lm.get_node_or_null("GlorySign")
	if f == null:
		return
	var front: Vector2 = Landmarks.map_point(f, Vector3(0, 0, -3.0))
	var back: Vector2 = Landmarks.map_point(f, Vector3(0, 0, 3.0))
	var rf: Dictionary = lm.nearest_road(front)
	var rb: Dictionary = lm.nearest_road(back)
	_check(not rf.is_empty() and not rb.is_empty() and float(rf["dist"]) < float(rb["dist"]), "the Glory Heights face looks at the road")
	_check(f.get_node_or_null("Atlas") != null and f.get_node_or_null("GlowAtlas") != null, "the gold letters, lit at night")
	_check(md.landmark("glory_sign") is Array, "glory_sign key present")


func _eagle() -> void:
	var f: Node3D = lm.get_node_or_null("GoldenEagle")
	if f == null:
		return
	print("  eagle: %d jets, %d palms" % [int(f.get_meta("jets", 0)), int(lm.get_node("EaglePalms").get_meta("count", 0)) if lm.has_node("EaglePalms") else 0])
	_check(int(f.get_meta("jets", 0)) >= 6, "at least 6 of the 8 jets stand in the lake")
	var b: MeshInstance3D = f.get_node_or_null("Body") as MeshInstance3D
	if b != null:
		var top: float = b.mesh.get_aabb().end.y
		print("  eagle tops out at %.1f m" % top)
		_check(top >= 13.0 and top <= 16.0, "the eagle tops out at about 15 m (SV5.3 12-15 m): %.1f m" % top)
	var w: MeshInstance3D = f.get_node_or_null("Water") as MeshInstance3D
	_check(w != null and w.mesh.surface_get_material(0) is ShaderMaterial and ((w.mesh.surface_get_material(0) as ShaderMaterial).shader.code.contains("TIME")), "the jets move on the shader clock")
	_check(lm.has_node("EaglePalms") and int(lm.get_node("EaglePalms").get_meta("count", 0)) >= 80, "80 or more date palms round the lake")
	_check(lm.has_node("EaglePalms/Glow"), "the palms have night uplights")
	_check(lm.texts.has("GOLDEN EAGLE"), "GOLDEN EAGLE at the water's edge")


func _oasis() -> void:
	var f: Node3D = lm.get_node_or_null("Oasis")
	if f == null:
		return
	print("  oasis: %d kiosks, %d palms" % [int(f.get_meta("kiosks", 0)), int(lm.get_node("OasisPalms").get_meta("count", 0)) if lm.has_node("OasisPalms") else 0])
	_check(int(f.get_meta("kiosks", 0)) == 2, "two thatched kiosks")
	_check(lm.has_node("OasisPalms") and int(lm.get_node("OasisPalms").get_meta("count", 0)) >= 10, "10 or more palms round the deck")
	_check(f.get_node_or_null("Water") != null, "the fountain tower pours water")
	_check(lm.texts.has("The Oasis"), "The Oasis on the stone sign")


func _depot() -> void:
	var f: Node3D = lm.get_node_or_null("Depot")
	if f == null:
		return
	print("  depot: %d buses, office %s, fence %.0f m" % [int(f.get_meta("buses", 0)), str(f.get_meta("office", null)), float(lm.get_node("DepotFence").get_meta("metres", 0.0)) if lm.has_node("DepotFence") else 0.0])
	_check(int(f.get_meta("buses", 0)) == 8, "eight buses in the bays")
	_check(lm.get_node_or_null("Buses") == null and f.get_node_or_null("Body") != null, "the buses are part of the depot's one Body mesh")
	_check(f.has_meta("office"), "the depot office stands in the yard")
	_check(lm.has_node("DepotFence") and float(lm.get_node("DepotFence").get_meta("metres", 0.0)) >= 80.0, "80 m or more of hedge and fence")


func _lumiere() -> void:
	var f: Node3D = lm.get_node_or_null("Lumiere")
	if f == null:
		return
	print("  lumiere at (%.1f, %.1f)" % [f.position.x, f.position.z])
	_check(Vector2(f.position.x, f.position.z).distance_to(Landmarks.LUMIERE_KEY) <= 25.0, "the Lumière entrance within 25 m of its D1 point")
	_check(lm.texts.has("LUMIÈRE\nBOULEVARD"), "LUMIÈRE BOULEVARD on the monolith")   # an escape: a CRLF checkout turns a raw line break into \r\n
	var col: StaticBody3D = f.get_node_or_null("Col") as StaticBody3D
	_check(col != null and col.get_child_count() == 2, "the monolith and the guardhouse collide")
	var front: Vector2 = Landmarks.map_point(f, Vector3(-6.0, 0, 3.0))
	var back: Vector2 = Landmarks.map_point(f, Vector3(-6.0, 0, -3.0))
	_check(lm.road_gap(front, 30.0) < lm.road_gap(back, 30.0), "the monolith's lettered face looks at D1")


func _rainbow() -> void:
	for n: String in ["Falls0", "Falls1"]:
		var f: Node3D = lm.get_node_or_null(n)
		if f == null:
			continue
		var r: MeshInstance3D = f.get_node_or_null("Rainbow") as MeshInstance3D
		_check(r != null and (r.mesh.surface_get_material(0) as ShaderMaterial).shader.code.contains("TIME"), "%s: the rainbow strips run on the shader clock" % n)
		_check(r != null and r.is_in_group(&"vice_neon") and not r.visible, "%s: the rainbow strips light at night only" % n)
		_check(f.get_node_or_null("Water") != null, "%s: a water sheet falls into the pond" % n)
	var a: Node3D = lm.get_node_or_null("Falls0")
	var b: Node3D = lm.get_node_or_null("Falls1")
	if a != null and b != null:
		var fa: Vector3 = -a.transform.basis.z
		var fb: Vector3 = -b.transform.basis.z
		_check(fa.dot(fb) < -0.5, "the two waterfalls face each other across the pond")
	var p: Node3D = lm.get_node_or_null("RainbowPlaza")
	if p != null:
		print("  rainbow plaza %.0f m at (%.1f, %.1f)" % [float(p.get_meta("size_m", 0.0)), p.position.x, p.position.z])
		_check(float(p.get_meta("size_m", 0.0)) >= 12.0, "the gym plaza is at least 12 m square")


func _route_pieces(md: MapData) -> void:
	var isl: Node3D = lm.get_node_or_null("BeverlyIsland")
	if isl != null:
		var at := Vector2(isl.position.x, isl.position.z)
		print("  Beverly island at (%.1f, %.1f), %.1f m from the route start" % [at.x, at.y, at.distance_to(Landmarks.ROUTE_START)])
		_check(isl.get_node_or_null("Col") == null, "the drop-off island has no collider")
		_check(at.distance_to(Landmarks.ROUTE_START) <= 40.0, "the island within 40 m of the route start")
	var mast: Node3D = lm.get_node_or_null("TelecomMast")
	if mast != null:
		print("  mast moved %.1f m off the key to clear ground" % float(mast.get_meta("moved_m", 0.0)))
		var mp := Vector2(mast.position.x, mast.position.z)
		_check(_bf_building_gap(mp) >= 4.0, "the mast stands 4 m or more from the buildings (MapData directly: %.1f m)" % _bf_building_gap(mp))
		_check(mast.get_node_or_null("Glow") != null, "the red light on top at night")
	var g: Node3D = lm.get_node_or_null("D1Gantry")
	if g != null:
		var xs: Array = g.get_meta("posts", [])
		var c := Vector2(g.position.x, g.position.z)
		var rd: Dictionary = lm.nearest_road(c, 5.0)
		_check(not rd.is_empty() and int(rd["id"]) == 261043958, "the gantry spans D1 (261043958)")
		_check(float(g.get_meta("clear_m", 0.0)) >= 5.0, "5 m clear under the gantry board")
		for x: Variant in xs:
			var q: Vector2 = Landmarks.map_point(g, Vector3(float(x), 0, 0))
			_check(_bf_road_gap(q) >= 0.2, "gantry post at %.1f m stands off the carriageway and its apron" % float(x))
		var gk: Array = md.landmark("d1_gantry")
		var fwd := Vector2(-sin(deg_to_rad(float(gk[2]))), -cos(deg_to_rad(float(gk[2]))))
		var gb: Vector3 = -g.transform.basis.z
		_check(Vector2(gb.x, gb.z).dot(fwd) > 0.99, "the board faces the oncoming route traffic")


# ---------------------------------------------------------------------------------------------------------------- D
func _keepout(md: MapData) -> void:
	var t0: int = Time.get_ticks_usec()
	var ko: Array = Landmarks.keepout(md)
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	print("  keepout: %d discs in %.1f ms (cached afterwards)" % [ko.size(), ms])
	print("  keepout discs: ", ko)
	var shaped: bool = true
	for k: Variant in ko:
		if not (k is Array and (k as Array).size() == 2 and k[0] is Vector2 and float(k[1]) > 0.0):
			shaped = false
	_check(shaped and ko.size() >= 12, "keepout() returns [Vector2, radius] discs, one or more per landmark")
	_check(Landmarks.keepout(md).size() == ko.size(), "keepout() is cached per map")
	var gate: Node3D = lm.get_node_or_null("Gate")
	if gate != null:
		var gp := Vector2(gate.position.x, gate.position.z)
		var r: float = _disc_r(ko, gp)
		_check(r >= Landmarks.GATE_HALF_SPAN + Landmarks.GATE_GEM_R, "the gate disc covers the span and the caps (r %.0f)" % r)
	var want: Dictionary = {}
	var f: Node3D = lm.get_node_or_null("Lumiere")
	if f != null:
		want["the Lumière monolith"] = Landmarks.map_point(f, Vector3(-6.0, 0.0, 0.0))
	f = lm.get_node_or_null("MallFront")
	if f != null:
		want["the mall canopy"] = Landmarks.map_point(f, Vector3(0.0, 0.0, -4.0))
	for n: String in ["GoldenEagle", "EagleName", "D2AArch", "GlorySign", "OasisSign", "TelecomMast", "BeverlyIsland"]:
		var nd: Node3D = lm.get_node_or_null(n)
		if nd != null:
			want[n] = Vector2(nd.position.x, nd.position.z)
	f = lm.get_node_or_null("D1Gantry")
	if f != null:
		for x: float in f.get_meta("posts", []):
			want["gantry post %.1f" % x] = Landmarks.map_point(f, Vector3(x, 0.0, 0.0))
	var missed: Array[String] = []
	for k: String in want:
		if _disc_r(ko, want[k]) <= 0.0:
			missed.append(k)
	_check(missed.is_empty(), "every built landmark sits inside a keep-out disc (missed: %s)" % str(missed))
	# integrator line (MapBuilder._palm_context): free roam's palms (opts landmarks) keep off the discs; Màn 1's do not change
	var fr: Dictionary = {"palms": true, "palm_colliders": true, "lod": 1, "landmarks": true}
	var inside: int = 0
	for p: Vector3 in MapBuilder.palm_points(md, "corridor", fr) + MapBuilder.palm_points(md, "vinhomes", fr):
		for k: Variant in ko:
			if Vector2(p.x, p.z).distance_to(k[0]) < float(k[1]):
				inside += 1
				break
	_check(inside == 0, "free roam: no palm inside a landmark keep-out disc (%d)" % inside)
	var fr_off: Dictionary = fr.duplicate()
	fr_off["landmarks"] = false
	_check(MapBuilder.palm_points(md, "vinhomes", fr) != MapBuilder.palm_points(md, "vinhomes", fr_off), "opts landmarks takes palms out of the discs")
	var rm: String = FileAccess.get_file_as_string("res://scripts/RoadManager.gd")
	_check(rm != "" and not rm.contains("\"landmarks\""), "Màn 1's RoadManager never passes opts landmarks: its palms stay as they were")
	var en: Node3D = lm.get_node_or_null("EagleName")
	if en != null:          # the view disc on the road edge in front of the name, toward the column
		var view: bool = false
		for k: Array in ko:
			var c: Vector2 = k[0]
			if float(k[1]) >= Landmarks.KEEP_EAGLE_VIEW_R and c.distance_to(Vector2(en.position.x, en.position.z)) < 80.0 and lm.road_gap(c, 3.0) < 0.5:
				view = true
		_check(view, "a view disc on the road edge in front of GOLDEN EAGLE")


## The radius of the first disc holding q (0 when none).
func _disc_r(ko: Array, q: Vector2) -> float:
	for k: Array in ko:
		if (k[0] as Vector2).distance_to(q) <= float(k[1]):
			return float(k[1])
	return 0.0


## W11 look3: the glow materials follow the [F10] night set.
func _glow_follows_f10() -> void:
	var saved: String = LookSwitch.night_set
	var n: int = 0
	for id: String in LookSwitch.NIGHT_SETS.keys():
		_check(LookSwitch.pick("night", id, false), "night set %s" % id)
		n = 0
		for m: Variant in Landmarks._mats.values():
			if m is ShaderMaterial and (m as ShaderMaterial).has_meta(Landmarks.META_K):
				n += 1
				var want: float = float(LookSwitch.NIGHT_SETS[id]["signs"]) * float((m as ShaderMaterial).get_meta(Landmarks.META_K))
				_check(is_equal_approx(float((m as ShaderMaterial).get_shader_parameter("energy")), want), "set %s: a landmark glow at %.2f" % [id, want])
	_check(n >= 4, "%d glow materials follow the night set" % n)
	LookSwitch.pick("night", saved, false)


func _atlas() -> void:
	var src: String = FileAccess.get_file_as_string("res://generate_landmark_textures.py")
	var re := RegEx.new()
	re.compile("\"(\\w+)\": \\((\\d+), (\\d+), (\\d+), (\\d+)\\)")
	var py: Dictionary = {}
	for m: RegExMatch in re.search_all(src):
		py[m.get_string(1)] = [int(m.get_string(2)), int(m.get_string(3)), int(m.get_string(4)), int(m.get_string(5))]
	_check(py.size() == Landmarks.ATLAS_CELLS.size(), "the generator has %d cells (%d)" % [Landmarks.ATLAS_CELLS.size(), py.size()])
	for k: String in Landmarks.ATLAS_CELLS.keys():
		_check(py.get(k, []) == Landmarks.ATLAS_CELLS[k], "atlas cell %s agrees" % k)
	var a: Texture2D = FPTUCampusBuilder.load_texture(Landmarks.TEX_ATLAS)
	var e: Texture2D = FPTUCampusBuilder.load_texture(Landmarks.TEX_ATLAS_E)
	_check(a != null and a.get_width() == 1024 and a.get_height() == 1024, "landmark_atlas.png is 1024 px")
	_check(e != null and e.get_width() == 512 and e.get_height() == 512, "landmark_atlas_e.png is 512 px")
