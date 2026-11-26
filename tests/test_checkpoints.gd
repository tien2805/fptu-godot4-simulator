# File: res://tests/test_checkpoints.gd
# Headless test of Wave 8 stream fight task 7 (spec 17.1: checkpoints at the costly restarts, the radio keep rule), on the
# real missions in their real hosts (manual mission clocks):
#   A  FreeRoam: the radio keep rule (StoryRadio rows with the fifth field; Day 7's CastD7 rows: Anh Duy's kept; after
#      THỬ LẠI a mission plays only the kept lines); the Day 1 chase: a fail before the courtyard's way out restarts from
#      the start; once Mũ Đỏ has passed it, a retry starts him there (the clock as he passed it), the player CP_LEAD_M
#      behind, the cans he knocked over still down with their slow zone, the crowd still parted, the set pieces after it
#      standing, the banana back, the leash reset with a fresh head start (then it still fails a player left far behind);
#   B  the basement: the hack's checkpoint is the cleared breach (the clock, the breaches, the typing progress, the fire
#      stage of the time): a retry comes back to "[E] quay lại máy" with the terminal paused, never under CP_MIN_S, with
#      no breach at once; the Day 5 katana duel restarts Za Mẫn at his last phase mark (66 %, then 33 %: phase, HP, the
#      bent katana; under 50 % the sprinklers come on again);
#   C  the tower: the blackout keeps the first breaker on; the Day 7 katana restarts at 33 % without sprinklers; the
#      warehouse forklift restarts Alexander at 66 % (the mark's name intro used); the rooftop duel at 66 %, still raining.
#   Every resume says "Tiếp tục từ điểm lưu" and counts the fail.
#   Fix round (review S5): "CHUYỂN SANG CHẾ ĐỘ DỄ VÀ THỬ LẠI" (a restart from the beat on Dễ: carry / carry_over) keeps
#   the checkpoint too: the chase's way out, the hack's breach (the time gone stays gone on Dễ's clock), the duels' last
#   mark, the blackout's breaker, the forklift's mark.
# Run:  godot --headless --path . --script tests/test_checkpoints.gd
extends SceneTree

const DT: float = 1.0 / 60.0
const BASEMENT: String = "res://scenes/story/StoryBasement.tscn"
const TOWER: String = "res://scenes/story/StoryTower.tscn"
const CARD_FLAGS: Array[String] = ["soi_xam_back_card", "alexander_back_card", "za_man_back_card", "van_lo_card", "zaman_card"]

var TMP: String = "user://test_checkpoints_%d.cfg" % OS.get_process_id()
var fails: Array[String] = []
var frames: int = 0
var started: bool = false
var finished: bool = false
var fr: Node = null
var sd: Node = null


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("  ✗ ", msg)


func _initialize() -> void:
	print("--- TEST CHECKPOINTS (Wave 8, spec 17.1) ---")
	Engine.max_fps = 60
	sd = root.get_node_or_null("StoryDirector")
	if sd:
		sd.set("save_path", TMP)
	var fx: Node = root.get_node_or_null("GameFX")
	if fx:
		fx.set("reduce_scares", false)
	fr = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate()
	fr.set("crowd_enabled", false)
	root.add_child(fr)


func _process(_d: float) -> bool:
	frames += 1
	if frames >= 10 and not started:
		started = true
		_run_all()
	return finished


func _run_all() -> void:
	Difficulty.set_easy(false)
	if sd:
		var flags: Dictionary = sd.get("flags")
		for k: String in CARD_FLAGS:
			flags[k] = true
	await _radio_rule()
	await _chase()
	fr.queue_free()
	fr = null
	await _frames(3)
	await _basement()
	await _tower()
	StoryBasement.test_opts = {}
	StoryTower.test_opts = {}
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	if fails.is_empty():
		print("SUCCESS: CHECKPOINTS (the radio keep rule, the chase, the hack, the katana duels, the blackout, the forklift, the rooftop)")
	else:
		print("❌ FAILED: %d issues" % fails.size())
	finished = true
	quit(0 if fails.is_empty() else 1)


