# File: res://scripts/stage/WarmUp.gd
# The story warm-ups (Wave 9 stream dojo, spec 2026-11-17-waves-8-9-master-design.md 17.2) on Drill: one prompt at a
# time, untimed (Drill "beats" 0, no demonstration); the next appears when the move lands. Each plays once per save
# (StoryDirector.flags[flag], set when it ends, skipped or not); a held [Tab] (HOLD_S) skips it.
#
# ===== API =====
#   var w := WarmUp.new(); mission.add_child(w)
#   w.setup({"flag": "tut_melee", "title": "Chú Bảy: Ra đòn thử chú coi.", "hud": canvas_layer,
#       "prompts": [{"id": "punch3", "say": "Đấm ba đòn", "key": "chuột trái x3", "need": {"light": 3}, "feed": ""}, ...]})
#   w.melee(player, combat, at, roam)  # optional: a padded partner (a MeleeFight of one "clone", AI off) at `at` fed per
#                                      #   prompt ("guard", "daze", "light", "heavy": again every REFEED_S until answered)
#                                      #   and the real combat signals answering: "light", "guard_break", "counter",
#                                      #   "dodge" (a red strike rolled through), "finisher"
#   w.start(); w.note(event)           # other hosts forward their own events ("aim", "shot", "reload", "cover", ...)
#   signal finished(skipped)           # the last prompt answered or [Tab] held; the partner is gone by then
#   WarmUp.seen(flag) / WarmUp.mark(flag)   # the once-per-save flag (no StoryDirector: never seen, mark does nothing)
#   tab_override: true / false holds or releases [Tab] (tests); result = the Drill tally
# No autoload identifiers (it compiles before the autoloads in tests). No node lookups or allocation per frame.
# ===============
class_name WarmUp
extends Node

signal finished(skipped: bool)

const HOLD_S: float = 0.8
const GAP_S: float = 0.6
const REFEED_S: float = 2.2
const DODGE_GRACE_S: float = 0.6
const HP_FLOOR: float = 0.35
const HP_BACK: float = 0.6
const T_SKIP: String = "giữ [Tab] bỏ qua"
const T_OK: String = "ĐƯỢC!"
const T_PARTNER: String = "Học viên bảo vệ"
## The banner's width (design px): inside the 620 px centre column and clear of the radio panel (StoryMission.RADIO_W
## from the left edge), so the two never push each other off their places; longer lines wrap.
const BANNER_W: float = 360.0
const INK := Color("#1B0F33")
const GOLD := Color("#FFD23F")
const CYAN := Color("#8FF6FF")
const GREEN := Color("#9BEA7A")

var flag: String = ""
var title: String = ""
var drill: Drill
var tab_override: Variant = null
var result: Dictionary = {}
var panel: PanelContainer
var title_label: Label
var say_label: Label
var key_label: Label
var hint_label: Label
# the melee partner
var fight: MeleeFight
var combat: PlayerCombat
var partner: MeleeEnemy
var _tab_t: float = 0.0
var _clock: float = 0.0
var _roll_t: float = -99.0
var _attacks_seen: int = 0
var _hp_seen: float = 0.0
var _kind: String = ""


static func _sd() -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("StoryDirector") if tree != null and tree.root != null else null


## The warm-up `flag` already played in this save.
static func seen(f: String) -> bool:
	var sd: Node = _sd()
	return sd != null and bool((sd.get("flags") as Dictionary).get(f, false))


static func mark(f: String) -> void:
	var sd: Node = _sd()
	if sd != null and f != "":
		(sd.get("flags") as Dictionary)[f] = true


func setup(o: Dictionary) -> void:
	name = "WarmUp"
	flag = String(o.get("flag", ""))
	title = String(o.get("title", ""))
	var calls: Array = []
	for p: Variant in o.get("prompts", []):
		var c: Dictionary = (p as Dictionary).duplicate(true)
		c["beats"] = 0
		calls.append(c)
	drill = Drill.new()
	add_child(drill)
	drill.setup({"calls": calls, "demo_beats": 0, "gap_s": GAP_S, "repeat": false, "feed": _feed, "refeed_s": REFEED_S})
	drill.opened.connect(_on_opened)
	drill.answered.connect(_on_answered)
	drill.finished.connect(_on_finished)
	var hud: Node = o.get("hud")
	if hud != null:
		_build_banner(hud)


## A padded partner in blue at `at` (facing the player) for the melee prompts, on the player's own PlayerCombat.
func melee(pl: ThirdPersonController, c: PlayerCombat, at: Vector3, roam: Node3D = null) -> void:
	fight = MeleeFight.new()
	fight.name = "WarmUpFight"
	add_child(fight)
	var fo: Dictionary = {"player": pl, "combat": c, "force_unarmed": true, "max_attackers": 1, "auto_checkpoint": false,
		"seed": 4100}
	if roam != null:
		fo["roam"] = roam
	fight.setup(fo)
	combat = fight.combat
	fight.add_wave([{"archetype": "clone", "at": at, "opts": {"ai": false, "label": T_PARTNER, "seed": 4100,
		"body": {"preset": "vovinam", "seed": 4107, "female": false, "backpack": false, "glasses": false},
		"stats": {"hp": 100000.0, "stagger_max": 100000.0, "finisher_ko": false, "heavy_mix": false}}}])
	fight.start()
	partner = fight.alive()[0] if not fight.alive().is_empty() else null
	_attacks_seen = partner.attacks if partner else 0
	_hp_seen = combat.hp
	combat.hit_landed.connect(_on_hit_landed)
	combat.countered.connect(_on_countered)
	combat.finisher.connect(_on_finisher)
	combat.hp_changed.connect(_on_hp_changed)


