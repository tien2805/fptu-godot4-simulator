# File: res://tests/test_mischief.gd
# Headless test of the mischief notebook (Wave 8 stream mischief, spec 9; plan docs/superpowers/plans/2026-11-17-w8-mischief.md).
# On a stand-in roam (tests/support/mischief_roam.gd) with real systems plugged in where a detector needs them:
#   core     the page and the groups are registered (prank 24 with the Wave 10 pages, emote 6, toy 6); Cúi chào owned from the start; a line
#            pays once (pay_once on a temp profile), the card text, the combo (x2 = 1.5 times, x3 = 2 times, the cap, a
#            61 s gap resets it), the rewards (banana and Bó tay at 1, Tấn at 3, confetti at 4); nothing ticks in a story
#            mission, a cinematic or under a mission HUD hold; no emoji or "…" in any text; the page builds (lines, XONG,
#            the lock line of the street page); at most two bubbles show.
#   pranks   each detector fires from its real signal or its 2 Hz rule, and not from a near miss of it (sections below).
# Progress points at a TmpUser file (never the owner's user://); everything is removed on every exit path.
# Run:  bash tools/gdtest.sh tests/test_mischief.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const StubRoam: Script = preload("res://tests/support/mischief_roam.gd")
const MW: Script = preload("res://tests/support/mayhem_world.gd")
const WATCHDOG_FRAMES: int = 4000

var fails: Array[String] = []
var frames: int = 0
var step: int = 0
var roam: Node3D
var book: MischiefBook
var tpc: ThirdPersonController
var floor_body: StaticBody3D
var n_profile: int = 0
var sections: Array[Callable] = []
var weapons: WeaponDirector
var peds: Array = []
var emotes: EmoteDirector
var wanted: WantedDirector


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_mischief")
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"]]:
		if not root.has_node(pair[0]):
			var n: Node = (load(pair[1]) as Script).new()
			n.name = pair[0]
			root.add_child(n)
	sections = [_core, _loa, _coi, _siuuu, _dep, _cat, _pool, _lift, _bell, _cut, _shop]


func _process(_d: float) -> bool:
	frames += 1
	if frames > WATCHDOG_FRAMES:
		fails.append("watchdog (step %d)" % step)
		_finish()
		return true
	if frames < 3:
		return false
	if step == 0:
		_world()
		step = 1
		return false
	var i: int = step - 1
	if i >= sections.size():
		_finish()
		return true
	_fresh()
	(sections[i] as Callable).call()
	step += 1
	return false


## A floor, a real player and the stand-in roam (built once).
func _world() -> void:
	floor_body = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(4000.0, 1.0, 4000.0)
	cs.shape = bs
	floor_body.add_child(cs)
	root.add_child(floor_body)
	floor_body.global_position = Vector3(3900.0, -0.5, -400.0)
	roam = StubRoam.new()
	roam.name = "FreeRoam"
	roam.md = MapData.load_default()
	roam.pedestrians = StubRoam.FakeSpawner.new()
	roam.add_child(roam.pedestrians)
	root.add_child(roam)
	tpc = ThirdPersonController.new()
	tpc.name = "Player"
	tpc.capture_on_click = false
	roam.add_child(tpc)
	tpc.teleport(BE6Site.plaza(), 0.0)
	roam.player = tpc
	weapons = WeaponDirector.new()   # kept out of the tree: the detectors read its fields and its mayhem signal
	roam.weapons = weapons
	emotes = EmoteDirector.new()     # out of the tree too: the test emits its finished signal with set reactions
	roam.emotes = emotes
	wanted = WantedDirector.new()    # out of the tree: the test emits stars_changed / busted / cleared
	roam.wanted = wanted


## A new profile file and a new book on the stand-in roam (each section starts from zero).
func _fresh() -> void:
	if book and is_instance_valid(book):
		book.get_parent().remove_child(book)
		book.free()
	Progress.reset_for_test()
	n_profile += 1
	Progress.path = TmpUser.file("profile_%d.cfg" % n_profile)
	roam.mission = false
	roam.cine_player = null
	roam.mounted = false
	roam.tod_preset = "morning"
	(roam.pedestrians as StubRoam.FakeSpawner).list.clear()
	for p: Variant in peds:
		if is_instance_valid(p):
			(p as Node).free()
	peds.clear()
	if weapons.sonic:
		weapons.sonic.free()
		weapons.sonic = null
	tpc.teleport(BE6Site.plaza(), 0.0)
	book = MischiefBook.attach(roam) as MischiefBook
	book.manual = true
	roam.add_child(book)


func _symbols(text: String) -> String:
	var bad: String = ""
	for i: int in range(text.length()):
		var c: int = text.unicode_at(i)
		if c >= 0x1F000 or (c >= 0x2600 and c <= 0x27BF) or (c >= 0x2B00 and c <= 0x2BFF) or (c >= 0x2300 and c <= 0x23FF) \
				or c == 0x2423 or c == 0xFE0F or c == 0x2026:
			bad += char(c)
	return bad


func _texts_of(n: Node, out: PackedStringArray) -> void:
	if n is Label:
		out.append((n as Label).text)
	elif n is Button:
		out.append((n as Button).text)
	for c: Node in n.get_children():
		_texts_of(c, out)


# ---------------------------------------------------------------------------
# core
# ---------------------------------------------------------------------------
func _has_method(path: String, m: String) -> bool:
	var s: Script = load(path)
	if s == null:
		return false
	for d: Dictionary in s.get_script_method_list():
		if String(d["name"]) == m:
			return true
	return false


func _has_prop(path: String, p: String) -> bool:
	var s: Script = load(path)
	if s == null:
		return false
	for d: Dictionary in s.get_script_property_list():
		if String(d["name"]) == p:
			return true
	return false


