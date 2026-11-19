# File: res://scripts/city/PodiumPlan.gd
# What a tower's podium bay sells (wave "phố thật", brief 2026-11-19-real-streets-brief.md step 0 item 8; plan
# docs/superpowers/plans/2026-11-19-rs-data.md). One deterministic answer per (building, edge, bay), so stream towers
# (the podium sign cell of the skin atlas) and stream street (the café sets in front of drinks and food bays) agree
# without calling each other.
#   bay_kind(building_id, edge, bay) -> "drinks" | "shops" | "services" | "food", weights of R5.3 (from R1.7): drinks 35 %,
#       shops 25 % (minimart, grocery), services 25 % (pharmacy, bank, barber), food 15 %.
#   cell_of(kind, seed) -> the podium atlas cell (towers' atlas contract, rows 7 and 8): 0-2 drinks (CÀ PHÊ, TRÀ SỮA,
#       NƯỚC ÉP), 3-4 shops (MINIMART, TẠP HÓA), 5-6 services (NHÀ THUỐC, NGÂN HÀNG), 7 food (CƠM PHỞ).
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
