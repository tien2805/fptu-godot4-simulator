# File: res://scripts/ui/HudSlots.gd
# The one owner of HUD positions (Wave 7, stream hud; plan docs/superpowers/plans/2026-11-17-w7-hud.md).
# Before it every HUD layer (ViceHUD, the free-roam strip, WeaponHUD, CombatHUD, GunHUD, BikeHUD, the mission panel, the
# radio, the objective bar, the phone toast, the Day 7 clock, the lair objective...) placed itself at fixed pixels and
# covered the others. Now a layer builds its control, calls
#     HudSlots.claim(control, HudSlots.TOP_RIGHT, order, opts)
# and never sets its position again. The manager (one Node under the tree root, created on the first claim, running
# while the tree is paused) lays the visible claims out:
#   - six stacks: TOP_LEFT, TOP_CENTER, TOP_RIGHT grow down from the top edge; BOTTOM_LEFT, BOTTOM_CENTER, BOTTOM_RIGHT
#     grow up from the bottom edge; inside a stack the claims follow `order` (then the order of claiming);
#   - the stacks are laid in PASS order (top centre first), and a claim that would come within GAP px of a rect already
#     placed is pushed further along its stack, past that rect: two visible claims never intersect, whatever their sizes;
#   - a claim counts while it is visible in the tree (its own `visible`, its parents', its CanvasLayer's) and larger than
#     2 px; a layout runs only when a claim's visibility or size, the viewport size or the quiet state changed.
# Mission priority: a mission HUD calls HudSlots.hold(owner) and the free-roam layer goes quiet until drop(owner) (or the
# owner is freed). Claims made with {"roam": true} are hidden by the manager while a hold exists (the manager owns the
# `visible` of such a control: its layer shows / hides children or a parent instead); other free-roam code asks
# HudSlots.quiet().
# Modal cards: HudSlots.curtain(card, true) clears the screen for a card (rank card, fail card): every CanvasLayer below
# it is moved off screen until curtain(card, false).
# opts: "roam" (bool, above), "fit" (bool: the control is resized to its minimum size at every layout, for labels and
# panels that grow with their text).
# A claimed control must be a direct child of a CanvasLayer or of a full-rect Control (not of a Container); its anchors
# become top-left. World-anchored drawing (enemy tags, edge arrows) and centre popups are not slot items.
# The design viewport is 1280x720 (stretch canvas_items): columns of up to 300 px left and right of a 620 px centre fit
# without pushing.
# Fix round: a pushed claim is clamped to the screen (it may then overlap, which problems() reports, but it never leaves
# the screen), and a claim the push loop cannot settle in MAX_PUSH steps is logged in debug builds.
class_name HudSlots
extends Node

enum {TOP_LEFT, TOP_CENTER, TOP_RIGHT, BOTTOM_LEFT, BOTTOM_CENTER, BOTTOM_RIGHT}
const PASS: Array[int] = [TOP_CENTER, TOP_LEFT, TOP_RIGHT, BOTTOM_LEFT, BOTTOM_CENTER, BOTTOM_RIGHT]
const SIDE: float = 24.0
const TOP: float = 18.0
const BOTTOM: float = 24.0
const GAP: float = 6.0
const MIN_PX: float = 2.0
const CURTAIN_SHIFT := Vector2(0.0, 100000.0)
const MAX_PUSH: int = 32

class Claim:
	var c: Control
	var slot: int = 0
	var rank: int = 0            # index of the slot in PASS
	var order: int = 0
	var seq: int = 0
	var roam: bool = false
	var fit: bool = false
	var seen_vis: bool = false
	var seen_size: Vector2 = Vector2.ZERO
	var rect: Rect2 = Rect2()
	var placed: bool = false

static var _inst: HudSlots = null

