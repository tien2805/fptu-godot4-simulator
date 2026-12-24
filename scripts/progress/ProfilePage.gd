# File: res://scripts/progress/ProfilePage.gd
# The completion page "Hồ sơ sinh viên" (Wave 8 stream world, spec 2026-11-17-waves-8-9-master-design.md section 4):
# phone tab 8 in every mode, a line on the main menu ("Hồ sơ: hoàn thành 37 %") and on the end summary.
#
#   HỒ SƠ SINH VIÊN
#   Hoàn thành 37 %   ·   Uy tín: Dân chơi khu phố
#   Mốc kế: 50 % (+500 Cóc Vàng, đèn gầm "Hồng neon")
#   <one button per group: "Nhiệm vụ cốt truyện  12/31 · hạng S: 2/31"; a tap opens the group's list below it>
#   <the sections other streams add with add_section(order, build_fn)>
#   Năng lực đang có (only when Perks has an active source)
#   Số liệu: Đã chạy 41,2 km · Chuỗi sát nút dài nhất x7 · Dép trúng 58 người · Bị tóm 3 · Cắt đuôi 5 · Clip 2,3k tim
#
# Groups (Progress.register_group; registered again on every ensure(), so the denominators always match what ships):
#   story / story_s  the ranked beats of StoryRank.MISSIONS with any rank / with S (StoryChapters.best_ranks)
#   ending           the six endings reached (StoryChapters.reached_endings)
#   side / side_s    the side activity starts with a record / with S (SideRecords)
#   card             the lost student cards found (Progress [done] card; Collectibles.CARDS, CARDS_TOTAL)
#   other streams    every RoamExtras script with a `static func register_groups()` or `register_static()` is asked to
#                    register its own (MischiefBook.register_static: prank, emote, toy), so the menu line counts them
#                    before any free roam was built. While an extras script that exists does not load, its groups are
#                    unknown: check_milestones pays nothing (the percentage would read too high).
# A "<id>_s" group shows on its base group's row ("hạng S: 2/31").
# Milestones (Payouts.MILESTONES): check_milestones() pays each once (Progress.pay_once "milestone.m<pct>", so the money
# only moves after the profile remembers it) and unlocks its items; it runs after a rank, a side finish, any
# Progress mark / unlock (the bus) and on the main menu. Recursion-safe.
# No GameFX / StageManager / StoryDirector identifiers here (class_name scripts compile before the autoloads in tests).
class_name ProfilePage
extends RefCounted

const T_TITLE: String = "Hồ sơ"
const T_HEAD: String = "HỒ SƠ SINH VIÊN"
const T_PCT: String = "Hoàn thành %d %%   ·   Uy tín: %s"
const T_NEXT: String = "Mốc kế: %d %% (+%d Cóc Vàng, %s)"
const T_ALL: String = "Đã qua mọi mốc. Huyền thoại Cóc Vàng là bạn."
const T_MENU: String = "Hồ sơ: hoàn thành %d %%"
const T_SUMMARY: String = "Hồ sơ: hoàn thành %d %% · Uy tín: %s"
const T_ROW: String = "%s   %d/%d"
const T_ROW_S: String = " · hạng S: %d/%d"
const T_PERKS: String = "Năng lực đang có"
const T_STATS: String = "Số liệu"
const T_MILESTONE: String = "mốc %d %%"
const T_STATS_LINE: String = "Đã chạy %s km · Chuỗi sát nút dài nhất x%d · Dép trúng %d người · Bị tóm %d · Cắt đuôi %d · Clip được %s tim"
const T_NONE: String = "Chưa có gì ở mục này."
const INK := Color("#1B0F33")
const PINK := Color("#FF4FA3")
const CYAN := Color("#3FF2FF")
const GOLD := Color("#F1C40F")
const TEXT := Color("#F4F1FF")
const MUTED := Color("#B8A9D9")
## The groups this stream registers: [id, title, order].
const GROUPS: Array = [
	["story", "Nhiệm vụ cốt truyện", 10],
	["story_s", "hạng S", 11],
	["ending", "Kết thúc", 20],
	["side", "Việc phụ", 30],
	["side_s", "hạng S", 31],
	["card", "Thẻ sinh viên thất lạc", 50],
]
## The lost student cards (spec 11.3; Collectibles.CARDS holds them, Collectibles.build_list is the group's list).
const CARDS_TOTAL: int = 30
## The days of the story beats, for the "Nhiệm vụ cốt truyện" list.
const DAY_NAME: String = "Ngày %d"

