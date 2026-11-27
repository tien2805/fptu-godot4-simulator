# File: res://scripts/mischief/CampusDetectors.gd
# The campus page of the notebook (Wave 10 stream mischief2, spec 2026-11-17-waves-8-9-master-design.md 9.3, "Trang
# campus", 780 CV; plan docs/superpowers/plans/2026-11-26-w10-mischief2.md T3). Detectors in the PrankDetectors pattern,
# each with its own reaction (react(ctx), called by PrankReactions.play). Campus points are campus-local
# (FPTUCampusBuilder) through the roam's campus_xf.
#   XinVia       the emote "Cúi chào" within 4 m of the toad statue of the courtyard: "ting", a glint in its eyes. The
#                bow that ticks the line (the campus page open) holds Perks "prank.xin_via" once: class_free_miss topped
#                up to 1 in total (via_value: the max with Linh's, never the sum), until the next class or stage result,
#                a slot, a new day, a change of StoryDirector.active, a load or a new story (another roam scene), the
#                menu (a scene that is neither the roam nor a class) (XinViaWatch, under /root/StageManager: it outlives
#                the roam). Later bows only ting.
#   TamHoSen     on foot within 7 m of the lotus pond's centre: one star, Chú Bảy's whistle from the gate, Lu barks.
#   NguGat       the emote "Ngủ gật" in the canteen while cô Tư (built here while the player is near) turns every 5 to 7
#                s with a 0.6 s head tell; only seconds slept behind her back count, 20 in total; caught: the ladle.
#   ThayOi       on campus with a Mr.T officer after him (WantedDirector.count_role("mr_t")), then escaped with 2 stars.
#   TrongTruong  [E] three times at the bronze drum within 8 s: nearby pedestrians pour out cheering, the hall's speaker
#                calls them back (no extra actors).
#   Photobomb    by day, eight Vovinam peers and the master stand in formation by the pitch (built within 120 m);
#                Siuuu within 6 m of them: all copy it, the master stares, then does it too.
#   KhongDatXe   riding from within 15 m of one campus gate to within 15 m of the other, never under 40 km/h, no bust.
#                No star of its own (world2's ZoneRules courtyard heat gives it).
#   BanCuaLu     [E] feeds Lu (AllyPowers' follower, or a node in group "lu") a cá viên (15 CV), then Lu head-butts a
#                pursuer (AllyPowers.butts) on campus within FED_S.
# No autoload identifiers (compiled before the autoloads in tests): StoryDirector and StageManager through /root.
class_name CampusDetectors
extends RefCounted

const KMH: float = 1.0 / 3.6
const T_FEED: String = "Cho Lu ăn cá viên · %d Cóc Vàng"
const T_POOR: String = "Không đủ Cóc Vàng mua cá viên"
const XIN_VIA: String = "prank.xin_via"
const ROAM_SCENE: String = "res://scenes/FreeRoam.tscn"
## The classes that read StageShell.free_misses().
const CLASS_SCENES: Array[String] = ["res://scenes/Stage3_ClassroomFAP.tscn", "res://scenes/Stage4_Vovinam.tscn"]


static func make(kind: String) -> PrankDetectors.Detector:
	match kind:
		"XinVia":
			return XinVia.new()
		"TamHoSen":
			return TamHoSen.new()
		"NguGat":
			return NguGat.new()
		"ThayOi":
			return ThayOi.new()
		"TrongTruong":
			return TrongTruong.new()
		"Photobomb":
			return Photobomb.new()
		"KhongDatXe":
			return KhongDatXe.new()
		"BanCuaLu":
			return BanCuaLu.new()
	return null


## The roam's campus transform (FreeRoam.campus_xf), else the real plot's.
static func xf(book: MischiefBook) -> Transform3D:
	var v: Variant = book.roam.get("campus_xf") if book.roam else null
	return v if v is Transform3D else FPTUCampusBuilder.real_plot_transform()


## A campus-local point in the world.
static func world(book: MischiefBook, local: Vector3) -> Vector3:
	return xf(book) * local


static func on_campus(book: MischiefBook, p: Vector3) -> bool:
	var l: Vector3 = xf(book).affine_inverse() * p
	return FPTUCampusBuilder.plot_rect().has_point(Vector2(l.x, l.z))


