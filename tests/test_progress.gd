# File: res://tests/test_progress.gd
# Headless test of Progress (Wave 8 step 0, spec 2.1): the guard (the real user://profile.cfg is memory only in a
# headless run: nothing is read or written), unlocks / levels / ticks / stats / equipment on a temp file and after a
# reload, levels only grow and are clamped to their maximum, an edited file with junk values does not crash and reads as
# "not there", stats wait for their 10 s slot and flush, earn / spend go through StageManager's wallet and count
# cv_earned / cv_spent, the "+N Cóc Vàng" toast queue, pay_once pays the difference once, the first load seeds [paid]
# from the old ranks and pays the catch-up once (not again on the next load, not on a damaged file), a newer file is
# left alone, the bus signals, the completion ledger and the Uy tín titles.
# Run:  bash tools/gdtest.sh tests/test_progress.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")

var fails: Array[String] = []
var sm: Node
var wallet0: int = 0
var unlocks0: String = ""
var got_unlocked: Array = []
var got_marked: Array = []


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_progress")
	call_deferred("_run")


func _run() -> void:
	sm = root.get_node_or_null("StageManager")
	wallet0 = int(sm.get("wallet")) if sm else 0
	unlocks0 = StoryChapters.unlocks_path
	_guard()
	_basics()
	_edited()
	_stats_and_money()
	_pay_once()
	_seeding()
	_write_failure()
	_unreadable_unlocks()
	_stat_signals()
	_newer_file()
	_ledger()
	_finish()


func _finish() -> void:
	Progress.path = Progress.PATH
	Progress.reset_for_test()
	StoryChapters.unlocks_path = unlocks0
	if sm:
		sm.set("wallet", wallet0)
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS: PROGRESS (guard, registry, edited file, stats, money, pay_once, seeding, ledger)")
		quit(0)
	else:
		print("FAILED: %d issues" % fails.size())
		quit(1)


func _guard() -> void:
	Progress.reset_for_test()
	Progress.path = Progress.PATH
	_check(Progress.guarded(), "headless: the real profile.cfg is guarded")
	_check(Progress.unlock("test.guard") and Progress.has("test.guard"), "guarded: works in memory")
	_check(Progress.load_state == "memory", "guarded: load state memory (%s)" % Progress.load_state)
	Progress.mark("prank", "x")
	Progress.add_stat("km_ridden", 1.0)
	Progress.flush()
	_check(not FileAccess.file_exists(Progress.PATH) and not FileAccess.file_exists(Progress.PATH + ".tmp"), "guarded: nothing written to user://profile.cfg")
	Progress.reset_for_test()


func _basics() -> void:
	Progress.reset_for_test()
	Progress.path = TmpUser.file("profile_basic.cfg")
	StoryChapters.unlocks_path = TmpUser.file("unlocks_empty.cfg")   # nothing old: no catch-up
	var b: Node = Progress.bus()
	b.connect("unlocked", func(id: String) -> void: got_unlocked.append(id))
	b.connect("marked", func(g: String, id: String) -> void: got_marked.append([g, id]))
	_check(not Progress.has("toy.banana"), "nothing owned at start")
	_check(Progress.unlock("toy.banana"), "unlock: true when new")
	_check(not Progress.unlock("toy.banana"), "unlock: false the second time")
	_check(Progress.unlock("outfit.pijama", true), "silent unlock")
	_check(got_unlocked == ["toy.banana"], "bus: unlocked fires once, not for a silent unlock (%s)" % str(got_unlocked))
	_check(FileAccess.file_exists(Progress.path), "unlock saves at once")
	Progress.set_level("class.vovinam", 2)
	Progress.set_level("class.vovinam", 1)
	_check(Progress.level("class.vovinam") == 2, "a level only grows")
	Progress.set_max_level("bike.po", 3)
	Progress.set_level("bike.po", 9)
	_check(Progress.level("bike.po") == 3, "set_level is clamped to the maximum")
	_check(Progress.mark("prank", "lift") and not Progress.mark("prank", "lift") and Progress.mark("prank", "chuong"), "mark: true when new")
	_check(Progress.count("prank") == 2 and Progress.done("prank", "lift") and not Progress.done("prank", "x"), "count / done")
	_check(got_marked.size() == 2, "bus: marked twice (%s)" % str(got_marked))
	Progress.equip("outfit", "outfit.pijama")
	_check(Progress.equipped("outfit") == "outfit.pijama" and Progress.equipped("hat") == "", "equip / equipped")
	Progress.reload_file()
	_check(Progress.has("toy.banana") and Progress.has("outfit.pijama") and Progress.level("class.vovinam") == 2, "after a reload: unlocks and levels")
	_check(Progress.count("prank") == 2 and Progress.equipped("outfit") == "outfit.pijama", "after a reload: ticks and equipment")
	_check(Progress.unlocked("toy.") == PackedStringArray(["toy.banana"]), "unlocked(prefix)")
	var r: Dictionary = SaveFile.read(Progress.path)
	_check(r["cfg"] != null and int((r["cfg"] as ConfigFile).get_value("meta", "version", 0)) == Progress.VERSION, "the file has [meta] version")


