# File: res://tests/test_park_life.gd
# Headless test of ParkLife (wave "phố thật", stream parks; plan docs/superpowers/plans/2026-11-19-rs-parks.md):
#   A: the 15 super trees on `light_trees` (3 x 17 m, the rest 13 / 9 m as the data says), a trunk collider each, the
#      LightPark mesh (<= 3 surfaces, a visibility range), the night overlay in "vice_neon" with the shared glow shader,
#      the "cây đèn" sets (A 1.6, B 2.4 default, C 3.2), nothing within 45 m of a baked cinematic stage;
#   B: around the trees: 30 bollards, 12 lamps, 6 statues, 8 lantern trees, all clear of roads, footways, buildings,
#      water and the night market;
#   C: the central lawn: path ring, 37 date palms, 4 floodlight masts, the big top 25 m clear of every carriageway;
#   D: the beach: sand along the lake edge (100 to 320 m), palms, six kayaks, all off roads;
#   E: VinWonders: wave pool, 5 tube-slide towers, the rainbow slide, the fan, the ride line posts, all off roads;
#   F: the golf range: 36 bays, net poles, one shed collider;
#   G: budgets: at most 30 collision shapes, mesh nodes carry a visibility range, the build time, no script per frame.
# Run:  bash tools/gdtest.sh tests/test_park_life.gd
extends SceneTree

const BUILD_BUDGET_MS: float = 400.0     # the brief's limit is +150 ms on free roam; this is a loose guard on a shared laptop

var fails: Array[String] = []
var md: MapData
var pl: ParkLife


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	md = MapData.load_default()
	var holder := Node3D.new()
	root.add_child(holder)
	pl = ParkLife.new()
	holder.add_child(pl)
	pl.build(md)
	print("  build %.1f ms, %d shapes, kinds %s" % [pl.build_ms, pl.shapes, str(pl.placed.keys())])
	_part_a()
	_part_b()
	_part_c()
	_part_d()
	_part_e()
	_part_f()
	_part_g()
	if fails.is_empty():
		print("SUCCESS: park life: super trees, glow overlay, sets, clearances and budgets")
		quit(0)
	else:
		print("FAILED: %d checks: %s" % [fails.size(), "; ".join(fails)])
		quit(1)


func _pts(kind: String) -> Array:
	return pl.placed.get(kind, [])


func _xz(p: Variant) -> Vector2:
	if p is Vector3:
		return Vector2((p as Vector3).x, (p as Vector3).z)
	return p


func _part_a() -> void:
	var beds: Array = md.landmark("light_trees")
	var trees: Array = _pts("tree")
	_check(trees.size() == 15 and beds.size() == 15, "15 super trees (got %d)" % trees.size())
	var big: int = 0
	for i: int in range(mini(trees.size(), beds.size())):
		var t: Vector3 = trees[i]
		_check(is_equal_approx(t.y, float(beds[i][3])), "tree %d height %.1f matches the data" % [i, t.y])
		if t.y >= 16.0:
			big += 1
		_check(pl.road_gap(Vector2(t.x, t.z)) > 0.0, "tree %d off every carriageway" % i)
	_check(big == 3, "three 17 m trees (got %d)" % big)
	var lp: Node = pl.get_node_or_null("LightPark")
	_check(lp is MeshInstance3D, "LightPark mesh built")
	if lp is MeshInstance3D:
		var mi := lp as MeshInstance3D
		_check(mi.mesh.get_surface_count() <= 3, "LightPark has at most 3 surfaces")
		_check(mi.visibility_range_end > 0.0, "LightPark has a visibility range")
	var g: MeshInstance3D = pl.glow
	_check(g != null and g.is_in_group(ViceStyle.NEON_GROUP), "ParkGlow overlay in vice_neon")
	if g != null:
		_check(g.mesh.get_surface_count() == 1, "one glow surface")
		_check(g.mesh.surface_get_material(0) == ParkLife.glow_material(), "the shared glow material")
		_check(not g.visible, "glow hidden until ViceStyle shows the night layer")
	var mat: ShaderMaterial = ParkLife.glow_material()
	_check(ParkLife.tree_set == ParkLife.TREE_DEFAULT and ParkLife.TREE_DEFAULT == "B", "default set B")
	_check(is_equal_approx(float(mat.get_shader_parameter("tree_energy")), 2.4), "B = 2.4")
	_check(ParkLife.pick("C") and is_equal_approx(float(mat.get_shader_parameter("tree_energy")), 3.2), "C = 3.2")
	_check(ParkLife.next_set() == "A", "C -> A")
	_check(ParkLife.pick("A") and is_equal_approx(float(mat.get_shader_parameter("tree_energy")), 1.6), "A = 1.6")
	_check(not ParkLife.pick("D"), "unknown set refused")
	_check(ParkLife.describe() == "LOOK · cây đèn A · 1,6", "label text (%s)" % ParkLife.describe())
	_check(LookSwitch.pick("tree", "C", false) and ParkLife.tree_set == "C", "LookSwitch row: tree set C")
	_check(not LookSwitch.pick("tree", "Z", false) and ParkLife.tree_set == "C", "LookSwitch refuses an unknown tree set")
	ParkLife.pick("B")
	var lpk: Array = md.landmark("light_park")
	_check(ParkLife.near(Vector2(float(lpk[0]), float(lpk[1])) + Vector2(100, 0)), "near the Light Park")
	_check(not ParkLife.near(Vector2(0, 0)), "not near at the campus")
	_check(ParkLife.near(Vector2(3700.0, 140.0)), "near at the rs_lightpark camera")
	var me: Array = md.landmark("mall_entrance")
	_check(not ParkLife.near(Vector2(float(me[0]), float(me[1]))), "the mall entrance keeps the city night sets")
	_check(not ParkLife.near(Vector2(3570.0, -110.0)), "the rs_mall camera keeps the city night sets")
	var nm: Array = md.landmark("night_market")
	var lpc := Vector2(float(lpk[0]), float(lpk[1]))
	var nm_near := Vector2(clampf(lpc.x, float(nm[0]), float(nm[2])), clampf(lpc.y, float(nm[1]), float(nm[3])))
	_check(not ParkLife.near(nm_near), "the whole night market keeps the city night sets (nearest corner %.1f m)" % lpc.distance_to(nm_near))


