# File: res://scripts/story/StoryChapters.gd
# Chapter select and cinematic gallery records (plan 2026-10-26-chapter-select.md), static helpers around two files:
#   user://story_unlocks.cfg  [unlocks] beats = [...], cines = [...]: every beat reached and every story cinematic started,
#                             across all playthroughs; it only grows (a rewind or a new story never removes anything);
#   user://story_chapters.cfg [chapters] <beat id> = var_to_str(StoryDirector.to_dict()): the full story state at the start
#                             of each replayable beat, the latest entry wins.
# A rewind backs the current save up to user://story_save_before_rewind.cfg, writes the beat's snapshot as the save and
# continues the story from it (the TIẾP TỤC path); restore_backup puts the backup back. Wave 7: that one backup is only
# replaced by a save that is at least as far in the story (a second rewind used to overwrite the first backup, losing the
# real progress), and every rewind or restore first drops a dated copy of the save into user://story_backups/ (never
# overwritten, never deleted by the game). The files are written through SaveFile (temp file, rename, .bak) and a damaged
# one is read from its backup. Settings (Giảm hù dọa...) live in
# GameFX and are never part of a snapshot. Old saves (no unlock file yet) are seeded once (ensure_seeded).
# W11 story2 (review B1): a save names its story (StoryDirector.story_id). A backup of another story is never offered or
# restored (backup_state), and it is never lost: new_story, and a rewind that needs its place, move it to the dated folder
# as story_before_rewind_<date>_<beat>.cfg, which prune_dated leaves alone (retire_backup).
# The real user:// files are never read or written headless: tests point the static paths at temp files.
# Beats added after players already had saves (INSERTED, e.g. the Day 2 drift duel d2_drift): an unlock file that
# reached the beat after one of them lists it unlocked, and its snapshot is derived from that next beat's snapshot (the
# same state, its own step, objective and time of day), so Chọn cảnh can rewind to it.
# Wave 3 ranks (plan 2026-10-30-w3-shared.md T9): the unlock file's [ranks] <beat id> = best letter mirrors every best
# rank ever recorded (record_ranks: only a better letter replaces one, it only grows); a rewind merges them back into the
# rewound state (merge_ranks) so it never loses a rank; chapters() rows carry "rank" ("" = none) for Chọn cảnh.
class_name StoryChapters
extends RefCounted

const UNLOCKS_PATH: String = "user://story_unlocks.cfg"
const CHAPTERS_PATH: String = "user://story_chapters.cfg"
const BACKUP_PATH: String = "user://story_save_before_rewind.cfg"
const REAL_SAVE_PATH: String = "user://story_save.cfg"
## Dated copies of the save, one per rewind / restore: story_save_<date>_<beat>_<why>.cfg.
const BACKUPS_DIR: String = "user://story_backups"
## How many dated copies the folder keeps (prune_dated).
const KEEP_DATED: int = 30
## Beat kinds listed in the chapter select (day starts are the dN_morning cine beats, choice beats are cine beats).
## Phase C: "lair" (a task inside the basement scene; its snapshot resumes at the marker that launches the scene).
## Wave 9: "free" (the daytime slot of Days 1 to 6; its row says what the slot was used for).
const REPLAY_KINDS: Array[String] = ["cine", "video", "stage", "mission", "fight", "horror", "lair", "free"]
const NEED_PLAY_LINE: String = "Chơi tới cảnh này một lần để mở"
## Beat -> the beat right after it, for beats inserted into the chain after release (old unlock files never saw them).
## Wave 9: the six daytime slots came before each day's first mission; w9-hearing: the cold open before d0_wake.
const INSERTED: Dictionary = {"d2_drift": "d2_bridge", "d1_free": "d1_stakeout", "d2_free": "d2_chase",
	"d3_free": "d3_sneak", "d4_free": "d4_canteen", "d5_free": "d5_stealth", "d6_free": "d6_shop", "d0_cold": "d0_wake"}
