# File: res://scripts/story/StoryRoam.gd
# Story layer of free roam (spec A2-D4, A2-D7, A2-D8, A2-D12, A2-D13): FreeRoam adds it as a child when StoryDirector.active.
# Owns the mission markers (glowing pink #FF4FA3 pillar + Label3D like the old hotspots, radar blip, map pin), the BE6 bed
# marker, [E] to start a beat (blocked while wanted, like the Phase W hotspot rule), the objective line (bottom centre for
# 6 s on every change), the day chip (ViceHUD in vice style, a plain label in classic), the phone [P] with toasts and an
# unread badge, the 3 a.m. call overlay, the owner's AI clip or its fallback cinematic, and the beat runner that chains
# cinematics through FreeRoam.play_cinematic and reports to StoryDirector.complete_step.
# Cost: marker distance checks at 10 Hz on precomputed positions, nothing allocated per frame.
# Anchors (computed once from MapData / the campus plot, same spots as the old hotspots): be6_door (the spawn, facing away
# from the tower), be6_plaza (the old Stage 1 hotspot), be6_bed (beside the lobby door), room311 (the courtyard face of the
# room 311 module; its stage faces the courtyard).
# Phase B (plan 2026-10-25-phase-b-integration.md): beat kinds mission / fight (one StoryMission child of FreeRoam at a
# time, mission_node; fail -> StoryFail "TOANG!" / "BỊ LỘ" with THỬ LẠI / VỀ THẾ GIỚI MỞ), horror (the Night Building scene
# through StoryDirector.launch_horror_beat), marker cinematics (a cine beat with an anchor waits for [E]), choice tails
# (slot_by_choice; a choice already recorded is never asked again), side markers (E2 locker, StoryDirector.grant_side),
# "after" cinematics on a win, "auto" beats started right after the previous one when entered live (a marker otherwise:
# Continue, VỀ THẾ GIỚI MỞ, wanted). Phase B anchors: campus_gate, chase_start, west_gate, corridor, locker, bench,
# canteen, lobby (campus-plot spots, map points for the cine stages).
# Horror polish (H-D7): a StoryNightEvents child runs the night scares of free roam (night_events).
# Phase C (plan 2026-10-26-phase-c-integration.md): missions bike_chase, bridge, sneak, gunfight, crates, forklift and the
# fight d2; the Day 3 container yard (LairYard) is built under FreeRoam while a "lair": "yard" beat is current (its
# missions get opts level + points; its cinematics play at the yard pad's "xf" with the yard's own copies hidden); beats of
# a dedicated lair scene (the Day 5 basement) are markers here: [E] (intro once) -> StoryDirector.launch_lair_beat. New
# anchors: duy_corner (BE6 lobby), bridge_road, bridge_bank, bridge_pillar, bridge_ledger (the Rạch Hầm bridge), yard_gate,
# yard_pad, yard_mid, yard_manifest. Mission results set flag_by_info flags; "after_at" stages an after cinematic.
# Day 6 (plan 2026-11-01-w4-day6.md): anchor lo_shop (the Trà Sữa Lọ shop by the Rạch Hầm bridge; the canal lair's marker).
# Day 2 "Tokyo Drift" (plan 2026-10-27-d2x-drift.md): mission drift_duel (MissionDriftDuel, beat d2_drift); its slot
# race_d2_drift is in MISSION_MUSIC for the catalogue, but SELF_MUSIC missions start their own track (the duel: silence
# under the countdown, the track on GO); the chase track is never replaced by the roam track between the two beats.
# Wave 9 stream week (spec 5.3, plan 2026-11-17-w9-week.md): kind "free" (the daytime slot): the bed marker at be6_bed
# reads "Ngủ tới tối" (Day 4 "Ngủ tới trưa") and has no story beam; [E] there asks once when the slot is unused (sleep
# confirm, [Enter] / [Esc] in _input before StageManager's pause key), then StoryDirector.end_free_beat; the time of day
# follows the slot (slot_spent -> after_tod); the guidance points at the class picked in the phone, if any.
class_name StoryRoam
extends Node

signal step_started(id: String)

const PINK := Color("#FF4FA3")
const MARKER_RADIUS: float = 2.5
## w7-travel: riding into a marker works too. The ring counts from farther out on the bike, the hint says to get off,
## and [E] gets off the bike and starts the beat.
const MOUNTED_RADIUS: float = 5.0
const MOUNTED_PREFIX: String = "[E] Xuống xe · "
const CHECK_S: float = 0.1
const OBJECTIVE_S: float = 6.0
const TOAST_S: float = 3.5
## Wave 7: widths of the objective bar (bottom centre) and of the phone toast (top-right column).
const BAR_W: float = 640.0
const TOAST_W: float = 300.0
const RUN_DELAY: float = 0.5
const RETURN_M: float = 3.5
const WARM: Array[String] = ["phone_ring_3am", "whisper_bed", "static_burst", "heartbeat", "breath", "violin_screech",
	"ba_dum_tss", "dun_dun_duun", "toang_sting", "success_fanfare", "sad_trombone", "record_scratch", "metal_creak",
	"boom", "call_hangup"]
const AUDIO_WAIT_MAX: float = 3.0
const BLOCKED_HINT: String = "Đang bị truy nã – cắt đuôi rồi hãy làm nhiệm vụ!"
const ON_FOOT_HINT: String = "Nhiệm vụ này phải đi bộ, không gọi xe được"
const MISSION_PHONE_HINT: String = "Đang làm nhiệm vụ, chưa xem điện thoại được"
const WANTED_ABORT_HINT: String = "Bị truy nã giữa nhiệm vụ! Cắt đuôi rồi quay lại cột hồng"

var roam: Node3D
var director: Node
var day7_clock: Day7Clock = null
var anchors: Dictionary = {}       # id -> {"pos": Vector3, "yaw": float, "return": Transform3D}
var markers: Dictionary = {}       # beat id -> Node3D
var marker_pos: Dictionary = {}    # beat id -> Vector2 (map plane)
var active_marker: String = ""
var busy: bool = false
var running: String = ""           # beat whose cinematic / call / video is playing
## Tests: extra CinePlayer opts ({"manual": true, "music": false}) and StoryCall opts ({"manual": true}).
var cine_opts: Dictionary = {}
var call_opts: Dictionary = {}
var ui: CanvasLayer
var objective_panel: PanelContainer
var objective_label: Label
var day_label: Label
## Owner playtest: the objective stays readable at all times as a small line under the day chip (classic style here,
## ViceHUD.set_objective in the vice style); hidden with the story HUD during cinematics. The 6 s centre flash stays.
var objective_line: Label
var toast_panel: PanelContainer
var toast_label: Label
var phone: StoryPhone
var call: StoryCall
var video: StoryVideo
var cards: CanvasLayer   # StoryIntroCards (ai_intro) or StoryDayCard (cine_day_start)
var runs: int = 0
var _check_t: float = 0.0
var _obj_t: float = 0.0
var _toast_t: float = 0.0
var _run_t: float = -1.0
var _hud_saved: Dictionary = {}
var _audio_wait: float = 0.0
var _marker_info: Dictionary = {}   # beat id -> {"kind", "title"} (hint_text without a beat lookup per tick)
var _toasts: Array[Array] = []        # queued [text, cue] while a toast is showing
var _won_id: String = ""              # the beat its win completed under the rank card (StoryMission.won)
var _toast_cur: Array = []             # the [text, cue] on the toast now
var toast_typer: StoryRadio = null    # Q5: a phone text types out with the sender's voice (UI bus)
## Wave 7 (stream hud): guidance to the story marker drawn on the HUD. `guide` (OffscreenMarkers on the story UI layer)
## puts an arrow with the marker's title and its metres on the screen edge while the marker is off screen (a small diamond
## over it while on screen, nothing inside GUIDE_NEAR_M); goal_m is the distance, shown under the objective
## (ViceHUD.set_distance, the classic line) every GUIDE_TEXT_S; the radar's fixed BE6 to FPTU route stays only while the
## marker is at one end of that road. (The 3D beam and the road line belong to stream travel.)
const GUIDE_NEAR_M: float = 14.0
const GUIDE_Y: float = 8.0
const GUIDE_TEXT_S: float = 0.5
const ROUTE_END_M: float = 450.0
var guide: OffscreenMarkers
var goal_m: float = -1.0
var _guide_id: int = -1
var _guide_t: float = 0.0
## Phase B: the running roam mission (StoryMission), the fail card, extra mission opts (tests: manual, clock_scale,
## manual_replay), side markers (side id -> side dict) and whether the current step was entered while this roam ran.
var mission_node: StoryMission = null
var mission_beat: Dictionary = {}
var fail_ui: StoryFail
var mission_opts: Dictionary = {}
var side_info: Dictionary = {}
var entered_live: bool = false
## Horror polish H-D7: the night scares of story free roam (StoryNightEvents).
var night_events: StoryNightEvents = null
## w4-endings T4: the night second chances at missed evidence (StoryNightSecrets: the ghost boat, the lift to 13).
var night_secrets: StoryNightSecrets = null
## w4-endings T5: the free-roam side activities (StorySideActivities: night races, ...). w8-world: created by SideHost
## (a RoamExtras system, every mode) and set here; null when the extras are off.
var side_activities: StorySideActivities = null
## w7-travel: the marker beam, the GPS line to the marker, the xe ôm trip skip (StoryTravel).
var travel: StoryTravel = null
## Phase C: the Day 3 container yard while a yard beat is current (else null).
var yard: LairYard = null
## w4-endings: the running ending sequence of d7_ending (else null).
var ending_runner: StoryEndingRunner = null
const MISSION_SCRIPTS: Dictionary = {"stakeout": "res://scripts/story/missions/MissionStakeout.gd",
	"chase": "res://scripts/story/missions/MissionChase.gd", "corridor": "res://scripts/story/missions/MissionCorridor.gd",
	"canteen": "res://scripts/story/missions/MissionCanteen.gd", "fight": "res://scripts/story/missions/MissionFight.gd",
	"bike_chase": "res://scripts/story/missions/MissionBikeChase.gd", "bridge": "res://scripts/story/missions/MissionBridge.gd",
	"sneak": "res://scripts/story/missions/MissionYardSneak.gd", "gunfight": "res://scripts/story/missions/MissionYardGunfight.gd",
	"crates": "res://scripts/story/missions/MissionCrates.gd", "forklift": "res://scripts/story/missions/MissionForklift.gd",
	"drift_duel": "res://scripts/story/missions/MissionDriftDuel.gd"}