func _core() -> void:
	print("  core")
	_check(PhonePages.has_page("notebook") and int(PhonePages.page("notebook")["order"]) == 6, "the Sổ tay page is registered as tab 6")
	var totals: Dictionary = {}
	for g: Dictionary in Progress.groups():
		totals[String(g["id"])] = int(g["total"])
	_check(int(totals.get("prank", -1)) == MischiefBook.PRANKS.size() and int(totals.get("emote", -1)) == 6 and int(totals.get("toy", -1)) == 6,
		"groups prank %d / emote 6 / toy 6 (w11-shops2: four bought at the toy stall): %s" % [MischiefBook.PRANKS.size(), str(totals)])
	for gid: String in ["prank", "emote", "toy"]:
		Progress._groups.erase(gid)
	MischiefBook.register_groups()                  # the name the main-menu profile page calls
	_check(Progress._groups.has("prank") and Progress._groups.has("emote") and Progress._groups.has("toy"), "register_groups() alone registers the three groups")
	MischiefBook.register_static()
	_check(Progress.has("emote.cui_chao"), "Cúi chào is owned from the start")
	_check(book.detectors.size() == MischiefBook.PRANKS.size(), "a detector per line (%d)" % book.detectors.size())
	# the prank key in texts follows the weapon wheel's key (G, or V when the weapon wheel took G)
	var k0: Key = UserPrefs.wheel_key
	UserPrefs.wheel_key = KEY_TAB
	var g_txt: String = MischiefBook.reward_name("toy.banana")
	UserPrefs.wheel_key = KEY_G
	var v_txt: String = MischiefBook.reward_name("toy.banana")
	UserPrefs.wheel_key = k0
	_check(g_txt == "Vỏ chuối (giữ [G] để chọn)" and v_txt == "Vỏ chuối (giữ [V] để chọn)", "texts read the prank key: %s / %s" % [g_txt, v_txt])
	# private API of stream world used here (no public name yet): fail loudly when one is renamed or removed
	_check(_has_method("res://scripts/wanted/Officer.gd", "_stun"), "Officer._stun(secs, clip) still exists (PrankTools banana)")
	_check(_has_prop("res://scripts/roam/Pedestrian.gd", "_t"), "Pedestrian._t still exists (PrankReactions loa_phuong dance)")
	_check(_has_method("res://scripts/story/StoryPhone.gd", "_label"), "StoryPhone._label(text, size, col, italic) still exists (NotebookPage)")
	_check(not _has_method("res://scripts/wanted/Officer.gd", "_no_such_fn") and not _has_prop("res://scripts/roam/Pedestrian.gd", "_no_such"), "the API checks can fail")
	var w0: int = Progress.wallet()
	# one line pays once
	_check(book.tick_off("loa_phuong"), "a line ticks")
	_check(Progress.done("prank", "loa_phuong") and Progress.count("prank") == 1, "the line is marked")
	_check(int(book.log_ticks[-1]["paid"]) == 100 and Progress.wallet() == w0 + 100, "it pays 100 (wallet %d -> %d)" % [w0, Progress.wallet()])
	_check(String(book.cards[-1]["title"]) == "ĐÃ NGHỊCH: Loa phường · +100 Cóc Vàng", "card text: %s" % String(book.cards[-1]["title"]))
	_check(Progress.has("toy.banana") and Progress.has("emote.bo_tay") and not Progress.has("emote.tan"), "one prank: banana and Bó tay")
	var lines: PackedStringArray = book.cards[-1]["lines"]
	_check(lines.size() == 2 and lines[0].begins_with("Mở khóa: "), "the card names the unlocks: %s" % str(lines))
	_check(not book.tick_off("loa_phuong") and Progress.wallet() == w0 + 100, "a line pays only once")
	# the combo: within 60 s x2 (1.5 times), x3 (2 times), the cap holds, a 61 s gap resets
	book.advance(30.0)
	book.tick_off("coi_nua_dem")
	_check(int(book.log_ticks[-1]["combo"]) == 2 and int(book.log_ticks[-1]["paid"]) == 120, "x2 pays 80 x 1.5 = 120 (%s)" % str(book.log_ticks[-1]))
	_check(String(book.cards[-1]["lines"][0]) == "COMBO BỰA x2", "the card says COMBO BỰA x2")
	book.advance(59.0)
	book.tick_off("siuuu_sanh")
	_check(int(book.log_ticks[-1]["combo"]) == 3 and int(book.log_ticks[-1]["paid"]) == 120, "x3 pays 60 x 2 = 120 (%s)" % str(book.log_ticks[-1]))
	_check(Progress.has("emote.tan"), "three pranks: Tấn Vovinam")
	book.advance(10.0)
	book.tick_off("con_loc_dep")
	_check(int(book.log_ticks[-1]["combo"]) == 3 and int(book.log_ticks[-1]["paid"]) == 240, "x3 is the cap: 120 x 2 = 240 (%s)" % str(book.log_ticks[-1]))
	_check(Progress.has("toy.confetti"), "four pranks: confetti")
	book.advance(61.0)
	book.tick_off("cat_duoi")
	_check(int(book.log_ticks[-1]["combo"]) == 1 and int(book.log_ticks[-1]["paid"]) == 150, "a 61 s gap resets the combo (%s)" % str(book.log_ticks[-1]))
	_check(Progress.wallet() == w0 + 100 + 120 + 120 + 240 + 150, "wallet adds up (%d)" % (Progress.wallet() - w0))
	_check(MischiefBook.emotes_owned() == 3 and MischiefBook.toys_owned() == 2, "owned counts: %d emotes, %d toys" % [MischiefBook.emotes_owned(), MischiefBook.toys_owned()])
	# refused in a story mission, a cinematic, under a mission hold
	roam.mission = true
	_check(not book.tick_off("tam_ho_boi") and not Progress.done("prank", "tam_ho_boi"), "nothing ticks in a story mission")
	roam.mission = false
	roam.cine_player = Node.new()
	_check(not book.tick_off("tam_ho_boi"), "nothing ticks in a cinematic")
	(roam.cine_player as Node).free()
	roam.cine_player = null
	var holder := Node.new()
	roam.add_child(holder)
	HudSlots.hold(holder)
	_check(not book.tick_off("tam_ho_boi"), "nothing ticks under a mission HUD hold")
	HudSlots.drop(holder)
	holder.free()
	_check(book.tick_off("tam_ho_boi"), "ticks again once free")
	# the card shows, then hides
	book.advance(0.05)
	_check(book.card_visible() and book.card_title.text.begins_with("ĐÃ NGHỊCH: "), "the card shows: %s" % book.card_title.text)
	for k: int in 200:
		book.advance(0.1)
	_check(not book.card_visible(), "the queue of cards drains")
	# bubbles: never more than two
	book.say(Vector3(3900.0, 2.0, -400.0), "Một")
	book.say(Vector3(3901.0, 2.0, -400.0), "Hai")
	book.say(Vector3(3902.0, 2.0, -400.0), "Ba")
	_check(book.bubbles_shown() == 2, "at most two bubbles show (%d)" % book.bubbles_shown())
	for k: int in 40:
		book.advance(0.1)
	var head := Node3D.new()
	book.add_child(head)
	var first: Label3D = book.say(head, "Ai đó?!", 2.2)
	var second: Label3D = book.say(head, "Đứng lại!", 2.5)
	_check(book.bubbles_shown() == 1 and first == second and second.text == "Đứng lại!", "a second line over one head replaces the first (%d shown)" % book.bubbles_shown())
	head.free()
	for k: int in 40:
		book.advance(0.1)
	# no emoji in any text
	var all := PackedStringArray([MischiefBook.T_CARD, MischiefBook.T_COMBO, MischiefBook.T_UNLOCK, MischiefBook.PAGE_SOON,
		NotebookPage.T_HEAD, NotebookPage.T_COUNT, NotebookPage.T_DONE, NotebookPage.T_PAY, NotebookPage.T_TOOLS,
		NotebookPage.T_EMOTES, NotebookPage.T_OWNED, NotebookPage.T_BUY, NotebookPage.T_SHORT, NotebookPage.T_NOSAVE])
	for p: Dictionary in MischiefBook.PRANKS:
		all.append(String(p["title"]))
		all.append(String(p["line"]))
	for v: Variant in MischiefBook.PAGE_TITLES.values() + MischiefBook.PAGE_LOCKS.values() + MischiefBook.REWARD_NAMES.values():
		all.append(String(v))
	for r: Array in NotebookPage.TOOL_ROWS:
		all.append(String(r[1]))
		all.append(String(r[2]))
	var bad: String = ""
	for s: String in all:
		bad += _symbols(s)
	_check(bad == "", "emoji / symbols in the notebook texts: %s" % bad)
	# the page builds (on a free-roam phone with no director)
	var phone := StoryPhone.new()
	phone.mode = "free"
	phone.setup(null)
	roam.add_child(phone)
	NotebookPage.sub_page = "be6"
	phone.show_page("notebook")
	_check(phone.page == "notebook", "the phone shows the Sổ tay page (%s)" % phone.page)
	var texts := PackedStringArray()
	_texts_of(phone.list, texts)
	var joined: String = "\n".join(texts)
	_check(joined.contains("SỔ TAY NGHỊCH NGỢM") and joined.contains("Đã nghịch 6/%d" % MischiefBook.PRANKS.size()) and joined.contains("XONG"), "page head and XONG")
	_check(joined.contains("Bấm chuông 3 sảnh rồi chạy kịp") and joined.contains("+120 Cóc Vàng"), "an open line shows its pay")
	_check(_symbols(joined) == "", "no emoji on the page: %s" % _symbols(joined))
	_check(MischiefBook.page_open("street") and MischiefBook.page_open("campus"), "6 BE6 lines open the street and campus pages")
	NotebookPage.sub_page = "street"
	phone.refresh()
	texts.clear()
	_texts_of(phone.list, texts)
	var street_txt: String = "\n".join(texts)
	_check(street_txt.contains("Trượt vỏ chuối") and street_txt.contains("+100 Cóc Vàng") and not street_txt.contains(MischiefBook.PAGE_SOON),
		"the street page shows its lines (Wave 10)")
	NotebookPage.sub_page = "campus"
	phone.refresh()
	texts.clear()
	_texts_of(phone.list, texts)
	var campus_txt: String = "\n".join(texts)
	_check(campus_txt.contains("Xin vía Cóc Vàng") and campus_txt.contains("+50 Cóc Vàng") and campus_txt.contains("Bạn của Lu")
		and not campus_txt.contains(MischiefBook.PAGE_SOON), "the campus page shows its lines (Wave 10)")
	_check(_symbols(street_txt + campus_txt) == "", "no emoji on the street and campus pages: %s" % _symbols(street_txt + campus_txt))
	var gag_total: int = 0
	for g: Dictionary in Progress.groups():
		if String(g["id"]) == GagProps.GROUP:
			gag_total = int(g["total"])
	_check(GagProps.GAGS.size() == 12 and gag_total == 12, "the 12 gags, the completion group Trò vặt (%d; tests/test_mischief_gags.gd plays them)" % gag_total)
	NotebookPage.sub_page = "be6"
	phone.queue_free()