## The toad statue, the lotus pond, the bronze drum, the canteen, the Vovinam formation (campus-local).
static func toad_local() -> Vector3:
	return Vector3(FPTUCampusBuilder.lobby_u() + 8.0, 0.0, FPTUCampusBuilder.ring_courtyard_rect().position.y + 7.0)


static func pond_local() -> Vector3:
	var c: Vector2 = FPTUCampusBuilder.ring_courtyard_rect().get_center()
	return Vector3(c.x + 11.0, 0.0, c.y + 3.0)


static func drum_local() -> Vector3:
	return Vector3(FPTUCampusBuilder.lobby_u(), 0.0, FPTUCampusBuilder.RING_V0 + FPTUCampusBuilder.LONG_D * 0.5)


static func formation_local() -> Vector3:
	return Vector3(7.5, 0.0, 105.0)


## Releases the xin_via hold (the watcher calls it; tests too).
static func release_via() -> void:
	Perks.release(XIN_VIA)


static func via_held() -> bool:
	return Perks.held.has(XIN_VIA)


## Total plays of every stage (StageManager.best_stats), -1 without a StageManager.
static func plays_total(tree: SceneTree) -> int:
	var sm: Node = tree.root.get_node_or_null("StageManager") if tree else null
	if sm == null:
		return -1
	var n: int = 0
	var bs: Variant = sm.get("best_stats")
	if bs is Dictionary:
		for k: Variant in (bs as Dictionary).keys():
			var b: Variant = (bs as Dictionary)[k]
			if b is Dictionary:
				n += int((b as Dictionary).get("plays", 0))
	return n


## Where the watcher lives: under the StageManager autoload (it outlives every scene; a direct child of /root would be
## taken for a new scene by GameFX, which resets its effects), else /root.
static func watch_parent(tree: SceneTree) -> Node:
	var sm: Node = tree.root.get_node_or_null("StageManager")
	return sm if sm != null else tree.root


## The free misses xin_via adds: enough to make 1 in total with every other class_free_miss source (Linh's perk, owned
## or held), never more: max(1, others) = others + via_value(). 0 when the others already give 1.
static func via_value() -> float:
	var others: float = 0.0
	for src: Variant in Perks.table.keys():
		if String(src) != XIN_VIA and not Perks.held.has(src) and Progress.has(String(src)):
			others += float((Perks.table[src] as Dictionary).get("class_free_miss", 0.0))
	for src2: Variant in Perks.held.keys():
		if String(src2) != XIN_VIA and Perks.held[src2] is Dictionary:
			others += float((Perks.held[src2] as Dictionary).get("class_free_miss", 0.0))
	return clampf(1.0 - others, 0.0, 1.0)


## Holds xin_via (via_value) and makes sure the watcher runs (one), with what it compares against.
static func hold_via(tree: SceneTree) -> XinViaWatch:
	Perks.hold(XIN_VIA, {"class_free_miss": via_value()})
	if tree == null:
		return null
	var host: Node = watch_parent(tree)
	var w: Node = host.get_node_or_null("XinViaWatch")
	var nw: XinViaWatch = w as XinViaWatch if w is XinViaWatch and not w.is_queued_for_deletion() else null
	if nw == null:
		nw = XinViaWatch.new()
		nw.name = "XinViaWatch"
		host.add_child.call_deferred(nw)
	nw.remember(tree)
	return nw


static func is_roam_scene(n: Node) -> bool:
	return n != null and n.scene_file_path == ROAM_SCENE


static func is_class_scene(n: Node) -> bool:
	return n != null and n.scene_file_path in CLASS_SCENES


