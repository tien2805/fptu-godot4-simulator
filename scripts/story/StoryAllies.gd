# File: res://scripts/story/StoryAllies.gd
# The four allies to text (Wave 9 stream allies, spec 2026-11-17-waves-8-9-master-design.md section 6): Phúc, Linh, Anh
# Duy, Chú Bảy. Each has three closeness ranks ("bậc"), global like everything in Progress (2.1): a second story run
# continues where the first stopped. A hangout is a chat scene in the phone (AllyScenes, played by PhoneChat) that uses
# the day's free slot, raises the rank, unlocks the rank's ability (the Perks source "ally.<id>_<rank>") and pays the
# 100 CV gift ("lì xì").
#   rank(id)                          Progress.level("ally.<id>"), 0..3
#   available(id, director, roam)     "" or why not (the ally: not known yet, reported, at the top rank; the day: not a
#                                     free beat, the slot used; the roam: wanted, riding, a mission, a cinematic)
#   start(id, director, roam)         commits the hangout (the slot through director.use_slot("ally", id, {}) when the
#                                     director has it, the rank, the unlock, [done] ally <id>_<rank>, the gift) and returns
#                                     what PhoneChat plays: {"ok", "reason", "id", "rank", "scene", "greet", "gift",
#                                     "ability", "line"}
#   maybe_invite(director)            the morning invitation: on a free beat the available ally with the lowest rank sends
#                                     one short text, once per beat (flags["ally_invite_<step>"])
#   build_today_row(list, phone)      the "[2] NHẮN BẠN" row of stream week's "Hôm nay" page: one button per ally
#   register_groups()                 the completion group "ally" (12; PrankWheel.register_groups calls it)
#   revive_left(director) / use_revive(director)   "Chí cốt" (Phúc rank 3): once per story day
#   wire_today()                      TodayPage.ally_builder = build_today_row (stream week's page; skipped without it)
#   retake(director, id, info)        "Kèm cặp" (Linh rank 3, class_retake): once a week a class already passed today is
#                                     taken again and the better grade stands (stream week's use_slot calls it first)
# The day's slot and the run's hangouts live in stream week's director.week ({"slots": {day: use}, "hangouts": [...],
# "revive_day": d}); a director without `week` (this stream's branch alone, old tests) keeps the hangouts and the revive
# day in flags. Static only, no autoload identifiers (class_name scripts compile before the autoloads in tests).
class_name StoryAllies
extends RefCounted

const IDS: Array[String] = ["phuc", "linh", "duy", "bay"]
## The sender name of each ally's thread (StoryDirector.texts "from").
const NAMES: Dictionary = {"phuc": "Phúc", "linh": "Linh", "duy": "Anh Duy", "bay": "Chú Bảy"}
## The story day each ally can first be texted (spec 6.1).
const FROM_DAY: Dictionary = {"phuc": 1, "duy": 2, "linh": 4, "bay": 1}
const MAX_RANK: int = 3
const GIFT_CV: int = 100
const GROUP: String = "ally"
const GROUP_TITLE: String = "Bạn bè"
const GROUP_ORDER: int = 75

const T_NOT_STORY: String = "Chỉ nhắn bạn được trong cốt truyện"
const T_UNKNOWN: String = "chưa quen"
const T_SEEN: String = "Phúc đã xem."
const T_MAX: String = "đã thân nhất"
const T_NOT_FREE: String = "Chỉ hẹn được vào buổi ban ngày tự do"
const T_USED: String = "Hôm nay đã dùng buổi ban ngày rồi"
const T_WANTED: String = "Đang bị truy, cắt đuôi trước đã"
const T_MOUNTED: String = "Đang chạy xe, dừng lại rồi nhắn"
const T_BUSY: String = "Đang bận, để lát nữa"
const T_ROW: String = "NHẮN BẠN"
const T_RANK: String = "%s · bậc %d/3"
const T_GIFT_REASON: String = "lì xì của %s"
const T_BUTTON: String = "RỦ %s ĐI CHƠI (dùng buổi ban ngày)"