## Every piece of `kind` is at least `margin` clear of roads, footways, buildings, water, the night market.
func _all_free(kind: String, margin: float, allow: Array = []) -> void:
	for p: Variant in _pts(kind):
		_check(pl.spot_free(_xz(p), margin, allow), "%s at %s is clear" % [kind, str(_xz(p))])


func _part_b() -> void:
	_check(_pts("bollard").size() == 30, "30 bollards (got %d)" % _pts("bollard").size())
	_check(_pts("lamp").size() == 12, "12 post-top lamps (got %d)" % _pts("lamp").size())
	_check(_pts("statue").size() == 6, "6 statues (got %d)" % _pts("statue").size())
	_check(_pts("lantern").size() == 8, "8 lantern trees (got %d)" % _pts("lantern").size())
	_check(_pts("flowerbed").size() >= 5, "curved red beds (got %d)" % _pts("flowerbed").size())
	_check(_pts("plaza").size() == 1, "the paved plaza")
	for k: String in ["bollard", "lamp", "statue", "lantern"]:
		_all_free(k, 0.2)
	var beds: Array = md.landmark("light_trees")
	for p: Variant in _pts("statue") + _pts("lamp"):
		for b: Array in beds:
			_check(_xz(p).distance_to(Vector2(float(b[0]), float(b[1]))) > float(b[2]) + 0.5, "lamp / statue off a bed")


func _part_c() -> void:
	var lw: Array = md.landmark("central_lawn")
	var c := Vector2(float(lw[0]), float(lw[1]))
	var palms: int = _pts("lawn_palm").size()
	_check(palms >= 30 and palms <= 37, "about 37 lawn palms (got %d)" % palms)
	_check(_pts("mast").size() == 4, "4 floodlight masts (got %d)" % _pts("mast").size())
	_check(_pts("big_top").size() == 1, "the big top")
	_check(_pts("carousel").size() == 1 and _pts("teepee").size() == 1, "carousel and teepee")
	for p: Variant in _pts("big_top"):
		var q: Vector2 = _xz(p)
		_check(q.y > c.y + float(lw[2]), "big top south of the lawn")
		_check(pl.carriage_gap(q) >= ParkLife.TENT_ROAD_CLEAR + ParkLife.TENT_R,
				"big top 25 m clear of every carriageway (edge gap %.1f m)" % (pl.carriage_gap(q) - ParkLife.TENT_R))
		_check(pl.spot_free(q, ParkLife.TENT_R), "big top footprint clear")
		_check(pl.road_gap(q) - ParkLife.TENT_R > 0.0, "big top edge off every road, footway and apron (%.1f m)" % (pl.road_gap(q) - ParkLife.TENT_R))
	# a margin above the grid's MAX_MARGIN_M is still honoured: a spot just beyond 12 m of a road but inside 18 m
	var probe: Vector2 = _probe_near_road(15.0)
	if _check(probe != Vector2.INF, "a probe point 15 m from a road edge"):
		_check(pl.spot_free(probe, 1.0) and not pl.spot_free(probe, ParkLife.TENT_R), "spot_free honours an 18 m margin")
	for k: String in ["lawn_palm", "mast", "carousel", "teepee"]:
		_all_free(k, 0.5)
	var lawn: Node = pl.get_node_or_null("Lawn")
	_check(lawn is MeshInstance3D and (lawn as MeshInstance3D).mesh.get_surface_count() <= 3, "Lawn mesh, <= 3 surfaces")
	_check(pl.get_node_or_null("LawnPalms") is MultiMeshInstance3D, "lawn palms as one MultiMesh")