func _frames(n: int) -> void:
	for k: int in n:
		await physics_frame


## Steps a manual mission for secs on its clock (physics frames in between so fights and bodies tick).
func _run(m: StoryMission, secs: float) -> void:
	var n: int = int(ceil(secs / DT))
	for k: int in n:
		if m == null or not is_instance_valid(m) or m.state != "running":
			return
		m.advance(DT)
		await physics_frame


## THỬ LẠI the way the host does it (its fail card when it shows one), else retry() directly.
func _retry(host: Node, m: StoryMission) -> void:
	var fu: StoryFail = host.get("fail_ui") as StoryFail if host and host.get("fail_ui") is StoryFail else null
	for k: int in 90:
		if fu == null or fu.visible:
			break
		await physics_frame
	if fu != null and fu.visible:
		fu.press_retry()
	if m.state != "running":
		m.retry()


## Fix round (review S5): "CHUYỂN SANG CHẾ ĐỘ DỄ VÀ THỬ LẠI" on the host's fail card (the host restarts the mission from its
## beat on Dễ). The new mission node, null when the card did not show. The caller sets Thường back.
func _easy_restart(host: Node, m: StoryMission) -> StoryMission:
	var fu: StoryFail = host.get("fail_ui") as StoryFail if host and host.get("fail_ui") is StoryFail else null
	for k: int in 90:
		if fu == null or fu.visible:
			break
		await physics_frame
	_check(fu != null and fu.visible, "the fail card shows")
	if fu == null or not fu.visible:
		return null
	var id0: int = m.get_instance_id()
	fu.press_easy()
	await _frames(2)
	var m2: StoryMission = host.get("mission_node") as StoryMission
	var ok: bool = Difficulty.easy and m2 != null and m2.get_instance_id() != id0 and m2.state == "running"
	_check(ok, "Dễ: the mission restarts from its beat")
	return m2 if ok else null


# ---------------------------------------------------------------------------
# A: FreeRoam
# ---------------------------------------------------------------------------
func _radio_rule() -> void:
	for row: Array in StoryRadio.lines("d1_stakeout"):
		_check(StoryRadio.keep_on_retry(row), "d1_stakeout: Mr.T's instructions are kept (%s)" % str(row[2]))
	for row2: Array in StoryRadio.lines("d1_chase"):
		_check(not StoryRadio.keep_on_retry(row2), "d1_chase: Chú Bảy's line is not kept")
	var d7: Array = StoryRadio.lines("d7_warehouse")
	_check(not d7.is_empty(), "the Day 7 lines come from CastD7")
	for row3: Array in d7:
		_check(StoryRadio.keep_on_retry(row3) == (String(row3[1]) == "anh_duy"), "Day 7: Anh Duy's lines kept, Lọ's not (%s)" % str(row3[1]))
	_check(not StoryRadio.keep_on_retry([1.0, "anh_duy", "a", "b"]), "a four-field row is not kept")
	var m := StoryMission.new()
	fr.add_child(m)
	m.setup(fr, {"id": "cp_radio", "title": "Radio"}, {"manual": true})
	m.begin()
	m._radio_script = [[0.5, "anh_duy", "Dòng giữ một.", "Giữ một.", true], [1.0, "phuc", "Dòng bỏ qua.", ""],
		[1.5, "anh_duy", "Dòng giữ hai.", "Giữ hai.", true]]
	var seen: Array[String] = await _radio_seen(m, 40.0)
	_check(seen == ["Dòng giữ một.", "Dòng bỏ qua.", "Dòng giữ hai."], "the first try plays every line (%s)" % str(seen))
	m.fail("thử")
	m.retry()
	m.radio_label.text = ""                          # the first try's last line is still on the label
	var seen2: Array[String] = await _radio_seen(m, 40.0)
	_check(seen2 == ["Dòng giữ một.", "Dòng giữ hai."], "after THỬ LẠI only the kept lines (%s)" % str(seen2))
	m.abort()
	await _frames(2)


