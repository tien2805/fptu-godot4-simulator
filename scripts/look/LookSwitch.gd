# File: res://scripts/look/LookSwitch.gd
# Wave 8 city (spec 14.5): the owner picks the look of the city by hand. In KHÁM PHÁ CAMPUS (free roam, not the story)
# [F10] cycles
#   - at night the night sets: how bright the facade windows and the shop signs glow (ViceStyle.set_night_energies)
#       A dịu   windows 0.5, signs 1.2
#       B vừa   windows 0.8, signs 1.6   (default; signs bloom above night_city's glow threshold 1.4, windows do not)
#       C rực   windows 1.1, signs 2.0
#   - by day the ground sets of MapBuilder.GROUND_SETS (A dusty olive, default; B calm green).
# [Shift+F10] picks what [F10] drives, in the order tự động -> tòa -> phố -> cây đèn -> mây -> tự động: "tự động" (the two
# rows above, by the time of day) or one look row (wave "phố thật"; both art styles). The rows are open: a module
# registers its own with LookSwitch.add_row(key, label, sets, apply_fn, default_id, show_id) (street: "street" phố,
# parks: "tree" cây đèn, SkyDome: "may" mây); "tòa" (the tower skins A đúng màu / B nắng chiều, TowerSkins.set_look) is built in. Each
# row's pick is saved under look/<key> (look/toa, look/street, look/tree).
# Both only in the Xavalo City art style (classic has no window lights and the old grass): there [F10] shows NOTE_CLASSIC.
# A label shows the pick for LABEL_S at TOP_CENTER (HudSlots). The pick is kept in user://look.cfg through SaveFile, only
# when SaveFile.user_files_ok() (never headless, never in a test). It applies everywhere: ViceStyle._night_layers and
# MapBuilder.materials() call ensure_loaded() first, so the story and every scene use the saved sets too.
# A RoamExtras member (static attach): null in story mode; silent while roam.cine_player != null (CinePlayer uses F10 in
# debug builds during a cinematic) and under the CinePreview dev scene (its F10 is the debug read-out, between replays
# too). No _process: input and a one-shot timer.
class_name LookSwitch
extends Node

const NIGHT_SETS: Dictionary = {
	"A": {"name": "dịu", "windows": 0.5, "signs": 1.2},
	"B": {"name": "vừa", "windows": 0.8, "signs": 1.6},
	"C": {"name": "rực", "windows": 1.1, "signs": 2.0},
}
const NIGHT_ORDER: Array[String] = ["A", "B", "C"]
const NIGHT_DEFAULT: String = "B"
const CFG_PATH: String = "user://look.cfg"
const NOTE_CLASSIC: String = "LOOK · chỉ có ở Xavalo City"
const CINE_PREVIEW: String = "res://scripts/cine/CinePreview.gd"
const LABEL_S: float = 2.0
const KEY: Key = KEY_F10
## The order of the known look rows after "tự động" ([Shift+F10]); rows of other keys follow in the order they were added.
const ROW_ORDER: Array[String] = ["toa", "street", "tree", "may"]
## The built-in row "tòa" (applied through load(), so LookSwitch adds no class dependency on the tower kit).
const TOA_TARGET: String = "res://scripts/city/TowerSkins.gd"
## What [F10] drives: DRIVE_AUTO (night or ground by the time of day) or a look row key.
const DRIVE_AUTO: String = "auto"

## The night set in use (NIGHT_SETS key). The ground set lives in MapBuilder.ground_set.
static var night_set: String = NIGHT_DEFAULT
## The pick of every look row (key -> set id).
static var extra: Dictionary = {}
## What [F10] cycles now (DRIVE_AUTO or a row key); not saved.
static var drive: String = DRIVE_AUTO
static var _loaded: bool = false
## The look rows: key -> {label, sets, default, apply (Callable), show_id, seq} (add_row).
static var _rows: Dictionary = {}
static var _seq: int = 0
## Every look/<key> value read from the file, rows registered later included (kept on save).
static var _saved: Dictionary = {}
## The file. Tests set a temp path (and clear _loaded to read it again).
static var cfg_path: String = CFG_PATH

var roam: Node3D = null
var label: Label = null
var _timer: Timer = null


## Reads the saved pick once (when user files may be used) and applies it. Safe to call often.
static func ensure_loaded() -> void:
	_builtin_rows()
	if _loaded:
		return
	_loaded = true
	if SaveFile.user_files_ok():
		var r: Dictionary = SaveFile.read(cfg_path)
		var cfg: ConfigFile = r.get("cfg") as ConfigFile
		if cfg:
			var n: String = String(cfg.get_value("look", "night", NIGHT_DEFAULT))
			night_set = n if NIGHT_SETS.has(n) else NIGHT_DEFAULT
			var g: String = String(cfg.get_value("look", "ground", MapBuilder.GROUND_SET_DEFAULT))
			MapBuilder.ground_set = g if MapBuilder.GROUND_SETS.has(g) else MapBuilder.GROUND_SET_DEFAULT
			if cfg.has_section("look"):
				for key: String in cfg.get_section_keys("look"):
					if key != "night" and key != "ground":
						_saved[key] = String(cfg.get_value("look", key))
			for key: String in _rows.keys():
				_take_saved(key)
	_apply()