func _edited() -> void:
	Progress.reset_for_test()
	var p: String = TmpUser.file("profile_edited.cfg")
	var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
	f.store_string("[meta]\nversion=1\nseeded=true\n[unlock]\ntoy.banana=\"yes\"\nreal.one=true\nzzz.unknown=true\n[level]\nbike.po=99\nbike.lop=\"abc\"\nclass.x=-4\n[done]\nprank=\"oops\"\ncard=[\"c1\", 3, \"c2\"]\n[stat]\nkm_ridden=\"far\"\n[equip]\noutfit=12\n[paid]\nstory.d1=5\n")
	f.close()
	Progress.path = p
	Progress.set_max_level("bike.po", 3)
	_check(Progress.has("real.one") and Progress.has("zzz.unknown") and not Progress.has("toy.banana"), "edited: a non-bool unlock reads as not owned, unknown ids kept")
	_check(Progress.level("bike.po") == 3 and Progress.level("bike.lop") == 0 and Progress.level("class.x") == 0, "edited: levels clamped, junk reads 0")
	_check(Progress.count("prank") == 0 and Progress.count("card") == 2, "edited: a junk group reads empty, strings of an array kept")
	_check(Progress.stat("km_ridden") == 0.0 and Progress.equipped("outfit") == "" and Progress.paid("story.d1") == "", "edited: junk stat / equip / paid read empty")
	_check(Progress.load_state == "ok", "edited: a plain hand-written file loads (%s)" % Progress.load_state)
	Progress.unlock("toy.new")
	Progress.reload_file()
	_check(Progress.has("toy.new") and Progress.has("zzz.unknown"), "edited: a write keeps the unknown ids")


