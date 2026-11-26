# File: res://tests/test_story_variants.gd
# Headless test of "choices the world remembers" (spec 17.6, plan 2026-11-17-w9-hearing.md T5), StoryVariants:
#   - reported Phúc: entering d1_bed, Mr.T's bedtime text reads "Phúc khai tên cả đám shipper rồi..." and E2 is in the
#     evidence at once, the locker side (E2) done: its marker gone; covering for him: the old text, no E2; Phúc's
#     d1_bed text (week stream) curt, never a morning beat's first text (the day-start cinematic shows it); texts plain;
#   - the radio: StoryRadio.lines("d6_shop" / "d6_boat") give Phúc's lines to Linh in her voice when he was reported, to
#     Phúc otherwise; MissionShop has no Phúc line of its own left (all through StoryVariants.radio) and the biker's hint
#     is gone with Linh on the radio, on Dễ too;
#   - the bribe: StoryRadio.lines("d7_parking") opens with Anh Duy's tracker line; MissionTowerParking.deck_waves(true)
#     has one more wolf in wave 1 (Sói Dò) and wave 1 a notch more aggressive on Thường, the other waves unchanged; Dễ
#     unchanged (its radio line promises no extra rider);
#   - a second playthrough: StoryVariants.second_run() follows the unlock file (a temp one), StoryCall opens with
#     "Lại là mày à?" by default then, on the first call (7 days) only; evaluate_ending is never touched by any of it.
# Run:  bash tools/gdtest.sh tests/test_story_variants.gd
extends SceneTree

var TMP: String = "user://test_story_variants_%d.cfg" % OS.get_process_id()
var TMP_U: String = "user://test_story_variants_unlocks_%d.cfg" % OS.get_process_id()
var TMP_C: String = "user://test_story_variants_chapters_%d.cfg" % OS.get_process_id()
var fails: Array[String] = []
var frames: int = 0
var sd: Node


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("  ✗ ", msg)


func _plain(s: String) -> bool:
	for i: int in s.length():
		var c: int = s.unicode_at(i)
		if c >= 0x2000 and not (c in [0x2013, 0x2014]):
			return false
	return true


func _process(_d: float) -> bool:
	frames += 1
	if frames < 2:
		return false
	print("--- TEST STORY VARIANTS (reported Phúc, the bribe's tracker, the second playthrough) ---")
	sd = root.get_node("StoryDirector")
	sd.set("nav_enabled", false)
	sd.set("save_path", TMP)
	StoryChapters.unlocks_path = TMP_U
	StoryChapters.chapters_path = TMP_C
	_texts()
	_radio()
	_parking()
	_second_run()
	sd.call("reset_state")
	for p: String in [TMP, TMP_U, TMP_C]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	StoryChapters.unlocks_path = StoryChapters.UNLOCKS_PATH
	StoryChapters.chapters_path = StoryChapters.CHAPTERS_PATH
	if fails.is_empty():
		print("✅ SUCCESS: STORY VARIANTS (Mr.T hands over E2, curt Phúc, Linh on the radio, no shop hint, the tracker, Lại là mày à?)")
		quit(0)
	else:
		print("❌ FAILED: %d issues" % fails.size())
		quit(1)
	return true


func _story(phuc: String, bribe: String = "") -> void:
	sd.call("reset_state")
	sd.call("new_story", {"female": false, "name": "Minh"})
	(sd.get("choices") as Dictionary)["phuc"] = phuc
	if bribe != "":
		(sd.get("choices") as Dictionary)["bribe"] = bribe


func _last_text(from: String) -> String:
	var t: Array = sd.get("texts")
	for i: int in range(t.size() - 1, -1, -1):
		if String(t[i]["from"]) == from:
			return String(t[i]["text"])
	return ""