## H-D8: owner music slot per mission (the Day 1 and Day 4 fights share mission_fight; Phase C C-D11: the Day 2 bridge
## horror beat plays the night building's tense track, the crates start on the coffin-dance meme).
const MISSION_MUSIC: Dictionary = {"stakeout": "mission_stakeout", "chase": "mission_chase", "corridor": "mission_corridor",
	"canteen": "mission_canteen", "fight": "mission_fight", "bike_chase": "mission_bike_chase", "bridge": "night_tense",
	"sneak": "mission_sneak", "gunfight": "mission_gunfight", "crates": "meme_coffin_dance", "forklift": "boss_d3",
	"drift_duel": "race_d2_drift"}
## Missions that start their own music (MissionDriftDuel: the chase track or silence under the countdown, its slot on GO).
const SELF_MUSIC: Array[String] = ["drift_duel"]
## Phase C: a fight's own slot (the Sói Xám duel), else MISSION_MUSIC.fight.
const FIGHT_MUSIC: Dictionary = {"d2": "boss_d2"}
## Phase C: the yard missions run on the yard level (mission -> LairYard.mission_points task).
const YARD_MISSIONS: Array[String] = ["sneak", "gunfight", "crates", "forklift"]
const MARKER_KINDS: Array[String] = ["stage", "bed", "mission", "fight", "horror", "cine", "lair", "free"]
## Wave 9: the sleep confirm of a free beat with its slot unused.
const T_SLEEP_ASK: String = "Buổi hôm nay chưa dùng. Ngủ tới %s luôn?  [Enter] Ngủ   [Esc] Thôi"
const T_SLEEP_ASK_NEXT: String = "Buổi hôm nay chưa dùng. Đi ngủ sang ngày tự do mới?  [Enter] Ngủ   [Esc] Thôi"
const T_BED_NEXT: String = "Đi ngủ (sang ngày tự do mới)"
const T_FREE_TOAST: String = "Ban ngày tự do: mở điện thoại [P], tab Hôm nay (đi học, nhắn bạn, ngủ tới tối)"
var sleep_confirm: PanelContainer = null
var sleep_confirm_label: Label = null
## Where the sleep confirm was opened (the player on the ground plane) and for which beat (review B1).
var _sleep_at: Vector2 = Vector2.ZERO
var _sleep_step: String = ""
## Wave 9: the class marker picked in the phone ("Chỉ đường"): the guidance of a free beat points at it (null = none).
var picked_target: Node3D = null
var picked_title: String = ""
## Wave 9: the five class markers (StoryClasses; shown during a free beat) and the class picked in the phone ("" none):
## StoryTravel's target in a free beat ("class:<id>").
var classes: StoryClasses = null
var picked_class: String = ""
## Wave 9: the "TỐI NGÀY 3" card when a free beat ends (StoryDirector.take_time_card): the screen comes back from dark
## over TIME_FADE_S (spec 5.3: night falls with a one-second fade), the card holds TIME_CARD_HOLD_S ("NGÀY TỰ DO N":
## TIME_CARD_DAY_S, spec 5.6) and fades over TIME_CARD_S. A centre popup (no slot, no fixed position).
const TIME_CARD_S: float = 1.0
const TIME_CARD_HOLD_S: float = 1.2
const TIME_CARD_DAY_S: float = 3.0
const TIME_FADE_S: float = 1.0
const TIME_FADE_ALPHA: float = 0.92
var time_card: Label = null
var time_fade: ColorRect = null
var _time_card_t: float = -1.0
var _time_fade_t: float = -1.0


func setup(r: Node3D) -> void:
	roam = r
	name = "StoryRoam"
	director = get_node_or_null("/root/StoryDirector")
	if director:
		director.call("register_roam", self)
	_compute_anchors()
	_build_ui()
	travel = StoryTravel.new()
	add_child(travel)
	travel.setup(roam, self, director)
	TodayPage.ensure()   # Wave 9: the phone's "Hôm nay" tab
	classes = StoryClasses.attach(roam, self, self)
	night_events = StoryNightEvents.new()
	add_child(night_events)
	night_events.setup(roam, self, director)
	night_secrets = StoryNightSecrets.new()
	add_child(night_secrets)
	night_secrets.setup(roam, self, director, night_events)
	day7_clock = Day7Clock.attach(self, director, _clock_should_show)   # Day 7 (w4-day7): the 08:00 countdown, shown on Day 7 only
	if director:
		director.connect("objective_changed", _on_objective)
		director.connect("text_received", _on_text)
		director.connect("day_changed", _on_day)
		director.connect("evidence_added", _on_evidence)
		director.connect("step_changed", _on_step)
		if director.has_signal("slot_spent"):
			director.connect("slot_spent", _on_slot_used)
	StoryAudio.warm(beat_cues(director.call("beat") if director else {}, director) + WARM)   # the current beat's cues first
	refresh()
	_run_t = RUN_DELAY


func _exit_tree() -> void:
	if director and is_instance_valid(director):
		for pair: Array in [["objective_changed", _on_objective], ["text_received", _on_text], ["day_changed", _on_day],
				["evidence_added", _on_evidence], ["step_changed", _on_step], ["slot_spent", _on_slot_used]]:
			if director.has_signal(String(pair[0])) and director.is_connected(String(pair[0]), pair[1]):
				director.disconnect(String(pair[0]), pair[1])
		director.call("register_roam", null)


# ---------------------------------------------------------------------------
# Anchors and markers
# ---------------------------------------------------------------------------
func _compute_anchors() -> void:
	var md: MapData = roam.get("md")
	var sp: Transform3D = md.spawn_transform()
	var fwd: Vector3 = -sp.basis.z
	var right: Vector3 = sp.basis.x
	var sp_yaw: float = sp.basis.get_euler().y
	anchors["be6_door"] = {"pos": sp.origin, "yaw": sp_yaw}
	var plaza: Vector3 = sp.origin + fwd * 7.0 + right * 3.0
	anchors["be6_plaza"] = {"pos": plaza, "yaw": sp_yaw, "return": _return_xf(plaza, sp.origin)}
	var bed: Vector3 = sp.origin - fwd * 2.5 - right * 3.5
	anchors["be6_bed"] = {"pos": bed, "yaw": sp_yaw, "return": _return_xf(bed, sp.origin + fwd * 3.0)}
	var campus_xf: Transform3D = roam.get("campus_xf")
	var ring_c: Rect2 = FPTUCampusBuilder.ring_courtyard_rect()
	var r311: Vector3 = FPTUCampusBuilder.room311_center()
	var court: Vector3 = campus_xf * Vector3(ring_c.get_center().x, 0.0, ring_c.get_center().y)
	var room: Vector3 = campus_xf * Vector3(r311.x, 0.0, ring_c.position.y + 1.5)
	var d: Vector3 = court - room
	d.y = 0.0
	d = d.normalized() if d.length_squared() > 0.01 else Vector3(0.0, 0.0, -1.0)
	# stage -Z points from the module into the courtyard: the corridor opening is behind the actors (+Z)
	anchors["room311"] = {"pos": room, "yaw": atan2(-d.x, -d.z), "stage_pos": room + d * 5.0, "return": _return_xf(room, court)}
	# Phase B (campus-plot local spots; corridor and canteen at the cine stages' map points)
	_campus_anchor("campus_gate", campus_xf * Vector3(10.0, 0.0, 6.0), campus_xf * Vector3(10.0, 0.0, -5.0))
	_campus_anchor("chase_start", campus_xf * Vector3(112.0, 0.0, 103.5), campus_xf * Vector3(100.0, 0.0, 103.5))
	_campus_anchor("west_gate", campus_xf * Vector3(176.0, 0.0, 7.0), campus_xf * Vector3(176.0, 0.0, 14.0))
	_campus_anchor("corridor", Vector3(-7.34, 0.0, 7.06), court)
	_campus_anchor("locker", campus_xf * Vector3(60.0, 0.0, 33.0), campus_xf * Vector3(60.0, 0.0, 41.0))
	_campus_anchor("bench", campus_xf * Vector3(66.0, 0.0, 45.0), campus_xf * Vector3(60.0, 0.0, 45.0))
	_campus_anchor("canteen", Vector3(-31.17, 0.0, -4.51), Vector3(-31.17, 0.0, -10.0))
	_campus_anchor("lobby", campus_xf * Vector3(85.5, 0.0, 11.0), campus_xf * Vector3(85.5, 0.0, 3.0))
	# Phase C: Anh Duy's corner of the BE6 lobby (the Day 2 / Day 5 markers; the basement stairs), the Rạch Hầm bridge
	# (measured map points beside the deck: the cine stage "bridge" at (2145, 150) is clear 14 x 10), the container yard
	_campus_anchor("duy_corner", sp.origin + fwd * 3.5 - right * 6.0, sp.origin + fwd * 3.5)
	# w4-endings: the night lift to floor 13 (StoryNightSecrets), on the far side of the BE6 front from Duy's corner, the
	# plaza and the bed spot (8 m+ from each), so its 6 m trigger never covers a mission marker
	var lift: Vector3 = sp.origin - fwd * 1.0 + right * 10.0
	if roam.has_method("find_free_spot"):
		var ls: Variant = roam.call("find_free_spot", lift, lift.y, 2)
		if ls is Vector3:
			lift = ls
	_campus_anchor("be6_lift", lift, sp.origin)
	_campus_anchor("bridge_road", Vector3(2133.0, 0.0, 184.0), Vector3(2145.0, 0.0, 150.0))
	_campus_anchor("bridge_bank", Vector3(2145.0, 0.0, 150.0), Vector3(2133.0, 0.0, 184.0))
	_campus_anchor("bridge_pillar", Vector3(2140.0, 0.0, 156.0), Vector3(2145.0, 0.0, 150.0))
	_campus_anchor("bridge_ledger", Vector3(2151.0, 0.0, 160.0), Vector3(2145.0, 0.0, 150.0))
	# Day 6 (w4-day6): the Trà Sữa Lọ shop is the cafe by the Rạch Hầm bridge (map POI at 2122.3, 118.5); its marker launches
	# the canal scene (StoryCanal)
	_campus_anchor("lo_shop", Vector3(2122.3, 0.0, 118.5), Vector3(2113.2, 0.0, 110.87))
	var yx := Transform3D(Basis(Vector3.UP, deg_to_rad(LairYard.YAW)), Vector3(LairYard.CENTER.x, 0.0, LairYard.CENTER.y))
	_campus_anchor("yard_gate", yx * Vector3(-29.0, 0.0, 8.5), yx * LairYard.SNEAK_START)
	_campus_anchor("yard_mid", yx * LairYard.MID, yx * (LairYard.MID + Vector3(0.0, 0.0, 4.0)))
	_campus_anchor("yard_manifest", yx * LairYard.MANIFEST, yx * (LairYard.MANIFEST + Vector3(-3.0, 0.0, 0.0)))
	_campus_anchor("yard_pad", yx * LairYard.PAD, yx * (LairYard.PAD + Vector3(0.0, 0.0, 4.0)))
	anchors["yard_pad"]["xf"] = Transform3D(yx.basis, yx * LairYard.PAD)


