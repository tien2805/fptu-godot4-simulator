# File: res://scripts/story/missions/StoryMission.gd
# Base of the Phase B roam missions (plan 2026-10-25-phase-b-integration.md, Task 3): StoryRoam adds one under FreeRoam
# for a "mission" / "fight" beat, calls setup(roam, beat, opts) then begin(), and listens to:
#   done(info)              the mission is won (StoryRoam plays the beat's "after" cinematic, then completes the step)
#   failed(title, reason)   "TOANG!" / "BỊ LỘ": StoryRoam shows StoryFail; THỬ LẠI calls retry() (back to the beat's
#                           checkpoint), VỀ THẾ GIỚI MỞ calls abort() (the marker comes back)
# While it runs the player is on foot and unarmed (the weapon wheel locked, Phase B story rule S-D5) and a small HUD shows
# the title, an info line (timer / meter), a prompt and an optional meter. Mission logic runs on its own clock:
# advance(dt) from _physics_process (dt * clock_scale), or from the test when opts.manual is true.
# opts (tests): manual (bool), clock_scale (float), manual_replay (bool: short replays stepped by the test), seed (int).
# Subclasses override _start(), _reset(), _tick(dt), _cleanup(); they call fail(reason, title) and finish(info).
# Phase C: `armed` missions (the lair gunfights) skip the unarmed lock (GunFight forces its own loadout: story lairs allow
# the Phase W guns, campus stays unarmed); radio(line, dich) shows Anh Duy on the radio with his "Dịch:" line; the host
# may be FreeRoam or a lair scene (StoryBasement) with the same fields (player, weapons, combat, mounted).
# Q5 (plan 2026-10-29-w2-story T4): radio lines type out with the speaker's blip voice (StoryRadio); radio_as(speaker, ...)
# for other speakers (Mr.T on the phone, Linh, Chú Bảy); the beat's StoryRadio.SCRIPTS lines play on the mission clock.
# Wave 8 (spec 17.1): after a retry only the lines marked "keep on retry" (StoryRadio.keep_on_retry) play again; the
# missions with a checkpoint (the hack, the chase, the bosses) say T_CHECKPOINT when a retry resumes from it.
# Wave 3 ranks (plan 2026-10-30-w3-shared.md T7): `stats` feeds StoryRank. The base fills "time" (seconds on the mission
# clock while running, failed attempts included, short replays not), "fails" (retries) and "dmg" (every drop of the
# host's combat.hp, sampled each tick and at a fail: no mission needs code for damage); subclasses call add_stat("ko") per
# takedown or set_stat(key, v). A retry keeps the stats (only the per-attempt mission state resets), except "ko": a fail
# (or rollback_ko() from an encounter that retries by itself) rolls it back to the last mark_ko_checkpoint() (begin(), and
# the subclass marks its encounter's retry checkpoints: wave starts, the drift duel's lap 2), so ko counts the winning run
# only.
# T8: finish(info) on a ranked beat (StoryRank.MISSIONS) evaluates the run (rank, rank_eval; info gains "rank") and shows
# the StoryRankCard (unless StoryRankCard.skip_all); `done` waits for the card to close, except in `manual` /
# `manual_replay` runs (tests), where the card shows without holding `done`.
# w9-allies (spec 6.2, 7.4): "Chí cốt" (Phúc rank 3, Perks revive_per_day): the first knock-out of a story day in a
# mission does not end it: Phúc pulls the hero up with REVIVE_HP; the rank still counts it as one fail (spec 6.2;
# stats["revives"] is extra information only), once per story day
# (StoryAllies.revive_left / use_revive), and never in a sim (Perks are off there). "Trace" (Anh Duy 1): a stealth
# mission lists its guards in stealth_guards() and StealthTrace puts them on the radar.
class_name StoryMission
extends Node3D

signal done(info: Dictionary)
signal failed(title: String, reason: String)
## Fix round: the win, emitted when a rank card is about to hold `done`: the host completes the beat (autosave) at once,
## so quitting or going to the menu under the card keeps it. `done` still follows when the card closes.
signal won(info: Dictionary)