## The script lines shown on the radio while the mission runs for secs.
func _radio_seen(m: StoryMission, secs: float) -> Array[String]:
	var out: Array[String] = []
	var n: int = int(ceil(secs / 0.05))
	for k: int in n:
		m.advance(0.05)
		for row: Array in m._radio_script:
			var line: String = String(row[2])
			if m.radio_label and m.radio_label.text.contains(line) and not out.has(line):
				out.append(line)
		if k % 20 == 0:
			await physics_frame
	return out


func _player() -> ThirdPersonController:
	return fr.get("player")


func _chase() -> void:
	var m := MissionChase.new()
	fr.add_child(m)
	m.setup(fr, {"id": "d1_chase", "title": "Đuổi", "replay": "seg_d1_chase"}, {"manual": true, "manual_replay": true, "seed": 3})
	m.begin()
	await _frames(3)
	var cp_d: float = m.checkpoint_d()
	_check(cp_d > 100.0 and cp_d < MissionChase.TACKLE_FROM_U * m.length_m, "the checkpoint is on the way out of the courtyard (%.0f m)" % cp_d)
	# a fail before it (Chú Bảy's line has played): the whole run again
	var radio_seen: bool = false
	var n0: int = 0
	while m.clock < 13.0 and m.state == "running" and n0 < 1200:
		await _follow(m, DT, 999.0)
		radio_seen = radio_seen or (m.radio_label != null and m.radio_label.text.contains("cổng Tây"))
		n0 += 1
	_check(radio_seen and m.s < cp_d, "Chú Bảy's line plays on the first try")
	m.fail(MissionChase.T_LOST)
	m.retry()
	_check(is_zero_approx(m.s) and is_zero_approx(m.clock) and m.resumes == 0 and m.cp_clock < 0.0, "a fail before the courtyard's way out: from the start")
	# chase him out of the courtyard (no Chú Bảy this time: no instruction in it), then lose him
	m.radio_label.text = ""
	radio_seen = false
	var n: int = 0
	while m.s < cp_d + 4.0 and m.state == "running" and n < 3000:
		await _follow(m, DT, 999.0)
		radio_seen = radio_seen or m.radio_label.text.contains("cổng Tây")
		n += 1
	_check(m.state == "running" and m.s >= cp_d, "followed him out of the courtyard (s %.0f, %s)" % [m.s, m.state])
	_check(m.cp_clock > MissionChase.LEASH_START_S and m.cp_clock < m.clock, "the checkpoint was taken as he passed it (%.1f s)" % m.cp_clock)
	_check(not radio_seen, "after THỬ LẠI Chú Bảy's line does not play again")
	var trash: Dictionary = {}
	var after: Array[Dictionary] = []
	for o: Dictionary in m.obstacles:
		if o["kind"] == "trash":
			trash = o
		if float(o["d"]) > cp_d:
			after.append(o)
	_check(not trash.is_empty() and trash["state"] == "down", "he knocked the cans over on the way")
	var parted0: int = 0
	for c: Dictionary in m.crowd:
		if c["parted"]:
			parted0 += 1
	var cp_clock: float = m.cp_clock
	var fails0: int = m.fails
	m.fail(MissionChase.T_LOST)
	m.retry()
	_check(m.resumes == 1 and is_equal_approx(m.s, cp_d) and is_equal_approx(m.clock, cp_clock), "the retry starts him at the checkpoint, the clock as he passed it (s %.1f, clock %.1f)" % [m.s, m.clock])
	_check(m.fails == fails0 + 1 and int(m.stats.get("fails", 0)) == m.fails, "the fail still counts for the rank")
	_check(m.courier.global_position.distance_to(m.point_at(cp_d)) < 0.3, "Mũ Đỏ stands at the checkpoint")
	var want: Vector3 = m.point_at(m.resume_d())
	_check(MissionChase.flat(_player().global_position, want) < 1.6, "the player %.0f m behind on the path (%.1f m off)" % [MissionChase.CP_LEAD_M, MissionChase.flat(_player().global_position, want)])
	_check(trash["state"] == "down" and m.slow_zones.has(trash["at"]), "the cans stay down with their slow zone")
	var parted1: int = 0
	for c2: Dictionary in m.crowd:
		if c2["parted"] and (c2["node"] as Node3D).global_position.distance_to(c2["away"]) < 0.3:
			parted1 += 1
	_check(parted1 == parted0 and parted0 > 0, "the crowd stays parted (%d / %d)" % [parted1, parted0])
	var standing: bool = true
	for o2: Dictionary in after:
		standing = standing and o2["state"] == "up"
	_check(standing and m.banana.visible and not m.slipped, "the set pieces after it stand again, the banana is back")
	_check(is_zero_approx(m.far_t), "the leash is reset")
	await _run(m, 0.1)
	_check(m._radio_i >= m._radio_script.size(), "nor after the resume")
	# the fresh head start: left behind, no fail before LEASH_START_S, then the leash
	var far: Vector3 = m.campus(MissionChase.START)
	_player().teleport(far, 0.0)
	await _run(m, MissionChase.LEASH_START_S - 0.5)
	_check(m.state == "running", "a fresh head start after the resume")
	await _run(m, 0.5 + MissionChase.leash_grace() + 1.0)
	_check(m.state == "failed", "then the leash counts again (%s)" % m.state)
	# fix round S5: the Dễ button restarts from the beat (the hosts' restart_mission: carry, a new node, carry_over)
	var c: Dictionary = m.carry()
	var f_c: int = m.fails
	m.abort()
	await _frames(2)
	Difficulty.set_easy(true)
	var m2 := MissionChase.new()
	fr.add_child(m2)
	m2.setup(fr, {"id": "d1_chase", "title": "Đuổi", "replay": "seg_d1_chase"}, {"manual": true, "manual_replay": true, "seed": 3})
	m2.begin()
	m2.carry_over(c)
	_check(m2.resumes == 1 and is_equal_approx(m2.s, cp_d) and is_equal_approx(m2.clock, cp_clock) and m2.fails == f_c,
		"Dễ restart: he starts at the checkpoint again, the clock as he passed it (s %.1f, clock %.1f, fails %d)" % [m2.s, m2.clock, m2.fails])
	_check(MissionChase.flat(_player().global_position, m2.point_at(m2.resume_d())) < 1.6 and m2.popup_label.visible,
		"Dễ restart: the player behind him, the resume says so")
	m2.abort()
	Difficulty.set_easy(false)
	await _frames(2)


