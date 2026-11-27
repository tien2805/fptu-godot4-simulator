# File: res://tests/test_mischief_campus.gd
# Headless test of the notebook's campus page and the page locks (Wave 10 stream mischief2, spec 9.3 "Trang campus";
# plan docs/superpowers/plans/2026-11-26-w10-mischief2.md T3). On the stand-in roam (tests/support/mischief_roam.gd) at
# the real campus coordinates (its campus_xf): each detector fires from its real signal, [E] or 2 Hz rule and not from
# a near miss of it; a locked page ticks nothing; xin_via's hold is released by the next stage result, a slot or a day.
# Progress points at a TmpUser file; everything is removed on every exit path.
# Run:  bash tools/gdtest.sh tests/test_mischief_campus.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const StubRoam: Script = preload("res://tests/support/mischief_roam.gd")
const MW: Script = preload("res://tests/support/mayhem_world.gd")
const WATCHDOG_FRAMES: int = 4000
const BE6_IDS: Array[String] = ["loa_phuong", "coi_nua_dem", "siuuu_sanh"]
const STREET_IDS: Array[String] = ["vo_chuoi", "ket_xe", "sau_rieng"]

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
var emotes: EmoteDirector
var wanted: WantedDirector
var traffic: RoamTraffic
var fbike: StubRoam.FakeBike
var story_stub: Node = null
var story_dir: Node = null
var wait_frames: int = 0


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_mischief_campus")
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"]]:
		if not root.has_node(pair[0]):
			var n: Node = (load(pair[1]) as Script).new()
			n.name = pair[0]
			root.add_child(n)
	story_dir = root.get_node_or_null("StoryDirector")
	if story_dir == null:                             # a stand-in with the two signals the xin_via watcher reads
		var gd := GDScript.new()
		gd.source_code = "extends Node
signal slot_spent(day: int, use: String)
signal day_changed(day: int)
var day: int = 0
var active: bool = false
"
		gd.reload()
		story_stub = gd.new()
		story_stub.name = "StoryDirector"
		root.add_child(story_stub)
		story_dir = story_stub
	sections = [_rows, _locks, _xin_via, _xin_via_release, _xin_via_rules, _pond, _ngu_gat, _thay_oi, _drum, _photobomb, _khong_dat_xe, _lu, _lu_locked]


func _process(_d: float) -> bool:
	frames += 1
	if frames > WATCHDOG_FRAMES:
		fails.append("watchdog (step %d)" % step)
		_finish()
		return true
	if frames < 3:
		return false
	if wait_frames > 0:
		wait_frames -= 1
		return false
	if step == 0:
		_world()
		step = 1
		return false
	var i: int = step - 1
	if i >= sections.size():
		_finish()
		return true
	if not (sections[i] as Callable).get_method().ends_with("_release"):
		_fresh()
	(sections[i] as Callable).call()
	step += 1
	return false


func _world() -> void:
	floor_body = MW.floor_box(root, 6000.0)
	floor_body.global_position = Vector3(2500.0, -0.5, 0.0)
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
	roam.player = tpc
	fbike = StubRoam.FakeBike.new()
	fbike.name = "Bike"
	roam.add_child(fbike)
	roam.bike = fbike
	weapons = WeaponDirector.new()
	roam.weapons = weapons
	emotes = EmoteDirector.new()
	roam.emotes = emotes
	wanted = WantedDirector.new()
	roam.wanted = wanted
	traffic = RoamTraffic.new()
	roam.traffic = traffic


