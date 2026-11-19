# File: res://scripts/roam/RoadNav.gd
# Road graph of the real map and shortest routes on it (plan 2026-11-17-w7-travel.md T1): the GPS line of story free roam
# (StoryTravel) asks it for the road from the player to the story marker.
# The map pipeline simplified the OSM ways, so roads do not share vertices at most junctions (by shared vertices alone
# the map is 139 separate pieces and BE6, the campus gate and the Rạch Hầm bridge are in three of them). The build
# therefore links:
#   - every road vertex that lies within LINK_M of another road's segment (a side road ending on a through road): the
#     segment is split there. Nothing joins a bridge deck this way (a bridge is entered at its ends only);
#   - two non-bridge segments of different roads that cross away from their ends.
# Only rideable roads (lanes > 0: no footways or steps); edges whose middle is inside the campus plot are dropped (the
# game builds its own campus there and culls the OSM lanes inside); only the largest connected piece is kept, so a route
# between two snapped points always exists on `open`.
# Two AStar2D over the same nodes: `directed` (a one-way road is ridden one way) and `open` (every edge both ways). A
# route is the directed one when it exists, else the open one.
# Cost: the build runs once per MapData (static cache, tens of ms); a route is one snap per end (a spatial hash of the
# edges) and one native A* query. Nothing here runs per frame.
# No GameFX / StageManager (class_name scripts compile before the autoloads in --script tests).
class_name RoadNav
extends RefCounted

const LINK_M: float = 1.0
const END_EPS: float = 0.05
const NODE_Q: float = 2.0                 # node identity: positions on a 0.5 m grid
const CELL: float = 48.0
const SNAP_MAX_M: float = 600.0
const CROSS_MIN_T: float = 0.02

static var _cache: Dictionary = {}        # MapData instance id -> RoadNav

var directed := AStar2D.new()
var open := AStar2D.new()
var node_pos := PackedVector2Array()
## Edges of the kept piece: node ids, one-way (a -> b only), on a bridge.
var edge_a := PackedInt32Array()
var edge_b := PackedInt32Array()
var edge_oneway := PackedByteArray()
var edge_bridge := PackedByteArray()
## Build figures (tests, the plan).
var pieces: int = 0
var kept_nodes: int = 0
var all_nodes: int = 0
var links: int = 0
var crossings: int = 0
var build_usec: int = 0
## The last route(): true when the one-way graph had no path and the open one was used.
var last_open: bool = false
var _hash: Dictionary = {}                # Vector2i cell -> PackedInt32Array of edge indices
var _snap_edge: int = -1
var _snap_u: float = 0.0
var _snap_q: Vector2 = Vector2.ZERO
var _snap_d: float = INF


## The graph of `md` (built on the first call).
static func of(md: MapData) -> RoadNav:
	if md == null:
		return null
	var key: int = md.get_instance_id()
	if _cache.has(key):
		return _cache[key]
	var plot := PackedVector2Array()
	var lm: Variant = md.landmark("campus_plot")
	if lm is Array and (lm as Array).size() >= 3:
		plot = MapData.poly(lm)
	var nav := RoadNav.new()
	nav.build(md.roads(), plot)
	_cache[key] = nav
	return nav


