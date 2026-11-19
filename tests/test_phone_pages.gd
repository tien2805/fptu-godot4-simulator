# File: res://tests/test_phone_pages.gd
# Headless test of PhonePages and the dynamic tabs of StoryPhone (Wave 8 step 0, spec 2.3): the four built-in pages
# register themselves; the tab order is PhonePages.ORDER (Tin nhắn, Hôm nay, Nhiệm vụ, Bằng chứng, Việc phụ, Sổ tay,
# Tủ đồ, Hồ sơ); "story" pages show only while the phone serves the story, "free" pages only outside it, "always" pages
# in both; a page's build function fills the list with (list, phone); registering an id again replaces it; a page whose
# build function died is left out; the number keys [1] to [8] open the page of that number (a number with no page does
# nothing); the old set_tab indices still work; with all eight tabs the row scrolls and the phone stays 380 px wide.
# Run:  bash tools/gdtest.sh tests/test_phone_pages.gd
extends SceneTree

var fails: Array[String] = []
var sd: Node
var phone: StoryPhone
var layer: CanvasLayer


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_phone_pages")
	call_deferred("_run")


static func _page_side(l: VBoxContainer, p: StoryPhone) -> void:
	var lb := Label.new()
	lb.name = "SidePageBody"
	lb.text = "Việc phụ: %s" % ("story" if p.in_story() else "free")
	l.add_child(lb)


static func _page_simple(l: VBoxContainer, _p: StoryPhone) -> void:
	var lb := Label.new()
	lb.name = "SimpleBody"
	lb.text = "Trang thử"
	l.add_child(lb)


func _ids() -> PackedStringArray:
	var out := PackedStringArray()
	for p: Dictionary in phone.visible_pages():
		out.append(String(p["id"]))
	return out


func _key(code: Key) -> void:
	var k := InputEventKey.new()
	k.physical_keycode = code
	k.pressed = true
	phone._input(k)