static func _register_max() -> void:
	for id: String in IDS:
		Progress.set_max_level("ally." + id, MAX_RANK)


static func rank(id: String) -> int:
	_register_max()
	return Progress.level("ally." + id)


## The Perks source of a rank: "ally.phuc_2".
static func source(id: String, r: int) -> String:
	return "ally.%s_%d" % [id, r]


static func name_of(id: String) -> String:
	return String(NAMES.get(id, id))


## The ally whose thread a sender name is ("" for anyone else).
static func id_of(sender: String) -> String:
	for id: String in IDS:
		if String(NAMES[id]) == sender:
			return id
	return ""


## Free days after an ending (stream week, spec 5.6): every ally is open.
static func free_days(director: Object) -> bool:
	var fl: Variant = director.get("flags") if director != null else null
	return fl is Dictionary and int((fl as Dictionary).get("free_days", 0)) > 0


static func reported(director: Object) -> bool:
	var ch: Variant = director.get("choices") if director != null else null
	return ch is Dictionary and String((ch as Dictionary).get("phuc", "")) == "report"


static func day_of(director: Object) -> int:
	return int(director.get("day")) if director != null else 0


## Phúc was reported at choice 1 and it is Day 2 or later of this run (not the free days after an ending): "Phúc đã
## xem.", no hangout and no Chí cốt (review S9), whatever his global rank.
static func phuc_gone(director: Object) -> bool:
	return reported(director) and day_of(director) >= 2 and not free_days(director)


## Why this ally cannot be texted for a hangout in this run, whatever the day's slot ("" = they can).
static func ally_reason(id: String, director: Object) -> String:
	if not NAMES.has(id):
		return T_BUSY
	if id == "phuc" and phuc_gone(director):
		return T_SEEN
	if rank(id) >= MAX_RANK:
		return T_MAX
	if free_days(director):
		return ""
	if day_of(director) < int(FROM_DAY[id]):
		return T_UNKNOWN
	return ""


## The current beat is a free slot (kind "free", stream week).
static func in_free_beat(director: Object) -> bool:
	if director == null or not director.has_method("beat"):
		return false
	var b: Variant = director.call("beat")
	return b is Dictionary and String((b as Dictionary).get("kind", "")) == "free"


## The day's slot is used: the director's own answer (stream week: slot_used(), which also knows a free day's
## flags.free_slot), else week.slots[day] != "".
static func slot_used(director: Object) -> bool:
	if director != null and director.has_method("slot_used"):
		return bool(director.call("slot_used"))
	var w: Variant = director.get("week") if director != null else null
	if not (w is Dictionary):
		return false
	var slots: Variant = (w as Dictionary).get("slots", {})
	if not (slots is Dictionary):
		return false
	var d: int = day_of(director)
	var v: Variant = (slots as Dictionary).get(d, (slots as Dictionary).get(str(d), ""))
	return String(v) != ""


## The roam's refusals (the same as a story marker's start): wanted, riding, a mission, a cinematic, a side job holding
## the screen (HudSlots.quiet), the story roam's busy flag (review S6); with a phone, stream week's own rule
## (TodayPage.blocked) first when that page exists. "" = free.
static func busy_reason(roam: Object, phone: Object = null) -> String:
	var pb: String = page_blocked(phone)
	if pb != "":
		return pb
	if HudSlots.quiet():
		return T_BUSY
	if roam == null or not is_instance_valid(roam):
		return ""
	var sr: Variant = roam.get("story_roam") if "story_roam" in roam else null
	if sr is Object and is_instance_valid(sr) and "busy" in sr and bool((sr as Object).get("busy")):
		return T_BUSY
	var w: Variant = roam.get("wanted")
	if w is Object and is_instance_valid(w) and (String((w as Object).get("state")) != "free" or int((w as Object).get("stars")) > 0):
		return T_WANTED
	if bool(roam.get("mounted")):
		return T_MOUNTED
	if roam.get("cine_player") != null:
		return T_BUSY
	if roam.has_method("story_mission_active") and bool(roam.call("story_mission_active")):
		return T_BUSY
	return ""