## A fresh book and profile, with the street and campus pages open (3 BE6 and 3 street lines marked) unless `open` is
## false.
func _fresh(open: bool = true) -> void:
	if book and is_instance_valid(book):
		book.get_parent().remove_child(book)
		book.free()
	Progress.reset_for_test()
	n_profile += 1
	Progress.path = TmpUser.file("profile_campus_%d.cfg" % n_profile)
	CampusDetectors.release_via()
	roam.mission = false
	roam.cine_player = null
	roam.mounted = false
	roam.blocked = false
	roam.tod_preset = "morning"
	if roam.has_meta(&"in_room"):
		roam.remove_meta(&"in_room")
	emotes.active = false
	emotes.emote_id = ""
	wanted.heat = 0.0
	wanted.stars = 0
	fbike.current_speed_ms = 0.0
	tpc.teleport(Vector3(2600.0, 0.0, 200.0), 0.0)
	fbike.global_position = tpc.global_position
	if open:
		for id: String in BE6_IDS + STREET_IDS:
			Progress.mark("prank", id)
	book = MischiefBook.attach(roam) as MischiefBook
	book.manual = true
	roam.add_child(book)


func _ticks(n: int) -> void:
	for k: int in n:
		book.advance(MischiefBook.TICK_S)


func _steps(secs: float, dt: float = 0.05) -> void:
	for k: int in int(ceil(secs / dt)):
		book.advance(dt)


func _done(id: String) -> bool:
	return Progress.done("prank", id)


func _at(local: Vector3) -> Vector3:
	return CampusDetectors.world(book, local)


func _symbols(text: String) -> String:
	var bad: String = ""
	for i: int in range(text.length()):
		var c: int = text.unicode_at(i)
		if c >= 0x1F000 or (c >= 0x2600 and c <= 0x27BF) or (c >= 0x2B00 and c <= 0x2BFF) or (c >= 0x2300 and c <= 0x23FF) \
				or c == 0x2423 or c == 0xFE0F or c == 0x2026:
			bad += char(c)
	return bad


# ---------------------------------------------------------------------------
func _rows() -> void:
	print("  rows")
	var campus: Array[Dictionary] = MischiefBook.page_pranks("campus")
	var pay: int = 0
	var bad: String = ""
	for p: Dictionary in campus:
		pay += int(p["pay"])
		bad += _symbols(String(p["title"])) + _symbols(String(p["line"]))
		_check(book.detector(String(p["id"])) != null, "a detector for %s" % String(p["id"]))
	_check(campus.size() == 8 and pay == 780, "the campus page: 8 lines, 780 CV (%d, %d)" % [campus.size(), pay])
	_check(MischiefBook.PRANKS.size() == 24, "24 lines in the notebook (%d)" % MischiefBook.PRANKS.size())
	var total: int = 0
	for p: Dictionary in MischiefBook.PRANKS:
		total += int(p["pay"])
	_check(total == 2460, "830 + 850 + 780 = 2460 CV (%d)" % total)
	_check(bad == "", "no emoji in the campus lines: %s" % bad)


## The street page opens after 3 BE6 lines, the campus page after 6 in total; a line of a closed page ticks nothing.
func _locks() -> void:
	print("  locks")
	_fresh(false)
	_check(not MischiefBook.page_open("street") and not MischiefBook.page_open("campus"), "a new profile: street and campus closed")
	_check(not book.tick_off("vo_chuoi") and not _done("vo_chuoi"), "a street line on a closed page ticks nothing")
	_check(not book.tick_off("xin_via") and not _done("xin_via"), "a campus line on a closed page ticks nothing")
	Progress.mark("prank", BE6_IDS[0])
	Progress.mark("prank", BE6_IDS[1])
	_check(not MischiefBook.page_open("street"), "two BE6 lines: street still closed")
	Progress.mark("prank", BE6_IDS[2])
	_check(MischiefBook.page_open("street") and not MischiefBook.page_open("campus"), "three BE6 lines: street open, campus closed")
	_check(book.tick_off("vo_chuoi"), "an open street page ticks its lines")
	Progress.mark("prank", STREET_IDS[1])
	_check(not MischiefBook.page_open("campus") and not book.tick_off("xin_via"), "five lines: campus still closed")
	Progress.mark("prank", STREET_IDS[2])
	_check(MischiefBook.page_open("campus") and book.tick_off("xin_via"), "six lines: the campus page opens and ticks")


