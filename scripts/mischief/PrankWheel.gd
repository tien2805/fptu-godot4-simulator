# File: res://scripts/mischief/PrankWheel.gd
# The prank wheel (spec 9.4), a RoamExtras node: a third RadialWheel with the prank tools (PrankTools.TOOLS: Vỏ chuối,
# Pháo giấy and the four bought at "Sạp Đồ Chơi Ba Trợn": Súng nước, Chổi lông gà, Bột ngứa, Máy thổi lá; the last wedge
# stays "Sắp có"). Hold [G] to open it and choose; a tap of
# [G] uses the chosen tool. When the weapon wheel's key is set to G (UserPrefs.wheel_key), this wheel answers [V]
# instead. A tool not owned yet is greyed with how to get it ("Làm 1 trò để có"). Refused (the wheel does not open, a
# tap does nothing) while the notebook is not armed (a cinematic, a story mission, a mission HUD hold), while
# roam.mayhem_blocked() (riding, busted...), and while another wheel is open. The 8 weapons are not touched.
# The tools' work (peels, jets and the people they caught at 10 Hz, only while there is any) is PrankTools, stepped from
# _process.
# w9-allies: the wedge after the tools is "Còi gọi Lu" (AllyPowers, a child of this node, which also holds Chú Bảy's
# [F] bike summon); greyed with what it needs ("Thân Chú Bảy bậc 2") or its recharge.
class_name PrankWheel
extends Node

const KEY_MAIN: Key = KEY_G
const KEY_ALT: Key = KEY_V
const HINT: String = "Thả để chọn · chạm để dùng"

var roam: Node = null
var wheel: RadialWheel = null
var tools := PrankTools.new()
var tool_id: String = "toy.banana"
var manual: bool = false           # tests: no _process
var _down: bool = false
var powers: AllyPowers = null      # w9-allies: Còi gọi Lu, Đồ nghề của chú


static func attach(r: Node3D) -> Node:
	if r == null or r.get("player") == null:
		return null
	var w := PrankWheel.new()
	w.name = "PrankWheel"
	w.roam = r
	return w


func _ready() -> void:
	wheel = RadialWheel.new()
	wheel.name = "PrankWheelRing"
	wheel.trigger_key = KEY_NONE            # this node reads the key (G or V) and drives press / release
	wheel.keep_current = true
	wheel.hint = HINT
	wheel.manual = manual
	wheel.icon_fn = func(ci: CanvasItem, icon: int, c: Vector2, s: float, col: Color, dark: Color) -> void:
		if icon == AllyPowers.LU_ICON:
			AllyPowers.draw_icon(ci, c, s, col, dark)
		else:
			PrankTools.draw(ci, icon, c, s, col, dark)
	wheel.blocked_fn = blocked
	wheel.selected.connect(_on_selected)
	add_child(wheel)
	powers = AllyPowers.new()
	powers.name = "AllyPowers"
	powers.roam = roam
	powers.manual = manual
	add_child(powers)
	refresh_slots()
	set_process(not manual)


func _exit_tree() -> void:
	tools.clear()


func book() -> MischiefBook:
	var b: MischiefBook = MischiefBook.live()
	if b and tools.book != b:
		tools.book = b
		if not b.scene_cut.is_connected(tools.clear):
			b.scene_cut.connect(tools.clear)       # a cinematic or a mission: the peels go
	return b


## w9-allies: ProfilePage asks each RoamExtras script for its groups; the allies have no RoamExtras script of their own,
## so this wheel (which carries the "Còi gọi Lu" wedge) registers the completion group "ally" (12).
static func register_groups() -> void:
	StoryAllies.register_groups()


## The key of this wheel now: G, or V when the weapon wheel uses G.
static func key() -> Key:
	return KEY_ALT if UserPrefs.wheel_key == KEY_G else KEY_MAIN


## The key's name for texts ("G" or "V"), read each time a text is built.
static func key_label() -> String:
	return OS.get_keycode_string(key())


func blocked() -> bool:
	var b: MischiefBook = book()
	if b == null or not b.armed() or b.modal_open() or b.in_room() or roam == null or not is_instance_valid(roam):
		return true
	if roam.has_method("mayhem_blocked") and bool(roam.call("mayhem_blocked")):
		return true
	if Interact.refused(roam):       # both phones (story and free roam), the map, a hold, a cinematic, not free
		return true
	var cb: Variant = roam.get("combat") if "combat" in roam else null
	if is_instance_valid(cb) and cb is Object and "fight_active" in (cb as Object) and bool((cb as Object).get("fight_active")):
		return true                  # a free-roam fight, as the emote wheel
	for f: String in ["weapon_wheel", "emote_wheel"]:
		var o: Variant = roam.get(f)
		if is_instance_valid(o) and o is RadialWheel and (o as RadialWheel).is_open():
			return true
	var pl: Variant = roam.get("player")
	return not (pl is Node3D) or not (pl as Node3D).visible


## Rebuilds the eight wedges from what the profile owns (on every press).
func refresh_slots() -> void:
	var out: Array[Dictionary] = []
	for t: Dictionary in PrankTools.TOOLS:
		var have: bool = Progress.has(String(t["id"]))
		out.append({"name": String(t["name"]), "icon": int(t["icon"]), "enabled": have, "off_text": String(t["how"])})
	if powers:
		out.append(powers.lu_slot())
	while out.size() < 8:
		out.append({"name": RadialWheel.SOON, "icon": -1, "enabled": false})
	wheel.slots = out
	for i: int in PrankTools.TOOLS.size():
		if String(PrankTools.TOOLS[i]["id"]) == tool_id:
			wheel.current = i
	if tool_id == AllyPowers.LU_TOOL:
		wheel.current = PrankTools.TOOLS.size()


func _on_selected(slot: int) -> void:
	if slot >= 0 and slot < PrankTools.TOOLS.size() and wheel.is_enabled(slot):
		tool_id = String(PrankTools.TOOLS[slot]["id"])
		wheel.current = slot
	elif slot == PrankTools.TOOLS.size() and powers and wheel.is_enabled(slot):
		tool_id = AllyPowers.LU_TOOL
		wheel.current = slot


## The key went down: the hold to open starts (refused while blocked).
func key_down() -> void:
	if _down or blocked():
		return
	_down = true
	refresh_slots()
	wheel.press()


## The key came up: closes the wheel (choosing), or uses the tool when the wheel never opened (a tap). true = used.
func key_up() -> bool:
	if not _down:
		return false
	_down = false
	var was_open: bool = wheel.is_open()
	wheel.release()
	if was_open or blocked():
		return false
	book()
	if tool_id == AllyPowers.LU_TOOL:
		return powers != null and powers.whistle()
	return tools.use(tool_id)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k: InputEventKey = event
	if k.echo or k.physical_keycode != key():
		return
	if k.ctrl_pressed or k.alt_pressed:
		return
	if k.pressed:
		key_down()
		if _down:
			get_viewport().set_input_as_handled()
	elif _down:                                # only the release of a press this wheel took
		key_up()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if tools.active():
		tools.step(delta)