static var open_group: String = ""
static var _sections: Array = []        # [order, build_fn]
static var _details: Dictionary = {}    # group id -> build_fn(list, phone): the list a tap on the row opens
static var _wired: bool = false
static var _checking: bool = false
static var _other_done: bool = false
## The static registration names asked of the other streams' scripts (stream mischief ships register_static).
const REGISTER_FNS: Array[String] = ["register_groups", "register_static"]
## RoamExtras scripts that exist but did not load: their groups are not counted, so no milestone pays meanwhile.
static var others_missing: PackedStringArray = []
## Tests: the pct reached by the last check_milestones, the milestones it paid.
static var last_paid: Array = []
## A read batch around Progress.completion() (_completion): the story ranks, the endings and the side records are read
## from story_unlocks.cfg once for all five count functions, not once each.
static var _batch: int = 0
static var _reads: Dictionary = {}


## Registers the groups, the phone page and the bus hook (idempotent; MainMenu, SideHost and the end summary call it).
static func ensure() -> void:
	register_groups()
	if not PhonePages.has_page("profile"):
		PhonePages.register("profile", T_TITLE, PhonePages.ORDER["profile"], build, "always")
	if not _wired:
		_wired = true
		var b: Node = Progress.bus()
		b.connect("marked", func(g: String, _id: String) -> void:
			if g != "milestone":
				ProfilePage.check_milestones())
		b.connect("unlocked", func(_id: String) -> void: ProfilePage.check_milestones())


static func register_groups() -> void:
	Progress.register_group("story", String(GROUPS[0][1]), StoryRank.MISSIONS.size(), int(GROUPS[0][2]), count_story)
	StoryClasses.register_groups()   # Wave 9 (stream week, spec 4.2): "Lớp học", 25 = five classes x five levels
	Progress.register_group("story_s", String(GROUPS[1][1]), StoryRank.MISSIONS.size(), int(GROUPS[1][2]), count_story_s)
	Progress.register_group("ending", String(GROUPS[2][1]), StoryEndings.IDS.size(), int(GROUPS[2][2]), count_endings)
	Progress.register_group("side", String(GROUPS[3][1]), StorySideActivities.spots().size(), int(GROUPS[3][2]), count_side)
	Progress.register_group("side_s", String(GROUPS[4][1]), StorySideActivities.spots().size(), int(GROUPS[4][2]), count_side_s)
	Progress.register_group("card", String(GROUPS[5][1]), CARDS_TOTAL, int(GROUPS[5][2]))
	if not _details.has("story"):
		_details["card"] = Collectibles.build_list
		_details["story"] = _list_story
		_details["ending"] = _list_endings
		_details["side"] = _list_side
	if not _other_done:
		_other_done = true
		others_missing.clear()
		var paths: Array[String] = RoamExtras.paths_override if not RoamExtras.paths_override.is_empty() else RoamExtras.PATHS
		for p: String in paths:
			if p.get_file() in ["SideHost.gd", "Collectibles.gd", "Reactions.gd"] or not ResourceLoader.exists(p):
				continue
			var s: Script = load(p) as Script
			if s == null:
				others_missing.append(p)
				continue
			register_from(s)


## Asks one other stream's script to register its completion groups: its static register_groups() or register_static()
## (the first it has). true when it had one.
static func register_from(s: Script) -> bool:
	for m: Dictionary in s.get_script_method_list():
		var n: String = String(m.get("name", ""))
		if n in REGISTER_FNS and (int(m.get("flags", 0)) & METHOD_FLAG_STATIC) != 0:
			s.call(n)
			return true
	return false


## Tests: forget the sections, the details and the other streams' registration.
static func reset_for_test() -> void:
	_sections.clear()
	_details.clear()
	_other_done = false
	others_missing.clear()
	open_group = ""
	last_paid.clear()


# ---------------------------------------------------------------------------
# Counts
# ---------------------------------------------------------------------------
static func _ranks() -> Dictionary:
	if _batch <= 0:
		return StoryChapters.best_ranks()
	if not _reads.has("ranks"):
		_reads["ranks"] = StoryChapters.best_ranks()
	return _reads["ranks"]


static func _completion() -> Dictionary:
	_batch += 1
	SideRecords.begin_read()
	var c: Dictionary = Progress.completion()
	SideRecords.end_read()
	_batch -= 1
	if _batch <= 0:
		_batch = 0
		_reads.clear()
	return c


