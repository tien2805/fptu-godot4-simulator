# File: res://scripts/progress/Progress.gd
# One unlock registry and one save file for everything the player owns, learned, ticked or counted (Wave 8 step 0,
# spec 2026-11-17-waves-8-9-master-design.md section 2.1). Static functions over one ConfigFile, in the style of
# StoryChapters and SideRecords.
#
# File `path` (default user://profile.cfg), written only through SaveFile.write:
#   [meta]   version = 1, seeded = true
#   [unlock] <id> = true                    "perk.vovinam_1", "ally.phuc_2", "outfit.pijama", "toy.banana", ...
#   [level]  <id> = int                     "class.vovinam", "ally.linh", "bike.po" ... (only grows; clamped to a max)
#   [done]   <group> = PackedStringArray    ticked ids per group: "prank", "card", "card_returned", "milestone" ...
#   [stat]   <key> = float                  "km_ridden", "best_chain", "cv_earned", "cv_spent" ...
#   [equip]  <slot> = id                    "outfit", "hat", "underglow", "toy_1" ...
#   [paid]   <source id> = rank             the best rank already paid for a source: "story.<beat id>", "side.<id>"
#
# The wallet is NOT here: StageManager.wallet / earn / spend (progress.cfg) stay the one wallet; earn() and spend() below
# go through them and only count the totals. Side records, mission ranks and stage bests stay in their own files too.
#
# Rules: nothing is ever removed or lowered; unknown ids in an edited file are kept and ignored; a level is clamped to
# the maximum registered with set_max_level; values of the wrong type read as "not there". unlock / mark / set_level /
# equip / pay_once save at once; add_stat / max_stat save at most once every STAT_SAVE_S (and on quit).
#
# Guard: the real file is used only where SaveFile.user_files_ok() says the run may touch the owner's files (the game,
# or a windowed --script inside the gdtest / shots sandbox). Anywhere else (headless tests, bots, a --script started by
# hand) the registry on the real path lives in memory only: it starts empty, works for the whole run and is never read
# from or written to disk. Tests point `path` at a temp file (tests/support/tmp_user.gd) to test the disk side.
#
# First load (no file at all, no temp, no backup): seed_from_old() fills [paid] from the ranks already recorded (the
# story ranks of StoryChapters.best_ranks that StoryRank ranks, the side records of SideRecords), so past missions do not
# pay again, and pays ONE catch-up of CATCHUP_MISSION CV per mission rank and CATCHUP_SIDE CV per side record, with the
# toast T_CATCHUP. A damaged file with no usable backup is re-seeded WITHOUT the catch-up (it was paid once already).
# Fix round: money only moves after the file that remembers it is on disk. The catch-up is paid only after the seeded
# file was written, and pay_once only after its [paid] line was written (else it puts the old line back and pays 0).
# A seed is not even tried while story_unlocks.cfg cannot be read (held by another program, damaged, another build's):
# the registry then works in memory ("locked") and the next launch seeds. When a write fails the registry stays in
# memory for the run ("unsaved") and pays nothing more; the next launch tries again.
# When: call Progress.load_now() at a calm point (MainMenu._ready and FreeRoam._ready do), so the first load, the
# catch-up and its toast never land in the middle of a fight. The catch-up toast waits in the queue (take_toasts).
#
# Toasts: earn() queues "+N Cóc Vàng · <reason>" (toast_text). A toast UI (Wave 8 stream world) calls take_toasts() when
# it is built and again on the bus signal toast(text); each text is handed out once (the catch-up can be paid on the
# main menu, before any toast UI exists).
#
# No GameFX / StageManager / StoryDirector identifiers here (class_name scripts compile before the autoloads in tests):
# the autoloads are reached through the tree.
class_name Progress
extends RefCounted

const PATH: String = "user://profile.cfg"
const VERSION: int = 1
const STAT_SAVE_S: float = 10.0
const CATCHUP_MISSION: int = 40
const CATCHUP_SIDE: int = 100
const T_CATCHUP: String = "Truy lĩnh: +%d Cóc Vàng cho những gì bạn đã làm"
const T_EARN: String = "+%d Cóc Vàng · %s"
const T_EARN_BARE: String = "+%d Cóc Vàng"
const MAX_TOASTS: int = 8
const SECTIONS: Array[String] = ["meta", "unlock", "level", "done", "stat", "equip", "paid"]
## The completion title ("Uy tín", spec 4.2): [lowest percentage, title], ascending.
const TITLES: Array = [
	[0, "Tân sinh viên"],
	[10, "Sinh viên chăm ngoan (trên giấy)"],
	[25, "Dân chơi khu phố"],
	[50, "Trùm BE6"],
	[75, "Đại ca Thủ Đức"],
	[100, "Huyền thoại Cóc Vàng"],
]