## Registers a look row (or replaces the one of that key, keeping its pick): [Shift+F10] can then make [F10] cycle it.
##   key         saved as look/<key> in user://look.cfg; the known keys keep the order of ROW_ORDER
##   label       the row's name on the label ("phố", "cây đèn")
##   sets        set id -> name, in cycling order ({"A": "1,6", "B": "2,4"})
##   apply_fn    Callable(set_id: String) that applies a set: called with the saved pick (or the default) when the row is
##               added after the file was read, on every pick, and on ensure_loaded
##   default_id  the set before any pick: pass the module's own default ("" = the first set)
##   show_id     false: the label shows only the set's name ("LOOK · phố đông"), else "LOOK · <label> <id> · <name>"
## pick() refuses unknown ids. Call it from the row's own file (a static init or attach); safe to repeat.
static func add_row(key: String, label: String, sets: Dictionary, apply_fn: Callable, default_id: String = "", show_id: bool = true) -> void:
	if key == "" or key == DRIVE_AUTO or key == "night" or key == "ground" or sets.is_empty():
		push_warning("LookSwitch.add_row: bad row %s" % key)
		return
	var seq: int = int((_rows[key] as Dictionary)["seq"]) if _rows.has(key) else _next_seq()
	_rows[key] = {"label": label, "sets": sets, "default": default_id if sets.has(default_id) else String(sets.keys()[0]),
		"apply": apply_fn, "show_id": show_id, "seq": seq}
	if extra.has(key) and not sets.has(extra[key]):
		extra.erase(key)
	_take_saved(key)
	if _loaded and apply_fn.is_valid():
		apply_fn.call(extra_set(key))


## Removes a look row (tests; a module that goes away). Its saved pick stays in the file.
static func remove_row(key: String) -> void:
	_rows.erase(key)
	extra.erase(key)
	if drive == key:
		drive = DRIVE_AUTO


## The row keys in [Shift+F10] order (after "tự động").
static func row_keys() -> Array:
	_builtin_rows()
	var keys: Array = _rows.keys()
	keys.sort_custom(func(x: String, y: String) -> bool: return _row_rank(x) < _row_rank(y))
	return keys


static func has_row(key: String) -> bool:
	_builtin_rows()
	return _rows.has(key)


static func _row_rank(key: String) -> int:
	var i: int = ROW_ORDER.find(key)
	return i if i >= 0 else ROW_ORDER.size() + int((_rows[key] as Dictionary)["seq"])


static func _next_seq() -> int:
	_seq += 1
	return _seq


static func _take_saved(key: String) -> void:
	if extra.has(key) or not _saved.has(key):
		return
	if ((_rows[key] as Dictionary)["sets"] as Dictionary).has(_saved[key]):
		extra[key] = _saved[key]


static func _builtin_rows() -> void:
	if _rows.has("toa"):
		return
	var target: Script = load(TOA_TARGET) as Script
	if target != null:
		add_row("toa", "tòa", {"A": "đúng màu", "B": "nắng chiều"}, func(id: String) -> void: target.call("set_look", id), "A")


## Picks a set: kind "night" (NIGHT_SETS) or "ground" (MapBuilder.GROUND_SETS). Applies it at once; `save` keeps it in
## user://look.cfg (only when user files may be used). false for an unknown kind or set.
static func pick(kind: String, set_id: String, save: bool = true) -> bool:
	ensure_loaded()
	match kind:
		"night":
			if not NIGHT_SETS.has(set_id):
				return false
			night_set = set_id
		"ground":
			if not MapBuilder.GROUND_SETS.has(set_id):
				return false
			MapBuilder.ground_set = set_id
		_:
			if not has_row(kind) or not ((_rows[kind] as Dictionary)["sets"] as Dictionary).has(set_id):
				return false
			extra[kind] = set_id
	_apply()
	if save:
		_save()
	return true


## The label text of the current pick of `kind` ("LOOK · đêm B · cửa sổ 0,8 · biển 1,6", "LOOK · nền A · ô liu bụi",
## "LOOK · tòa A · đúng màu", "LOOK · phố đông").
static func describe(kind: String) -> String:
	if has_row(kind):
		var row: Dictionary = _rows[kind]
		var id: String = extra_set(kind)
		var set_name: String = String((row["sets"] as Dictionary)[id])
		if not bool(row["show_id"]):
			return "LOOK · %s" % set_name
		return "LOOK · %s %s · %s" % [String(row["label"]), id, set_name]
	if kind == DRIVE_AUTO:
		return "LOOK · F10 đổi: tự động (đêm / nền)"
	if kind == "night":
		var s: Dictionary = NIGHT_SETS[night_set]
		return "LOOK · đêm %s · cửa sổ %s · biển %s" % [night_set, _num(float(s["windows"])), _num(float(s["signs"]))]
	var g: Dictionary = MapBuilder.GROUND_SETS[MapBuilder.ground_set]
	return "LOOK · nền %s · %s" % [MapBuilder.ground_set, String(g["name"])]