## Builds the graph from road dictionaries ({points, lanes, oneway, bridge}); `plot`: no edge inside this polygon.
func build(roads: Array, plot: PackedVector2Array = PackedVector2Array()) -> void:
	var t0: int = Time.get_ticks_usec()
	var r_pts: Array[PackedVector2Array] = []
	var r_oneway := PackedByteArray()
	var r_bridge := PackedByteArray()
	for rv: Variant in roads:
		var r: Dictionary = rv
		if int(r.get("lanes", 2)) <= 0:
			continue
		var pts: PackedVector2Array = MapData.poly(r.get("points", []))
		if pts.size() < 2:
			continue
		r_pts.append(pts)
		r_oneway.append(1 if bool(r.get("oneway", false)) else 0)
		r_bridge.append(1 if bool(r.get("bridge", false)) else 0)
	# raw segments and their cells
	var s_road := PackedInt32Array()
	var s_i := PackedInt32Array()
	var s_first := PackedInt32Array()      # per road: index of its first raw segment
	var raw_hash: Dictionary = {}
	for ri: int in r_pts.size():
		s_first.append(s_road.size())
		var pts: PackedVector2Array = r_pts[ri]
		for i: int in range(pts.size() - 1):
			var si: int = s_road.size()
			s_road.append(ri)
			s_i.append(i)
			_hash_add(raw_hash, pts[i], pts[i + 1], si, LINK_M)
	var splits: Dictionary = {}            # raw segment index -> Array of [u, Vector2]
	# 1. a vertex of one road on the segment of another
	for ri: int in r_pts.size():
		var pts: PackedVector2Array = r_pts[ri]
		for p: Vector2 in pts:
			var cell: Variant = raw_hash.get(Vector2i(floori(p.x / CELL), floori(p.y / CELL)))
			if cell == null:
				continue
			for si: int in (cell as PackedInt32Array):
				var rj: int = s_road[si]
				if rj == ri or r_bridge[rj] == 1:
					continue
				var a: Vector2 = r_pts[rj][s_i[si]]
				var b: Vector2 = r_pts[rj][s_i[si] + 1]
				var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, a, b)
				if q.distance_to(p) > LINK_M or q.distance_to(a) <= END_EPS or q.distance_to(b) <= END_EPS:
					continue
				_split(splits, si, a.distance_to(q) / maxf(a.distance_to(b), 1e-4), p)
				links += 1
	# 2. two segments crossing away from their ends
	for si: int in s_road.size():
		var ri: int = s_road[si]
		if r_bridge[ri] == 1:
			continue
		var a: Vector2 = r_pts[ri][s_i[si]]
		var b: Vector2 = r_pts[ri][s_i[si] + 1]
		var seen: Dictionary = {}
		for key: Vector2i in _cells_of(a, b, 0.0):
			for sj: int in (raw_hash.get(key, PackedInt32Array()) as PackedInt32Array):
				if sj <= si or seen.has(sj):
					continue
				seen[sj] = true
				var rj: int = s_road[sj]
				if rj == ri or r_bridge[rj] == 1:
					continue
				var c: Vector2 = r_pts[rj][s_i[sj]]
				var d: Vector2 = r_pts[rj][s_i[sj] + 1]
				var x: Variant = Geometry2D.segment_intersects_segment(a, b, c, d)
				if x == null:
					continue
				var xp: Vector2 = x
				var t: float = a.distance_to(xp) / maxf(a.distance_to(b), 1e-4)
				var u: float = c.distance_to(xp) / maxf(c.distance_to(d), 1e-4)
				if t <= CROSS_MIN_T or t >= 1.0 - CROSS_MIN_T or u <= CROSS_MIN_T or u >= 1.0 - CROSS_MIN_T:
					continue
				_split(splits, si, t, xp)
				_split(splits, sj, u, xp)
				crossings += 1
	# 3. nodes and edges
	var ids: Dictionary = {}               # Vector2i -> node id
	var all_pos := PackedVector2Array()
	var ea := PackedInt32Array()
	var eb := PackedInt32Array()
	var eo := PackedByteArray()
	var ebr := PackedByteArray()
	var use_plot: bool = plot.size() >= 3
	for si: int in s_road.size():
		var ri: int = s_road[si]
		var chain: Array = [[0.0, r_pts[ri][s_i[si]]]]
		if splits.has(si):
			var sp: Array = splits[si]
			sp.sort_custom(func(m: Array, n: Array) -> bool: return float(m[0]) < float(n[0]))
			chain.append_array(sp)
		chain.append([1.0, r_pts[ri][s_i[si] + 1]])
		for k: int in range(chain.size() - 1):
			var pa: Vector2 = chain[k][1]
			var pb: Vector2 = chain[k + 1][1]
			var na: int = _node(ids, all_pos, pa)
			var nb: int = _node(ids, all_pos, pb)
			if na == nb:
				continue
			if use_plot and Geometry2D.is_point_in_polygon((pa + pb) * 0.5, plot):
				continue
			ea.append(na)
			eb.append(nb)
			eo.append(r_oneway[ri])
			ebr.append(r_bridge[ri])
	all_nodes = all_pos.size()
	# 4. the largest connected piece
	var adj: Array = []                    # per node: Array of neighbour ids (an Array is shared, a packed array is copied)
	adj.resize(all_pos.size())
	for i: int in ea.size():
		if adj[ea[i]] == null:
			adj[ea[i]] = []
		if adj[eb[i]] == null:
			adj[eb[i]] = []
		(adj[ea[i]] as Array).append(eb[i])
		(adj[eb[i]] as Array).append(ea[i])
	var comp := PackedInt32Array()
	comp.resize(all_pos.size())
	comp.fill(-1)
	var best_c: int = -1
	var best_n: int = 0
	pieces = 0
	for n0: int in all_pos.size():
		if comp[n0] >= 0 or adj[n0] == null:
			continue
		var stack := PackedInt32Array([n0])
		comp[n0] = pieces
		var cnt: int = 0
		while not stack.is_empty():
			var x: int = stack[stack.size() - 1]
			stack.remove_at(stack.size() - 1)
			cnt += 1
			for y: int in (adj[x] as Array):
				if comp[y] < 0:
					comp[y] = pieces
					stack.append(y)
		if cnt > best_n:
			best_n = cnt
			best_c = pieces
		pieces += 1
	kept_nodes = best_n
	node_pos = all_pos
	directed.reserve_space(best_n + 2)
	open.reserve_space(best_n + 2)
	for n1: int in all_pos.size():
		if comp[n1] == best_c:
			directed.add_point(n1, all_pos[n1])
			open.add_point(n1, all_pos[n1])
	for i: int in ea.size():
		if comp[ea[i]] != best_c:
			continue
		var ei: int = edge_a.size()
		edge_a.append(ea[i])
		edge_b.append(eb[i])
		edge_oneway.append(eo[i])
		edge_bridge.append(ebr[i])
		directed.connect_points(ea[i], eb[i], eo[i] == 0)
		open.connect_points(ea[i], eb[i], true)
		_hash_add(_hash, all_pos[ea[i]], all_pos[eb[i]], ei, 0.0)
	build_usec = Time.get_ticks_usec() - t0