## Phase B anchor at `pos` (map point), facing and returning toward `toward`.
func _campus_anchor(id: String, pos: Vector3, toward: Vector3) -> void:
	var d: Vector3 = toward - pos
	d.y = 0.0
	anchors[id] = {"pos": pos, "yaw": atan2(-d.x, -d.z) if d.length_squared() > 0.01 else 0.0, "return": _return_xf(pos, toward)}


## Spot RETURN_M from `pos` toward `toward`, free for the player's capsule, facing the marker (FreeRoam hotspot rule).
func _return_xf(pos: Vector3, toward: Vector3) -> Transform3D:
	var away: Vector3 = toward - pos
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
	var back: Vector3 = pos + away * RETURN_M
	if roam.has_method("find_free_spot"):
		var spot: Variant = roam.call("find_free_spot", back, back.y, 8)
		if spot is Vector3:
			back = spot
	var face: Vector3 = back - pos
	face.y = 0.0
	if face.length_squared() < 0.01:
		face = away
	return Transform3D(Basis(Vector3.UP, atan2(face.x, face.z)), back)


## Transform for an anchor's return spot (StoryDirector.spawn after a win / on a fail).
func anchor_return(id: String) -> Variant:
	var a: Dictionary = anchors.get(id, {})
	return a.get("return", null)


func _rebuild_markers() -> void:
	for n: Node in markers.values():
		if is_instance_valid(n):
			n.queue_free()
	markers.clear()
	marker_pos.clear()
	_marker_info.clear()
	active_marker = ""
	side_info.clear()
	var b: Dictionary = director.call("beat") if director else {}
	var kind: String = String(b.get("kind", ""))
	if mission_node == null and kind in MARKER_KINDS and anchors.has(String(b.get("anchor", ""))):
		var title: String = bed_label(b, _bed_next_day()) if kind == "free" else String(b.get("title", ""))
		_add_marker(String(b["id"]), anchors[String(b["anchor"])]["pos"], title, kind)
	if mission_node == null and director:
		for sd: Dictionary in b.get("side", []):
			if bool(director.call("side_available", sd)) and anchors.has(String(sd.get("anchor", ""))):
				side_info[String(sd["id"])] = sd
				_add_marker(String(sd["id"]), anchors[String(sd["anchor"])]["pos"], String(sd.get("title", "")), "side")
	_sync_map()


func _add_marker(id: String, pos: Vector3, title: String, kind: String) -> void:
	var m: Node3D = _make_marker(id, pos, title, kind)
	markers[id] = m
	marker_pos[id] = Vector2(pos.x, pos.z)
	_marker_info[id] = {"kind": kind, "title": title}