## Story cinematics of the gallery, in story order: [slot, day, title].
const GALLERY: Array = [
	["cold_open", 0, "7 ngày trước"],   # w9-hearing: the cold open (spec 17.3)
	["cine_d0_wake", 0, "Tôi là ai, đây là đâu?"],
	["cine_d0_brief", 0, "Mr.T nhờ coi thi"],
	["cine_d0_exam", 0, "Bằng chứng đầu tiên"],
	["cine_d0_midnight", 0, "Nửa đêm ở BE6"],
	["ai_intro", 0, "TOANG!"],
	["cine_day_start", 1, "Một ngày mới"],
	["cine_d1_intro", 1, "Hẹn ở cổng trường"],
	["seg_d1_brawl", 1, "Ba shipper"],
	["cine_d1_corridor", 1, "Hành lang tối"],
	["cine_d1_choice", 1, "Phúc thú nhận"],
	["cine_d1_choice_cover", 1, "Bao che cho Phúc"],
	["cine_d1_choice_report", 1, "Báo cho Mr.T"],
	["cine_d1", 1, "Sói Xám"],
	["cine_d2_intro", 2, "Anh Duy dò đường Bầy Sói"],
	["seg_d2_boss", 2, "Sói Xám"],
	["cine_d2", 2, "Trói Sói Xám"],
	["night_lift13", 2, "Đêm: Tầng 13"],   # w5-complete: the night secrets (StoryNightSecrets) from the day they open
	["cine_d3_intro", 3, "Đêm về bến container"],
	["cine_d3_mannequins", 3, "Container bí ẩn"],
	["seg_d3_boss", 3, "Xe nâng của Alexander"],
	["cine_d3", 3, "Tên dài nhất bến"],
	["night_ghost_boat", 3, "Đêm: Thuyền ma"],
	["cine_d4_intro", 4, "Nằm vùng căn tin"],
	["cine_d4_stare", 4, "Giờ đóng cửa"],
	["seg_d4_brawl", 4, "Bầy cừu"],
	["cine_d4", 4, "Dolly khai"],
	["cine_d5_intro", 5, "USB Za Mẫn Labs"],
	["cine_d5_monitors", 5, "Năm mươi màn hình"],
	["cine_d5_choice", 5, "Lời mời của Za Mẫn"],
	["cine_d5_choice_accept", 5, "Nhận lời"],
	["cine_d5_choice_refuse", 5, "Từ chối"],
	["seg_d5_boss", 5, "Katana mua trên mạng"],
	["cine_d5", 5, "Dòng tiền"],
	["end_c", 5, "Kết C: Kẻ phản diện mới"],
	# Day 6 (w4-day6)
	["cine_d6_intro", 6, "Shipper màu hồng"],
	["cine_d6_caught", 6, "Còn cái nịt"],
	["seg_d6_chase", 6, "Rượt ca nô"],
	["cine_d6_choice", 6, "Vali tiền ướt"],
	["cine_d6_choice_take", 6, "Nhận vali"],
	["cine_d6_choice_refuse", 6, "Từ chối"],
	["ai_reveal", 6, "Lọ Academy"],
	# Day 7 (w4-day7)
	["cine_d7_intro", 7, "Còn 1 ngày"],
	["cine_d7_monologue", 7, "Mọi thứ đều nằm trong kế hoạch"],
	["seg_d7_phase2", 7, "Có điện rồi"],
	["seg_d7_finisher", 7, "Đòn chân kẹp cổ số 21"],
	# --- Endings (w4-endings): the Day 7 ending cinematics (the ending gallery plays each ending's whole sequence) ---
	["end_a", 7, "Kết A: Minh oan trọn vẹn"],
	["ai_true_end", 7, "Kết A: Tấm biển sập"],
	["end_b", 7, "Kết B: Thắng nhưng mất bạn"],
	["end_d", 7, "Kết D: Minh oan nửa vời"],
	["end_e", 7, "Kết E: Còn cái nịt"],
	["end_f", 7, "Kết F: Học thật, đậu thật"],
]

static var unlocks_path: String = UNLOCKS_PATH
static var chapters_path: String = CHAPTERS_PATH
static var backup_path: String = BACKUP_PATH
## Folder of the dated copies. "" = BACKUPS_DIR while backup_path is the real one, and no dated copies otherwise (tests
## that point backup_path at a temp file write none unless they set this too).
static var backups_dir: String = ""
## The last restore_backup put back a finished story (ending C): it is restored but does not continue.
static var last_restore_finished: bool = false


## true for the owner's real files in a run that may not use them (headless, or a --script run outside the launcher's
## sandbox: SaveFile.user_files_ok). Bots, tests and tools never read or write them.
static func _guarded(path: String) -> bool:
	return path in [UNLOCKS_PATH, CHAPTERS_PATH, BACKUP_PATH, REAL_SAVE_PATH] and not SaveFile.user_files_ok()


## The file at path (an empty ConfigFile when there is none). A damaged file is read from its backup; it stays where it
## is until the next write sets it aside (SaveFile).
static func _load(path: String) -> ConfigFile:
	if _guarded(path) or not (FileAccess.file_exists(path) or FileAccess.file_exists(path + SaveFile.TMP_EXT)):
		return ConfigFile.new()
	var r: Dictionary = SaveFile.read(path)
	_unread[path] = String(r["state"]) == "locked"
	var cfg: ConfigFile = r["cfg"]
	return cfg if cfg != null else ConfigFile.new()


