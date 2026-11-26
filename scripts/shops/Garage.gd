# File: res://scripts/shops/Garage.gd
# "Tiệm Sửa Xe Tư Lốp" (Wave 9 stream shops, spec 2026-11-17-waves-8-9-master-design.md section 12.2): the rules of the
# garage, the rows of its panel, and the looks on the free-roam bike.
#   - Three lines (Pô độ, Bình nitro, Lốp bám) of three tiers. A tier is the unlock "bike.<line>_<n>" (its Perks.TABLE
#     row adds its step), the level "bike.<line>" (max 3) and the mark "garage" "<line>_<n>" (the completion group).
#     Tier n needs tier n - 1. Upgrades reach the free-roam bike only: FreeRoam._build_bike reads bike_top_speed,
#     nitro_time and drift_charge after the owner profile; after a purchase apply_perf(bike) does the same at once.
#   - Looks: four underglows, three horns, five paints (and the two the completion milestones give). Bought = unlocked and
#     worn at once ([equip] underglow / horn / paint); a "zin" row takes it off. apply_looks(bike) dresses the bike.
#   - buy(item) follows the shop rule: the wallet, then a profile that can be saved, then the unlock (read back from
#     disk), then the spend. A refusal returns its reason and costs nothing.
# No autoload identifiers here.
class_name Garage
extends RefCounted

const T_OWNED: String = "Đã có"
const T_IN_USE: String = "Đang dùng"
const T_NEED: String = "Cần %s trước"
const T_BUY: String = "Mua"
const T_WEAR: String = "Dùng"
const T_BOUGHT: String = "Đã độ xong!"
const T_WORN: String = "Đã thay."
const T_REASON: String = "Tiệm Sửa Xe Tư Lốp"
const T_PRICE: String = "%s Cóc Vàng"
const T_EARNED: String = "Quà của hồ sơ"
const T_FREE: String = "Có sẵn"


## The levels' maxima (Progress keeps them in memory only, so every run registers them).
static func register_levels() -> void:
	for line: String in ShopData.LINES.keys():
		Progress.set_max_level(String(ShopData.LINES[line][0]), 3)


static func owned(item: Dictionary) -> bool:
	var id: String = String(item.get("id", ""))
	return id == "" or Progress.has(id)


## The highest tier of a line the player owns (0 = none).
static func tier_of(line: String) -> int:
	var n: int = 0
	for it: Dictionary in ShopData.tiers(line):
		if Progress.has(String(it["id"])):
			n = maxi(n, int(it["tier"]))
	return n


## The tier this one needs ("" when none or owned).
static func needs(item: Dictionary) -> String:
	if String(item.get("kind", "")) != "tier":
		return ""
	var t: int = int(item["tier"])
	if t <= 1 or tier_of(String(item["line"])) >= t - 1:
		return ""
	return String(ShopData.tiers(String(item["line"]))[t - 2]["name"])


## The id worn in an equip slot ("" = the bike as it came).
static func worn(kind: String) -> String:
	return Progress.equipped(String(ShopData.LOOK_SLOTS.get(kind, kind)))


## Buys a garage item. "" when done, else why not (nothing spent).
static func buy(item: Dictionary) -> String:
	var id: String = String(item.get("id", ""))
	if id == "" or bool(item.get("earned", false)):
		return wear(item)
	if Progress.has(id):
		return T_OWNED if String(item["kind"]) == "tier" else wear(item)
	var need: String = needs(item)
	if need != "":
		return T_NEED % need
	var p: int = ShopUI.price(int(item["price"]), "garage")
	if Progress.wallet() < p:
		return ShopUI.T_SHORT
	if not ShopUI.writable():
		return ShopUI.T_NOSAVE
	if not Progress.unlock(id) or not ShopUI.kept(id):
		ShopUI.undo_unlock(id)                      # not remembered on disk: no money moves, and not owned either
		return ShopUI.T_NOSAVE
	if String(item["kind"]) == "tier":
		register_levels()
		Progress.set_level(String(ShopData.LINES[String(item["line"])][0]), int(item["tier"]))
		Progress.mark("garage", ShopData.mark_id(id))
	else:
		Progress.equip(String(ShopData.LOOK_SLOTS[String(item["kind"])]), id)
	Progress.spend(p, T_REASON)
	return ""