const T_TOANG: String = "TOANG!"
const T_LO: String = "BỊ LỘ"
## Wave 8 (spec 16.4): the rank card's headshot line (shown only when there were some; it does not move the score).
const T_HEADSHOTS: String = "Trúng đầu"
## Wave 8 (spec 17.1): the popup of a retry that resumes from a mission's checkpoint.
const T_CHECKPOINT: String = "Tiếp tục từ điểm lưu"
const PINK := Color("#FF4FA3")
const INK := Color("#F4F1FF")
const WARN := Color("#FF5C7A")
## Wave 7 (stream hud): widths of the HudSlots claims (title panel, wrapped prompt, radio).
const TOP_W: float = 520.0
const PROMPT_W: float = 620.0
const RADIO_W: float = 420.0
const REVIVE_HP: float = 40.0
const REVIVE_INVULN_S: float = 1.5
const T_REVIVE: String = "CHÍ CỐT! Phúc kéo bạn dậy"

var roam: Node3D
var player: ThirdPersonController
var beat: Dictionary = {}
var opts: Dictionary = {}
## idle | running | failed | done | aborted
var state: String = "idle"
var clock: float = 0.0
var clock_scale: float = 1.0
var manual: bool = false
var fails: int = 0
var retries: int = 0
var replay: CineReplay = null
var cues_played: Array[String] = []
var hud: CanvasLayer
var hud_title: Label
var hud_info: Label
var hud_prompt: Label
var hud_meter: ProgressBar
var popup_label: Label
var _popup_t: float = 0.0
var _locked: bool = false
var _prev_locked: bool = false
## Phase C: lair missions keep the weapons (GunFight forces the loadout).
var armed: bool = false
var radio_panel: PanelContainer
var radio_label: Label
var _radio_t: float = 0.0
var radio_typer: StoryRadio = null
var _radio_script: Array = []
var _radio_i: int = 0
var _radio_retry: bool = false            # Wave 8: a retry is running: only the kept lines play
## Wave 3 ranks: the run's stats (StoryRank.report reads them).
var stats: Dictionary = {"time": 0.0, "fails": 0, "dmg": 0.0}
var _ko_base: int = 0                    # stats.ko at the encounter's retry checkpoint (a fail rolls back to it)
var _hp_seen: float = -1.0
var _hs0: int = 0                        # Wave 8: WeaponDirector.headshots when the mission began
## The finished run's letter ("" = unranked beat), its StoryRank.evaluate result and the results card while it shows.
var rank: String = ""
var rank_eval: Dictionary = {}
var rank_card: StoryRankCard = null
var _card_ctl: bool = true               # the player's controls_enabled before the card froze them
var _card_bike: PlayerBike = null        # the ridden bike the card locked, and its lock before
var _card_bike_was: bool = false
var revives: int = 0                     # w9-allies: Chí cốt revives in this mission (tests)
var feats_new: Array[Dictionary] = []    # W11 story2: the feats this run earned (Feats.record)
var _tally_combat: PlayerCombat = null   # W11 story2: counters / finishers / sprint_s go into stats for the feats
var _revive_combat: PlayerCombat = null


func setup(r: Node3D, b: Dictionary, o: Dictionary = {}) -> void:
	roam = r
	player = r.get("player") if r else null
	beat = b
	opts = o.duplicate()
	clock_scale = float(opts.get("clock_scale", 1.0))
	manual = bool(opts.get("manual", false))
	name = "Mission_" + String(b.get("id", "x"))


## Starts the mission (the node is in the tree).
func begin() -> void:
	_build_hud()
	HudSlots.hold(self)   # Wave 7: the mission layer has priority; the free-roam layer is quiet until _end()
	_off_bike()
	_lock_weapons(true)
	clock = 0.0
	stats = {"time": 0.0, "fails": 0, "dmg": 0.0}
	_ko_base = 0
	_hp_seen = -1.0
	_hs0 = _headshots_now()
	_sample_hp()
	state = "running"
	_radio_script = StoryRadio.lines(String(beat.get("id", "")))
	_radio_i = 0
	_radio_retry = false
	_start()
	_hook_revive()
	_hook_tally()
	StealthTrace.attach(self)   # w9-allies: Trace


## THỬ LẠI after a fail: back to the beat's checkpoint.
func retry() -> void:
	retries += 1
	clock = 0.0
	_radio_i = 0   # the beat's scripted radio lines with an instruction play again after a fail
	_radio_retry = true
	_lock_weapons(true)
	_off_bike()
	state = "running"
	_reset()
	_hp_seen = -1.0                          # the checkpoint revives the player: sample afresh
	_sample_hp()