func _make_marker(id: String, pos: Vector3, title: String, _kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "StoryMarker_" + id
	root.set_meta("beat", id)
	roam.add_child(root)
	root.global_position = pos
	var pillar := MeshInstance3D.new()
	pillar.name = "Pillar"
	var pm := CylinderMesh.new()
	pm.top_radius = 0.7
	pm.bottom_radius = 1.1
	pm.height = 5.0
	pillar.mesh = pm
	pillar.position = Vector3(0.0, 2.5, 0.0)
	pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pillar.material_override = _glow(0.32)
	root.add_child(pillar)
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	var rm := CylinderMesh.new()
	rm.top_radius = MARKER_RADIUS
	rm.bottom_radius = MARKER_RADIUS
	rm.height = 0.06
	ring.mesh = rm
	ring.position = Vector3(0.0, 0.16, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.material_override = _glow(0.55)
	root.add_child(ring)
	if _kind != "side" and _kind != "free":   # Wave 9: no story beam by day, the day has no single objective
		StoryTravel.add_beam(root, travel)   # w7-travel: the story marker shows over the rooftops (side markers stay low)
	for pair: Array in [["Title", title, 44, 5.7, Color(1.0, 0.95, 0.98)], ["Key", "[E]", 64, 6.5, PINK]]:
		var l := Label3D.new()
		l.name = String(pair[0])
		l.text = String(pair[1])
		l.font_size = int(pair[2])
		l.pixel_size = 0.011
		l.outline_size = 12
		l.modulate = pair[4]
		l.outline_modulate = Color(0.1, 0.02, 0.1, 0.95)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = Vector3(0.0, float(pair[3]), 0.0)
		MapBuilder.as_world_label(l)   # fix round: hidden under the open map (and in cinematics) like the world names
		root.add_child(l)
	return root


func _glow(alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(PINK.r, PINK.g, PINK.b, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = PINK
	m.emission_energy_multiplier = 1.6
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.set_meta("vice_done", true)
	return m


## Radar blips of the markers (FreeRoam._update_vice_hud).
func blips() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in marker_pos.keys():
		out.append({"pos": marker_pos[id], "color": PINK, "shape": "circle"})
	if side_activities:   # w5-side T3: the side activity starts and the night lanterns, labelled
		out.append_array(side_activities.blips())
	if night_secrets:
		out.append_array(night_secrets.blips())
	if classes:
		out.append_array(classes.blips())
	return out


## Map pins of the markers (FreeRoam._sync_map_hotspots).
func map_pins() -> Array:
	var out: Array = []
	for id: String in marker_pos.keys():
		out.append([marker_pos[id], PINK])
	if classes:
		out.append_array(classes.map_pins())
	return out


func _sync_map() -> void:
	if roam.has_method("_sync_map_hotspots"):
		roam.call("_sync_map_hotspots")


func player_xf() -> Variant:
	var pl: ThirdPersonController = roam.get("player")
	if pl == null:
		return null
	return Transform3D(Basis(Vector3.UP, pl.facing_yaw()), roam.call("roam_position"))


# ---------------------------------------------------------------------------
# UI
# ---------------------------------------------------------------------------
func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.name = "StoryUI"
	ui.layer = 3
	add_child(ui)
	var watch := UIWatch.new()   # runs while the tree is paused: the story HUD hides with the rest during cinematics
	watch.name = "UIWatch"
	watch.owner_roam = self
	add_child(watch)
	objective_panel = PanelContainer.new()
	objective_panel.name = "Objective"
	objective_panel.custom_minimum_size = Vector2(BAR_W, 0.0)
	objective_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.02, 0.12, 0.82)
	sb.border_color = PINK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	objective_panel.add_theme_stylebox_override("panel", sb)
	objective_panel.visible = false
	ui.add_child(objective_panel)
	# Wave 7 (stream hud): HudSlots places every piece. The 6 s objective bar sits in the bottom-centre stack above the
	# key strip, the stamina bar and a bike's kick hints; the classic-style day chip and objective are one top-left
	# claim of the free-roam layer (hidden while a mission holds the screen); the phone toast closes the top-right stack.
	HudSlots.claim(objective_panel, HudSlots.BOTTOM_CENTER, 3, {"fit": true})
	objective_label = _label("", 18, Color("#FFE6F3"))
	objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_panel.add_child(objective_label)
	var classic := VBoxContainer.new()
	classic.name = "ClassicStory"
	classic.add_theme_constant_override("separation", 0)
	classic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(classic)
	HudSlots.claim(classic, HudSlots.TOP_LEFT, 2, {"roam": true, "fit": true})
	day_label = _label("", 16, PINK)
	day_label.name = "DayChipClassic"
	classic.add_child(day_label)
	objective_line = _label("", 16, Color("#FFFFFF"))
	objective_line.name = "ObjectiveLine"
	objective_line.custom_minimum_size = Vector2(ViceHUD.STORY_W, 0.0)
	objective_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	classic.add_child(objective_line)
	toast_panel = PanelContainer.new()
	toast_panel.name = "Toast"
	toast_panel.custom_minimum_size = Vector2(TOAST_W, 0.0)
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tb := sb.duplicate() as StyleBoxFlat
	tb.border_color = Color("#3FF2FF")
	toast_panel.add_theme_stylebox_override("panel", tb)
	toast_panel.visible = false
	ui.add_child(toast_panel)
	HudSlots.claim(toast_panel, HudSlots.TOP_RIGHT, 20, {"fit": true})
	toast_label = _label("", 16, Color("#F4F1FF"))
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_panel.add_child(toast_label)
	guide = OffscreenMarkers.make(ui, roam.get("player"))
	guide.name = "GoalGuide"
	phone = StoryPhone.new()
	phone.mode = "story"   # w8-world: the story's phone shows the story pages (base review nit)
	phone.setup(director, roam.get("player"), roam)
	ui.add_child(phone)
	phone.opened_changed.connect(_on_phone_toggled)


## Wave 7 (stream hud): the open phone hides the roam HUD (clock, money, story column, radar, place name) as the map
## does; the key strip hides through FreeRoam._hint_text and phone texts wait (_toast_waits).
func _on_phone_toggled(open: bool) -> void:
	_update_chip()
	var vh: ViceHUD = roam.get("vice_hud")
	var map: Control = roam.get("map_overlay")
	if vh:
		vh.suppressed = open or (map != null and map.visible)
	roam.set("_hud_timer", 0.0)


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.1, 0.95))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _update_chip() -> void:
	if director == null:
		return
	var text: String = String(director.call("day_chip_text"))
	var line2: String = String(director.call("day_chip_line2")) if director.has_method("day_chip_line2") else ""
	if line2 != "":
		text += "\n" + line2   # Wave 9: "BAN NGÀY · Tối nay: Bến container"
	var unread: int = int(director.call("unread_count"))
	var vh: ViceHUD = roam.get("vice_hud")
	if vh:
		vh.set_day(text, unread)
	day_label.text = text + (" · Tin nhắn (%d)" % unread if unread > 0 else "")   # plain text, no symbol (owner rule)
	day_label.visible = not ViceHUD.style_active()
	var obj: String = String(director.get("objective"))
	if vh:
		vh.set_objective(obj)
		vh.set_distance(distance_text(goal_m))
	objective_line.text = obj + (" · " + distance_text(goal_m) if goal_m >= 0.0 else "")
	objective_line.visible = not ViceHUD.style_active() and obj != ""


## "320 m" / "1,2 km" ("" for a negative distance): whole metres under 100 m, tens of metres under 1 km.
static func distance_text(m: float) -> String:
	if m < 0.0:
		return ""
	if m < 100.0:
		return "%d m" % int(round(m))
	if m < 1000.0:
		return "%d m" % (int(round(m / 10.0)) * 10)
	return ("%.1f km" % (m / 1000.0)).replace(".", ",")


## Wave 7: the HUD guidance to the current beat's marker (10 Hz from _process; see `guide`).
func _sync_guidance() -> void:
	var id: String = String(director.get("step")) if director else ""
	var node: Node3D = null
	var free: bool = String((_marker_info.get(id, {}) as Dictionary).get("kind", "")) == "free"
	if free:
		# Wave 9: by day the guidance points at the class picked in the phone, never at the bed
		if mission_node == null and not HudSlots.quiet() and picked_target != null and is_instance_valid(picked_target):
			node = picked_target
	elif mission_node == null and not HudSlots.quiet() and markers.has(id) and is_instance_valid(markers[id]):
		node = markers[id] as Node3D          # (quiet: a side activity runs, it has its own markers)
	var nid: int = node.get_instance_id() if node != null else 0
	if nid != _guide_id:
		_guide_id = nid
		guide.clear()
		if node != null:
			var gt: String = picked_title if free else String((_marker_info.get(id, {}) as Dictionary).get("title", ""))
			guide.track(node, "goal", gt, GUIDE_Y)
		_sync_radar_route(node)
		_guide_t = 0.0
	if node == null:
		if goal_m >= 0.0:
			goal_m = -1.0
			_update_chip()
		return
	var p: Vector3 = roam.call("roam_position")
	var gp: Vector2 = Vector2(node.global_position.x, node.global_position.z) if free else marker_pos[id]
	goal_m = Vector2(p.x, p.z).distance_to(gp)
	guide.ref = roam.get("bike") if bool(roam.get("mounted")) else roam.get("player")
	guide.set_on(node, goal_m > GUIDE_NEAR_M)
	_guide_t -= CHECK_S
	if _guide_t <= 0.0:
		_guide_t = GUIDE_TEXT_S
		_update_chip()


## The radar's fixed BE6 to FPTU route helps only when the marker is at one end of that road; elsewhere it pointed the
## wrong way (the review's finding), so it is not drawn.
func _sync_radar_route(node: Node3D) -> void:
	var vh: ViceHUD = roam.get("vice_hud")
	var md: MapData = roam.get("md")
	if vh == null or vh.radar == null or md == null:
		return
	var pts: PackedVector2Array = md.route_points(40.0)
	var on_road: bool = false
	if node != null and pts.size() >= 2:
		var mp := Vector2(node.global_position.x, node.global_position.z)
		on_road = mp.distance_to(pts[0]) <= ROUTE_END_M or mp.distance_to(pts[pts.size() - 1]) <= ROUTE_END_M
	vh.radar.route = pts if on_road else PackedVector2Array()


func show_objective(text: String) -> void:
	if text == "" or mission_node != null or HudSlots.quiet():
		return   # Wave 7: no free-roam objective bar under a mission HUD (it hid the bike's kick prompts)
	objective_label.text = text
	objective_panel.visible = true
	_obj_t = OBJECTIVE_S


func toast(text: String, cue: String = "phone_buzz") -> void:
	if (toast_panel.visible and _toast_t > 0.0) or _toast_waits(cue):
		_toasts.append([text, cue])   # two texts from one beat both show, one after the other
		return
	toast_label.text = text
	toast_panel.visible = true
	_toast_cur = [text, cue]
	_type_toast(text, cue)
	_toast_t = maxf(TOAST_S, toast_typer.min_secs())
	if cue != "" and cue != RideCalls.CUE and roam.is_inside_tree():
		var sp := AudioStreamPlayer.new()
		sp.bus = CinePlayer._bus("SFX")
		sp.stream = CineAudio.sfx(cue)
		add_child(sp)
		sp.play()
		sp.finished.connect(sp.queue_free)


## W11 story2: nothing shows in the toast and nothing waits for it.
func toast_idle() -> bool:
	return _toasts.is_empty() and not (toast_panel.visible and _toast_t > 0.0)


## Wave 7 (stream hud): a phone text ("phone_buzz") waits while a mission runs (it used to pop over the weapon box in
## the middle of a boss fight) or while the phone covers the corner; mission feedback (evidence, win lines) shows at once.
func _toast_waits(cue: String) -> bool:
	var rc: StoryRankCard = mission_node.rank_card if mission_node != null and is_instance_valid(mission_node) else null
	if rc != null and is_instance_valid(rc) and rc.is_open:
		return true   # fix round: nothing pops (and plays its cue) under the rank card
	return cue == "phone_buzz" and (mission_node != null or (phone != null and phone.is_open()))


## Fix round: the first queued toast that need not wait, taken out of the queue ([] = none): a phone text waiting for
## the mission to end no longer holds back the mission's own toasts queued after it.
func _next_toast() -> Array:
	for i: int in _toasts.size():
		if not _toast_waits(String(_toasts[i][1])):
			var nx: Array = _toasts[i]
			_toasts.remove_at(i)
			return nx
	return []


## Q5: a text message "Sender: text" types out with the sender's blip voice; other toasts show at once.
func _type_toast(text: String, cue: String) -> void:
	if toast_typer == null:
		toast_typer = StoryRadio.new("UI")
		add_child(toast_typer)
	var sep: int = text.find(": ")
	var sender: String = text.substr(0, sep) if sep > 0 else ""
	if (cue != "phone_buzz" and cue != RideCalls.CUE) or sender == "":
		toast_typer.type_text(toast_label, text, "")
		return
	toast_typer.type_text(toast_label, text.substr(0, sep + 2), text.substr(sep + 2), "", DialogueVoice.voice_for("", sender))


func _on_objective(text: String) -> void:
	show_objective(text)
	_update_chip()


func _on_text(msg: Dictionary) -> void:
	toast("%s: %s" % [String(msg["from"]), String(msg["text"])])
	if phone.is_open():
		phone.refresh()
	_update_chip()


func _on_day(_d: int) -> void:
	_update_chip()


func _on_evidence(id: String) -> void:
	toast("Bằng chứng mới %s: %s" % [id, StoryMissions.evidence_name(id)], "success_fanfare")


func _on_step(_id: String) -> void:
	entered_live = true
	_run_t = 0.05 if not busy else -1.0
	if director:
		StoryAudio.warm(beat_cues(director.call("beat"), director))
		warm_mission_music(director.call("beat"))


# ---------------------------------------------------------------------------
# Beat runner
# ---------------------------------------------------------------------------
## Markers, chip and time of day for the current beat; plays it when it is a cinematic / call / video.
func refresh() -> void:
	if director == null:
		return
	cancel_sleep()   # Wave 9 review B1: the sleep confirm never outlives the beat it asked about
	if roam.get("cine_player") == null:
		roam.call("set_time_of_day", String(director.get("tod")))
	_sync_yard()
	_rebuild_markers()
	warm_mission_music(director.call("beat"))   # the marker is up: load its track ahead
	_update_chip()
	show_objective(String(director.get("objective")))
	_prepare_upcoming()
	if picked_class != "" and not bool(director.call("in_free_beat")):
		picked_class = ""
		pick_target(null, "")
	var tc: String = String(director.call("take_time_card")) if director.has_method("take_time_card") else ""
	if tc != "":
		show_time_card(tc)


## The next cinematic the current beat b will play, as [slot, anchor id] ([] = none): a cine beat's slot (not a choice
## already recorded), a video beat's fallback cinematic when the owner's clip is missing, an intro not seen yet, a mission
## or fight's "after" cinematic, or the auto cine beat that follows a mission / fight. Lair scenes play their own.
func upcoming_cinematic(b: Dictionary) -> Array:
	if b.is_empty() or director == null:
		return []
	var kind: String = String(b.get("kind", ""))
	var intro: String = String(b.get("intro", ""))
	var intro_due: bool = intro != "" and not bool((director.get("flags") as Dictionary).get("intro_" + intro, false))
	if StoryMissions.lair_scene(b) != "":
		return [intro, ""] if intro_due and mission_node == null else []
	match kind:
		"cine":
			var choice_id: String = String(b.get("choice", ""))
			if choice_id != "" and String(director.call("choice_of", choice_id)) != "":
				return []
			return [cine_slot(b), String(b.get("at", ""))]
		"video":
			var female: bool = bool((director.get("protagonist") as Dictionary).get("female", false))
			if StoryVideo.video_file(String(b.get("slot", "")), female) != "":
				return []
			return [String(b.get("slot", "")), String(b.get("at", ""))]
		"stage", "mission", "fight":
			if intro_due and mission_node == null:
				return [intro, String(b.get("anchor", "")) if kind == "stage" else ""]
			if kind == "stage":
				return []
			if b.has("after"):
				return [String(b["after"]), String(b.get("after_at", ""))]
			var nb: Dictionary = StoryMissions.beat(String(b.get("next", "")))
			if String(nb.get("kind", "")) == "cine" and not nb.has("anchor") and StoryMissions.lair_scene(nb) == "":
				return [cine_slot(nb), String(nb.get("at", ""))]
	return []


## Prepares the upcoming cinematic ahead (FreeRoam.prepare_cinematic: the timeline and its stage only; no actor is built
## during live play, they are built under the black frame) (plan 2026-10-26-cine-transition).
func _prepare_upcoming() -> void:
	if director == null or roam == null or not roam.has_method("prepare_cinematic"):
		return
	var up: Array = upcoming_cinematic(director.call("beat"))
	if up.is_empty() or String(up[0]) == "":
		if roam.get("cine_player") == null:
			roam.call("drop_cinematic_prep")   # nothing coming: free a stale prep (an aborted mission's "after")
		return
	var tl: CineTimeline = CineTimeline.load_slot(String(up[0]))
	if tl == null:
		return
	var o: Dictionary = {}
	stage_cinematic(tl, String(up[1]), o)
	roam.call("prepare_cinematic", tl, o)


func run_step() -> void:
	_run_t = -1.0
	cancel_sleep()
	if director == null or busy:
		return
	if roam.get("cine_player") != null:
		_run_t = 0.25   # another cinematic (busted) is playing: try again
		return
	var b: Dictionary = director.call("beat")
	var kind: String = String(b.get("kind", ""))
	var live: bool = entered_live
	entered_live = false
	if StoryMissions.lair_scene(b) != "":
		refresh()   # a beat of a lair scene (Day 5 basement): its marker launches the scene
		return
	if kind == "cine" and b.has("anchor"):
		refresh()   # a marker cinematic waits for [E]
		return
	if kind in ["mission", "fight"]:
		refresh()
		if bool(b.get("auto", false)) and live and not wanted_blocked() and mission_node == null:
			start_mission(b)
		return
	if kind in ["cine", "call", "video"]:
		# the beat's cues come from their warm tasks; wait (re-armed) up to AUDIO_WAIT_MAX s rather than synthesize on
		# the main thread (review A2-R1)
		if not StoryAudio.ready_for(beat_cues(b, director)) and _audio_wait < AUDIO_WAIT_MAX:
			_audio_wait += 0.1
			_run_t = 0.1
			return
		_audio_wait = 0.0
		if phone.is_open():
			phone.close()   # never leave the phone open under a cinematic / the call / the video
	refresh()
	if kind == "free" and live:
		toast(T_FREE_TOAST)   # Wave 9: the phone buzzes, tab Hôm nay lists the day's three ways
	var id: String = String(b.get("id", ""))
	runs += 1
	step_started.emit(id)
	match String(b.get("kind", "")):
		"cine":
			_play_cine(b)
		"call":
			_start_call(b)
		"video":
			_play_video(b)


## The SFX cues a beat needs (timeline sfx for cinematics, the call's cues), warmed first and waited on in run_step.
## w4-endings: an "ending": "auto" beat (d7_ending) collects the cues of every slot of the ending `dir` resolves it to
## (StoryEndings.slots), so B, D, E, F and ai_true_end are warm too, not only the beat's own "slot".
static func beat_cues(b: Dictionary, dir: Node = null) -> Array:
	var out: Array = []
	match String(b.get("kind", "")):
		"cine", "video":
			var slots: Array[String] = [String(b.get("slot", ""))]
			if String(b.get("ending", "")) == "auto" and dir != null:
				for s: String in StoryEndings.slots(String(dir.call("resolve_ending", b))):
					if not slots.has(s):
						slots.append(s)
			for slot: String in slots:
				var tl: CineTimeline = CineTimeline.load_slot(slot)
				if tl:
					for e: Dictionary in tl.sfx:
						if StoryAudio.is_cue(String(e["cue"])) and not out.has(String(e["cue"])):
							out.append(String(e["cue"]))
		"call":
			out = ["phone_ring_3am", "whisper_bed", "static_burst", "call_hangup"]
	return out


## Loads `slot`, stages it at anchor `at_id` (its "stage_pos" or spot, its yaw) and plays it through FreeRoam with the 2D card
## layer it needs (ai_intro: StoryIntroCards, cine_day_start: StoryDayCard). null when FreeRoam found no stage spot.
func _start_cinematic(slot: String, at_id: String) -> CinePlayer:
	var tl: CineTimeline = CineTimeline.load_slot(slot)
	if tl == null:
		return null
	var o: Dictionary = cine_opts.duplicate()
	stage_cinematic(tl, at_id, o)
	if yard:
		var y: LairYard = yard
		o["on_black"] = func() -> void:
			if is_instance_valid(y):
				y.hide_for_cine(true)   # the cinematic brings its own stack / forklift (hidden under the black frame)
	var cp: Variant = roam.call("play_cinematic", tl, o)
	if cp == null:
		return null
	if yard:
		roam.connect("cinematic_finished", func(_s: String, _k: bool) -> void:
			if yard:
				yard.hide_for_cine(false), CONNECT_ONE_SHOT)
	StoryChapters.mark_cine(slot)   # the gallery (Xem lại phim) lists it from now on
	if slot == "ai_intro":
		var ic := StoryIntroCards.new()
		ic.name = "IntroCards"
		ic.player = cp
		cards = ic
		add_child(ic)
	elif slot == "cine_day_start":
		var dc := StoryDayCard.new()
		dc.name = "DayCard"
		dc.days = int(tl.get("days"))
		dc.left = int(tl.get("left"))
		dc.report = StoryWeek.day_report(director.get("week"), int(tl.get("days"))) if director else ""   # Wave 9
		dc.player = cp
		cards = dc
		add_child(dc)
	return cp


## Stages tl at anchor at_id: its "stage_pos" or spot and its yaw into tl.stage ("at", "yaw_deg"), or the anchor's fixed
## "xf" into opts (Phase C: the yard pad, no stage search onto the yard's own boxes). No anchor: the timeline's own stage.
## Shared with the stage bake (CineStage.requests).
func stage_cinematic(tl: CineTimeline, at_id: String, o: Dictionary) -> void:
	var a: Dictionary = anchors.get(at_id, {})
	if a.get("xf") is Transform3D:
		o["xf"] = a["xf"]
	elif not a.is_empty():
		var at: Vector3 = a.get("stage_pos", a["pos"])
		tl.stage["at"] = Vector2(at.x, at.z)
		tl.stage["yaw_deg"] = rad_to_deg(float(a["yaw"]))


## Every cinematic the story plays in free roam, as [slot, anchor id]: cine / video beats (and their choice tails) at "at",
## intros at the marker anchor for stage beats (else their own stage), "after" cinematics at "after_at".
static func cine_requests() -> Array:
	var out: Array = []
	for id: String in StoryMissions.all_ids():
		var b: Dictionary = StoryMissions.beat(id)
		var kind: String = String(b.get("kind", ""))
		if kind == "cine" or kind == "video":
			out.append([String(b.get("slot", "")), String(b.get("at", ""))])
			var by: Dictionary = b.get("slot_by_choice", {})
			for k: Variant in by.keys():
				if String(k) != "id":
					out.append([String(by[k]), String(b.get("at", ""))])
		if b.has("intro"):
			out.append([String(b["intro"]), String(b.get("anchor", "")) if kind == "stage" else ""])
		if b.has("after"):
			out.append([String(b["after"]), String(b.get("after_at", ""))])
	return out


func _play_cine(b: Dictionary) -> bool:
	if String(b.get("ending", "")) == "auto":
		return _play_ending(b)   # w4-endings: d7_ending plays the evaluated ending's sequence and the end summary
	var choice_id: String = String(b.get("choice", ""))
	if choice_id != "" and String(director.call("choice_of", choice_id)) != "":
		director.call("complete_step", String(b["id"]))   # recorded once: the choice scene is not asked again
		return false
	var cp: CinePlayer = _start_cinematic(cine_slot(b), String(b.get("at", "")))
	if cp == null:
		director.call("complete_step", String(b["id"]))   # never block the story on a missing timeline / stage spot
		return false
	busy = true
	running = String(b["id"])
	roam.connect("cinematic_finished", _on_cine_done.bind(String(b["id"])), CONNECT_ONE_SHOT)
	return true


## The beat's cinematic slot: a branch tail follows the recorded choice (slot_by_choice), else "slot"; w4-endings: an
## "ending": "auto" beat starts with the evaluated ending's first slot.
func cine_slot(b: Dictionary) -> String:
	if String(b.get("ending", "")) == "auto" and director:
		var seq: Array[String] = StoryEndings.slots(String(director.call("resolve_ending", b)))
		if not seq.is_empty():
			return seq[0]
	var by: Dictionary = b.get("slot_by_choice", {})
	if not by.is_empty() and director:
		var key: String = String(director.call("choice_of", String(by.get("id", ""))))
		if by.has(key) and key != "id":
			return String(by[key])
	return String(b.get("slot", ""))


func _free_cards() -> void:
	if cards:
		cards.queue_free()
		cards = null


## w4-endings: the ending sequence of an "ending": "auto" beat (StoryEndingRunner), then the beat completes (the save is
## finished with the evaluated letter, the main menu).
func _play_ending(b: Dictionary) -> bool:
	if ending_runner != null:
		return false
	busy = true
	running = String(b["id"])
	ending_runner = StoryEndingRunner.new()
	ending_runner.setup(self, b)
	add_child(ending_runner)
	ending_runner.done.connect(_on_ending_done.bind(String(b["id"])), CONNECT_ONE_SHOT)
	ending_runner.start()
	return true


func _on_ending_done(_letter: String, id: String) -> void:
	busy = false
	running = ""
	if ending_runner:
		ending_runner.queue_free()
		ending_runner = null
	director.call("complete_step", id)


func _on_cine_done(_slot: String, _skipped: bool, id: String) -> void:
	busy = false
	running = ""
	_free_cards()
	director.call("complete_step", id)


## Mission intro (A2-D17): the stage beat's "intro" cinematic plays once when [E] is pressed, then the stage starts. A retry
## from the fail card never comes here (StoryDirector.retry_stage), so it skips the intro; so does a second [E] after a fail.
func _play_intro(b: Dictionary) -> bool:
	# A2 stage intros are staged at the marker; Phase B intros carry their own measured stage
	var at_id: String = String(b.get("anchor", "")) if String(b.get("kind", "")) == "stage" else ""
	var cp: CinePlayer = _start_cinematic(String(b["intro"]), at_id)
	if cp == null:
		return false
	busy = true
	running = String(b["id"])
	roam.connect("cinematic_finished", _on_intro_done.bind(b), CONNECT_ONE_SHOT)
	return true


func _on_intro_done(_slot: String, _skipped: bool, b: Dictionary) -> void:
	busy = false
	running = ""
	_free_cards()
	(director.get("flags") as Dictionary)["intro_" + String(b["intro"])] = true
	if String(b.get("kind", "")) == "stage":
		_launch(b)
	elif StoryMissions.lair_scene(b) != "":
		_launch_lair(b)
	else:
		start_mission(b)


func _launch(b: Dictionary) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var win: Variant = anchor_return(String(b.get("return", "")))
	var fail: Variant = anchor_return(String(b.get("anchor", "")))
	return bool(director.call("launch_stage_beat", String(b["id"]), win, fail))


## Phase C: the dedicated lair scene of beat b (the save resumes beside its marker until the scene hands back).
func _launch_lair(b: Dictionary) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return bool(director.call("launch_lair_beat", String(b["id"]), anchor_return(String(b.get("anchor", "")))))


func _start_call(b: Dictionary) -> void:
	busy = true
	running = String(b["id"])
	call = StoryCall.new()
	call.name = "StoryCall"
	add_child(call)
	call.finished.connect(_on_call_done.bind(String(b["id"])), CONNECT_ONE_SHOT)
	_pause(true)
	call.start(int(b.get("days", 7)), call_opts.duplicate())


func _on_call_done(_skipped: bool, id: String) -> void:
	_pause(false)
	busy = false
	running = ""
	if call:
		call.queue_free()
		call = null
	director.call("complete_step", id)


func _play_video(b: Dictionary) -> void:
	var female: bool = bool((director.get("protagonist") as Dictionary).get("female", false))
	var path: String = StoryVideo.video_file(String(b["slot"]), female)
	if path != "":
		video = StoryVideo.new()
		video.name = "StoryVideo"
		add_child(video)
		if video.play_file(path):
			StoryChapters.mark_cine(String(b["slot"]))   # the gallery plays the in-engine version of the clip
			busy = true
			running = String(b["id"])
			_pause(true)
			_music(false)
			video.finished.connect(_on_video_done.bind(b), CONNECT_ONE_SHOT)
			return
		video.queue_free()
		video = null
	_play_cine(b)


func _on_video_done(_skipped: bool, b: Dictionary) -> void:
	var v: StoryVideo = video
	video = null
	if v and v.left_tree:
		return   # the window / scene closed mid-video: the intro is not "seen", Continue plays it again
	_pause(false)
	busy = false
	running = ""
	_music(true)
	if v and v.failed:
		_play_cine(b)   # the owner's file could not be decoded or stalled: the in-engine fallback instead (review A2-R3)
		return
	director.call("complete_step", String(b["id"]))


## Roam music off under the owner's clip, back to the roam slot after (FreeRoam.play_cinematic does the same for cinematics).
func _music(on: bool) -> void:
	if on:
		if roam.has_method("roam_music"):
			roam.call("roam_music")
		return
	var fx: Node = get_node_or_null("/root/GameFX")
	if fx and fx.has_method("music_stop"):
		fx.call("music_stop", true)


## H-D8: the story mission's owner track (MISSION_MUSIC) while the mission runs; no file = silence.
func _mission_music(b: Dictionary) -> void:
	if String(b.get("mission", "")) in SELF_MUSIC:
		return
	var ms: String = mission_slot(b)
	var fx: Node = get_node_or_null("/root/GameFX")
	if fx and fx.has_method("music_play") and ms != "":
		fx.call("music_play", ms, 0.5)


## The music slot of a mission / fight beat ("" for other beats).
static func mission_slot(b: Dictionary) -> String:
	var kind: String = String(b.get("kind", ""))
	if kind != "mission" and kind != "fight":
		return ""
	if kind == "fight":
		return String(FIGHT_MUSIC.get(String(b.get("fight", "")), MISSION_MUSIC["fight"]))
	return String(MISSION_MUSIC.get(String(b.get("mission", "")), ""))


## Loads the beat's mission track on a worker thread before it is needed (its marker appears / the beat starts).
func warm_mission_music(b: Dictionary) -> void:
	var ms: String = mission_slot(b)
	if ms != "":
		MusicDirector.warm([ms])


## Pauses the game for the call / the owner's video and hides the roam HUD; unpausing restores each node's own visibility.
func _pause(on: bool) -> void:
	if roam.is_inside_tree():
		roam.get_tree().paused = on
	if on:
		_hud_saved.clear()
		for n: String in ["vice_hud", "hint_holder", "stats_holder", "tod_holder"]:
			var c: Variant = roam.get(n)
			if c is CanvasItem or c is CanvasLayer:
				_hud_saved[c] = c.visible
				c.visible = false
	else:
		for c2: Variant in _hud_saved.keys():
			if is_instance_valid(c2):
				c2.visible = _hud_saved[c2]
		_hud_saved.clear()
	ui.visible = not on


# ---------------------------------------------------------------------------
# Phase B: roam missions and fights
# ---------------------------------------------------------------------------
## Starts the mission / fight of beat b (the current step): one StoryMission under FreeRoam, markers off, phone closed.
func start_mission(b: Dictionary) -> bool:
	if mission_node != null or director == null or String(b.get("id", "")) != String(director.get("step")):
		return false
	var key: String = "fight" if String(b.get("kind", "")) == "fight" else String(b.get("mission", ""))
	if not MISSION_SCRIPTS.has(key):
		push_error("StoryRoam: no mission %s" % key)
		return false
	var m: StoryMission = (load(String(MISSION_SCRIPTS[key])) as GDScript).new()
	var o: Dictionary = mission_opts.duplicate()
	if key == "fight":
		var a: Dictionary = anchors.get(String(b.get("anchor", "")), {})
		o["centre"] = _fight_centre(b, a)
		o["face"] = float(a.get("yaw", 0.0))
	o["anchors"] = anchors
	if key in YARD_MISSIONS:
		_sync_yard(true)
		o["level"] = yard
		o["points"] = yard.mission_points(key)
		yard.hold_look(true)   # W3: port_night while the yard mission runs (popped in _free_mission)
	if phone.is_open():
		phone.close()
	busy = true
	running = String(b["id"])
	mission_beat = b
	mission_node = m
	_obj_t = 0.0                      # Wave 7: the free-roam objective bar never stays under a mission HUD
	if toast_panel.visible:           # fix round: nor a toast begun before it (a phone text comes back after the mission)
		if _toast_cur.size() == 2 and String(_toast_cur[1]) == "phone_buzz" and _toast_t > 0.0:
			_toasts.push_front(_toast_cur)
		toast_panel.visible = false
		_toast_t = 0.0
	objective_panel.visible = false
	_clear_markers()
	roam.add_child(m)
	m.setup(roam, b, o)
	m.done.connect(_on_mission_done.bind(b), CONNECT_ONE_SHOT)
	m.won.connect(_on_mission_won.bind(b), CONNECT_ONE_SHOT)
	m.failed.connect(_on_mission_failed)
	_won_id = ""
	m.begin()
	_mission_music(b)
	warm_mission_music(StoryMissions.beat(String(b.get("next", ""))))   # an auto mission may follow right after
	_prepare_upcoming()   # its "after" cinematic, or the cine beat that follows
	return true


## Fight centre: the beat anchor (Day 1 west gate); Day 4 fights on the canteen stage the brawl cinematic shares.
func _fight_centre(b: Dictionary, a: Dictionary) -> Vector3:
	if String(b.get("fight", "")) == "d4" and roam.has_method("cine_stage"):
		var st: Variant = roam.call("cine_stage", CineTimeline.canteen_stage(Vector2(14.0, 10.0), "sunset"))
		if st is Transform3D:
			return (st as Transform3D).origin
	return a.get("pos", roam.call("roam_position"))


func _clear_markers() -> void:
	for n: Node in markers.values():
		if is_instance_valid(n):
			n.queue_free()
	markers.clear()
	marker_pos.clear()
	_marker_info.clear()
	side_info.clear()
	active_marker = ""
	_sync_map()


func _free_mission(roam_track: bool = true) -> void:
	var had: bool = mission_node != null and roam_track
	if mission_node and is_instance_valid(mission_node):
		if mission_node.state in ["running", "failed"]:
			mission_node.abort()
		else:
			mission_node.queue_free()
	mission_node = null
	mission_beat = {}
	if yard:
		yard.hold_look(false)   # W3: the roam look back after a yard mission
	if had:
		_music(true)   # back to the roam track (an "after" cinematic then stops it and FreeRoam restores it)


## The beat completes (autosave) before its "after" cinematic: quitting during the cinematic never replays the fight or
## the walk; Continue simply goes on without the cinematic. busy holds the next beat until the cinematic ends.
func _on_mission_done(info: Dictionary, b: Dictionary) -> void:
	_win_flags(info, b)
	var after: String = String(b.get("after", ""))
	var nb: Dictionary = StoryMissions.beat(String(b.get("next", "")))
	# no roam track in between when an "after" cinematic (it restores roam itself) or an auto mission follows (review I1)
	_free_mission(after == "" and not (bool(nb.get("auto", false)) and mission_slot(nb) != ""))
	if fail_ui:
		fail_ui.visible = false
	if after != "":
		var cp: CinePlayer = _start_cinematic(after, String(b.get("after_at", "")))
		if cp != null:
			running = String(b["id"])
			roam.connect("cinematic_finished", _on_after_done.bind(b), CONNECT_ONE_SHOT)
			_complete_once(b)
			return
		_music(true)   # the "after" cinematic could not be staged: back to the roam track
	busy = false
	running = ""
	_complete_mission(b)


func _on_after_done(_slot: String, _skipped: bool, b: Dictionary) -> void:
	busy = false
	running = ""
	_free_cards()
	if b.has("win_line"):
		toast(String(b["win_line"]), "")
	_run_t = 0.05   # the next beat (its step_changed came while busy)


func _complete_mission(b: Dictionary) -> void:
	_complete_once(b)
	if b.has("win_line"):
		toast(String(b["win_line"]), "")


func _win_flags(info: Dictionary, b: Dictionary) -> void:
	var fl: Dictionary = director.get("flags") if director else {}
	for k: Variant in (b.get("flag_by_info", {}) as Dictionary).keys():   # Phase C: d3_all_crates (the optional E4)
		if bool(info.get(k, false)):
			fl[String(b["flag_by_info"][k])] = true


## Fix round: the win while the rank card holds `done`: the beat completes (autosave) now, so quitting or going to the
## menu under the card keeps it. busy stays on, so the next beat (marker, cinematic) waits for the card; the "after"
## cinematic plays from _on_mission_done when it closes.
func _on_mission_won(info: Dictionary, b: Dictionary) -> void:
	if director == null:
		return
	_win_flags(info, b)
	_won_id = String(b["id"])
	director.call("complete_step", _won_id)


## Completes beat b, unless its win already did under the rank card: then the step change it held is run now.
func _complete_once(b: Dictionary) -> void:
	var id: String = String(b["id"])
	if _won_id == id:
		_won_id = ""
		_on_step(String(director.get("step")))
		return
	director.call("complete_step", id)


func _on_mission_failed(title: String, reason: String) -> void:
	if fail_ui == null:
		fail_ui = StoryFail.new()
		fail_ui.name = "StoryFail"
		add_child(fail_ui)
		fail_ui.retry_pressed.connect(retry_mission)
		fail_ui.leave_pressed.connect(abort_mission)
		fail_ui.easy_pressed.connect(restart_mission)
	fail_ui.show_fail(title, reason, mission_node)   # Wave 7: the mission's tip, and Chế độ Dễ from the third fail


## THỬ LẠI: the mission back at the beat's checkpoint.
func retry_mission() -> void:
	if fail_ui:
		fail_ui.visible = false
	if mission_node and is_instance_valid(mission_node) and mission_node.state == "failed":
		mission_node.retry()

## CHUYỂN SANG CHẾ ĐỘ DỄ VÀ THỬ LẠI: the mission starts again from its beat, the path a fresh start takes, so it builds
## with the Dễ values (retry() keeps what a mission read at its start). The earlier tries still count in its rank.
func restart_mission() -> void:
	if fail_ui:
		fail_ui.visible = false
	var b: Dictionary = mission_beat
	if b.is_empty() or mission_node == null or not is_instance_valid(mission_node):
		return
	var c: Dictionary = mission_node.carry()
	_free_mission(false)
	busy = false
	running = ""
	if start_mission(b):
		mission_node.carry_over(c)
	else:
		refresh()


## VỀ THẾ GIỚI MỞ: the mission ends without a result; its marker comes back (the beat stays).
func abort_mission() -> void:
	if fail_ui:
		fail_ui.visible = false
	_free_mission()
	busy = false
	running = ""
	refresh()
	if director:
		show_objective(String(director.get("objective")))   # back in free roam: say again where to go


## Phase C: the container yard exists while the current beat is a yard beat (or `force`): built under FreeRoam, freed
## after; its discovery stack is open once the discovery beat is over.
func _sync_yard(force: bool = false) -> void:
	var b: Dictionary = director.call("beat") if director else {}
	var want: bool = force or String(b.get("lair", "")) == "yard"
	if want and yard == null:
		yard = LairYard.new()
		yard.build_in(roam)
	elif not want and yard != null and mission_node == null:
		yard.queue_free()
		yard = null
	if yard:
		yard.set_stack_open(not (String(b.get("id", "")) in ["d3_sneak", "d3_mannequins"]))
		if String(b.get("id", "")) in ["d3_end", "d3_bed"] and yard.forklift_park.visible:
			yard.set_parked_forklift(false)   # Alexander's forklift lies toppled: it does not come back on Continue


# ---------------------------------------------------------------------------
# Markers: [E]
# ---------------------------------------------------------------------------
func wanted_blocked() -> bool:
	var w: Variant = roam.get("wanted")
	if w == null or not is_instance_valid(w):
		return false
	return String(w.get("state")) != "free" or int(w.get("stars")) > 0


func hint_text() -> String:
	if active_marker == "":
		return ""
	if wanted_blocked():
		return BLOCKED_HINT
	var info: Dictionary = _marker_info.get(active_marker, {})
	var text: String = "[E] Nhiệm vụ: %s" % String(info.get("title", ""))
	if String(info.get("kind", "")) == "bed":
		text = "[E] Đi ngủ (kết thúc ngày) · " + String(info.get("title", ""))
	elif String(info.get("kind", "")) == "free":
		text = "[E] " + String(info.get("title", ""))
	elif String(info.get("kind", "")) == "side":
		text = "[E] Mở: %s" % String(info.get("title", ""))
	return MOUNTED_PREFIX + text.trim_prefix("[E] ") if bool(roam.get("mounted")) else text


## [E] at a marker: launches its stage beat (StoryDirector.launch_stage_beat) or goes to bed. false when blocked.
func start_marker(id: String) -> bool:
	if not markers.has(id) or busy:
		return false
	var map: Control = roam.get("map_overlay")
	if phone.is_open() or (map != null and map.visible):
		return false   # review A2-R4: never start a beat with the phone or the map on top
	if wanted_blocked():
		roam.call("flash_hint", BLOCKED_HINT)
		return false
	if bool(roam.get("mounted")) and not bool(roam.call("dismount_bike")):
		return false   # w7-travel: [E] on the bike gets off first; no free spot beside the bike = FreeRoam's own hint
	if side_info.has(id):
		return use_side(id)
	var b: Dictionary = StoryMissions.beat(id)
	if StoryMissions.lair_scene(b) != "":
		var li: String = String(b.get("intro", ""))
		if li != "" and not bool((director.get("flags") as Dictionary).get("intro_" + li, false)) and _play_intro(b):
			return true   # the scene loads when the intro ends
		return _launch_lair(b)
	match String(b.get("kind", "")):
		"stage", "mission", "fight":
			var intro: String = String(b.get("intro", ""))
			if intro != "" and not bool((director.get("flags") as Dictionary).get("intro_" + intro, false)) and _play_intro(b):
				return true   # the stage / mission starts when the intro ends
			if String(b["kind"]) == "stage":
				return _launch(b)
			return start_mission(b)
		"horror":
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			var xf: Variant = anchor_return(String(b.get("anchor", "")))
			return bool(director.call("launch_horror_beat", id, xf, xf))
		"cine":
			_play_cine(b)
			return true
		"bed":
			director.set("spawn", null)
			return bool(director.call("complete_step", id))
		"free":
			if not bool(director.call("slot_used")):
				open_sleep_confirm(b)   # asks once: "Buổi hôm nay chưa dùng. Ngủ tới tối luôn?"
				return true
			director.set("spawn", null)
			return bool(director.call("end_free_beat"))
	return false


## W10 home: the bed of Phòng 0611 (BE6Home) runs the current "bed" or "free" beat the way its marker does (the same two
## arms of start_marker). false = no such beat now (BE6Home says "Chưa buồn ngủ").
func use_room_bed() -> bool:
	if director == null or busy:
		return false
	var b: Dictionary = director.call("beat")
	var id: String = String(b.get("id", ""))
	match String(b.get("kind", "")):
		"bed":
			director.set("spawn", null)
			return bool(director.call("complete_step", id))
		"free":
			if not bool(director.call("slot_used")):
				open_sleep_confirm(b)   # asks once: "Buổi hôm nay chưa dùng. Ngủ tới tối luôn?"
				return true
			director.set("spawn", null)
			return bool(director.call("end_free_beat"))
	return false


# ---------------------------------------------------------------------------
# Wave 9: the free beat (the daytime slot)
# ---------------------------------------------------------------------------
## The bed marker's label of free beat b: "Ngủ tới tối" (a morning-only beat: "Ngủ tới trưa"; a free day's evening:
## "Đi ngủ (sang ngày tự do mới)").
static func bed_label(b: Dictionary, next_day: bool = false) -> String:
	if next_day:
		return T_BED_NEXT
	return "Ngủ tới trưa" if String(b.get("after_tod", "")) == "noon" else "Ngủ tới tối"


## A free day after an ending, at night: the bed goes on to the next free day.
func _bed_next_day() -> bool:
	return director != null and String(director.get("step")) == StoryMissions.FREE_DAY and String(director.get("tod")) == "night"


func open_sleep_confirm(b: Dictionary) -> void:
	if sleep_confirm == null:
		sleep_confirm = PanelContainer.new()
		sleep_confirm.name = "SleepConfirm"
		sleep_confirm.process_mode = Node.PROCESS_MODE_ALWAYS
		sleep_confirm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.08, 0.02, 0.12, 0.94)
		st.border_color = PINK
		st.set_border_width_all(2)
		st.set_corner_radius_all(12)
		st.content_margin_left = 22
		st.content_margin_right = 22
		st.content_margin_top = 12
		st.content_margin_bottom = 12
		sleep_confirm.add_theme_stylebox_override("panel", st)
		sleep_confirm.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		sleep_confirm.grow_horizontal = Control.GROW_DIRECTION_BOTH
		sleep_confirm.grow_vertical = Control.GROW_DIRECTION_BOTH
		ui.add_child(sleep_confirm)
		sleep_confirm_label = _label("", 20, Color("#FFE6F3"))
		sleep_confirm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sleep_confirm.add_child(sleep_confirm_label)
	sleep_confirm_label.text = T_SLEEP_ASK_NEXT if _bed_next_day() else T_SLEEP_ASK % ("trưa" if String(b.get("after_tod", "")) == "noon" else "tối")
	var p: Vector3 = roam.call("roam_position")
	_sleep_at = Vector2(p.x, p.z)
	_sleep_step = String(director.get("step"))
	sleep_confirm.visible = true


