# File: res://tests/test_save_safety.gd
# Headless test of how saves are written and read (plan 2026-11-17-w7-system.md, task 6 and the review fix round), with
# deliberately broken files. The rule under test: READING NEVER CHANGES A FILE. A file is only set aside by a write that
# is about to replace it, and then it is renamed, never deleted.
#   - SaveFile.write: temp file then rename, the previous good file kept as .bak, no temp file left; a damaged file
#     being replaced goes to ".corrupt_<date>" byte for byte and never replaces a good backup; a file the judge does not
#     accept goes to ".other_<date>";
#   - SaveFile.read: garbage and a file cut in half are read from the backup and left untouched; a damaged file with no
#     backup gives "corrupt" and is left untouched; the temp file of an interrupted write is read, not renamed; a file
#     of another version gives the judge's word, is left untouched and the older backup is NOT read in its place;
#   - the story save: a damaged save is read from its backup with a Vietnamese notice; a save written by another build
#     (a beat this build does not know, another save version) is refused, reported, and stays exactly where it is with
#     its backup, however often the menu looks at it; a new story or a restore sets it aside, never overwrites it;
#   - progress.cfg (records and the wallet), settings.cfg and the chapter files behave the same way;
#   - hand edits and locks (review item 2): a new-format file edited by hand (wrong checksum, body parses) is accepted;
#     only a missing last line or a body that does not parse is damage; a file another program holds open is "locked":
#     not corrupt, no backup read in its place, never replaced by a write, and readable again afterwards; a
#     settings.cfg that falls back to its backup says so on the menu;
#   - the write order (review item 3): temp file, then the file is RENAMED to .bak, then the temp file is renamed to
#     the file; the sequence is cut after each step (SaveFile.stop_after) and after every cut a read gives a complete
#     save; "file missing, .bak present" is read from the .bak; what DirAccess.rename does on this machine when the
#     target exists is measured, and the write does not depend on it;
#   - who may use the real user files (review item 4): the game itself, and a windowed --script run that the launcher
#     sandboxed (FPTU_SANDBOX_USER=1); never a headless run, never a --script run without the sandbox. With the real
#     paths and files planted in the launcher's throwaway user://, each mode is forced in turn: the blocked modes read
#     nothing and write nothing (settings, story save, progress, chapter files), the allowed ones do;
#   - rewinds: every rewind and restore drops a dated copy; a second rewind does not overwrite the backup of the real
#     progress; a restore brings the real progress back; the folder keeps the newest 30 dated copies and never prunes
#     a .corrupt_ file;
#   - the main menu shows each notice once per run, with TIẾP TỤC for a recovered save and without it otherwise.
# Every file is a temp file outside user://. The "ConfigFile parse error" lines in the log are the broken files (expected).
# Run:  bash tools/gdtest.sh tests/test_save_safety.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const P: Dictionary = {"female": true, "name": "Lan", "variant": 1, "hair_style": "bob", "hair_color": 1, "skin": 2}

var fails: Array[String] = []
var sd: Node
var sm: Node
var fx: Node
var dir: String = ""
var save: String = ""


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


func _n(r: Dictionary) -> int:
	return int((r["cfg"] as ConfigFile).get_value("a", "n", -1)) if r["cfg"] != null else -1


