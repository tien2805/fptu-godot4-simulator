# File: res://scripts/story/SideRewards.gd
# Rewards of the side activities and the story ranks (plan 2026-11-01-w4-endings.md T5e): helmet and jacket colours for
# the bike rider, with plain names, unlocked by the S-rank count (best rank S of each side activity in SideRecords plus
# each story mission with a best rank S in the unlock file). The choice is kept in the unlock file ([side_rewards]) and
# applied when the bike's rider is built (PlayerBike: apply_rider). w5-side T4: a pick in the phone's "Tủ đồ" tab
# (StoryPhone) shows at once (apply_live rebuilds the seated rider), or, while the story is busy (a mission, a side
# activity, a cinematic), as soon as it is free again (StorySideActivities applies the pending look in its idle check).
class_name SideRewards
extends RefCounted

const SECTION: String = "side_rewards"
const T_LIVE: String = "Chọn là đổi ngay trên xe."
const T_PENDING: String = "Đang bận việc: mũ và áo mới hiện khi xong."
## Items with need -1 open by a feat, not by the S count: their ids in the unlock file ([side_rewards] "open").
const OPEN_KEY: String = "open"

## A pick waits for the story to be free (apply_live while busy).
static var pending: bool = false
## {id, name, color, need (S ranks)}; the first of each list is the default and always open.
const HELMETS: Array = [
	{"id": "xanh_fpt", "name": "Xanh FPT", "color": Color("#0066CC"), "need": 0},
	{"id": "cam_fpt", "name": "Cam FPT", "color": Color("#F37021"), "need": 1},
	{"id": "den_nham", "name": "Đen nhám", "color": Color("#1C1D21"), "need": 3},
	{"id": "trang_sua", "name": "Trắng sữa", "color": Color("#EDE6D6"), "need": 5},
	{"id": "vang_kim", "name": "Vàng kim", "color": Color("#D4A62A"), "need": 8},
]
const JACKETS: Array = [
	{"id": "mac_dinh", "name": "Áo mặc định", "color": null, "need": 0},
	{"id": "do_do", "name": "Đỏ đô", "color": Color("#7A1F2B"), "need": 2},
	{"id": "xanh_reu", "name": "Xanh rêu", "color": Color("#4B5B32"), "need": 4},
	{"id": "tim_than", "name": "Tím than", "color": Color("#2E2A5A"), "need": 6},
	{"id": "hong_neon", "name": "Hồng neon", "color": Color("#FF4FA3"), "need": 9},
	{"id": "tay_lai_lua", "name": "Tay lái lụa", "color": Color("#B0123F"), "need": -1, "lock": "??? · Huy chương Vàng Màn 1"},
]


static func items(kind: String) -> Array:
	return HELMETS if kind == "helmet" else JACKETS


## S ranks so far: side activities + story missions.
static func s_count() -> int:
	var n: int = SideRecords.s_count()
	for l: Variant in StoryChapters.best_ranks().values():
		if String(l) == "S":
			n += 1
	return n


static func item(kind: String, id: String) -> Dictionary:
	for it: Dictionary in items(kind):
		if String(it["id"]) == id:
			return it
	return {}


static func is_unlocked(kind: String, id: String, n: int = -1) -> bool:
	var it: Dictionary = item(kind, id)
	return not it.is_empty() and _open(it, n if n >= 0 else s_count())


## Open at S count n: by the count, or (need -1) when its feat opened it (open_item).
static func _open(it: Dictionary, n: int) -> bool:
	if int(it["need"]) < 0:
		return String(it["id"]) in (StoryChapters._load(StoryChapters.unlocks_path).get_value(SECTION, OPEN_KEY, []) as Array)
	return n >= int(it["need"])