var claims: Array[Claim] = []
var layouts: int = 0             # tests: how many layouts ran
var _holds: PackedInt64Array = PackedInt64Array()
var _seq: int = 0
var _dirty: bool = true
var _quiet: bool = false
var _vp: Vector2 = Vector2.ZERO
var _placed: Array[Rect2] = []
var _curtains: Dictionary = {}   # card instance id -> [[layer instance id, offset before], ...]


# ---------------------------------------------------------------------------------------------------------------
# Static API
# ---------------------------------------------------------------------------------------------------------------
## The manager (created under the tree root on first use; null without a SceneTree).
static func instance() -> HudSlots:
	if _inst != null and is_instance_valid(_inst):
		return _inst
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	var found: Node = tree.root.get_node_or_null("HudSlots")
	if found is HudSlots:
		_inst = found
		return _inst
	_inst = HudSlots.new()
	_inst.name = "HudSlots"
	tree.root.add_child.call_deferred(_inst)   # the root may be busy setting up the first scene
	return _inst


## Gives `c` a place in `slot` (see the header). Claiming again moves it to the new slot / order.
static func claim(c: Control, slot: int, order: int = 0, opts: Dictionary = {}) -> void:
	var m: HudSlots = instance()
	if m == null or c == null:
		return
	m._claim(c, slot, order, opts)


## Takes `c` out of its slot (a freed control leaves by itself).
static func release(c: Control) -> void:
	if _inst == null or not is_instance_valid(_inst):
		return
	for i: int in _inst.claims.size():
		if _inst.claims[i].c == c:
			_inst.claims.remove_at(i)
			_inst._dirty = true
			return


## A mission HUD takes priority: the free-roam layer is quiet until drop(owner) or until `owner` is freed.
static func hold(owner: Object) -> void:
	var m: HudSlots = instance()
	if m == null or owner == null:
		return
	var id: int = owner.get_instance_id()
	if not m._holds.has(id):
		m._holds.append(id)
	m._sync_quiet()


static func drop(owner: Object) -> void:
	if _inst == null or not is_instance_valid(_inst) or owner == null:
		return
	var i: int = _inst._holds.find(owner.get_instance_id())
	if i >= 0:
		_inst._holds.remove_at(i)
	_inst._sync_quiet()


## true while a mission HUD holds the screen: the free-roam layer shows nothing of its own.
static func quiet() -> bool:
	if _inst == null or not is_instance_valid(_inst):
		return false
	return _inst._has_hold()


## Lays out now (tests, screenshots, a layer that needs its rect in the same frame).
static func layout_now() -> void:
	if _inst != null and is_instance_valid(_inst) and _inst.is_inside_tree():
		_inst._process(0.0)
		_inst.layout()


## The placed rect of a claimed control (Rect2() when it is not claimed or not shown).
static func rect_of(c: Control) -> Rect2:
	if _inst == null or not is_instance_valid(_inst):
		return Rect2()
	for k: Claim in _inst.claims:
		if k.c == c:
			return k.rect if k.placed else Rect2()
	return Rect2()


## Tests: [control, rect] of every claim placed by the last layout.
static func placed() -> Array:
	var out: Array = []
	if _inst == null or not is_instance_valid(_inst):
		return out
	for k: Claim in _inst.claims:
		if k.placed and is_instance_valid(k.c):
			out.append([k.c, k.rect])
	return out


## Tests: one line per pair of placed claims that intersect or per claim outside the viewport (empty = sound layout).
static func problems() -> PackedStringArray:
	var out := PackedStringArray()
	var list: Array = placed()
	if list.is_empty():
		return out
	var screen := Rect2(Vector2.ZERO, _inst._vp)
	for i: int in list.size():
		var a: Rect2 = list[i][1]
		if not screen.grow(0.5).encloses(a):
			out.append("%s %s leaves the screen %s" % [(list[i][0] as Control).get_path(), a, screen])
		for j: int in range(i + 1, list.size()):
			if a.intersects(list[j][1]):
				out.append("%s %s covers %s %s" % [(list[i][0] as Control).get_path(), a, (list[j][0] as Control).get_path(), list[j][1]])
	return out