func _stats_and_money() -> void:
	Progress.reset_for_test()
	Progress.path = TmpUser.file("profile_stats.cfg")
	Progress.has("load")                          # the first load writes the seeded file
	Progress._stat_saved_ms = Time.get_ticks_msec() - 11000   # as if the last save was 11 s ago
	Progress.add_stat("km_ridden", 1.5)          # the slot is open: saved at once
	Progress.add_stat("km_ridden", 2.0)          # inside the 10 s slot: waits
	_check(is_equal_approx(Progress.stat("km_ridden"), 3.5), "add_stat sums")
	var on_disk: float = float((SaveFile.read(Progress.path)["cfg"] as ConfigFile).get_value("stat", "km_ridden", 0.0))
	_check(is_equal_approx(on_disk, 1.5), "add_stat saves at most once every 10 s (disk %.1f)" % on_disk)
	Progress.flush()
	on_disk = float((SaveFile.read(Progress.path)["cfg"] as ConfigFile).get_value("stat", "km_ridden", 0.0))
	_check(is_equal_approx(on_disk, 3.5), "flush writes the waiting stats (disk %.1f)" % on_disk)
	Progress.max_stat("best_chain", 7.0)
	Progress.max_stat("best_chain", 4.0)
	_check(Progress.stat("best_chain") == 7.0, "max_stat keeps the larger")
	if not _check(sm != null, "StageManager autoload"):
		return
	sm.set("wallet", 100)
	Progress.take_toasts()
	Progress.earn(50, "đua vòng")
	_check(int(sm.get("wallet")) == 150 and Progress.wallet() == 150, "earn pays into StageManager's wallet")
	_check(Progress.stat("cv_earned") == 50.0, "earn counts cv_earned")
	var t: PackedStringArray = Progress.take_toasts()
	_check(t == PackedStringArray(["+50 Cóc Vàng · đua vòng"]), "earn queues the toast (%s)" % str(t))
	_check(Progress.take_toasts().is_empty(), "a toast is handed out once")
	Progress.earn(0, "x")
	_check(int(sm.get("wallet")) == 150 and Progress.take_toasts().is_empty(), "earn 0 does nothing")
	_check(not Progress.spend(500, "xe") and int(sm.get("wallet")) == 150 and Progress.stat("cv_spent") == 0.0, "spend refuses when short")
	_check(Progress.spend(40, "bánh mì") and int(sm.get("wallet")) == 110 and Progress.stat("cv_spent") == 40.0, "spend takes and counts cv_spent")
	for s: String in [Progress.toast_text(25, "thẻ"), Progress.T_CATCHUP % 180, Progress.toast_text(5, "")]:
		_check(_plain(s), "toast text is plain (%s)" % s)


func _pay_once() -> void:
	Progress.reset_for_test()
	Progress.path = TmpUser.file("profile_pay.cfg")
	if sm == null:
		return
	sm.set("wallet", 0)
	var table: Dictionary = {"C": 40, "B": 70, "A": 110, "S": 160}
	_check(Progress.pay_once("story.d1_brawl", "C", table) == 40, "pay_once: first rank pays its amount")
	_check(Progress.pay_once("story.d1_brawl", "C", table) == 0, "pay_once: the same rank pays nothing")
	_check(Progress.pay_once("story.d1_brawl", "B", table) == 30, "pay_once: a better rank pays the difference")
	_check(Progress.pay_once("story.d1_brawl", "C", table) == 0 and Progress.paid("story.d1_brawl") == "B", "pay_once: a worse rank pays nothing, the paid rank stays")
	_check(Progress.pay_once("story.d1_brawl", "X", table) == 0, "pay_once: an unknown rank pays nothing")
	_check(int(sm.get("wallet")) == 70, "pay_once: the wallet holds 40 + 30 (%d)" % int(sm.get("wallet")))
	Progress.reload_file()
	_check(Progress.pay_once("story.d1_brawl", "B", table) == 0, "pay_once: remembered after a reload")