static func _split(splits: Dictionary, si: int, u: float, p: Vector2) -> void:
	if not splits.has(si):
		splits[si] = []
	(splits[si] as Array).append([u, p])


static func _node(ids: Dictionary, pos: PackedVector2Array, p: Vector2) -> int:
	var key := Vector2i(roundi(p.x * NODE_Q), roundi(p.y * NODE_Q))
	if ids.has(key):
		return ids[key]
	var id: int = pos.size()
	ids[key] = id
	pos.append(p)
	return id


static func _cells_of(a: Vector2, b: Vector2, grow: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var bb: Rect2 = Rect2(a, Vector2.ZERO).expand(b).grow(grow)
	for cx: int in range(floori(bb.position.x / CELL), floori(bb.end.x / CELL) + 1):
		for cz: int in range(floori(bb.position.y / CELL), floori(bb.end.y / CELL) + 1):
			out.append(Vector2i(cx, cz))
	return out


static func _hash_add(h: Dictionary, a: Vector2, b: Vector2, idx: int, grow: float) -> void:
	for key: Vector2i in _cells_of(a, b, grow):
		# a long diagonal covers many cells of its box: keep only the cells the segment really passes
		var c := Vector2((float(key.x) + 0.5) * CELL, (float(key.y) + 0.5) * CELL)
		if Geometry2D.get_closest_point_to_segment(c, a, b).distance_to(c) > CELL * 0.75 + grow:
			continue
		if not h.has(key):
			h[key] = PackedInt32Array()
		var arr: PackedInt32Array = h[key]
		arr.append(idx)
		h[key] = arr


func edge_count() -> int:
	return edge_a.size()


## The nearest point of the road network to p (INF, INF when none within SNAP_MAX_M).
func nearest(p: Vector2) -> Vector2:
	return _snap_q if _snap(p) else Vector2(INF, INF)


## Nearest kept edge to p within SNAP_MAX_M: fills _snap_edge / _snap_u / _snap_q / _snap_d. Rings of cells outward; stops
## once a ring cannot hold anything nearer than the best found.
func _snap(p: Vector2) -> bool:
	_snap_edge = -1
	_snap_d = INF
	var c0 := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	var rings: int = ceili(SNAP_MAX_M / CELL)
	for ring: int in range(0, rings + 1):
		if _snap_edge >= 0 and _snap_d <= float(ring - 1) * CELL:
			break
		for dx: int in range(-ring, ring + 1):
			for dz: int in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dz)) != ring:
					continue
				var cell: Variant = _hash.get(Vector2i(c0.x + dx, c0.y + dz))
				if cell == null:
					continue
				for ei: int in (cell as PackedInt32Array):
					var a: Vector2 = node_pos[edge_a[ei]]
					var b: Vector2 = node_pos[edge_b[ei]]
					var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, a, b)
					var d: float = q.distance_to(p)
					if d < _snap_d:
						_snap_d = d
						_snap_edge = ei
						_snap_q = q
						_snap_u = a.distance_to(q) / maxf(a.distance_to(b), 1e-4)
	return _snap_edge >= 0 and _snap_d <= SNAP_MAX_M