## Cúi chào within 4 m of the toad: the line, the ting and the glint, and the hold of one free miss.
func _xin_via() -> void:
	print("  xin_via")
	var d: CampusDetectors.XinVia = book.detector("xin_via")
	var toad: Vector3 = d.toad()
	_check(toad.distance_to(_at(CampusDetectors.toad_local())) < 0.01, "xin_via: the toad of the courtyard plan")
	tpc.teleport(toad + Vector3(5.5, 0.0, 0.0), 0.0)
	emotes.started.emit("cui_chao")
	_check(not _done("xin_via") and not CampusDetectors.via_held(), "xin_via: 5.5 m from the toad is too far")
	tpc.teleport(toad + Vector3(3.0, 0.0, 0.0), 0.0)
	emotes.started.emit("bo_tay")
	_check(not _done("xin_via"), "xin_via: another emote is not a bow")
	emotes.started.emit("cui_chao")
	_check(_done("xin_via") and CampusDetectors.via_held(), "xin_via: a bow at the toad: done, the hold is on")
	var was: bool = Perks.enabled
	Perks.enabled = true
	_check(is_equal_approx(Perks.add("class_free_miss"), 1.0), "xin_via: one free miss (%.1f)" % Perks.add("class_free_miss"))
	Perks.enabled = was
	var glints: int = 0
	for a: Variant in book.actors():
		if String((a as Node).name).contains("ToadGlint"):
			glints += 1
	_check(glints == 2, "xin_via: a glint in each eye (%d)" % glints)
	wait_frames = 2                                   # the watcher is added to /root deferred


## The watcher releases the hold on the next stage result, on a slot spent and on a new day.
func _xin_via_release() -> void:
	print("  xin_via (release)")
	var w: Node = root.get_node("StageManager").get_node_or_null("XinViaWatch")
	if not _check(w is CampusDetectors.XinViaWatch, "xin_via: a watcher under /root/StageManager"):
		return
	var watch: CampusDetectors.XinViaWatch = w
	watch.poll()
	_check(CampusDetectors.via_held(), "xin_via: no result yet, still held")
	var sm: Node = root.get_node("StageManager")
	var bs: Dictionary = sm.get("best_stats")
	bs[999] = {"plays": 1}
	watch.poll()
	_check(not CampusDetectors.via_held(), "xin_via: a stage result releases it")
	bs.erase(999)
	# a slot and a day, through StoryDirector (the autoload, or the stand-in of _initialize)
	for sig: String in ["slot_spent", "day_changed"]:
		var nw := CampusDetectors.XinViaWatch.new()
		Perks.hold(CampusDetectors.XIN_VIA, {"class_free_miss": 1.0})
		root.get_node("StageManager").add_child(nw)
		if sig == "slot_spent":
			story_dir.emit_signal(sig, 1, "class")
		else:
			story_dir.emit_signal(sig, 2)
		_check(not CampusDetectors.via_held(), "xin_via: StoryDirector.%s releases it" % sig)
		_check(nw.is_queued_for_deletion(), "xin_via: the watcher leaves after %s" % sig)