## Releases the xin_via hold on the next stage or class result (StageManager.best_stats plays grow), a slot spent, a new
## day (StoryDirector.slot_spent / day_changed, and its day or active read at each poll: load_game, from_dict and
## new_story set them without the signal), another roam scene than the bow's (a load, a new story, a class quit back to
## the roam) or a scene that is neither the roam nor a class (the menu, a story lair). Lives under the StageManager
## autoload (a class runs in another scene than the roam); polls once a second; frees itself once the hold is gone.
class XinViaWatch extends Node:
	const POLL_S: float = 1.0
	var plays0: int = -1
	var day0: int = -1
	var active0: bool = false
	var scene0: int = 0                   # instance id of the roam scene of the bow (0: none, a test)
	var _t: float = 0.0

	## What the hold is compared against: the plays, the story day and active, the roam scene.
	func remember(tree: SceneTree) -> void:
		plays0 = CampusDetectors.plays_total(tree)
		var sd: Node = tree.root.get_node_or_null("StoryDirector")
		day0 = int(sd.get("day")) if sd and "day" in sd else -1
		active0 = bool(sd.get("active")) if sd and "active" in sd else false
		scene0 = tree.current_scene.get_instance_id() if tree.current_scene else 0

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		var sd: Node = get_node_or_null("/root/StoryDirector")
		if sd:
			if sd.has_signal("slot_spent"):
				sd.connect("slot_spent", _on_slot)
			if sd.has_signal("day_changed"):
				sd.connect("day_changed", _on_day)

	func _process(delta: float) -> void:
		_t += delta
		if _t >= POLL_S:
			_t = 0.0
			poll()

	## The hold gone, a stage result, another day or story state, another scene: release and leave. Else the value
	## follows Linh's perk (an unlock after the bow keeps the total at 1).
	func poll() -> void:
		if not CampusDetectors.via_held():
			queue_free()
			return
		var tree: SceneTree = get_tree()
		var n: int = CampusDetectors.plays_total(tree)
		if plays0 >= 0 and n > plays0:
			done()
			return
		var sd: Node = tree.root.get_node_or_null("StoryDirector")
		if sd and "day" in sd and (int(sd.get("day")) != day0 or bool(sd.get("active")) != active0):
			done()
			return
		var cs: Node = tree.current_scene
		if cs != null:                    # null: between two scenes
			if CampusDetectors.is_roam_scene(cs):
				if scene0 != 0 and cs.get_instance_id() != scene0:
					done()
					return
			elif not CampusDetectors.is_class_scene(cs):
				done()
				return
		var v: float = CampusDetectors.via_value()
		var now: Dictionary = Perks.held.get(CampusDetectors.XIN_VIA, {})
		if not is_equal_approx(float(now.get("class_free_miss", 0.0)), v):
			Perks.hold(CampusDetectors.XIN_VIA, {"class_free_miss": v})

	func _on_slot(_day: int, _use: String) -> void:
		done()

	func _on_day(_day: int) -> void:
		done()

	func done() -> void:
		CampusDetectors.release_via()
		queue_free()


## "Xin vía Cóc Vàng": the emote cui_chao within R of the toad statue (EmoteDirector.started).
class XinVia extends PrankDetectors.Detector:
	const R: float = 4.0
	var bows: int = 0                     # tests

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		listen(b.emotes(), &"started", _on_started)

	func toad() -> Vector3:
		return CampusDetectors.world(book, CampusDetectors.toad_local())

	func _on_started(emote_id: String) -> void:
		if emote_id != "cui_chao" or not book.armed() or book.refused() or book.mounted():
			return
		if MischiefBook.flat(book.ppos(), toad()) > R:
			return
		bows += 1
		var t: Vector3 = toad()
		book.sound("ting", t + Vector3(0.0, 3.0, 0.0), 0.0, 1.2)
		_glint(t)
		# only the bow that ticks the line holds (a closed page ticks nothing, a done line never fires again)
		if not done() and MischiefBook.page_open("campus") and fire({"at": t}):
			CampusDetectors.hold_via(book.get_tree() if book.is_inside_tree() else null)

	## Two golden sparks in the toad's eyes for a second (campus-local eyes at toad + (+-0.5, 3.7, 1.2)).
	func _glint(t: Vector3) -> void:
		var bs: Basis = CampusDetectors.xf(book).basis
		for sx: float in [-0.5, 0.5]:
			var s := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.12
			sm.height = 0.24
			s.mesh = sm
			var m := StandardMaterial3D.new()
			m.albedo_color = Color("#FFF3A0")
			m.emission_enabled = true
			m.emission = Color("#FFE04A")
			m.emission_energy_multiplier = 4.0
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			s.material_override = m
			s.name = "ToadGlintL" if sx < 0.0 else "ToadGlintR"
			book.add_child(s)
			s.global_position = t + bs * Vector3(sx, 3.72, 1.32)
			book.keep(s, 1.2)

	func react(_ctx: Dictionary) -> void:
		if book.roam and book.roam.has_method("flash_hint"):
			book.roam.call("flash_hint", "Cóc Vàng phù hộ: tiết học tới được sai 1 lần")