## What a restart from the beat keeps (the Dễ button of the fail card): the fails, the rank's time / fails / dmg and
## (fix round, review S5) the mission's checkpoint (checkpoint_state()), so dropping to Dễ is still a fair retry.
func carry() -> Dictionary:
	return {"fails": fails, "retries": retries, "stats": stats.duplicate(), "checkpoint": checkpoint_state()}


## The restarted mission (begun) takes over carry() of the one it replaces, so the rank still counts the earlier tries.
## A carried checkpoint the mission takes sends it back there the way THỬ LẠI would (its _reset), on the new difficulty.
func carry_over(c: Dictionary) -> void:
	if c.is_empty():
		return
	fails = int(c.get("fails", 0))
	retries = int(c.get("retries", 0)) + 1
	var s: Dictionary = c.get("stats", {})
	for k: String in ["time", "fails", "dmg"]:
		if s.has(k):
			stats[k] = s[k]
	var cp: Dictionary = c.get("checkpoint", {})
	if not cp.is_empty() and state == "running" and take_checkpoint(cp):
		_reset()
		_hp_seen = -1.0                      # the checkpoint revives the player: sample afresh
		_sample_hp()


## Fix round (review S5): the checkpoint a restart from the beat carries over ({} = none). The missions with
## checkpoints override it (the hack's breach, the chase's way out, a boss's phase mark, the blackout's breakers).
func checkpoint_state() -> Dictionary:
	return {}


## Fix round (review S5): takes over a checkpoint_state() of the mission this one replaces; true when it now has one to
## resume from (carry_over then runs the retry's _reset).
func take_checkpoint(_cp: Dictionary) -> bool:
	return false


## VỀ THẾ GIỚI MỞ (or the scene leaving): ends without a result and frees the node.
func abort() -> void:
	state = "aborted"
	_end()
	queue_free()


func fail(reason: String, title: String = T_TOANG) -> void:
	if state != "running":
		return
	_sample_hp()
	state = "failed"
	fails += 1
	stats["fails"] = fails
	StoryFail.note_fail(String(beat.get("id", "")))   # counted per beat on the story side: leaving and coming back keeps it
	rollback_ko()
	failed.emit(title, reason)


func finish(info: Dictionary = {}) -> void:
	if state != "running":
		return
	state = "done"
	var id: String = String(beat.get("id", ""))
	stats.merge(Feats.probe(self, id), true)   # before _end(): the engines are still there
	_end()
	StoryFail.clear_fails(id)
	var hs: int = _headshots_now() - _hs0
	if hs > 0:
		stats["headshots"] = hs
	rank_eval = StoryRank.evaluate(id, stats, info)
	feats_new = Feats.record(id, stats, info)
	if rank_eval.is_empty():
		done.emit(info)
		return
	if hs > 0:                               # Wave 8: shown on the card, weight 0 (the letter does not change)
		(rank_eval["lines"] as Array).append({"key": "headshots", "label": T_HEADSHOTS, "value": str(hs), "k": 1.0, "weight": 0.0})
	rank = String(rank_eval["letter"])
	var out: Dictionary = info.duplicate()
	out["rank"] = rank
	var best_before: String = StoryRank.best(id)
	var sd: Node = get_node_or_null("/root/StoryDirector") if is_inside_tree() else null
	if sd != null and sd.has_method("record_rank"):
		sd.call("record_rank", id, rank)       # T9: the best rank goes into the save (and the chapter unlock file)
	if StoryRankCard.skip_all:
		done.emit(out)
		return
	rank_card = StoryRankCard.make(rank_eval, String(beat.get("title", "")), best_before)
	if sd != null and int(sd.get("last_pay")) > 0:   # w8-world: what record_rank just paid (StoryDirector.last_pay)
		rank_card.line_texts.append("Thưởng: +%d Cóc Vàng" % int(sd.get("last_pay")))
	rank_card.extra_texts.append_array(Feats.card_lines(id, feats_new))
	if manual or bool(opts.get("manual_replay", false)):
		rank_card.manual = true
		add_child(rank_card)
		done.emit(out)
		return
	rank_card.actions = StoryRankCard.rewind_actions(sd, id)   # W11 story2: CHƠI LẠI / QUAY VỀ TIẾN ĐỘ after a rewind
	add_child(rank_card)
	_freeze_under_card(true)
	rank_card.closed.connect(func() -> void:
		_freeze_under_card(false)
		done.emit(out), CONNECT_ONE_SHOT)
	won.emit(out)