## A modal card (the rank card, the fail card) has the screen to itself: curtain(card, true) moves every CanvasLayer drawn
## below it off screen (its `offset`, which no HUD layer uses; `visible` is not touched, so no layer's own show / hide logic
## is disturbed and nothing is left hidden by mistake), curtain(card, false) puts them back. Layers of the autoloads
## (GameFX fades, the pause menu) stay. A card freed without closing its curtain is caught by the manager.
static func curtain(card: CanvasLayer, on: bool) -> void:
	var m: HudSlots = instance()
	if m == null or card == null:
		return
	var id: int = card.get_instance_id()
	if not on:
		m._open_curtain(id)
		return
	if m._curtains.has(id) or not card.is_inside_tree():
		return
	var moved: Array = []
	for n: Node in card.get_tree().root.find_children("*", "CanvasLayer", true, false):
		var cl: CanvasLayer = n
		if cl == card or cl.layer >= card.layer or cl.is_ancestor_of(card) or _in_autoload(cl):
			continue
		moved.append([cl.get_instance_id(), cl.offset])
		cl.offset += CURTAIN_SHIFT
	m._curtains[id] = moved


static func _in_autoload(n: Node) -> bool:
	var p: Node = n
	while p != null and p.get_parent() != null and p.get_parent().get_parent() != null:
		p = p.get_parent()
	return p != null and String(p.name) in ["GameFX", "StageManager", "StoryDirector", "HudSlots"]


## Tests: forgets every claim and hold.
static func reset() -> void:
	if _inst == null or not is_instance_valid(_inst):
		return
	_inst.claims.clear()
	_inst._holds.clear()
	_inst._quiet = false
	_inst._dirty = true


# ---------------------------------------------------------------------------------------------------------------
func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000          # after the layers decided what shows this frame


func _claim(c: Control, slot: int, order: int, opts: Dictionary) -> void:
	var k: Claim = null
	for i: int in claims.size():
		if claims[i].c == c:
			k = claims[i]
			claims.remove_at(i)
			break
	if k == null:
		k = Claim.new()
		k.c = c
		_seq += 1
		k.seq = _seq
	k.slot = slot
	k.rank = PASS.find(slot)
	k.order = order
	k.roam = bool(opts.get("roam", false))
	k.fit = bool(opts.get("fit", false))
	var at: int = claims.size()
	for i: int in claims.size():
		var o: Claim = claims[i]
		if k.rank < o.rank or (k.rank == o.rank and (k.order < o.order or (k.order == o.order and k.seq < o.seq))):
			at = i
			break
	claims.insert(at, k)
	c.set_anchors_preset(Control.PRESET_TOP_LEFT, true)
	# a control that grows with its text keeps its far edge until the next layout
	c.grow_horizontal = Control.GROW_DIRECTION_BEGIN if slot == TOP_RIGHT or slot == BOTTOM_RIGHT else (Control.GROW_DIRECTION_BOTH if slot == TOP_CENTER or slot == BOTTOM_CENTER else Control.GROW_DIRECTION_END)
	c.grow_vertical = Control.GROW_DIRECTION_END if _is_top(slot) else Control.GROW_DIRECTION_BEGIN
	if k.roam:
		c.visible = not _quiet
	_dirty = true


static func _is_top(slot: int) -> bool:
	return slot == TOP_LEFT or slot == TOP_CENTER or slot == TOP_RIGHT


func _has_hold() -> bool:
	var i: int = _holds.size() - 1
	while i >= 0:
		if not is_instance_id_valid(_holds[i]):
			_holds.remove_at(i)
		i -= 1
	return not _holds.is_empty()


func _sync_quiet() -> void:
	var q: bool = _has_hold()
	if q == _quiet:
		return
	_quiet = q
	for k: Claim in claims:
		if k.roam and is_instance_valid(k.c):
			k.c.visible = not q
	_dirty = true