func _texts() -> void:
	for t: String in [StoryVariants.D1_BED_REPORTED, StoryVariants.SHOP_HINT_LINH, String(StoryVariants.TRACKER_LINE[2]),
			String(StoryVariants.TRACKER_LINE[3]), StoryVariants.CALL_AGAIN]:
		_check(_plain(t), "plain: %s" % t)
	for k: Variant in StoryVariants.PHUC_CURT.keys():
		_check(_plain(String(StoryVariants.PHUC_CURT[k])), "plain: %s" % String(StoryVariants.PHUC_CURT[k]))
	for k2: Variant in StoryVariants.LINH_FOR_PHUC.keys():
		var l: String = String(StoryVariants.LINH_FOR_PHUC[k2])
		_check(_plain(l) and not l.contains("tao") and not l.contains("mày"), "Linh's voice, plain: %s" % l)
	_check(String((StoryMissions.beat("d1_bed")["texts"] as Array)[0][1]) == StoryVariants.D1_BED_MR_T, "the rule's key is d1_bed's Mr.T text")
	for bid: String in StoryMissions.all_ids():   # cine_day_start shows a morning beat's first text as written
		var tx: Array = StoryMissions.beat(bid).get("texts", [])
		if bid.ends_with("_morning") and not tx.is_empty():
			_check(not StoryVariants.PHUC_CURT.has(String(tx[0][1])), "no curt rule on %s's first text (the day-start subtitle)" % bid)
	var wk: String = StoryVariants.PHUC_CURT.keys()[0]
	_check(StoryVariants.text("d1_bed", "Phúc", wk, {"phuc": "report"}) == "Nguyễn Xiển đêm nay có đua. Tự coi Việc phụ."
		and StoryVariants.text("d1_bed", "Phúc", wk, {"phuc": "cover"}) == wk, "reported: the week's d1_bed Phúc text turns curt")
	# reported Phúc: Mr.T hands over E2 with the bedtime text
	_story("report")
	var ending0: String = String(sd.call("evaluate_ending", sd.call("ending_state")))
	sd.call("_enter", "d1_bed")
	_check(_last_text("Mr.T") == String(sd.call("fmt", StoryVariants.D1_BED_REPORTED)) and _last_text("Mr.T").contains("Minh"),
		"reported: Mr.T's bedtime text (%s)" % _last_text("Mr.T"))
	_check(bool(sd.call("has_evidence", "E2")), "reported: E2 handed over at once")
	(sd.get("flags") as Dictionary)["d1_key"] = true   # even with the key, the locker is done
	_check(not bool(sd.call("side_available", StoryMissions.LOCKER_SIDE)), "reported: the E2 locker marker is gone")
	sd.call("_enter", "d6_morning")
	_check(_last_text("Phúc") == "Tao kiếm được bộ đồ shipper Trà Sữa Lọ rồi, chờ tao nha.", "reported: Phúc's Day 6 morning text as the cinematic shows it (%s)" % _last_text("Phúc"))
	# covering for him: the old texts, no E2
	_story("cover")
	sd.call("_enter", "d1_bed")
	_check(_last_text("Mr.T") == String(sd.call("fmt", StoryVariants.D1_BED_MR_T)) and not bool(sd.call("has_evidence", "E2")), "cover: the old bedtime text, no E2")
	(sd.get("flags") as Dictionary)["d1_key"] = true
	_check(bool(sd.call("side_available", StoryMissions.LOCKER_SIDE)), "cover: the locker still waits for the key")
	sd.call("_enter", "d6_morning")
	_check(_last_text("Phúc") == "Tao kiếm được bộ đồ shipper Trà Sữa Lọ rồi, chờ tao nha.", "cover: Phúc's text unchanged")
	_check(StoryVariants.text("x", "Số lạ", "abc", {"phuc": "report"}) == "abc" and StoryVariants.text("x", "Phúc", "Ê", {"phuc": "report"}) == "Ê",
		"other senders and unknown Phúc texts unchanged")
	_check(ending0 == String(sd.call("evaluate_ending", {"evidence": [], "choices": {"phuc": "report"}})), "evaluate_ending untouched")


func _radio() -> void:
	_story("report")
	for bid: String in ["d6_shop", "d6_boat"]:
		var rows: Array = StoryRadio.lines(bid)
		_check(not rows.any(func(r: Array) -> bool: return String(r[1]) == "phuc"), "reported: no Phúc line on %s" % bid)
		_check(rows.any(func(r: Array) -> bool: return String(r[1]) == "linh" and StoryVariants.LINH_FOR_PHUC.values().has(String(r[2]))),
			"reported: Linh says his line on %s" % bid)
	_story("cover")
	for bid2: String in ["d6_shop", "d6_boat"]:
		var rows2: Array = StoryRadio.lines(bid2)
		_check(rows2.any(func(r: Array) -> bool: return String(r[1]) == "phuc"), "cover: Phúc on %s" % bid2)
	_check(StoryRadio.lines("d6_shop") == StoryRadio.SCRIPTS["d6_shop"], "cover: the rows exactly as written")
	var src: String = FileAccess.get_file_as_string("res://scripts/story/missions/MissionShop.gd")
	_check(not src.contains("radio_as(\"phuc\""), "MissionShop: every Phúc line goes through StoryVariants.radio")
	var shop_lines: Array = ["Khách gọi gì thì nhìn ly trên quầy, bấm [1] tới [4] đưa đúng ly. Nhanh tay lên mày!",
		"Bầy Sói tới! Tụi nó gọi \"như cũ\" là ly L, trà truyền thống, trân châu. Nhớ nha!", "Tan ca rồi, khách vô ào ào kìa. Lẹ tay lên!"]
	for l: String in shop_lines:
		_check(src.contains(l.replace("\"", "\\\"")), "MissionShop still has the line: %s" % l)
		var v: Array = StoryVariants.radio("phuc", l, {"phuc": "report"})
		_check(String(v[0]) == "linh" and String(v[1]) != l, "reported: Linh in the shop: %s" % String(v[1]))
		_check(StoryVariants.radio("phuc", l, {"phuc": "cover"}) == ["phuc", l], "cover: Phúc in the shop")
	_check(not StoryVariants.radio("phuc", shop_lines[1], {"phuc": "report"})[1].contains("ly L"), "reported: Linh does not know the usual order")
	_check(StoryVariants.shop_hint(true, {"phuc": "report"}) == StoryVariants.SHOP_HINT_LINH and StoryVariants.shop_hint(false, {"phuc": "report"}) == StoryVariants.SHOP_HINT_LINH,
		"reported: no hint for the biker, on Dễ too")
	_check(StoryVariants.shop_hint(true, {"phuc": "cover"}).contains("ly L") and not StoryVariants.shop_hint(false, {"phuc": "cover"}).contains("ly L"), "cover: the old hints")