## Stream week's "Hôm nay" rule, TodayPage.blocked(phone), when that page is in the build (guarded: this branch alone
## has none). "" = not blocked.
static func page_blocked(phone: Object) -> String:
	const PAGE: String = "res://scripts/story/TodayPage.gd"
	if phone == null or not is_instance_valid(phone) or not ResourceLoader.exists(PAGE):
		return ""
	var s: Script = load(PAGE) as Script
	if s == null:
		return ""
	for m: Dictionary in s.get_script_method_list():
		if String(m.get("name", "")) == "blocked":
			return String(s.call("blocked", phone))
	return ""


## "" when a hangout with `id` can start now, else the reason (for the button and the row).
static func available(id: String, director: Object, roam: Object = null, phone: Object = null) -> String:
	if director == null or not bool(director.get("active")):
		return T_NOT_STORY
	var r: String = ally_reason(id, director)
	if r != "":
		return r
	if not in_free_beat(director):
		return T_NOT_FREE
	if slot_used(director):
		return T_USED
	return busy_reason(roam, phone)


## The allies this run has already hung out with (week.hangouts, else flags["ally_hangouts"]).
static func hangouts(director: Object) -> Array:
	if director == null:
		return []
	var w: Variant = director.get("week")
	if w is Dictionary and (w as Dictionary).get("hangouts") is Array:
		return (w as Dictionary)["hangouts"]
	var fl: Variant = director.get("flags")
	if fl is Dictionary and (fl as Dictionary).get("ally_hangouts") is Array:
		return (fl as Dictionary)["ally_hangouts"]
	return []


## Commits a hangout and returns what PhoneChat plays (see the header). Nothing is changed when it is refused. force (the
## screenshot tool only) skips the availability rules, never the rank cap.
static func start(id: String, director: Object, roam: Object = null, force: bool = false, phone: Object = null) -> Dictionary:
	var why: String = available(id, director, roam, phone) if not force or director == null else (T_MAX if rank(id) >= MAX_RANK else "")
	if why != "":
		return {"ok": false, "reason": why, "id": id}
	var before: int = rank(id)
	var nr: int = before + 1
	var greet: bool = before > 0 and not hangouts(director).has(id)   # an old friend from an earlier run
	if director.has_method("use_slot"):
		var used: Variant = director.call("use_slot", "ally", id, {})
		if used is bool and not bool(used):
			return {"ok": false, "reason": T_USED, "id": id}
	if not (director.get("week") is Dictionary):   # no stream week: the run's hangouts in flags
		var fl: Dictionary = director.get("flags")
		var hs: Array = fl.get("ally_hangouts", [])
		if not hs.has(id):
			hs.append(id)
		fl["ally_hangouts"] = hs
	Progress.set_level("ally." + id, nr)
	var src: String = source(id, nr)
	Progress.unlock(src, true)   # the hangout's own card shows it
	Progress.mark(GROUP, AllyScenes.key(id, nr))
	var gift: int = Progress.pay_once(src, "done", {"done": GIFT_CV}, T_GIFT_REASON % name_of(id))
	var row: Dictionary = Perks.TABLE.get(src, {})
	return {"ok": true, "reason": "", "id": id, "rank": nr, "scene": AllyScenes.scene(id, nr), "greet": greet,
		"gift": gift, "ability": String(row.get("name", "")), "line": String(row.get("line", ""))}


