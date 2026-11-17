# File: res://scripts/settings/SaveFile.gd
# How the game's ConfigFile saves are written and read (Wave 7, stream system): the story save, progress.cfg,
# settings.cfg and the chapter files. What is IN the files is the caller's business; this only makes sure a crash, a
# power cut or a damaged file never costs the player their progress without a word.
#
# The rule that matters most: READING NEVER CHANGES ANYTHING ON DISK. read() does not move, rename, repair or rewrite a
# file, whatever is in it. A file is only ever set aside by write(), at the moment the write is about to replace it, and
# then it is renamed (never deleted): path + ".corrupt_<date>" for a file that does not parse, path + ".other_<date>" for
# a file that parses but that the judge does not accept (a save of another game version, a save with a beat this build
# does not know). So a save written by a newer build and opened by an older one stays exactly where it is.
#
#   SaveFile.write(cfg, path, judge)
#       0. the text is the ConfigFile's own text between two comment lines: "; fptu-save 1" first and
#          "; end md5=<checksum of everything above>" last. ConfigFile ignores comments, so older builds read the file
#          as before and the content is unchanged; this build uses the last line to tell a complete file from one that
#          was cut (ConfigFile.load alone accepts a file cut in half without an error). A file with both lines whose
#          checksum does not match, but whose body parses, was edited by hand (the owner or an agent fixing a flag): it
#          is ACCEPTED ("note" = "edited"). Damaged means: the last line is missing, or the body does not parse;
#       1. writes path + ".tmp" and reads it back (a truncated write, a full disk);
#       2. the file now at path: usable ("ok") -> it is RENAMED to path + ".bak" (its data is already on disk and stays
#          there: nothing is copied); damaged or not accepted by the judge -> it is renamed aside (see above) and the
#          older good .bak is left alone;
#       3. the temp file is renamed to path (nothing is at path at that moment).
#       Cut anywhere, a complete save is on disk and read() finds it: after 1 the file itself; after 2 the temp file
#       (the new save), else the .bak (the previous one). tests/test_save_safety.gd cuts the sequence at each step.
#       DirAccess.rename on a target that exists: measured on Godot 4.7.2 / Windows 11, it replaces the target and
#       returns OK, and fails (changing nothing) when the target or the source is held open; docs/engine-reference says
#       nothing about it. The sequence does not depend on it: only step 2 renames over an existing file (the old .bak),
#       and when that fails the old .bak is removed first and the rename tried again.
#
#   SaveFile.read(path, judge) -> {"cfg": ConfigFile or null, "state": String, "from": String, "damaged": bool, "note": String}
#       judge(cfg) -> "ok", "corrupt" (it parses but holds nothing usable), or any other word for a file that is intact
#       but not for this build (the story save answers "version:<n>" and "unknown_step"). No judge: every file that
#       parses is "ok".
#       state "ok"         the file was read;
#             "missing"    no file, no temp file, no backup;
#             "recovered"  the file is damaged ("damaged" true), or it is missing (a write cut after its first rename):
#                          the temp file of that write, else the backup, was read instead ("from" says which). Nothing
#                          was changed;
#             "corrupt"    damaged, and neither the temp file nor the backup is usable: cfg is null;
#             "locked"     the file is there but cannot be opened right now (another program holds it): cfg is null,
#                          nothing else is read in its place, and write() refuses to replace it. Not damage: try again;
#             other        the judge's word: cfg is null and the backup is NOT read instead (an older autosave must
#                          never stand in for a save of another version).
# Headless, no .bak is kept and nothing is set aside unless SaveFile.headless_full is set (see it below).
# A damaged file makes ConfigFile print one engine error line ("ConfigFile parse error"); that line is the diagnosis and
# is expected in the logs of tests/test_save_safety.gd and tests/test_settings.gd.
class_name SaveFile
extends RefCounted

const TMP_EXT: String = ".tmp"
const BAK_EXT: String = ".bak"
const HEAD: String = "; fptu-save 1"
const FOOT: String = "; end md5="

## Headless (tests, bots) every save is a throwaway temp file: no .bak is left beside it and nothing is set aside, so
## the many tests that save to temp files leave nothing behind. Tests of this file set it true to get the real behaviour.
static var headless_full: bool = false
## Where the last write() set the previous file aside ("" = it did not have to).
static var last_set_aside: String = ""
## Test seam: write() returns after this step, as if the power was cut there. 0 = the whole write, 1 = after the temp
## file is written, 2 = after the file at path was renamed away (to .bak, or aside).
static var stop_after: int = 0