func start() -> void:
	_clock = 0.0
	_tab_t = 0.0
	drill.start()


func note(event: String, n: int = 1) -> void:
	if drill != null:
		drill.note(event, n)


func running() -> bool:
	return drill != null and drill.running()


## The open prompt's id ("" between prompts).
func current_id() -> String:
	return String(drill.current().get("id", "")) if drill != null and drill.is_open() else ""


func _physics_process(delta: float) -> void:
	if drill == null or not drill.running():
		return
	_clock += delta
	var held: bool = bool(tab_override) if tab_override != null else Input.is_physical_key_pressed(KEY_TAB)
	_tab_t = _tab_t + delta if held else 0.0
	if hint_label:
		hint_label.modulate.a = 1.0 if _tab_t <= 0.0 else 0.5 + 0.5 * absf(sin(_tab_t * 12.0))
	if _tab_t >= HOLD_S:
		drill.skip()
		return
	if partner == null or not is_instance_valid(partner) or combat == null:
		return
	if combat.is_dodging():
		_roll_t = _clock
	if partner.attacks > _attacks_seen:
		_attacks_seen = partner.attacks
		var r: String = String(partner.results.back()) if not partner.results.is_empty() else "miss"
		if _kind == "heavy" and (r == "dodged" or r == "miss") and _clock - _roll_t <= DODGE_GRACE_S:
			note("dodge")


## Drill "feed" (n = 0 when the prompt opens, then every REFEED_S while it is not answered).
func _feed(c: Dictionary, _n: int) -> void:
	_kind = String(c.get("feed", ""))
	if partner == null or not is_instance_valid(partner):
		return
	match _kind:
		"guard":
			partner.force_block(REFEED_S + 0.4)
		"daze":
			if not partner.is_dazed():
				partner.force_daze()
		"light", "heavy":
			partner.force_attack(_kind)


func _on_hit_landed(target: Node3D, kind: String, res: String) -> void:
	if target != partner or res == "blocked" or res == "ignored" or res == "dodged":
		return
	if kind == "jab" or kind == "cross" or kind == "elbow":
		note("light")
	elif kind == "heavy" and res == "guard_break":
		note("guard_break")


func _on_countered(e: Node3D) -> void:
	if e == partner:
		note("counter")


func _on_finisher(e: Node3D) -> void:
	if e == partner:
		note("finisher")


## The warm-up never knocks the hero out: under HP_FLOOR of his HP he is back to HP_BACK (in the damage call).
func _on_hp_changed(hp: float) -> void:
	var hit: bool = hp < _hp_seen - 0.01
	_hp_seen = hp
	if hit and combat != null and hp < combat.max_hp * HP_FLOOR:
		combat.hp = combat.max_hp * HP_BACK
		_hp_seen = combat.hp
		combat.hp_changed.emit(combat.hp)


func _on_opened(c: Dictionary) -> void:
	if panel == null:
		return
	panel.visible = true
	say_label.text = String(c.get("say", ""))
	key_label.text = String(c.get("key", ""))
	key_label.add_theme_color_override("font_color", GOLD)


func _on_answered(_c: Dictionary) -> void:
	if key_label:
		key_label.text = T_OK
		key_label.add_theme_color_override("font_color", GREEN)


func _on_finished(t: Dictionary) -> void:
	result = t
	mark(flag)
	_unhook()
	if panel:
		panel.visible = false
	if fight != null and is_instance_valid(fight):
		fight.stop()
		fight.queue_free()
	fight = null
	partner = null
	finished.emit(bool(t.get("skipped", false)))


## The host's PlayerCombat outlives the warm-up (the roam's): its signals let go of it, so a host that keeps the WarmUp
## does not keep the drill's HP floor (35 % -> 60 %) for the rest of the mission.
func _unhook() -> void:
	if combat == null or not is_instance_valid(combat):
		return
	if combat.hit_landed.is_connected(_on_hit_landed):
		combat.hit_landed.disconnect(_on_hit_landed)
	if combat.countered.is_connected(_on_countered):
		combat.countered.disconnect(_on_countered)
	if combat.finisher.is_connected(_on_finisher):
		combat.finisher.disconnect(_on_finisher)
	if combat.hp_changed.is_connected(_on_hp_changed):
		combat.hp_changed.disconnect(_on_hp_changed)


func _build_banner(hud: Node) -> void:
	panel = PanelContainer.new()
	panel.name = "WarmUpBanner"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.03, 0.13, 0.92)
	sb.border_color = GOLD
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 22.0
	sb.content_margin_right = 22.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	panel.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)
	panel.custom_minimum_size = Vector2(BANNER_W, 0.0)
	title_label = _lab(title, 16, CYAN)
	say_label = _lab("", 26, Color.WHITE)
	key_label = _lab("", 18, GOLD)
	hint_label = _lab(T_SKIP, 14, Color("#BDC3C7"))
	for l: Label in [title_label, say_label, key_label, hint_label]:
		vb.add_child(l)
	title_label.visible = title != ""
	panel.visible = false
	hud.add_child(panel)
	HudSlots.claim(panel, HudSlots.TOP_CENTER, 3, {"fit": true})


func _lab(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(BANNER_W - 44.0, 0.0)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 6)
	return l


func _exit_tree() -> void:
	if panel != null and is_instance_valid(panel):
		panel.queue_free()