## The morning invitation (spec 6.3): on a free beat, the available ally with the lowest rank texts once. Returns the
## ally id ("" = nobody, or already sent for this beat).
static func maybe_invite(director: Object) -> String:
	if director == null or not bool(director.get("active")) or not in_free_beat(director) or slot_used(director):
		return ""
	var fl: Variant = director.get("flags")
	if not (fl is Dictionary):
		return ""
	var flag: String = "ally_invite_" + String(director.get("step"))
	if free_days(director):
		flag += "_%d" % int((fl as Dictionary).get("free_days", 0))   # the free days after an ending share one step
	if (fl as Dictionary).has(flag):
		return ""
	var best: String = ""
	for id: String in IDS:
		if ally_reason(id, director) == "" and (best == "" or rank(id) < rank(best)):
			best = id
	(fl as Dictionary)[flag] = best
	if best != "":
		director.call("add_text", name_of(best), String(AllyScenes.INVITES[best]))
	return best


## What the row and the thread show for an ally: "Phúc · bậc 1/3", "Linh: chưa quen", "Phúc đã xem.".
static func state_text(id: String, director: Object) -> String:
	var r: String = ally_reason(id, director) if director != null else ""
	if r == T_SEEN:
		return T_SEEN
	if r == T_UNKNOWN:
		return "%s: %s" % [name_of(id), T_UNKNOWN]
	if r == T_MAX:
		return "%s · %s" % [name_of(id), T_MAX]
	return T_RANK % [name_of(id), rank(id)]


## Stream week's "Hôm nay" page, its "[2] NHẮN BẠN" row: the caption, one button per ally (disabled with the reason as
## its tooltip when not available), the reason of the day under it when no ally can be texted.
static func build_today_row(list: VBoxContainer, phone: StoryPhone) -> void:
	var director: Object = phone.director if phone != null else null
	var roam: Object = phone.roam if phone != null else null
	var headed: bool = false             # review S10: week's page writes "[2] NHẮN BẠN" itself; one heading only
	for ch: Node in list.get_children():
		if ch is Label and (ch as Label).text.contains(T_ROW):
			headed = true
	if not headed:
		var cap := Label.new()
		cap.name = "AllyRowTitle"
		cap.text = T_ROW
		cap.add_theme_font_size_override("font_size", 16)
		cap.add_theme_color_override("font_color", StoryPhone.PINK)
		list.add_child(cap)
	var row := HFlowContainer.new()
	row.name = "AllyRow"
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 4)
	list.add_child(row)
	var any: bool = false
	var why_day: String = ""
	for id: String in IDS:
		var b := Button.new()
		b.name = "Ally_" + id
		b.text = state_text(id, director)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", StoryPhone.SENDER_COLORS.get(name_of(id), Color.WHITE))
		var why: String = available(id, director, roam, phone)
		b.disabled = why != ""
		b.tooltip_text = why
		if why == "":
			any = true
			b.pressed.connect(func() -> void:
				if is_instance_valid(phone):
					phone.start_hangout(id))
		elif ally_reason(id, director) == "" and why_day == "":
			why_day = why
		row.add_child(b)
	if not any and why_day != "":
		var l := Label.new()
		l.name = "AllyRowWhy"
		l.text = why_day
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", Color("#B8A9D9"))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(l)


## Stream week's "Hôm nay" page asks TodayPage.ally_builder for the "[2] NHẮN BẠN" block; set it when that page exists
## (this stream's branch alone has none). Idempotent; StoryPhone.setup calls it.
static func wire_today() -> void:
	const PAGE: String = "res://scripts/story/TodayPage.gd"
	if not ResourceLoader.exists(PAGE):
		return
	wire_into(load(PAGE) as Script)


## Sets a page script's static `ally_builder` to build_today_row when it is still unset. true = set (tests).
static func wire_into(s: Script) -> bool:
	if s == null:
		return false
	var cur: Variant = s.get("ally_builder")
	if not (cur is Callable) or (cur as Callable).is_valid():
		return false
	s.set("ally_builder", StoryAllies.build_today_row)
	return true


