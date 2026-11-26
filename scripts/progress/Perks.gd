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
## source id -> {key: value}. Wave 9 stream allies: the fifteen class perks (spec 7.3) and the twelve ally abilities (6.2);
## stream shops adds the garage lines (12.2) and the food buffs (12.1). Besides its keys every row carries three strings
## the read lines never see (_compute skips anything that is not a number or a bool): "name" (the ability), "from" (where
## it comes from: "Vovinam cấp 3", "Phúc bậc 1") and "line" (what it does, the sentence of the completion page, with the
## real number after the cap). The 15 % cap (spec 2.2) holds row by row: a multiplier stays in [0.85, 1.15], an additive
## key is at most 15 % of its base (the read lines also clamp the stacked sum). Bases: finisher 35, throw 14, max HP
## 100, the perfect-block window 0.3 s (Dễ 0.4 s), the Day 5 hack clock 90 s (Dễ 105 s). Exceptions, not difficulty
## numbers: choice_time (+5 s on a 10 s story choice), class_bonus_cv (money), collect_radar_m (a radius), the counts
## revive_per_day, typo_shield and class_free_miss.
const TABLE: Dictionary = {
	# --- class perks (spec 7.3): levels 1, 3 and 5 of each class
	"perk.vovinam_1": {"finisher_dmg": 5.0,
		"name": "Lên đai", "from": "Vovinam cấp 1", "line": "đòn kết liễu [E] mạnh hơn (35 lên 40 sát thương)"},
	"perk.vovinam_3": {"counter_window": 0.04,
		"name": "Phản đòn chuẩn", "from": "Vovinam cấp 3", "line": "cửa sổ phản đòn dài hơn 0,04 giây"},
	"perk.vovinam_5": {"finisher_21": true, "throw_dmg": 2.0,
		"name": "Đòn chân số 21", "from": "Vovinam cấp 5", "line": "kẻ địch cuối của mỗi trận bị hạ bằng đòn kẹp cổ số 21; quật mạnh hơn"},
	"perk.lop_hoc_1": {"class_bonus_cv": 30.0,
		"name": "Chuyên cần", "from": "Lớp học cấp 1", "line": "mỗi buổi học đậu được thêm 30 Cóc Vàng"},
	"perk.lop_hoc_3": {"sprint_time": 1.15,
		"name": "Tỉnh ngủ", "from": "Lớp học cấp 3", "line": "chạy nước rút lâu hơn 15 %"},
	"perk.lop_hoc_5": {"stealth_detect": 0.85,
		"name": "Mắt cú vọ", "from": "Lớp học cấp 5", "line": "khi lén, vùng nhìn của bảo vệ nhỏ hơn 15 % và vạch nghi ngờ đầy chậm hơn 15 %"},
	"perk.do_an_1": {"typing_short_dmg": 1.15,
		"name": "Gõ mười ngón", "from": "Đồ án cấp 1", "line": "ở Màn 6 Capstone, từ ngắn (4 ký tự trở xuống) gây thêm 15 % sát thương khi gõ"},
	"perk.do_an_3": {"typing_time": 1.08,
		"name": "Chạy deadline", "from": "Đồ án cấp 3", "line": "đồng hồ ở các màn gõ phím dài hơn 8 %"},
	"perk.do_an_5": {"focus_refill": 1.15,
		"name": "Senior", "from": "Đồ án cấp 5", "line": "thanh tập trung (bullet time) đầy nhanh hơn 15 %"},
	"perk.can_tin_1": {"food_heal": 1.15,
		"name": "Khách quen căn tin", "from": "Căn tin cấp 1", "line": "đồ ăn hồi thêm 15 % máu"},
	"perk.can_tin_3": {"buff_time": 1.15,
		"name": "No lâu", "from": "Căn tin cấp 3", "line": "hiệu ứng đồ ăn kéo dài thêm 15 %"},
	"perk.can_tin_5": {"max_hp": 15.0,
		"name": "Bụng thép", "from": "Căn tin cấp 5", "line": "máu tối đa +15 (đạn súng vẫn tính theo phát)"},
	"perk.coi_thi_1": {"photo_steady": 0.85,
		"name": "Tay máy vững", "from": "Coi thi cấp 1", "line": "giữ máy ảnh ổn định nhanh hơn 15 %"},
	"perk.coi_thi_3": {"service_time": 0.85,
		"name": "Biên bản gọn", "from": "Coi thi cấp 3", "line": "lao động công ích ngắn hơn 15 %"},
	"perk.coi_thi_5": {"wanted_search": 0.85,
		"name": "Uy tín phòng thi", "from": "Coi thi cấp 5", "line": "vòng tìm kiếm của bảo vệ nhỏ hơn 15 %"},
	# --- ally abilities (spec 6.2): one per rank, the source id is "ally.<id>_<rank>" (StoryAllies)
	"ally.phuc_1": {"stall_price": 0.85,
		"name": "Mối ruột", "from": "Phúc bậc 1", "line": "đồ ăn vỉa hè rẻ hơn 15 %"},
	"ally.phuc_2": {"card_radar": true, "collect_radar_m": 80.0,
		"name": "Hóng hớt", "from": "Phúc bậc 2", "line": "thẻ thất lạc và trò nghịch chưa làm hiện trên radar trong 80 m"},
	"ally.phuc_3": {"revive_per_day": 1.0,
		"name": "Chí cốt", "from": "Phúc bậc 3", "line": "mỗi ngày một lần, gục trong nhiệm vụ thì Phúc ném lon Quái Thú tới: đứng dậy với 40 máu (vẫn tính một lần thua)"},
	"ally.linh_1": {"class_free_miss": 1.0,
		"name": "Vở ghi của Linh", "from": "Linh bậc 1", "line": "ở mọi lớp học, lỗi đầu tiên của buổi không bị tính"},
	"ally.linh_2": {"qte_window": 1.15, "choice_time": 5.0,
		"name": "Nhắc bài", "from": "Linh bậc 2", "line": "cửa sổ bấm nút dài hơn 15 %, ba lựa chọn lớn có thêm 5 giây"},
	"ally.linh_3": {"class_retake": true, "class_pay": 1.15,
		"name": "Kèm cặp", "from": "Linh bậc 3", "line": "mỗi tuần được học lại một lớp, điểm cao hơn được tính; tiền học thêm 15 %"},
	"ally.duy_1": {"stealth_radar": true,
		"name": "Trace", "from": "Anh Duy bậc 1", "line": "khi lén, bảo vệ hiện trên radar và có dấu nhìn xuyên tường trong 20 m"},
	"ally.duy_2": {"wanted_radar": true, "wanted_lose": 0.85,
		"name": "Camera phường", "from": "Anh Duy bậc 2", "line": "khi bị truy, người đuổi hiện trên radar và sao mất nhanh hơn 15 %"},
	"ally.duy_3": {"typo_shield": 1.0, "hack_time": 10.0,
		"name": "Hotfix", "from": "Anh Duy bậc 3", "line": "ở Màn 6 Capstone, một lỗi gõ mỗi màn không mất combo; đồng hồ phá hack thêm 10 giây"},
	"ally.bay_1": {"campus_star1_safe": true,
		"name": "Người nhà", "from": "Chú Bảy bậc 1", "line": "trong trường, sao đầu tiên chỉ là bị nhắc (bảo vệ không đuổi) và mất nhanh gấp đôi"},
	"ally.bay_2": {"dog_follow": true,
		"name": "Chó Lu", "from": "Chú Bảy bậc 2", "line": "vòng nghịch có Còi gọi Lu: Lu theo bạn 90 giây và húc người đuổi đầu tiên"},
	"ally.bay_3": {"bike_summon": true, "garage_price": 0.85,
		"name": "Đồ nghề của chú", "from": "Chú Bảy bậc 3", "line": "giữ [F] một giây là chú Bảy đem xe tới; tiệm sửa xe rẻ hơn 15 %"},
	# --- W9 shops (spec 12.1, 12.2), one block to lift into allies' TABLE. Allies' row format: the keys, then "name",
	# "from" and "line" (Perks.META; describe() prints "name (from): line"). The garage lines are unlocks
	# "bike.<line>_<tier>", each tier adds its step; the food buffs are runtime sources "buff.<id>", held by Buffs while
	# they last (+10 % at most, spec 12.1). Exceptions to the 15 % rule like choice_time: nitro_time and drift_charge are
	# additive, +0.15 a tier (+45 % stacked), on the free-roam bike only (spec 12.2; the races swap the profile out).
	# Keys for allies' test_perks: MUL_KEYS bike_top_speed, nitro_charge, stamina_regen, regen_rate, melee_dmg, dmg_taken
	# (focus_refill, sprint_time already there); EXEMPT_ADD nitro_time, drift_charge; ADD_KEYS max_hp (10 of 100).
	"bike.po_1": {"bike_top_speed": 1.02,
		"name": "Pô độ cấp 1", "from": "Tiệm Sửa Xe Tư Lốp", "line": "tốc độ tối đa của xe +2 %"},
	"bike.po_2": {"bike_top_speed": 1.04 / 1.02,
		"name": "Pô độ cấp 2", "from": "Tiệm Sửa Xe Tư Lốp", "line": "tốc độ tối đa của xe +4 % (cả hai cấp)"},
	"bike.po_3": {"bike_top_speed": 1.06 / 1.04,
		"name": "Pô độ cấp 3", "from": "Tiệm Sửa Xe Tư Lốp", "line": "tốc độ tối đa của xe +6 % (cả ba cấp)"},
	"bike.nitro_1": {"nitro_time": 0.15,
		"name": "Bình nitro cấp 1", "from": "Tiệm Sửa Xe Tư Lốp", "line": "nitro cháy lâu hơn 15 %"},
	"bike.nitro_2": {"nitro_time": 0.15,
		"name": "Bình nitro cấp 2", "from": "Tiệm Sửa Xe Tư Lốp", "line": "nitro cháy lâu hơn 30 % (cả hai cấp)"},
	"bike.nitro_3": {"nitro_time": 0.15,
		"name": "Bình nitro cấp 3", "from": "Tiệm Sửa Xe Tư Lốp", "line": "nitro cháy lâu hơn 45 % (cả ba cấp)"},
	"bike.lop_1": {"drift_charge": 0.15,
		"name": "Lốp bám cấp 1", "from": "Tiệm Sửa Xe Tư Lốp", "line": "drift nạp nitro nhanh hơn 15 %"},
	"bike.lop_2": {"drift_charge": 0.15,
		"name": "Lốp bám cấp 2", "from": "Tiệm Sửa Xe Tư Lốp", "line": "drift nạp nitro nhanh hơn 30 % (cả hai cấp)"},
	"bike.lop_3": {"drift_charge": 0.15,
		"name": "Lốp bám cấp 3", "from": "Tiệm Sửa Xe Tư Lốp", "line": "drift nạp nitro nhanh hơn 45 % (cả ba cấp)"},
	"buff.mat_nguoi": {"stamina_regen": 1.1,
		"name": "Mát người", "from": "Nước mía", "line": "thể lực hồi nhanh hơn 10 %"},
	"buff.tinh_tao": {"nitro_charge": 1.1,
		"name": "Tỉnh táo", "from": "Cà phê sữa đá", "line": "nitro nạp nhanh hơn 10 %"},
	"buff.no_bung": {"regen_rate": 1.1,
		"name": "No bụng", "from": "Bánh mì", "line": "máu hồi nhanh hơn 10 % ngoài trận"},
	"buff.chich_dien": {"focus_refill": 1.1,
		"name": "Chích điện", "from": "Chích Dâu", "line": "thanh tập trung đầy nhanh hơn 10 %"},
	"buff.hang_mau": {"melee_dmg": 1.1,
		"name": "Hăng máu", "from": "Quái Thú", "line": "đòn tay chân mạnh hơn 10 %"},
	"buff.tang_dong": {"sprint_time": 1.1,
		"name": "Tăng động", "from": "Trà sữa", "line": "chạy nước rút lâu hơn 10 %"},
	"buff.suon_bi_cha": {"max_hp": 10.0,
		"name": "Sườn bì chả", "from": "Cơm tấm", "line": "máu tối đa +10 (đạn súng vẫn tính theo phát)"},
	"buff.chac_bung": {"dmg_taken": 0.9,
		"name": "Chắc bụng", "from": "Bún bò", "line": "bị đánh đau ít hơn 10 % (đạn súng vẫn tính theo phát)"},
	"buff.giai_khat": {"stamina_regen": 1.05,
		"name": "Giải khát", "from": "Trà đá, Chè", "line": "thể lực hồi nhanh hơn 5 %"},
	"buff.lot_da": {"regen_rate": 1.05,
		"name": "Lót dạ", "from": "Cá viên chiên, Bánh bao, Mì trộn", "line": "máu hồi nhanh hơn 5 % ngoài trận"},
	# --- end W9 shops
}
## The metadata fields of a row (strings, never read as a key).
const META: Array[String] = ["name", "from", "line"]