## Only the bow that ticks the line holds (never on a locked page, never twice); with Linh's perk the total stays 1;
## a load or a new story (StoryDirector's day or active changed without a signal) releases it.
func _xin_via_rules() -> void:
	print("  xin_via (rules)")
	_fresh(false)
	var d: CampusDetectors.XinVia = book.detector("xin_via")
	tpc.teleport(d.toad() + Vector3(3.0, 0.0, 0.0), 0.0)
	emotes.started.emit("cui_chao")
	_check(not CampusDetectors.via_held() and not _done("xin_via"), "xin_via: a bow on a locked campus page holds nothing")
	for id: String in BE6_IDS + STREET_IDS:
		Progress.mark("prank", id)
	Progress.unlock("ally.linh_1", true)
	emotes.started.emit("cui_chao")
	_check(_done("xin_via") and CampusDetectors.via_held(), "xin_via: the bow that ticks the line holds")
	var was: bool = Perks.enabled
	Perks.enabled = true
	_check(is_equal_approx(Perks.add("class_free_miss"), 1.0), "xin_via + Linh: 1 free miss in all, the max (%.1f)" % Perks.add("class_free_miss"))
	_check(StageShell.free_misses() == 1, "xin_via + Linh: StageShell.free_misses() 1 (%d)" % StageShell.free_misses())
	CampusDetectors.release_via()
	_check(is_equal_approx(Perks.add("class_free_miss"), 1.0), "Linh alone: 1")
	Perks.enabled = was
	emotes.started.emit("cui_chao")
	_check(not CampusDetectors.via_held(), "xin_via: a later bow (the line done) holds nothing")
	for what: String in ["day", "active"]:
		Perks.hold(CampusDetectors.XIN_VIA, {"class_free_miss": 1.0})
		var nw := CampusDetectors.XinViaWatch.new()
		nw.remember(self)
		root.get_node("StageManager").add_child(nw)
		var keep: Variant = story_dir.get(what)
		story_dir.set(what, int(keep) + 3 if what == "day" else not bool(keep))
		nw.poll()
		_check(not CampusDetectors.via_held(), "xin_via: StoryDirector.%s changed with no signal (a load, a new story): released" % what)
		story_dir.set(what, keep)
		nw.free()


## On foot in the lotus pond: one star; riding through or standing at the rim does not.
func _pond() -> void:
	print("  tam_ho_sen")
	var d: CampusDetectors.TamHoSen = book.detector("tam_ho_sen")
	var c: Vector3 = d.pond()
	tpc.teleport(c + Vector3(8.5, 0.0, 0.0), 0.0)
	_ticks(2)
	_check(not _done("tam_ho_sen"), "tam_ho_sen: at the rim, 8.5 m out, is not in")
	roam.mounted = true
	fbike.global_position = c
	_ticks(2)
	_check(not _done("tam_ho_sen"), "tam_ho_sen: riding is not wading")
	roam.mounted = false
	tpc.teleport(c + Vector3(2.0, 0.0, 1.0), 0.0)
	_ticks(1)
	_check(_done("tam_ho_sen") and wanted.stars >= 1, "tam_ho_sen: wading in: done, one star (%d)" % wanted.stars)


## Ngủ gật in the canteen: only the seconds behind cô Tư's back count; when she looks he is caught.
func _ngu_gat() -> void:
	print("  ngu_gat")
	var d: CampusDetectors.NguGat = book.detector("ngu_gat")
	tpc.teleport(d.canteen() + Vector3(0.0, 0.0, 2.0), 0.0)
	_ticks(1)
	if not _check(is_instance_valid(d.lady), "ngu_gat: cô Tư stands in the canteen"):
		return
	emotes.active = true
	emotes.emote_id = "ngu_gat"
	d._set_phase("back")
	d.phase_end = book.clock + 100.0
	_ticks(30)
	_check(not _done("ngu_gat") and d.slept >= 14.9, "ngu_gat: 15 s behind her back is not 20 (%.1f)" % d.slept)
	d.phase = "look"
	d.phase_end = book.clock + 100.0
	_ticks(1)
	_check(d.caught == 1 and d.slept == 0.0 and not _done("ngu_gat"), "ngu_gat: she looks: caught, the count starts again")
	d._set_phase("tell")
	d.phase_end = book.clock + 100.0
	_ticks(39)
	_check(not _done("ngu_gat"), "ngu_gat: 19.5 s (the head tell counts as her back)")
	_ticks(1)
	_check(_done("ngu_gat"), "ngu_gat: 20 s unseen: done")
	# her own cycle turns her round within 8.2 s
	_fresh()
	d = book.detector("ngu_gat")
	tpc.teleport(d.canteen(), 0.0)
	_ticks(1)
	var seen_look: bool = false
	for k: int in 17:
		_ticks(1)
		seen_look = seen_look or d.looking()
	_check(seen_look, "ngu_gat: within 8.5 s she turns to look")
	emotes.active = false
	# a cut hides her on its first frame and keeps her (no rebuild after it)
	var lady: Node3D = d.lady
	var cine := Node.new()
	roam.cine_player = cine
	book.advance(0.01)
	_check(is_instance_valid(lady) and not d.shown() and lady.process_mode == Node.PROCESS_MODE_DISABLED, "ngu_gat: a cut hides her on its first frame, stopped")
	roam.cine_player = null
	cine.free()
	_ticks(1)
	_check(d.lady == lady and d.shown(), "ngu_gat: after the cut the same cô Tư is back")


