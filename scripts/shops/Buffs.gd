# File: res://scripts/shops/Buffs.gd
# The street food's effects (Wave 9 stream shops, spec 2026-11-17-waves-8-9-master-design.md section 12.1).
#   - eat(dish, roam): heals the free-roam player (PlayerCombat.hp; heal x Perks.mul("food_heal"), -1 = full), starts the
#     dish's buff, ticks "Thực đơn" ([done] dish) and the stat "meals". Trà đá's "Hóng chuyện" is ShopHost's (a map pin).
#   - Buffs: static state plus one Ticker node under /root (it must survive the change into a lair scene, so it is not a
#     RoamExtras node), a Timer at TICK_S (4 Hz). At most SLOTS buffs: a fourth replaces the oldest, the same buff
#     refreshes its timer (and becomes the newest). Each held buff is a Perks runtime source "buff.<id>" (its numbers are
#     the Perks.TABLE row: Perks.hold / release). Duration x Perks.mul("buff_time"). Timers pause while the tree is
#     paused (the pause menu), in a cinematic (StageManager.cinematic_active) and on the main menu.
#   - The bag ("mang đi"): BAG_SLOTS slots in Progress [equip] bag_1..bag_3 (dish ids; only DISHES with carry). Eaten
#     from the phone's "Hồ sơ" page (the section built by bag_section); never inside a mission (refused).
#   - Texts: chip_texts() for the free-roam chips ("Hăng máu 2:41", ShopHost draws them, TOP_LEFT order 3);
#     start_line() "Đang có: Hăng máu, Chắc bụng" for the start of a mission (ShopHost) or a lair scene (the Ticker).
# Not saved: a buff lasts for this run of the game only. No autoload identifiers (compiled before the autoloads).
class_name Buffs
extends RefCounted

const SLOTS: int = 3
const BAG_SLOTS: int = 3
const TICK_S: float = 0.25
const LINE_S: float = 4.0
const FREE_ROAM_SCENE: String = "res://scenes/FreeRoam.tscn"
const MAIN_MENU_SCENE: String = "res://scenes/MainMenu.tscn"
## The menu side: every new game (CharacterCreator), load (MainMenu's TIẾP TỤC) and rewind (ChapterSelect) passes
## through one of them, and the buffs end there (spec 12.1: never saved, a run does not hand them to the next).
const MENU_SCENES: Array[String] = [MAIN_MENU_SCENE, "res://scenes/story/ChapterSelect.tscn",
	"res://scenes/story/CharacterCreator.tscn"]
const T_LINE: String = "Đang có: %s"
const T_CHIP: String = "%s %d:%02d"
const T_BAG_HEAD: String = "Túi đồ ăn mang đi"
const T_BAG_EMPTY: String = "Túi trống. Mua \"mang đi\" ở quán: bánh bao, bánh mì, Quái Thú."
const T_BAG_EAT: String = "Ăn %s"
const T_BAG_BUSY: String = "Đang làm nhiệm vụ, chưa ăn được."
const T_BAG_FULL: String = "Túi đầy rồi (3 món)."
const T_ATE: String = "Đã ăn %s"
const INK := Color("#1B0F33")
const PINK := Color("#FF4FA3")
const GOLD := Color("#FFE14D")
const TEXT := Color("#F4F1FF")
const MUTED := Color("#B8A9D9")

## The held buffs, oldest first: {"id": String, "left": float, "total": float}.
static var active: Array[Dictionary] = []
## Tests: true = the timers stand still.
static var paused_override: bool = false
## Bumped on every change (the chips redraw only then).
static var revision: int = 0
## A note under the bag section (a refused bag use), shown once.
static var bag_note: String = ""
static var _ticker: Node = null


class Ticker extends Node:
	var timer: Timer
	var line_layer: CanvasLayer
	var line_label: Label
	var _scene_id: int = 0
	var _line_t: float = 0.0

	func _init() -> void:
		name = "ShopBuffs"
		process_mode = Node.PROCESS_MODE_PAUSABLE
		timer = Timer.new()
		timer.wait_time = Buffs.TICK_S
		timer.autostart = true
		timer.timeout.connect(_on_tick)
		add_child(timer)

	func _on_tick() -> void:
		if not Buffs.is_paused():
			Buffs.tick(Buffs.TICK_S)
		_watch_scene()
		if _line_t > 0.0:
			_line_t -= Buffs.TICK_S
			if _line_t <= 0.0 and line_layer != null:
				line_layer.visible = false

	## A menu scene (Buffs.MENU_SCENES) drops every buff; a lair scene (any other scene but free roam) shows the start
	## line once when it begins.
	func _watch_scene() -> void:
		var cs: Node = get_tree().current_scene if is_inside_tree() else null
		var id: int = cs.get_instance_id() if cs != null else 0
		if id == _scene_id:
			return
		_scene_id = id
		if cs == null or Buffs.active.is_empty():
			return
		var p: String = cs.scene_file_path
		if p in Buffs.MENU_SCENES:
			Buffs.clear()
			if line_layer != null:
				line_layer.visible = false
			_line_t = 0.0
			return
		if p == Buffs.FREE_ROAM_SCENE or p == Buffs.MAIN_MENU_SCENE or p == "":
			return
		show_line(Buffs.start_line())

	func show_line(text: String) -> void:
		if text == "":
			return
		if line_layer == null:
			line_layer = CanvasLayer.new()
			line_layer.name = "BuffLine"
			line_layer.layer = 12
			add_child(line_layer)
			line_label = Buffs.label(text, 15, Buffs.GOLD)
			line_label.name = "Line"
			line_label.autowrap_mode = TextServer.AUTOWRAP_OFF
			line_layer.add_child(line_label)
			HudSlots.claim(line_label, HudSlots.TOP_LEFT, 3, {"fit": true})
		line_label.text = text
		line_layer.visible = true
		_line_t = Buffs.LINE_S


