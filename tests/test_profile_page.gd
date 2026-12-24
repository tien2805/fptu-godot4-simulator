# File: res://tests/test_profile_page.gd
# Headless test of the completion page (Wave 8 stream world, spec 2026-11-17-waves-8-9-master-design.md section 4.2,
# ProfilePage.gd) on TmpUser files (never the owner's profile or unlock file):
#   - the groups and their totals (story / story_s = StoryRank.MISSIONS, ending 6, side / side_s = the starts, card 30, Wave 9: class 25);
#     an empty profile is 0 % "Tân sinh viên"; ranks, S ranks, side records and endings count where they live;
#   - the milestones pay once each (300 / 500 / 800 / 1500 Cóc Vàng), mark [done] milestone and unlock their items; a
#     profile that cannot be written pays nothing and the next check pays it; a Progress mark re-checks (the bus);
#   - the page: head, percentage and title, next milestone, one row per group with its S count, a tapped group's list,
#     a section of another stream (add_section, once), the stats line; no emoji, "..." never the ellipsis character;
#   - the lines: the main menu's "Hồ sơ: hoàn thành N %" (ProfileLine under KHÁM PHÁ CAMPUS), the end summary's, and the
#     win banner "QUA MÔN!" with "Uy tín +N %" only for a raise.
# Run:  bash tools/gdtest.sh tests/test_profile_page.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")

var fails: Array[String] = []
var sm: Node
var fill: int = 0
var section_calls: int = 0


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	else:
		print("  ok   ", msg)
	return ok


func _initialize() -> void:
	print("== test_profile_page")
	call_deferred("_run")


func _has_group(id: String) -> bool:
	for g: Dictionary in Progress.completion()["groups"]:
		if String(g["id"]) == id:
			return true
	return false


func _wallet() -> int:
	return int(sm.get("wallet"))


func _texts(n: Node) -> PackedStringArray:
	var out: PackedStringArray = []
	for c: Node in n.find_children("*", "", true, false):
		if c is Label:
			out.append((c as Label).text)
		elif c is Button:
			out.append((c as Button).text)
	return out