## "Tắm hồ sen": on foot within R of the lotus pond's centre, at the water's height. 2 Hz.
class TamHoSen extends PrankDetectors.Detector:
	const R: float = 7.0
	const MAX_Y: float = 1.2

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		ticks = true

	func pond() -> Vector3:
		return CampusDetectors.world(book, CampusDetectors.pond_local())

	func tick() -> void:
		if done() or book.mounted():
			return
		var p: Vector3 = book.ppos()
		if p.y <= MAX_Y and MischiefBook.flat(p, pond()) <= R:
			fire({"at": p})

	## One campus star; Chú Bảy's whistle from the gate, Lu barks, a splash.
	func react(ctx: Dictionary) -> void:
		var p: Vector3 = ctx.get("at", book.ppos())
		book.sound("splash", p, 0.0, 1.1)
		PrankReactions.one_star(book)
		var gate: Vector3 = CampusDetectors.world(book, FPTUCampusBuilder.main_gate_local())
		var near_gate: Vector3 = p + (gate - p).limit_length(22.0)
		book.later(0.6, func() -> void: book.sound("whistle", near_gate, 2.0, 1.0))
		book.later(1.1, func() -> void: book.sound("bark", near_gate, 0.0, 1.0))
		book.later(0.8, func() -> void: book.say(near_gate + Vector3(0.0, 2.2, 0.0), "Ê! Lên khỏi hồ coi con!", 3.0))


## "Ngủ gật ở căn tin": cô Tư stands at the canteen counter (LADY_LOCAL off the canteen centre) while the player is
## within BUILD_M. Her cycle: her back to the room BACK_MIN..BACK_MAX s, a TELL_S head turn, then LOOK_S facing him. The
## emote ngu_gat within SLEEP_M of the canteen centre counts its seconds (at 2 Hz) while she is not looking; asleep when
## she looks: the ladle on the pot, the hero jumps, the count starts again. NEED_S in total: done.
class NguGat extends PrankDetectors.Detector:
	const BUILD_M: float = 35.0
	const FREE_M: float = 55.0
	const SLEEP_M: float = 10.0
	const NEED_S: float = 20.0
	const BACK_MIN: float = 5.0
	const BACK_MAX: float = 7.0
	const TELL_S: float = 0.6
	const LOOK_S: float = 1.6
	const LADY_LOCAL := Vector3(0.0, 0.0, -6.0)
	var lady: Node3D = null
	var phase: String = "back"            # back | tell | look
	var phase_end: float = 0.0
	var slept: float = 0.0
	var caught: int = 0                   # tests
	var _rng := RandomNumberGenerator.new()

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		ticks = true
		_rng.seed = 6161
		listen(b, &"scene_cut", _hide)

	func canteen() -> Vector3:
		return CampusDetectors.world(book, FPTUCampusBuilder.canteen_center())

	func lady_spot() -> Vector3:
		return CampusDetectors.world(book, FPTUCampusBuilder.canteen_center() + LADY_LOCAL)

	func _build() -> void:
		PerfOverlay.mark("Sổ tay: cô Tư căn tin")
		lady = Node3D.new()
		lady.name = "CoTu"
		var model: Node3D = CharacterBuilder.build({"preset": "cook", "female": true, "seed": 6262})
		model.name = "Model"
		lady.add_child(model)
		book.add_child(lady)
		var at: Vector3 = lady_spot()
		var roam: Node = book.roam
		if roam and roam.has_method("find_free_spot"):
			var s: Variant = roam.call("find_free_spot", at, 0.0, 3)
			if s is Vector3:
				at = s
		lady.global_position = at
		_set_phase("back")

	func _free() -> void:
		if is_instance_valid(lady):
			lady.queue_free()
		lady = null
		slept = 0.0

	## A cut: she hides and stops (kept for after it, no rebuild); the count starts again.
	func _hide() -> void:
		if is_instance_valid(lady):
			lady.visible = false
			lady.process_mode = Node.PROCESS_MODE_DISABLED
		slept = 0.0

	func shown() -> bool:
		return is_instance_valid(lady) and lady.visible

	## Back: she faces away from the canteen centre; tell: half turned; look: facing the player.
	func _set_phase(ph: String) -> void:
		phase = ph
		var m: Node3D = book.actor_model(lady)
		match ph:
			"back":
				phase_end = book.clock + _rng.randf_range(BACK_MIN, BACK_MAX)
				if m:
					var c: Vector3 = canteen()
					var away: Vector3 = lady.global_position * 2.0 - c
					book.face(lady, away)
			"tell":
				phase_end = book.clock + TELL_S
				if m:
					m.rotation.y += 0.7
			"look":
				phase_end = book.clock + LOOK_S
				book.face(lady, book.ppos())

	func looking() -> bool:
		return is_instance_valid(lady) and phase == "look"

	func asleep_here() -> bool:
		var e: EmoteDirector = book.emotes()
		return e != null and e.active and e.emote_id == "ngu_gat" and not book.mounted() \
			and MischiefBook.flat(book.ppos(), canteen()) <= SLEEP_M

	func tick() -> void:
		var d: float = MischiefBook.flat(book.ppos(), canteen())
		if lady == null:
			if d <= BUILD_M and not book.cut_active():
				_build()
			return
		if d > FREE_M:
			_free()
			return
		if not lady.visible:
			if book.cut_active():
				return
			lady.visible = true
			lady.process_mode = Node.PROCESS_MODE_INHERIT
		while book.clock >= phase_end:
			match phase:
				"back":
					_set_phase("tell")
				"tell":
					_set_phase("look")
				_:
					_set_phase("back")
		if not asleep_here():
			return
		if looking():
			_catch()
			return
		slept += MischiefBook.TICK_S
		if slept >= NEED_S and not done() and fire({"at": book.ppos()}):
			slept = 0.0

	## The ladle on the pot; the hero jumps awake; the count starts again.
	func _catch() -> void:
		caught += 1
		slept = 0.0
		book.sound("ladle", lady.global_position, 2.0, 1.0)
		book.say(lady, "Ngủ ở đây hả con?!", 2.4)
		var pl: Node3D = book.player()
		var m: Variant = pl.get("model") if pl else null
		if m is Node3D:
			book.hop(m, 0.5, 0.45)

	## She lays a tray over him like a blanket.
	func react(_ctx: Dictionary) -> void:
		var p: Vector3 = book.ppos()
		if is_instance_valid(lady):
			book.say(lady, "Ngủ ngon nha con.", 3.0)
		var tray := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.48, 0.03, 0.34)
		tray.mesh = bm
		tray.material_override = StreetDetectors.mat(Color("#B9C2C9"))
		tray.name = "Tray"
		book.add_child(tray)
		tray.global_position = p + Vector3(0.0, 2.0, 0.0)
		book.drop(tray, p + Vector3(0.0, 0.55, 0.0), 8.0)