## On campus with Mr.T after him, then lost him with two stars: done; one star, or Mr.T never there, is not.
func _thay_oi() -> void:
	print("  thay_oi")
	var d: CampusDetectors.ThayOi = book.detector("thay_oi")
	tpc.teleport(_at(CampusDetectors.pond_local()) + Vector3(0.0, 0.0, 10.0), 0.0)
	wanted.escaped.emit(2)
	_check(not _done("thay_oi"), "thay_oi: no Mr.T, no line")
	var o := Officer.new()
	o.role = "mr_t"
	wanted._officers.append(o)
	_ticks(1)
	_check(d.seen, "thay_oi: Mr.T after him on campus")
	wanted.escaped.emit(1)
	_check(not _done("thay_oi"), "thay_oi: one star is not two")
	_ticks(1)
	wanted.escaped.emit(2)
	_check(_done("thay_oi"), "thay_oi: lost Mr.T at two stars: done")
	wanted._officers.clear()
	o.free()


## [E] three times at the bronze drum within 8 s.
func _drum() -> void:
	print("  trong_truong")
	var d: CampusDetectors.TrongTruong = book.detector("trong_truong")
	tpc.teleport(d.drum() + Vector3(2.2, 0.0, 0.0), 0.0)
	_check(String(Interact.best(tpc.global_position, false, roam).get("label", "")) == d.LABEL, "trong_truong: [E] Đánh trống at the drum")
	Interact.press(tpc.global_position, false, roam)
	Interact.press(tpc.global_position, false, roam)
	_steps(9.0, 0.25)
	Interact.press(tpc.global_position, false, roam)
	_check(not _done("trong_truong"), "trong_truong: three hits over 9 s are not a roll")
	Interact.press(tpc.global_position, false, roam)
	Interact.press(tpc.global_position, false, roam)
	_check(_done("trong_truong"), "trong_truong: three hits within 8 s: done")