## The file. Tests set a temp path; changing it drops the loaded copy (the next call loads the new file).
static var path: String = PATH
## How the last load went: "ok", "missing" (seeded), "recovered", "corrupt" (re-seeded, no catch-up), "locked" or
## another SaveFile judge word (memory only: never written over), "memory" (the guard).
static var load_state: String = ""
## What the catch-up of the last load paid (0 = nothing: the file was there, or there was nothing to pay).
static var last_catchup: int = 0
## Bumped on every change, stats included.
static var revision: int = 0
## Bumped only when an unlock or a level changes: the Perks cache compares it (stats bump every frame of a ride).
static var unlock_revision: int = 0
## Test seam: every write fails, as if the disk were full or the file held by another program.
static var fail_writes: bool = false

static var _cfg: ConfigFile = null
static var _cfg_path: String = ""
static var _memory: bool = false        # the guard, or a file this run may not write over
static var _stat_dirty: bool = false
static var _stat_saved_ms: int = -100000
static var _max_levels: Dictionary = {}
static var _groups: Dictionary = {}     # id -> {"id", "title", "total", "order", "count_fn"}
static var _toasts: PackedStringArray = PackedStringArray()
static var _bus: Node = null


# ---------------------------------------------------------------------------
# The bus: a node under /root with the signals (created on first use)
# ---------------------------------------------------------------------------
class Bus extends Node:
	signal unlocked(id: String)
	signal marked(group: String, id: String)
	signal leveled(id: String, level: int)
	signal earned(amount: int, reason: String)
	signal spent(amount: int, reason: String)
	signal toast(text: String)
	signal changed()

	var flush_timer: Timer

	func _init() -> void:
		name = "ProgressBus"
		process_mode = Node.PROCESS_MODE_ALWAYS
		flush_timer = Timer.new()
		flush_timer.one_shot = true
		flush_timer.timeout.connect(Progress.flush)
		add_child(flush_timer)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
			Progress.flush()


static func bus() -> Node:
	if _bus != null and is_instance_valid(_bus):
		return _bus
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		var found: Node = tree.root.get_node_or_null("ProgressBus")
		if found is Bus:
			_bus = found
			return _bus
	_bus = Bus.new()
	if tree != null and tree.root != null:
		tree.root.add_child.call_deferred(_bus)   # the root may be busy setting up the first scene
	return _bus


static func _emit(sig: String, args: Array = []) -> void:
	revision += 1
	if sig == "unlocked" or sig == "leveled" or sig == "":
		unlock_revision += 1
	var b: Node = bus()
	if sig != "":
		b.callv("emit_signal", [sig] + args)
	b.emit_signal("changed")


# ---------------------------------------------------------------------------
# Loading and saving
# ---------------------------------------------------------------------------
## true when `path` is the owner's real file and this run may not touch it (SaveFile.user_files_ok).
static func guarded() -> bool:
	return path == PATH and not SaveFile.user_files_ok()


## The judge of SaveFile.read / write: a file of a newer format is left alone.
static func judge(cfg: ConfigFile) -> String:
	var v: Variant = cfg.get_value("meta", "version", VERSION)
	var n: int = int(v) if (v is int or v is float) else VERSION
	return "ok" if n <= VERSION else "version:%d" % n


## The first load now (the disk read, the seeding, the catch-up and its queued toast), at a calm point. Returns
## load_state. Later calls only return it.
static func load_now() -> String:
	_data()
	return load_state


## Drops the loaded copy (tests; a changed `path` does it by itself). Unsaved stats are written first.
static func reload_file() -> void:
	flush()
	_cfg = null
	_cfg_path = ""


## Tests only: forgets everything held in memory (groups, maxima, toasts, the loaded copy) without saving.
static func reset_for_test() -> void:
	_cfg = null
	_cfg_path = ""
	_memory = false
	_stat_dirty = false
	_stat_saved_ms = -100000
	_max_levels.clear()
	_groups.clear()
	_toasts.clear()
	load_state = ""
	last_catchup = 0
	fail_writes = false


