# File: res://scripts/story/Feats.gd
# Wave 11 stream story2 (spec 2026-11-17-waves-8-9-master-design.md 17.9): the mission feats ("Thành tích"), three named
# ones per ranked beat of StoryRank.MISSIONS (31 x 3 = 93; the table with its tests: plan 2026-12-24-w11-story2.md).
#   record(beat_id, stats, info)   after a won mission (StoryMission.finish after StoryRank.evaluate; d4_escape from
#                                  StoryDirector.on_horror_result): the feats this run earned are ticked in the profile
#                                  ("<beat>.<n>" in [done] feat) and paid Payouts.FEAT once each ("feat.<beat>.<n>").
#                                  Returns the newly earned rows [{"id", "name", "desc", "paid"}].
#   met(beat_id, stats, info)      which of the three the run meets (no side effect)
#   count(beat_id)                 how many are ticked; "2/3" on CHỌN CẢNH (text())
#   card_lines(beat_id, fresh)     the results card's lines: the new ones, the ones owned, the ones still missing
# A row is [name, what to do, conditions]; a condition is [key, op, value], all of them must hold. The key is looked up in
# the done info, then in the stats. A key that starts with "@" is a public counter of the mission or of its engine
# ("@chase.attack_hits"): probe() reads it off the running mission and StoryMission puts it into the stats under the same
# key. A key nobody recorded never earns a feat, except the pure event counts in COUNTS (not written while they are 0).
# ops: "min" (>=), "max" (<=), "eq", "is" (bool), "has" (an array holds the value).
# Feats are global (the profile), never in the story save: a rewind or a new story keeps them and never pays again.
# No GameFX / StageManager / StoryDirector identifiers here (class_name scripts compile before the autoloads in tests).
class_name Feats
extends RefCounted

const GROUP: String = "feat"
const GROUP_TITLE: String = "Thành tích nhiệm vụ"
const GROUP_ORDER: int = 12
const PER_BEAT: int = 3
const R_PAY: String = "thành tích %s"
const T_NEW: String = "+%d Cóc Vàng · %s"
const T_NEW_FREE: String = "+ Thành tích mới · %s"
const T_HAVE: String = "Đã có · %s"
const T_MISSING: String = "Chưa có · %s: %s"
## Event counts a mission writes only when the event happens: not there = 0.
const COUNTS: Array[String] = ["ko", "headshots", "rams", "vases", "staggers", "counters", "finishers", "sprint_s"]