## Paths whose last _load could not open the file (held by another program). What was loaded is then empty, so writing
## it back would replace a good file with almost nothing: _save skips the write.
static var _unread: Dictionary = {}


static func _save(cfg: ConfigFile, path: String) -> void:
	if bool(_unread.get(path, false)):
		return
	SaveFile.write(cfg, path)


# ---------------------------------------------------------------------------
# Beats
# ---------------------------------------------------------------------------
static func is_replayable(id: String) -> bool:
	return String(StoryMissions.beat(id).get("kind", "")) in REPLAY_KINDS


## The beat chain from the first beat, following "next".
static func chain() -> Array[String]:
	var out: Array[String] = []
	var cur: String = StoryMissions.first_beat()
	while cur != "" and not (cur in out):
		out.append(cur)
		cur = String(StoryMissions.beat(cur).get("next", ""))
	return out


static func day_header(day: int) -> String:
	return "Ngày %d · %s" % [day, StoryMissions.DAY_TITLES[clampi(day, 0, StoryMissions.DAY_TITLES.size() - 1)]]


# ---------------------------------------------------------------------------
# Unlocks
# ---------------------------------------------------------------------------
static func unlocked_beats() -> Array:
	var have: Array = _load(unlocks_path).get_value("unlocks", "beats", [])
	for id: String in INSERTED.keys():
		if not (id in have) and String(INSERTED[id]) in have:
			have.append(id)   # an old file reached the beat after it
	return have


static func unlocked_cines() -> Array:
	return _load(unlocks_path).get_value("unlocks", "cines", [])


static func is_beat_unlocked(id: String) -> bool:
	return id in unlocked_beats()


static func is_cine_unlocked(slot: String) -> bool:
	return slot in unlocked_cines()


## true when at least one chapter (replayable beat) is unlocked: the main menu button shows.
static func has_unlocks() -> bool:
	for id: Variant in unlocked_beats():
		if is_replayable(String(id)):
			return true
	return false


static func mark_beat(id: String) -> void:
	_add_unlocks([id], [])


static func mark_cine(slot: String) -> void:
	_add_unlocks([], [slot])


## Adds beats / slots to the unlock file; it is written only when something is new.
static func _add_unlocks(beats: Array, cines: Array) -> void:
	if _guarded(unlocks_path):
		return
	var cfg: ConfigFile = _load(unlocks_path)
	var changed: bool = false
	for pair: Array in [["beats", beats], ["cines", cines]]:
		var have: Array = cfg.get_value("unlocks", String(pair[0]), [])
		for v: Variant in pair[1]:
			if String(v) != "" and not (String(v) in have):
				have.append(String(v))
				changed = true
		cfg.set_value("unlocks", String(pair[0]), have)
	if changed or not FileAccess.file_exists(unlocks_path):
		_save(cfg, unlocks_path)


# ---------------------------------------------------------------------------
# Wave 3 ranks
# ---------------------------------------------------------------------------
## Every best rank in the unlock file {beat id: letter}.
static func best_ranks() -> Dictionary:
	var cfg: ConfigFile = _load(unlocks_path)
	var out: Dictionary = {}
	if cfg.has_section("ranks"):
		for k: String in cfg.get_section_keys("ranks"):
			var l: String = String(cfg.get_value("ranks", k, ""))
			if l in StoryRank.LETTERS:
				out[k] = l
	return out


static func best_rank(id: String) -> String:
	return String(best_ranks().get(id, ""))


## Mirrors ranks {beat id: letter} into the unlock file: a letter is written only when it beats the stored one.
static func record_ranks(rk: Dictionary) -> void:
	if _guarded(unlocks_path) or rk.is_empty():
		return
	var cfg: ConfigFile = _load(unlocks_path)
	var changed: bool = false
	for k: Variant in rk.keys():
		var l: String = String(rk[k])
		if StoryRank.better(l, String(cfg.get_value("ranks", String(k), ""))):
			cfg.set_value("ranks", String(k), l)
			changed = true
	if changed:
		_save(cfg, unlocks_path)


## The unlock file's best ranks merged into StoryDirector.ranks (the better letter wins).
static func merge_ranks(sd: Node) -> void:
	if sd == null or not ("ranks" in sd):
		return
	var cur: Dictionary = sd.get("ranks")
	var best: Dictionary = best_ranks()
	for k: Variant in best.keys():
		cur[k] = StoryRank.best_of(String(cur.get(k, "")), String(best[k]))
	sd.set("ranks", cur)


# ---------------------------------------------------------------------------
# w4-endings: the ending gallery
# ---------------------------------------------------------------------------
## Endings ever reached, in A-F order (the unlock file's [endings] reached; it only grows).
static func reached_endings() -> Array[String]:
	var have: Array = _load(unlocks_path).get_value("endings", "reached", [])
	var out: Array[String] = []
	for x: String in StoryEndings.IDS:
		if x in have:
			out.append(x)
	return out