func sleep_confirm_open() -> bool:
	return sleep_confirm != null and sleep_confirm.visible


## The sleep confirm still means what it asked (review B1): the same beat, the player still at the bed (within the
## marker radius of where it opened), plain free roam (no cinematic, mission, call or side activity holding the screen),
## no phone or map on top, no wanted stars, and the slot still unused.
func sleep_still_valid() -> bool:
	if director == null or not hud_should_show() or HudSlots.quiet() or wanted_blocked():
		return false
	if phone != null and phone.is_open():
		return false
	var map: Control = roam.get("map_overlay")
	if map != null and map.visible:
		return false
	if String(director.get("step")) != _sleep_step or not bool(director.call("in_free_beat")) or bool(director.call("slot_used")):
		return false
	var p: Vector3 = roam.call("roam_position")
	var radius: float = MOUNTED_RADIUS if bool(roam.get("mounted")) else MARKER_RADIUS
	return Vector2(p.x, p.z).distance_to(_sleep_at) <= radius or bool(roam.get_meta(&"in_room", false))


## [Enter] on the sleep confirm: the slot is slept away and the night (or noon) comes. Refused (and closed) when the
## confirm no longer holds (sleep_still_valid).
func confirm_sleep() -> bool:
	if not sleep_confirm_open():
		return false
	sleep_confirm.visible = false
	if not sleep_still_valid():
		return false
	director.set("spawn", null)
	return bool(director.call("end_free_beat"))