## While the rank card holds: no walking and no riding (the card itself swallows the keys: phone, map, bike).
func _freeze_under_card(on: bool) -> void:
	if on:
		if player and is_instance_valid(player):
			_card_ctl = player.controls_enabled
			player.controls_enabled = false
		var bk: Variant = roam.get("bike") if roam and is_instance_valid(roam) and "bike" in roam else null
		if bk is PlayerBike and is_instance_valid(bk) and "mounted" in roam and bool(roam.get("mounted")):
			_card_bike = bk
			_card_bike_was = _card_bike.is_controls_locked
			_card_bike.is_controls_locked = true
		return
	if player and is_instance_valid(player):
		player.controls_enabled = _card_ctl
	if _card_bike and is_instance_valid(_card_bike):
		_card_bike.is_controls_locked = _card_bike_was
	_card_bike = null


func _end() -> void:
	HudSlots.drop(self)
	if _revive_combat != null and is_instance_valid(_revive_combat) and _revive_combat.down.is_connected(_on_player_down):
		_revive_combat.down.disconnect(_on_player_down)
	_revive_combat = null
	_unhook_tally()
	_lock_weapons(false)
	if player and is_instance_valid(player):
		player.combat_speed_cap = INF
		player.controls_enabled = true
	_cleanup()
	if hud:
		hud.visible = false


## Mission HUD visible (StoryRoam keeps its objective line on top while this is true).
func hud_visible() -> bool:
	return state in ["running", "failed"] and replay == null


func advance(dt: float) -> void:
	if radio_typer != null:
		radio_typer.step(dt)
	if _radio_t > 0.0:
		_radio_t -= dt
		if _radio_t <= 0.0 and radio_panel:
			radio_panel.visible = false
	if _popup_t > 0.0:
		_popup_t -= dt
		if _popup_t <= 0.0 and popup_label:
			popup_label.visible = false
	if state != "running":
		return
	clock += dt
	if replay == null:
		stats["time"] = float(stats.get("time", 0.0)) + dt
		if player and is_instance_valid(player) and player.is_sprinting and player.horizontal_speed > 0.5:
			stats["sprint_s"] = float(stats.get("sprint_s", 0.0)) + dt
	_sample_hp()
	while _radio_retry and _radio_i < _radio_script.size() and not StoryRadio.keep_on_retry(_radio_script[_radio_i]):
		_radio_i += 1
	if _radio_i < _radio_script.size() and _radio_t <= 0.0 and clock >= float(_radio_script[_radio_i][0]):
		var rl: Array = _radio_script[_radio_i]
		_radio_i += 1
		radio_as(String(rl[1]), String(rl[2]), String(rl[3]))
	_tick(dt)


func _physics_process(delta: float) -> void:
	if not manual:
		advance(delta * clock_scale)


func _exit_tree() -> void:
	if state == "running" or state == "failed":
		_end()


# ----- Wave 3 ranks: stats -----
func add_stat(key: String, n: Variant = 1) -> void:
	stats[key] = stats.get(key, 0) + n


func set_stat(key: String, v: Variant) -> void:
	stats[key] = v


## The encounter's retry checkpoint (a wave start, lap 2): takedowns so far survive a later fail.
func mark_ko_checkpoint() -> void:
	_ko_base = int(stats.get("ko", 0))


## A lost attempt (fail(), or an encounter that retries by itself): its takedowns since the checkpoint do not count.
func rollback_ko() -> void:
	if stats.has("ko"):
		stats["ko"] = _ko_base


## Adds every drop of the host's combat.hp since the last sample to stats.dmg.
func _sample_hp() -> void:
	var c: Object = roam.get("combat") if roam != null and is_instance_valid(roam) else null
	if c == null or not is_instance_valid(c) or not ("hp" in c):
		return
	var hp: float = float(c.get("hp"))
	if _hp_seen >= 0.0 and hp < _hp_seen:
		stats["dmg"] = float(stats.get("dmg", 0.0)) + (_hp_seen - hp)
	_hp_seen = hp


# ----- virtuals -----
func _start() -> void:
	pass


## The guards of a stealth mission (Trace puts them on the radar); [] for every other mission.
func stealth_guards() -> Array:
	return []