static func _data() -> ConfigFile:
	if _cfg != null and _cfg_path == path:
		return _cfg
	if _cfg != null and _stat_dirty:
		_write()   # the previous file's last stats, before switching
	_cfg_path = path
	_stat_dirty = false
	last_catchup = 0
	revision += 1          # another copy: caches built from the old one are stale
	unlock_revision += 1
	if guarded():
		_cfg = _fresh()
		_memory = true
		load_state = "memory"
		return _cfg
	_memory = false
	var r: Dictionary = SaveFile.read(path, judge)
	var state: String = String(r["state"])
	load_state = state
	var cfg: ConfigFile = r["cfg"]
	if state == "ok" or state == "recovered":
		_cfg = cfg
		var fv: Variant = _cfg.get_value("meta", "version", VERSION)
		var from: int = int(fv) if (fv is int or fv is float) else VERSION
		if from < VERSION:
			migrate(_cfg, from)
			_write()
		return _cfg
	_cfg = _fresh()
	if state == "missing":
		seed_from_old(true)
	elif state == "corrupt":
		seed_from_old(false)
	else:
		_memory = true   # locked, or a newer build's file: work in memory, never write over it
	return _cfg


static func _fresh() -> ConfigFile:
	var c := ConfigFile.new()
	c.set_value("meta", "version", VERSION)
	return c


## OK when the registry is safe: written to disk, or the guard's memory-only run (nothing there is ever kept). An error
## when a file should have been written and was not (a failed write, or a run that may not write over its file).
static func _write() -> Error:
	if _cfg == null:
		return ERR_UNCONFIGURED
	if _memory:
		_stat_dirty = false
		return OK if load_state == "memory" else ERR_FILE_CANT_WRITE
	_cfg.set_value("meta", "version", VERSION)
	var e: Error = ERR_FILE_CANT_WRITE if fail_writes else SaveFile.write(_cfg, _cfg_path, judge)
	if e == OK:
		_stat_dirty = false
		_stat_saved_ms = Time.get_ticks_msec()
	return e


## The format chain for later bumps: from -> VERSION. Version 1 is the first: nothing to convert.
static func migrate(cfg: ConfigFile, from: int) -> void:
	if from < 1:
		pass
	cfg.set_value("meta", "version", VERSION)


## Writes stats that wait for their 10 s slot. The bus calls it on quit; tests call it directly. The bus's `changed`
## fires for stats only here (and when a stat is saved at once), not on every add_stat.
static func flush() -> void:
	if _stat_dirty:
		_write()
		bus().emit_signal("changed")


## The first load: [paid] from the ranks already recorded, and (when `pay`) one catch-up payment and its toast.
## Returns the catch-up amount.
static func seed_from_old(pay: bool = true) -> int:
	var cfg: ConfigFile = _cfg if _cfg != null else _data()
	last_catchup = 0
	if not _old_files_readable():
		_memory = true      # nothing to seed from right now: work in memory, seed on a later launch
		load_state = "locked"
		return 0
	var missions: int = 0
	var ranks: Dictionary = StoryChapters.best_ranks()
	for beat: Variant in ranks.keys():
		var b: String = String(beat)
		if not StoryRank.is_ranked(b):
			continue
		missions += 1
		cfg.set_value("paid", "story." + b, String(ranks[beat]))
	var sides: int = 0
	var recs: Dictionary = SideRecords.all()
	for id: Variant in recs.keys():
		var rk: String = String((recs[id] as Dictionary).get("rank", ""))
		if rk == "":
			continue
		sides += 1
		cfg.set_value("paid", "side." + String(id), rk)
	cfg.set_value("meta", "seeded", true)
	var amount: int = missions * CATCHUP_MISSION + sides * CATCHUP_SIDE
	if StoryChapters._unread.get(StoryChapters.unlocks_path, false):
		_memory = true      # the unlock file was held while it was read: what came back is not the truth
		load_state = "locked"
		return 0
	if _write() != OK:
		_memory = true      # no file remembers the seed: paying now would pay again on the next launch
		load_state = "unsaved"
		return 0
	if pay and amount > 0:
		last_catchup = amount
		_wallet_earn(amount, "truy lĩnh")
		add_stat("cv_earned", float(amount))
		_queue_toast(T_CATCHUP % amount)
	return amount


## true when story_unlocks.cfg (the old ranks and side records) can be read as it is: no file at all, or a file that
## SaveFile reads ("ok" or "recovered"). Locked, damaged or another build's: false. A run that may not see it: true
## (there is nothing to seed from, and nothing of the owner's is at stake).
static func _old_files_readable() -> bool:
	var u: String = StoryChapters.unlocks_path
	if StoryChapters._guarded(u):
		return true
	if not (FileAccess.file_exists(u) or FileAccess.file_exists(u + SaveFile.TMP_EXT) or FileAccess.file_exists(u + SaveFile.BAK_EXT)):
		return true
	var st: String = String(SaveFile.read(u)["state"])
	return st == "ok" or st == "recovered"


