# File: res://tests/test_road_nav.gd
# Headless test of RoadNav (plan 2026-11-17-w7-travel.md T1): the road graph of the real map and its routes.
#   - the build links the simplified OSM ways into one main piece that holds BE6, the Vincom mall, the Rạch Hầm bridge,
#     the yard gate and the campus main gate;
#   - routes between them exist in both directions, with lengths in range and BE6 -> gate close to the shipped route;
#   - a directed route never rides a one-way road backwards; the way back (against the one-way carriageways) is at least
#     as long as the open route;
#   - the BE6 -> gate route crosses a bridge deck; a bridge deck is joined at its ends only;
#   - no edge inside the campus plot;
#   - two points on one road give a direct short route; a point far outside the map gives none;
#   - the build and a route stay under a time budget.
# Run:  godot --headless --path . --script tests/test_road_nav.gd
extends SceneTree

const BE6 := Vector2(3893.22, -424.2)
const GATE := Vector2(16.1, 99.5)
const BRIDGE := Vector2(2133.0, 184.0)
const SHOP := Vector2(2122.3, 118.5)
const YARD_GATE := Vector2(2154.0, 175.5)
const VINCOM := Vector2(3544.28, -131.79)

var fails: Array[String] = []


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("  x ", msg)
	else:
		print("  ok ", msg)


func _initialize() -> void:
	print("--- TEST ROAD NAV (road graph, routes, one-way, bridges) ---")
	var md: MapData = MapData.load_default()
	var nav: RoadNav = RoadNav.of(md)
	_check(nav != null and nav.kept_nodes > 1500, "graph built (%d of %d nodes kept, %d edges, %d pieces, %d links, %d crossings, %.1f ms)" % [
		nav.kept_nodes, nav.all_nodes, nav.edge_count(), nav.pieces, nav.links, nav.crossings, nav.build_usec / 1000.0])
	_check(float(nav.kept_nodes) >= 0.85 * float(nav.all_nodes), "the main piece holds most of the map")
	_check(nav.links >= 150, "side roads are linked onto through roads (%d links)" % nav.links)
	_check(RoadNav.of(md) == nav, "the graph is cached per MapData")
	_check(nav.build_usec < 3000000, "build under 3 s (%.1f ms)" % (nav.build_usec / 1000.0))
	var names: Dictionary = {"BE6": BE6, "Vincom": VINCOM, "bridge": BRIDGE, "shop": SHOP, "yard gate": YARD_GATE, "gate": GATE}
	for n: String in names.keys():
		var q: Vector2 = nav.nearest(names[n])
		_check(q.x != INF and q.distance_to(names[n]) < 200.0, "%s is %.0f m from the road network" % [n, q.distance_to(names[n])])
	# routes
	var legs: Array = [["BE6", "gate", 5000.0, 6100.0], ["gate", "BE6", 5000.0, 6600.0], ["BE6", "bridge", 2000.0, 2800.0],
		["bridge", "BE6", 2000.0, 2800.0], ["bridge", "gate", 2700.0, 3500.0], ["gate", "bridge", 2700.0, 4100.0],
		["BE6", "Vincom", 500.0, 1100.0], ["Vincom", "gate", 4300.0, 5400.0], ["BE6", "yard gate", 2000.0, 2900.0],
		["shop", "BE6", 2000.0, 2900.0]]
	var usec: int = 0
	for leg: Array in legs:
		var t0: int = Time.get_ticks_usec()
		var pts: PackedVector2Array = nav.route(names[leg[0]], names[leg[1]])
		usec += Time.get_ticks_usec() - t0
		var l: float = RoadNav.length_of(pts)
		_check(pts.size() >= 2 and l >= float(leg[2]) and l <= float(leg[3]), "%s -> %s: %.0f m, %d points%s" % [leg[0], leg[1], l,
			pts.size(), " (open graph)" if nav.last_open else ""])
		_check(not nav.last_open, "%s -> %s is a one-way-legal route" % [leg[0], leg[1]])
		_check(_legal(nav, pts), "%s -> %s never rides a one-way road backwards" % [leg[0], leg[1]])
		if pts.size() >= 2:
			_check(pts[0].distance_to(nav.nearest(names[leg[0]])) < 0.5 and pts[pts.size() - 1].distance_to(nav.nearest(names[leg[1]])) < 0.5,
				"%s -> %s starts and ends on the snapped road points" % [leg[0], leg[1]])
	_check(usec / legs.size() < 50000, "a route costs %.2f ms on average" % (usec / 1000.0 / legs.size()))
	var out: PackedVector2Array = nav.route(BE6, GATE)
	var back: PackedVector2Array = nav.route(GATE, BE6)
	var shipped: float = md.route_length()
	_check(absf(RoadNav.length_of(out) - shipped) < shipped * 0.08, "BE6 -> gate (%.0f m) is close to the shipped route (%.0f m)" % [RoadNav.length_of(out), shipped])
	_check(RoadNav.length_of(back) >= RoadNav.length_of(out) - 200.0, "the way back is a real road route too (%.0f m)" % RoadNav.length_of(back))
	_check(_on_bridge(nav, out) > 0, "BE6 -> gate crosses a bridge deck (%d segments)" % _on_bridge(nav, out))
	# bridge decks are joined at their ends only
	var bad: int = 0
	var decks: int = 0
	for r: Dictionary in md.roads():
		if not bool(r.get("bridge", false)) or int(r.get("lanes", 2)) <= 0:
			continue
		var pts2: PackedVector2Array = MapData.poly(r.get("points", []))
		decks += 1
		for i: int in range(1, pts2.size() - 1):
			var id: int = nav.open.get_closest_point(pts2[i])
			if nav.open.get_point_position(id).distance_to(pts2[i]) < 0.3 and nav.open.get_point_connections(id).size() > 2:
				bad += 1
	_check(decks > 0 and bad == 0, "%d bridge decks, none joined in the middle (%d bad vertices)" % [decks, bad])
	# no edge inside the campus plot
	var plot: PackedVector2Array = MapData.poly(md.landmark("campus_plot"))
	var inside: int = 0
	for e: int in nav.edge_count():
		if Geometry2D.is_point_in_polygon((nav.node_pos[nav.edge_a[e]] + nav.node_pos[nav.edge_b[e]]) * 0.5, plot):
			inside += 1
	_check(plot.size() >= 3 and inside == 0, "no road edge inside the campus plot (%d)" % inside)
	# two points on one road, and a point outside the map
	if out.size() >= 4:
		var a: Vector2 = out[out.size() / 2]
		var b: Vector2 = out[out.size() / 2 + 1]
		var short: PackedVector2Array = nav.route(a.lerp(b, 0.2), a.lerp(b, 0.8))
		_check(short.size() == 2 and absf(RoadNav.length_of(short) - a.distance_to(b) * 0.6) < 0.5, "two points on one road: a direct route (%.1f m)" % RoadNav.length_of(short))
	_check(nav.route(Vector2(40000.0, 40000.0), GATE).is_empty(), "no route from far outside the map")
	_end()


