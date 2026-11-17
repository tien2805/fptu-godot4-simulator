# File: res://tests/test_save_safety.gd
# Headless test of how saves are written and read (plan 2026-11-17-w7-system.md, task 6), with deliberately broken files:
#   - SaveFile.write: temp file then rename, the previous good file kept as .bak, no temp file left; a damaged current
#     file never replaces a good backup;
#   - SaveFile.read: a garbage file and a file cut in half are read from the backup, put back, and the damaged file is
#     kept aside (never deleted); a damaged file with no backup gives "corrupt" and is kept; the temp file of an
#     interrupted write is finished; a deleted file is not brought back from its backup; a file of another version is
#     kept aside and not replaced; repair = false touches nothing; headless without headless_full keeps no .bak;
#   - the story save: a damaged save comes back from its backup with a Vietnamese notice naming the kept file; with no
#     backup, and with a save of another version, there is no save but there is a notice and a kept file;
#   - progress.cfg (records and the wallet) and settings.cfg recover the same way;
#   - rewinds: every rewind and restore drops a dated copy; a second rewind does not overwrite the backup of the real
#     progress; a restore brings the real progress back;
#   - the main menu shows the notice once, with TIẾP TỤC for a recovered save and without it for a lost one.
# Every file is a temp file outside user://. The "ConfigFile parse error" lines in the log are the broken files (expected).
# Run:  bash tools/gdtest.sh tests/test_save_safety.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const P: Dictionary = {"female": true, "name": "Lan", "variant": 1, "hair_style": "bob", "hair_color": 1, "skin": 2}

var fails: Array[String] = []
var sd: Node
var sm: Node
var fx: Node


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_save_safety")
	call_deferred("_run")


func _write(path: String, text: String) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _text(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


## Cuts the file in half (a write that was interrupted).
func _truncate(path: String) -> void:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes.slice(0, bytes.size() / 2))
	f.close()


func _cfg(n: int) -> ConfigFile:
	var c := ConfigFile.new()
	c.set_value("a", "n", n)
	c.set_value("a", "text", "một hai ba %d" % n)
	return c