## StoryDirector.finish_story: ending x is reached (and its cinematics count as seen for XEM LẠI PHIM).
static func record_ending(x: String) -> void:
	if _guarded(unlocks_path) or not StoryEndings.has(x):
		return
	var cfg: ConfigFile = _load(unlocks_path)
	var have: Array = cfg.get_value("endings", "reached", [])
	if x in have:
		return
	have.append(x)
	cfg.set_value("endings", "reached", have)
	_save(cfg, unlocks_path)
	_add_unlocks([], StoryEndings.slots(x))


## The KẾT THÚC tab: {id, title, line, unlocked} for A-F.
static func endings() -> Array[Dictionary]:
	var have: Array[String] = reached_endings()
	var out: Array[Dictionary] = []
	for x: String in StoryEndings.IDS:
		out.append({"id": x, "title": StoryEndings.title(x), "line": StoryEndings.line(x), "unlocked": x in have})
	return out


# ---------------------------------------------------------------------------
# Snapshots
# ---------------------------------------------------------------------------
static func snapshot(id: String) -> Dictionary:
	var v: Variant = str_to_var(String(_load(chapters_path).get_value("chapters", id, "")))
	if v is Dictionary and (v as Dictionary).has("step"):
		return v
	return derived_snapshot(id) if INSERTED.has(id) else {}


## An inserted beat's state rebuilt from the next beat's snapshot: nothing happens between them but the beat itself, so
## only the step, the objective and the time of day change. {} without that snapshot.
static func derived_snapshot(id: String) -> Dictionary:
	var nxt: Dictionary = snapshot(String(INSERTED.get(id, ""))) if INSERTED.has(id) else {}
	if nxt.is_empty():
		return {}
	var b: Dictionary = StoryMissions.beat(id)
	var d: Dictionary = nxt.duplicate(true)
	var who: String = String((d.get("protagonist", {}) as Dictionary).get("name", "")) if d.get("protagonist", {}) is Dictionary else ""
	if who == "":
		who = StoryUtil.DEFAULT_NAME
	d["step"] = id
	d["day"] = int(b.get("day", d.get("day", 0)))
	d["tod"] = String(b.get("tod", d.get("tod", "night")))
	d["objective"] = String(b.get("objective", "")).replace("{name}", who)
	d["spawn"] = null
	if String(b.get("kind", "")) == "free" and d.get("week") is Dictionary:
		# Wave 9: the next beat's state has the day's slot spent; at the free beat's start it is not
		var w: Dictionary = d["week"]
		var n: int = int(d["day"])
		if w.get("slots") is Dictionary:
			var slots: Dictionary = w["slots"]
			var use: String = String(slots.get(n, "")) if slots.get(n, "") is String else ""
			slots.erase(n)
			if use.begins_with("ally:") and w.get("hangouts") is Array and not slots.values().has(use):
				(w["hangouts"] as Array).erase(use.trim_prefix("ally:"))   # (that day's hangout, unless another day had it too)
		if w.get("classes") is Array:
			var keep: Array = []
			for c: Variant in w["classes"]:
				if not (c is Dictionary and int((c as Dictionary).get("day", -1)) == n):
					keep.append(c)
			w["classes"] = keep
	return d


## Wave 9: a free beat's row, "Ban ngày tự do · Vovinam cấp 2 · hạng A": what the slot went to, read from the next
## beat's snapshot (the title alone when that is not known).
static func free_row_title(id: String) -> String:
	var b: Dictionary = StoryMissions.beat(id)
	var t: String = String(b.get("title", ""))
	var nxt: Dictionary = snapshot(String(INSERTED.get(id, ""))) if INSERTED.has(id) else {}
	var w: Variant = nxt.get("week", null)
	if not (w is Dictionary) or not ((w as Dictionary).get("slots") is Dictionary):
		return t
	var use: Variant = ((w as Dictionary)["slots"] as Dictionary).get(int(b.get("day", -1)), "")
	return t + " · " + StoryWeek.use_text(String(use)) if use is String and String(use) != "" else t


static func save_snapshots(snaps: Dictionary) -> void:
	if _guarded(chapters_path) or snaps.is_empty():
		return
	var cfg: ConfigFile = _load(chapters_path)
	for id: Variant in snaps.keys():
		cfg.set_value("chapters", String(id), var_to_str(snaps[id]))
	_save(cfg, chapters_path)


## StoryDirector._enter, after the step is set: the beat counts as reached; a replayable beat stores the state as it is
## at its start (the evidence and flags of the beats before it, its tod, objective and texts).
static func on_enter(sd: Node, id: String) -> void:
	if sd == null or _guarded(unlocks_path):
		return
	mark_beat(id)
	if is_replayable(id):
		save_snapshots({id: sd.call("to_dict")})


