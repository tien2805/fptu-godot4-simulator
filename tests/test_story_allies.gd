# File: res://tests/test_story_allies.gd
# Headless test of the allies (Wave 9 stream allies, spec 2026-11-17-waves-8-9-master-design.md section 6):
#   - the twelve scenes: 8 to 12 bubbles, one choice of two with two answers, no bubble over 60 characters (with the
#     longest name), no emoji, no ellipsis character, Chú Bảy's own bubbles in capitals without accents;
#   - availability by day (Phúc and Chú Bảy from Day 1, Anh Duy from Day 2, Linh from Day 4), by choice 1 (reported Phúc
#     reads "Phúc đã xem." from Day 2), outside a free beat, with the slot used, outside a story, on free days;
#   - a hangout uses the slot (use_slot("ally", id) of stream week's contract), raises the global rank, unlocks the
#     ability, ticks the group, pays the 100 CV gift once; ranks survive a new story (the old friend is greeted), stop at 3;
#   - each ability's keys read back through Perks; the completion group "ally" (12);
#   - the morning invitation (lowest rank, once per beat);
#   - the chat in a real StoryPhone: typed bubbles in the ally's thread, the reply, the card, the two buttons, the skip;
#     the "Hôm nay" row; "Chí cốt"'s once-a-day bookkeeping.
# Run:  bash tools/gdtest.sh tests/test_story_allies.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const StubDirector: Script = preload("res://tests/support/ally_director.gd")

var fails: Array[String] = []
var frames: int = 0
var layer: CanvasLayer


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_story_allies")
	Progress.reset_for_test()
	Progress.path = TmpUser.file("allies_profile.cfg")
	layer = CanvasLayer.new()
	root.add_child(layer)


func _process(_d: float) -> bool:
	frames += 1
	if frames < 2:
		return false
	_run()
	Perks.reset()
	Perks.enabled = false
	Progress.path = Progress.PATH
	Progress.reset_for_test()
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS: STORY ALLIES (scenes, availability, hangouts, global ranks, perks, invitation, chat, card)")
		quit(0)
	else:
		print("FAILED: %d issues" % fails.size())
		quit(1)
	return true


func _stub() -> Node:
	var d: Node = StubDirector.new()
	d.name = "AllyDirector"
	root.add_child(d)
	return d


static func _has_emoji(s: String) -> bool:
	for i: int in s.length():
		var c: int = s.unicode_at(i)
		if c >= 0x1F000 or (c >= 0x2600 and c <= 0x27BF) or c == 0x2026:
			return true
	return false


static func _plain_caps(s: String) -> bool:
	for i: int in s.length():
		var c: int = s.unicode_at(i)
		if c > 127 or (c >= 97 and c <= 122):
			return false
	return true


func _run() -> void:
	_scenes()
	_availability()
	_hangouts()
	_invitation()
	_chat()
	_enter_spam()
	_today_row()
	_revive()
	_week_hooks()


func _scenes() -> void:
	_check(AllyScenes.SCENES.size() == 12, "twelve scenes (%d)" % AllyScenes.SCENES.size())
	for id: String in StoryAllies.IDS:
		for r: int in range(1, 4):
			var s: Dictionary = AllyScenes.scene(id, r)
			var k: String = AllyScenes.key(id, r)
			if not _check(not s.is_empty(), "%s has a scene" % k):
				continue
			var n: int = AllyScenes.count(s)
			_check(n >= AllyScenes.MIN_BUBBLES and n <= AllyScenes.MAX_BUBBLES, "%s: 8 to 12 bubbles (%d)" % [k, n])
			_check((s["options"] as Array).size() == 2 and (s["answers"] as Array).size() == 2, "%s: one choice of two, two answers" % k)
			_check(String(s.get("title", "")) != "", "%s has a title" % k)
			_check(AllyScenes.bubbles(s, 1).size() == n and AllyScenes.bubbles(s, 0).size() == n, "%s: bubbles() has every bubble" % k)
			for t: String in AllyScenes.all_texts(s):
				_check(AllyScenes.shown_len(t) <= AllyScenes.MAX_CHARS, "%s: at most 60 characters (%d) %s" % [k, AllyScenes.shown_len(t), t])
				_check(not _has_emoji(t) and t.strip_edges() != "", "%s: no emoji, no ellipsis character, not empty: %s" % [k, t])
			for b: Variant in (s["before"] as Array) + (s["after"] as Array):
				var line: Array = b
				_check(String(line[0]) == AllyScenes.ALLY or String(line[0]) == AllyScenes.ME, "%s: speaker ally or me" % k)
				if id == "bay" and String(line[0]) == AllyScenes.ALLY and not String(line[1]).begins_with("[hình:"):
					_check(_plain_caps(String(line[1])), "%s: Chú Bảy texts in capitals without accents: %s" % [k, line[1]])
					_check(_clean_unaccented(String(line[1])), "%s: no word reads crude without its accents: %s" % [k, line[1]])
			if id == "bay":
				for a: Variant in s["answers"]:
					_check(_plain_caps(String(a)) and _clean_unaccented(String(a)), "%s: Chú Bảy's answers in clean capitals without accents: %s" % [k, a])
	for id2: String in StoryAllies.IDS:
		for tbl: Dictionary in [AllyScenes.GREETINGS, AllyScenes.INVITES]:
			var t2: String = String(tbl.get(id2, ""))
			_check(t2 != "" and AllyScenes.shown_len(t2) <= 60 and not _has_emoji(t2), "%s: greeting and invitation written, short" % id2)
			_check(_clean_unaccented(t2.to_upper()), "%s: greeting and invitation: no crude reading" % id2)