## Wears an owned look ("" = done).
static func wear(item: Dictionary) -> String:
	var kind: String = String(item.get("kind", ""))
	if not ShopData.LOOK_SLOTS.has(kind):
		return T_OWNED
	if not owned(item):
		return T_EARNED
	Progress.equip(String(ShopData.LOOK_SLOTS[kind]), String(item.get("id", "")))
	return ""


# ---------------------------------------------------------------------------
# The bike
# ---------------------------------------------------------------------------
## The garage's lines on the bike now (the same reads as FreeRoam._build_bike, from the owner profile).
static func apply_perf(bike: PlayerBike) -> void:
	if bike == null or not is_instance_valid(bike):
		return
	bike.apply_speed_profile(PlayerBike.OWNER_PROFILE)
	bike.max_speed_ms *= Perks.mul("bike_top_speed")
	bike.slipstream_max_ms *= Perks.mul("bike_top_speed")
	bike.nitro_time_mult = 1.0 + Perks.add("nitro_time")
	bike.grip_mult = 1.0 + Perks.add("drift_charge")


## The worn underglow, horn and paint on the bike.
static func apply_looks(bike: PlayerBike) -> void:
	if bike == null or not is_instance_valid(bike):
		return
	var ug: Dictionary = ShopData.garage_item(worn("underglow"))
	if ug.is_empty() or not owned(ug):
		bike.set_underglow(Color.WHITE, false)
	else:
		bike.set_underglow(Color(String(ug["color"])), true)
	var hn: Dictionary = ShopData.garage_item(worn("horn"))
	bike.set_horn(ShopSfx.stream(String(hn["sfx"])) if not hn.is_empty() and owned(hn) else null)
	var pt: Dictionary = ShopData.garage_item(worn("paint"))
	bike.set_paint(Color(String(pt["color"])) if not pt.is_empty() and owned(pt) else OwnerBikeBuilder.SILVER)


# ---------------------------------------------------------------------------
# The panel's rows (ShopUI)
# ---------------------------------------------------------------------------
static func rows(bike_fn: Callable) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for it: Dictionary in ShopData.GARAGE:
		var kind: String = String(it["kind"])
		var id: String = String(it["id"])
		if bool(it.get("earned", false)) and not Progress.has(id):
			continue                                     # a milestone gift shows once it is earned
		var have: bool = owned(it)
		var right: String = ""
		var price: String = ""
		var acts: Array = []
		if kind == "tier":
			var need: String = needs(it)
			if have:
				right = T_OWNED
				price = T_OWNED
			else:
				var p: int = ShopUI.price(int(it["price"]), "garage")
				right = ShopData.money(p)
				price = T_PRICE % ShopData.money(p) if need == "" else T_NEED % need
				acts.append({"key": "enter", "label": T_BUY, "done": T_BOUGHT, "fn": _buy_fn.bind(it, bike_fn)})
		else:
			var in_use: bool = worn(kind) == id
			if have:
				right = T_IN_USE if in_use else (T_FREE if id == "" else T_OWNED)
				price = right
				if not in_use:
					acts.append({"key": "enter", "label": T_WEAR, "done": T_WORN, "fn": _buy_fn.bind(it, bike_fn)})
			else:
				var p2: int = ShopUI.price(int(it["price"]), "garage")
				right = ShopData.money(p2)
				price = T_PRICE % ShopData.money(p2)
				acts.append({"key": "enter", "label": T_BUY, "done": T_BOUGHT, "fn": _buy_fn.bind(it, bike_fn)})
		out.append({"title": String(it["name"]), "right": right, "desc": String(it.get("desc", "")), "price": price,
			"dim": have and kind == "tier", "actions": acts, "id": id})
	return out


static func _buy_fn(item: Dictionary, bike_fn: Callable) -> String:
	var res: String = buy(item)
	if res == "" and bike_fn.is_valid():
		var b: Variant = bike_fn.call()
		if b is PlayerBike and is_instance_valid(b):
			if String(item["kind"]) == "tier":
				apply_perf(b as PlayerBike)
			apply_looks(b as PlayerBike)
	return res