static func ensure_ticker() -> Node:
	if _ticker != null and is_instance_valid(_ticker):
		return _ticker
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	var found: Node = tree.root.get_node_or_null("ShopBuffs")
	if found is Ticker:
		_ticker = found
		return _ticker
	_ticker = Ticker.new()
	tree.root.add_child.call_deferred(_ticker)
	return _ticker


static func _sm() -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("StageManager") if tree != null and tree.root != null else null


## The timers stand still: tests, a paused tree, a cinematic, the main menu.
static func is_paused() -> bool:
	if paused_override:
		return true
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return true
	if tree.paused:
		return true
	var sm: Node = _sm()
	if sm != null and bool(sm.get("cinematic_active")):
		return true
	var cs: Node = tree.current_scene
	return cs != null and cs.scene_file_path == MAIN_MENU_SCENE


# ---------------------------------------------------------------------------
# Buffs
# ---------------------------------------------------------------------------
static func has(id: String) -> bool:
	return _index(id) >= 0


static func left(id: String) -> float:
	var i: int = _index(id)
	return float(active[i]["left"]) if i >= 0 else 0.0


static func _index(id: String) -> int:
	for i: int in active.size():
		if String(active[i]["id"]) == id:
			return i
	return -1


## Starts (or refreshes) a buff. false for an unknown id.
static func add(id: String) -> bool:
	var b: Dictionary = ShopData.buff(id)
	if b.is_empty():
		return false
	ensure_ticker()
	var secs: float = float(b["secs"]) * Perks.mul("buff_time")
	var i: int = _index(id)
	if i >= 0:
		active.remove_at(i)            # the same buff: a fresh timer, and it is the newest now
	elif active.size() >= SLOTS:
		Perks.release(ShopData.buff_source(String(active[0]["id"])))
		active.remove_at(0)            # a fourth replaces the oldest
	active.append({"id": id, "left": secs, "total": secs})
	Perks.hold(ShopData.buff_source(id))
	revision += 1
	return true


## Counts every timer down by dt; an expired buff lets go of its Perks source.
static func tick(dt: float) -> void:
	if active.is_empty():
		return
	var changed: bool = false
	for i: int in range(active.size() - 1, -1, -1):
		var l: float = float(active[i]["left"]) - dt
		if l <= 0.0:
			Perks.release(ShopData.buff_source(String(active[i]["id"])))
			active.remove_at(i)
			changed = true
		else:
			active[i]["left"] = l
	revision += 1
	if changed:
		revision += 1


## Drops every buff (the menu scenes through the Ticker, so a new game or a load starts without them; tests).
static func clear() -> void:
	for b: Dictionary in active:
		Perks.release(ShopData.buff_source(String(b["id"])))
	active.clear()
	revision += 1


static func names() -> PackedStringArray:
	var out := PackedStringArray()
	for b: Dictionary in active:
		out.append(String(ShopData.buff(String(b["id"])).get("name", b["id"])))
	return out


## "Đang có: Hăng máu, Chắc bụng" ("" without a buff).
static func start_line() -> String:
	if active.is_empty():
		return ""
	return T_LINE % ", ".join(names())


## One chip per buff: "Hăng máu 2:41".
static func chip_texts() -> PackedStringArray:
	var out := PackedStringArray()
	for b: Dictionary in active:
		var s: int = int(ceil(float(b["left"])))
		out.append(T_CHIP % [String(ShopData.buff(String(b["id"])).get("name", b["id"])), s / 60, s % 60])
	return out


# ---------------------------------------------------------------------------
# Eating
# ---------------------------------------------------------------------------
## The free-roam player's PlayerCombat (null when there is none).
static func _combat(roam: Node) -> Object:
	if roam == null or not is_instance_valid(roam):
		return null
	var c: Variant = roam.get("combat")
	return c if c is Object and is_instance_valid(c) else null