# ----- w9-allies: Chí cốt -----
func _director() -> Node:
	if opts.has("director"):
		return opts["director"]           # tests: a stand-in director
	return get_node_or_null("/root/StoryDirector") if is_inside_tree() else null


func _hook_revive() -> void:
	var c: Variant = roam.get("combat") if roam and is_instance_valid(roam) and "combat" in roam else null
	if c is PlayerCombat and not (c as PlayerCombat).down.is_connected(_on_player_down):
		_revive_combat = c
		_revive_combat.down.connect(_on_player_down)


## PlayerCombat.down is sent inside the hit, before any fight polls is_down(): a revive here is never seen as a loss.
func _on_player_down() -> void:
	if state != "running" or _revive_combat == null or not is_instance_valid(_revive_combat):
		return
	var sd: Node = _director()
	if StoryAllies.revive_left(sd) <= 0:
		return
	StoryAllies.use_revive(sd)
	_revive_combat.revive(REVIVE_HP)
	_revive_combat.invuln_left = REVIVE_INVULN_S
	revives += 1
	fails += 1                               # spec 6.2: the rank still counts it as one fail
	stats["fails"] = fails
	stats["revives"] = revives
	popup(T_REVIVE, 2.5, PINK)
	radio_as("phuc", "Ê dậy! Tao đỡ mày rồi, hôm nay hết lượt nha.", "", 3.5)


# ----- W11 story2: the base tallies the feats read -----
func _hook_tally() -> void:
	var c: Variant = roam.get("combat") if roam and is_instance_valid(roam) and "combat" in roam else null
	if c is PlayerCombat and _tally_combat == null:
		_tally_combat = c
		_tally_combat.countered.connect(_on_tally_counter)
		_tally_combat.finisher.connect(_on_tally_finisher)


func _unhook_tally() -> void:
	if _tally_combat != null and is_instance_valid(_tally_combat) and _tally_combat.countered.is_connected(_on_tally_counter):
		_tally_combat.countered.disconnect(_on_tally_counter)
		_tally_combat.finisher.disconnect(_on_tally_finisher)
	_tally_combat = null


func _on_tally_counter(_e: Node3D) -> void:
	add_stat("counters")


func _on_tally_finisher(_e: Node3D) -> void:
	add_stat("finishers")


func _reset() -> void:
	pass


func _tick(_dt: float) -> void:
	pass


func _cleanup() -> void:
	pass


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
## Map point of a campus-plot local point (FPTUCampusBuilder u, v).
func campus(local: Vector3) -> Vector3:
	var xf: Transform3D = roam.get("campus_xf") if roam else Transform3D.IDENTITY
	return xf * local


## Map yaw (radians) of a campus-plot direction.
func campus_dir(local_dir: Vector3) -> Vector3:
	var xf: Transform3D = roam.get("campus_xf") if roam else Transform3D.IDENTITY
	return (xf.basis * local_dir).normalized()


static func yaw_of(dir: Vector3) -> float:
	return atan2(-dir.x, -dir.z)