# ---------------------------------------------------------------------------
# Rewind
# ---------------------------------------------------------------------------
static func has_backup(sd: Node) -> bool:
	return not backup_state(sd).is_empty()


## The "before rewind" backup of the story that is running (or saved), {} when there is none or it is another story's.
## With no story at all (the save is gone or cannot be read) the backup is all that is left, so it is offered.
static func backup_state(sd: Node) -> Dictionary:
	if sd == null or _guarded(backup_path):
		return {}
	var held: Dictionary = sd.call("read_save", backup_path, false)
	if held.is_empty():
		return {}
	var mine: String = current_story_id(sd)
	return held if mine == "" or mine == story_id_of(held) else {}


## The story in play, else the saved one's, "" = none.
static func current_story_id(sd: Node) -> String:
	if bool(sd.get("active")) and String(sd.get("story_id")) != "":
		return String(sd.get("story_id"))
	var cur: Dictionary = sd.call("read_save", String(sd.get("save_path")), false)
	return "" if cur.is_empty() else story_id_of(cur)


static func new_story_id() -> String:
	var rng := RandomNumberGenerator.new()   # its own: the global one may be seeded (sims, tests)
	rng.randomize()
	return "%s-%08x" % [SaveFile.stamp(), rng.randi()]


## The story id of a saved state. A state from before the ids: one made from the protagonist (chosen once per story, never
## changed), always the same for the same character, so an old save and its old backup still belong together.
static func story_id_of(state: Dictionary) -> String:
	var s: String = str(state.get("story_id", ""))
	if s != "":
		return s
	var pr: Dictionary = state.get("protagonist", {}) if state.get("protagonist", {}) is Dictionary else {}
	var look: PackedStringArray = PackedStringArray()
	for k: String in ["name", "female", "variant", "hair_style", "hair_color", "skin"]:
		look.append(str(pr.get(k, "")))
	return "old-" + "|".join(look).md5_text().substr(0, 12)


## Moves the "before rewind" backup out of the way, into the dated folder under a name prune_dated never touches. true when
## its place is free (or its content is safe in the folder); false = it could not be kept, and it stays where it is.
static func retire_backup() -> bool:
	if _guarded(backup_path):
		return true
	var src: String = backup_path
	if not FileAccess.file_exists(src):
		src = backup_path + SaveFile.TMP_EXT
		if not FileAccess.file_exists(src):
			return true
	var dir: String = dated_dir()
	if dir == "" and not SaveFile.full():
		_drop_backup()   # headless without a dated folder: a test's throwaway file
		return true
	if dir != "":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
		var cfg: ConfigFile = SaveFile.load_cfg(src)
		var data: Variant = str_to_var(String(cfg.get_value("story", "data", ""))) if cfg else null
		var at: String = String((data as Dictionary).get("step", "x")).validate_filename() if data is Dictionary else "x"
		var base: String = "%s/story_before_rewind_%s_%s" % [dir, SaveFile.stamp(), at]
		var dest: String = base + ".cfg"
		var n: int = 1
		while FileAccess.file_exists(dest):
			n += 1
			dest = "%s_%d.cfg" % [base, n]
		if SaveFile.copy(src, dest) and FileAccess.get_file_as_bytes(dest) == FileAccess.get_file_as_bytes(src):
			_drop_backup()
			return true
	return SaveFile.keep_aside(src, "other") != ""


static func _drop_backup() -> void:
	for p: String in [backup_path, backup_path + SaveFile.TMP_EXT]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## Writes the save that read_save really reads (the file, or its .bak / .tmp when it is damaged) as the "before rewind"
## backup: a temp file, checked, then renamed. false = nothing changed, the old backup is still there. (Not SaveFile.write:
## its .bak would come back as a backup once this one is used up.)
static func _write_backup(sd: Node, save: String) -> bool:
	var cfg: ConfigFile = SaveFile.read(save, Callable(sd, "_judge_save"))["cfg"]
	if cfg == null:
		return false
	var text: String = SaveFile.encode(cfg)
	var tmp: String = backup_path + SaveFile.TMP_EXT
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	if FileAccess.get_file_as_string(tmp) != text:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
		return false
	if FileAccess.file_exists(backup_path) and DirAccess.remove_absolute(ProjectSettings.globalize_path(backup_path)) != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
		return false
	# cut here, the backup is read from the temp file (SaveFile.read)
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(backup_path)) == OK