## secs of the chase with the player teleported just behind him (lead m behind on the path; 999 = 4 m).
func _follow(m: MissionChase, secs: float, lead: float) -> void:
	var n: int = maxi(1, int(round(secs / DT)))
	for k: int in n:
		if m.state != "running":
			return
		var back: float = 4.0 if lead > 900.0 else lead
		var p: Vector3 = m.point_at(maxf(m.s - back, 0.0))
		_player().teleport(p, StoryMission.yaw_of(m.courier.global_position - p))
		m.advance(DT)
		await physics_frame


# ---------------------------------------------------------------------------
# B: the basement
# ---------------------------------------------------------------------------
func _basement() -> void:
	StoryBasement.test_opts = {"missions": {"manual": true, "manual_replay": true, "seed": 3}, "capture_mouse": false, "go_roam": false}
	var bs: StoryBasement = (load(BASEMENT) as PackedScene).instantiate()
	root.add_child(bs)
	await _frames(5)
	await _hack(bs)
	await _duel(bs, "d5_duel", true)
	bs.queue_free()
	await _frames(3)


func _ko_all(f: GunFight, from: Vector3) -> void:
	if f == null:
		return
	for e: Variant in f.alive():
		var n: int = 0
		while not (e as Gunman).is_defeated() and n < 10:
			(e as Gunman).take_hit({"kind": "bullet", "from": from})
			n += 1