## beat id -> three rows [name, what to do, [[key, op, value], ...]].
const TABLE: Dictionary = {
	"d1_stakeout": [
		["Paparazzi", "3 ảnh rõ, không ảnh mờ", [["photos", "min", 3], ["blurs", "eq", 0]]],
		["Người vô hình", "Không bị nghi lần nào", [["seen", "eq", 0]]],
		["Chụp lẹ rồi về", "Xong trong 40 giây", [["time", "max", 40]]]],
	"d1_chase": [
		["Đường tắt căn tin", "Băng qua căn tin chặn đầu", [["shortcut", "is", true]]],
		["Môn thể dục tự chọn", "Nhảy 2 vật cản, trượt 1 lần", [["vaults", "min", 2], ["slides", "min", 1]]],
		["Bám như đòi nợ", "Không cho nó kịp dừng lại cà khịa", [["taunts", "eq", 0]]]],
	"d1_brawl": [
		["Nhìn phát biết liền", "Phản đòn 3 lần", [["counters", "min", 3]]],
		["Chuỗi tám", "Chuỗi đòn 8", [["best_flow", "min", 8]]],
		["Còn kịp ăn tối", "Xong trong 60 giây", [["time", "max", 60]]]],
	"d1_corridor": [
		["Dám quay đầu", "Nghe tiếng sau lưng thì quay lại nhìn", [["@events", "has", "behind"]]],
		["Đi luôn không ngoái", "Hết hành lang trong 33 giây", [["time", "max", 33]]],
		["Đi dạo với ma", "Lang thang trên 60 giây", [["time", "min", 60]]]],
	"d2_chase": [
		["Dọn đường", "4 pha hạ gục đẹp", [["takedowns", "min", 4]]],
		["Không sót con nào", "Không để ai chạy thoát, không rớt lần nào", [["escaped", "eq", 0], ["fails", "eq", 0]]],
		["Né như né deadline", "Dính tối đa 1 đòn", [["@chase.attack_hits", "max", 1]]]],
	"d2_drift": [
		["Một phát ăn luôn", "Thắng ngay lần đua đầu", [["losses", "eq", 0]]],
		["Vua ôm cua", "Drift đẹp 7 trên 8 cua, không thua lần nào", [["@duel.corner_bonuses", "min", 7], ["losses", "eq", 0]]],
		["Đua sạch", "Thắng mà không đạp phát nào", [["ko", "eq", 0]]]],
	"d2_bridge": [
		["Chạy trước tính sau", "Tới bờ kênh trong 12 giây", [["time", "max", 12]]],
		["Đi bộ cho khoẻ", "Tới nơi mà không chạy bước nào", [["sprint_s", "max", 0.2]]],
		["Đứng ngắm mắt sói", "Nán lại trên 45 giây", [["time", "min", 45]]]],
	"d2_duel": [
		["Sạch bong", "Không trúng đòn nào", [["dmg", "eq", 0]]],
		["Học thuộc bài", "Phản đòn 4 lần", [["counters", "min", 4]]],
		["Trói lẹ còn ngủ", "Xong trong 40 giây", [["time", "max", 40]]]],
	"d3_sneak": [
		["Ma xó", "Không ai thấy", [["spotted", "is", false]]],
		["Để yên cho người ta ngủ", "Ông bảo vệ ngủ gật vẫn còn ngủ", [["@asleep", "is", true]]],
		["Đi tắt đón đầu", "Xong trong 75 giây", [["time", "max", 75]]]],
	"d3_gunfight": [
		["Ma nơ canh thứ mười", "Trốn giữa đám ma nơ canh tới cùng", [["hidden", "is", true]]],
		["Thợ cẩu tay ngang", "Thả container trúng đích", [["crane", "is", true]]],
		["Ngắm kỹ rồi bắn", "8 phát trúng đầu", [["headshots", "min", 8]]]],
	"d3_crates": [
		["Đập lẹ còn về", "Phá hết khi còn 15 giây", [["all", "is", true], ["@time_left", "min", 15]]],
		["Không trầy miếng nào", "Phá hết, không mất máu", [["all", "is", true], ["dmg", "eq", 0]]],
		["Một lần là xong", "Phá hết, không rớt lần nào", [["all", "is", true], ["fails", "eq", 0]]]],
	"d3_boss": [
		["Trúng số độc đắc", "Thả container đè xe nâng", [["crane", "is", true]]],
		["Bằng lái B2", "Húc trúng hông 3 lần", [["rams", "min", 3]]],
		["Xe nâng né mình", "Mất tối đa 60 máu", [["dmg", "max", 60]]]],
	"d4_canteen": [
		["Nhìn phát ra cừu", "Không chỉ nhầm ai", [["wrong", "eq", 0]]],
		["Khay cơm bất tử", "Không làm rớt khay", [["drops", "eq", 0]]],
		["Khỏi cần nhắc", "Đoán ra trước gợi ý thứ ba", [["@hints_given", "max", 2]]]],
	"d4_brawl": [
		["Dọn bàn", "3 đòn kết liễu", [["finishers", "min", 3]]],
		["Combo cơm trưa", "Chuỗi đòn 10", [["best_flow", "min", 10]]],
		["Áo còn mặc được", "Mất tối đa 80 máu", [["dmg", "max", 80]]]],
	"d4_escape": [
		["Không ai bắt được tao", "Không bị bắt lần nào", [["fails", "eq", 0]]],
		["Dân buôn pin", "Nhặt đủ 3 cục pin", [["batteries", "min", 3]]],
		["Mắt mèo", "Thoát mà không nhặt cục pin nào", [["batteries", "eq", 0]]]],
	"d5_stealth": [
		["Như chưa từng tới", "Không ai thấy", [["spotted", "is", false]]],
		["Áo vẫn phẳng", "Không mất máu", [["dmg", "eq", 0]]],
		["Quen đường quen lối", "Xong trong 75 giây", [["time", "max", 75]]]],
	"d5_gunfight": [
		["Domino", "Xô đổ dãy tủ rack đè trúng một đứa", [["domino", "min", 1]]],
		["Mắt còn tốt", "6 phát trúng đầu", [["headshots", "min", 6]]],
		["Núp là một nghệ thuật", "Mất tối đa 80 máu", [["dmg", "max", 80]]]],
	"d5_hack": [
		["Kín như bưng", "Không rò rỉ lần nào", [["leaks", "eq", 0]]],
		["Vừa gõ vừa né", "Bảo vệ xông vào mà không mất máu", [["breach_clean", "is", true]]],
		["Mười ngón", "Gõ sai tối đa 3 lần", [["@hack.typos", "max", 3]]]],
	"d5_duel": [
		["Bấm phát trúng luôn", "Đòn cuối bấm đúng ngay lần đầu", [["qte_clean", "is", true]]],
		["Đọc vị hàng fake", "Phản đòn 5 lần", [["counters", "min", 5]]],
		["Đứt tay chút xíu", "Mất tối đa 40 máu", [["dmg", "max", 40]]]],
	"d6_shop": [
		["Nhân viên của tháng", "Combo 8 ly", [["best_combo", "min", 8]]],
		["Không lộn ly nào", "Không pha sai, không trễ", [["wrong", "eq", 0], ["late", "eq", 0]]],
		["Tay nhanh hơn não", "Xong trong 75 giây", [["time", "max", 75]]]],
	"d6_backroom": [
		["Rón rén", "Bảo vệ không nghi gì", [["noticed", "is", false]]],
		["DJ tay ngang", "Bật nhạc che tiếng phá két", [["music", "is", true]]],
		["Vô ra như chợ", "Xong trong 25 giây", [["time", "max", 25]]]],
	"d6_boat": [
		["Lái êm như ru", "Va tối đa 2 lần", [["hits", "max", 2]]],
		["Dọn kênh", "Hạ 7 jet ski", [["kos", "min", 7]]],
		["Trả cano nguyên vẹn", "Còn 70 máu cano, không rớt lần nào", [["hull", "min", 70], ["fails", "eq", 0]]]],
	"d7_parking": [
		["Bầy Sói về rừng", "3 pha hạ gục đẹp", [["takedowns", "min", 3]]],
		["Gửi xe miễn phí", "Không rớt lần nào", [["fails", "eq", 0]]],
		["Chưa ai chạm được", "Dính tối đa 1 đòn", [["@chase.attack_hits", "max", 1]]]],
	"d7_warehouse": [
		["Hoàn hàng, không nhận", "Ném thùng trả lại, trúng Húc 1 lần", [["@pf.throw_hits", "min", 1]]],
		["Kho gọn trong 90 giây", "Xong trong 90 giây", [["time", "max", 90]]],
		["Bảo hiểm khỏi đền", "Mất tối đa 100 máu", [["dmg", "max", 100]]]],
	"d7_servers": [
		["Bấm phát trúng luôn, lần hai", "Đòn cuối bấm đúng ngay lần đầu", [["qte_clean", "is", true]]],
		["Bài cũ ôn lại", "Phản đòn 5 lần", [["counters", "min", 5]]],
		["Không cần băng cá nhân", "Mất tối đa 40 máu", [["dmg", "max", 40]]]],
	"d7_mannequins": [
		["Đứng hình đúng lúc", "Không ai thấy", [["spotted", "is", false]]],
		["Đi lướt showroom", "Xong trong 32 giây", [["time", "max", 32]]],
		["Chỉ xem không mua", "Không mất máu", [["dmg", "eq", 0]]]],
	"d7_lasers": [
		["Dẻo như bún", "Không chạm tia nào", [["trips", "eq", 0]]],
		["Chạy một lèo", "Xong trong 18 giây", [["time", "max", 18]]],
		["Múa trong đèn đỏ", "Ở trong đó 45 giây mà không chạm tia nào", [["trips", "eq", 0], ["time", "min", 45]]]],
	"d7_boss1": [
		["Né tia đỏ", "Không trúng loạt bắn ngắm nào", [["@volley_hits", "eq", 0]]],
		["Giữ giùm đồ cổ", "Vỡ tối đa 2 bình", [["vases", "max", 2]]],
		["Nhắm cái trán", "5 phát trúng đầu", [["headshots", "min", 5]]]],
	"d7_boss2": [
		["Sạch bong", "Không trúng đòn nào", [["hits", "eq", 0]]],
		["Rọi cho tỉnh", "Làm Lọ choáng 3 lần", [["staggers", "min", 3]]],
		["Thợ điện", "Bật điện lại trong 35 giây", [["time", "max", 35]]]],
	"d7_boss3": [
		["Sạch bong, bản cuối", "Không trúng đòn nào", [["dmg", "eq", 0]]],
		["Tốt nghiệp môn kiếm", "Đòn cuối bấm đúng ngay lần đầu", [["qte_clean", "is", true]]],
		["Thầy ra chiêu gì cũng biết", "Phản đòn 5 lần", [["counters", "min", 5]]]],
	"d7_typing": [
		["Không lọt một chữ", "Không rò rỉ lần nào", [["leaks", "eq", 0]]],
		["Combo thủ khoa", "Combo 10", [["max_combo", "min", 10]]],
		["Xoá cả phím Backspace", "Không gõ sai chữ nào", [["@hack.typos", "eq", 0]]]],
}