## "Thầy ơi em đây": on campus with a Mr.T after him (2 Hz), then WantedDirector.escaped with a peak of PEAK stars.
class ThayOi extends PrankDetectors.Detector:
	const PEAK: int = 2
	var seen: bool = false

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		ticks = true
		listen(b.wanted(), &"escaped", _on_escaped)
		listen(b.wanted(), &"busted", _on_busted)

	func tick() -> void:
		var w: WantedDirector = book.wanted()
		if w and w.count_role("mr_t") > 0 and CampusDetectors.on_campus(book, book.ppos()):
			seen = true

	func _on_escaped(peak: int) -> void:
		if seen and peak >= PEAK and not done():
			fire({"at": book.ppos()})
		seen = false

	func _on_busted(_catcher: String) -> void:
		seen = false

	## Mr.T, out of breath, a few metres behind.
	func react(ctx: Dictionary) -> void:
		var p: Vector3 = ctx.get("at", book.ppos())
		var pl: Node3D = book.player()
		var back: Vector3 = p + Vector3(4.0, 0.0, 0.0)
		if pl and pl.has_method("facing_dir"):
			var f: Vector3 = pl.call("facing_dir")
			back = p - Vector3(f.x, 0.0, f.z).normalized() * 5.0
		var t: Node3D = book.spawn_actor("mr_t", back, p, 9.0)
		book.play_clip(t, "bow", 3.0)
		book.say(t, "Em... đứng lại... thầy trừ điểm chuyên cần!", 3.6)