func _run() -> void:
	if not root.has_node("StageManager"):
		var n: Node = (load("res://scripts/StageManager.gd") as Script).new()
		n.name = "StageManager"
		root.add_child(n)
	sm = root.get_node("StageManager")
	var sd: Node = root.get_node_or_null("StoryDirector")
	if sd != null:
		sd.set("save_path", TmpUser.file("prof_save.cfg"))
	StoryChapters.unlocks_path = TmpUser.file("prof_unlocks.cfg")
	StoryChapters.chapters_path = TmpUser.file("prof_chapters.cfg")
	Progress.path = TmpUser.file("prof_profile.cfg")
	Progress.reset_for_test()
	ProfilePage.reset_for_test()
	Progress.load_now()
	Progress.take_toasts()
	ProfilePage.ensure()
	# --- groups
	var c: Dictionary = Progress.completion()
	var tot: Dictionary = {}
	for g: Dictionary in c["groups"]:
		tot[String(g["id"])] = int(g["total"])
	var n_m: int = StoryRank.MISSIONS.size()
	var n_s: int = StorySideActivities.spots().size()
	_check(tot.get("story", 0) == n_m and tot.get("story_s", 0) == n_m and tot.get("ending", 0) == 6 and tot.get("side", 0) == n_s
		and tot.get("side_s", 0) == n_s and tot.get("card", 0) == ProfilePage.CARDS_TOTAL and ProfilePage.CARDS_TOTAL == 30,
		"the groups and totals (%s)" % str(tot))
	_check(n_s == 14, "fourteen side starts (w10-world2: five more)")
	_check(int(c["pct"]) == 0 and String(c["title"]) == "Tân sinh viên" and ProfilePage.menu_line() == "Hồ sơ: hoàn thành 0 %",
		"an empty profile: 0 %%, Tân sinh viên (%s)" % ProfilePage.menu_line())
	_check(PhonePages.has_page("profile") and int(PhonePages.page("profile").get("order", 0)) == PhonePages.ORDER["profile"],
		"the phone page Hồ sơ is tab 8")
	# --- counts where they live
	var ids: Array = StoryRank.MISSIONS.keys()
	StoryChapters.record_ranks({String(ids[0]): "S", String(ids[1]): "B"})
	_check(ProfilePage.count_story() == 2 and ProfilePage.count_story_s() == 1, "story ranks and S ranks count")
	SideRecords.record("dua_cau", {"rank": "S", "time": 60.0})
	SideRecords.record("giao_com", {"rank": "B", "time": 90.0})
	_check(ProfilePage.count_side() == 2 and ProfilePage.count_side_s() == 1, "side records and S records count")
	var row_story: String = ""
	for r: Dictionary in ProfilePage.rows():
		if String(r["id"]) == "story":
			row_story = String(r["text"])
		_check(not String(r["id"]).ends_with("_s"), "no row of its own for %s" % String(r["id"]))
	_check(row_story == "Nhiệm vụ cốt truyện   2/%d · hạng S: 1/%d" % [n_m, n_m], "the story row with its S count (%s)" % row_story)
	# --- milestones (a filler group of the test moves the percentage)
	var base_pts: int = 0
	for g2: Dictionary in Progress.completion()["groups"]:
		base_pts += int(g2["total"])
	Progress.register_group("zz_fill", "test", 1000 - base_pts, 999, func() -> int: return fill)
	ProfilePage.last_paid.clear()
	var w0: int = _wallet()
	_check(ProfilePage.check_milestones() == 0 and _wallet() == w0, "under 25 %: nothing")
	fill = 250
	var paid: int = ProfilePage.check_milestones()
	_check(paid == 300 and _wallet() == w0 + 300 and Progress.done("milestone", "m25"), "25 %%: 300 Cóc Vàng, marked (%d)" % paid)
	_check(ProfilePage.check_milestones() == 0 and _wallet() == w0 + 300, "a milestone pays once")
	_check(ProfilePage.next_line(ProfilePage.percent()).begins_with("Mốc kế: 50 % (+500 Cóc Vàng"), "the next milestone line (%s)" % ProfilePage.next_line(ProfilePage.percent()))
	fill = 500
	Progress.fail_writes = true
	_check(ProfilePage.check_milestones() == 0 and not Progress.done("milestone", "m50") and _wallet() == w0 + 300,
		"a profile that cannot be written pays nothing")
	Progress.fail_writes = false
	Progress.mark("story_test", "x")   # the bus re-checks
	_check(Progress.done("milestone", "m50") and _wallet() == w0 + 800 and "bike.underglow_pink" in Progress.unlocked("bike."),
		"a later mark pays the 50 % (500) and unlocks the underglow")
	_check(ProfilePage.next_line(34).begins_with("Mốc kế: 75 %"), "a percentage that fell back (new things to do): no paid milestone promised again (%s)" % ProfilePage.next_line(34))
	# S4: a script with register_static (stream mischief's name) registers too; an extras script that does not load
	# stops the milestones (its groups are unknown)
	var gs := GDScript.new()
	gs.source_code = "extends RefCounted