## A bubble showing `part` right now.
func _said(part: String) -> bool:
	for l: Label3D in book._bubbles:
		if l.visible and l.text.contains(part):
			return true
	return false


## n standing pedestrians around `at` (radius r), listed by the fake spawner.
func _peds(at: Vector3, n: int, r: float, seed0: int) -> Array:
	var out: Array = []
	for k: int in n:
		var a: float = TAU * float(k) / float(n)
		var ped: Pedestrian = MW.ped(roam, at + Vector3(cos(a) * r, 0.0, sin(a) * r), seed0 + k, tpc)
		out.append(ped)
		peds.append(ped)
		(roam.pedestrians as StubRoam.FakeSpawner).list.append(ped)
	return out


# ---------------------------------------------------------------------------
# loa_phuong: 8 dancers within 25 m while the loa fires at BE6
# ---------------------------------------------------------------------------
func _loa() -> void:
	print("  loa_phuong")
	var at: Vector3 = tpc.global_position
	var ps: Array = _peds(at, 8, 6.0, 300)
	for i: int in 8:
		(ps[i] as Pedestrian).state = Pedestrian.State.DANCE
	book.tick_detectors()
	_check(not Progress.done("prank", "loa_phuong"), "loa: no tick while the loa is silent")
	weapons.sonic = SonicCone.new()
	(ps[7] as Pedestrian).state = Pedestrian.State.IDLE
	book.tick_detectors()
	_check(not Progress.done("prank", "loa_phuong"), "loa: 7 dancers are not enough")
	(ps[7] as Pedestrian).state = Pedestrian.State.DANCE
	(ps[7] as Pedestrian).global_position = at + Vector3(26.0, 0.0, 0.0)
	book.tick_detectors()
	_check(not Progress.done("prank", "loa_phuong"), "loa: a dancer 26 m away does not count")
	roam.mounted = true
	(ps[7] as Pedestrian).global_position = at + Vector3(5.0, 0.0, 0.0)
	book.tick_detectors()
	_check(not Progress.done("prank", "loa_phuong"), "loa: not from the bike")
	roam.mounted = false
	tpc.teleport(BE6Site.center() + Vector3(200.0, 0.0, 0.0), 0.0)
	book.tick_detectors()
	_check(not Progress.done("prank", "loa_phuong"), "loa: not away from BE6")
	tpc.teleport(at, 0.0)
	book.tick_detectors()
	_check(Progress.done("prank", "loa_phuong"), "loa: 8 dancers within 25 m at BE6 tick the line")
	var kinds: PackedStringArray = PackedStringArray()
	for a: Node3D in book.actors():
		kinds.append(String(a.name))
	_check(kinds.has("Actor_tank_top") and kinds.has("Actor_guard"), "loa: the man and the guard come (%s)" % str(kinds))
	_check(book.bubbles_shown() >= 1, "loa: the complaint is said")
	_check(float((ps[0] as Pedestrian).get("_t")) < 0.0, "loa: a dancer keeps dancing")
	for k: int in 15:
		book.advance(0.1)
	_check(_said("Nhạc đang hay mà"), "loa: the dancer answers")


