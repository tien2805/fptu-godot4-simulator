# File: res://scripts/progress/Perks.gd
# One place where unlocks become numbers (Wave 8 step 0, spec 2026-11-17-waves-8-9-master-design.md section 2.2).
# Gameplay code never asks "does the player own X"; it asks for a tunable by key:
#   var dmg := CombatData.FINISHER_DMG + Perks.add("finisher_dmg")
#   var price := int(round(base * Perks.mul("stall_price")))
#   if Perks.on("dash_in"): ...
#
# TABLE: source id -> {key: value}. A source is active when Progress.has(source) (a class perk, an ally ability, a bike
# upgrade, an outfit) or while a runtime source holds it (Wave 9's food buffs: Buffs calls hold / release). Each key has
# one kind, decided by the read line: add(key) sums the float values, mul(key) multiplies them, on(key) is true when any
# active source has the key with a true value. Step 0 ships the mechanism with an empty table; Wave 9 fills it and adds
# the read lines (spec 7.4).
#
# Cap (spec 2.2): no single key may move a tuned number by more than 15 % in total. mul() is clamped to
# [1 - CAP, 1 + CAP]; an additive key must be checked against its base by the stream that adds it.
#
# enabled: false in every sim and perf test, so the baseline of all tuning is "no perks". It defaults to false in a
# headless run (every sim, every perf test, every headless test) and true otherwise; a test of a perk sets it.
# Static only, no autoload identifiers (compiled before the autoloads in tests). Values are cached per key and dropped
# whenever an unlock or a level changes (Progress.unlock_revision, not bumped by stats) or a runtime source is held or
# released, so a read line costs one dictionary lookup.
class_name Perks
extends RefCounted

const CAP: float = 0.15
## source id -> {key: value}. Empty in Wave 8; Wave 9 fills it (class perks 7.3, ally abilities 6.2, garage 12.2,
## outfits 12.4, food buffs 12.1).
const TABLE: Dictionary = {
	# --- W9 shops (spec 12.1, 12.2): the garage lines (unlocks "bike.<line>_<tier>", each tier adds its step) and the food
	# buffs (runtime sources "buff.<id>", held by Buffs while they last; +10 % at most, spec 12.1). "line" is the
	# completion page's sentence ("Năng lực đang có").
	"bike.po_1": {"bike_top_speed": 1.025, "line": "Pô độ cấp 1: tốc độ tối đa của xe +2,5 %"},
	"bike.po_2": {"bike_top_speed": 1.05 / 1.025, "line": "Pô độ cấp 2: tốc độ tối đa của xe +5 %"},
	"bike.po_3": {"bike_top_speed": 1.075 / 1.05, "line": "Pô độ cấp 3: tốc độ tối đa của xe +7,5 %"},
	"bike.nitro_1": {"nitro_time": 0.15, "line": "Bình nitro cấp 1: nitro cháy lâu hơn 15 %"},
	"bike.nitro_2": {"nitro_time": 0.15, "line": "Bình nitro cấp 2: nitro cháy lâu hơn 30 %"},
	"bike.nitro_3": {"nitro_time": 0.15, "line": "Bình nitro cấp 3: nitro cháy lâu hơn 45 %"},
	"bike.lop_1": {"drift_charge": 0.15, "line": "Lốp bám cấp 1: drift nạp nitro nhanh hơn 15 %"},
	"bike.lop_2": {"drift_charge": 0.15, "line": "Lốp bám cấp 2: drift nạp nitro nhanh hơn 30 %"},
	"bike.lop_3": {"drift_charge": 0.15, "line": "Lốp bám cấp 3: drift nạp nitro nhanh hơn 45 %"},
	"buff.mat_nguoi": {"stamina_regen": 1.1, "line": "Mát người (nước mía): thể lực hồi nhanh hơn 10 %"},
	"buff.tinh_tao": {"nitro_charge": 1.1, "line": "Tỉnh táo (cà phê sữa đá): nitro nạp nhanh hơn 10 %"},
	"buff.no_bung": {"regen_rate": 1.1, "line": "No bụng (bánh mì): máu hồi nhanh hơn 10 % ngoài trận"},
	"buff.chich_dien": {"focus_refill": 1.1, "line": "Chích điện (Chích Dâu): thanh tập trung đầy nhanh hơn 10 %"},
	"buff.hang_mau": {"melee_dmg": 1.1, "line": "Hăng máu (Quái Thú): đòn tay chân mạnh hơn 10 %"},
	"buff.tang_dong": {"sprint_time": 1.1, "line": "Tăng động (trà sữa): chạy nước rút lâu hơn 10 %"},
	"buff.suon_bi_cha": {"max_hp": 10.0, "line": "Sườn bì chả (cơm tấm): máu tối đa +10"},
	"buff.chac_bung": {"dmg_taken": 0.9, "line": "Chắc bụng (bún bò): bị đánh đau ít hơn 10 %"},
	# --- end W9 shops
}