## Files in dir whose name starts with prefix.
func _files(dir: String, prefix: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var d: DirAccess = DirAccess.open(dir)
	if d:
		for f: String in d.get_files():
			if f.begins_with(prefix):
				out.append(f)
	return out


func _rm(path: String) -> void:
	DirAccess.remove_absolute(path)


func _walk_to(id: String) -> void:
	var n: int = 0
	while String(sd.get("step")) != id and n < 120:
		sd.call("complete_step", String(sd.get("step")))
		n += 1


func _run() -> void:
	sd = root.get_node_or_null("StoryDirector")
	sm = root.get_node_or_null("StageManager")
	fx = root.get_node_or_null("GameFX")
	if not _check(sd != null and sm != null and fx != null, "autoloads"):
		quit(1)
		return
	var dir: String = TmpUser.dir("save_safety").trim_suffix("/")

	# ------------------------------------------------------------------ headless default: no backup files beside temp saves
	var plain: String = dir + "/plain.cfg"
	_check(not SaveFile.full(), "headless: backups and repairs are off by default")
	SaveFile.write(_cfg(1), plain)
	SaveFile.write(_cfg(2), plain)
	_check(int(SaveFile.read(plain)["cfg"].get_value("a", "n")) == 2 and not FileAccess.file_exists(plain + ".bak") and not FileAccess.file_exists(plain + ".tmp"),
		"headless default: the file is written through a temp file and no .bak or .tmp stays")
	SaveFile.headless_full = true

	# ------------------------------------------------------------------ SaveFile.write
	var path: String = dir + "/file.cfg"
	_check(SaveFile.write(_cfg(1), path) == OK and FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".bak"), "first write: the file, no backup yet")
	_check(SaveFile.write(_cfg(2), path) == OK and not FileAccess.file_exists(path + ".tmp"), "second write: no temp file left")
	var r: Dictionary = SaveFile.read(path)
	_check(String(r["state"]) == "ok" and int(r["cfg"].get_value("a", "n")) == 2, "read: the newest write")
	var bak := ConfigFile.new()
	_check(bak.load(path + ".bak") == OK and int(bak.get_value("a", "n")) == 1, "the previous file is the backup")

	# ------------------------------------------------------------------ garbage in the file: read from the backup, file put back, damaged copy kept
	_write(path, "\u0000\u0001 this is not a config file [[[ = = \n\"unterminated")
	var garbage: String = _text(path)
	r = SaveFile.read(path)
	_check(String(r["state"]) == "recovered" and r["cfg"] != null and int(r["cfg"].get_value("a", "n")) == 1, "garbage: recovered from the backup (state %s)" % String(r["state"]))
	var kept: String = String(r["kept"])
	_check(kept != "" and kept.get_file().begins_with("file.cfg.corrupt_") and _text(kept) == garbage, "garbage: the damaged file is kept aside, byte for byte (%s)" % kept.get_file())
	var again := ConfigFile.new()
	_check(again.load(path) == OK and int(again.get_value("a", "n")) == 1, "garbage: the file itself is good again")
	_check(String(SaveFile.read(path)["state"]) == "ok", "garbage: the next read is clean")

	# ------------------------------------------------------------------ a file cut in half (an interrupted write)
	SaveFile.write(_cfg(3), path)
	SaveFile.write(_cfg(4), path)   # backup = 3
	var big := ConfigFile.new()
	big.set_value("story", "data", "\"" + "x".repeat(400) + "\"")
	big.set_value("story", "more", ["a", "b", "c", "d"])
	SaveFile.write(big, path)   # backup = 4
	_truncate(path)
	r = SaveFile.read(path)
	_check(String(r["state"]) == "recovered" and int(r["cfg"].get_value("a", "n")) == 4 and String(r["kept"]) != "", "cut in half: recovered from the backup (state %s)" % String(r["state"]))
	# the checksum catches what ConfigFile.load lets through: a cut that still parses, one changed character
	var whole: String = SaveFile.encode(_cfg(9))
	_check(SaveFile.decode(whole) != null and whole.begins_with(SaveFile.HEAD) and int(SaveFile.decode(whole).get_value("a", "n")) == 9, "a complete file decodes")
	_check(SaveFile.decode(whole.substr(0, whole.find("text="))) == null, "a file cut at a line end (it still parses as a config) is damaged")
	_check(SaveFile.decode(whole.replace("n=9", "n=8")) == null, "one changed character is damaged")
	_check(SaveFile.decode("") == null and SaveFile.decode("\n\n") == null and SaveFile.decode("broken ][") == null, "an empty file and garbage are damaged")
	var old := ConfigFile.new()
	_check(old.parse(whole) == OK and int(old.get_value("a", "n")) == 9 and old.get_sections().size() == 1, "an older build reads the new file unchanged (the two extra lines are comments)")
	_check(SaveFile.decode(_cfg(3).encode_to_text()) != null, "a file from before Wave 7 (no checksum) is accepted")

	# ------------------------------------------------------------------ a damaged file never replaces a good backup
	_write(path, "][ broken")
	SaveFile.write(_cfg(5), path)
	_check(bak.load(path + ".bak") == OK and int(bak.get_value("a", "n")) == 4, "writing over a damaged file keeps the older good backup")
	_check(int(SaveFile.read(path)["cfg"].get_value("a", "n")) == 5, "and the new write is the file")

	# ------------------------------------------------------------------ damaged, no backup: "corrupt", kept, nothing invented
	var lone: String = dir + "/lone.cfg"
	_write(lone, "[half\nkey=")
	r = SaveFile.read(lone)
	_check(String(r["state"]) == "corrupt" and r["cfg"] == null and String(r["kept"]) != "" and FileAccess.file_exists(String(r["kept"])) and not FileAccess.file_exists(lone),
		"damaged without a backup: reported, moved aside, not deleted")
	_check(String(SaveFile.read(lone)["state"]) == "missing", "after that the file counts as missing")

	# ------------------------------------------------------------------ an interrupted write: only the temp file is there
	var cut: String = dir + "/cut.cfg"
	_cfg(7).save(cut + ".tmp")
	r = SaveFile.read(cut)
	_check(String(r["state"]) == "recovered" and int(r["cfg"].get_value("a", "n")) == 7 and FileAccess.file_exists(cut) and not FileAccess.file_exists(cut + ".tmp"),
		"only a temp file: the interrupted write is finished")

	# ------------------------------------------------------------------ a deleted file stays deleted
	_rm(path)
	_check(String(SaveFile.read(path)["state"]) == "missing" and SaveFile.read(path)["cfg"] == null and FileAccess.file_exists(path + ".bak"), "a deleted file is not brought back from its backup")

	# ------------------------------------------------------------------ another version: kept, never replaced by the backup
	var ver: String = dir + "/ver.cfg"
	var judge: Callable = func(c: ConfigFile) -> String: return "ok" if int(c.get_value("a", "n", 0)) < 100 else "version:2"
	SaveFile.write(_cfg(1), ver)
	SaveFile.write(_cfg(2), ver)
	_cfg(200).save(ver)
	r = SaveFile.read(ver, judge)
	_check(String(r["state"]) == "version:2" and r["cfg"] == null and String(r["kept"]).get_file().begins_with("ver.cfg.version2_"), "another version: reported and kept aside (%s, %s)" % [String(r["state"]), String(r["kept"]).get_file()])
	var keptc := ConfigFile.new()
	_check(keptc.load(String(r["kept"])) == OK and int(keptc.get_value("a", "n")) == 200, "another version: the kept file is intact")

	# ------------------------------------------------------------------ repair = false touches nothing
	var ro: String = dir + "/ro.cfg"
	SaveFile.write(_cfg(1), ro)
	SaveFile.write(_cfg(2), ro)
	_write(ro, "broken ][")
	r = SaveFile.read(ro, Callable(), false)
	_check(String(r["state"]) == "recovered" and String(r["kept"]) == "" and _text(ro) == "broken ][" and _files(dir, "ro.cfg.corrupt").is_empty(), "repair = false: the backup is read, no file is moved or rewritten")

	# ------------------------------------------------------------------ the story save
	var save: String = dir + "/story_save.cfg"
	sd.set("save_path", save)
	sd.set("nav_enabled", false)
	StoryChapters.unlocks_path = dir + "/story_unlocks.cfg"
	StoryChapters.chapters_path = dir + "/story_chapters.cfg"
	StoryChapters.backup_path = dir + "/story_before_rewind.cfg"
	StoryChapters.backups_dir = dir + "/story_backups"
	sd.call("new_story", P)
	_walk_to("d1_corridor")           # saves at every beat: the backup is the beat before
	var step_now: String = String(sd.get("step"))
	var good: Dictionary = sd.call("read_save", save)
	_check(String(good.get("step", "")) == step_now and String(sd.call("take_save_notice")) == "", "story: a good save reads back with no notice")
	_check(FileAccess.file_exists(save + ".bak") and not FileAccess.file_exists(save + ".tmp"), "story: the save has a backup and no temp file")
	var bak_step: String = String((sd.call("read_save", save + ".bak") as Dictionary).get("step", ""))
	_truncate(save)
	var back: Dictionary = sd.call("read_save", save)
	_check(not back.is_empty() and String(back.get("step", "")) == bak_step and int(back.get("day", -1)) == 1, "story: a save cut in half comes back from the backup (%s, Day %d)" % [String(back.get("step", "")), int(back.get("day", -1))])
	var note: String = String(sd.get("save_notice"))
	_check(note.contains("Bản lưu cốt truyện bị lỗi") and note.contains("khôi phục") and note.contains("Ngày 1") and note.contains("story_save.cfg.corrupt_"), "story: the notice says what happened, in Vietnamese, and names the kept file: %s" % note.replace("\n", " | "))
	_check(not note.contains("…") and String(sd.call("take_save_notice")) == note and String(sd.get("save_notice")) == "", "story: the notice is taken once")
	_check(bool(sd.call("has_save")) and bool(sd.call("load_game")) and String(sd.get("step")) == bak_step, "story: TIẾP TỤC works on the recovered save")
	sd.call("take_save_notice")
	# both the save and its backup are broken
	_write(save, "not a save at all")
	_write(save + ".bak", "nor this")
	_rm(save + ".tmp")
	var none: Dictionary = sd.call("read_save", save)
	note = String(sd.call("take_save_notice"))
	_check(none.is_empty() and note.contains("không đọc được") and note.contains("File được giữ lại: story_save.cfg.corrupt_"), "story: no backup either: no save, a notice, the file kept (%s)" % note.replace("\n", " | "))
	_check(_files(dir, "story_save.cfg.corrupt_").size() == 2 and not FileAccess.file_exists(save), "story: both damaged saves are still on disk under their kept names")
	_check(not bool(sd.call("has_save")) and String(sd.call("take_save_notice")) == "", "story: afterwards there is simply no save, and no second notice")
	# a save of another version
	var newer := ConfigFile.new()
	newer.set_value("story", "version", 2)
	newer.set_value("story", "data", var_to_str({"step": "d0_wake", "from_the_future": true}))
	newer.save(save)
	none = sd.call("read_save", save)
	note = String(sd.call("take_save_notice"))
	_check(none.is_empty() and note.contains("phiên bản game khác") and note.contains("v2") and note.contains("story_save.cfg.version2_"), "story: another save version: refused, said so, kept (%s)" % note.replace("\n", " | "))
	_check(_files(dir, "story_save.cfg.version2_").size() == 1, "story: the other-version save is kept under its own name")
	# a save with an unknown step is damaged content too
	var odd := ConfigFile.new()
	odd.set_value("story", "version", 1)
	odd.set_value("story", "data", var_to_str({"step": "no_such_beat"}))
	odd.save(save)
	_rm(save + ".bak")
	_check((sd.call("read_save", save) as Dictionary).is_empty() and String(sd.call("take_save_notice")).contains("không đọc được"), "story: an unknown step is a damaged save")

	# ------------------------------------------------------------------ rewinds keep every state
	for f: String in _files(dir, "story_"):
		_rm(dir + "/" + f)
	sd.call("new_story", P)
	_walk_to("d2_morning")
	var real_step: String = String(sd.get("step"))
	_check(real_step == "d2_morning", "rewind: the real progress is at d2_morning")
	_check(StoryChapters.rewind(sd, "d1_corridor"), "rewind 1 to d1_corridor")
	var bdir: String = dir + "/story_backups"
	_check(String((sd.call("read_save", StoryChapters.backup_path) as Dictionary).get("step", "")) == real_step, "rewind 1: the backup holds the real progress")
	_check(_files(bdir, "story_save_").size() == 1 and _files(bdir, "story_save_")[0].contains("d2_morning_rewind"), "rewind 1: a dated copy of the real progress (%s)" % str(_files(bdir, "story_save_")))
	_check(StoryChapters.rewind(sd, "d0_exam"), "rewind 2 to d0_exam (from the already rewound story)")
	_check(String((sd.call("read_save", StoryChapters.backup_path) as Dictionary).get("step", "")) == real_step, "rewind 2: the backup still holds the real progress, not the rewound state")
	_check(_files(bdir, "story_save_").size() == 2, "rewind 2: a second dated copy, the first one untouched (%d files)" % _files(bdir, "story_save_").size())
	_check(String(sd.get("step")) == "d0_exam" and String((sd.call("read_save", save) as Dictionary).get("step", "")) == "d0_exam", "rewind 2: the story is at d0_exam")
	_check(StoryChapters.restore_backup(sd), "restore the progress before the rewind")
	_check(String((sd.call("read_save", save) as Dictionary).get("step", "")) == real_step and String(sd.get("step")) == real_step, "restore: the real progress is back (%s)" % String(sd.get("step")))
	_check(_files(bdir, "story_save_").size() == 3, "restore: the rewound state was kept as a dated copy too")
	for f2: String in _files(bdir, "story_save_"):
		_check(not (sd.call("read_save", bdir + "/" + f2) as Dictionary).is_empty(), "the dated copy %s is a readable save" % f2)
	# a rewind from further along does replace the single backup
	_check(StoryChapters.rewind(sd, "d1_corridor"), "rewind 3")
	_walk_to("d1_choice")
	StoryChapters.rewind(sd, "d0_exam")
	_check(String((sd.call("read_save", StoryChapters.backup_path) as Dictionary).get("step", "")) == real_step, "rewind from an earlier point: the further backup stays")
	_check(StoryChapters.progress_of({"day": 2, "step": "d2_morning"}) > StoryChapters.progress_of({"day": 1, "step": "d1_corridor"}) and StoryChapters.progress_of({"day": 5, "step": "x", "ending": "C"}) > StoryChapters.progress_of({"day": 7, "step": "d7_ending"}) and StoryChapters.progress_of({}) < 0,
		"progress_of orders saves by day and beat, a finished story last")
	# the chapter files recover too
	_check(FileAccess.file_exists(StoryChapters.unlocks_path + ".bak"), "the unlock file has a backup")
	var beats0: int = StoryChapters.unlocked_beats().size()
	_truncate(StoryChapters.unlocks_path)
	_check(StoryChapters.unlocked_beats().size() > 0 and StoryChapters.unlocked_beats().size() >= beats0 - 1 and _files(dir, "story_unlocks.cfg.corrupt_").size() == 1,
		"a damaged unlock file is read from its backup and kept aside (%d beats, was %d)" % [StoryChapters.unlocked_beats().size(), beats0])

	# ------------------------------------------------------------------ progress.cfg (records and the wallet)
	var prog: String = dir + "/progress.cfg"
	sm.set("wallet", 120)
	sm.call("save_progress", prog)
	sm.set("wallet", 150)
	sm.call("save_progress", prog)
	_truncate(prog)
	sm.call("load_progress", prog)
	note = String(sm.call("take_progress_notice"))
	_check(int(sm.get("wallet")) == 120 and note.contains("khôi phục") and note.contains("progress.cfg.corrupt_"), "progress: a damaged file is read from its backup (wallet %d): %s" % [int(sm.get("wallet")), note.replace("\n", " | ")])
	_write(prog, "junk")
	_write(prog + ".bak", "junk")
	sm.call("load_progress", prog)
	note = String(sm.call("take_progress_notice"))
	_check(int(sm.get("wallet")) == 0 and note.contains("không đọc được") and _files(dir, "progress.cfg.corrupt_").size() == 2, "progress: nothing readable: records restart, the files are kept, the player is told")
	sm.call("load_progress", String(sm.get("PROGRESS_PATH")))
	sm.call("take_progress_notice")

	# ------------------------------------------------------------------ settings.cfg
	var settings: String = dir + "/settings.cfg"
	var real_settings: String = String(fx.get("settings_path"))
	fx.set("settings_path", settings)
	fx.call("set_option", "frame_cap", 120)
	fx.call("set_option", "mouse_sens", 1.4)      # backup = cap 120, sensitivity 1.0
	_truncate(settings)
	fx.call("set_option", "frame_cap", 60, false)
	fx.call("load_settings")
	_check(int(fx.get("frame_cap")) == 120 and _files(dir, "settings.cfg.corrupt_").size() == 1, "settings: a damaged file is read from its backup (cap %d) and kept aside" % int(fx.get("frame_cap")))
	fx.set("settings_path", real_settings)
	for name: String in (fx.get("OPTIONS") as Dictionary).keys():
		fx.call("set_option", name, (fx.get("OPTIONS") as Dictionary)[name][2], false)

	# ------------------------------------------------------------------ the main menu tells the player
	for f3: String in _files(dir, "story_save"):
		_rm(dir + "/" + f3)
	sd.call("new_story", P)
	_walk_to("d1_corridor")
	sd.call("reset_state")
	_truncate(save)
	var menu: Node = (load("res://scenes/MainMenu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	for i: int in 4:
		await process_frame
	var panel: Control = menu.get("notice_panel")
	var label: Label = menu.get("notice_label")
	_check(panel.visible and label.text.contains("khôi phục") and (menu.get("btn_continue") as Button).visible, "menu: a recovered save shows the notice and TIẾP TỤC: %s" % label.text.replace("\n", " | "))
	_check(root.get_visible_rect().grow(1.0).encloses(panel.get_global_rect()), "menu: the notice fits the screen (%s)" % str(panel.get_global_rect()))
	menu.call("_hide_modals")
	menu.call("_refresh_story_buttons")
	_check(not panel.visible, "menu: the notice shows once")
	_write(save, "junk")
	_write(save + ".bak", "junk")
	menu.call("_refresh_story_buttons")
	_check(panel.visible and label.text.contains("không đọc được") and label.text.contains("CHỌN CẢNH") and not (menu.get("btn_continue") as Button).visible and (menu.get("btn_chapters") as Button).visible,
		"menu: a lost save: no TIẾP TỤC, the notice points to CHỌN CẢNH: %s" % label.text.replace("\n", " | "))
	menu.call("_hide_modals")
	menu.queue_free()

	# restore
	SaveFile.headless_full = false
	sd.call("reset_state")
	sd.set("save_path", String(sd.get("SAVE_PATH")))
	sd.set("nav_enabled", true)
	StoryChapters.unlocks_path = StoryChapters.UNLOCKS_PATH
	StoryChapters.chapters_path = StoryChapters.CHAPTERS_PATH
	StoryChapters.backup_path = StoryChapters.BACKUP_PATH
	StoryChapters.backups_dir = ""
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS test_save_safety")
		quit(0)
	else:
		print("FAILED test_save_safety: %d" % fails.size())
		quit(1)