## true when `cur`, at the same beat as `held`, lacks a piece of evidence or a flag that `held` has.
static func _poorer(cur: Dictionary, held: Dictionary) -> bool:
	for e: Variant in held.get("evidence", []):
		if not e in cur.get("evidence", []):
			return true
	var have: Dictionary = cur.get("flags", {})
	var had: Dictionary = held.get("flags", {})
	for k: Variant in had:
		if had[k] is bool and had[k] and not (have.get(k) is bool and have[k]):
			return true
	return false


## How far a saved state is in the story: the day first, then the place of its beat in the chain. A finished story is
## the furthest.
static func progress_of(state: Dictionary) -> int:
	if state.is_empty():
		return -1
	if String(state.get("ending", "")) != "":
		return 1000000
	var idx: int = chain().find(StoryMissions.migrate(String(state.get("step", ""))))
	return int(state.get("day", 0)) * 1000 + maxi(idx, 0)


## The folder of the dated copies right now ("" = none are written).
static func dated_dir() -> String:
	if backups_dir != "":
		return backups_dir
	return BACKUPS_DIR if backup_path == BACKUP_PATH else ""


## Copies the save file into the dated folder before something overwrites it (why: "rewind" / "restore"). The copy's
## path, "" when none was made. The game never deletes these.
static func keep_dated_copy(save: String, state: Dictionary, why: String) -> String:
	var dir: String = dated_dir()
	if dir == "" or state.is_empty() or (dir == BACKUPS_DIR and not SaveFile.user_files_ok()):
		return ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var base: String = "%s/story_save_%s_%s_%s" % [dir, SaveFile.stamp(), String(state.get("step", "x")).validate_filename(), why]
	var dest: String = base + ".cfg"
	var n: int = 1
	while FileAccess.file_exists(dest):
		n += 1
		dest = "%s_%d.cfg" % [base, n]
	if not FileAccess.file_exists(save):
		save += SaveFile.BAK_EXT        # a write cut between its two renames: the save is its .bak
	if not SaveFile.copy(save, dest):
		return ""
	prune_dated(dir)
	return dest


## The newest KEEP_DATED dated copies stay in `dir`; older story_save_*.cfg files there are removed (every rewind and
## restore adds one, so the folder grew without end). Only those: a file set aside as damaged (.corrupt_*, .other_*)
## or anything else in the folder is never touched. The names start with the stamp, so name order is age order.
static func prune_dated(dir: String) -> void:
	var names: PackedStringArray = PackedStringArray()
	for f: String in DirAccess.get_files_at(dir):
		if f.begins_with("story_save_") and f.ends_with(".cfg"):
			names.append(f)
	if names.size() <= KEEP_DATED:
		return
	names.sort()
	for i: int in range(names.size() - KEEP_DATED):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir + "/" + names[i]))


## Rewinds to beat `id`: the current save is kept (a dated copy, and the "before rewind" backup unless that already
## holds a save further in the story, or one at the same beat with something this one lacks), the beat's snapshot becomes
## the save and the story continues from it like TIẾP TỤC. false without a snapshot, or when a file cannot be written (the
## story and its save stay as they are).
## from_card: CHƠI LẠI on the results card of a rewound story (reviews B2, M6). The real progress is in the backup already:
## it is never written here, and no dated copy is made of a run that is about to be played again.
static func rewind(sd: Node, id: String, from_card: bool = false) -> bool:
	var snap: Dictionary = snapshot(id)
	var save: String = String(sd.get("save_path")) if sd else ""
	if snap.is_empty() or save == "" or _guarded(save) or _guarded(backup_path):
		return false
	var cur: Dictionary = sd.call("read_save", save)
	var held: Dictionary = sd.call("read_save", backup_path, false)
	# the snapshots are shared by every story: the rewound state goes on as the story that was rewound
	var mine: String = story_id_of(cur) if not cur.is_empty() else story_id_of(held if not held.is_empty() else snap)
	if from_card and (held.is_empty() or story_id_of(held) != mine):
		return false
	if not cur.is_empty() and not from_card:
		if held.is_empty() or story_id_of(held) != mine:
			if not retire_backup():      # another story's, or one this build cannot read
				return false
			held = {}
		keep_dated_copy(save, cur, "rewind")
		# rewinding again from an already rewound story must not replace the backup of the real progress
		var ahead: int = progress_of(cur) - progress_of(held)
		if (ahead > 0 or (ahead == 0 and not _poorer(cur, held))) and not _write_backup(sd, save):
			return false
	if not snap.has("week"):
		snap = sd.call("migrate_dict", snap, 1)   # Wave 9: a snapshot from before the week (the legacy Ending F rule)
	var before: Dictionary = sd.call("to_dict")
	var was_active: bool = bool(sd.get("active"))
	sd.call("from_dict", snap)
	sd.set("story_id", mine)
	merge_ranks(sd)                          # a rewind never loses a rank
	sd.set("active", true)
	if not bool(sd.call("save_game")):
		sd.call("from_dict", before)
		sd.set("active", was_active)
		return false
	return bool(sd.call("continue_story"))