## Files in d whose name starts with prefix.
func _files(d: String, prefix: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var da: DirAccess = DirAccess.open(d)
	if da:
		for f: String in da.get_files():
			if f.begins_with(prefix):
				out.append(f)
	return out


## Name -> text of every file in d whose name starts with prefix (to prove that nothing changed).
func _snapshot(d: String, prefix: String) -> Dictionary:
	var out: Dictionary = {}
	for f: String in _files(d, prefix):
		out[f] = _text(d + "/" + f)
	return out


func _rm(path: String) -> void:
	DirAccess.remove_absolute(path)


func _walk_to(id: String) -> void:
	var n: int = 0
	while String(sd.get("step")) != id and n < 120:
		sd.call("complete_step", String(sd.get("step")))
		n += 1


## A story save file as another build would write it: `data` as the story state, save version `ver`.
func _foreign_save(path: String, data: Dictionary, ver: int = 1) -> void:
	var c := ConfigFile.new()
	c.set_value("story", "version", ver)
	c.set_value("story", "data", var_to_str(data))
	_write(path, SaveFile.encode(c))


func _run() -> void:
	sd = root.get_node_or_null("StoryDirector")
	sm = root.get_node_or_null("StageManager")
	fx = root.get_node_or_null("GameFX")
	if not _check(sd != null and sm != null and fx != null, "autoloads"):
		quit(1)
		return
	dir = TmpUser.dir("save_safety").trim_suffix("/")
	save = dir + "/story_save.cfg"

	# headless default: no backup files beside temp saves
	var plain: String = dir + "/plain.cfg"
	_check(not SaveFile.full(), "headless: backups are off by default")
	SaveFile.write(_cfg(1), plain)
	SaveFile.write(_cfg(2), plain)
	_check(_n(SaveFile.read(plain)) == 2 and not FileAccess.file_exists(plain + ".bak") and not FileAccess.file_exists(plain + ".tmp"),
		"headless default: the file is written through a temp file and no .bak or .tmp stays")
	SaveFile.headless_full = true

	_files_basic()
	_story_save()
	_rewinds()
	_progress_and_settings()
	_hand_edits()
	_locks()
	_write_order()
	_guards()
	await _menu()

	# restore
	SaveFile.headless_full = false
	sd.call("reset_state")
	sd.call("take_save_notice")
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


# ---------------------------------------------------------------------------
# SaveFile on plain files
# ---------------------------------------------------------------------------
func _files_basic() -> void:
	var path: String = dir + "/file.cfg"
	_check(SaveFile.write(_cfg(1), path) == OK and FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".bak"), "first write: the file, no backup yet")
	_check(SaveFile.write(_cfg(2), path) == OK and not FileAccess.file_exists(path + ".tmp"), "second write: no temp file left")
	var r: Dictionary = SaveFile.read(path)
	_check(String(r["state"]) == "ok" and _n(r) == 2, "read: the newest write")
	_check(_n(SaveFile.read(path + ".bak")) == 1, "the previous file is the backup")

	# garbage in the file: the backup is read, the file is not touched
	_write(path, "\u0000\u0001 this is not a config file [[[ = = \n\"unterminated")
	var garbage: String = _text(path)
	var before: Dictionary = _snapshot(dir, "file.cfg")
	r = SaveFile.read(path)
	_check(String(r["state"]) == "recovered" and _n(r) == 1 and bool(r["damaged"]) and String(r["from"]) == path + ".bak", "garbage: the backup is read (state %s)" % String(r["state"]))
	SaveFile.read(path)
	_check(_snapshot(dir, "file.cfg") == before, "garbage: reading twice changed no file (no move, no repair, no copy)")
	# the write that replaces it sets it aside, byte for byte, and leaves the good backup alone
	_check(SaveFile.write(_cfg(3), path) == OK, "a write over the damaged file works")
	var kept: PackedStringArray = _files(dir, "file.cfg.corrupt_")
	_check(kept.size() == 1 and _text(dir + "/" + kept[0]) == garbage, "the damaged file is set aside by that write, byte for byte (%s)" % str(kept))
	_check(_n(SaveFile.read(path)) == 3 and _n(SaveFile.read(path + ".bak")) == 1, "the new write is the file; the damaged file did not replace the good backup")

	# a file cut in half
	SaveFile.write(_cfg(4), path)   # backup = 3
	_truncate(path)
	before = _snapshot(dir, "file.cfg")
	r = SaveFile.read(path)
	_check(String(r["state"]) == "recovered" and _n(r) == 3 and _snapshot(dir, "file.cfg") == before, "cut in half: the backup is read, nothing changed on disk")
	var whole: String = SaveFile.encode(_cfg(9))
	_check(SaveFile.decode(whole) != null and whole.begins_with(SaveFile.HEAD) and int(SaveFile.decode(whole).get_value("a", "n")) == 9, "a complete file decodes")
	_check(SaveFile.decode(whole.substr(0, whole.find("text="))) == null, "a file cut at a line end (it still parses as a config) is damaged")
	_check(SaveFile.decode(whole.replace("n=9", "n=[9")) == null, "a body that does not parse is damaged")
	_check(SaveFile.decode("") == null and SaveFile.decode("\n\n") == null and SaveFile.decode("broken ][") == null, "an empty file and garbage are damaged")
	var old := ConfigFile.new()
	_check(old.parse(whole) == OK and int(old.get_value("a", "n")) == 9 and old.get_sections().size() == 1, "an older build reads the new file unchanged (the two extra lines are comments)")
	_check(SaveFile.decode(_cfg(3).encode_to_text()) != null, "a file from before Wave 7 (no checksum) is accepted")

	# damaged, no backup
	var lone: String = dir + "/lone.cfg"
	_write(lone, "[half\nkey=")
	r = SaveFile.read(lone)
	_check(String(r["state"]) == "corrupt" and r["cfg"] == null and _text(lone) == "[half\nkey=" and _files(dir, "lone.cfg").size() == 1, "damaged without a backup: reported, left untouched")

	# an interrupted write: only the temp file is there
	var cut: String = dir + "/cut.cfg"
	_write(cut + ".tmp", SaveFile.encode(_cfg(7)))
	r = SaveFile.read(cut)
	_check(String(r["state"]) == "recovered" and _n(r) == 7 and not bool(r["damaged"]) and not FileAccess.file_exists(cut) and FileAccess.file_exists(cut + ".tmp"),
		"only a temp file: it is read, and reading renames nothing")
	_check(SaveFile.write(_cfg(8), cut) == OK and _n(SaveFile.read(cut)) == 8 and not FileAccess.file_exists(cut + ".tmp"), "the next write completes normally")

	# a file the judge does not accept (another version): its own answer, untouched, no backup in its place
	var ver: String = dir + "/ver.cfg"
	var judge: Callable = func(c: ConfigFile) -> String: return "ok" if int(c.get_value("a", "n", 0)) < 100 else "version:2"
	SaveFile.write(_cfg(1), ver, judge)
	SaveFile.write(_cfg(2), ver, judge)   # backup = 1
	_write(ver, SaveFile.encode(_cfg(200)))
	before = _snapshot(dir, "ver.cfg")
	r = SaveFile.read(ver, judge)
	_check(String(r["state"]) == "version:2" and r["cfg"] == null and not bool(r["damaged"]), "another version: its own answer, not 'corrupt' (%s)" % String(r["state"]))
	_check(_snapshot(dir, "ver.cfg") == before and _files(dir, "ver.cfg").size() == 2, "another version: the file and its backup are exactly as they were, nothing set aside")
	# only a write replaces it, and then it is set aside, not lost
	_check(SaveFile.write(_cfg(3), ver, judge) == OK, "a write over the other-version file works")
	var other: PackedStringArray = _files(dir, "ver.cfg.other_")
	_check(other.size() == 1 and _text(dir + "/" + other[0]) == String(before["ver.cfg"]), "the other-version file is set aside by that write, byte for byte (%s)" % str(other))
	_check(_n(SaveFile.read(ver, judge)) == 3 and _n(SaveFile.read(ver + ".bak", judge)) == 1, "the good backup was not replaced by the other-version file")