## The road from `from` to `to` (map plane): both ends snapped onto the nearest road, the one-way graph first, the open
## graph when it has no path (last_open). Empty when an end is farther than SNAP_MAX_M from every road.
func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	last_open = false
	if not _snap(from):
		return PackedVector2Array()
	var e0: int = _snap_edge
	var u0: float = _snap_u
	var q0: Vector2 = _snap_q
	if not _snap(to):
		return PackedVector2Array()
	var e1: int = _snap_edge
	var u1: float = _snap_u
	var q1: Vector2 = _snap_q
	var out: PackedVector2Array = _solve(directed, true, e0, u0, q0, e1, u1, q1)
	if out.size() < 2:
		last_open = true
		out = _solve(open, false, e0, u0, q0, e1, u1, q1)
	return out


func _solve(g: AStar2D, one_way: bool, e0: int, u0: float, q0: Vector2, e1: int, u1: float, q1: Vector2) -> PackedVector2Array:
	var t0: int = node_pos.size()          # temporary ids above every node id
	var t1: int = t0 + 1
	g.add_point(t0, q0)
	g.add_point(t1, q1)
	var ow0: bool = one_way and edge_oneway[e0] == 1
	var ow1: bool = one_way and edge_oneway[e1] == 1
	g.connect_points(t0, edge_b[e0], false)
	if not ow0:
		g.connect_points(t0, edge_a[e0], false)
	g.connect_points(edge_a[e1], t1, false)
	if not ow1:
		g.connect_points(edge_b[e1], t1, false)
	if e0 == e1 and (not ow0 or u1 >= u0):
		g.connect_points(t0, t1, false)
	var path: PackedVector2Array = g.get_point_path(t0, t1)
	g.remove_point(t0)
	g.remove_point(t1)
	return path


static func length_of(pts: PackedVector2Array) -> float:
	var total: float = 0.0
	for i: int in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
	return total