## The fake bike at `at`, mounted (built once, kept on the roam).
func _ride(at: Vector3) -> StubRoam.FakeBike:
	var bk: StubRoam.FakeBike = roam.bike as StubRoam.FakeBike
	if bk == null:
		bk = StubRoam.FakeBike.new()
		bk.name = "Bike"
		roam.add_child(bk)
		roam.bike = bk
	bk.global_position = at
	bk.playing = false
	roam.mounted = true
	return bk


# ---------------------------------------------------------------------------
# coi_nua_dem: 6 cheers inside one melody, at night, at BE6, on the bike
# ---------------------------------------------------------------------------
func _coi() -> void:
	print("  coi_nua_dem")
	var bk: StubRoam.FakeBike = _ride(BE6Site.plaza())
	roam.tod_preset = "night"
	bk.horn_cheers = 40
	bk.playing = true
	book.tick_detectors()
	bk.horn_cheers = 45
	book.tick_detectors()
	_check(not Progress.done("prank", "coi_nua_dem"), "coi: 5 cheers are not enough")
	bk.playing = false
	book.tick_detectors()
	bk.playing = true
	book.tick_detectors()
	bk.horn_cheers = 50
	book.tick_detectors()
	_check(not Progress.done("prank", "coi_nua_dem"), "coi: cheers of an earlier melody do not add up (5 in this one)")
	bk.horn_cheers = 51
	roam.tod_preset = "morning"
	book.tick_detectors()
	_check(not Progress.done("prank", "coi_nua_dem"), "coi: not by day")
	roam.tod_preset = "night"
	bk.global_position = BE6Site.center() + Vector3(0.0, 0.0, 170.0)
	book.tick_detectors()
	_check(not Progress.done("prank", "coi_nua_dem"), "coi: not away from BE6")
	bk.global_position = BE6Site.plaza()
	book.tick_detectors()
	_check(Progress.done("prank", "coi_nua_dem"), "coi: 6 cheers in one melody at night at BE6 tick the line")
	_check(_said("Ngủ đi cha nội"), "coi: the twelfth floor shouts")
	for k: int in 12:
		book.advance(0.1)
	var dep: Node3D = book.get_node_or_null("FallingDep") as Node3D
	_check(dep != null and dep.global_position.y > bk.global_position.y + 2.0, "coi: a dép is falling")
	for k: int in 30:
		book.advance(0.1)
	_check(dep != null and is_instance_valid(dep) and absf(dep.global_position.y - bk.global_position.y) < 0.2
		and MischiefBook.flat(dep.global_position, bk.global_position) < 1.5, "coi: the dép lands a metre from the bike")
	roam.mounted = false