func cancel_sleep() -> void:
	if sleep_confirm != null:
		sleep_confirm.visible = false


## The slot was used (a class passed, a hangout, sleep): the time of day moves on, the chip says so.
func _on_slot_used(_day: int, _use: String) -> void:
	if roam.get("cine_player") == null:
		roam.call("set_time_of_day", String(director.get("tod")))
	_update_chip()


## The class picked in the phone ("Chỉ đường"): the free beat's guidance points at it (null clears it).
func pick_target(node: Node3D, title: String) -> void:
	picked_target = node
	picked_title = title
	_guide_id = -1


## "Chỉ đường" in the Hôm nay page: the guidance and the xe ôm (StoryTravel "class:<id>") point at class id. false
## without that marker.
func pick_class(id: String) -> bool:
	var m: Node3D = classes.markers.get(id) if classes != null else null
	if m == null:
		return false
	picked_class = id
	pick_target(m, StoryClasses.name_of(id))
	if travel != null and travel.has_method("retarget"):
		travel.call("retarget")
	return true


## The card "TỐI NGÀY 3" / "TRƯA NGÀY 4" / "NGÀY TỰ DO 2": the screen fades back in from dark over TIME_FADE_S, the card
## is in at once, held TIME_CARD_HOLD_S (TIME_CARD_DAY_S for "NGÀY TỰ DO"), faded over TIME_CARD_S.
func show_time_card(text: String) -> void:
	if time_card == null:
		time_fade = ColorRect.new()
		time_fade.name = "TimeFade"
		time_fade.color = Color(0.0, 0.0, 0.02, 1.0)
		time_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		time_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		time_fade.visible = false
		ui.add_child(time_fade)
		time_card = _label("", 46, Color("#FFE6F3"))
		time_card.name = "TimeCard"
		time_card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		time_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		time_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
		time_card.grow_vertical = Control.GROW_DIRECTION_BOTH
		ui.add_child(time_card)
	time_card.text = text
	time_card.modulate.a = 1.0
	time_card.visible = true
	_time_card_t = (TIME_CARD_DAY_S if text.begins_with("NGÀY TỰ DO") else TIME_CARD_HOLD_S) + TIME_CARD_S
	time_fade.modulate.a = TIME_FADE_ALPHA
	time_fade.visible = true
	_time_fade_t = TIME_FADE_S


