# File: res://scripts/story/StoryWeek.gd
# The student week (Wave 9 stream week, spec 5.3, 5.4, 7.5; plan 2026-11-17-w9-week.md): the shape of
# StoryDirector.week, its tolerant reader, the GPA of the week's classes and the tiết chính (the class of the day).
#   week = {"slots": {day: use}, "classes": [{"day", "id", "level", "rank"}], "hangouts": [ally id], "retake": bool,
#           "revive_day": int}
#   a slot's use: "" (unused), "class:<id>:<level>:<rank>", "ally:<id>" or "sleep" (StoryDirector.use_slot writes it).
# GPA: the best SESSIONS class grades passed in this run's story slots, summed and divided by SESSIONS (a missing
# session counts 0). Ending F asks for NEED or more (StoryDirector.evaluate_ending).
# Static only: no autoload identifiers (StoryDirector reaches it by class_name).
class_name StoryWeek
extends RefCounted

## The class ids (StoryClasses has their stages, places and titles).
const CLASS_IDS: Array[String] = ["vovinam", "lop_hoc", "do_an", "can_tin", "coi_thi"]
const CLASS_NAMES: Dictionary = {"vovinam": "Vovinam", "lop_hoc": "Lớp học", "do_an": "Đồ án", "can_tin": "Căn tin",
	"coi_thi": "Coi thi"}
const POINTS: Dictionary = {"S": 4.0, "A": 3.5, "B": 2.5, "C": 1.5}
const SESSIONS: int = 4
const NEED: float = 3.2
const MAX_LEVEL: int = 5
## Tiết chính, the class of the day (x1.5 Cóc Vàng): Day 6 takes any class ("*").
const MAIN_CLASS: Dictionary = {1: "vovinam", 2: "do_an", 3: "lop_hoc", 4: "can_tin", 5: "coi_thi", 6: "*"}
const MAIN_MULT: float = 1.5


static func default_week() -> Dictionary:
	return {"slots": {}, "classes": [], "hangouts": [], "retake": false, "revive_day": -1}


## A week read from a save (or an edited file): every field present, with its type; junk is dropped.
static func clean(v: Variant) -> Dictionary:
	var w: Dictionary = default_week()
	if not (v is Dictionary):
		return w
	var d: Dictionary = v
	var sl: Variant = d.get("slots", {})
	if sl is Dictionary:
		for k: Variant in (sl as Dictionary).keys():
			var ks: String = str(k)
			var use: Variant = (sl as Dictionary)[k]
			if ks.is_valid_int() and int(ks) >= 0 and int(ks) <= 7 and (use is String or use is StringName) and valid_use(String(use)):
				(w["slots"] as Dictionary)[int(ks)] = String(use)
	var cl: Variant = d.get("classes", [])
	if cl is Array:
		for e: Variant in cl:
			if e is Dictionary:
				var c: Dictionary = e
				var cid: String = str(c.get("id", ""))
				var rank: String = str(c.get("rank", ""))
				if cid in CLASS_IDS and POINTS.has(rank):
					(w["classes"] as Array).append({"day": int(c.get("day", 0)) if (c.get("day", 0) is int or c.get("day", 0) is float) else 0,
						"id": cid, "level": clampi(int(c.get("level", 1)) if (c.get("level", 1) is int or c.get("level", 1) is float) else 1, 1, MAX_LEVEL),
						"rank": rank})
	var hg: Variant = d.get("hangouts", [])
	if hg is Array:
		for h: Variant in hg:
			if (h is String or h is StringName) and String(h) != "" and not ((w["hangouts"] as Array).has(String(h))):
				(w["hangouts"] as Array).append(String(h))
	var rt: Variant = d.get("retake", false)
	w["retake"] = rt if rt is bool else false
	var rv: Variant = d.get("revive_day", -1)
	w["revive_day"] = int(rv) if (rv is int or rv is float) else -1
	return w