# ---------------------------------------------------------------------------
# siuuu_sanh: EmoteDirector.finished("siuuu") with 6 reactions within 20 m of the BE6 door
# ---------------------------------------------------------------------------
func _siuuu() -> void:
	print("  siuuu_sanh")
	var door: Vector3 = BE6Site.door()
	var near: Vector3 = PrankReactions.spot_toward(door, BE6Site.plaza(), 8.0)
	near.y = BE6Site.plaza().y
	tpc.teleport(near, 0.0)
	var ps: Array = _peds(near, 6, 4.0, 400)
	emotes.landed_t = 1.7
	emotes.reactions = {"clap": 3, "shout": 1, "film": 1, "look": 0}
	emotes.finished.emit("siuuu", false)
	_check(not Progress.done("prank", "siuuu_sanh"), "siuuu: 5 reactions are not enough")
	emotes.reactions = {"clap": 3, "shout": 1, "film": 1, "look": 1}
	emotes.landed_t = -1.0
	emotes.finished.emit("siuuu", true)
	_check(not Progress.done("prank", "siuuu_sanh"), "siuuu: cancelled before the landing does not count")
	emotes.landed_t = 1.7
	tpc.teleport(PrankReactions.spot_toward(door, BE6Site.plaza(), 24.0), 0.0)
	emotes.finished.emit("siuuu", false)
	_check(not Progress.done("prank", "siuuu_sanh"), "siuuu: 24 m from the door does not count")
	tpc.teleport(near, 0.0)
	emotes.finished.emit("siuuu", false)
	_check(Progress.done("prank", "siuuu_sanh"), "siuuu: 6 reactions within 20 m of the door tick the line")
	var kinds: PackedStringArray = PackedStringArray()
	for a: Node3D in book.actors():
		kinds.append(String(a.name))
	_check(kinds.has("Actor_guard"), "siuuu: the guard is there (%s)" % str(kinds))
	for a: Node3D in book.actors():
		if String(a.name) == "Actor_guard":
			var out: float = (a.global_position - door).dot(BE6Site.fwd())
			_check(out > 0.5, "siuuu: the guard stands out in front of the door, not inside the tower (%.1f m)" % out)
	var base_y: float = (ps[0] as Pedestrian).model.position.y
	var top: float = -1.0
	for k: int in 14:
		book.advance(0.1)
		for v: Variant in ps:
			top = maxf(top, (v as Pedestrian).model.position.y - base_y)
	_check(top > 0.2, "siuuu: bystanders copy the jump (%.2f m)" % top)
	_check(_said("Siuuu!"), "siuuu: one shouts it back")
	for k: int in 10:
		book.advance(0.1)
	_check(_said("Trời đất"), "siuuu: the guard facepalms")
	_check(absf((ps[0] as Pedestrian).model.position.y - base_y) < 0.01, "siuuu: everyone is back on the ground")


# ---------------------------------------------------------------------------
# con_loc_dep: 10 dép knockouts in Vinhomes inside a rolling 60 s
# ---------------------------------------------------------------------------
func _dep() -> void:
	print("  con_loc_dep")
	var at: Vector3 = tpc.global_position
	var out: Vector3 = at + Vector3(3000.0, 0.0, 0.0)
	_check(book.in_vinhomes(at) and not book.in_vinhomes(out), "dep: the plaza is in Vinhomes, 3 km east is not")
	var ps: Array = _peds(at, 4, 6.0, 500)
	for k: int in 9:
		weapons.mayhem.emit(1.0, at, "dep")
	book.advance(61.0)
	weapons.mayhem.emit(1.0, at, "dep")
	_check(not Progress.done("prank", "con_loc_dep"), "dep: 9 then 1 more 61 s later is not a streak")
	for k: int in 9:
		weapons.mayhem.emit(1.0, out, "dep")
	weapons.mayhem.emit(1.0, at, "loa")
	_check(not Progress.done("prank", "con_loc_dep"), "dep: knockouts outside Vinhomes and other causes do not count")
	for k: int in 8:   # with the one at 61 s: 9, not yet
		weapons.mayhem.emit(1.0, at, "dep")
	_check(not Progress.done("prank", "con_loc_dep"), "dep: 9 inside 60 s are not enough")
	weapons.mayhem.emit(1.0, at, "dep")
	_check(Progress.done("prank", "con_loc_dep"), "dep: 10 dép knockouts inside 60 s in Vinhomes tick the line")
	var fled: int = 0
	for v: Variant in ps:
		if (v as Pedestrian).state == Pedestrian.State.FLEE:
			fled += 1
	_check(fled == 4, "dep: the crowd scatters (%d of 4)" % fled)
	_check(_said("Dép bay kìa!"), "dep: someone shouts it")
	var stunned: bool = false
	for k: int in 20:
		book.advance(0.1)
		stunned = stunned or not tpc.controls_enabled
	_check(stunned, "dep: the aunty's slipper dazes the player")
	_check(book.get_node_or_null("ThrownDep") != null, "dep: her slipper flew")
	for k: int in 12:
		book.advance(0.1)
	_check(tpc.controls_enabled and not tpc.is_knocked_down(), "dep: one second later the player is fine (no knockdown)")


# ---------------------------------------------------------------------------
# cat_duoi: 2 stars seen in Vinhomes, then cleared without a bust
# ---------------------------------------------------------------------------
func _cat() -> void:
	print("  cat_duoi")
	var at: Vector3 = tpc.global_position
	wanted.state = "free"
	wanted.stars_changed.emit(1)
	wanted.cleared.emit()
	_check(not Progress.done("prank", "cat_duoi"), "cat: one star then cleared is not enough")
	wanted.stars_changed.emit(2)
	wanted.busted.emit("guard")
	wanted.cleared.emit()
	_check(not Progress.done("prank", "cat_duoi"), "cat: a bust in between does not count")
	tpc.teleport(at + Vector3(3000.0, 0.0, 0.0), 0.0)
	wanted.stars_changed.emit(2)
	tpc.teleport(at, 0.0)
	wanted.cleared.emit()
	_check(not Progress.done("prank", "cat_duoi"), "cat: two stars outside Vinhomes do not count")
	wanted.stars_changed.emit(1)
	wanted.stars_changed.emit(2)
	wanted.stars_changed.emit(1)
	wanted.cleared.emit()
	_check(Progress.done("prank", "cat_duoi"), "cat: 2 stars in Vinhomes then cleared tick the line")
	_check(String(book.cards[-1]["headline"]) == "CẮT ĐUÔI THÀNH CÔNG", "cat: the card says CẮT ĐUÔI THÀNH CÔNG")
	_check(_said(PrankReactions.LOST_LINE), "cat: the radio says they lost him")


