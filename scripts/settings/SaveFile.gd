# File: res://scripts/settings/SaveFile.gd
# How the game's ConfigFile saves are written and read (Wave 7, stream system): the story save, progress.cfg,
# settings.cfg and the chapter files. What is IN the files is the caller's business; this only makes sure a crash, a
# power cut or a damaged file never costs the player their progress without a word.
#
#   SaveFile.write(cfg, path)
#       0. the text is the ConfigFile's own text between two comment lines: "; fptu-save 1" first and
#          "; end md5=<checksum of everything above>" last. ConfigFile ignores comments, so older builds read the file
#          as before and the content is unchanged; this build uses the pair to tell a complete file from a damaged one
#          (ConfigFile.load alone accepts a file cut in half, and even some garbage, without an error);
#       1. writes path + ".tmp" and reads it back (a truncated write, a full disk);
#       2. copies the current file to path + ".bak", but only when the current file is itself readable (a damaged file
#          never replaces a good backup);
#       3. renames the temp file over path.
#       At every moment there is a complete file on disk: the old one, the new temp, or both.
#
#   SaveFile.read(path, judge, repair) -> {"cfg": ConfigFile or null, "state": String, "kept": String, "from": String}
#       judge(cfg) -> "ok", "corrupt", or any other word for a file that is intact but not usable (the story save answers
#       "version:<n>" for another save version). An empty Callable accepts every complete file.
#       A file is complete when its checksum line matches; a file without the first comment line was written before
#       Wave 7 (or by ConfigFile.save) and is accepted when it parses and is not empty.
#       state "ok"         the file was read;
#             "missing"    no file (a missing file is never brought back from the backup: deleting a save deletes it);
#             "recovered"  the file was damaged, or only the temp file of an interrupted write was there: the temp file,
#                          else the backup, was read and (repair) put back as the file;
#             "corrupt"    damaged, and neither the temp file nor the backup could replace it: cfg is null;
#             other        the judge's word (for example "version:2"): cfg is null.
#       A damaged or unusable file is never deleted: with repair it is moved aside as path + ".corrupt_<date>" (or
#       ".<word>_<date>"), and "kept" is that path, for the message the player gets. repair = false (headless on the
#       owner's real files) touches nothing.
# Headless, backups and repairs are off unless SaveFile.headless_full is set (see it below).
# A damaged file makes ConfigFile print one engine error line ("ConfigFile parse error"); that line is the diagnosis and
# is expected in the logs of tests/test_save_safety.gd and tests/test_settings.gd.
class_name SaveFile
extends RefCounted

const TMP_EXT: String = ".tmp"
const BAK_EXT: String = ".bak"

## Headless (tests, bots) every save is a throwaway temp file: no .bak is left beside it and nothing is moved aside, so
## the many tests that save to temp files leave nothing behind. Tests of this file set it true to get the real behaviour.
static var headless_full: bool = false


## true when backups are kept and damaged files are repaired: always in the game, headless only on request.
static func full() -> bool:
	return headless_full or DisplayServer.get_name() != "headless"


const HEAD: String = "; fptu-save 1"
const FOOT: String = "; end md5="


static func _abs(path: String) -> String:
	return ProjectSettings.globalize_path(path)


## The file text of cfg: its ConfigFile text between the head line and the checksum line.
static func encode(cfg: ConfigFile) -> String:
	var body: String = HEAD + "\n" + cfg.encode_to_text()
	if not body.ends_with("\n"):
		body += "\n"
	return body + FOOT + body.md5_text() + "\n"


## The ConfigFile of a file's text, or null when the text is damaged (see the header for what counts as complete).
static func decode(text: String) -> ConfigFile:
	var c := ConfigFile.new()
	if text.begins_with(HEAD):
		var at: int = text.rfind("\n" + FOOT)
		if at < 0:
			return null
		var body: String = text.substr(0, at + 1)
		if body.md5_text() != text.substr(at + 1 + FOOT.length()).strip_edges():
			return null
		return c if c.parse(body) == OK else null
	if text.strip_edges() == "" or c.parse(text) != OK or c.get_sections().is_empty():
		return null
	return c


static func load_cfg(path: String) -> ConfigFile:
	return decode(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null


## Writes cfg to path through a temp file (see the header). OK, or the error that stopped it (the old file is intact).
static func write(cfg: ConfigFile, path: String) -> Error:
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
	if full() and load_cfg(path) != null:
		copy(path, path + BAK_EXT)
	var err: Error = DirAccess.rename_absolute(_abs(tmp), _abs(path))
	if err != OK:
		# the target could not be replaced by a rename (held open by something): write it in place instead
		if not copy(tmp, path):
			return err
		DirAccess.remove_absolute(_abs(tmp))
	return OK


## The file at path loaded and judged: [cfg or null, state].
static func _try(path: String, judge: Callable) -> Array:
	if not FileAccess.file_exists(path):
		return [null, "missing"]
	var c: ConfigFile = load_cfg(path)
	if c == null:
		return [null, "corrupt"]
	var word: String = String(judge.call(c)) if judge.is_valid() else "ok"
	return [c if word == "ok" else null, word]


static func read(path: String, judge: Callable = Callable(), repair: bool = true) -> Dictionary:
	var out: Dictionary = {"cfg": null, "state": "missing", "kept": "", "from": path}
	repair = repair and full()
	var main: Array = _try(path, judge)
	var state: String = String(main[1])
	if state == "ok":
		out["cfg"] = main[0]
		out["state"] = "ok"
		return out
	var tmp: String = path + TMP_EXT
	if state == "missing":
		# only an interrupted write leaves a temp file without the file itself: finish it
		var t: Array = _try(tmp, judge)
		if String(t[1]) == "ok":
			if repair:
				DirAccess.rename_absolute(_abs(tmp), _abs(path))
			out["cfg"] = t[0]
			out["state"] = "recovered"
			out["from"] = tmp
		return out
	if state != "corrupt":
		# intact but not usable here (another version): kept aside, never replaced by a backup
		out["state"] = state
		if repair:
			out["kept"] = keep_aside(path, state.get_slice(":", 0) + state.get_slice(":", 1))
		return out
	if repair:
		out["kept"] = keep_aside(path, "corrupt")
	for src: String in [tmp, path + BAK_EXT]:
		var t2: Array = _try(src, judge)
		if String(t2[1]) == "ok":
			if repair:
				copy(src, path)
			out["cfg"] = t2[0]
			out["state"] = "recovered"
			out["from"] = src
			return out
	out["state"] = "corrupt"
	return out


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