func _tick_time_card(delta: float) -> void:
	if _time_fade_t >= 0.0:
		_time_fade_t -= delta
		if _time_fade_t <= 0.0:
			_time_fade_t = -1.0
			time_fade.visible = false
		else:
			time_fade.modulate.a = TIME_FADE_ALPHA * _time_fade_t / TIME_FADE_S
	_time_card_t -= delta
	if _time_card_t <= 0.0:
		_time_card_t = -1.0
		time_card.visible = false
		return
	time_card.modulate.a = clampf(_time_card_t / TIME_CARD_S, 0.0, 1.0)


func _input(event: InputEvent) -> void:
	if not sleep_confirm_open() or not (event is InputEventKey):
		return
	if not sleep_still_valid():
		cancel_sleep()   # walked off, a cinematic, the phone...: the key goes on to whoever reads it (review B1)
		return
	var k: InputEventKey = event
	if not k.pressed or k.echo:
		return
	if k.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		confirm_sleep()
		get_viewport().set_input_as_handled()
	elif k.physical_keycode == KEY_ESCAPE:
		cancel_sleep()   # before StageManager's pause key (as StoryPhone does)
		get_viewport().set_input_as_handled()


## [E] at a side marker (E2 locker): its evidence once, a toast with its line.
func use_side(id: String) -> bool:
	var sd: Dictionary = side_info.get(id, {})
	if sd.is_empty() or not bool(director.call("grant_side", sd)):
		return false
	if sd.has("line"):
		toast(String(sd["line"]), "")
	_rebuild_markers()
	return true