func _type_some(h: StoryHack, steps: int) -> void:
	for k: int in steps:
		h.step(0.4)
		for b: Dictionary in h.bullets.duplicate():
			if not bool(b["dead"]):
				h.type_text(String(b["word"]))


## A breach now (its time on the clock), every guard down, back in the "return" phase.
func _clear_breach(bs: StoryBasement, m: MissionHack, i: int) -> void:
	m.time_left = m.countdown_s - MissionHack.BREACH_AT[i] + 0.01
	await _run(m, 3.0 * DT)
	_check(m.phase == "breach" and m.breaches_started == i + 1, "breach %d" % (i + 1))
	_ko_all(m.fight, bs.player.global_position)
	var n: int = 0
	while m.phase != "return" and n < 120:
		await _run(m, DT)
		n += 1
	_check(m.phase == "return", "breach %d cleared" % (i + 1))


func _hack(bs: StoryBasement) -> void:
	_check(bs.start_mission(StoryMissions.beat("d5_hack")), "the hack starts")
	var m: MissionHack = bs.mission_node as MissionHack
	var h: StoryHack = m.hack
	for c: Dictionary in m.done.get_connections():
		m.done.disconnect(c["callable"])
	_type_some(h, 6)
	_check(h.kills > 0 and h.hp < h.hp_max and m.checkpoint.is_empty(), "typing makes progress, no checkpoint yet")
	await _clear_breach(bs, m, 0)
	var cp: Dictionary = m.checkpoint.duplicate()
	var ko_cp: int = int(m.stats.get("ko", 0))
	_check(not cp.is_empty() and int(cp["breaches"]) == 1 and is_equal_approx(float(cp["hp"]), h.hp) and int(cp["kills"]) == h.kills,
		"the cleared breach is the checkpoint (%s)" % str(cp))
	m.return_to_desk()
	_type_some(h, 3)                                 # progress after the checkpoint: lost with the fail
	m.time_left = 0.01
	await _run(m, 3.0 * DT)
	_check(m.state == "failed" and m.gas_fired == 1, "the gas: TOANG!")
	await _retry(bs, m)
	_check(m.state == "running" and m.resumes == 1 and m.phase == "return", "the retry comes back to the checkpoint")
	_check(is_equal_approx(m.time_left, maxf(float(cp["time_left"]), MissionHack.CP_MIN_S)) and m.time_left >= MissionHack.CP_MIN_S,
		"the clock of the checkpoint (%.1f s)" % m.time_left)
	_check(m.fire.stage == MissionHack.fire_stage_of(m.time_left) and m.breaches_started == 1 and m.breaches_cleared == 1,
		"the fire stage of that time, breach 1 done (stage %d)" % m.fire.stage)
	_check(h.active and h.paused and is_equal_approx(h.hp, float(cp["hp"])) and h.kills == int(cp["kills"]) and h.leaks == int(cp["leaks"]),
		"the terminal as it was when the breach was cleared, paused")
	_check(bs.player.controls_enabled and m.hud_prompt.text == MissionHack.T_RETURN and m._desk_ring != null and is_instance_valid(m._desk_ring),
		"\"[E] quay lại máy\" at the desk, the ring")
	_check(m.popup_label.visible and m.popup_label.text == StoryMission.T_CHECKPOINT, "the resume says so")
	_check(m.fails == 1 and int(m.stats.get("fails", 0)) == 1, "the fail counts for the rank")
	_check(ko_cp > 0 and int(m.stats.get("ko", 0)) == ko_cp, "the cleared breach's KOs stay in the rank after the gas (%d of %d)" % [int(m.stats.get("ko", 0)), ko_cp])
	_check(m.return_to_desk() and m.phase == "typing" and not h.paused, "[E]: typing goes on")
	# the second breach, cleared late (12 s left): a retry has at least CP_MIN_S, and no breach comes at once
	await _clear_breach(bs, m, 1)
	m.checkpoint["time_left"] = 12.0
	m.return_to_desk()
	m.time_left = 0.01
	await _run(m, 3.0 * DT)
	await _retry(bs, m)
	_check(m.resumes == 2 and is_equal_approx(m.time_left, MissionHack.CP_MIN_S) and m.fire.stage == MissionHack.fire_stage_of(MissionHack.CP_MIN_S),
		"a late checkpoint resumes with %.0f s (got %.1f), fire stage %d" % [MissionHack.CP_MIN_S, m.time_left, m.fire.stage])
	await _run(m, 0.5)
	_check(m.phase == "return" and m.breaches_started == 2 and m.fight == null, "no breach right after the resume")
	# no checkpoint (a new run): the old fresh retry
	m.checkpoint = {}
	m.time_left = 0.01
	await _run(m, 3.0 * DT)
	await _retry(bs, m)
	_check(m.phase == "typing" and is_equal_approx(m.time_left, m.countdown_s) and m.breaches_started == 0 and is_equal_approx(h.hp, h.hp_max),
		"without a checkpoint: the typing from the start")
	# fix round S5: the Dễ button keeps the cleared breach (the time gone stays gone, Dễ's longer gas clock gives the rest;
	# the typing done stays done)
	await _clear_breach(bs, m, 0)
	var cp2: Dictionary = m.checkpoint.duplicate()
	var gas0: float = m.countdown_s
	var frac0: float = float(cp2["hp"]) / h.hp_max
	m.return_to_desk()
	m.time_left = 0.01
	await _run(m, 3.0 * DT)
	var f0: int = m.fails
	var m2: MissionHack = await _easy_restart(bs, m) as MissionHack
	if m2:
		var want_t: float = maxf(float(cp2["time_left"]) + m2.countdown_s - gas0, MissionHack.CP_MIN_S)
		_check(m2.resumes == 1 and m2.phase == "return" and m2.breaches_started == 1 and m2.hack.paused,
			"Dễ restart: back at the cleared breach, the terminal paused")
		_check(m2.countdown_s > gas0 and is_equal_approx(m2.time_left, want_t),
			"Dễ restart: the time gone stays gone on Dễ's %.0f s clock (%.1f s left, want %.1f)" % [m2.countdown_s, m2.time_left, want_t])
		_check(is_equal_approx(m2.hack.hp / m2.hack.hp_max, frac0) and m2.hack.kills == int(cp2["kills"]), "Dễ restart: the typing done stays done")
		_check(m2.fails == f0 and m2.popup_label.text == StoryMission.T_CHECKPOINT, "Dễ restart: the fails carried (%d), the resume says so" % m2.fails)
	Difficulty.set_easy(false)
	bs._free_mission()
	await _frames(3)


