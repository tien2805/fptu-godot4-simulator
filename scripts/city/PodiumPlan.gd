# File: res://scripts/city/PodiumPlan.gd
# What a tower's podium bay sells (wave "phố thật", brief 2026-11-19-real-streets-brief.md step 0 item 8; plan
# docs/superpowers/plans/2026-11-19-rs-data.md). One deterministic answer per (building, edge, bay), so stream towers
# (the podium sign cell of the skin atlas) and stream street (the café sets in front of drinks and food bays) agree
# without calling each other.
#   bay_kind(building_id, edge, bay) -> "drinks" | "shops" | "services" | "food", weights of R5.3 (from R1.7): drinks 35 %,
#       shops 25 % (minimart, grocery), services 25 % (pharmacy, bank, barber), food 15 %.
#   cell_of(kind, seed) -> the podium atlas cell (towers' atlas contract, rows 7 and 8): 0-2 drinks (CÀ PHÊ, TRÀ SỮA,
#       NƯỚC ÉP), 3-4 shops (MINIMART, TẠP HÓA), 5-6 services (NHÀ THUỐC, NGÂN HÀNG), 7 food (CƠM PHỞ).
# Counting (review rs-data S6; towers and street must both use it, never their own rounded or inset outline):
#   edge = i for the segment outer[i] -> outer[i + 1] of the building's JSON `outer` ring as stored in mapdata.json
#       (the ring is closed, so edges run 0 .. outer.size() - 2), before any rounding, inset or opening;
#   bay  = 0 .. count - 1 along that edge from outer[i]: count = floori(length / BAY_M) (0 on an edge shorter than
#       BAY_M), every bay the same width length / count, so the bays fill the edge exactly;
#   seed = seed_of(id, edge, bay) = mix(id, edge, bay) >> 7 (the bits bay_kind does not use), so
#       cell_for(id, edge, bay) = cell_of(bay_kind(id, edge, bay), seed_of(id, edge, bay)).
#   bays(b) -> Array: one Dictionary per edge of building `b` (a mapdata building), in edge order:
#       {"edge": i, "count": n, "width": m, "a": Vector2, "b": Vector2, "normal": Vector2 outward}; bay_mid(e, bay)
#       gives the middle of a bay of such an entry.
# Static only, no node, no autoload name (class_name scripts compile before the autoloads in --script tests).
class_name PodiumPlan
extends RefCounted

const KINDS: Array[String] = ["drinks", "shops", "services", "food"]
## Percent weights, in KINDS order (R5.3). They sum to 100.
const WEIGHTS: Array[int] = [35, 25, 25, 15]
## First atlas cell and cell count of each kind, in KINDS order.
const CELL_FIRST: Array[int] = [0, 3, 5, 7]
const CELL_COUNT: Array[int] = [3, 2, 2, 1]
const CELLS: int = 8
## Nominal bay width (m): an edge of length L has floori(L / BAY_M) bays.
const BAY_M: float = 3.0


## The kind of podium bay `bay` on edge `edge` of building `building_id`. Same inputs, same answer, on every run.
static func bay_kind(building_id: int, edge: int, bay: int) -> String:
	var h: int = mix(building_id, edge, bay) % 100
	var acc: int = 0
	for i: int in range(KINDS.size()):
		acc += WEIGHTS[i]
		if h < acc:
			return KINDS[i]
	return KINDS[KINDS.size() - 1]


## The podium atlas cell (0..7) for a bay of `kind`; `seed` picks among the kind's cells. Unknown kind: a shops cell.
static func cell_of(kind: String, seed: int) -> int:
	var k: int = KINDS.find(kind)
	if k < 0:
		k = 1
	return CELL_FIRST[k] + posmod(seed, CELL_COUNT[k])


## The seed cell_of uses for a bay: the hash bits bay_kind does not use.
static func seed_of(building_id: int, edge: int, bay: int) -> int:
	return mix(building_id, edge, bay) >> 7


## The podium atlas cell of a bay (its kind, then one of the kind's cells).
static func cell_for(building_id: int, edge: int, bay: int) -> int:
	return cell_of(bay_kind(building_id, edge, bay), seed_of(building_id, edge, bay))


## The bays of every edge of a mapdata building (see the header for the counting).
static func bays(b: Dictionary) -> Array:
	var ring: Array = b.get("outer", [])
	var out: Array = []
	if ring.size() < 4:
		return out
	var twice_area: float = 0.0          # sign of the ring's winding, for the outward normal
	for i: int in range(ring.size() - 1):
		twice_area += float(ring[i][0]) * float(ring[i + 1][1]) - float(ring[i + 1][0]) * float(ring[i][1])
	for i: int in range(ring.size() - 1):
		var a := Vector2(float(ring[i][0]), float(ring[i][1]))
		var c := Vector2(float(ring[i + 1][0]), float(ring[i + 1][1]))
		var length: float = a.distance_to(c)
		var n: int = floori(length / BAY_M)
		var d: Vector2 = (c - a) / length if length > 0.0 else Vector2.ZERO
		# a ring of positive twice_area has its interior on the (-d.y, d.x) side of a -> c: the outward normal is the other
		var normal := Vector2(d.y, -d.x) if twice_area > 0.0 else Vector2(-d.y, d.x)
		out.append({"edge": i, "count": n, "width": length / float(n) if n > 0 else 0.0, "a": a, "b": c, "normal": normal})
	return out


## The middle of bay `bay` of one entry of bays().
static func bay_mid(e: Dictionary, bay: int) -> Vector2:
	var a: Vector2 = e["a"]
	var c: Vector2 = e["b"]
	return a.lerp(c, (float(bay) + 0.5) / float(maxi(1, int(e["count"]))))


## A well-spread 32-bit hash of three integers (non-negative).
static func mix(a: int, b: int, c: int) -> int:
	var h: int = (a & 0x7fffffff) * 1103515245 + (b & 0xffff) * 40503 + (c & 0xffff) * 2654435
	h = (h + 12345) & 0xffffffff
	h ^= h >> 16
	h = (h * 0x45d9f3b) & 0xffffffff
	h ^= h >> 16
	h = (h * 0x45d9f3b) & 0xffffffff
	h ^= h >> 16
	return h