static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Floor height under p (the highest floor within 3 m above / 4 m below), p.y when none.
func ground_y(p: Vector3) -> float:
	if not is_inside_tree():
		return p.y
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0.0, 3.0, 0.0), p - Vector3(0.0, 4.0, 0.0))
	if player:
		q.exclude = [player.get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	return (hit["position"] as Vector3).y if not hit.is_empty() else p.y


## A spot free for the player's capsule near p (FreeRoam.find_free_spot), p otherwise.
func free_spot(p: Vector3, r: int = 6) -> Vector3:
	if roam and roam.has_method("find_free_spot"):
		var s: Variant = roam.call("find_free_spot", p, p.y, r)
		if s is Vector3:
			return s
	return p


func teleport_player(p: Vector3, yaw: float) -> void:
	if player == null:
		return
	player.teleport(p + Vector3(0.0, 0.05, 0.0), yaw)
	player.visible = true


## A cast body (StoryCast id) on the floor at p facing `yaw` (characters face -Z at 0).
func spawn_body(cast_id: String, p: Vector3, yaw: float, extra: Dictionary = {}) -> Node3D:
	var body: Node3D = StoryCast.build(cast_id, extra)
	if body == null:
		return null
	add_child(body)
	body.global_position = p
	body.rotation.y = yaw
	return body


## true when `to` is in sight of an eye at `from` looking along `fwd` (flat): within range_m, inside the half angle, and
## the first thing a ray from the eye hits is the player (or nothing).
func sees_player(from: Vector3, fwd: Vector3, range_m: float, half_deg: float) -> bool:
	if player == null:
		return false
	var to: Vector3 = player.global_position + Vector3(0.0, 1.0, 0.0)
	var d := Vector3(to.x - from.x, 0.0, to.z - from.z)
	var dist: float = d.length()
	if dist > range_m:
		return false
	if dist > 0.01:
		var f := Vector3(fwd.x, 0.0, fwd.z).normalized()
		if f.dot(d / dist) < cos(deg_to_rad(half_deg)):
			return false
	return clear_line(from, to)


## A ray from `a` to `b` hits nothing but the player.
func clear_line(a: Vector3, b: Vector3) -> bool:
	if not is_inside_tree():
		return true
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(a, b)
	var hit: Dictionary = space.intersect_ray(q)
	return hit.is_empty() or (player != null and hit.get("collider") == player)


## One-shot cue: story cues once warmed (never synthesized on the main thread), A1 cues from the CineAudio cache.
## Counted in cues_played (tests) even when the sound is skipped.
func play_cue(cue: String, db: float = 0.0) -> void:
	cues_played.append(cue)
	if not is_inside_tree():
		return
	var st: AudioStream = null
	if StoryAudio.is_cue(cue):
		if not StoryAudio.ready_for([cue]):
			return
		st = StoryAudio.stream_once(cue)
		db += StoryAudio.cue_db(cue)
	else:
		st = CineAudio.sfx(cue)
	if st == null:
		return
	var sp := AudioStreamPlayer.new()
	sp.bus = CinePlayer._bus("SFX")
	sp.stream = st
	sp.volume_db = db
	add_child(sp)
	sp.play()
	sp.finished.connect(sp.queue_free)


## Centre popup for `secs` (plain text).
func popup(text: String, secs: float = 2.0, col: Color = INK) -> void:
	if popup_label == null:
		return
	popup_label.text = text
	popup_label.add_theme_color_override("font_color", col)
	popup_label.visible = true
	_popup_t = secs


## Anh Duy on the radio (story spec S-D12): his jargon line and a second "Dịch:" line, bottom left for `secs`.
func radio(line: String, dich: String, secs: float = 5.0) -> void:
	radio_as("anh_duy", line, dich, secs)


## A radio line from any speaker (StoryRadio.PREFIX), typed with the speaker's voice; stays at least until it is read.
func radio_as(speaker_id: String, line: String, dich: String = "", secs: float = 5.0) -> void:
	cues_played.append("radio")
	if radio_panel == null:
		return
	if radio_typer == null:
		radio_typer = StoryRadio.new()
		add_child(radio_typer)
	radio_typer.say(radio_label, speaker_id, line, dich)
	radio_panel.visible = true
	_radio_t = maxf(secs, radio_typer.min_secs())


## Hides the top panel (title / info / meter) when the mission's own HUD shows those (BikeHUD, GunHUD).
func hide_top_panel() -> void:
	var top: Node = hud.get_node_or_null("Top") if hud else null
	if top:
		(top as CanvasItem).visible = false


func set_info(text: String) -> void:
	if hud_info:
		hud_info.text = text


func set_prompt(text: String) -> void:
	if hud_prompt:
		if hud_prompt.text != text:
			hud_prompt.text = text
			# a short prompt is as wide as its text (it never reaches the radio); a long one wraps at PROMPT_W
			var f: Font = hud_prompt.get_theme_font("font")
			var wide: bool = f != null and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, hud_prompt.get_theme_font_size("font_size")).x > PROMPT_W
			hud_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wide else TextServer.AUTOWRAP_OFF
			hud_prompt.custom_minimum_size = Vector2(PROMPT_W if wide else 0.0, 0.0)
		hud_prompt.visible = text != ""


func set_meter(v: float, label: String = "") -> void:
	if hud_meter:
		hud_meter.visible = v >= 0.0
		hud_meter.value = clampf(v, 0.0, 100.0)
		if label != "":
			hud_meter.tooltip_text = label