func _update_active() -> void:
	var found: String = ""
	if not marker_pos.is_empty():
		var p: Vector3 = roam.call("roam_position")
		var pp := Vector2(p.x, p.z)
		var radius: float = MOUNTED_RADIUS if bool(roam.get("mounted")) else MARKER_RADIUS
		for id: String in marker_pos.keys():
			if pp.distance_to(marker_pos[id]) <= radius:
				found = id
				break
	active_marker = found
	if sleep_confirm_open() and not sleep_still_valid():
		cancel_sleep()   # review B1: off the bed, the phone, a cinematic, wanted stars or a new beat close it


func _process(delta: float) -> void:
	if _time_card_t >= 0.0:
		_tick_time_card(delta)
	if _run_t >= 0.0:
		_run_t -= delta
		if _run_t < 0.0:
			run_step()
	if _obj_t > 0.0:
		_obj_t -= delta
		if _obj_t <= 0.0 or HudSlots.quiet():   # (quiet: a mission or a side activity holds the screen)
			_obj_t = 0.0
			objective_panel.visible = false
	if toast_typer != null:
		toast_typer.step(delta)
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0:
			toast_panel.visible = false
	if _toast_t <= 0.0 and not _toasts.is_empty():
		var nx: Array = _next_toast()
		if not nx.is_empty():
			toast(String(nx[0]), String(nx[1]))
	_check_t -= delta
	if _check_t > 0.0:
		return
	_check_t = CHECK_S
	_update_active()
	_sync_guidance()
	if mission_node != null and _wanted_not_free():
		abort_mission()   # defensive: a bust mid-mission would run the chore under the mission (markers come back)
		roam.call("flash_hint", WANTED_ABORT_HINT)


func _wanted_not_free() -> bool:
	var w: Variant = roam.get("wanted")
	return w != null and is_instance_valid(w) and String(w.get("state")) != "free"


## Story HUD visible only in plain free roam (A2-D12): hidden during cinematics (FreeRoam.cine_player), the call, the video.
func hud_should_show() -> bool:
	if roam.get("cine_player") != null:
		return false
	if mission_node != null and is_instance_valid(mission_node):
		return mission_node.hud_visible()
	return not busy


## The Day 7 countdown shows with the story HUD, but not under the open phone (Wave 7: the phone covers that corner).
func _clock_should_show() -> bool:
	return hud_should_show() and not (phone != null and phone.is_open())


## PROCESS_MODE_ALWAYS helper: keeps the story HUD visibility right while the tree is paused (one bool read per frame).
class UIWatch extends Node:
	var owner_roam: StoryRoam

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _process(_d: float) -> void:
		if owner_roam and owner_roam.ui:
			var show: bool = owner_roam.hud_should_show()
			if owner_roam.ui.visible != show:
				owner_roam.ui.visible = show


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k: InputEventKey = event
	if not k.pressed or k.echo:
		return
	match k.physical_keycode:
		KEY_E:
			if active_marker != "" and start_marker(active_marker):
				get_viewport().set_input_as_handled()
			elif active_marker != "" and wanted_blocked():
				get_viewport().set_input_as_handled()
		KEY_P:
			if mission_node != null:
				roam.call("flash_hint", MISSION_PHONE_HINT)   # MeleeFight refuses [P] itself in a fight (it reads it first)
				get_viewport().set_input_as_handled()
				return
			var map: Control = roam.get("map_overlay")
			if not busy and roam.get("cine_player") == null and not (map and map.visible) and not bool(roam.get("mounted")):
				phone.toggle()   # on foot only: the bike reads its keys directly (review A2-R2)
				get_viewport().set_input_as_handled()