func _run() -> void:
	PhonePages.reset()
	sd = (load("res://scripts/story/StoryDirector.gd") as Script).new()
	sd.name = "PagesDirector"
	sd.set("nav_enabled", false)
	sd.set("save_path", "user://test_phone_pages_%d.cfg" % OS.get_process_id())
	root.add_child(sd)
	layer = CanvasLayer.new()
	root.add_child(layer)
	phone = StoryPhone.new()
	phone.setup(sd, null)
	layer.add_child(phone)
	# the registry on its own
	_check(PhonePages.has_page("messages") and PhonePages.has_page("missions") and PhonePages.has_page("evidence") and PhonePages.has_page("wardrobe"), "the built-in pages register themselves")
	_check(_ids() == PackedStringArray(["wardrobe"]), "no story yet: only the always pages (%s)" % str(_ids()))
	sd.call("new_story", {"female": false, "name": "Minh"})
	_check(phone.in_story(), "an active story: the phone serves it")
	_check(_ids() == PackedStringArray(["messages", "missions", "evidence", "wardrobe"]), "story: the built-in order (%s)" % str(_ids()))
	PhonePages.register("side", "Việc phụ", PhonePages.ORDER["side"], _page_side, "always")
	PhonePages.register("today", "Hôm nay", PhonePages.ORDER["today"], _page_simple, "story")
	PhonePages.register("only_free", "Chỉ ngoài truyện", 9, _page_simple, "free")
	_check(_ids() == PackedStringArray(["messages", "today", "missions", "evidence", "side", "wardrobe"]), "story: registered pages slot in by order (%s)" % str(_ids()))
	phone.open()
	_check(phone.page == "messages" and phone.tab_buttons.size() == 6, "opens on Tin nhắn with six tabs (%s, %d)" % [phone.page, phone.tab_buttons.size()])
	_check(phone.tab_buttons[1].text == "Hôm nay" and phone.tab_buttons[4].text == "Việc phụ", "tab captions from the registry")
	# number keys
	_key(KEY_4)
	_check(phone.page == "evidence" and phone.tab == 1, "[4] opens Bằng chứng (%s)" % phone.page)
	_key(KEY_5)
	_check(phone.page == "side" and phone.find_child("SidePageBody", true, false) != null, "[5] opens Việc phụ and its build function filled the list")
	_check(((phone.find_child("SidePageBody", true, false) as Label).text if phone.find_child("SidePageBody", true, false) else "") == "Việc phụ: story", "build_fn gets the phone")
	_key(KEY_6)
	_check(phone.page == "side", "[6] with no Sổ tay page does nothing")
	_key(KEY_2)
	_check(phone.page == "today" and phone.tab == -1, "[2] opens Hôm nay (tab index -1 for a new page)")
	_key(KEY_1)
	_check(phone.page == "messages" and phone.tab == 0, "[1] back to Tin nhắn")
	_check(phone.is_open(), "number keys do not close the phone")
	# the old indices
	phone.set_tab(2)
	_check(phone.page == "missions" and phone.tab == 2, "set_tab(2) is still Nhiệm vụ")
	phone.set_tab(3)
	_check(phone.page == "wardrobe", "set_tab(3) is still Tủ đồ")
	# replace and dead pages
	PhonePages.register("today", "Hôm nay", PhonePages.ORDER["today"], _page_side, "story")
	phone.show_page("today")
	_check(phone.find_child("SidePageBody", true, false) != null, "registering an id again replaces it")
	var n := Node.new()   # never in the tree: freeing it leaves no deferred work behind
	PhonePages.register("dead", "Chết", 6, Callable(n, "get_name"), "always")
	_check("dead" in _ids(), "a live page shows")
	n.free()
	_check(not ("dead" in _ids()), "a page whose build function died is left out")
	PhonePages.unregister("dead")
	# free roam
	phone.mode = "free"
	phone.refresh()
	_check(_ids() == PackedStringArray(["side", "wardrobe", "only_free"]), "free: always and free pages only (%s)" % str(_ids()))
	_check(phone.page == "side", "a story page falls back to the first page shown (%s)" % phone.page)
	_key(KEY_7)
	_check(phone.page == "wardrobe", "[7] opens Tủ đồ in free roam")
	_key(KEY_1)
	_check(phone.page == "wardrobe", "[1] does nothing in free roam (no Tin nhắn)")
	# all eight tabs: the row scrolls, the phone keeps its width
	phone.mode = ""
	PhonePages.register("notebook", "Sổ tay", PhonePages.ORDER["notebook"], _page_simple, "always")
	PhonePages.register("profile", "Hồ sơ", PhonePages.ORDER["profile"], _page_simple, "always")
	phone.refresh()
	_check(_ids() == PackedStringArray(["messages", "today", "missions", "evidence", "side", "notebook", "wardrobe", "profile"]), "the final tab order of spec 2.3 (%s)" % str(_ids()))
	for i: int in 3:
		await process_frame
	var row_w: float = phone.tab_row.get_combined_minimum_size().x
	_check(phone.tab_row.get_parent() == phone.tab_scroll and row_w > phone.tab_scroll.size.x, "eight tabs overflow the row: it scrolls (%.0f > %.0f)" % [row_w, phone.tab_scroll.size.x])
	_check(phone.panel.size.x <= StoryPhone.WIDTH + 1.0, "the phone stays %d px wide (%.0f)" % [int(StoryPhone.WIDTH), phone.panel.size.x])
	_key(KEY_8)
	_check(phone.page == "profile", "[8] opens Hồ sơ")
	for p: Dictionary in phone.visible_pages():
		_check(_plain(String(p["title"])), "tab title plain (%s)" % String(p["title"]))
	_key(KEY_ESCAPE)
	_check(not phone.is_open(), "Esc still closes")
	_finish()


func _finish() -> void:
	PhonePages.reset()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_phone_pages_%d.cfg" % OS.get_process_id()))
	if fails.is_empty():
		print("SUCCESS: PHONE PAGES (registry, order, modes, number keys, legacy tabs, scrolling row)")
		quit(0)
	else:
		print("FAILED: %d issues" % fails.size())
		quit(1)


func _plain(s: String) -> bool:
	for i: int in s.length():
		if s.unicode_at(i) >= 0x2000:
			return false
	return true