# ---------------------------------------------------------------------------
# Unlocks, levels, ticks
# ---------------------------------------------------------------------------
static func has(id: String) -> bool:
	var v: Variant = _data().get_value("unlock", id, false)
	return v is bool and v


## true when the id is new. silent: no "unlocked" signal (seeding, rewards shown by their own card); "changed" still fires.
static func unlock(id: String, silent: bool = false) -> bool:
	if id == "" or has(id):
		return false
	_data().set_value("unlock", id, true)
	_write()
	_emit("" if silent else "unlocked", [] if silent else [id])
	return true


## Every unlocked id that starts with prefix ("" = all), sorted.
static func unlocked(prefix: String = "") -> PackedStringArray:
	var out := PackedStringArray()
	var cfg: ConfigFile = _data()
	if cfg.has_section("unlock"):
		for k: String in cfg.get_section_keys("unlock"):
			if k.begins_with(prefix) and has(k):
				out.append(k)
	out.sort()
	return out


## The largest level an id may reach (an edited file cannot go above it). n < 0 removes the limit.
static func set_max_level(id: String, n: int) -> void:
	if n < 0:
		_max_levels.erase(id)
	else:
		_max_levels[id] = n


static func level(id: String) -> int:
	var v: Variant = _data().get_value("level", id, 0)
	var n: int = int(v) if (v is int or v is float) else 0
	n = maxi(n, 0)
	if _max_levels.has(id):
		n = mini(n, int(_max_levels[id]))
	return n


## Only grows (a lower n does nothing); clamped to the registered maximum.
static func set_level(id: String, n: int) -> void:
	if id == "":
		return
	var want: int = n
	if _max_levels.has(id):
		want = mini(want, int(_max_levels[id]))
	if want <= level(id):
		return
	_data().set_value("level", id, want)
	_write()
	_emit("leveled", [id, want])


static func _ids(group: String) -> PackedStringArray:
	var v: Variant = _data().get_value("done", group, PackedStringArray())
	if v is PackedStringArray:
		return v
	var out := PackedStringArray()
	if v is Array:
		for x: Variant in v:
			if x is String or x is StringName:
				out.append(String(x))
	return out


static func done(group: String, id: String) -> bool:
	return _ids(group).has(id)


## true when the id is new in its group.
static func mark(group: String, id: String) -> bool:
	if group == "" or id == "":
		return false
	var ids: PackedStringArray = _ids(group)
	if ids.has(id):
		return false
	ids.append(id)
	_data().set_value("done", group, ids)
	_write()
	_emit("marked", [group, id])
	return true


static func count(group: String) -> int:
	return _ids(group).size()


## The ticked ids of a group, in the order they were ticked.
static func done_ids(group: String) -> PackedStringArray:
	return _ids(group).duplicate()


# ---------------------------------------------------------------------------
# Stats and equipment
# ---------------------------------------------------------------------------
static func stat(key: String) -> float:
	var v: Variant = _data().get_value("stat", key, 0.0)
	return float(v) if (v is float or v is int) else 0.0


static func add_stat(key: String, v: float) -> void:
	if key == "" or v == 0.0:
		return
	_data().set_value("stat", key, stat(key) + v)
	_stat_changed()


## Keeps the larger of the stored value and v (best chain, longest ride ...).
static func max_stat(key: String, v: float) -> void:
	if key == "" or v <= stat(key):
		return
	_data().set_value("stat", key, v)
	_stat_changed()


static func _stat_changed() -> void:
	_stat_dirty = true
	revision += 1
	var wait_ms: int = int(STAT_SAVE_S * 1000.0) - (Time.get_ticks_msec() - _stat_saved_ms)
	if wait_ms <= 0:
		flush()
	else:
		var t: Timer = (bus() as Bus).flush_timer
		if t.is_inside_tree() and t.is_stopped():
			t.start(float(wait_ms) / 1000.0)


## id "" empties the slot.
static func equip(slot: String, id: String) -> void:
	if slot == "" or equipped(slot) == id:
		return
	_data().set_value("equip", slot, id)
	_write()
	_emit("", [])


static func equipped(slot: String) -> String:
	var v: Variant = _data().get_value("equip", slot, "")
	return String(v) if (v is String or v is StringName) else ""


# ---------------------------------------------------------------------------
# Money (the wallet is StageManager's)
# ---------------------------------------------------------------------------
static func _sm() -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("StageManager") if tree != null and tree.root != null else null


static func _wallet_earn(amount: int, reason: String) -> void:
	var sm: Node = _sm()
	if sm != null and sm.has_method("earn"):
		sm.call("earn", amount, reason)