## The katana duels: down at 66 % and at 33 %: Za Mẫn / Lọ comes back at that mark.
func _duel(host: Node, beat_id: String, sprinklers: bool) -> void:
	_check(bool(host.call("start_mission", StoryMissions.beat(beat_id))), "%s starts" % beat_id)
	var m: StoryMission = host.get("mission_node")
	for c: Dictionary in m.done.get_connections():
		m.done.disconnect(c["callable"])
	var duel: SwordDuel = m.get("duel")
	var n: int = 0
	while duel.state != "running" and n < 400:
		await _run(m, DT)
		n += 1
	_check(duel.state == "running" and duel.phase_marks, "%s: the duel runs with phase marks" % beat_id)
	for mark: float in [0.66, 0.33]:
		var b0: KatanaBoss = duel.boss
		b0.hp = b0.max_hp * (mark - 0.05)
		b0.call("_on_damage", "hit")
		_check(is_equal_approx(duel.mark_frac, mark), "%s: the mark %.0f %% reached (%.2f)" % [beat_id, mark * 100.0, duel.mark_frac])
		var r0: int = duel.resumes
		m.fail("thử")
		var cuts0: int = duel.cuts
		var hud_n0: int = duel.combat.hud.popups if duel.combat.hud else 0
		await _retry(host, m)
		var b: KatanaBoss = duel.boss
		_check(m.state == "running" and duel.resumes == r0 + 1 and b != b0 and is_equal_approx(b.hp, b.max_hp * mark),
			"%s: the retry starts him at %.0f %% (%.0f / %.0f)" % [beat_id, mark * 100.0, b.hp, b.max_hp])
		_check(b.phase == SwordData.phase_of(mark) and duel.phase == b.phase and b.katana.stage == SwordData.bend_stage_of(mark),
			"%s: phase %d, the katana bent to stage %d" % [beat_id, b.phase, b.katana.stage])
		_check(is_equal_approx(duel.combat.hp, 100.0), "%s: the player back with full HP" % beat_id)
		var wet: bool = duel.rain_mode or (sprinklers and mark <= SwordDuel.SPRINKLE_AT)
		_check(duel.sprinklers_on == wet, "%s: at %.0f %% the floor is %s" % [beat_id, mark * 100.0, "wet" if wet else "dry"])
		var hud_n: int = duel.combat.hud.popups if duel.combat.hud else 0
		_check(duel.cuts == cuts0 and (duel.combat.hud == null or hud_n == hud_n0 or duel.combat.hud.popup_text != SwordDuel.T_SPRINKLERS),
			"%s: the resume turns the sprinklers on quietly (no popup, no preview cut)" % beat_id)
		_check(m.popup_label.visible and m.popup_label.text == StoryMission.T_CHECKPOINT, "%s: the resume says so" % beat_id)
		await _run(m, 0.2)
	_check(m.fails == 2, "%s: both fails count" % beat_id)
	# fix round S5: the Dễ button keeps the last mark (33 %)
	m.fail("thử")
	var m2: StoryMission = await _easy_restart(host, m)
	if m2:
		var d2: SwordDuel = m2.get("duel")
		n = 0
		while d2.state != "running" and n < 400:
			await _run(m2, DT)
			n += 1
		var b2: KatanaBoss = d2.boss
		_check(d2.state == "running" and d2.resumes == 1 and b2 != null and is_equal_approx(b2.hp, b2.max_hp * 0.33) and m2.fails == 3,
			"%s Dễ restart: he comes back at 33 %% (%.0f / %.0f), the fails carried (%d)" % [beat_id, b2.hp if b2 else -1.0,
			b2.max_hp if b2 else -1.0, m2.fails])
	Difficulty.set_easy(false)
	host.call("_free_mission")
	await _frames(3)