## true for "", "sleep", "ally:<id>" and "class:<id>:<level>:<rank>".
static func valid_use(use: String) -> bool:
	if use == "" or use == "sleep":
		return true
	if use.begins_with("ally:"):
		return use.length() > 5
	if use.begins_with("class:"):
		var p: PackedStringArray = use.split(":")
		return p.size() == 4 and p[1] in CLASS_IDS and p[2].is_valid_int() and POINTS.has(p[3])
	return false


static func class_use(id: String, level: int, rank: String) -> String:
	return "class:%s:%d:%s" % [id, level, rank]


## The grade points of the best SESSIONS classes, best first.
static func best_points(week: Dictionary) -> Array[float]:
	var pts: Array[float] = []
	for c: Variant in week.get("classes", []):
		if c is Dictionary:
			pts.append(float(POINTS.get(String((c as Dictionary).get("rank", "")), 0.0)))
	pts.sort()
	pts.reverse()
	if pts.size() > SESSIONS:
		pts.resize(SESSIONS)
	return pts


## The week's GPA: the best SESSIONS grades over SESSIONS (a missing session counts 0).
static func gpa(week: Dictionary) -> float:
	var s: float = 0.0
	for p: float in best_points(week):
		s += p
	return s / float(SESSIONS)


## The GPA of the sessions held so far (what the phone shows: "3,0 (2 buổi)"); 0 with none.
static func gpa_so_far(week: Dictionary) -> float:
	var pts: Array[float] = best_points(week)
	if pts.is_empty():
		return 0.0
	var s: float = 0.0
	for p: float in pts:
		s += p
	return s / float(pts.size())


## Classes passed in a story slot this run.
static func sessions(week: Dictionary) -> int:
	return (week.get("classes", []) as Array).size()


## The sessions the GPA counts (the best SESSIONS of them): what the cards show as "N buổi".
static func counted_sessions(week: Dictionary) -> int:
	return mini(sessions(week), SESSIONS)


static func passes(week: Dictionary) -> bool:
	return gpa(week) >= NEED - 0.0001


## "3,0": one decimal with a comma (Vietnamese).
static func fmt_gpa(v: float) -> String:
	return ("%.1f" % v).replace(".", ",")


## The tiết chính of day n ("" for days without a slot, "*" = any class).
static func main_class(n: int) -> String:
	return String(MAIN_CLASS.get(n, ""))


static func is_main(n: int, id: String) -> bool:
	var m: String = main_class(n)
	return m != "" and (m == "*" or m == id)


static func class_name_of(id: String) -> String:
	return String(CLASS_NAMES.get(id, id))


## The friends a hangout names (stream allies may add theirs here).
const ALLY_NAMES: Dictionary = {"phuc": "Phúc", "linh": "Linh", "duy": "Anh Duy", "bay": "Chú Bảy"}   # StoryAllies.IDS


static func ally_name(id: String) -> String:
	return String(ALLY_NAMES.get(id, id.capitalize()))


## A slot's use in words: "Vovinam cấp 2 · hạng A", "đi chơi với Linh", "ngủ nướng" ("" when unused).
static func use_text(use: String) -> String:
	if use == "":
		return ""
	if use == "sleep":
		return "ngủ nướng"
	if use.begins_with("ally:"):
		return "đi chơi với " + ally_name(use.substr(5))
	if use.begins_with("class:"):
		var p: PackedStringArray = use.split(":")
		if p.size() == 4:
			return "%s cấp %s · hạng %s" % [class_name_of(p[1]), p[2], p[3]]
	return use


## The morning card's report of the day before (spec 7.5): "Hôm qua: Vovinam cấp 2 · hạng A" and, from Day 2 on, the
## second line "Buổi học: 2/4 · GPA 3,0" ("" for a day without a slot before it, or one an older save never had).
static func day_report(week: Dictionary, n: int) -> String:
	if n < 2 or main_class(n - 1) == "":
		return ""
	var use: Variant = (week.get("slots", {}) as Dictionary).get(n - 1, "")
	if not (use is String) or String(use) == "":
		return ""   # a save from before Wave 9 had no slot that day
	var t: String = "Hôm qua: " + use_text(String(use))
	return t + "\nBuổi học: %d/%d · GPA %s" % [counted_sessions(week), SESSIONS, fmt_gpa(gpa_so_far(week))]