# ---------------------------------------------------------------------------
# Reading
# ---------------------------------------------------------------------------
static func has(beat_id: String) -> bool:
	return TABLE.has(beat_id)


static func id_of(beat_id: String, n: int) -> String:
	return "%s.%d" % [beat_id, n]


## Every feat id, in story order.
static func ids() -> Array[String]:
	var out: Array[String] = []
	for b: String in TABLE.keys():
		for n: int in PER_BEAT:
			out.append(id_of(b, n + 1))
	return out


static func owned(beat_id: String, n: int) -> bool:
	return Progress.done(GROUP, id_of(beat_id, n))


static func count(beat_id: String) -> int:
	var c: int = 0
	if has(beat_id):
		for n: int in PER_BEAT:
			if owned(beat_id, n + 1):
				c += 1
	return c


## "2/3" ("" for a beat without feats).
static func text(beat_id: String) -> String:
	return "%d/%d" % [count(beat_id), PER_BEAT] if has(beat_id) else ""


## The numbers of the feats (1..3) this run meets.
static func met(beat_id: String, stats: Dictionary, info: Dictionary = {}) -> Array[int]:
	var out: Array[int] = []
	var rows: Array = TABLE.get(beat_id, [])
	for i: int in rows.size():
		var ok: bool = true
		for c: Array in rows[i][2]:
			if not _holds(c, stats, info):
				ok = false
				break
		if ok:
			out.append(i + 1)
	return out