## "QUAY VỀ TIẾN ĐỘ TRƯỚC KHI TUA": the backup becomes the save again and the story continues from it. The backup is only
## removed once the story runs (review M5), a finished one once its save reads back; until then it can be tried again.
static func restore_backup(sd: Node) -> bool:
	if not has_backup(sd):
		return false
	var save: String = String(sd.get("save_path"))
	if _guarded(save):
		return false
	keep_dated_copy(save, sd.call("read_save", save, false), "restore")   # the progress played since the rewind is not lost either
	# through SaveFile.write: a save at the path that this build cannot read (damaged, another version) is set aside
	# under its own name before the backup takes its place, never overwritten
	if not bool(sd.call("replace_save_from", backup_path)):
		return false
	last_restore_finished = String((sd.call("read_save", save) as Dictionary).get("ending", "")) != ""
	if last_restore_finished:
		sd.call("reset_state")   # a finished story (ending C) is back as the save; it does not continue (Chọn cảnh rewinds it)
	elif not bool(sd.call("continue_story")):
		return false
	_drop_backup()
	return true


# ---------------------------------------------------------------------------
# Lists for the UI
# ---------------------------------------------------------------------------
## Every replayable beat of the chain in story order: {id, day, title, state: "open" | "need_play" | "locked", rank}.
static func chapters() -> Array[Dictionary]:
	var beats: Array = unlocked_beats()
	var snaps: ConfigFile = _load(chapters_path)
	var rk: Dictionary = best_ranks()
	var out: Array[Dictionary] = []
	for id: String in chain():
		var b: Dictionary = StoryMissions.beat(id)
		if not (String(b.get("kind", "")) in REPLAY_KINDS):
			continue
		var state: String = "locked"
		if id in beats:
			state = "open" if snaps.has_section_key("chapters", id) or (INSERTED.has(id) and not snapshot(id).is_empty()) else "need_play"
		var title: String = free_row_title(id) if String(b.get("kind", "")) == "free" else String(b["title"])
		out.append({"id": id, "day": int(b["day"]), "title": title, "state": state, "rank": String(rk.get(id, ""))})
	return out


## The gallery slots: {slot, day, title, unlocked}.
static func gallery() -> Array[Dictionary]:
	var have: Array = unlocked_cines()
	var out: Array[Dictionary] = []
	for row: Array in GALLERY:
		out.append({"slot": String(row[0]), "day": int(row[1]), "title": String(row[2]), "unlocked": String(row[0]) in have})
	return out


static func gallery_title(slot: String) -> String:
	for row: Array in GALLERY:
		if String(row[0]) == slot:
			return String(row[2])
	return slot


# ---------------------------------------------------------------------------
# Old saves
# ---------------------------------------------------------------------------
## Saves from before this feature have no unlock file: unlock the chain up to and including the save's beat (and the
## cinematics of the beats before it), store the save itself as that beat's snapshot and a best-effort snapshot for every
## earlier replayable beat. Does nothing once the unlock file exists. true when it seeded.
static func ensure_seeded(save: Dictionary) -> bool:
	if save.is_empty() or _guarded(unlocks_path) or _guarded(chapters_path) or FileAccess.file_exists(unlocks_path):
		return false
	var cur: String = StoryMissions.migrate(String(save.get("step", "")))
	var ch: Array[String] = chain()
	var idx: int = ch.find(cur)
	if idx < 0:
		_add_unlocks([cur], [])
		return true
	var beats: Array = ch.slice(0, idx + 1)
	var flags: Dictionary = save.get("flags", {}) if save.get("flags", {}) is Dictionary else {}
	var choices: Dictionary = save.get("choices", {}) if save.get("choices", {}) is Dictionary else {}
	var cines: Array = []
	for i: int in idx:
		if ch[i] == "d0_cold":
			continue   # w9-hearing: an old save never saw the cold open; its gallery row stays locked (as for an unlock file)
		for s: String in _beat_cines(StoryMissions.beat(ch[i]), choices):
			if not (s in cines):
				cines.append(s)
	var cb: Dictionary = StoryMissions.beat(cur)
	if cb.has("intro") and bool(flags.get("intro_" + String(cb["intro"]), false)):
		cines.append(String(cb["intro"]))
	_add_unlocks(beats, cines)
	var snaps: Dictionary = {}
	for i2: int in idx:
		if is_replayable(ch[i2]):
			snaps[ch[i2]] = best_effort(save, ch[i2])
	if is_replayable(cur):
		var own: Dictionary = save.duplicate(true)
		own["step"] = cur
		snaps[cur] = own
	save_snapshots(snaps)
	return true