## "Trống trường": [E] "Đánh trống" at the bronze drum (on foot), NEED hits within WINDOW s.
class TrongTruong extends PrankDetectors.Detector:
	const RADIUS: float = 3.2
	const NEED: int = 3
	const WINDOW: float = 8.0
	const POUR_N: int = 20
	const POUR_R: float = 70.0
	const LABEL: String = "Đánh trống"
	var hits: Array[float] = []
	var entry: int = 0

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		entry = Interact.add(b, func() -> Vector3: return drum() + Vector3(0.0, 1.0, 0.0), RADIUS,
			func() -> String: return "" if book.refused() else LABEL, hit)

	func drum() -> Vector3:
		return CampusDetectors.world(book, CampusDetectors.drum_local())

	func hit() -> bool:
		if book.mounted() or book.refused():
			return false
		var t: float = book.clock
		book.sound("drum", drum() + Vector3(0.0, 1.6, 0.0), 4.0, 0.9 + 0.05 * float(hits.size() % 3))
		hits.append(t)
		while not hits.is_empty() and t - hits[0] > WINDOW:
			hits.remove_at(0)
		if hits.size() >= NEED and not done() and fire({"at": drum()}):
			hits.clear()
		return true

	## The pedestrians near the drum pour into the courtyard cheering "Ra chơi!"; the hall's speaker calls them back in.
	func react(_ctx: Dictionary) -> void:
		var d: Vector3 = drum()
		var cc: Vector2 = FPTUCampusBuilder.ring_courtyard_rect().get_center()
		var yard: Vector3 = CampusDetectors.world(book, Vector3(cc.x, 0.0, cc.y))
		var who: Array = PrankReactions.near_peds(book, d, POUR_R, POUR_N, true)
		var k: int = 0
		for v: Variant in who:
			var ped: Pedestrian = v
			var a: float = TAU * float(k) / float(maxi(who.size(), 1))
			var spot := Vector3(yard.x + cos(a) * 5.0, ped.global_position.y, yard.z + sin(a) * 5.0)
			var travel: float = MischiefBook.flat(ped.global_position, spot) / 2.6
			if not ped.react_emote("look", yard, travel + 4.0):
				continue
			if ped.model:
				CharacterBuilder.set_speed(ped.model, 2.6)
			book.walk_to(ped, spot, 2.6, func() -> void:
				if is_instance_valid(ped) and ped.model:
					CharacterBuilder.set_speed(ped.model, 0.0)
					CharacterBuilder.play(ped.model, "cheer", 2.5))
			if k == 0:
				book.later_for(ped, 1.0, func(x: Node3D) -> void: book.say(x, "Ra chơi!", 2.2))
			k += 1
		book.set_meta("drum_pour", k)
		var hall: Vector3 = d + Vector3(0.0, 3.0, 0.0)     # the hall's speaker above the drum (the brief: no extra actors)
		book.later(4.5, func() -> void:
			book.sound("whistle", hall, -2.0, 1.1)
			book.say(hall, "Vô lớp lại hết! Chưa tới giờ ra chơi!", 3.2))

	func disarm() -> void:
		super.disarm()
		if entry > 0:
			Interact.remove(entry)
			entry = 0