# ---------------------------------------------------------------------------
# tam_ho_boi: on foot inside a Vinhomes pool (one star)
# ---------------------------------------------------------------------------
func _pool() -> void:
	print("  tam_ho_boi")
	var det: PrankDetectors.TamHoBoi = book.detector("tam_ho_boi") as PrankDetectors.TamHoBoi
	_check(det != null and det.polys.size() > 0, "pool: the Vinhomes pools are known (%d)" % (det.polys.size() if det else 0))
	if det == null or det.polys.is_empty():
		return
	var inside: Vector3 = Vector3.INF
	for poly: PackedVector2Array in det.polys:
		var c := Vector2.ZERO
		for v: Vector2 in poly:
			c += v
		c /= float(poly.size())
		if Geometry2D.is_point_in_polygon(c, poly):
			inside = Vector3(c.x, 0.05, c.y)
			break
	_check(inside != Vector3.INF, "pool: a point inside a pool")
	if inside == Vector3.INF:
		return
	wanted.heat = 0.0
	wanted.stars = 0
	wanted.state = "free"
	var bk: StubRoam.FakeBike = _ride(inside)
	book.tick_detectors()
	_check(not Progress.done("prank", "tam_ho_boi"), "pool: riding the bike through does not count")
	roam.mounted = false
	tpc.teleport(inside + Vector3(0.0, 6.0, 0.0), 0.0)
	book.tick_detectors()
	_check(not Progress.done("prank", "tam_ho_boi"), "pool: 6 m above it does not count")
	tpc.teleport(inside + Vector3(40.0, 0.0, 0.0) if not det.in_pool(inside + Vector3(40.0, 0.0, 0.0)) else inside + Vector3(0.0, 0.0, 400.0), 0.0)
	book.tick_detectors()
	_check(not Progress.done("prank", "tam_ho_boi"), "pool: next to the pool does not count")
	tpc.teleport(inside, 0.0)
	book.tick_detectors()
	_check(Progress.done("prank", "tam_ho_boi"), "pool: on foot in a Vinhomes pool ticks the line")
	_check(wanted.stars == 1, "pool: one star (%d)" % wanted.stars)
	_check(_said("Hồ bơi đóng cửa rồi em ơi!"), "pool: the guard calls out")
	var s0: int = det.splashes
	tpc.global_position = inside + Vector3(0.5, 0.0, 0.0) if det.in_pool(inside + Vector3(0.5, 0.0, 0.0)) else inside - Vector3(0.5, 0.0, 0.0)
	book.tick_detectors()
	book.tick_detectors()
	_check(det.splashes == s0 + 1, "pool: a splash at each step, none standing still (%d -> %d)" % [s0, det.splashes])
	bk.global_position = Vector3(0.0, -50.0, 0.0)
	wanted.heat = 0.0
	wanted.stars = 0


# ---------------------------------------------------------------------------
# bam_het_tang: [E] at the lift opens the panel; 30 floors inside 6 s
# ---------------------------------------------------------------------------
func _lift() -> void:
	print("  bam_het_tang")
	var det: PrankDetectors.BamHetTang = book.detector("bam_het_tang") as PrankDetectors.BamHetTang
	var at: Vector3 = BE6Site.lift(roam)
	_check(book.get_node_or_null("LiftCallPanel") != null, "lift: the call panel stands at the lift")
	tpc.teleport(at + Vector3(1.0, 0.0, 0.0), 0.0)
	var b: Dictionary = Interact.best(tpc.global_position, false, roam)
	_check(String(b.get("label", "")) == "Bấm thang máy", "lift: [E] offers Bấm thang máy (%s)" % str(b.get("label", "")))
	_check(Interact.best(tpc.global_position, true, roam).is_empty(), "lift: not from the bike")
	_check(Interact.best(at + Vector3(4.0, 0.0, 0.0), false, roam).is_empty(), "lift: not from 4 m away")
	_check(Interact.press(tpc.global_position, false, roam), "lift: [E] takes the key")
	var panel: LiftPanel = det.panel
	_check(panel != null and panel.is_open() and not tpc.controls_enabled, "lift: the panel opens and the player stands still")
	_check(Interact.best(tpc.global_position, false, roam).is_empty(), "lift: no [E] prompt while it is open")
	for i: int in 29:
		panel.press_floor(i)
		panel.advance(0.1)
	_check(panel.lit_count() == 29 and panel.running, "lift: 29 lit, the clock runs")
	panel.advance(3.5)
	_check(panel.lit_count() == 0 and not panel.running and not Progress.done("prank", "bam_het_tang"), "lift: 29 lit then the time is up: the lights go off")
	_check(not panel.press_floor(40) and not panel.press_floor(-1), "lift: no floor 41 or 0")
	panel.press_floor(0)
	_check(not panel.press_floor(0), "lift: a lit floor stays lit")
	for k: int in 29:
		panel.move_cursor(0)
		panel.advance(0.15)
		panel.press_floor(panel.cursor)   # the cursor jumps to the next dark floor
	_check(Progress.done("prank", "bam_het_tang"), "lift: 30 floors inside 6 s tick the line (lit %d)" % panel.lit_count())
	panel.advance(1.0)
	_check(not panel.is_open() and tpc.controls_enabled, "lift: the panel closes and the controls come back")
	var n: int = 0
	for a: Node3D in book.actors():
		if String(a.name).contains("Actor_neighbour"):   # duplicates get "@Actor_neighbour@N"
			n += 1
	var names: PackedStringArray = PackedStringArray()
	for a: Node3D in book.actors():
		names.append(String(a.name))
	_check(n == 3, "lift: three neighbours queue (%d: %s)" % [n, str(names)])
	for a: Node3D in book.actors():
		if String(a.name).contains("Actor_neighbour"):
			_check(not BE6Site.in_keep_clear(a.global_position), "lift: %s stands outside the keep-clear circles" % a.name)
	for k: int in 14:
		book.advance(0.1)
	_check(_said("Đứa nào bấm hết tầng"), "lift: a neighbour complains")
	_check(wanted.stars == 0, "lift: no star without an officer in sight")
	Interact.press(tpc.global_position, false, roam)
	_check(panel.is_open(), "lift: it can be played again after the line is done")
	panel.close()
	_check(tpc.controls_enabled, "lift: closing gives the controls back")
	# modal: the open panel eats every key press and the middle button, not the left button
	Interact.press(tpc.global_position, false, roam)
	var eaten: bool = true
	for kc: Key in [KEY_F, KEY_P, KEY_B, KEY_G, KEY_V, KEY_M]:
		var ev := InputEventKey.new()
		ev.physical_keycode = kc
		ev.pressed = true
		eaten = eaten and panel.eats(ev)
	var mid := InputEventMouseButton.new()
	mid.button_index = MOUSE_BUTTON_MIDDLE
	mid.pressed = true
	var left := InputEventMouseButton.new()
	left.button_index = MOUSE_BUTTON_LEFT
	left.pressed = true
	_check(eaten and panel.eats(mid) and not panel.eats(left), "lift: open, it eats [F] [P] [B] [G] [V] [M] and the middle button, not the left")
	_check(book.modal_open(), "lift: the book reports the modal panel (the prank wheel stays shut)")
	# a mission starts: the panel closes and leaves the controls to the mission
	roam.mission = true
	panel.advance(0.05)
	_check(not panel.is_open() and not tpc.controls_enabled, "lift: a mission closes it and the controls stay with the mission")
	roam.mission = false
	tpc.controls_enabled = true
	Interact.press(tpc.global_position, false, roam)
	tpc.controls_enabled = true                        # something else gave them back meanwhile
	panel.close()
	_check(tpc.controls_enabled and not panel.eats(mid), "lift: closed, nothing eaten, the controls as they were")