## Cinematic slots a completed beat played: its slot (a branch tail only when the choice is known), intro and "after".
static func _beat_cines(b: Dictionary, choices: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if String(b.get("kind", "")) in ["cine", "video"]:
		var by: Dictionary = b.get("slot_by_choice", {})
		if by.is_empty():
			out.append(String(b.get("slot", "")))
		else:
			var key: String = String(choices.get(String(by.get("id", "")), ""))
			if key != "" and key != "id" and by.has(key):
				out.append(String(by[key]))
	for k: String in ["intro", "after"]:
		if b.has(k):
			out.append(String(b[k]))
	var known: Array[String] = []
	for row: Array in GALLERY:
		if String(row[0]) in out:
			known.append(String(row[0]))
	return known


## The state at the start of beat `id` rebuilt from a later save: the save's protagonist; the beat's day, tod, objective;
## the texts of the beats up to it; evidence, beat flags, intro flags and choices of the beats completed before it only
## (and only what the save has). A side marker's evidence (E2) counts only when its window closed before the beat, else
## the side is offered again (its flag is left out too). E5 and the d4 catch flags only after the horror beat.
static func best_effort(save: Dictionary, id: String) -> Dictionary:
	var ch: Array[String] = chain()
	var idx: int = ch.find(id)
	var b: Dictionary = StoryMissions.beat(id)
	var have: Array = save.get("evidence", [])
	var flags_now: Dictionary = save.get("flags", {}) if save.get("flags", {}) is Dictionary else {}
	var choices_now: Dictionary = save.get("choices", {}) if save.get("choices", {}) is Dictionary else {}
	var pr: Dictionary = (save.get("protagonist", {}) as Dictionary).duplicate(true) if save.get("protagonist", {}) is Dictionary else {}
	var who: String = String(pr.get("name", ""))
	if who == "":
		who = StoryUtil.DEFAULT_NAME
	var evidence: Array[String] = []
	var flags: Dictionary = {}
	var choices: Dictionary = {"phuc": "", "zaman_offer": "", "bribe": ""}
	var texts: Array[Dictionary] = []
	var sides_open: Array[String] = []   # side ids still offered at `id` or later
	for j: int in range(maxi(idx, 0), ch.size()):
		for sd2: Dictionary in StoryMissions.beat(ch[j]).get("side", []):
			sides_open.append(String(sd2.get("id", "")))
	var day: int = int(b.get("day", 0))
	for i: int in range(0, maxi(idx, 0) + 1):
		var bb: Dictionary = StoryMissions.beat(ch[i])
		var done: bool = i < idx
		for t: Array in bb.get("texts", []):
			texts.append({"from": String(t[0]), "text": String(t[1]).replace("{name}", who), "day": int(bb.get("day", 0)),
				"read": done})
		if not done:
			continue
		if bb.has("evidence") and String(bb["evidence"]) in have:
			evidence.append(String(bb["evidence"]))
		if bb.has("flag"):
			flags[String(bb["flag"])] = true
		for fk: Variant in (bb.get("flag_by_info", {}) as Dictionary).values():   # Phase C: d3_all_crates (E4)
			if bool(flags_now.get(String(fk), false)):
				flags[String(fk)] = true
		if bb.has("intro"):
			flags["intro_" + String(bb["intro"])] = true
		if bb.has("choice"):
			choices[String(bb["choice"])] = String(choices_now.get(String(bb["choice"]), ""))
		if String(bb.get("kind", "")) == "horror":
			if "E5" in have:
				evidence.append("E5")
			for k: String in ["d4_catches", "d4_caught"]:
				if flags_now.has(k):
					flags[k] = flags_now[k]
		for side: Dictionary in bb.get("side", []):
			var sid: String = String(side.get("id", ""))
			if sid in sides_open or not bool(flags_now.get(sid, false)) or flags.has(sid):
				continue
			flags[sid] = true
			if side.has("evidence") and String(side["evidence"]) in have:
				evidence.append(String(side["evidence"]))
	for f: Variant in flags_now.keys():
		var fs: String = String(f)
		if fs.begins_with("night_photo_d") and int(fs.substr(13)) < day:
			flags[fs] = flags_now[f]
	var ordered: Array[String] = []
	for e: String in StoryMissions.EVIDENCE_IDS:
		if e in evidence:
			ordered.append(e)
	return {"active": true, "day": day, "tod": String(b.get("tod", "morning")), "step": id, "evidence": ordered,
		"choices": choices, "flags": flags, "protagonist": pr, "texts": texts,
		"objective": String(b.get("objective", "")).replace("{name}", who), "spawn": null, "seeded": true}