## Eats a dish: heals, starts its buff, ticks "Thực đơn". Returns {"heal": float, "buff": String} ({} for an unknown dish).
static func eat(dish_id: String, roam: Node = null) -> Dictionary:
	var d: Dictionary = ShopData.dish(dish_id)
	if d.is_empty():
		return {}
	var healed: float = 0.0
	var c: Object = _combat(roam)
	if c != null:
		var hp: float = float(c.get("hp"))
		var mx: float = float(c.get("max_hp"))
		var want: float = mx if int(d["heal"]) < 0 else hp + float(d["heal"]) * Perks.mul("food_heal")
		var nhp: float = clampf(want, hp, mx)
		healed = nhp - hp
		c.set("hp", nhp)
	var bid: String = String(d["buff"])
	if bid != "":
		add(bid)
	Progress.mark("dish", dish_id)
	Progress.add_stat("meals", 1.0)
	return {"heal": healed, "buff": bid}


# ---------------------------------------------------------------------------
# The bag
# ---------------------------------------------------------------------------
static func bag_slot(i: int) -> String:
	return "bag_%d" % (i + 1)


## The bag's three slots (dish ids, "" = empty).
static func bag() -> PackedStringArray:
	var out := PackedStringArray()
	for i: int in BAG_SLOTS:
		var id: String = Progress.equipped(bag_slot(i))
		out.append(id if ShopData.dish(id).get("carry", false) else "")
	return out


static func bag_free() -> int:
	var n: int = 0
	for id: String in bag():
		if id == "":
			n += 1
	return n


## Puts a carry dish in the first empty slot. false when full or not a carry dish.
static func bag_add(dish_id: String) -> bool:
	if not bool(ShopData.dish(dish_id).get("carry", false)):
		return false
	var b: PackedStringArray = bag()
	for i: int in BAG_SLOTS:
		if b[i] == "":
			Progress.equip(bag_slot(i), dish_id)
			revision += 1
			return true
	return false


## Puts the bag back as it was (slots0 = bag() before a bag_add whose write did not reach the disk).
static func bag_undo(slots0: PackedStringArray) -> void:
	var now: PackedStringArray = bag()
	for i: int in BAG_SLOTS:
		if i < slots0.size() and now[i] != slots0[i]:
			Progress.equip(bag_slot(i), slots0[i])
			revision += 1


## Why the bag cannot be used now ("" = it can): never inside a mission (any HUD hold, a story mission) or a cinematic.
static func bag_refusal(roam: Node) -> String:
	if HudSlots.quiet():
		return T_BAG_BUSY
	if roam != null and is_instance_valid(roam):
		if roam.has_method("story_mission_active") and bool(roam.call("story_mission_active")):
			return T_BAG_BUSY
		if roam.get("cine_player") != null:
			return T_BAG_BUSY
	var sm: Node = _sm()
	if sm != null and bool(sm.get("cinematic_active")):
		return T_BAG_BUSY
	return ""


## Eats the dish in bag slot i (the slot empties first, so a failed eat never doubles it). "" on success, else why not.
static func eat_from_bag(i: int, roam: Node) -> String:
	var why: String = bag_refusal(roam)
	if why != "":
		return why
	var b: PackedStringArray = bag()
	if i < 0 or i >= BAG_SLOTS or b[i] == "":
		return T_BAG_EMPTY
	var id: String = b[i]
	Progress.equip(bag_slot(i), "")
	eat(id, roam)
	revision += 1
	return ""


## The "Hồ sơ" page section (ProfilePage.add_section): the bag with one "Ăn ..." button per item.
static func bag_section(list: VBoxContainer, phone: StoryPhone) -> void:
	list.add_child(label(T_BAG_HEAD, 16, PINK))
	var b: PackedStringArray = bag()
	var any: bool = false
	for i: int in BAG_SLOTS:
		if b[i] == "":
			continue
		any = true
		var bt := Button.new()
		bt.name = "BagEat_%d" % i
		bt.text = T_BAG_EAT % String(ShopData.dish(b[i])["name"])
		bt.focus_mode = Control.FOCUS_NONE
		bt.alignment = HORIZONTAL_ALIGNMENT_LEFT
		bt.add_theme_font_size_override("font_size", 14)
		bt.add_theme_color_override("font_color", GOLD)
		bt.pressed.connect(_bag_pressed.bind(i, phone))
		list.add_child(bt)
	if not any:
		list.add_child(label(T_BAG_EMPTY, 13, MUTED))
	if bag_note != "":
		list.add_child(label(bag_note, 13, PINK))
		bag_note = ""


static func _bag_pressed(i: int, phone: StoryPhone) -> void:
	var name: String = String(ShopData.dish(bag()[i]).get("name", ""))
	var why: String = eat_from_bag(i, Interact.current_roam())
	bag_note = why if why != "" else T_ATE % name
	if is_instance_valid(phone):
		phone.refresh()


static func label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 2)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