# ---------------------------------------------------------------------------
# The story save
# ---------------------------------------------------------------------------
func _story_save() -> void:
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

	# a save cut in half: the backup is read, the file is not touched
	_truncate(save)
	var before: Dictionary = _snapshot(dir, "story_save")
	var back: Dictionary = sd.call("read_save", save)
	_check(not back.is_empty() and String(back.get("step", "")) == bak_step and int(back.get("day", -1)) == 1, "story: a save cut in half is read from the backup (%s, Day %d)" % [String(back.get("step", "")), int(back.get("day", -1))])
	var note: String = String(sd.get("save_notice"))
	_check(note.contains("Bản lưu cốt truyện bị lỗi") and note.contains("bản sao lưu") and note.contains("Ngày 1") and note.contains("story_save.cfg") and note.contains("không bị xoá"),
		"story: the notice says what happened, in Vietnamese: %s" % note.replace("\n", " | "))
	_check(not note.contains("…") and String(sd.call("take_save_notice")) == note and String(sd.get("save_notice")) == "", "story: the notice is taken once")
	_check(bool(sd.call("has_save")) and _snapshot(dir, "story_save") == before, "story: reading the damaged save changed no file")
	_check(bool(sd.call("load_game")) and String(sd.get("step")) == bak_step, "story: TIẾP TỤC works on the backup")
	sd.call("take_save_notice")
	# playing on saves again: the damaged file is set aside at that moment
	_check(bool(sd.call("save_game")), "story: the game saves again")
	_check(_files(dir, "story_save.cfg.corrupt_").size() == 1 and _text(dir + "/" + _files(dir, "story_save.cfg.corrupt_")[0]) == String(before["story_save.cfg"]),
		"story: the damaged save is set aside by that save, byte for byte")
	_check(String((sd.call("read_save", save) as Dictionary).get("step", "")) == bak_step and String(sd.call("take_save_notice")) == "", "story: and the save is good again, no notice")

	# both the save and its backup are broken: nothing invented, nothing touched
	_write(save, "not a save at all")
	_write(save + ".bak", "nor this")
	before = _snapshot(dir, "story_save")
	var none: Dictionary = sd.call("read_save", save)
	note = String(sd.call("take_save_notice"))
	_check(none.is_empty() and note.contains("không đọc được") and note.contains("story_save.cfg") and note.contains("không xoá"), "story: no backup either: no save, a notice (%s)" % note.replace("\n", " | "))
	_check(not bool(sd.call("has_save")) and _snapshot(dir, "story_save") == before, "story: both damaged files are exactly where they were")
	sd.call("take_save_notice")

	# ---- the must-fix scenario: a save written by a NEWER build (a beat this build does not have), opened here ----
	sd.call("new_story", P)
	_walk_to("d1_corridor")   # this build's own save, and an older autosave as its .bak
	var older_autosave: String = _text(save + ".bak")
	var future: Dictionary = (sd.call("to_dict") as Dictionary).duplicate(true)
	future["step"] = "d1_newer_build"     # a beat of a newer build (Wave 9 made d1_free real)
	future["day"] = 1
	future["wave8_field"] = {"allies": ["Linh"]}
	_foreign_save(save, future)
	var newer_text: String = _text(save)
	before = _snapshot(dir, "story_save")
	for i: int in 3:                     # the menu looks at the save again and again
		none = sd.call("read_save", save)
		_check(none.is_empty(), "newer build's save: this build does not load it (read %d)" % (i + 1))
	note = String(sd.call("take_save_notice"))
	_check(note.contains("phiên bản game khác") and note.contains("giữ nguyên") and not note.contains("bị lỗi"), "newer build's save: the notice says another version, not 'damaged': %s" % note.replace("\n", " | "))
	_check(_text(save) == newer_text, "newer build's save: the file is byte for byte where it was (the newer build can open it again)")
	_check(_text(save + ".bak") == older_autosave and _snapshot(dir, "story_save") == before, "newer build's save: the older autosave did not take its place, and no file was moved, renamed or added")
	_check(not bool(sd.call("has_save")) and not bool(sd.call("load_game")) and not bool(sd.call("continue_story")), "newer build's save: no TIẾP TỤC here (an older autosave is never continued in its place)")
	_check(_text(save) == newer_text, "newer build's save: still untouched after TIẾP TỤC was refused")
	sd.call("take_save_notice")

	# another save version: the same
	_foreign_save(save, {"step": "d0_wake", "from_the_future": true}, 3)   # Wave 9: this build writes version 2
	var v2_text: String = _text(save)
	before = _snapshot(dir, "story_save")
	none = sd.call("read_save", save)
	note = String(sd.call("take_save_notice"))
	_check(none.is_empty() and note.contains("phiên bản game khác") and note.contains("v3") and _snapshot(dir, "story_save") == before, "another save version: refused, said so, untouched (%s)" % note.replace("\n", " | "))

	# a new story here replaces it: only then is it set aside, never lost
	sd.call("new_story", P)
	var aside: PackedStringArray = _files(dir, "story_save.cfg.other_")
	_check(aside.size() == 1 and _text(dir + "/" + aside[0]) == v2_text, "a new story sets the other-version save aside, byte for byte (%s)" % str(aside))
	_check(String((sd.call("read_save", save) as Dictionary).get("step", "")) == String(sd.get("step")) and _text(save + ".bak") == older_autosave, "the new story is the save; the old backup was not overwritten by the other-version file")

	# a file that parses but holds no story is damaged content: the backup is read, the file left alone
	var odd := ConfigFile.new()
	odd.set_value("story", "version", 1)
	odd.set_value("story", "data", "Vector3(1, 2")
	odd.save(save)
	before = _snapshot(dir, "story_save")
	back = sd.call("read_save", save)
	_check(not back.is_empty() and String(sd.call("take_save_notice")).contains("bản sao lưu") and _snapshot(dir, "story_save") == before, "story: a save with no readable story inside is read from the backup, untouched")

	# a restore of the rewind backup over a save this build cannot read: set aside, not overwritten
	for f: String in _files(dir, "story_"):
		_rm(dir + "/" + f)
	sd.call("new_story", P)
	_walk_to("d1_corridor")
	SaveFile.copy(save, StoryChapters.backup_path)
	_foreign_save(save, future)
	newer_text = _text(save)
	_check(StoryChapters.restore_backup(sd), "restore over a newer build's save works")
	aside = _files(dir, "story_save.cfg.other_")
	_check(aside.size() == 1 and _text(dir + "/" + aside[0]) == newer_text, "restore: the newer build's save is set aside, byte for byte, not overwritten")
	_check(String((sd.call("read_save", save) as Dictionary).get("step", "")) == "d1_corridor", "restore: the backup is the save")
	sd.call("take_save_notice")