func _parking() -> void:
	_story("cover", "take")
	var was0: bool = Difficulty.easy
	for easy0: bool in [false, true]:
		Difficulty.easy = easy0
		var rows: Array = StoryRadio.lines("d7_parking")
		_check(not rows.is_empty() and rows[0] == (StoryVariants.TRACKER_LINE_EASY if easy0 else StoryVariants.TRACKER_LINE)
			and rows.size() == (CastD7.RADIO["d7_parking"] as Array).size() + 1, "the bribe: Anh Duy's tracker line opens the deck (Dễ %s)" % str(easy0))
	Difficulty.easy = was0
	_story("cover", "refuse")
	var four := func(rows: Array) -> Array: return rows.map(func(r: Variant) -> Array: return (r as Array).slice(0, 4))   # w8-fight adds the keep-on-retry field
	_check(four.call(StoryRadio.lines("d7_parking")) == four.call(CastD7.RADIO["d7_parking"]), "refused: the deck's lines as written")
	for easy: bool in [true, false]:
		var was: bool = Difficulty.easy
		Difficulty.easy = easy
		var a: Array = MissionTowerParking.deck_waves()
		var b: Array = MissionTowerParking.deck_waves(true)
		Difficulty.easy = was
		_check(a.size() == 3 and b.size() == 3, "three waves either way")
		if easy:
			_check(var_to_str(a) == var_to_str(b), "Dễ: the tracker leaves the deck as it is")
			continue
		_check((b[0] as Array).size() == (a[0] as Array).size() + 1 and String(((b[0] as Array).back() as Dictionary)["opts"]["label"]) == "Sói Dò"
			and bool(((b[0] as Array).back() as Dictionary)["opts"].get("route_ff", false)), "tracked (%s): one more wolf in wave 1, a deck rider" % str(easy))
		for i: int in (a[0] as Array).size():
			var ka: float = float((a[0][i] as Dictionary)["opts"].get("aggression", 0.0))
			var kb: float = float((b[0][i] as Dictionary)["opts"].get("aggression", 0.0))
			_check(absf(kb - minf(ka + MissionTowerParking.TRACKER_AGGRESSION, 1.0)) < 1e-6, "tracked: wave 1 rider %d more aggressive" % i)
		_check((b[1] as Array).size() == (a[1] as Array).size() and (b[2] as Array).size() == (a[2] as Array).size(), "tracked: waves 2 and 3 unchanged")
	_check(StoryVariants.tracked({"bribe": "take"}) and not StoryVariants.tracked({"bribe": "refuse"}) and not StoryVariants.tracked({}), "tracked() reads the bribe")


func _second_run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_U))
	_check(not StoryVariants.second_run(), "a first playthrough: no ending in the unlock file")
	var c := StoryCall.new()
	root.add_child(c)
	c.start(5, {"manual": true, "reduce": true})
	_check(not c.again and c.full_line() == "...Mày... còn... 5 ngày...", "a first playthrough: the old line")
	c.queue_free()
	StoryChapters.record_ending("E")
	_check(StoryVariants.second_run(), "an ending reached: a second playthrough")
	var c2 := StoryCall.new()
	root.add_child(c2)
	c2.start(7, {"manual": true, "reduce": true})
	_check(c2.again and c2.full_line() == "Lại là mày à? ...Mày... còn... 7 ngày...", "a second playthrough: the first call opens Lại là mày à? (%s)" % c2.full_line())
	c2.queue_free()
	var c3 := StoryCall.new()
	root.add_child(c3)
	c3.start(5, {"manual": true, "reduce": true})
	_check(not c3.again and c3.full_line() == "...Mày... còn... 5 ngày...", "a second playthrough: the later calls as before (%s)" % c3.full_line())
	c3.queue_free()