## true when every segment of pts lies on a kept edge that may be ridden that way (two roads can share a short stretch
## at a junction: one legal edge under the segment is enough).
func _legal(nav: RoadNav, pts: PackedVector2Array) -> bool:
	for i: int in range(pts.size() - 1):
		var d: Vector2 = pts[i + 1] - pts[i]
		if d.length() < 0.2:
			continue
		var ok: bool = false
		for e: int in _edges_at(nav, (pts[i] + pts[i + 1]) * 0.5, d):
			if nav.edge_oneway[e] == 0 or d.dot(nav.node_pos[nav.edge_b[e]] - nav.node_pos[nav.edge_a[e]]) > 0.0:
				ok = true
		if not ok:
			print("    illegal or off-road segment %d: %s -> %s" % [i, str(pts[i]), str(pts[i + 1])])
			return false
	return true


func _on_bridge(nav: RoadNav, pts: PackedVector2Array) -> int:
	var n: int = 0
	for i: int in range(pts.size() - 1):
		for e: int in _edges_at(nav, (pts[i] + pts[i + 1]) * 0.5, pts[i + 1] - pts[i]):
			if nav.edge_bridge[e] == 1:
				n += 1
				break
	return n


## The kept edges under the point m and parallel to d.
func _edges_at(nav: RoadNav, m: Vector2, d: Vector2) -> PackedInt32Array:
	var out := PackedInt32Array()
	for e: int in nav.edge_count():
		var a: Vector2 = nav.node_pos[nav.edge_a[e]]
		var b: Vector2 = nav.node_pos[nav.edge_b[e]]
		if Geometry2D.get_closest_point_to_segment(m, a, b).distance_to(m) < 0.3 and absf((b - a).normalized().dot(d.normalized())) > 0.98:
			out.append(e)
	return out


func _end() -> void:
	if fails.is_empty():
		print("SUCCESS: test_road_nav")
	else:
		print("FAIL: %d checks" % fails.size())
		for f: String in fails:
			print("  - ", f)
	quit(0 if fails.is_empty() else 1)