## true when backups are kept and replaced files are set aside: always in the game, headless only on request.
static func full() -> bool:
	return headless_full or DisplayServer.get_name() != "headless"


# ---------------------------------------------------------------------------
# Who may use the real user files
# ---------------------------------------------------------------------------
# The game's own files at their real paths (user://settings.cfg, story_save.cfg, progress.cfg, the chapter files, the
# dated rewind copies) belong to the owner. Only two kinds of run read or write them:
#   - the game itself (a window, no --script);
#   - a windowed --script run whose launcher made user:// a throwaway folder and says so by setting FPTU_SANDBOX_USER=1
#     (tools/gdtest.sh, tools/shots/run.sh).
# A headless run never does (tests and bots point the paths at temp files), and neither does a --script run started by
# hand without the launcher (a preview, a bench tool): for those the real files do not exist, in either direction.
# GameFX, StoryDirector, StageManager and StoryChapters all ask user_files_ok().
const SANDBOX_ENV: String = "FPTU_SANDBOX_USER"
## Test seam: "" = what this process really is; "game", "script", "script_sandbox" or "headless" to stand in for it.
static var force_mode: String = ""
static var _scripted: int = -1


## true when Godot runs a --script (a test, a tool), false for the game itself.
static func scripted() -> bool:
	if _scripted < 0:
		var args: PackedStringArray = OS.get_cmdline_args()
		_scripted = 1 if ("--script" in args or "-s" in args) else 0
	return _scripted == 1


static func user_files_decision(headless: bool, script: bool, sandboxed: bool) -> bool:
	return not headless and (not script or sandboxed)


static func user_files_ok() -> bool:
	match force_mode:
		"game", "script_sandbox":
			return true
		"script", "headless":
			return false
	return user_files_decision(DisplayServer.get_name() == "headless", scripted(), OS.get_environment(SANDBOX_ENV) == "1")


static func _abs(path: String) -> String:
	return ProjectSettings.globalize_path(path)


## The file text of cfg: its ConfigFile text between the head line and the checksum line.
static func encode(cfg: ConfigFile) -> String:
	var body: String = HEAD + "\n" + cfg.encode_to_text()
	if not body.ends_with("\n"):
		body += "\n"
	return body + FOOT + body.md5_text() + "\n"


## A file's text looked at: {"cfg": ConfigFile or null (damaged), "note": "" | "edited" | "cut" | "parse" | "empty"}.
## "edited": both comment lines are there, the body parses, the checksum differs: a hand edit, accepted.
static func inspect_text(text: String) -> Dictionary:
	var c := ConfigFile.new()
	if text.begins_with(HEAD):
		var at: int = text.rfind("\n" + FOOT)
		if at < 0:
			return {"cfg": null, "note": "cut"}
		var body: String = text.substr(0, at + 1)
		if c.parse(body) != OK:
			return {"cfg": null, "note": "parse"}
		return {"cfg": c, "note": "" if body.md5_text() == text.substr(at + 1 + FOOT.length()).strip_edges() else "edited"}
	if text.strip_edges() == "":
		return {"cfg": null, "note": "empty"}
	if c.parse(text) != OK or c.get_sections().is_empty():
		return {"cfg": null, "note": "parse"}
	return {"cfg": c, "note": ""}


## The ConfigFile of a file's text, or null when the text is damaged.
static func decode(text: String) -> ConfigFile:
	return inspect_text(text)["cfg"]


static func load_cfg(path: String) -> ConfigFile:
	return _try(path, Callable())[0]


## The file at path loaded and judged: [cfg or null, state, note].
static func _try(path: String, judge: Callable) -> Array:
	if not FileAccess.file_exists(path):
		return [null, "missing", ""]
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return [null, "locked", ""]   # there, but not readable right now: never "corrupt"
	var text: String = f.get_as_text()
	f.close()
	var info: Dictionary = inspect_text(text)
	var c: ConfigFile = info["cfg"]
	if c == null:
		return [null, "corrupt", String(info["note"])]
	var word: String = String(judge.call(c)) if judge.is_valid() else "ok"
	return [c if word == "ok" else null, word, String(info["note"])]