func _seeding() -> void:
	if sm == null:
		return
	var ranked: Array = StoryRank.MISSIONS.keys()
	var u: String = TmpUser.file("unlocks_old.cfg")
	var c := ConfigFile.new()
	c.set_value("ranks", String(ranked[0]), "A")
	c.set_value("ranks", String(ranked[1]), "S")
	c.set_value("ranks", "d0_not_ranked_beat", "B")
	c.set_value("side", "dua_vong", {"rank": "B", "time": 50.0, "runs": 2})
	c.save(u)
	StoryChapters.unlocks_path = u
	Progress.reset_for_test()
	Progress.path = TmpUser.file("profile_seed.cfg")
	sm.set("wallet", 10)
	_check(Progress.load_now() == "missing", "load_now does the first load")
	var want: int = 2 * Progress.CATCHUP_MISSION + Progress.CATCHUP_SIDE
	_check(Progress.load_state == "missing" and Progress.last_catchup == want, "first load: catch-up of %d (%d, %s)" % [want, Progress.last_catchup, Progress.load_state])
	_check(int(sm.get("wallet")) == 10 + want, "the catch-up is in the wallet")
	var t: PackedStringArray = Progress.take_toasts()
	_check(t.size() == 1 and t[0] == Progress.T_CATCHUP % want, "one catch-up toast (%s)" % str(t))
	_check(Progress.paid("story." + String(ranked[0])) == "A" and Progress.paid("story." + String(ranked[1])) == "S" and Progress.paid("side.dua_vong") == "B", "[paid] seeded from the old ranks")
	_check(Progress.paid("story.d0_not_ranked_beat") == "", "an unranked beat is not seeded")
	_check(Progress.pay_once("story." + String(ranked[1]), "S", {"C": 40, "B": 70, "A": 110, "S": 160}) == 0, "a seeded mission does not pay again")
	Progress.reload_file()
	_check(Progress.load_now() == "ok", "load_now on the next launch reads the file")
	_check(Progress.last_catchup == 0 and int(sm.get("wallet")) == 10 + want, "the catch-up is paid once (not on the next load)")
	# a damaged file with no backup: re-seeded, no second catch-up
	var p: String = TmpUser.file("profile_broken.cfg")
	var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
	f.store_string("; fptu-save 1\n[unlock\nbroken")
	f.close()
	Progress.reset_for_test()
	Progress.path = p
	Progress.has("anything")
	_check(Progress.load_state == "corrupt" and Progress.last_catchup == 0 and int(sm.get("wallet")) == 10 + want, "a damaged file is re-seeded without a catch-up (%s)" % Progress.load_state)
	_check(Progress.paid("side.dua_vong") == "B", "the re-seed fills [paid]")
	StoryChapters.unlocks_path = unlocks0


## The unlock file of an old player: two ranked missions, one unranked beat, one side record (catch-up 180).
func _old_unlocks(name: String) -> String:
	var ranked: Array = StoryRank.MISSIONS.keys()
	var u: String = TmpUser.file(name)
	var c := ConfigFile.new()
	c.set_value("ranks", String(ranked[0]), "A")
	c.set_value("ranks", String(ranked[1]), "S")
	c.set_value("ranks", "d0_not_ranked_beat", "B")
	c.set_value("side", "dua_vong", {"rank": "B", "time": 50.0, "runs": 2})
	c.save(u)
	return u


## Fix round S1: no money moves unless the file that remembers it was written.
func _write_failure() -> void:
	if sm == null:
		return
	var want: int = 2 * Progress.CATCHUP_MISSION + Progress.CATCHUP_SIDE
	StoryChapters.unlocks_path = _old_unlocks("unlocks_s1.cfg")
	Progress.reset_for_test()
	Progress.path = TmpUser.root_dir().path_join("no_such_folder").path_join("profile.cfg")   # every write fails
	sm.set("wallet", 10)
	Progress.take_toasts()
	_check(Progress.load_now() == "unsaved", "a seed that cannot be written: memory only (%s)" % Progress.load_state)
	_check(Progress.last_catchup == 0 and int(sm.get("wallet")) == 10 and Progress.take_toasts().is_empty(), "a seed that cannot be written pays no catch-up")
	_check(not FileAccess.file_exists(Progress.path), "nothing was written")
	_check(Progress.pay_once("story.x", "C", {"C": 40}) == 0 and int(sm.get("wallet")) == 10, "unsaved: pay_once pays nothing")
	Progress.reset_for_test()   # the next launch, with a folder that works
	Progress.path = TmpUser.file("profile_s1.cfg")
	_check(Progress.load_now() == "missing" and Progress.last_catchup == want and int(sm.get("wallet")) == 10 + want, "the next launch seeds and pays the catch-up once")
	Progress.take_toasts()
	var table: Dictionary = {"C": 40, "B": 70, "A": 110, "S": 160}
	sm.set("wallet", 0)
	Progress.fail_writes = true
	_check(Progress.pay_once("story.y", "B", table) == 0 and Progress.paid("story.y") == "" and int(sm.get("wallet")) == 0, "a failed write: pay_once pays nothing and keeps no [paid] line")
	Progress.fail_writes = false
	_check(Progress.pay_once("story.y", "B", table) == 70 and int(sm.get("wallet")) == 70, "the write works again: paid")
	Progress.fail_writes = true
	_check(Progress.pay_once("story.y", "S", table) == 0 and Progress.paid("story.y") == "B" and int(sm.get("wallet")) == 70, "a failed write: the old [paid] rank is put back")
	Progress.fail_writes = false
	Progress.reload_file()
	_check(Progress.paid("story.y") == "B", "on disk: the rank that was paid")
	Progress.reset_for_test()   # the guard's memory-only run pays in memory (headless sims)
	Progress.path = Progress.PATH
	_check(Progress.pay_once("story.z", "C", table) == 40 and int(sm.get("wallet")) == 110, "guarded memory run: pay_once works in memory")
	StoryChapters.unlocks_path = unlocks0