# ---------------------------------------------------------------------------
# "Kèm cặp" (Linh rank 3, Perks class_retake): one retake a week (spec 6.2, 7.4)
# ---------------------------------------------------------------------------
const GRADE_ORDER: Array[String] = ["C", "B", "A", "S"]
## Stream week's class card: the [R] row's label while a retake is open (in place of "CHƠI LẠI").
const T_RETAKE: String = "HỌC LẠI (Kèm cặp)"


## A retake of class `id` is open now: a story weekday's free beat (not the free days after an ending), the ability,
## not used this week, and today's slot already holds that class (the first pass spent it).
static func retake_open(director: Object, id: String) -> bool:
	if director == null or not is_instance_valid(director) or not Perks.on("class_retake"):
		return false
	if not bool(director.get("active")) or not in_free_beat(director) or free_days(director):
		return false
	var w: Variant = director.get("week")
	if not (w is Dictionary) or bool((w as Dictionary).get("retake", false)):
		return false
	var slots: Variant = (w as Dictionary).get("slots", {})
	var use: String = String((slots as Dictionary).get(day_of(director), "")) if slots is Dictionary else ""
	return use.begins_with("class:%s:" % id)


## Stream week's StoryDirector.on_class_result calls this on a pass that spends no slot (CHƠI LẠI after today's pass:
## `elif retake and StoryAllies.retake(self, id, {"level": lv, "rank": rank}): info["retake"] = true`, see the plan).
## Records the retake (week.retake = true, once a week) and keeps the better grade of today's class in week.classes
## and the slot, so the GPA counts it. false = no retake here (nothing changes).
static func retake(director: Object, id: String, info: Dictionary) -> bool:
	if not retake_open(director, id):
		return false
	var w: Dictionary = director.get("week")
	var d: int = day_of(director)
	var rank_new: String = String(info.get("rank", "C"))
	var level: int = int(info.get("level", 1))
	w["retake"] = true
	var classes: Variant = w.get("classes", [])
	if classes is Array:
		for c: Variant in classes:
			if c is Dictionary and int((c as Dictionary).get("day", -1)) == d and String((c as Dictionary).get("id", "")) == id:
				if GRADE_ORDER.find(rank_new) > GRADE_ORDER.find(String((c as Dictionary).get("rank", "C"))):
					(c as Dictionary)["rank"] = rank_new
					(c as Dictionary)["level"] = maxi(level, int((c as Dictionary).get("level", 1)))
					(w["slots"] as Dictionary)[d] = "class:%s:%d:%s" % [id, int((c as Dictionary)["level"]), rank_new]
	return true


## The completion group (spec 4.2): 12 ranks, ticked by start() ([done] ally phuc_1 ...).
static func register_groups() -> void:
	Progress.register_group(GROUP, GROUP_TITLE, IDS.size() * MAX_RANK, GROUP_ORDER)


# ---------------------------------------------------------------------------
# "Chí cốt" (Phúc rank 3): once per story day (spec 6.2, 7.4)
# ---------------------------------------------------------------------------
static func revive_day(director: Object) -> int:
	if director == null:
		return -1
	var w: Variant = director.get("week")
	if w is Dictionary:
		return int((w as Dictionary).get("revive_day", -1))
	var fl: Variant = director.get("flags")
	return int((fl as Dictionary).get("ally_revive_day", -1)) if fl is Dictionary else -1


## Revives still allowed today: Perks revive_per_day (0 without the ability) unless today's is used. Only in a story.
static func revive_left(director: Object) -> int:
	var per: int = int(Perks.add("revive_per_day"))
	if per <= 0 or director == null or not bool(director.get("active")) or phuc_gone(director):
		return 0                         # review S9: a reported Phúc only "đã xem", he throws no can
	return 0 if revive_day(director) == day_of(director) else per


static func use_revive(director: Object) -> void:
	if director == null:
		return
	var w: Variant = director.get("week")
	if w is Dictionary:
		(w as Dictionary)["revive_day"] = day_of(director)
	else:
		var fl: Variant = director.get("flags")
		if fl is Dictionary:
			(fl as Dictionary)["ally_revive_day"] = day_of(director)