## Reads path (see the header). Nothing on disk is changed.
static func read(path: String, judge: Callable = Callable()) -> Dictionary:
	var out: Dictionary = {"cfg": null, "state": "missing", "from": path, "damaged": false, "note": ""}
	var main: Array = _try(path, judge)
	var state: String = String(main[1])
	out["state"] = state
	out["note"] = String(main[2])
	if state == "ok":
		out["cfg"] = main[0]
		return out
	if state != "missing" and state != "corrupt":
		return out   # intact, for another build (or locked): left alone, and no older backup in its place
	out["damaged"] = state == "corrupt"
	# the temp file of an interrupted write is the newest data; else the backup (a write cut after its first rename
	# leaves no file at path: its previous content is the .bak)
	for src: String in [path + TMP_EXT, path + BAK_EXT]:
		var t: Array = _try(src, judge)
		if String(t[1]) == "ok":
			out["cfg"] = t[0]
			out["state"] = "recovered"
			out["from"] = src
			return out
	return out


## Writes cfg to path through a temp file (see the header). OK, or the error that stopped it (the old file is intact).
## judge: the same judge as read(); it decides whether the file being replaced is a usable previous version (it becomes
## the backup) or something to set aside.
static func write(cfg: ConfigFile, path: String, judge: Callable = Callable()) -> Error:
	last_set_aside = ""
	var tmp: String = path + TMP_EXT
	var text: String = encode(cfg)
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(text)
	f.close()
	if FileAccess.get_file_as_string(tmp) != text:
		DirAccess.remove_absolute(_abs(tmp))
		return ERR_FILE_CORRUPT
	if stop_after == 1:
		return OK
	var bak: String = path + BAK_EXT
	var state: String = String(_try(path, judge)[1])
	var to_bak: bool = false
	if state == "locked":
		# the file cannot even be read: it may be a good save. Nothing replaces it; the caller tries again later
		DirAccess.remove_absolute(_abs(tmp))
		return ERR_FILE_CANT_WRITE
	if state == "ok":
		# a rename, not a copy: the previous save's bytes are on disk already and are not rewritten
		var e1: Error = DirAccess.rename_absolute(_abs(path), _abs(bak))
		if e1 != OK and FileAccess.file_exists(bak):
			DirAccess.remove_absolute(_abs(bak))   # where a rename does not replace an existing target
			e1 = DirAccess.rename_absolute(_abs(path), _abs(bak))
		if e1 != OK:
			DirAccess.remove_absolute(_abs(tmp))
			return e1
		to_bak = true
	elif state != "missing":
		if full():
			# damaged, or not this build's: out of the way under its own name, never deleted; the good backup stays
			last_set_aside = keep_aside(path, "corrupt" if state == "corrupt" else "other")
			if last_set_aside == "":
				DirAccess.remove_absolute(_abs(tmp))
				return ERR_FILE_CANT_WRITE
			print("SaveFile: %s was %s; kept as %s before the new save replaced it" % [path.get_file(), state, last_set_aside.get_file()])
		else:
			DirAccess.remove_absolute(_abs(path))   # headless: a test's throwaway file
	if stop_after == 2:
		return OK
	var err: Error = DirAccess.rename_absolute(_abs(tmp), _abs(path))
	if err != OK:
		if to_bak:
			DirAccess.rename_absolute(_abs(bak), _abs(path))   # the previous save goes back where it was
		return err
	if to_bak and not full():
		DirAccess.remove_absolute(_abs(bak))   # headless: tests leave no .bak beside their temp saves
	return OK


## Moves the file at path aside as path + ".<tag>_<date>" (never over an existing copy). The new path, "" on failure.
static func keep_aside(path: String, tag: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var base: String = "%s.%s_%s" % [path, tag, stamp()]
	var dest: String = base
	var n: int = 1
	while FileAccess.file_exists(dest):
		n += 1
		dest = "%s_%d" % [base, n]
	if DirAccess.rename_absolute(_abs(path), _abs(dest)) != OK:
		if not copy(path, dest):
			return ""
		DirAccess.remove_absolute(_abs(path))
	return dest


## "20261117_114502": the local date and time, for file names.
static func stamp() -> String:
	return Time.get_datetime_string_from_system().replace("-", "").replace(":", "").replace("T", "_")


static func copy(from: String, to: String) -> bool:
	if not FileAccess.file_exists(from):
		return false
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(from)
	var f: FileAccess = FileAccess.open(to, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bytes)
	f.close()
	return true