## A point `gap` m from the nearest road edge (kerb and apron included) in the park, Vector2.INF when none is found.
func _probe_near_road(gap: float) -> Vector2:
	var lw: Array = md.landmark("central_lawn")
	var c := Vector2(float(lw[0]), float(lw[1]))
	for k: int in range(72):
		var dir := Vector2.from_angle(TAU * float(k) / 72.0)
		var lo: float = 0.0
		var hi: float = 400.0
		if pl.road_gap(c + dir * hi) > 0.0:
			continue
		for _i: int in range(40):
			var mid: float = (lo + hi) * 0.5
			if pl.road_gap(c + dir * mid) > gap:
				lo = mid
			else:
				hi = mid
		var p: Vector2 = c + dir * lo
		if absf(pl.road_gap(p) - gap) < 0.2 and pl.spot_free(p, 1.0):
			return p
	return Vector2.INF


func _part_d() -> void:
	var lens: Array = _pts("beach_len")
	_check(lens.size() == 1, "beach built")
	if lens.size() == 1:
		print("  D: beach %.0f m, %d palms, %d kayaks" % [float(lens[0]), _pts("beach_palm").size(), _pts("kayak").size()])
		_check(float(lens[0]) >= 100.0 and float(lens[0]) <= 320.0, "beach length 100 to 320 m (%.0f)" % float(lens[0]))
	_check(_pts("kayak").size() == 6, "six kayaks (got %d)" % _pts("kayak").size())
	_check(_pts("beach_palm").size() >= 12, "coconut palms behind the beach (got %d)" % _pts("beach_palm").size())
	_check(md.landmark("footbridge") == null, "no footbridge in the data (skipped, reported)")
	_all_free("beach_palm", 1.0)
	_all_free("sand", 1.0)
	_check(pl.get_node_or_null("BeachPalms") is MultiMeshInstance3D, "beach palms as one MultiMesh")


func _part_e() -> void:
	_check(_pts("wave_pool").size() >= 1, "the wave-pool decal")
	_check(_pts("slide_tower").size() == 5, "5 tube-slide towers (got %d)" % _pts("slide_tower").size())
	_check(_pts("rainbow_slide").size() == 1, "the rainbow slide")
	_check(_pts("fan").size() == 1, "the rainbow fan")
	_check(_pts("ride_post").size() >= 10, "ride line posts (got %d)" % _pts("ride_post").size())
	_check(_pts("ride_len").size() == 1 and is_equal_approx(float(_pts("ride_len")[0]), 120.0), "a 120 m ride line")
	_all_free("slide_tower", 2.5)
	_all_free("rainbow_slide", 2.5)
	_all_free("fan", 5.0)
	_all_free("ride_post", 0.8)
	var vw: Node = pl.get_node_or_null("VinWonders")
	_check(vw is MeshInstance3D and is_equal_approx((vw as MeshInstance3D).visibility_range_end, 900.0), "VinWonders visible to 900 m")


func _part_f() -> void:
	_check(_pts("bay").size() == 36, "36 golf bays (got %d)" % _pts("bay").size())
	_check(_pts("golf_shed").size() == 1, "the golf shed")
	var poles: int = _pts("net_pole").size()
	_check(poles >= 10 and poles <= 16, "net poles every 30 m round three sides (got %d)" % poles)
	for p: Variant in _pts("net_pole"):
		_check(pl.road_gap(_xz(p)) > 0.0, "net pole off every carriageway")
	_all_free("golf_shed", 4.0)
	var golf: Node = pl.get_node_or_null("Golf")
	_check(golf is MeshInstance3D and (golf as MeshInstance3D).mesh.get_surface_count() == 2, "Golf mesh: vertex colour + net")


func _part_g() -> void:
	_check(pl.shapes <= ParkLife.MAX_SHAPES, "at most %d collision shapes (got %d)" % [ParkLife.MAX_SHAPES, pl.shapes])
	var n_shapes: int = 0
	for c: Node in pl.body.get_children():
		if c is CollisionShape3D:
			n_shapes += 1
			var p: Vector3 = (c as CollisionShape3D).position   # the body sits at the origin
			for s: Vector2 in NightRoads.cine_clear_points():
				_check(s.distance_to(Vector2(p.x, p.z)) >= ParkLife.CINE_CLEAR_M, "collider 45 m from a cinematic stage")
	_check(n_shapes == pl.shapes, "shape count matches the body")
	for c: Node in pl.get_children():
		if c is GeometryInstance3D:
			_check((c as GeometryInstance3D).visibility_range_end > 0.0, "%s has a visibility range" % c.name)
	for kind: String in pl.placed.keys():
		for p: Variant in pl.placed[kind]:
			if p is Vector2 or p is Vector3:
				var q: Vector2 = _xz(p)
				for s: Vector2 in NightRoads.cine_clear_points():
					if s.distance_to(q) < ParkLife.CINE_CLEAR_M:
						_check(false, "%s at %s within 45 m of a cinematic stage" % [kind, str(q)])
	_check(not pl.is_processing() and not pl.is_physics_processing(), "no per-frame script")
	_check(pl.build_ms < BUILD_BUDGET_MS, "build %.0f ms under %.0f ms" % [pl.build_ms, BUILD_BUDGET_MS])