## The pick of a look row (its default when none was made; "" for an unknown row).
static func extra_set(kind: String) -> String:
	if not has_row(kind):
		return ""
	return String(extra.get(kind, (_rows[kind] as Dictionary)["default"]))


## [Shift+F10]: the next thing [F10] drives (DRIVE_AUTO, then every row in row_keys() order); returns it.
static func next_drive() -> String:
	var order: Array = [DRIVE_AUTO] + row_keys()
	drive = String(order[(order.find(drive) + 1) % order.size()])
	return drive


static func _num(v: float) -> String:
	return ("%.1f" % v).replace(".", ",")


static var _followers: Dictionary = {}       # key -> Callable (follow)


static func _apply() -> void:
	var s: Dictionary = NIGHT_SETS[night_set]
	ViceStyle.set_night_energies(float(s["windows"]), float(s["signs"]))
	MapBuilder.set_ground_set(MapBuilder.ground_set)
	for key: String in row_keys():
		var fn: Callable = (_rows[key] as Dictionary)["apply"]
		if fn.is_valid():
			fn.call(extra_set(key))
	for f: Callable in _followers.values():
		if f.is_valid():
			f.call()


## `fn` (no argument) runs after every pick: a module whose lights follow the night set but which has no row of its own
## (Landmarks: ViceStyle.sign_energy). Safe to repeat.
static func follow(key: String, fn: Callable) -> void:
	_followers[key] = fn


static func _save() -> void:
	if not SaveFile.user_files_ok():
		return
	var cfg := ConfigFile.new()
	cfg.set_value("look", "night", night_set)
	cfg.set_value("look", "ground", MapBuilder.ground_set)
	for key: String in _saved.keys():
		cfg.set_value("look", key, _saved[key])
	for key: String in row_keys():
		cfg.set_value("look", key, extra_set(key))
		_saved[key] = extra_set(key)
	SaveFile.write(cfg, cfg_path)


## RoamExtras: the key node in free roam, null in the story.
static func attach(r: Node3D) -> Node:
	ensure_loaded()
	if r == null or bool(r.get("story_mode")):
		return null
	var n := LookSwitch.new()
	n.name = "LookSwitch"
	n.roam = r
	return n


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	label = Label.new()
	label.name = "LookLabel"
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(1, 1, 1))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("outline_size", 6)
	label.visible = false
	layer.add_child(label)
	HudSlots.claim(label, HudSlots.TOP_CENTER, 40, {"fit": true})
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = LABEL_S
	_timer.timeout.connect(func() -> void: label.visible = false)
	add_child(_timer)


func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo or k.physical_keycode != KEY:
		return
	if roam == null or roam.get("cine_player") != null or _in_cine_preview():
		return   # a cinematic owns F10 (CinePlayer debug overlay), and so does the CinePreview dev scene
	if k.shift_pressed:
		next_drive()
		_show(describe(drive))
	else:
		cycle()
	get_viewport().set_input_as_handled()


## One press of [F10]: the next set of the look row it drives ([Shift+F10]); otherwise ("tự động") the next night set
## at night, the next ground set by day (Xavalo City art style only, classic shows NOTE_CLASSIC); shows the label.
func cycle() -> void:
	var text: String
	if has_row(drive):
		var ids: Array = ((_rows[drive] as Dictionary)["sets"] as Dictionary).keys()
		pick(drive, String(ids[(ids.find(extra_set(drive)) + 1) % ids.size()]))
		text = describe(drive)
	elif not MapBuilder.vice_ground():
		text = NOTE_CLASSIC
	elif _is_night():
		var i: int = NIGHT_ORDER.find(night_set)
		pick("night", NIGHT_ORDER[(i + 1) % NIGHT_ORDER.size()])
		text = describe("night")
	else:
		var keys: Array = MapBuilder.GROUND_SETS.keys()
		pick("ground", String(keys[(keys.find(MapBuilder.ground_set) + 1) % keys.size()]))
		text = describe("ground")
	_show(text)


func _show(text: String) -> void:
	if label:
		label.text = text
		label.visible = true
		_timer.start(LABEL_S)


## True when the roam runs under the CinePreview dev scene (its parent).
func _in_cine_preview() -> bool:
	var p: Node = roam.get_parent() if roam else null
	var sc: Script = p.get_script() as Script if p else null
	return sc != null and sc.resource_path == CINE_PREVIEW


func _is_night() -> bool:
	return roam != null and String(roam.get("tod_preset")) == "night"