# ---------------------------------------------------------------------------
# Rewinds keep every state
# ---------------------------------------------------------------------------
func _rewinds() -> void:
	for f: String in _files(dir, "story_"):
		_rm(dir + "/" + f)
	for f0: String in _files(dir + "/story_backups", "story_save_"):
		_rm(dir + "/story_backups/" + f0)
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
	# the folder keeps the newest KEEP_DATED copies; a set-aside file and anything else in it are never pruned
	for i: int in range(StoryChapters.KEEP_DATED):
		_write(bdir + "/story_save_20000101_%06d_d0_exam_rewind.cfg" % i, "old")
	_write(bdir + "/story_save.cfg.corrupt_20000101_000000", "damaged")
	_write(bdir + "/notes.txt", "mine")
	_check(StoryChapters.rewind(sd, "d1_corridor"), "rewind 3")
	var kept: PackedStringArray = _files(bdir, "story_save_")
	var dated: PackedStringArray = PackedStringArray()
	var mine: int = 0
	for f3: String in kept:
		if f3.ends_with(".cfg"):
			dated.append(f3)
			if not f3.begins_with("story_save_2000"):
				mine += 1
	_check(dated.size() == StoryChapters.KEEP_DATED and mine == 4, "dated copies: the newest %d stay, the 4 of this run among them (%d, %d)" % [StoryChapters.KEEP_DATED, dated.size(), mine])
	_check(not FileAccess.file_exists(bdir + "/story_save_20000101_000003_d0_exam_rewind.cfg") and FileAccess.file_exists(bdir + "/story_save_20000101_000004_d0_exam_rewind.cfg"),
		"dated copies: the oldest ones go first")
	_check(FileAccess.file_exists(bdir + "/story_save.cfg.corrupt_20000101_000000") and FileAccess.file_exists(bdir + "/notes.txt"), "dated copies: a .corrupt_ file and other files are never pruned")
	_rm(bdir + "/story_save.cfg.corrupt_20000101_000000")
	_rm(bdir + "/notes.txt")
	_walk_to("d1_choice")
	StoryChapters.rewind(sd, "d0_exam")
	_check(String((sd.call("read_save", StoryChapters.backup_path) as Dictionary).get("step", "")) == real_step, "rewind from an earlier point: the further backup stays")
	_check(StoryChapters.progress_of({"day": 2, "step": "d2_morning"}) > StoryChapters.progress_of({"day": 1, "step": "d1_corridor"}) and StoryChapters.progress_of({"day": 5, "step": "x", "ending": "C"}) > StoryChapters.progress_of({"day": 7, "step": "d7_ending"}) and StoryChapters.progress_of({}) < 0,
		"progress_of orders saves by day and beat, a finished story last")
	# the chapter files: a damaged one is read from its backup and left alone until the next write
	_check(FileAccess.file_exists(StoryChapters.unlocks_path + ".bak"), "the unlock file has a backup")
	var beats0: int = StoryChapters.unlocked_beats().size()
	_truncate(StoryChapters.unlocks_path)
	var cut_text: String = _text(StoryChapters.unlocks_path)
	_check(StoryChapters.unlocked_beats().size() > 0 and StoryChapters.unlocked_beats().size() >= beats0 - 1 and _text(StoryChapters.unlocks_path) == cut_text and _files(dir, "story_unlocks.cfg.corrupt_").is_empty(),
		"a damaged unlock file is read from its backup and not touched (%d beats, was %d)" % [StoryChapters.unlocked_beats().size(), beats0])
	StoryChapters.mark_cine("cine_d0_wake_test_slot")
	_check(_files(dir, "story_unlocks.cfg.corrupt_").size() == 1 and StoryChapters.is_cine_unlocked("cine_d0_wake_test_slot") and StoryChapters.unlocked_beats().size() >= beats0 - 1,
		"the next write of the unlock file sets the damaged one aside and keeps the beats")
	sd.call("take_save_notice")


# ---------------------------------------------------------------------------
# progress.cfg and settings.cfg
# ---------------------------------------------------------------------------
func _progress_and_settings() -> void:
	var prog: String = dir + "/progress.cfg"
	sm.set("wallet", 120)
	sm.call("save_progress", prog)
	sm.set("wallet", 150)
	sm.call("save_progress", prog)
	_truncate(prog)
	var before: Dictionary = _snapshot(dir, "progress.cfg")
	sm.call("load_progress", prog)
	var note: String = String(sm.call("take_progress_notice"))
	_check(int(sm.get("wallet")) == 120 and note.contains("bản sao lưu") and note.contains("progress.cfg") and _snapshot(dir, "progress.cfg") == before,
		"progress: a damaged file is read from its backup, untouched (wallet %d): %s" % [int(sm.get("wallet")), note.replace("\n", " | ")])
	sm.call("save_progress", prog)
	_check(_files(dir, "progress.cfg.corrupt_").size() == 1, "progress: the next save sets the damaged file aside")
	_write(prog, "junk")
	_write(prog + ".bak", "junk")
	sm.call("load_progress", prog)
	note = String(sm.call("take_progress_notice"))
	_check(int(sm.get("wallet")) == 0 and note.contains("không đọc được") and _text(prog) == "junk", "progress: nothing readable: records restart, the file is left alone, the player is told")
	sm.call("load_progress", String(sm.get("PROGRESS_PATH")))
	sm.call("take_progress_notice")

	var settings: String = dir + "/settings.cfg"
	var real_settings: String = String(fx.get("settings_path"))
	fx.set("settings_path", settings)
	fx.call("set_option", "frame_cap", 120)
	fx.call("set_option", "mouse_sens", 1.4)      # backup = cap 120, sensitivity 1.0
	_truncate(settings)
	before = _snapshot(dir, "settings.cfg")
	fx.call("set_option", "frame_cap", 60, false)
	fx.call("load_settings")
	_check(int(fx.get("frame_cap")) == 120 and _snapshot(dir, "settings.cfg") == before, "settings: a damaged file is read from its backup (cap %d), untouched" % int(fx.get("frame_cap")))
	fx.set("settings_path", real_settings)
	for name: String in (fx.get("OPTIONS") as Dictionary).keys():
		fx.call("set_option", name, (fx.get("OPTIONS") as Dictionary)[name][2], false)