## By day the class stands in formation within 120 m; Siuuu within 6 m of it.
func _photobomb() -> void:
	print("  photobomb")
	var d: CampusDetectors.Photobomb = book.detector("photobomb")
	var c: Vector3 = d.centre()
	tpc.teleport(c + Vector3(0.0, 0.0, 130.0), 0.0)
	_ticks(1)
	_check(d.squad == null, "photobomb: nobody at 130 m")
	tpc.teleport(c + Vector3(0.0, 0.0, 60.0), 0.0)
	var t_build: int = Time.get_ticks_usec()
	_ticks(1)
	var worst_us: int = Time.get_ticks_usec() - t_build
	_check(is_instance_valid(d.squad) and d.builds == 1 and d.peers.size() == 1, "photobomb: one rig on the first tick (%d)" % d.builds)
	tpc.teleport(c + Vector3(1.0, 0.0, 2.0), 0.0)
	emotes.started.emit("siuuu")
	_check(not _done("photobomb"), "photobomb: Siuuu before the class is complete is not it")
	for k: int in 7:
		var tk: int = Time.get_ticks_usec()
		_ticks(1)
		worst_us = maxi(worst_us, Time.get_ticks_usec() - tk)
	_check(d.builds == 8 and not d.complete(), "photobomb: one rig per tick (%d after 8 ticks)" % d.builds)
	_ticks(1)
	if not _check(d.complete() and d.builds == 9 and is_instance_valid(d.master), "photobomb: eight peers and the master in formation after 9 ticks"):
		return
	# review S5: the squad's cost, reported (not gated): the worst build tick, and per frame its animation mixers
	var mixers: Array[Node] = d.squad.find_children("*", "AnimationMixer", true, false)
	var frames_n: int = 300
	var t_mix: int = Time.get_ticks_usec()
	for f: int in frames_n:
		for mx: Node in mixers:
			(mx as AnimationMixer).advance(1.0 / 60.0)
	var mix_us: float = float(Time.get_ticks_usec() - t_mix) / float(frames_n)
	print("  photobomb squad: worst build tick %d us (one rig), %d mixers %.1f us per frame (headless CPU)" % [worst_us, mixers.size(), mix_us])
	var first: Node3D = d.peers[0]
	var cine := Node.new()
	roam.cine_player = cine
	book.advance(0.01)
	_check(not d.shown() and d.squad.process_mode == Node.PROCESS_MODE_DISABLED, "photobomb: a cut hides the class on its first frame, stopped")
	emotes.started.emit("siuuu")
	_check(not _done("photobomb"), "photobomb: Siuuu while the class is hidden is not it")
	roam.cine_player = null
	cine.free()
	_ticks(1)
	_check(d.shown() and d.builds == 9 and d.peers[0] == first, "photobomb: after the cut the same rigs are back (%d builds)" % d.builds)
	tpc.teleport(c + Vector3(9.0, 0.0, 0.0), 0.0)
	emotes.started.emit("siuuu")
	_check(not _done("photobomb"), "photobomb: Siuuu 9 m off is not in the formation")
	tpc.teleport(c + Vector3(1.0, 0.0, 2.0), 0.0)
	emotes.started.emit("siuuu")
	_check(_done("photobomb"), "photobomb: Siuuu in the formation: done")
	roam.tod_preset = "night"
	_ticks(1)
	_check(not d.shown(), "photobomb: the class goes home at night")
	roam.tod_preset = "morning"
	tpc.teleport(c + Vector3(0.0, 0.0, 300.0), 0.0)
	_ticks(1)
	tpc.teleport(c + Vector3(0.0, 0.0, 60.0), 0.0)
	_ticks(1)
	_check(d.shown() and d.builds == 9, "photobomb: back by day with the same rigs (%d builds)" % d.builds)


## Gate to gate on the bike, never under 40 km/h.
func _khong_dat_xe() -> void:
	print("  khong_dat_xe")
	var d: CampusDetectors.KhongDatXe = book.detector("khong_dat_xe")
	var g: Array[Vector3] = d.gates()
	_check(g[0].distance_to(Vector3(16.1, 0.0, 99.5)) < 1.0, "khong_dat_xe: the main gate (%s)" % str(g[0]))
	roam.mounted = true
	var stars0: int = wanted.stars
	fbike.current_speed_ms = 50.0 / 3.6
	fbike.global_position = g[0] + Vector3(0.0, 0.0, 5.0)
	_ticks(1)
	fbike.global_position = g[0].lerp(g[1], 0.5)
	fbike.current_speed_ms = 30.0 / 3.6
	_ticks(1)
	fbike.current_speed_ms = 50.0 / 3.6
	fbike.global_position = g[1]
	_ticks(1)
	_check(not _done("khong_dat_xe"), "khong_dat_xe: under 40 km/h midway is not it")
	fbike.global_position = g[1] + Vector3(5.0, 0.0, 0.0)
	_ticks(1)
	fbike.global_position = g[0].lerp(g[1], 0.5)
	_ticks(1)
	fbike.global_position = g[0]
	_ticks(1)
	_check(_done("khong_dat_xe"), "khong_dat_xe: west gate to main gate at 50 km/h: done")
	_check(wanted.stars == stars0, "khong_dat_xe: no star of its own")
	roam.mounted = false