# ---------------------------------------------------------------------------
func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.name = "MissionHUD"
	hud.layer = 4
	add_child(hud)
	var panel := PanelContainer.new()
	panel.name = "Top"
	panel.custom_minimum_size = Vector2(TOP_W, 0.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.02, 0.12, 0.8)
	sb.border_color = PINK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 4
	sb.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", sb)
	hud.add_child(panel)
	# Wave 7 (stream hud): HudSlots places the three pieces. The title panel goes UNDER the HP panel and the boss bar of
	# the fight that runs (it used to sit on top of them at y 64), the prompt joins the bottom-centre stack, the radio
	# sits above the radar (narrowed to RADIO_W so it clears the prompt).
	HudSlots.claim(panel, HudSlots.TOP_CENTER, 2, {"fit": true})
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vb)
	hud_title = _label(String(beat.get("title", "")).to_upper(), 18, PINK)
	vb.add_child(hud_title)
	hud_info = _label("", 16, INK)
	hud_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(hud_info)
	hud_meter = ProgressBar.new()
	hud_meter.custom_minimum_size = Vector2(320.0, 14.0)
	hud_meter.show_percentage = false
	hud_meter.max_value = 100.0
	hud_meter.visible = false
	hud_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = WARN
	fill.set_corner_radius_all(5)
	hud_meter.add_theme_stylebox_override("fill", fill)
	vb.add_child(hud_meter)
	hud_prompt = _label("", 20, Color("#FFE66D"))
	hud_prompt.name = "Prompt"
	hud_prompt.add_theme_constant_override("outline_size", 6)
	hud_prompt.visible = false
	hud.add_child(hud_prompt)
	HudSlots.claim(hud_prompt, HudSlots.BOTTOM_CENTER, 4, {"fit": true})
	popup_label = _label("", 34, INK)
	popup_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	popup_label.offset_left = -420.0
	popup_label.offset_right = 420.0
	popup_label.offset_top = -120.0
	popup_label.offset_bottom = -70.0
	popup_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	popup_label.add_theme_constant_override("outline_size", 8)
	popup_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # a long line wraps inside 840 px (it used to run off both edges)
	popup_label.visible = false
	hud.add_child(popup_label)
	radio_panel = PanelContainer.new()
	radio_panel.name = "Radio"
	radio_panel.custom_minimum_size = Vector2(RADIO_W, 0.0)
	radio_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rb := sb.duplicate() as StyleBoxFlat
	rb.border_color = Color("#3FF2FF")
	radio_panel.add_theme_stylebox_override("panel", rb)
	radio_panel.visible = false
	hud.add_child(radio_panel)
	HudSlots.claim(radio_panel, HudSlots.BOTTOM_LEFT, 1, {"fit": true})
	radio_label = _label("", 16, INK)
	radio_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	radio_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	radio_panel.add_child(radio_label)


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.1, 0.95))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _off_bike() -> void:
	if roam and bool(roam.get("mounted")) and roam.has_method("dismount_bike"):
		roam.call("dismount_bike")


## Wave 8: the headshots the roam's WeaponDirector has landed so far (0 without one).
func _headshots_now() -> int:
	var w: Variant = roam.get("weapons") if is_instance_valid(roam) else null
	return (w as WeaponDirector).headshots if is_instance_valid(w) and w is WeaponDirector else 0


## Story campus missions are unarmed (S-D5): Tay không equipped, the wheel and scroll locked (not for `armed` missions).
func _lock_weapons(on: bool) -> void:
	if armed and on:
		return
	var w: WeaponDirector = roam.get("weapons") if roam else null
	if w == null or not is_instance_valid(w):
		return
	if on and not _locked:
		_prev_locked = w.locked
		w.equip(WeaponData.Slot.UNARMED)
		w.locked = true
		_locked = true
	elif not on and _locked:
		w.locked = _prev_locked
		_locked = false


## Short replay of `rec` (StoryStage, pauses the tree); calls `then` when it ends (at once without footage).
func play_short_replay(rec: CineReplayRecorder, slot: String, focus: Node3D, other: Node3D, then: Callable) -> void:
	replay = StoryStage.play_replay(self, rec, slot, focus, other, {"manual": bool(opts.get("manual_replay", false))})
	if replay == null:
		then.call()
		return
	if hud:
		hud.visible = false   # the replay has its own overlay
	replay.finished.connect(func() -> void:
		replay = null
		if hud:
			hud.visible = true
		then.call(), CONNECT_ONE_SHOT)