# ---------------------------------------------------------------------------
# bam_chuong: ring three different intercoms within 90 s and be gone when they open
# ---------------------------------------------------------------------------
func _bell() -> void:
	print("  bam_chuong")
	var det: PrankDetectors.BamChuong = book.detector("bam_chuong") as PrankDetectors.BamChuong
	var ics: Array[Vector3] = BE6Site.intercoms(roam)
	_check(ics.size() == 3 and book.get_node_or_null("Intercom_2") != null, "bell: three intercom posts")
	# close by: the resident opens to the player's face, it does not count
	tpc.teleport(ics[0] + Vector3(1.0, 0.0, 0.0), 0.0)
	_check(String(Interact.best(tpc.global_position, false, roam).get("label", "")) == "Bấm chuông", "bell: [E] offers Bấm chuông")
	_check(Interact.press(tpc.global_position, false, roam), "bell: [E] rings")
	_check(Interact.best(tpc.global_position, false, roam).is_empty(), "bell: no second ring while the bell is pending")
	for k: int in 36:
		book.advance(0.1)
	_check(_said("Bấm chuông chi vậy con?") and det.doors_counted() == 0, "bell: still there: the resident asks why, no count")
	# ring and run: counts
	_ring_and_run(0, ics)
	_check(det.doors_counted() == 1, "bell: rang and gone 20 m: one door")
	for k: int in 16:
		book.advance(0.1)
	_check(_said("Ai đó?!"), "bell: the resident looks both ways: Ai đó?!")
	book.advance(91.0)
	_ring_and_run(1, ics)
	_ring_and_run(2, ics)
	_check(det.doors_counted() == 2 and not Progress.done("prank", "bam_chuong"), "bell: a door 91 s ago is out of the window")
	_ring_and_run(1, ics)
	_check(not Progress.done("prank", "bam_chuong"), "bell: the same door twice is still two doors")
	_ring_and_run(0, ics)
	_check(Progress.done("prank", "bam_chuong"), "bell: three different doors within 90 s tick the line")
	var res: Node3D = null
	for a: Node3D in book.actors():
		if a.find_child("Broom", true, false) != null:
			res = a
	_check(res != null, "bell: the third resident has a broom")
	if res:
		var d0: float = MischiefBook.flat(res.global_position, tpc.global_position)
		for k: int in 40:
			book.advance(0.1)
		var d1: float = MischiefBook.flat(res.global_position, tpc.global_position) if is_instance_valid(res) else -1.0
		_check(d1 >= 0.0 and d1 < d0 - 3.0, "bell: he chases the player (%.1f -> %.1f m)" % [d0, d1])


## Rings intercom k from beside it, runs 20 m off, waits for the door to open.
func _ring_and_run(k: int, ics: Array[Vector3]) -> void:
	tpc.teleport(ics[k] + Vector3(1.0, 0.0, 0.0), 0.0)
	Interact.press(tpc.global_position, false, roam)
	tpc.teleport(ics[k] + Vector3(20.0, 0.0, 0.0), 0.0)
	for i: int in 36:
		book.advance(0.1)


# ---------------------------------------------------------------------------
func _finish() -> void:
	if book and is_instance_valid(book):
		book.free()
	for p: Variant in peds:
		if is_instance_valid(p):
			(p as Node).free()
	if weapons and is_instance_valid(weapons):
		if weapons.sonic:
			weapons.sonic.free()
		weapons.free()
	if emotes and is_instance_valid(emotes):
		emotes.free()
	if wanted and is_instance_valid(wanted):
		wanted.free()
	if roam and is_instance_valid(roam):
		roam.free()
	Progress.reset_for_test()
	Progress.path = Progress.PATH
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS: test_mischief")
		quit(0)
	else:
		print("FAIL: test_mischief (%d)" % fails.size())
		for f: String in fails:
			print("  - ", f)
		quit(1)