## "Siuuu giữa lớp võ": by day the class stands in formation (eight peers in two rows of four facing the master) at
## formation_local() while the player is within BUILD_M: one rig per 2 Hz tick (PerfOverlay.mark around each cold
## build), the squad complete after PEERS + 1 ticks. Hidden (its rigs' processing stopped) beyond FREE_M, at night or
## in a cut, and shown again with the same rigs: never rebuilt. Siuuu (EmoteDirector.started "siuuu") within R of the
## formation centre, the squad complete and shown: done.
class Photobomb extends PrankDetectors.Detector:
	const BUILD_M: float = 120.0
	const FREE_M: float = 140.0
	const R: float = 6.0
	const PEERS: int = 8
	var squad: Node3D = null
	var peers: Array[Node3D] = []
	var master: Node3D = null
	var builds: int = 0                   # rigs built (tests: one per tick, none again after a hide)

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		ticks = true
		listen(b.emotes(), &"started", _on_started)
		listen(b, &"scene_cut", _hide)

	func centre() -> Vector3:
		return CampusDetectors.world(book, CampusDetectors.formation_local())

	func complete() -> bool:
		return master != null and peers.size() == PEERS

	func shown() -> bool:
		return is_instance_valid(squad) and squad.visible

	func tick() -> void:
		var d: float = MischiefBook.flat(book.ppos(), centre())
		var want: bool = d <= (FREE_M if shown() else BUILD_M) and not book.night() and not book.cut_active()
		if not want:
			_hide()
			return
		if squad == null:
			squad = Node3D.new()
			squad.name = "VovinamClass"
			book.add_child(squad)
			squad.global_position = centre()
		if not squad.visible:
			squad.visible = true
			squad.process_mode = Node.PROCESS_MODE_INHERIT
		if not complete():
			_build_next()

	## One rig: the next peer, the master last.
	func _build_next() -> void:
		var bs: Basis = CampusDetectors.xf(book).basis
		var c: Vector3 = centre()
		var face: Vector3 = bs * Vector3(1.0, 0.0, 0.0)     # campus +x: toward the master
		var side: Vector3 = bs * Vector3(0.0, 0.0, 1.0)
		var k: int = peers.size()
		if k < PEERS:
			PerfOverlay.mark("Sổ tay: lớp võ %d" % k)
			var row: int = k / 4
			var col: int = k % 4
			var at: Vector3 = c + side * ((float(col) - 1.5) * 1.6) - face * (float(row) * 1.8)
			peers.append(_person("vovinam", at, at + face, 7100 + k * 13, "Peer_%d" % k))
		else:
			PerfOverlay.mark("Sổ tay: lớp võ thầy")
			master = _person("master", c + face * 3.4, c, 7200, "Master")
		builds += 1

	func _person(preset: String, at: Vector3, look: Vector3, seed_v: int, nm: String) -> Node3D:
		var root := Node3D.new()
		root.name = nm
		var m: Node3D = CharacterBuilder.build({"preset": preset, "seed": seed_v})
		m.name = "Model"
		root.add_child(m)
		squad.add_child(root)
		root.global_position = at
		book.face(root, look)
		CharacterBuilder.play(m, "stance")
		return root

	## Out of sight: hidden, its AnimationPlayers stopped with it (PROCESS_MODE_DISABLED); the rigs stay for later.
	func _hide() -> void:
		if is_instance_valid(squad) and squad.visible:
			squad.visible = false
			squad.process_mode = Node.PROCESS_MODE_DISABLED

	func _on_started(emote_id: String) -> void:
		if emote_id != "siuuu" or not complete() or not shown() or book.night() or book.mounted() or done():
			return
		if MischiefBook.flat(book.ppos(), centre()) <= R:
			fire({"at": book.ppos()})

	## All eight copy it; the master stares, then does it too.
	func react(_ctx: Dictionary) -> void:
		for k: int in peers.size():
			book.later_for(peers[k], 0.5 + 0.12 * float(k), func(x: Node3D) -> void: book.play_clip(x, "cheer_once", 1.6))
		if is_instance_valid(master):
			book.face(master, book.ppos())
			book.say(master, "...", 1.8)
			book.later_for(master, 2.2, func(x: Node3D) -> void:
				book.play_clip(x, "cheer_once", 1.6)
				book.say(x, "Siuuu!", 2.0))


## "Không dắt xe": on the bike, from within GATE_M of one campus gate to within GATE_M of the other, never under MIN_KMH
## at a 2 Hz tick, inside MAX_S, no bust. No star here (world2's ZoneRules courtyard heat).
class KhongDatXe extends PrankDetectors.Detector:
	const GATE_M: float = 15.0
	const MIN_KMH: float = 40.0
	const MAX_S: float = 60.0
	var from_gate: int = -1
	var t0: float = 0.0

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		ticks = true
		listen(b.wanted(), &"busted", func(_c: String) -> void: from_gate = -1)

	func gates() -> Array[Vector3]:
		return [CampusDetectors.world(book, FPTUCampusBuilder.main_gate_local()),
			CampusDetectors.world(book, FPTUCampusBuilder.west_gate_local())]

	func speed() -> float:
		var bk: Node3D = book.bike()
		if bk == null:
			return 0.0
		var v: Variant = bk.get("current_speed_ms")
		return absf(float(v)) if v != null else 0.0

	func tick() -> void:
		if done() or not book.mounted():
			from_gate = -1
			return
		var p: Vector3 = book.ppos()
		var fast: bool = speed() >= MIN_KMH * CampusDetectors.KMH
		var g: Array[Vector3] = gates()
		if from_gate < 0:
			for i: int in g.size():
				if fast and MischiefBook.flat(p, g[i]) <= GATE_M:
					from_gate = i
					t0 = book.clock
			return
		if not fast or book.clock - t0 > MAX_S:
			from_gate = -1
			return
		var other: int = 1 - from_gate
		if MischiefBook.flat(p, g[other]) <= GATE_M:
			from_gate = -1
			fire({"at": g[other]})

	## The guard at the far gate whistles "Xuống xe dắt bộ!" and gives up, bent over.
	func react(ctx: Dictionary) -> void:
		var at: Vector3 = ctx.get("at", book.ppos())
		var p: Vector3 = book.ppos()
		book.sound("whistle", at, 2.0, 1.0)
		var gd: Node3D = book.spawn_actor("guard", at + (at - p).normalized() * 3.0 + Vector3(2.0, 0.0, 0.0), p, 8.0)
		book.say(gd, "Xuống xe dắt bộ!", 2.4)
		book.later_for(gd, 2.4, func(x: Node3D) -> void: book.play_clip(x, "bow", 3.0))