## Opens a need -1 item (Màn 1's first Vàng: the jacket "Tay lái lụa"); false when already open or not saved.
static func open_item(id: String) -> bool:
	if StoryChapters._guarded(StoryChapters.unlocks_path):
		return false
	var cfg: ConfigFile = StoryChapters._load(StoryChapters.unlocks_path)
	var ids: Array = cfg.get_value(SECTION, OPEN_KEY, [])
	if id in ids:
		return false
	ids.append(id)
	cfg.set_value(SECTION, OPEN_KEY, ids)
	return cfg.save(StoryChapters.unlocks_path) == OK


static func chosen(kind: String) -> String:
	var id: String = String(StoryChapters._load(StoryChapters.unlocks_path).get_value(SECTION, kind, ""))
	return id if is_unlocked(kind, id) else String(items(kind)[0]["id"])


## Picks an unlocked item; false when locked or unknown (or the real file in a headless run).
static func choose(kind: String, id: String) -> bool:
	if not is_unlocked(kind, id) or StoryChapters._guarded(StoryChapters.unlocks_path):
		return false
	var cfg: ConfigFile = StoryChapters._load(StoryChapters.unlocks_path)
	cfg.set_value(SECTION, kind, id)
	cfg.save(StoryChapters.unlocks_path)
	return true


## The rider's look: the chosen helmet colour, the chosen jacket colour as the shirt (the default jacket leaves it).
## w11-shops2: a bought outfit and accessory (Outfits) go on top through "wear": the helmet colour stays, the outfit covers
## the jacket.
static func apply_rider(ro: Dictionary) -> void:
	ro["helmet_color"] = item("helmet", chosen("helmet"))["color"]
	var j: Variant = item("jacket", chosen("jacket"))["color"]
	if j is Color:
		ro["shirt_color"] = j
	var wear: Dictionary = Outfits.look(Outfits.current(), Outfits.hat())
	if not wear.is_empty():
		ro["wear"] = wear


## Shows the chosen look on the bike's rider now (true), or keeps it pending while the story is busy (false). fr: FreeRoam.
static func apply_live(fr: Node) -> bool:
	pending = true
	if fr == null or not is_instance_valid(fr) or not live_ok(fr):
		return false
	var b: Node = fr.get("bike") as Node
	if b == null or not is_instance_valid(b) or not b.has_method("refresh_rider_look"):
		return false
	b.call("refresh_rider_look")
	pending = false
	return true


## The story is free for a new rider: no mission, side activity, beat run or cinematic.
static func live_ok(fr: Node) -> bool:
	if fr.get("cine_player") != null:
		return false
	var sa: Variant = fr.get("side_activities")   # w8-world: KHÁM PHÁ CAMPUS has side activities too
	if sa != null and is_instance_valid(sa) and (sa as Object).get("current") != null:
		return false
	var sr: Variant = fr.get("story_roam")
	if sr != null and is_instance_valid(sr):
		var s: Object = sr as Object
		if s.get("mission_node") != null or bool(s.get("busy")) or String(s.get("running")) != "":
			return false
	return true


## Plain names of what opens between two S counts ("Mũ Cam FPT", "Áo Đỏ đô").
static func unlocked_between(before: int, after: int) -> Array[String]:
	var out: Array[String] = []
	for kind: String in ["helmet", "jacket"]:
		for it: Dictionary in items(kind):
			var need: int = int(it["need"])
			if need > before and need <= after:
				out.append(("Mũ " if kind == "helmet" else "Áo ") + String(it["name"]))
	return out


## The phone's "Tủ đồ" rows: [text, kind, id, unlocked, chosen].
static func rows() -> Array:
	var n: int = s_count()
	var out: Array = []
	for kind: String in ["helmet", "jacket"]:
		var cur: String = chosen(kind)
		for it: Dictionary in items(kind):
			var on: bool = _open(it, n)
			var t: String = String(it["name"]) if on else String(it.get("lock", "??? · cần %d hạng S" % int(it["need"])))
			if String(it["id"]) == cur:
				t += " (đang dùng)"
			out.append([t, kind, String(it["id"]), on, String(it["id"]) == cur])
	return out