# ---------------------------------------------------------------------------
# a cinematic or a mission starts: the jokes leave the scene
# ---------------------------------------------------------------------------
func _cut() -> void:
	print("  scene cut")
	var p: Vector3 = tpc.global_position
	book.spawn_actor("guard", p + Vector3(3.0, 0.0, 0.0), p, 15.0)
	book.say(p + Vector3(0.0, 2.0, 0.0), "Một", 3.0)
	var fired: Array = [false]
	book.later(1.0, func() -> void: fired[0] = true)
	var cuts: Array = [0]
	book.scene_cut.connect(func() -> void: cuts[0] += 1)
	book.tick_detectors()
	_check(book.actors().size() == 1 and cuts[0] == 0, "cut: nothing goes while free")
	roam.cine_player = Node.new()
	book.tick_detectors()
	book.tick_detectors()
	_check(book.actors().is_empty() and book.bubbles_shown() == 0 and cuts[0] == 1, "cut: a cinematic clears actors and bubbles once (%d actors, %d cuts)" % [book.actors().size(), cuts[0]])
	book.advance(1.5)
	_check(not fired[0], "cut: a pending line does not run into the cinematic")
	(roam.cine_player as Node).free()
	roam.cine_player = null
	book.tick_detectors()                            # free again
	roam.mission = true
	book.tick_detectors()
	_check(cuts[0] == 2, "cut: a story mission is a cut too")
	roam.mission = false


# ---------------------------------------------------------------------------
# the emote shop on the Sổ tay page: 200 Cóc Vàng each, never below zero, never twice
# ---------------------------------------------------------------------------
func _shop() -> void:
	print("  emote shop")
	var sm: Node = get_root().get_node("StageManager")
	var w_before: int = int(sm.get("wallet"))
	sm.set("wallet", 199)
	_check(not NotebookPage.buy("emote.ngu_gat", 200, "Ngủ gật") and Progress.wallet() == 199 and not Progress.has("emote.ngu_gat"),
		"shop: 199 CV is short, the wallet stays (%d)" % Progress.wallet())
	_check(NotebookPage.note == NotebookPage.T_SHORT, "shop: the page says the wallet is short")
	NotebookPage.note = ""
	sm.set("wallet", 200)
	_check(NotebookPage.buy("emote.ngu_gat", 200, "Ngủ gật") and Progress.wallet() == 0 and Progress.has("emote.ngu_gat"),
		"shop: 200 CV buys Ngủ gật, the wallet goes to 0 (%d)" % Progress.wallet())
	sm.set("wallet", 500)
	_check(not NotebookPage.buy("emote.ngu_gat", 200, "Ngủ gật") and Progress.wallet() == 500, "shop: a second buy is refused, nothing spent")
	sm.set("wallet", 0)
	_check(not NotebookPage.buy("emote.vay_goi", 200, "Vẫy gọi") and Progress.wallet() == 0, "shop: at 0 nothing goes below zero")
	sm.set("wallet", 500)
	var ls0: String = Progress.load_state
	Progress.load_state = "locked"                   # a profile that may not be written: an unlock would not be kept
	_check(not NotebookPage.buy("emote.vay_goi", 200, "Vẫy gọi") and Progress.wallet() == 500 and not Progress.has("emote.vay_goi")
		and NotebookPage.note == NotebookPage.T_NOSAVE, "shop: an unsaved profile sells nothing, spends nothing")
	Progress.load_state = ls0
	NotebookPage.note = ""
	var ew := EmoteWheel.new()
	ew.refresh_slots()
	var slot: int = -1
	for i: int in EmoteDirector.EMOTES.size():
		if String(EmoteDirector.EMOTES[i]["id"]) == "ngu_gat":
			slot = i
	_check(slot >= 0 and ew.is_enabled(slot), "shop: the bought emote lights up on the wheel")
	ew.free()
	sm.set("wallet", w_before)
	# a pay that was not saved (pay_once 0): the card has no "+0 Cóc Vàng"
	var left: String = ""
	for pr: Dictionary in MischiefBook.PRANKS:
		if not Progress.done("prank", String(pr["id"])) and MischiefBook.page_open(String(pr["page"])):   # a closed page ticks nothing
			left = String(pr["id"])
	_check(left != "", "card: a line is left for the no-pay check")
	if left != "":
		Progress._data().set_value("paid", "prank." + left, "done")   # as if paid before: pay_once gives 0
		_check(book.tick_off(left) and int(book.log_ticks[-1]["paid"]) == 0, "card: the line ticks, nothing paid")
		var title: String = String(book.cards[-1]["title"])
		_check(title == MischiefBook.T_CARD_NOPAY % String(book.prank(left)["title"]) and not title.contains("+0"),
			"card: no '+0 Cóc Vàng' after an unpaid tick (%s)" % title)
	# the tiptoe slowdown: restored on wake, but a ped the pool recycled (a new walk speed) keeps its new one
	var tp: Array = _peds(tpc.global_position + Vector3(40.0, 0.0, 0.0), 2, 3.0, 900)
	for q: Variant in tp:
		var ped: Pedestrian = q
		ped.walk_speed = 1.2
		ped.set_meta(EmoteEffects.META_SLOW, [1.2, 1.2 * EmoteEffects.TIPTOE_K])
		ped.walk_speed = 1.2 * EmoteEffects.TIPTOE_K
	(tp[1] as Pedestrian).walk_speed = 1.6           # recycled while slowed
	EmoteEffects.wake(book)
	_check(is_equal_approx((tp[0] as Pedestrian).walk_speed, 1.2) and is_equal_approx((tp[1] as Pedestrian).walk_speed, 1.6)
		and not (tp[0] as Pedestrian).has_meta(EmoteEffects.META_SLOW) and not (tp[1] as Pedestrian).has_meta(EmoteEffects.META_SLOW),
		"tiptoe: the slowed ped walks at 1.2 again, the recycled one keeps 1.6 (%.2f, %.2f)"
		% [(tp[0] as Pedestrian).walk_speed, (tp[1] as Pedestrian).walk_speed])