## [E] feeds Lu a cá viên (15 CV); his next head-butt on campus: done.
func _lu() -> void:
	print("  ban_cua_lu")
	var d: CampusDetectors.BanCuaLu = book.detector("ban_cua_lu")
	var pw := Node.new()
	pw.name = "PrankWheel"
	roam.add_child(pw)
	var ap := AllyPowers.new()
	ap.name = "AllyPowers"
	ap.manual = true
	ap.roam = roam
	pw.add_child(ap)
	var p: Vector3 = _at(CampusDetectors.pond_local()) + Vector3(0.0, 0.0, 12.0)
	tpc.teleport(p, 0.0)
	_check(d.lu() == null and String(Interact.best(tpc.global_position, false, roam).get("label", "")) == "", "ban_cua_lu: no Lu, no [E]")
	ap.lu = StoryShiba.new()
	roam.add_child(ap.lu)
	ap.lu.global_position = p + Vector3(1.0, 0.0, 0.0)
	ap.butts = 1
	_ticks(1)
	_check(not _done("ban_cua_lu"), "ban_cua_lu: a head-butt before the cá viên does not count")
	var sm: Node = root.get_node("StageManager")
	sm.set("wallet", 40)
	_check(String(Interact.best(tpc.global_position, false, roam).get("label", "")) == CampusDetectors.T_FEED % d.PRICE, "ban_cua_lu: [E] Cho Lu ăn cá viên")
	_check(Interact.press(tpc.global_position, false, roam) and d.fed() and int(sm.get("wallet")) == 25, "ban_cua_lu: fed, 15 CV spent")
	ap.butts = 2
	_ticks(1)
	_check(_done("ban_cua_lu"), "ban_cua_lu: Lu head-butts a pursuer on campus: done")
	ap.lu.free()
	ap.lu = null
	pw.free()


## Review S6: on a closed campus page Lu offers no [E] and the 15 CV are never charged.
func _lu_locked() -> void:
	print("  ban_cua_lu (closed page)")
	_fresh(false)
	var d: CampusDetectors.BanCuaLu = book.detector("ban_cua_lu")
	var pw := Node.new()
	pw.name = "PrankWheel"
	roam.add_child(pw)
	var ap := AllyPowers.new()
	ap.name = "AllyPowers"
	ap.manual = true
	ap.roam = roam
	pw.add_child(ap)
	var p: Vector3 = _at(CampusDetectors.pond_local()) + Vector3(0.0, 0.0, 12.0)
	tpc.teleport(p, 0.0)
	ap.lu = StoryShiba.new()
	roam.add_child(ap.lu)
	ap.lu.global_position = p + Vector3(1.0, 0.0, 0.0)
	_ticks(1)
	var sm: Node = root.get_node("StageManager")
	sm.set("wallet", 40)
	_check(d.lu() == ap.lu and String(Interact.best(tpc.global_position, false, roam).get("label", "")) != CampusDetectors.T_FEED % d.PRICE, "ban_cua_lu: a closed page offers no [E]")
	_check(not d.feed() and not d.fed() and int(sm.get("wallet")) == 40, "ban_cua_lu: a closed page charges nothing")
	ap.lu.free()
	ap.lu = null
	pw.free()


# ---------------------------------------------------------------------------
func _finish() -> void:
	if book and is_instance_valid(book):
		book.free()
	for o: Variant in [weapons, emotes, wanted, traffic]:
		if is_instance_valid(o):
			(o as Node).free()
	if roam and is_instance_valid(roam):
		roam.free()
	var w: Node = root.get_node("StageManager").get_node_or_null("XinViaWatch")
	if w:
		w.free()
	if story_stub and is_instance_valid(story_stub):
		story_stub.free()
	CampusDetectors.release_via()
	Progress.reset_for_test()
	Progress.path = Progress.PATH
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS: test_mischief_campus")
		quit(0)
	else:
		print("FAIL: test_mischief_campus (%d)" % fails.size())
		for f: String in fails:
			print("  - ", f)
		quit(1)