## Review S3: an unaccented word that reads as a crude one ("CON CU", "DAM") is never written without its accents.
const CRUDE: Array[String] = ["CU", "LON", "BUOI", "DIT", "DICH", "DEO", "DU", "CAC", "DAI", "BU", "DAM", "CUT", "IA", "DUME", "VL", "VCL", "CL"]


static func _clean_unaccented(s: String) -> bool:
	var w: String = ""
	for i: int in s.length() + 1:
		var ch: String = s[i] if i < s.length() else " "
		if (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9"):
			w += ch
			continue
		if w in CRUDE:
			return false
		w = ""
	return true


func _availability() -> void:
	Progress.reset_for_test()
	Progress.path = TmpUser.file("allies_profile.cfg")
	var d: Node = _stub()
	d.set("day", 0)
	d.set("free_beat", true)
	for id: String in StoryAllies.IDS:
		_check(StoryAllies.available(id, d) == StoryAllies.T_UNKNOWN, "Day 0: %s not known yet" % id)
	d.set("day", 1)
	_check(StoryAllies.available("phuc", d) == "" and StoryAllies.available("bay", d) == "", "Day 1: Phúc and Chú Bảy")
	_check(StoryAllies.available("duy", d) == StoryAllies.T_UNKNOWN and StoryAllies.available("linh", d) == StoryAllies.T_UNKNOWN, "Day 1: not Anh Duy, not Linh")
	d.set("day", 2)
	_check(StoryAllies.available("duy", d) == "" and StoryAllies.available("linh", d) == StoryAllies.T_UNKNOWN, "Day 2: Anh Duy, not Linh")
	d.set("day", 4)
	_check(StoryAllies.available("linh", d) == "", "Day 4: Linh")
	_check(StoryAllies.state_text("linh", d) == "Linh · bậc 0/3", "row text with a rank (%s)" % StoryAllies.state_text("linh", d))
	d.set("day", 3)
	_check(StoryAllies.state_text("linh", d) == "Linh: chưa quen", "row text: not known yet (%s)" % StoryAllies.state_text("linh", d))
	(d.get("choices") as Dictionary)["phuc"] = "report"
	_check(StoryAllies.available("phuc", d) == StoryAllies.T_SEEN and StoryAllies.state_text("phuc", d) == StoryAllies.T_SEEN, "reported Phúc: Phúc đã xem. from Day 2")
	d.set("day", 1)
	_check(StoryAllies.available("phuc", d) == "", "reported Phúc on Day 1 (before the choice's day) is still open")
	(d.get("choices") as Dictionary)["phuc"] = "cover"
	d.set("free_beat", false)
	_check(StoryAllies.available("phuc", d) == StoryAllies.T_NOT_FREE, "outside a free beat: not now")
	d.set("free_beat", true)
	(d.get("week")["slots"] as Dictionary)[1] = "class:vovinam:1:A"
	_check(StoryAllies.available("phuc", d) == StoryAllies.T_USED, "the slot used by a class: refused (%s)" % StoryAllies.available("phuc", d))
	(d.get("week")["slots"] as Dictionary).erase(1)
	d.set("active", false)
	_check(StoryAllies.available("phuc", d) == StoryAllies.T_NOT_STORY, "no story: refused")
	d.set("active", true)
	# review S6: a side job holding the screen, the story roam busy
	var rs := GDScript.new()
	rs.source_code = "extends Node
var busy: bool = false
"
	rs.reload()
	var hs := GDScript.new()
	hs.source_code = "extends Node3D
var story_roam: Node = null
var mounted: bool = false
"
	hs.reload()
	var sr := Node.new()
	sr.set_script(rs)
	var host := Node3D.new()
	host.set_script(hs)
	host.set("story_roam", sr)
	root.add_child(host)
	host.add_child(sr)
	_check(StoryAllies.available("phuc", d, host) == "", "a free roam: open")
	sr.set("busy", true)
	_check(StoryAllies.available("phuc", d, host) == StoryAllies.T_BUSY, "the story roam busy: refused")
	sr.set("busy", false)
	HudSlots.hold(sr)
	_check(StoryAllies.available("phuc", d, host) == StoryAllies.T_BUSY and StoryAllies.available("phuc", d) == StoryAllies.T_BUSY, "a side job holding the screen (HudSlots.quiet): refused")
	HudSlots.drop(sr)
	_check(StoryAllies.available("phuc", d, host) == "", "open again")
	_check(StoryAllies.page_blocked(null) == "", "no TodayPage, no phone: page_blocked is empty")
	host.queue_free()
	d.set("day", 0)
	(d.get("flags") as Dictionary)["free_days"] = 2
	(d.get("choices") as Dictionary)["phuc"] = "report"
	for id2: String in StoryAllies.IDS:
		_check(StoryAllies.available(id2, d) == "", "free days after an ending: %s open" % id2)
	d.queue_free()


func _hangouts() -> void:
	Progress.reset_for_test()
	Progress.path = TmpUser.file("allies_profile.cfg")
	var d: Node = _stub()
	d.call("enter_free", 1)
	var res: Dictionary = StoryAllies.start("phuc", d)
	_check(bool(res["ok"]) and int(res["rank"]) == 1 and not bool(res["greet"]), "a hangout starts at rank 1, no greeting on a first meeting")
	_check(String((d.get("week")["slots"] as Dictionary).get(1, "")) == "ally:phuc" and (d.get("slot_calls") as Array)[0] == ["ally", "phuc", {}], "it used the slot through use_slot(\"ally\", id, {})")
	_check(StoryAllies.rank("phuc") == 1 and Progress.has("ally.phuc_1") and Progress.done("ally", "phuc_1"), "rank, unlock and group tick")
	_check(int(res["gift"]) == StoryAllies.GIFT_CV and String(res["ability"]) == "Mối ruột", "the gift (%d) and the ability" % int(res["gift"]))
	_check(String(res["scene"].get("title", "")) == "Mì gói lúc nửa đêm", "the rank 1 scene")
	_check(not bool(StoryAllies.start("bay", d)["ok"]) and StoryAllies.available("bay", d) == StoryAllies.T_USED, "one hangout per slot")
	_check(StoryAllies.rank("bay") == 0, "a refused hangout changes nothing")
	Perks.enabled = true
	_check(is_equal_approx(Perks.mul("stall_price"), 0.85) and not Perks.on("card_radar"), "Mối ruột reads through Perks")
	d.call("enter_free", 2)
	res = StoryAllies.start("phuc", d)
	_check(bool(res["ok"]) and int(res["rank"]) == 2 and Perks.on("card_radar") and is_equal_approx(Perks.add("collect_radar_m"), 80.0), "rank 2: Hóng hớt reads through Perks")
	_check(Progress.pay_once(StoryAllies.source("phuc", 2), "done", {"done": 100}) == 0, "the gift is paid once")
	# a new story: the ranks are global
	d.queue_free()
	var d2: Node = _stub()
	d2.call("enter_free", 1)
	_check(StoryAllies.rank("phuc") == 2, "ranks survive a new story")
	res = StoryAllies.start("phuc", d2)
	_check(bool(res["ok"]) and int(res["rank"]) == 3 and bool(res["greet"]), "rank 3 in the second run, and Phúc greets an old friend")
	d2.call("enter_free", 2)
	_check(StoryAllies.available("phuc", d2) == StoryAllies.T_MAX and StoryAllies.state_text("phuc", d2) == "Phúc · đã thân nhất", "after rank 3 no more hangouts")
	Progress.set_level("ally.phuc", 9)
	_check(StoryAllies.rank("phuc") == 3, "an edited level is clamped to 3")
	# every ability through Perks (one source at a time)
	var keys: Dictionary = {"ally.linh_1": ["add", "class_free_miss", 1.0], "ally.linh_2": ["mul", "qte_window", 1.15],
		"ally.linh_3": ["on", "class_retake", true], "ally.duy_1": ["on", "stealth_radar", true],
		"ally.duy_2": ["mul", "wanted_lose", 0.85], "ally.duy_3": ["add", "typo_shield", 1.0],
		"ally.bay_1": ["on", "campus_star1_safe", true], "ally.bay_2": ["on", "dog_follow", true],
		"ally.bay_3": ["on", "bike_summon", true], "ally.phuc_3": ["add", "revive_per_day", 1.0]}
	for src: String in keys.keys():
		var k: Array = keys[src]
		Progress.reset_for_test()
		Progress.path = TmpUser.file("allies_perks_%s.cfg" % src.replace(".", "_"))
		var before: Variant = _read(String(k[0]), String(k[1]))
		Progress.unlock(src, true)
		var after: Variant = _read(String(k[0]), String(k[1]))
		_check(before != after and (after == k[2] or (after is float and is_equal_approx(float(after), float(k[2])))), "%s: %s(%s) %s -> %s" % [src, k[0], k[1], str(before), str(after)])
	Progress.reset_for_test()
	Progress.path = TmpUser.file("allies_profile.cfg")
	StoryAllies.register_groups()
	var g: Dictionary = {}
	for gg: Dictionary in Progress.groups():
		if String(gg["id"]) == "ally":
			g = gg
	_check(int(g.get("total", 0)) == 12 and String(g.get("title", "")) == "Bạn bè", "the completion group ally (12)")
	PrankWheel.register_groups()
	_check(Progress.groups().any(func(x: Dictionary) -> bool: return String(x["id"]) == "ally"), "PrankWheel.register_groups registers it (ProfilePage asks the RoamExtras scripts)")
	Perks.enabled = false
	d2.queue_free()


func _invitation() -> void:
	Progress.reset_for_test()
	Progress.path = TmpUser.file("allies_invite.cfg")
	var d: Node = _stub()
	d.set("day", 2)
	_check(StoryAllies.maybe_invite(d) == "", "no invitation outside a free beat")
	d.call("enter_free", 2)
	Progress.set_level("ally.phuc", 1)
	var who: String = StoryAllies.maybe_invite(d)
	# Phúc is at rank 1; Anh Duy and Chú Bảy are at 0 and Anh Duy comes first in IDS (Linh is not known on Day 2)
	_check(who == "duy", "the available ally with the lowest rank invites (%s)" % who)
	var tx: Array = d.get("texts")
	_check(tx.size() == 1 and String(tx[0]["from"]) == StoryAllies.name_of(who) and String(tx[0]["text"]) == String(AllyScenes.INVITES[who]), "the invitation text in the ally's voice")
	_check(StoryAllies.maybe_invite(d) == "" and (d.get("texts") as Array).size() == 1, "once per beat")
	d.queue_free()


## Steps a chat until it reaches `want` (or 4000 steps).
func _run_chat(c: PhoneChat, want: String) -> int:
	var n: int = 0
	while c.state != want and n < 4000:
		c.step(1.0 / 30.0)
		n += 1
	return n


func _chat() -> void:
	Progress.reset_for_test()
	Progress.path = TmpUser.file("allies_chat.cfg")
	var d: Node = _stub()
	(d.get("flags") as Dictionary)["ally_invite_d1_free"] = ""   # set before the beat: no invitation here
	d.call("enter_free", 1)
	var phone := StoryPhone.new()
	phone.setup(d, null, null)
	layer.add_child(phone)
	_check(phone.start_hangout("bay", {"manual": true}), "a hangout starts from the phone")
	var c: PhoneChat = phone.chat
	_check(c != null and phone.is_open() and phone.page == "messages" and phone.thread == "Chú Bảy", "the phone opens on Chú Bảy's thread (who never texted before)")
	_check(c.live(), "the chat is live")
	var s: Dictionary = AllyScenes.scene("bay", 1)
	_run_chat(c, "show")
	_check((d.get("texts") as Array).size() == 1 and c.typer.typed().length() < String((d.get("texts") as Array)[0]["text"]).length() + 1, "the first bubble types out")
	_check(c.typer.label != null and c.typer.label == phone.last_bubble, "it types into the thread's newest bubble")
	var steps: int = _run_chat(c, "choice")
	_check(c.state == "choice" and (d.get("texts") as Array).size() == AllyScenes.choice_index(s), "the reply waits after the bubbles before it (%d steps)" % steps)
	var secs: float = float(steps) / 30.0
	_check(secs >= 8.0 and secs <= 60.0, "the part before the reply plays in a readable time (%.1f s)" % secs)
	_check(phone.list.find_child("ChatChoice", true, false) != null, "the two reply buttons show")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_2
	ev.pressed = true
	_check(c.handle_key(ev) and c.pick == 1, "[2] picks the second reply")
	_run_chat(c, "card")
	var tx: Array = d.get("texts")
	_check(tx.size() == AllyScenes.count(s), "every bubble is in the thread (%d of %d)" % [tx.size(), AllyScenes.count(s)])
	var mine: Array = tx.filter(func(m: Dictionary) -> bool: return bool(m.get("me", false)))
	_check(mine.size() == 1 and String(mine[0]["text"]) == String(s["options"][1]), "the hero's reply is a 'me' bubble")
	_check(tx.all(func(m: Dictionary) -> bool: return bool(m["read"]) and String(m["from"]) == "Chú Bảy"), "all read, all in Chú Bảy's thread")
	var title: Label = phone.list.find_child("CardTitle", true, false) as Label
	var ab: Label = phone.list.find_child("CardAbility", true, false) as Label
	_check(title != null and title.text == "THÂN HƠN: CHÚ BẢY · BẬC 1", "the card title (%s)" % (title.text if title else "none"))
	_check(ab != null and ab.text == "MỞ NĂNG LỰC: Người nhà", "the card names the ability")
	_check(phone.list.find_child("CardGift", true, false) != null and phone.list.find_child("NightButton", true, false) != null and phone.list.find_child("StayButton", true, false) != null, "the gift and the two buttons")
	_check(phone.list.find_child("MeBubble", true, false) != null, "the hero's bubble stands on the right")
	var nb: Button = phone.list.find_child("NightButton", true, false) as Button
	_check(nb != null and nb.text == "[Enter] TỚI TỐI LUÔN", "a weekday's card: TỚI TỐI LUÔN (%s)" % (nb.text if nb else "none"))
	_check(_night_labels(), "Day 4's card says TỚI TRƯA LUÔN, a free day's night ĐI NGỦ")
	var enter := InputEventKey.new()
	enter.physical_keycode = KEY_ENTER
	enter.pressed = true
	(phone.list.find_child("NightButton", true, false) as Button).pressed.emit()
	_check(c.handle_key(enter) and int(d.get("ended")) == 0 and c.state == "card", "the card's first 0.4 s: neither a click nor [Enter] counts")
	for i: int in 15:
		c.step(1.0 / 30.0)
	_check(c.handle_key(enter), "[Enter] takes the card after 0.4 s without [Enter]")
	_check(int(d.get("ended")) == 1 and not phone.is_open() and phone.chat == null, "TỚI TỐI LUÔN ends the free beat and closes the phone")
	_check(int(d.get("saves")) >= 1, "the conversation is saved")
	# a second chat, skipped with [Esc] held; ĐI CHƠI TIẾP
	(d.get("flags") as Dictionary)["ally_invite_d2_free"] = ""   # set before the beat: no invitation here
	d.call("enter_free", 2)
	var n0: int = (d.get("texts") as Array).size()
	_check(phone.start_hangout("duy", {"manual": true}), "a second hangout on the next day")
	var c2: PhoneChat = phone.chat
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	c2.handle_key(esc)
	_check(phone.is_open(), "[Esc] does not close the phone mid-chat")
	for i: int in 25:
		c2.step(1.0 / 30.0)
	_check(c2.state == "card" and (d.get("texts") as Array).size() - n0 == AllyScenes.count(AllyScenes.scene("duy", 1)), "[Esc] held skips to the card with every bubble")
	for i: int in 15:
		c2.step(1.0 / 30.0)
	(phone.list.find_child("StayButton", true, false) as Button).pressed.emit()
	_check(int(d.get("ended")) == 1 and not phone.is_open() and phone.chat == null, "ĐI CHƠI TIẾP keeps the day and closes the phone")
	# a chat freed mid-way fills the thread
	(d.get("flags") as Dictionary)["ally_invite_d4_free"] = ""   # set before the beat: no invitation here
	d.call("enter_free", 4)
	var n1: int = (d.get("texts") as Array).size()
	phone.start_hangout("linh", {"manual": true})
	_run_chat(phone.chat, "read")
	phone.chat.free()
	_check((d.get("texts") as Array).size() - n1 == AllyScenes.count(AllyScenes.scene("linh", 1)) and StoryAllies.rank("linh") == 1, "freed mid-way: the rank counts and the thread is complete")
	phone.chat = null
	# the thread's button
	(d.get("flags") as Dictionary)["ally_invite_d5_free"] = ""   # set before the beat: no invitation here
	d.call("enter_free", 5)
	phone.open()
	_check(not phone.thread_names().has("Phúc"), "Phúc never texted: no thread in the list yet")
	d.call("add_text", "Phúc", "Ê")
	phone.select_thread("Phúc")
	var hb: Button = phone.list.find_child("HangoutButton", true, false) as Button
	_check(hb != null and hb.text == "RỦ PHÚC ĐI CHƠI (dùng buổi ban ngày)", "an ally's thread offers the hangout")
	phone.close()
	phone.queue_free()
	d.queue_free()


## Review S4: PhoneChat.night_label follows the beat's after_tod and the free days' night.
func _night_labels() -> bool:
	var gs := GDScript.new()
	gs.source_code = "extends Node
var active: bool = true
var day: int = 4
var tod: String = \"morning\"
var flags: Dictionary = {}
var after: String = \"noon\"
func beat() -> Dictionary:
	return {\"kind\": \"free\", \"after_tod\": after}
"
	gs.reload()
	var d := Node.new()
	d.set_script(gs)
	var ok: bool = PhoneChat.night_label(d) == "TỚI TRƯA LUÔN"
	d.set("after", "sunset")
	ok = ok and PhoneChat.night_label(d) == "TỚI TỐI LUÔN"
	(d.get("flags") as Dictionary)["free_days"] = 1
	ok = ok and PhoneChat.night_label(d) == "TỚI TỐI LUÔN"
	d.set("tod", "night")
	ok = ok and PhoneChat.night_label(d) == "ĐI NGỦ" and PhoneChat.night_label(null) == "TỚI TỐI LUÔN"
	d.free()
	return ok


## Review B2: [Enter] pressed over and over through a whole chat (with [E] for the bubbles and [1] for the reply) never
## presses TỚI TỐI LUÔN; [Enter] after a pause still does.
func _enter_spam() -> void:
	Progress.reset_for_test()
	Progress.path = TmpUser.file("allies_spam.cfg")
	var d: Node = _stub()
	(d.get("flags") as Dictionary)["ally_invite_d1_free"] = ""
	d.call("enter_free", 1)
	var phone := StoryPhone.new()
	phone.setup(d, null, null)
	layer.add_child(phone)
	phone.start_hangout("phuc", {"manual": true})
	var c: PhoneChat = phone.chat
	var keys: Array[InputEventKey] = []
	for code: Key in [KEY_ENTER, KEY_E, KEY_1]:
		var down := InputEventKey.new()
		down.physical_keycode = code
		down.pressed = true
		var up := InputEventKey.new()
		up.physical_keycode = code
		keys.append(down)
		keys.append(up)
	var n: int = 0
	var shown_before: int = 0
	var on_card: int = 0
	while n < 3000 and is_instance_valid(c) and on_card < 90:   # the whole chat, then 3 s more on the card
		n += 1
		c.handle_key(keys[0])        # [Enter] every step (30 a second)
		c.handle_key(keys[1])
		if n % 2 == 0:
			c.handle_key(keys[2])    # [E] every other step
			c.handle_key(keys[3])
		if c.state == "choice":
			c.handle_key(keys[4])
		c.step(1.0 / 30.0)
		if c.state != "card":
			shown_before = c.shown
		else:
			on_card += 1
	_check(is_instance_valid(c) and c.state == "card" and int(d.get("ended")) == 0 and phone.is_open(), "[Enter] spam through the chat and on the card: TỚI TỐI LUÔN never pressed")
	_check(shown_before == AllyScenes.count(AllyScenes.scene("phuc", 1)), "the bubbles still went by with [E] (%d)" % shown_before)
	if is_instance_valid(c):
		for i: int in 15:
			c.step(1.0 / 30.0)
		c.handle_key(keys[0])
		_check(int(d.get("ended")) == 1 and not phone.is_open(), "[Enter] after a pause ends the free beat")
	phone.queue_free()
	d.queue_free()


func _today_row() -> void:
	Progress.reset_for_test()
	Progress.path = TmpUser.file("allies_row.cfg")
	var d: Node = _stub()
	(d.get("flags") as Dictionary)["ally_invite_d2_free"] = ""   # set before the beat: no invitation here
	d.call("enter_free", 2)
	var phone := StoryPhone.new()
	phone.setup(d, null, null)
	layer.add_child(phone)
	var list := VBoxContainer.new()
	layer.add_child(list)
	StoryAllies.build_today_row(list, phone)
	var row: Node = list.find_child("AllyRow", true, false)
	_check(row != null and row.get_child_count() == 4, "the row has the four allies")
	var linh: Button = list.find_child("Ally_linh", true, false) as Button
	var duy: Button = list.find_child("Ally_duy", true, false) as Button
	_check(linh != null and linh.disabled and linh.text == "Linh: chưa quen", "Linh: chưa quen, disabled")
	_check(duy != null and not duy.disabled and duy.text == "Anh Duy · bậc 0/3", "Anh Duy open on Day 2")
	duy.pressed.emit()
	_check(phone.chat != null and phone.thread == "Anh Duy", "a row button starts the hangout")
	if phone.chat:
		phone.chat.skip()
		phone.chat.close_card(false)
	_check(list.find_child("AllyRowTitle", true, false) != null, "alone, the row writes its own heading")
	var list2 := VBoxContainer.new()
	layer.add_child(list2)
	var head := Label.new()
	head.text = "[2] NHẮN BẠN"                     # stream week's TodayPage heading
	list2.add_child(head)
	StoryAllies.build_today_row(list2, phone)
	_check(list2.find_child("AllyRowTitle", true, false) == null, "under week's \"[2] NHẮN BẠN\" heading: no second one")
	_check((list2.find_child("Ally_phuc", true, false) as Button).disabled and list2.find_child("AllyRowWhy", true, false) != null, "the slot used: every button off, the day's reason under the row")
	list.queue_free()
	list2.queue_free()
	phone.queue_free()
	d.queue_free()


func _revive() -> void:
	Progress.reset_for_test()
	Progress.path = TmpUser.file("allies_revive.cfg")
	var d: Node = _stub()
	d.set("day", 3)
	Perks.enabled = true
	_check(StoryAllies.revive_left(d) == 0, "no Chí cốt without Phúc rank 3")
	Progress.unlock("ally.phuc_3", true)
	_check(StoryAllies.revive_left(d) == 1, "Chí cốt: one revive today")
	StoryAllies.use_revive(d)
	_check(StoryAllies.revive_left(d) == 0 and int(d.get("week")["revive_day"]) == 3, "used today (week.revive_day)")
	d.set("day", 4)
	_check(StoryAllies.revive_left(d) == 1, "a new day, a new revive")
	(d.get("choices") as Dictionary)["phuc"] = "report"
	_check(StoryAllies.revive_left(d) == 0, "a reported Phúc throws no can (Chí cốt off)")
	Progress.set_level("ally.phuc", StoryAllies.MAX_RANK)
	_check(StoryAllies.state_text("phuc", d) == StoryAllies.T_SEEN and StoryAllies.ally_reason("phuc", d) == StoryAllies.T_SEEN, "a reported Phúc at any rank reads \"Phúc đã xem.\" (%s)" % StoryAllies.state_text("phuc", d))
	(d.get("choices") as Dictionary)["phuc"] = ""
	d.set("active", false)
	_check(StoryAllies.revive_left(d) == 0, "only in a story")
	Perks.enabled = false
	_check(StoryAllies.revive_left(d) == 0, "Perks off (every sim): none")
	d.queue_free()


## The grade points of week.classes (stream week's StoryWeek.POINTS; that class is not on this branch).
static func _gpa(w: Dictionary) -> float:
	const POINTS: Dictionary = {"S": 4.0, "A": 3.5, "B": 2.5, "C": 1.5}
	var s: float = 0.0
	for c: Variant in w.get("classes", []):
		s += float(POINTS.get(String((c as Dictionary).get("rank", "C")), 0.0))
	return s


static func _read(how: String, key: String) -> Variant:
	match how:
		"add":
			return Perks.add(key)
		"mul":
			return Perks.mul(key)
	return Perks.on(key)


## Stream week's seams (its review): the Hôm nay page's builder, the director's own slot_used, an invitation on every
## free day after an ending, the Kèm cặp retake.
func _week_hooks() -> void:
	var gs := GDScript.new()
	gs.source_code = "extends RefCounted
static var ally_builder: Callable = Callable()
"
	gs.reload()
	_check(StoryAllies.wire_into(gs) and (gs.get("ally_builder") as Callable).is_valid(), "wire_into sets the page's ally_builder")
	_check(not StoryAllies.wire_into(gs), "and leaves a set builder alone")
	StoryAllies.wire_today()   # no TodayPage on this branch: nothing happens, nothing breaks
	Progress.reset_for_test()
	Progress.path = TmpUser.file("allies_hooks.cfg")
	var dsrc := GDScript.new()
	dsrc.source_code = "extends \"res://tests/support/ally_director.gd\"
var used_flag: bool = false
func slot_used() -> bool:
	return used_flag
"
	dsrc.reload()
	var d: Node = Node.new()
	d.set_script(dsrc)
	root.add_child(d)
	d.call("enter_free", 2)
	_check(not StoryAllies.slot_used(d), "slot_used asks the director (false)")
	d.set("used_flag", true)
	_check(StoryAllies.slot_used(d) and StoryAllies.available("duy", d) == StoryAllies.T_USED, "slot_used asks the director (a free day's free_slot counts)")
	d.set("used_flag", false)
	# free days after an ending: one step, one invitation per day
	var fl: Dictionary = d.get("flags")
	fl["free_days"] = 1
	d.set("step", "free_day")
	_check(StoryAllies.maybe_invite(d) != "", "free day 1 invites")
	_check(StoryAllies.maybe_invite(d) == "", "once")
	fl["free_days"] = 2
	_check(StoryAllies.maybe_invite(d) != "", "free day 2 invites again")
	# Kèm cặp
	var w: Dictionary = d.get("week")
	(w["slots"] as Dictionary)[2] = "class:do_an:1:C"
	(w["classes"] as Array).append({"day": 2, "id": "do_an", "level": 1, "rank": "C"})
	Perks.enabled = true
	_check(not StoryAllies.retake(d, "do_an", {"level": 1, "rank": "A"}), "no retake without Kèm cặp")
	Progress.unlock("ally.linh_3", true)
	fl["free_days"] = 0
	d.set("step", "d2_free")
	_check(StoryAllies.retake_open(d, "do_an") and not StoryAllies.retake_open(d, "vovinam"), "retake_open: today's class only")
	d.set("free_beat", false)
	_check(not StoryAllies.retake_open(d, "do_an") and not StoryAllies.retake(d, "do_an", {"level": 1, "rank": "A"}), "no retake outside the free beat")
	d.set("free_beat", true)
	fl["free_days"] = 1
	_check(not StoryAllies.retake_open(d, "do_an"), "no retake on the free days after an ending (no GPA)")
	fl["free_days"] = 0
	d.set("active", false)
	_check(not StoryAllies.retake_open(d, "do_an"), "no retake outside a story")
	d.set("active", true)
	_check(not bool(w["retake"]) and String((w["classes"] as Array)[0]["rank"]) == "C", "the refusals changed nothing")
	_check(not StoryAllies.retake(d, "vovinam", {"level": 1, "rank": "A"}), "a retake is of today's class only")
	var gpa0: float = _gpa(w)
	_check(StoryAllies.retake(d, "do_an", {"level": 1, "rank": "A"}) and bool(w["retake"]), "Kèm cặp: the class again")
	_check(String((w["classes"] as Array)[0]["rank"]) == "A" and String((w["slots"] as Dictionary)[2]) == "class:do_an:1:A" and (w["classes"] as Array).size() == 1, "the better grade stands, once")
	_check(_gpa(w) > gpa0, "the week's grade points rise (%.1f from %.1f)" % [_gpa(w), gpa0])
	_check(not StoryAllies.retake_open(d, "do_an") and not StoryAllies.retake(d, "do_an", {"level": 1, "rank": "S"}), "once a week")
	_check(String((w["classes"] as Array)[0]["rank"]) == "A", "a second CHƠI LẠI changes nothing")
	w["retake"] = false
	_check(StoryAllies.retake(d, "do_an", {"level": 1, "rank": "B"}) and String((w["classes"] as Array)[0]["rank"]) == "A", "a worse retake keeps the better grade")
	Perks.enabled = false
	d.queue_free()