## The wallet now (0 without StageManager).
static func wallet() -> int:
	var sm: Node = _sm()
	return int(sm.get("wallet")) if sm != null else 0


static func toast_text(amount: int, reason: String) -> String:
	return T_EARN % [amount, reason] if reason != "" else T_EARN_BARE % amount


## Pays amount CV into the wallet (StageManager.earn), counts it in the stat cv_earned and queues the toast
## "+N Cóc Vàng · <reason>". amount <= 0 does nothing.
static func earn(amount: int, reason: String = "") -> void:
	if amount <= 0:
		return
	_wallet_earn(amount, reason)
	add_stat("cv_earned", float(amount))
	revision += 1
	bus().emit_signal("earned", amount, reason)
	_queue_toast(toast_text(amount, reason))


## Takes amount CV from the wallet (StageManager.spend); false when the wallet is short (nothing changes).
static func spend(amount: int, reason: String = "") -> bool:
	var sm: Node = _sm()
	if amount <= 0 or sm == null or not bool(sm.call("spend", amount)):
		return false
	add_stat("cv_spent", float(amount))
	revision += 1
	bus().emit_signal("spent", amount, reason)
	return true


## Pays table[rank] minus what [paid] already holds for source (the amount of the rank paid before), and remembers rank
## when it pays more. Returns the amount paid (0: nothing new). Source ids: "story.<beat id>", "side.<activity id>", ...
static func pay_once(source: String, rank: String, table: Dictionary, reason: String = "") -> int:
	if source == "" or not table.has(rank):
		return 0
	var cfg: ConfigFile = _data()
	var old: String = paid(source)
	var before: int = int(table.get(old, 0)) if old != "" else 0
	var now: int = int(table[rank])
	if now <= before:
		return 0
	cfg.set_value("paid", source, rank)
	if _write() != OK:
		# not remembered on disk: paying now would pay again next session. The old line goes back, nothing is paid.
		if old == "":
			cfg.erase_section_key("paid", source)
		else:
			cfg.set_value("paid", source, old)
		return 0
	earn(now - before, reason)
	return now - before


## The rank already paid for a source ("" = never paid).
static func paid(source: String) -> String:
	var v: Variant = _data().get_value("paid", source, "")
	return String(v) if (v is String or v is StringName) else ""


static func _queue_toast(text: String) -> void:
	_toasts.append(text)
	while _toasts.size() > MAX_TOASTS:
		_toasts.remove_at(0)
	bus().emit_signal("toast", text)


## The toasts waiting to be shown, oldest first; each is handed out once.
static func take_toasts() -> PackedStringArray:
	var out: PackedStringArray = _toasts.duplicate()
	_toasts.clear()
	return out


# ---------------------------------------------------------------------------
# The completion page's ledger (spec 4.2)
# ---------------------------------------------------------------------------
## A group of the completion page. Calling again (a later slice with a larger total) replaces it. count_fn() -> int
## counts the ticked items when they live elsewhere (story ranks, side records); without it, count(id) is used.
static func register_group(id: String, title: String, total: int, order: int, count_fn: Callable = Callable()) -> void:
	if id == "":
		return
	_groups[id] = {"id": id, "title": title, "total": maxi(total, 0), "order": order, "count_fn": count_fn}
	revision += 1


static func unregister_group(id: String) -> void:
	_groups.erase(id)
	revision += 1


static func groups() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for g: Variant in _groups.values():
		out.append(g)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["order"]) < int(b["order"]) or (int(a["order"]) == int(b["order"]) and String(a["id"]) < String(b["id"])))
	return out


## The Uy tín title for a percentage.
static func title_for(pct: int) -> String:
	var t: String = String(TITLES[0][1])
	for row: Array in TITLES:
		if pct >= int(row[0]):
			t = String(row[1])
	return t


## {"pct": int (points done over points registered, rounded down; 0 with nothing registered), "title": String,
##  "groups": [{"id", "title", "done", "total"}]} in group order. A group's done is clamped to its total.
static func completion() -> Dictionary:
	var rows: Array = []
	var d_sum: int = 0
	var t_sum: int = 0
	for g: Dictionary in groups():
		var fn: Callable = g["count_fn"]
		var c: int = int(fn.call()) if fn.is_valid() else count(String(g["id"]))
		var tot: int = int(g["total"])
		c = clampi(c, 0, tot)
		d_sum += c
		t_sum += tot
		rows.append({"id": String(g["id"]), "title": String(g["title"]), "done": c, "total": tot})
	var pct: int = int(floor(float(d_sum) * 100.0 / float(t_sum))) if t_sum > 0 else 0
	return {"pct": pct, "title": title_for(pct), "groups": rows}