func _shown(k: Claim) -> bool:
	return k.c.is_inside_tree() and k.c.is_visible_in_tree()


func _size_of(k: Claim) -> Vector2:
	var m: Vector2 = k.c.get_combined_minimum_size()
	if k.fit:
		return m
	var s: Vector2 = k.c.size
	return Vector2(maxf(s.x, m.x), maxf(s.y, m.y))


func _open_curtain(card_id: int) -> void:
	if not _curtains.has(card_id):
		return
	for pair: Array in _curtains[card_id]:
		var cl: Object = instance_from_id(int(pair[0])) if is_instance_id_valid(int(pair[0])) else null
		if cl is CanvasLayer:
			(cl as CanvasLayer).offset = pair[1]
	_curtains.erase(card_id)


func _process(_delta: float) -> void:
	if not _curtains.is_empty():
		for id: int in _curtains.keys():
			if not is_instance_id_valid(id):
				_open_curtain(id)        # the card was freed without closing its curtain
	_sync_quiet()
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp != _vp:
		_vp = vp
		_dirty = true
	var i: int = claims.size() - 1
	while i >= 0:
		var k: Claim = claims[i]
		if not is_instance_valid(k.c):
			claims.remove_at(i)
			_dirty = true
		elif not _dirty:
			var v: bool = _shown(k)
			if v != k.seen_vis or (v and _size_of(k) != k.seen_size):
				_dirty = true
		i -= 1
	if _dirty:
		layout()


## Places every visible claim (see the header). Cheap: a few dozen controls, only when something changed.
func layout() -> void:
	_dirty = false
	layouts += 1
	_placed.clear()
	if _vp == Vector2.ZERO and is_inside_tree():
		_vp = get_viewport().get_visible_rect().size
	var cur: int = -1
	var cursor: float = 0.0
	for k: Claim in claims:
		k.placed = false
		if not is_instance_valid(k.c):
			continue
		k.seen_vis = _shown(k)
		if not k.seen_vis:
			continue
		var s: Vector2 = _size_of(k)
		k.seen_size = s
		if s.x < MIN_PX or s.y < MIN_PX:
			continue
		var top: bool = _is_top(k.slot)
		if k.slot != cur:
			cur = k.slot
			cursor = TOP if top else _vp.y - BOTTOM
		var x: float = SIDE
		if k.slot == TOP_CENTER or k.slot == BOTTOM_CENTER:
			x = floorf((_vp.x - s.x) * 0.5)
		elif k.slot == TOP_RIGHT or k.slot == BOTTOM_RIGHT:
			x = _vp.x - SIDE - s.x
		var r := Rect2(Vector2(x, cursor if top else cursor - s.y), s)
		var guard: int = 0
		var moved: bool = true
		while moved and guard < MAX_PUSH:
			moved = false
			guard += 1
			for p: Rect2 in _placed:
				if r.grow(GAP - 0.01).intersects(p):
					r.position.y = p.end.y + GAP if top else p.position.y - GAP - s.y
					moved = true
		if moved and OS.is_debug_build():
			push_warning("HudSlots: %s not settled after %d pushes (%s)" % [k.c.get_path(), MAX_PUSH, r])
		# every push stays on the screen (a crowded stack overlaps at the edge rather than leave it)
		if _vp != Vector2.ZERO:
			r.position.x = clampf(r.position.x, 0.0, maxf(_vp.x - s.x, 0.0))
			r.position.y = clampf(r.position.y, 0.0, maxf(_vp.y - s.y, 0.0))
		if k.fit and k.c.size != s:
			k.c.size = s
		if k.c.global_position != r.position:
			k.c.global_position = r.position
		k.rect = r
		k.placed = true
		_placed.append(r)
		cursor = r.end.y + GAP if top else r.position.y - GAP