## w9-allies: PERKS_ALL=1 in the environment (the sims' "every perk on" pass, spec 2.2) turns Perks on headless with every
## row of TABLE held, as if the profile owned all of them; PERKS_DROP=key1,key2 (an ablation) takes those keys out of
## every held row. Never set by the game.
const ALL_ENV: String = "PERKS_ALL"
const DROP_ENV: String = "PERKS_DROP"
static var enabled: bool = DisplayServer.get_name() != "headless" or OS.get_environment(ALL_ENV) == "1"
## The table in use (TABLE; tests swap in their own).
static var table: Dictionary = TABLE
## Runtime sources: source id -> {key: value} (the values given to hold, or TABLE's row when none were given).
static var held: Dictionary = _all_held()

## Bumped whenever a runtime source is held or released (with Progress.unlock_revision: the perks may have changed);
## PlayerCombat compares it to apply a max_hp change outside a fight (review S5).
static var revision: int = 0
static var _cache: Dictionary = {}
static var _cache_rev: int = -1
static var _cache_on: bool = true
static var _cache_table: Dictionary = {}


## PERKS_ALL's rows (see ALL_ENV), without PERKS_DROP's keys; {} without PERKS_ALL.
static func _all_held() -> Dictionary:
	if OS.get_environment(ALL_ENV) != "1":
		return {}
	var out: Dictionary = TABLE.duplicate(true)
	for k: String in OS.get_environment(DROP_ENV).split(",", false):
		for src: Variant in out.keys():
			(out[src] as Dictionary).erase(k.strip_edges())
	return out