static func _holds(c: Array, stats: Dictionary, info: Dictionary) -> bool:
	var key: String = String(c[0])
	var v: Variant = info.get(key, stats.get(key, null))
	if v == null and key in COUNTS:
		v = 0
	if v == null:
		return false
	var want: Variant = c[2]
	match String(c[1]):
		"min":
			return (v is int or v is float) and float(v) >= float(want) - 1e-4
		"max":
			return (v is int or v is float) and float(v) <= float(want) + 1e-4
		"eq":
			return (v is int or v is float) and absf(float(v) - float(want)) <= 1e-3
		"is":
			return v is bool and bool(v) == bool(want)
		"has":
			return v is Array and (v as Array).has(want)
	return false


## The "@" keys the feats of a beat read.
static func probes(beat_id: String) -> Array[String]:
	var out: Array[String] = []
	for row: Array in TABLE.get(beat_id, []):
		for c: Array in row[2]:
			var k: String = String(c[0])
			if k.begins_with("@") and not (k in out):
				out.append(k)
	return out


## The values of the "@" keys read off the mission object: {"@chase.attack_hits": 1, ...}. What is not there is left out.
static func probe(mission: Object, beat_id: String) -> Dictionary:
	var out: Dictionary = {}
	for k: String in probes(beat_id):
		var o: Variant = mission
		for part: String in k.substr(1).split("."):
			o = (o as Object).get(part) if o is Object and is_instance_valid(o) else null
		if o != null:
			out[k] = (o as Array).duplicate() if o is Array else o
	return out


## What the feats of the night escape (d4_escape, not a StoryMission) read: the catches, and the batteries the player
## picked up in `night` (a NightBuilding; left out when the escape is reported without the scene).
static func horror_stats(night: Variant, catches: int) -> Dictionary:
	var out: Dictionary = {"fails": catches}
	if night is Object and is_instance_valid(night) and "batteries" in night:
		var n: int = 0
		for b: Dictionary in night.get("batteries"):
			if bool(b.get("taken", false)):
				n += 1
		out["batteries"] = n
	return out


# ---------------------------------------------------------------------------
# Recording
# ---------------------------------------------------------------------------
static func record(beat_id: String, stats: Dictionary, info: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for n: int in met(beat_id, stats, info):
		var row: Array = TABLE[beat_id][n - 1]
		var id: String = id_of(beat_id, n)
		var paid: int = Progress.pay_once("feat." + id, "x", {"x": Payouts.FEAT}, R_PAY % String(row[0]))
		if Progress.mark(GROUP, id):
			out.append({"id": id, "name": String(row[0]), "desc": String(row[1]), "paid": paid})
	return out


## The results card's lines: a new feat (green, with its pay), then "Đã có" and "Chưa có" with what it asks for.
static func card_lines(beat_id: String, fresh: Array) -> Array[String]:
	var out: Array[String] = []
	var new_ids: Array[String] = []
	for f: Dictionary in fresh:
		new_ids.append(String(f["id"]))
		out.append(T_NEW % [int(f["paid"]), String(f["name"])] if int(f["paid"]) > 0 else T_NEW_FREE % String(f["name"]))
	var rows: Array = TABLE.get(beat_id, [])
	for i: int in rows.size():
		var id: String = id_of(beat_id, i + 1)
		if id in new_ids:
			continue
		out.append(T_HAVE % String(rows[i][0]) if owned(beat_id, i + 1) else T_MISSING % [String(rows[i][0]), String(rows[i][1])])
	return out


## The ledger row "Thành tích nhiệm vụ" (StoryDirector registers it at start-up).
static func register_groups() -> void:
	Progress.register_group(GROUP, GROUP_TITLE, TABLE.size() * PER_BEAT, GROUP_ORDER)