## "Bạn của Lu": [E] on Lu (on foot) feeds him a cá viên (PRICE CV, Progress.spend); within FED_S Lu head-butts a
## pursuer (AllyPowers.butts grows) while the player is on campus: done.
class BanCuaLu extends PrankDetectors.Detector:
	const PRICE: int = 15
	const FED_S: float = 120.0
	const RADIUS: float = 2.2
	var fed_until: float = -1.0
	var butts0: int = 0
	var entry: int = 0
	var feeds: int = 0                    # tests
	var _lu: Node3D = null                # found at the 2 Hz tick (and on arm), not on every Interact query (M3)

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		ticks = true
		entry = Interact.add(b, _lu_pos, RADIUS, _label, feed, {"priority": 1})
		find_lu()

	func powers() -> AllyPowers:
		var r: Node = book.roam
		var n: Node = r.get_node_or_null("PrankWheel/AllyPowers") if r else null
		return n as AllyPowers

	## Looks Lu up: AllyPowers' follower, else a node of the group "lu" (world2 places him), else null.
	func find_lu() -> Node3D:
		_lu = null
		var ap: AllyPowers = powers()
		if ap and is_instance_valid(ap.lu):
			_lu = ap.lu
		elif book.is_inside_tree():
			var g: Node = book.get_tree().get_first_node_in_group("lu")
			if g is Node3D:
				_lu = g
		return _lu

	## Lu as last found (null once freed).
	func lu() -> Node3D:
		return _lu if is_instance_valid(_lu) else null

	func fed() -> bool:
		return fed_until >= 0.0 and book.clock < fed_until

	func _lu_pos() -> Variant:
		var l: Node3D = lu()
		return l.global_position + Vector3(0.0, 0.4, 0.0) if l else null

	## Nothing on a closed campus page: the 15 CV are never asked there (review S6).
	func _label() -> String:
		return "" if fed() or lu() == null or not MischiefBook.page_open("campus") else T_FEED % PRICE

	func feed() -> bool:
		var l: Node3D = lu()
		if l == null or fed() or book.mounted() or book.refused() or not MischiefBook.page_open("campus"):
			return false
		if not Progress.spend(PRICE, "Cá viên cho Lu"):
			if book.roam and book.roam.has_method("flash_hint"):
				book.roam.call("flash_hint", T_POOR)
			return true
		feeds += 1
		fed_until = book.clock + FED_S
		var ap: AllyPowers = powers()
		butts0 = ap.butts if ap else 0
		book.sound("bark", l.global_position, -2.0, 1.2)
		book.say(l, "Gâu!", 1.6)
		book.hop(l, 0.3, 0.35)
		return true

	func tick() -> void:
		find_lu()
		if done() or not fed():
			return
		var ap: AllyPowers = powers()
		if ap and ap.butts > butts0 and CampusDetectors.on_campus(book, book.ppos()):
			butts0 = ap.butts
			fire({"lu": lu()})

	## The guard sits down: "Con Lu... sao mày..."; Lu wags (two hops).
	func react(ctx: Dictionary) -> void:
		var p: Vector3 = book.ppos()
		var gd: Node3D = book.spawn_actor("guard", p + Vector3(3.0, 0.0, 1.5), p, 9.0)
		book.play_clip(gd, "sit", 4.0)
		book.say(gd, "Con Lu... sao mày...", 3.0)
		var l: Variant = ctx.get("lu")
		if is_instance_valid(l) and l is Node3D:
			book.hop(l, 0.25, 0.3, 0.4)
			book.hop(l, 0.25, 0.3, 0.9)

	func disarm() -> void:
		super.disarm()
		if entry > 0:
			Interact.remove(entry)
			entry = 0