# ---------------------------------------------------------------------------
# The main menu tells the player
# ---------------------------------------------------------------------------
func _menu() -> void:
	for f3: String in _files(dir, "story_save"):
		_rm(dir + "/" + f3)
	sd.call("new_story", P)
	_walk_to("d1_corridor")
	var state: Dictionary = (sd.call("to_dict") as Dictionary).duplicate(true)
	sd.call("reset_state")
	_truncate(save)
	var menu: Node = (load("res://scenes/MainMenu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	for i: int in 4:
		await process_frame
	var panel: Control = menu.get("notice_panel")
	var label: Label = menu.get("notice_label")
	_check(panel.visible and label.text.contains("bản sao lưu") and (menu.get("btn_continue") as Button).visible, "menu: a damaged save shows the notice and TIẾP TỤC (the backup): %s" % label.text.replace("\n", " | "))
	_check(root.get_visible_rect().grow(1.0).encloses(panel.get_global_rect()), "menu: the notice fits the screen (%s)" % str(panel.get_global_rect()))
	menu.call("_hide_modals")
	menu.call("_refresh_story_buttons")
	_check(not panel.visible and (menu.get("btn_continue") as Button).visible, "menu: the same notice shows once per run")
	# settings.cfg falling back to its backup is not silent: one line on the menu
	var settings: String = dir + "/menu_settings.cfg"
	var real_settings: String = String(fx.get("settings_path"))
	fx.set("settings_path", settings)
	fx.call("set_option", "frame_cap", 120)
	fx.call("set_option", "frame_cap", 144)
	_truncate(settings)
	fx.call("load_settings")
	menu.call("_refresh_story_buttons")
	_check(panel.visible and label.text.contains("File cài đặt") and label.text.contains("bản sao lưu") and int(fx.get("frame_cap")) == 120, "menu: a damaged settings.cfg is read from its backup and the menu says so: %s" % label.text.replace("\n", " | "))
	menu.call("_hide_modals")
	fx.set("settings_path", real_settings)
	for name: String in (fx.get("OPTIONS") as Dictionary).keys():
		fx.call("set_option", name, (fx.get("OPTIONS") as Dictionary)[name][2], false)
	# a save of a newer build: no TIẾP TỤC, the notice says another version, the file stays
	state["step"] = "d1_newer_build"
	_foreign_save(save, state)
	var newer_text: String = _text(save)
	menu.call("_refresh_story_buttons")
	_check(panel.visible and label.text.contains("phiên bản game khác") and not (menu.get("btn_continue") as Button).visible, "menu: a newer build's save: no TIẾP TỤC, the notice says so: %s" % label.text.replace("\n", " | "))
	menu.call("_hide_modals")
	menu.call("_refresh_story_buttons")
	menu.call("_refresh_story_buttons")
	_check(_text(save) == newer_text and _files(dir, "story_save.cfg.other_").is_empty() and _files(dir, "story_save.cfg.corrupt_").is_empty(), "menu: looking at it again and again leaves the newer build's save untouched")
	_write(save, "junk")
	_write(save + ".bak", "junk")
	menu.call("_refresh_story_buttons")
	_check(panel.visible and label.text.contains("không đọc được") and label.text.contains("CHỌN CẢNH") and not (menu.get("btn_continue") as Button).visible and (menu.get("btn_chapters") as Button).visible,
		"menu: a lost save: no TIẾP TỤC, the notice points to CHỌN CẢNH: %s" % label.text.replace("\n", " | "))
	menu.call("_hide_modals")
	menu.queue_free()


# ---------------------------------------------------------------------------
# Review item 2: hand edits are accepted
# ---------------------------------------------------------------------------
func _hand_edits() -> void:
	var whole: String = SaveFile.encode(_cfg(9))
	var edited: ConfigFile = SaveFile.decode(whole.replace("n=9", "n=8"))
	_check(edited != null and int(edited.get_value("a", "n")) == 8, "a hand-edited value (the checksum no longer matches, the body parses) is accepted")
	_check(SaveFile.decode(whole.substr(0, whole.rfind(SaveFile.FOOT))) == null, "a new-format file without its last line is damaged")
	var path: String = dir + "/edit.cfg"
	SaveFile.write(_cfg(1), path)
	SaveFile.write(_cfg(2), path)   # backup = 1
	_write(path, _text(path).replace("n=2", "n=7"))
	var before: Dictionary = _snapshot(dir, "edit.cfg")
	var r: Dictionary = SaveFile.read(path)
	_check(String(r["state"]) == "ok" and _n(r) == 7 and String(r.get("note", "")) == "edited" and _snapshot(dir, "edit.cfg") == before, "a hand-edited file reads as edited, not as damaged, and is not touched (state %s, n %d)" % [String(r["state"]), _n(r)])
	SaveFile.write(_cfg(3), path)
	_check(_n(SaveFile.read(path + ".bak")) == 7 and _files(dir, "edit.cfg.corrupt_").is_empty(), "the next write keeps the hand-edited file as the backup; nothing is set aside")
	# the story save: the owner fixes a flag by hand
	for f: String in _files(dir, "story_save"):
		_rm(dir + "/" + f)
	sd.call("new_story", P)
	_walk_to("d1_corridor")
	var cfg := ConfigFile.new()
	cfg.load(save)
	var state: Dictionary = str_to_var(String(cfg.get_value("story", "data", "")))
	(state["flags"] as Dictionary)["fixed_by_hand"] = true
	cfg.set_value("story", "data", var_to_str(state))
	var text: String = _text(save)
	_write(save, SaveFile.HEAD + "\n" + cfg.encode_to_text() + text.substr(text.rfind(SaveFile.FOOT)))   # the old checksum line stays
	var edited_text: String = _text(save)
	var got: Dictionary = sd.call("read_save", save)
	_check(bool((got.get("flags", {}) as Dictionary).get("fixed_by_hand", false)) and String(got.get("step", "")) == "d1_corridor" and String(sd.call("take_save_notice")) == "" and _text(save) == edited_text,
		"story: a save with a flag fixed by hand loads with the fix, no notice, untouched")
	_check(_files(dir, "story_save.cfg.corrupt_").is_empty() and _files(dir, "story_save.cfg.other_").is_empty(), "story: the hand-edited save is not set aside")


# ---------------------------------------------------------------------------
# Review item 2: a file another program holds open is "locked", not corrupt
# ---------------------------------------------------------------------------
## Opens path with no sharing from another process. The process id, -1 when that cannot be done on this system.
func _lock(path: String) -> int:
	if OS.get_name() != "Windows":
		return -1
	var ps: String = "$f=[System.IO.File]::Open('%s','Open','ReadWrite','None'); Start-Sleep -Seconds 40; $f.Close()" % path.replace("/", "\\")
	var pid: int = OS.create_process("powershell.exe", ["-NoProfile", "-Command", ps])
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 10000:
		var f: FileAccess = FileAccess.open(path, FileAccess.READ)
		if f == null:
			return pid
		f.close()
		OS.delay_msec(50)
	OS.kill(pid)
	return -1


func _unlock(pid: int, path: String) -> void:
	OS.kill(pid)
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 5000:
		var f: FileAccess = FileAccess.open(path, FileAccess.READ)
		if f != null:
			f.close()
			return
		OS.delay_msec(50)


func _locks() -> void:
	var path: String = dir + "/lock.cfg"
	SaveFile.write(_cfg(1), path)
	SaveFile.write(_cfg(2), path)   # backup = 1
	var pid: int = _lock(path)
	if pid < 0:
		print("  (no exclusive file lock on this system: the locked-file checks are skipped)")
		return
	var r: Dictionary = SaveFile.read(path)
	_check(String(r["state"]) == "locked" and r["cfg"] == null and not bool(r["damaged"]), "a file held by another program: 'locked', not corrupt, and the backup is not read in its place (state %s)" % String(r["state"]))
	_check(SaveFile.write(_cfg(3), path) != OK and not FileAccess.file_exists(path + ".tmp") and _n(SaveFile.read(path + ".bak")) == 1, "a write refuses to replace a file it cannot read; no temp file stays, the backup is as it was")
	_unlock(pid, path)
	r = SaveFile.read(path)
	_check(String(r["state"]) == "ok" and _n(r) == 2 and _files(dir, "lock.cfg").size() == 2, "after the lock the file reads as before; nothing was set aside")

	# the story save
	for f: String in _files(dir, "story_save"):
		_rm(dir + "/" + f)
	sd.call("new_story", P)
	_walk_to("d1_corridor")
	sd.call("take_save_notice")
	var text: String = _text(save)
	pid = _lock(save)
	var none: Dictionary = sd.call("read_save", save)
	var note: String = String(sd.call("take_save_notice"))
	_check(none.is_empty() and note.contains("Không mở được") and not note.contains("bị lỗi"), "story: a locked save: no save for now, the notice says it cannot be opened, not that it is damaged: %s" % note.replace("\n", " | "))
	_check(not bool(sd.call("save_game")), "story: saving over a locked save fails instead of replacing it")
	_unlock(pid, save)
	_check(_text(save) == text and String((sd.call("read_save", save) as Dictionary).get("step", "")) == "d1_corridor" and _files(dir, "story_save.cfg.corrupt_").is_empty(), "story: after the lock the save is byte for byte the same and loads")
	sd.call("take_save_notice")

	# progress.cfg: the session is added to the file once it can be read, never written over it
	var prog: String = dir + "/lock_progress.cfg"
	sm.set("wallet", 150)
	sm.call("save_progress", prog)
	pid = _lock(prog)
	sm.call("load_progress", prog)
	note = String(sm.call("take_progress_notice"))
	_check(int(sm.get("wallet")) == 0 and note.contains("Không mở được"), "progress: a locked file: the player is told (%s)" % note.replace("\n", " | "))
	sm.set("wallet", 30)   # earned this session
	sm.call("save_progress", prog)
	_unlock(pid, prog)
	var c := ConfigFile.new()
	c.load(prog)
	_check(int(c.get_value("roam", "wallet", -1)) == 150, "progress: nothing was written over the locked file (wallet in the file %d)" % int(c.get_value("roam", "wallet", -1)))
	sm.call("save_progress", prog)
	c = ConfigFile.new()
	c.load(prog)
	_check(int(sm.get("wallet")) == 180 and int(c.get_value("roam", "wallet", -1)) == 180, "progress: once readable, the session's 30 are added to the 150 of the file (%d)" % int(sm.get("wallet")))
	sm.call("load_progress", String(sm.get("PROGRESS_PATH")))
	sm.call("take_progress_notice")

	# settings.cfg: defaults for this run, nothing written over the file
	var settings: String = dir + "/lock_settings.cfg"
	var real_settings: String = String(fx.get("settings_path"))
	fx.set("settings_path", settings)
	fx.call("set_option", "frame_cap", 144)
	text = _text(settings)
	pid = _lock(settings)
	fx.call("load_settings")
	note = String(fx.call("take_settings_notice")) if fx.has_method("take_settings_notice") else ""
	fx.call("set_option", "frame_cap", 30)
	_unlock(pid, settings)
	_check(note.contains("Không mở được") and _text(settings) == text, "settings: a locked file: the player is told, and the file is not written over (%s)" % note.replace("\n", " | "))
	fx.call("load_settings")
	_check(int(fx.get("frame_cap")) == 144, "settings: readable again, the saved settings are back")
	fx.set("settings_path", real_settings)
	fx.call("take_settings_notice")
	for name: String in (fx.get("OPTIONS") as Dictionary).keys():
		fx.call("set_option", name, (fx.get("OPTIONS") as Dictionary)[name][2], false)


# ---------------------------------------------------------------------------
# Review item 3: the write order, cut at every step
# ---------------------------------------------------------------------------
func _write_order() -> void:
	# what DirAccess.rename does here when the target exists (measured, not remembered): Godot 4.7.2 on Windows 11
	# replaces the target and returns OK; a target or a source held open by a reader makes it fail and changes nothing
	var a: String = dir + "/ren_a.txt"
	var b: String = dir + "/ren_b.txt"
	_write(a, "AAA")
	_write(b, "BBB")
	var err: int = DirAccess.rename_absolute(a, b)
	print("  rename over an existing target on %s: err %d, source gone %s, target text '%s'" % [OS.get_name(), err, str(not FileAccess.file_exists(a)), _text(b)])
	_check((err == OK and not FileAccess.file_exists(a) and _text(b) == "AAA") or (err != OK and _text(a) == "AAA" and _text(b) == "BBB"),
		"rename over an existing target either replaces it whole or fails and changes nothing (err %d)" % err)
	_write(a, "A2")
	var held: FileAccess = FileAccess.open(b, FileAccess.READ)
	err = DirAccess.rename_absolute(a, b)
	held.close()
	print("  rename over a target held open by a reader: err %d, source text '%s', target text '%s'" % [err, _text(a), _text(b)])
	_check(err == OK or (_text(a) == "A2" and _text(b) == "AAA"), "a rename that fails changes neither file")

	var path: String = dir + "/order.cfg"
	SaveFile.write(_cfg(1), path)
	SaveFile.write(_cfg(2), path)
	_check(_n(SaveFile.read(path)) == 2 and _n(SaveFile.read(path + ".bak")) == 1 and not FileAccess.file_exists(path + ".tmp"), "a complete write: the file, the previous one as .bak, no temp file")

	# cut after step 1 (the temp file is written, nothing else happened)
	SaveFile.stop_after = 1
	SaveFile.write(_cfg(3), path)
	SaveFile.stop_after = 0
	_check(FileAccess.file_exists(path + ".tmp") and _n(SaveFile.read(path + ".bak")) == 1, "cut after the temp file: the file and its backup are as before, the temp file is there")
	var r: Dictionary = SaveFile.read(path)
	_check(String(r["state"]) == "ok" and _n(r) == 2, "cut after the temp file: a read gives the previous save, whole (n %d)" % _n(r))
	SaveFile.write(_cfg(4), path)
	_check(_n(SaveFile.read(path)) == 4 and _n(SaveFile.read(path + ".bak")) == 2 and not FileAccess.file_exists(path + ".tmp"), "the next write after that cut is complete (file 4, backup 2)")

	# cut after step 2 (the file was renamed to .bak, the temp file is not yet the file)
	SaveFile.stop_after = 2
	SaveFile.write(_cfg(5), path)
	SaveFile.stop_after = 0
	_check(not FileAccess.file_exists(path) and _n(SaveFile.read(path + ".bak")) == 4 and FileAccess.file_exists(path + ".tmp"), "cut after the first rename: no file, the old save is the .bak, the new one is the temp file")
	var before: Dictionary = _snapshot(dir, "order.cfg")
	r = SaveFile.read(path)
	_check(String(r["state"]) == "recovered" and _n(r) == 5 and String(r["from"]) == path + ".tmp" and not bool(r["damaged"]) and _snapshot(dir, "order.cfg") == before,
		"cut after the first rename: a read gives the NEW save from the temp file and changes nothing (n %d)" % _n(r))
	# the same cut, and the temp file did not reach the disk whole
	var tmp_text: String = _text(path + ".tmp")
	_truncate(path + ".tmp")
	r = SaveFile.read(path)
	_check(String(r["state"]) == "recovered" and _n(r) == 4 and String(r["from"]) == path + ".bak", "cut after the first rename with a broken temp file: a read gives the previous save from the .bak (n %d)" % _n(r))
	_rm(path + ".tmp")
	r = SaveFile.read(path)
	_check(String(r["state"]) == "recovered" and _n(r) == 4 and String(r["from"]) == path + ".bak" and not bool(r["damaged"]), "file missing, .bak present: the .bak is read (n %d)" % _n(r))
	_write(path + ".tmp", tmp_text)
	# the game carries on from that state
	SaveFile.write(_cfg(6), path)
	_check(_n(SaveFile.read(path)) == 6 and _n(SaveFile.read(path + ".bak")) == 4 and not FileAccess.file_exists(path + ".tmp"), "the next write after that cut is complete; the .bak still holds the last save that was whole")

	# the very first write of a file, cut at each step
	var first: String = dir + "/order_first.cfg"
	for step: int in [1, 2]:
		SaveFile.stop_after = step
		SaveFile.write(_cfg(10 + step), first)
		SaveFile.stop_after = 0
		r = SaveFile.read(first)
		_check(String(r["state"]) == "recovered" and _n(r) == 10 + step and not FileAccess.file_exists(first), "first write cut after step %d: the temp file is read (n %d)" % [step, _n(r)])
	SaveFile.write(_cfg(13), first)
	_check(String(SaveFile.read(first)["state"]) == "ok" and _n(SaveFile.read(first)) == 13 and not FileAccess.file_exists(first + ".bak"), "first write complete: the file, no backup")

	# the story save cut in the middle of a save: the player loses nothing
	for f: String in _files(dir, "story_save"):
		_rm(dir + "/" + f)
	sd.call("new_story", P)
	_walk_to("d1_brawl")
	var step_before: String = String(sd.get("step"))
	SaveFile.stop_after = 2
	sd.call("complete_step", step_before)   # enters the next beat and saves: cut after the first rename
	SaveFile.stop_after = 0
	var step_new: String = String(sd.get("step"))
	var got: Dictionary = sd.call("read_save", save)
	_check(step_new != step_before and not FileAccess.file_exists(save) and String(got.get("step", "")) == step_new and String(sd.call("take_save_notice")) == "",
		"story: a save cut after the first rename: TIẾP TỤC still has the newest beat (%s), with no alarm" % String(got.get("step", "")))
	SaveFile.stop_after = 1
	sd.call("save_game")
	SaveFile.stop_after = 0
	_check(String((sd.call("read_save", save) as Dictionary).get("step", "")) == step_new, "story: a save cut after the temp file: the save is readable")
	_check(bool(sd.call("save_game")) and FileAccess.file_exists(save) and not FileAccess.file_exists(save + ".tmp") and String((sd.call("read_save", save) as Dictionary).get("step", "")) == step_new,
		"story: the next save completes")
	sd.call("take_save_notice")


# ---------------------------------------------------------------------------
# Review item 4: who may read and write the real user files
# ---------------------------------------------------------------------------
func _guards() -> void:
	var sf: Script = SaveFile
	# headless, --script, sandbox variable -> may the game's own user files be used?
	for row: Array in [[false, false, false, true], [false, true, false, false], [false, true, true, true],
			[true, false, false, false], [true, true, false, false], [true, true, true, false], [true, false, true, false]]:
		_check(sf.call("user_files_decision", row[0], row[1], row[2]) == row[3], "user files: headless %s, --script %s, sandbox %s -> %s" % [str(row[0]), str(row[1]), str(row[2]), str(row[3])])
	_check(sf.call("user_files_ok") == false and sf.call("scripted") == true, "this run (headless, --script) may not use the real user files")
	if OS.get_environment("FPTU_SANDBOX_USER") != "1":
		print("  (not run through tools/gdtest.sh: user:// is the owner's real folder, so nothing is planted there and the per-mode checks are skipped)")
		return
	# user:// is the launcher's throwaway folder: plant "the owner's files" at the real paths
	var real_settings: String = String(fx.get("SETTINGS_PATH"))
	var real_save: String = String(sd.get("SAVE_PATH"))
	var real_progress: String = String(sm.get("PROGRESS_PATH"))
	sd.set("save_path", save)
	sd.call("new_story", P)
	_walk_to("d1_corridor")
	sd.call("reset_state")
	SaveFile.copy(save, real_save)
	var c := ConfigFile.new()
	c.set_value("video", "frame_cap", 144)
	c.save(real_settings)
	c = ConfigFile.new()
	c.set_value("roam", "wallet", 999)
	c.save(real_progress)
	c = ConfigFile.new()
	c.set_value("unlocks", "beats", ["d0_cold", "d0_wake", "d0_race"])
	c.set_value("unlocks", "cines", [])
	c.save(StoryChapters.UNLOCKS_PATH)
	sd.set("save_path", real_save)
	fx.set("settings_path", real_settings)
	StoryChapters.unlocks_path = StoryChapters.UNLOCKS_PATH
	StoryChapters.chapters_path = StoryChapters.CHAPTERS_PATH
	StoryChapters.backup_path = StoryChapters.BACKUP_PATH
	StoryChapters.backups_dir = ""
	var user_dir: String = ProjectSettings.globalize_path("user://")
	var planted: Dictionary = _snapshot(user_dir, "")
	for mode: String in ["headless", "script", "script_sandbox", "game"]:
		sf.set("force_mode", mode)
		var allowed: bool = mode in ["script_sandbox", "game"]
		var what: String = "%s: %s" % [mode, "the user files are used" if allowed else "the real user files are neither read nor written"]
		_check(sf.call("user_files_ok") == allowed, "%s (user_files_ok)" % mode)
		# reads
		fx.call("set_option", "frame_cap", 60, false)
		fx.call("load_settings")
		sm.call("load_progress")
		var got: Dictionary = sd.call("read_save", real_save)
		var beats: int = StoryChapters.unlocked_beats().size()
		_check((int(fx.get("frame_cap")) == 144) == allowed and (int(sm.get("wallet")) == 999) == allowed and (not got.is_empty()) == allowed and (beats == 3) == allowed and bool(sd.call("has_save")) == allowed,
			"%s, reads (cap %d, wallet %d, save %s, %d beats)" % [what, int(fx.get("frame_cap")), int(sm.get("wallet")), str(not got.is_empty()), beats])
		if allowed:
			continue
		# writes: nothing changes in the folder
		fx.call("set_option", "frame_cap", 30)          # persists
		fx.call("set_volume", "Music", 0.3)
		sm.call("earn", 50, "test")
		sd.call("new_story", P)                          # saves, marks beats, stores a chapter snapshot
		sd.call("reset_state")
		StoryChapters.mark_cine("cine_d0_wake")
		StoryChapters.record_ranks({"d1_brawl": "S"})
		_check(_snapshot(user_dir, "") == planted, "%s, writes: no file in the user folder changed or appeared (%s)" % [what, str(_files(user_dir, ""))])
		fx.call("set_volume", "Music", 0.8, false)
	sf.set("force_mode", "game")
	fx.call("set_option", "frame_cap", 120)
	sf.set("force_mode", "")
	_check(_text(real_settings).contains("frame_cap=120") , "an allowed run does write its settings")
	# clean the sandbox and put everything back
	for f: String in _files(user_dir, ""):
		_rm(user_dir.path_join(f))
	sd.set("save_path", save)
	fx.set("settings_path", real_settings)
	sm.call("load_progress")
	sm.call("take_progress_notice")
	fx.call("take_settings_notice")
	sd.call("take_save_notice")
	StoryChapters.unlocks_path = dir + "/story_unlocks.cfg"
	StoryChapters.chapters_path = dir + "/story_chapters.cfg"
	StoryChapters.backup_path = dir + "/story_before_rewind.cfg"
	StoryChapters.backups_dir = dir + "/story_backups"
	for name: String in (fx.get("OPTIONS") as Dictionary).keys():
		fx.call("set_option", name, (fx.get("OPTIONS") as Dictionary)[name][2], false)