static func count_story() -> int:
	var n: int = 0
	for k: Variant in _ranks().keys():
		if StoryRank.MISSIONS.has(String(k)):
			n += 1
	return n


static func count_story_s() -> int:
	var n: int = 0
	var br: Dictionary = _ranks()
	for k: Variant in br.keys():
		if StoryRank.MISSIONS.has(String(k)) and String(br[k]) == "S":
			n += 1
	return n


static func count_endings() -> int:
	return StoryChapters.reached_endings().size()


static func count_side() -> int:
	var all: Dictionary = SideRecords.all()
	var n: int = 0
	for sp: Dictionary in StorySideActivities.spots():
		if all.has(String(sp["id"])):
			n += 1
	return n


static func count_side_s() -> int:
	var all: Dictionary = SideRecords.all()
	var n: int = 0
	for sp: Dictionary in StorySideActivities.spots():
		var v: Variant = all.get(String(sp["id"]), {})
		if v is Dictionary and String((v as Dictionary).get("rank", "")) == "S":
			n += 1
	return n


# ---------------------------------------------------------------------------
# Lines for the menu and the end summary
# ---------------------------------------------------------------------------
static func percent() -> int:
	register_groups()
	return int(_completion()["pct"])


static func menu_line() -> String:
	return T_MENU % percent()


static func summary_line() -> String:
	register_groups()
	var c: Dictionary = _completion()
	return T_SUMMARY % [int(c["pct"]), String(c["title"])]


## "Mốc kế: 50 % (+500 Cóc Vàng, đèn gầm "Hồng neon")", or the all-done line.
static func next_line(pct: int) -> String:
	var m: Dictionary = Payouts.next_milestone(pct)
	# new things to do lower an old profile's percentage: a milestone that was paid already is not promised again
	while not m.is_empty() and Progress.done("milestone", "m%d" % int(m["pct"])):
		m = Payouts.next_milestone(int(m["pct"]))
	if m.is_empty():
		return T_ALL
	return T_NEXT % [int(m["pct"]), int(m["cv"]), String(m["what"])]


## "41,2" for 41.2 (Vietnamese decimal comma, one decimal).
static func decimal(v: float) -> String:
	return ("%.1f" % v).replace(".", ",")


## "2,3k" above a thousand, else the number.
static func short_count(n: int) -> String:
	if n >= 1000:
		return decimal(float(n) / 1000.0) + "k"
	return str(n)


static func stats_line() -> String:
	return T_STATS_LINE % [decimal(Progress.stat("km_ridden")), int(Progress.stat("best_chain")), int(Progress.stat("dep_hits")),
		int(Progress.stat("busts")), int(Progress.stat("escapes")), short_count(int(Progress.stat("clip_likes")))]


## One row per group (a "<id>_s" group rides on its base row): [{"id", "text", "done", "total"}].
static func rows() -> Array:
	register_groups()
	var c: Dictionary = _completion()
	var by_id: Dictionary = {}
	for g: Dictionary in c["groups"]:
		by_id[String(g["id"])] = g
	var out: Array = []
	for g2: Dictionary in c["groups"]:
		var id: String = String(g2["id"])
		if id.ends_with("_s") and by_id.has(id.trim_suffix("_s")):
			continue
		var t: String = T_ROW % [String(g2["title"]), int(g2["done"]), int(g2["total"])]
		if by_id.has(id + "_s"):
			var s: Dictionary = by_id[id + "_s"]
			t += T_ROW_S % [int(s["done"]), int(s["total"])]
		out.append({"id": id, "text": t, "done": int(g2["done"]), "total": int(g2["total"])})
	return out


# ---------------------------------------------------------------------------
# Milestones
# ---------------------------------------------------------------------------
## Pays every milestone the percentage has reached and not paid yet (once each; the money after the profile is written),
## marks it ([done] milestone) and unlocks its items. Returns the Cóc Vàng paid.
static func check_milestones() -> int:
	if _checking:
		return 0
	var pct: int = percent()
	if not others_missing.is_empty():
		return 0   # an extras script did not load: its groups are missing from pct, which may read too high
	_checking = true
	var paid: int = 0
	for m: Dictionary in Payouts.milestones_at(pct):
		var key: String = "m%d" % int(m["pct"])
		var cv: int = int(m["cv"])
		var n: int = Progress.pay_once("milestone." + key, "done", {"done": cv}, T_MILESTONE % int(m["pct"]))
		if n <= 0 and Progress.paid("milestone." + key) == "":
			continue   # not written: nothing paid, try again later
		Progress.mark("milestone", key)
		if String(m["unlock"]) != "":
			Progress.unlock(String(m["unlock"]))
		for extra: String in Payouts.MILESTONE_EXTRA.get(int(m["pct"]), []):
			Progress.unlock(extra)
		if n > 0:
			paid += n
			last_paid.append(int(m["pct"]))
	_checking = false
	return paid