## Fix round S2: an unlock file that cannot be read is not seeded from; the next launch seeds.
func _unreadable_unlocks() -> void:
	if sm == null:
		return
	var u: String = TmpUser.file("unlocks_s2.cfg")
	var f: FileAccess = FileAccess.open(u, FileAccess.WRITE)
	f.store_string("; fptu-save 1\n[ranks]\nd1_brawl=\"S\"\n")   # cut: no last line, no backup
	f.close()
	StoryChapters.unlocks_path = u
	Progress.reset_for_test()
	Progress.path = TmpUser.file("profile_s2.cfg")
	sm.set("wallet", 5)
	Progress.take_toasts()
	_check(Progress.load_now() == "locked", "a damaged unlock file: not seeded, memory only (%s)" % Progress.load_state)
	_check(Progress.last_catchup == 0 and int(sm.get("wallet")) == 5 and Progress.take_toasts().is_empty(), "no catch-up from a damaged unlock file")
	Progress.unlock("toy.x")
	_check(not FileAccess.file_exists(Progress.path), "locked: no profile written (the next launch seeds)")
	StoryChapters.unlocks_path = _old_unlocks("unlocks_s2_ok.cfg")
	Progress.reset_for_test()
	Progress.path = TmpUser.file("profile_s2.cfg")
	var want: int = 2 * Progress.CATCHUP_MISSION + Progress.CATCHUP_SIDE
	_check(Progress.load_now() == "missing" and Progress.last_catchup == want and int(sm.get("wallet")) == 5 + want, "readable again: the next launch seeds and pays")
	Progress.take_toasts()
	StoryChapters.unlocks_path = unlocks0


## Fix round S8: stats do not move the Perks cache key or fire `changed` on every bump.
func _stat_signals() -> void:
	Progress.reset_for_test()
	Progress.path = TmpUser.file("profile_s8.cfg")
	Progress.load_now()
	var got: Array = [0]
	var cb: Callable = func() -> void: got[0] = int(got[0]) + 1
	Progress.bus().connect("changed", cb)
	var ur: int = Progress.unlock_revision
	Progress._stat_saved_ms = Time.get_ticks_msec()   # inside the 10 s slot
	for i: int in 100:
		Progress.add_stat("km_ridden", 0.01)
	_check(Progress.unlock_revision == ur, "stats leave unlock_revision alone")
	_check(int(got[0]) == 0, "no changed signal per stat bump (%d)" % int(got[0]))
	Progress.flush()
	_check(int(got[0]) == 1, "one changed signal when the stats are written (%d)" % int(got[0]))
	Progress.unlock("perk.z")
	_check(Progress.unlock_revision == ur + 1, "an unlock moves unlock_revision")
	Progress.bus().disconnect("changed", cb)