# ---------------------------------------------------------------------------
# C: the tower
# ---------------------------------------------------------------------------
func _tower() -> void:
	StoryTower.test_opts = {"missions": {"manual": true, "manual_replay": true, "seed": 3}, "capture_mouse": false, "go_roam": false}
	var tw: StoryTower = (load(TOWER) as PackedScene).instantiate()
	root.add_child(tw)
	await _frames(8)
	if sd:
		Day7Clock.set_remaining(sd, 99999.0)
	await _dark(tw)
	await _duel(tw, "d7_servers", false)
	await _forklift(tw)
	await _duel(tw, "d7_boss3", false)
	tw.queue_free()
	await _frames(3)


func _dark(tw: StoryTower) -> void:
	tw.combat.revive()
	_check(tw.start_mission(StoryMissions.beat("d7_boss2")), "the blackout starts")
	var m: MissionBossDark = tw.mission_node as MissionBossDark
	for c: Dictionary in m.done.get_connections():
		m.done.disconnect(c["callable"])
	m.lit_override = 1                                # the beam on him: he keeps staggering
	m.hold_override = true
	var br: Array = m.pts.get("breakers", [])
	tw.player.teleport(br[0], 0.0)
	var n: int = 0
	var rate0: float = m._rate()
	while not m.restored[0] and n < int((m.hold_s() + 2.0) / DT) and m.state == "running":
		tw.player.teleport(br[0], 0.0)
		await _run(m, DT)
		n += 1
	_check(m.restored[0] and not m.restored[1] and m.cp_breakers[0], "the first breaker on: the checkpoint")
	_check(is_equal_approx(rate0, 1.0) and is_equal_approx(m._rate(), MissionBossDark.LAST_RATE) and not m.gentle,
		"Wave 8 lever: after the first breaker he comes %.1fx as often on Thường (%.2f before)" % [m._rate(), rate0])
	m.hold_override = false
	tw.player.teleport(m.pts["start"], 0.0)
	m.fail(MissionBossDark.T_DOWN)
	await _retry(tw, m)
	_check(m.state == "running" and m.resumes == 1 and m.restored[0] and not m.restored[1] and is_equal_approx(m.hold[0], m.hold_s()),
		"the retry keeps the first breaker on (%s)" % str(m.restored))
	_check(m.hud_info.text == MissionBossDark.T_INFO % 1 and m.popup_label.text == StoryMission.T_CHECKPOINT, "\"Cầu dao: 1 / 2\", the resume says so")
	_check(m.lo.global_position.distance_to(m.pts.get("boss_at", Vector3.ZERO)) < 0.3, "Lọ back at his desk")
	_check(m.fails == 1, "the fail counts")
	# fix round S5: the Dễ button keeps the first breaker on
	m.fail(MissionBossDark.T_DOWN)
	var m2: MissionBossDark = await _easy_restart(tw, m) as MissionBossDark
	if m2:
		_check(m2.resumes == 1 and m2.restored[0] and not m2.restored[1] and m2.cp_breakers[0] and m2.fails == 2,
			"Dễ restart: the first breaker stays on (%s, fails %d)" % [str(m2.restored), m2.fails])
	Difficulty.set_easy(false)
	tw._free_mission()
	await _frames(3)