# ---------------------------------------------------------------------------
# Sections of other streams
# ---------------------------------------------------------------------------
## Adds a block to the page: build_fn(list: VBoxContainer, phone: StoryPhone), a static function; lower order first.
## Registering the same Callable again does nothing.
static func add_section(order: int, build_fn: Callable) -> void:
	for s: Array in _sections:
		if s[1] == build_fn:
			return
	_sections.append([order, build_fn])
	_sections.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))


## The list a tap on a group row opens (a static function (list, phone)); a stream may set it for its own group.
static func set_detail(group_id: String, build_fn: Callable) -> void:
	_details[group_id] = build_fn


# ---------------------------------------------------------------------------
# The page
# ---------------------------------------------------------------------------
static func build(list: VBoxContainer, phone: StoryPhone) -> void:
	check_milestones()
	var c: Dictionary = _completion()
	var pct: int = int(c["pct"])
	list.add_child(_label(T_HEAD, 20, PINK))
	list.add_child(_label(T_PCT % [pct, String(c["title"])], 16, GOLD))
	list.add_child(_label(next_line(pct), 14, MUTED))
	for r: Dictionary in rows():
		var id: String = String(r["id"])
		var b := Button.new()
		b.name = "Group_" + id
		b.text = String(r["text"])
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 15)
		var full: bool = int(r["done"]) >= int(r["total"]) and int(r["total"]) > 0
		b.add_theme_color_override("font_color", GOLD if full else (CYAN if open_group == id else TEXT))
		b.pressed.connect(_toggle.bind(phone, id))
		list.add_child(b)
		if open_group == id:
			var d: Variant = _details.get(id)
			var box := VBoxContainer.new()
			box.name = "Detail_" + id
			box.add_theme_constant_override("separation", 2)
			list.add_child(box)
			if d is Callable and (d as Callable).is_valid():
				(d as Callable).call(box, phone)
			if box.get_child_count() == 0:
				box.add_child(_label(T_NONE, 13, MUTED))
	for s: Array in _sections:
		var fn: Callable = s[1]
		if fn.is_valid():
			fn.call(list, phone)
	var perks: PackedStringArray = Perks.active_sources()
	if not perks.is_empty():
		list.add_child(_label(T_PERKS, 16, PINK))
		for p: String in perks:
			list.add_child(_label("  " + Perks.describe(p), 14, TEXT))   # w9-allies: the row's name, source and line
	list.add_child(_label(T_STATS, 16, PINK))
	list.add_child(_label(stats_line(), 14, TEXT))


static func _toggle(phone: StoryPhone, id: String) -> void:
	if id == "side" and PhonePages.has_page("side"):
		open_group = ""
		phone.show_page("side")
		return
	open_group = "" if open_group == id else id
	phone.refresh()


static func _list_story(list: VBoxContainer, _phone: StoryPhone) -> void:
	var br: Dictionary = StoryChapters.best_ranks()
	var day: int = -1
	for id: String in StoryMissions.BEATS.keys():
		if not StoryRank.MISSIONS.has(id):
			continue
		var b: Dictionary = StoryMissions.beat(id)
		var d: int = int(b.get("day", 0))
		if d != day:
			day = d
			list.add_child(_label(DAY_NAME % d, 13, PINK))
		var r: String = String(br.get(id, ""))
		list.add_child(_label("  %s · %s" % [String(b.get("title", id)), ("Hạng " + r) if r != "" else "chưa có hạng"], 13,
			GOLD if r == "S" else (TEXT if r != "" else MUTED)))


static func _list_endings(list: VBoxContainer, _phone: StoryPhone) -> void:
	for e: Dictionary in StoryChapters.endings():
		var on: bool = bool(e["unlocked"])
		list.add_child(_label("  %s · %s" % [String(e["id"]), String(e["title"]) if on else "???"], 13, TEXT if on else MUTED))


static func _list_side(list: VBoxContainer, _phone: StoryPhone) -> void:
	for sp: Dictionary in StorySideActivities.spots():
		list.add_child(_label("  " + SidePage.row_text(sp), 13, TEXT))


static func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 2)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