static func register_static() -> void:
	Progress.register_group(\"zz_static\", \"t\", 4, 998)
"
	gs.reload()
	_check(ProfilePage.register_from(gs) and _has_group("zz_static"), "a static register_static() is called like register_groups()")
	Progress.unregister_group("zz_static")
	RoamExtras.paths_override = ["res://scenes/HUD.tscn"]   # exists, but is no script
	var paid0: Array = ProfilePage.last_paid.duplicate()
	ProfilePage.reset_for_test()
	var w6: int = _wallet()
	fill = 1000
	_check(ProfilePage.check_milestones() == 0 and _wallet() == w6 and ProfilePage.others_missing.size() == 1,
		"an extras script that does not load: no milestone pays (its groups are not counted)")
	RoamExtras.paths_override = []
	ProfilePage.reset_for_test()
	ProfilePage.last_paid = paid0
	fill = 500
	Progress.unregister_group("zz_fill")
	var w5: int = _wallet()
	# the rest for real: every rank S, the six endings, every side start S, the 30 cards (75 % and 100 % in one check)
	var all_s: Dictionary = {}
	for k: Variant in ids:
		all_s[String(k)] = "S"
	StoryChapters.record_ranks(all_s)
	for x: String in StoryEndings.IDS:
		StoryChapters.record_ending(x)
	for sp: Dictionary in StorySideActivities.spots():
		SideRecords.record(String(sp["id"]), {"rank": "S", "time": 1.0, "score": 99999})
	StoryClasses.ensure()   # Wave 9: the class group "Lớp học" (five classes x five levels)
	for cid: String in StoryClasses.ORDER:
		Progress.set_level("class." + cid, StoryClasses.MAX_LEVEL)
	StoryAllies.register_groups()   # Wave 9: the ally group "Bạn bè" (four friends x three ranks)
	for aid: String in StoryAllies.IDS:
		for r: int in StoryAllies.MAX_RANK:
			Progress.mark(StoryAllies.GROUP, AllyScenes.key(aid, r + 1))
	ShopHost.register_groups()   # Wave 9: the shops' groups (dishes, garage tiers, bus stops), counted by marks
	for g: Array in [["dish", ShopHost.DISH_TOTAL], ["garage", ShopHost.GARAGE_TOTAL], ["stop", ShopHost.STOP_TOTAL]]:
		for i: int in int(g[1]):
			Progress.mark(String(g[0]), "t%02d" % i)
	for ph: Dictionary in PhotoSpots.SPOTS:   # Wave 11: the photo spots' group, registered through RoamExtras
		Progress.mark(PhotoSpots.GROUP, String(ph["id"]))
	for g: Array in ShopHost.OWN_GROUPS:   # w11-shops2's groups (clothes, accessories, the room's things): everything bought
		for own: String in ShopHost.own_ids(String(g[0])):
			Progress.unlock(own, true)
	for i: int in ProfilePage.CARDS_TOTAL:
		Progress.mark("card", "c%02d" % i)
	# w8-mischief's groups (prank, emote, toy; registered through RoamExtras): every prank done, every emote and toy owned
	for p: Dictionary in MischiefBook.PRANKS:
		Progress.mark("prank", String(p["id"]))
	for e: String in MischiefBook.EMOTE_IDS + MischiefBook.TOYS:
		Progress.unlock(e, true)
	# w10-world2's group "road" (Chuyện bên đường, registered through RoamExtras): every roadside story won
	for st: Dictionary in RoamEvents.STORIES:
		Progress.mark(RoamEvents.GROUP, String(st["id"]))
	for g: Dictionary in GagProps.GAGS:   # w10-mischief2's group "gag" (Trò vặt, 12; MischiefBook.register_groups)
		Progress.mark(GagProps.GROUP, String(g["id"]))
	ProfilePage.check_milestones()   # (the last card's mark already checked through the bus)
	paid = _wallet() - w5
	var un: PackedStringArray = Progress.unlocked()
	_check(paid == 2300 and _wallet() == w0 + 3100 and "outfit.huyen_thoai" in un and "bike.paint_gold" in un and "decor.coc_vang" in un,
		"75 %% and 100 %%: 800 + 1500 and their unlocks (%d)" % paid)
	_check(ProfilePage.percent() == 100 and Progress.completion()["title"] == "Huyền thoại Cóc Vàng" and ProfilePage.next_line(100) == ProfilePage.T_ALL,
		"100 %: Huyền thoại Cóc Vàng, no next milestone")
	_check(ProfilePage.last_paid == [25, 50, 75, 100], "each paid once, in order (%s)" % str(ProfilePage.last_paid))
	# --- the page
	Progress.add_stat("km_ridden", 41.24)
	Progress.add_stat("best_chain", 7)
	Progress.add_stat("clip_likes", 2300)
	ProfilePage.add_section(40, _section)
	ProfilePage.add_section(40, _section)
	ProfilePage.open_group = "story"
	var list := VBoxContainer.new()
	root.add_child(list)
	ProfilePage.build(list, null)
	var tx: PackedStringArray = _texts(list)
	var all: String = "\n".join(tx)
	_check(tx.size() > 0 and tx[0] == ProfilePage.T_HEAD, "the head")
	_check(all.contains("Hoàn thành %d %%   ·   Uy tín: " % ProfilePage.percent()), "the percentage and the title")
	_check(list.get_node_or_null("Group_story") != null and list.get_node_or_null("Group_ending") != null
		and list.get_node_or_null("Group_side") != null and list.get_node_or_null("Group_card") != null
		and list.get_node_or_null("Group_story_s") == null, "one button per group")
	var det: Node = list.get_node_or_null("Detail_story")
	_check(det != null and "\n".join(_texts(det)).contains("Ngày 1") and "\n".join(_texts(det)).contains("Hạng S"), "a tapped group opens its list")
	_check(section_calls == 1 and all.contains("Phần thử của luồng khác"), "a section of another stream shows once")
	_check(all.contains("Đã chạy 41,2 km") and all.contains("x7") and all.contains("2,3k tim"), "the stats line (%s)" % ProfilePage.stats_line())
	var bad: bool = false
	for t: String in tx:
		for ch: int in t.length():
			var u: int = t.unicode_at(ch)
			if u == 0x2026 or (u >= 0x2190 and u <= 0x2BFF) or u >= 0x1F000:
				bad = true
	_check(not bad, "no emoji, arrows or the ellipsis character on the page")
	list.queue_free()
	ProfilePage.open_group = ""
	# --- the lines
	var sum := StoryEndSummary.new()
	root.add_child(sum)
	sum.show_for("A", {}, {})
	var st: Array[String] = sum.texts()
	_check(st.has(ProfilePage.summary_line()) and ProfilePage.summary_line().begins_with("Hồ sơ: hoàn thành "), "the end summary line")
	sum.queue_free()
	var sdscript: Script = load("res://scripts/story/StoryDirector.gd")
	_check(sdscript.call("result_title_for", true, 3) == "QUA MÔN! Uy tín +3 %" and sdscript.call("result_title_for", true, 0) == "QUA MÔN!"
		and sdscript.call("result_title_for", false, 5) == "TOANG!", "the win banner: Uy tín +N % only for a raise")
	var menu: Node = (load("res://scenes/MainMenu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await process_frame
	await process_frame
	var pl: Label = menu.find_child("ProfileLine", true, false) as Label
	_check(pl != null and pl.text == ProfilePage.menu_line(), "the main menu line (%s)" % (pl.text if pl else "none"))
	var br: Button = menu.get("btn_roam")
	_check(pl != null and br != null and pl.get_parent() == br.get_parent() and pl.get_index() == br.get_index() + 1,
		"it sits under KHÁM PHÁ CAMPUS")
	menu.queue_free()
	await process_frame
	_finish()


static func _section(list: VBoxContainer, _phone: StoryPhone) -> void:
	var l := Label.new()
	l.text = "Phần thử của luồng khác"
	list.add_child(l)
	(Engine.get_main_loop() as SceneTree).set("section_calls", int((Engine.get_main_loop() as SceneTree).get("section_calls")) + 1)


func _finish() -> void:
	ProfilePage.reset_for_test()
	Progress.reset_for_test()
	Progress.path = Progress.PATH
	StoryChapters.unlocks_path = StoryChapters.UNLOCKS_PATH
	StoryChapters.chapters_path = StoryChapters.CHAPTERS_PATH
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS test_profile_page")
		quit(0)
	else:
		print("FAIL test_profile_page: %d failure(s)" % fails.size())
		quit(1)
