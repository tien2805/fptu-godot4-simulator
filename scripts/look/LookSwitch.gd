# File: res://scripts/look/LookSwitch.gd
# Wave 8 city (spec 14.5): the owner picks the look of the city by hand. In KHÁM PHÁ CAMPUS (free roam, not the story)
# [F10] cycles
#   - at night the night sets: how bright the facade windows and the shop signs glow (ViceStyle.set_night_energies)
#       A dịu   windows 0.5, signs 1.2
#       B vừa   windows 0.8, signs 1.6   (default; signs bloom above night_city's glow threshold 1.4, windows do not)
#       C rực   windows 1.1, signs 2.0
#   - by day the ground sets of MapBuilder.GROUND_SETS (A dusty olive, default; B calm green).
#   - phố thật parks (named line): at night within ParkLife.NEAR_M of the Light Park, the "cây đèn" sets of
#     ParkLife.TREE_SETS instead (the super-tree LED energy: A 1.6, B 2.4 default, C 3.2).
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

## The night set in use (NIGHT_SETS key). The ground set lives in MapBuilder.ground_set.
static var night_set: String = NIGHT_DEFAULT
static var _loaded: bool = false
## The file. Tests set a temp path (and clear _loaded to read it again).
static var cfg_path: String = CFG_PATH

var roam: Node3D = null
var label: Label = null
var _timer: Timer = null


## Reads the saved pick once (when user files may be used) and applies it. Safe to call often.
static func ensure_loaded() -> void:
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
			ParkLife.pick(String(cfg.get_value("look", "tree", ParkLife.TREE_DEFAULT)))
	_apply()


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
		"tree":
			if not ParkLife.pick(set_id):
				return false
		_:
			return false
	_apply()
	if save:
		_save()
	return true


## The label text of the current pick of `kind` ("LOOK · đêm B · cửa sổ 0,8 · biển 1,6", "LOOK · nền A · ô liu bụi").
static func describe(kind: String) -> String:
	if kind == "night":
		var s: Dictionary = NIGHT_SETS[night_set]
		return "LOOK · đêm %s · cửa sổ %s · biển %s" % [night_set, _num(float(s["windows"])), _num(float(s["signs"]))]
	var g: Dictionary = MapBuilder.GROUND_SETS[MapBuilder.ground_set]
	return "LOOK · nền %s · %s" % [MapBuilder.ground_set, String(g["name"])]


static func _num(v: float) -> String:
	return ("%.1f" % v).replace(".", ",")


static func _apply() -> void:
	var s: Dictionary = NIGHT_SETS[night_set]
	ViceStyle.set_night_energies(float(s["windows"]), float(s["signs"]))
	MapBuilder.set_ground_set(MapBuilder.ground_set)


static func _save() -> void:
	if not SaveFile.user_files_ok():
		return
	var cfg := ConfigFile.new()
	cfg.set_value("look", "night", night_set)
	cfg.set_value("look", "ground", MapBuilder.ground_set)
	cfg.set_value("look", "tree", ParkLife.tree_set)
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
	cycle()
	get_viewport().set_input_as_handled()


## One press of [F10]: the next night set at night, the next ground set by day (Xavalo City art style only, classic
## shows NOTE_CLASSIC); shows the label.
func cycle() -> void:
	var text: String
	if not MapBuilder.vice_ground():
		text = NOTE_CLASSIC
	elif _is_night() and _near_light_park():
		pick("tree", ParkLife.next_set())
		text = ParkLife.describe()
	elif _is_night():
		var i: int = NIGHT_ORDER.find(night_set)
		pick("night", NIGHT_ORDER[(i + 1) % NIGHT_ORDER.size()])
		text = describe("night")
	else:
		var keys: Array = MapBuilder.GROUND_SETS.keys()
		pick("ground", String(keys[(keys.find(MapBuilder.ground_set) + 1) % keys.size()]))
		text = describe("ground")
	if label:
		label.text = text
		label.visible = true
		_timer.start(LABEL_S)


## True when the roam runs under the CinePreview dev scene (its parent).
func _in_cine_preview() -> bool:
	var p: Node = roam.get_parent() if roam else null
	var sc: Script = p.get_script() as Script if p else null
	return sc != null and sc.resource_path == CINE_PREVIEW


## True when the roam's position is within ParkLife.NEAR_M of the Light Park (phố thật parks). FreeRoam.roam_position()
## is the bike when mounted: the walking player is left hidden at the mount spot while the owner rides.
func _near_light_park() -> bool:
	if roam == null:
		return false
	var pos: Vector3
	if roam.has_method("roam_position"):
		pos = roam.call("roam_position")
	else:
		var pl: Node3D = roam.get("player") as Node3D
		if pl == null:
			return false
		pos = pl.global_position
	return ParkLife.near(Vector2(pos.x, pos.z))


func _is_night() -> bool:
	return roam != null and String(roam.get("tod_preset")) == "night"