func _forklift(tw: StoryTower) -> void:
	tw.combat.revive()
	_check(tw.start_mission(StoryMissions.beat("d7_warehouse")), "the warehouse starts")
	var m: MissionTowerForklift = tw.mission_node as MissionTowerForklift
	for c: Dictionary in m.done.get_connections():
		m.done.disconnect(c["callable"])
	await _run(m, 0.2)
	var b0: ForkliftBoss = m.fight.boss as ForkliftBoss
	_check(m.fight.boss_marks and b0 != null and is_equal_approx(b0.hp, b0.max_hp), "Alexander at full bar, phase marks on")
	b0.apply_damage(b0.max_hp * 0.4)
	_check(is_equal_approx(m.fight.boss_mark, 0.66), "the 66 %% mark reached (%.2f)" % m.fight.boss_mark)
	m.fail("thử")
	await _retry(tw, m)
	var b: ForkliftBoss = m.fight.boss as ForkliftBoss
	_check(m.state == "running" and b != null and b != b0 and is_equal_approx(b.hp, b.max_hp * 0.66) and m.fight.boss_resumes == 1,
		"the retry starts him at 66 %% (%.0f / %.0f)" % [b.hp if b else -1.0, b.max_hp if b else -1.0])
	_check(b._name_used[0] and not b._name_used[1] and b.name_intros == 1, "the 66 % name intro counts as used, the 33 % one is ahead")
	_check(m.popup_label.text == StoryMission.T_CHECKPOINT and m.fails == 1, "the resume says so, the fail counts")
	# fix round S5: the Dễ button keeps his mark
	m.fail("thử")
	var m2: MissionTowerForklift = await _easy_restart(tw, m) as MissionTowerForklift
	if m2:
		var b2: ForkliftBoss = m2.fight.boss as ForkliftBoss
		_check(b2 != null and is_equal_approx(b2.hp, b2.max_hp * 0.66) and m2.fight.boss_resumes == 1 and m2.fails == 2,
			"Dễ restart: Alexander back at 66 %% (%.0f / %.0f, fails %d)" % [b2.hp if b2 else -1.0, b2.max_hp if b2 else -1.0, m2.fails])
	Difficulty.set_easy(false)
	tw._free_mission()
	await _frames(3)