## Turns a runtime source on (a food buff while it lasts). values {} = the source's row of the table.
static func hold(source: String, values: Dictionary = {}) -> void:
	if source == "":
		return
	held[source] = values if not values.is_empty() else (table.get(source, {}) as Dictionary)
	_cache.clear()
	revision += 1


static func release(source: String) -> void:
	if held.erase(source):
		_cache.clear()
		revision += 1


## Tests: no runtime sources, the shipped table, an empty cache.
static func reset() -> void:
	held.clear()
	table = TABLE
	_cache.clear()
	revision += 1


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


## Wave 9: the completion page's line of a source, "Phản đòn chuẩn (Vovinam cấp 3): cửa sổ phản đòn dài hơn 0,04 giây"
## (ProfilePage, "Năng lực đang có"); a row without a "name" reads as its "line" (stream shops' garage and food rows:
## "Pô độ cấp 1: ...", review S5), the id itself only when it has neither.
static func describe(source: String) -> String:
	var r: Variant = table.get(source, held.get(source, {}))
	if not (r is Dictionary):
		return source
	if String((r as Dictionary).get("name", "")) == "":
		var ln: String = String((r as Dictionary).get("line", ""))
		return ln if ln != "" else source
	var row: Dictionary = r
	var out: String = String(row["name"])
	if String(row.get("from", "")) != "":
		out += " (%s)" % String(row["from"])
	if String(row.get("line", "")) != "":
		out += ": " + String(row["line"])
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
	var by: Variant = _cache.get(kind)   # Wave 9: one dictionary per kind, so a read in a frame builds no string
	if by == null:
		by = {}
		_cache[kind] = by
	var d: Dictionary = by
	if d.has(key):
		return d[key]
	var v: Variant = _compute(kind, key)
	d[key] = v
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