static var enabled: bool = DisplayServer.get_name() != "headless"
## The table in use (TABLE; tests swap in their own).
static var table: Dictionary = TABLE
## Runtime sources: source id -> {key: value} (the values given to hold, or TABLE's row when none were given).
static var held: Dictionary = {}

static var _cache: Dictionary = {}
static var _cache_rev: int = -1
static var _cache_on: bool = true
static var _cache_table: Dictionary = {}


## Turns a runtime source on (a food buff while it lasts). values {} = the source's row of the table.
static func hold(source: String, values: Dictionary = {}) -> void:
	if source == "":
		return
	held[source] = values if not values.is_empty() else (table.get(source, {}) as Dictionary)
	_cache.clear()


static func release(source: String) -> void:
	if held.erase(source):
		_cache.clear()


## Tests: no runtime sources, the shipped table, an empty cache.
static func reset() -> void:
	held.clear()
	table = TABLE
	_cache.clear()


## Sum of every active source's value for key (0.0 when none).
static func add(key: String) -> float:
	return float(_value("add", key))


## Product of every active source's value for key (1.0 when none), clamped to [1 - CAP, 1 + CAP].
static func mul(key: String) -> float:
	return float(_value("mul", key))


## true when any active source switches key on (false when none).
static func on(key: String) -> bool:
	return bool(_value("on", key))


## The active sources, sorted (the completion page lists them: "Năng lực đang có").
static func active_sources() -> PackedStringArray:
	var out := PackedStringArray()
	if not enabled:
		return out
	for s: Variant in table.keys():
		if Progress.has(String(s)) and not out.has(String(s)):
			out.append(String(s))
	for s2: Variant in held.keys():
		if not out.has(String(s2)):
			out.append(String(s2))
	out.sort()
	return out


static func _neutral(kind: String) -> Variant:
	match kind:
		"mul":
			return 1.0
		"on":
			return false
	return 0.0


static func _value(kind: String, key: String) -> Variant:
	if not enabled:
		return _neutral(kind)
	if _cache_rev != Progress.unlock_revision or _cache_on != enabled or not is_same(_cache_table, table):
		_cache.clear()
		_cache_rev = Progress.unlock_revision
		_cache_on = enabled
		_cache_table = table
	var ck: String = kind + ":" + key
	if _cache.has(ck):
		return _cache[ck]
	var v: Variant = _compute(kind, key)
	_cache[ck] = v
	return v


static func _compute(kind: String, key: String) -> Variant:
	var rows: Array = []
	for s: Variant in table.keys():
		if not held.has(s) and Progress.has(String(s)):
			rows.append(table[s])
	for s2: Variant in held.keys():
		rows.append(held[s2])
	var sum: float = 0.0
	var prod: float = 1.0
	var sw: bool = false
	for r: Variant in rows:
		if not (r is Dictionary) or not (r as Dictionary).has(key):
			continue
		var x: Variant = (r as Dictionary)[key]
		if x is bool:
			sw = sw or x
		elif x is float or x is int:
			sum += float(x)
			prod *= float(x)
	match kind:
		"mul":
			return clampf(prod, 1.0 - CAP, 1.0 + CAP)
		"on":
			return sw
	return sum