func _newer_file() -> void:
	Progress.reset_for_test()
	var p: String = TmpUser.file("profile_newer.cfg")
	var c := ConfigFile.new()
	c.set_value("meta", "version", Progress.VERSION + 1)
	c.set_value("unlock", "future.thing", true)
	SaveFile.write(c, p)
	var before: String = FileAccess.get_file_as_string(p)
	Progress.path = p
	Progress.unlock("toy.banana")
	_check(Progress.load_state.begins_with("version:"), "a newer file is refused (%s)" % Progress.load_state)
	_check(FileAccess.get_file_as_string(p) == before, "a newer file is never written over")


func _ledger() -> void:
	Progress.reset_for_test()
	Progress.path = TmpUser.file("profile_ledger.cfg")
	var c0: Dictionary = Progress.completion()
	_check(int(c0["pct"]) == 0 and String(c0["title"]) == "Tân sinh viên" and (c0["groups"] as Array).is_empty(), "nothing registered: 0 %")
	Progress.register_group("prank", "Sổ tay nghịch ngợm", 8, 40)
	Progress.register_group("story", "Nhiệm vụ cốt truyện", 2, 10, func() -> int: return 2)
	for i: int in 3:
		Progress.mark("prank", "p%d" % i)
	var c1: Dictionary = Progress.completion()
	var g: Array = c1["groups"]
	_check(g.size() == 2 and String(g[0]["id"]) == "story" and String(g[1]["id"]) == "prank", "groups in order (%s)" % str(g))
	_check(int(g[0]["done"]) == 2 and int(g[1]["done"]) == 3 and int(g[1]["total"]) == 8, "count_fn and count")
	_check(int(c1["pct"]) == 50 and String(c1["title"]) == "Trùm BE6", "5 of 10 = 50 %% Trùm BE6 (%d %s)" % [int(c1["pct"]), String(c1["title"])])
	Progress.register_group("prank", "Sổ tay nghịch ngợm", 24, 40)   # a later slice raises the total
	_check(int(Progress.completion()["pct"]) == 19, "a larger total changes the denominator (%d)" % int(Progress.completion()["pct"]))
	Progress.register_group("story", "Nhiệm vụ cốt truyện", 2, 10, func() -> int: return 9)
	_check(int(Progress.completion()["groups"][0]["done"]) == 2, "done is clamped to the total")
	var cases: Array = [[0, "Tân sinh viên"], [9, "Tân sinh viên"], [10, "Sinh viên chăm ngoan (trên giấy)"], [25, "Dân chơi khu phố"],
		[49, "Dân chơi khu phố"], [50, "Trùm BE6"], [75, "Đại ca Thủ Đức"], [99, "Đại ca Thủ Đức"], [100, "Huyền thoại Cóc Vàng"]]
	for cs: Array in cases:
		_check(Progress.title_for(int(cs[0])) == String(cs[1]), "title at %d %%" % int(cs[0]))
	for row: Array in Progress.TITLES:
		_check(_plain(String(row[1])), "title plain (%s)" % String(row[1]))
	var ids: PackedStringArray = PackedStringArray()
	for i: int in 24:
		ids.append("q%d" % i)
	for id: String in ids:
		Progress.mark("prank", id)
	Progress.register_group("story", "Nhiệm vụ cốt truyện", 2, 10, func() -> int: return 2)
	_check(int(Progress.completion()["pct"]) == 100, "everything done: 100 %%")


## No emoji, no decorative symbols, no ellipsis character: letters (Vietnamese included), digits, plain punctuation and
## the middle dot the UI uses as a separator.
func _plain(s: String) -> bool:
	for i: int in s.length():
		var u: int = s.unicode_at(i)
		if u >= 0x2000 and not (u >= 0x1E00 and u <= 0x1EFF):
			return false
	return true
