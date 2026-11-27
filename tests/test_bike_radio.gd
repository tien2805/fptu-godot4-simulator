# File: res://tests/test_bike_radio.gd
# Headless test of the bike radio (Wave 10 stream sound2, spec 15.6) on a fake roam and GameFX's MusicDirector:
#   - RadioData: three stations of known music slots, no slot twice; a song joins when its story day is finished (the
#     next day's first beat; Day 7 an ending); a station is on the air once one of its songs is; the owner's
#     user://music/radio/<station>/ folder (a temp folder here) is always on the air; has_file;
#   - [N] only while mounted, never in a story mission, a cinematic or the room; off -> each station -> off; the static
#     burst and the DJ line; a station without a file plays static and the DJ line only (silence, no generated stream);
#   - MusicDirector.roam_slot(tod, mounted) consults the radio; without it the roam track as before;
#   - getting off: the song stays PARK_S behind the 900 Hz low-pass and -12 dB, then the roam track; back on: it resumes;
#   - the next song cross-faded before the end; tension from the wanted stars; roam_wanted at 2 stars while riding;
#   - a radio slot keeps its own resume point (a mission playing the same song starts it from 0:00).
# Never touches the owner's user:// (temp music folder, test streams, fake unlock lists).
# Run:  bash tools/gdtest.sh tests/test_bike_radio.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const FAKE_ROAM: String = "extends Node3D\nvar cine_player = null\nvar wanted = null\nvar mounted := false\nvar tod_preset := \"morning\"\nvar mission := false\nvar music_calls := 0\nfunc story_mission_active() -> bool:\n\treturn mission\nfunc roam_music() -> void:\n\tmusic_calls += 1\n\tvar fx = get_node_or_null(\"/root/GameFX\")\n\tif fx:\n\t\tfx.call(\"music_play\", MusicDirector.roam_slot(tod_preset, mounted), 0.3 if mounted else 0.15)\n"
const FAKE_WANTED: String = "extends Node\nvar stars: int = 0\n"

var fails: Array[String] = []
var world: Node3D
var md: MusicDirector


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _mk(src: String) -> Object:
	var s := GDScript.new()
	s.source_code = src
	s.reload()
	return s.new()


func _loop(secs: float) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	var d := PackedByteArray()
	d.resize(int(secs * 22050.0) * 2)
	w.data = d
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = int(secs * 22050.0)
	return w


func _initialize() -> void:
	print("== test_bike_radio")
	await process_frame
	CineAudio.test_music_dir = TmpUser.dir("music_none")
	StoryAudio.sfx_dir = TmpUser.dir("sfx_none")
	var fx: Node = root.get_node_or_null("GameFX")
	md = fx.get("music") as MusicDirector if fx else null
	_check(md != null, "GameFX has its MusicDirector")
	world = Node3D.new()
	root.add_child(world)
	_data()
	_folder()
	if md != null:
		await _radio()
		md.stop(false)
	world.queue_free()
	await process_frame
	MusicDirector.test_streams = {}
	MusicDirector.clear_cache()
	CineAudio.test_music_dir = ""
	StoryAudio.sfx_dir = "user://sfx/"
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS test_bike_radio")
		quit(0)
	else:
		print("FAILED test_bike_radio: %d" % fails.size())
		quit(1)


func _wait(secs: float) -> void:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(secs * 1000.0):
		await process_frame


# ---------------------------------------------------------------------------
func _data() -> void:
	var all: PackedStringArray = MusicDirector.all_slots()
	var seen: Dictionary = {}
	_check(RadioData.STATIONS.size() == 3, "three stations")
	var names: Array[String] = []
	for s: Dictionary in RadioData.STATIONS:
		names.append(String(s["name"]))
		_check((s["dj"] as Array).size() >= 2, "%s has DJ lines" % s["name"])
		for l: Variant in s["dj"]:
			_check(not String(l).contains("…") and String(l).length() < 90, "DJ line is plain and short: %s" % l)
	_check(names == ["Sóng Xưa FM", "Tốc Độ FM", "Đêm Tím FM"], "the stations are Sóng Xưa FM, Tốc Độ FM, Đêm Tím FM (%s)" % str(names))
	for slot: String in RadioData.all_slots():
		_check(all.has(slot), "radio song %s is a known music slot" % slot)
		_check(not seen.has(slot), "radio song %s is on one station only" % slot)
		seen[slot] = true
	_check(RadioData.day_done(-1, [], []) and not RadioData.day_done(0, [], []), "day -1 is always on, Day 0 needs its end")
	_check(RadioData.day_done(0, ["d1_start"], []) and not RadioData.day_done(1, ["d1_start"], []), "Day 0 done once Day 1 began")
	_check(not RadioData.day_done(7, ["d7_start"], []) and RadioData.day_done(7, [], ["a"]), "Day 7 done once an ending is reached")
	var fresh: Array[Dictionary] = RadioData.stations([], [])
	var ids: Array[String] = []
	for s2: Dictionary in fresh:
		ids.append(String(s2["id"]))
	_check(ids == ["toc_do", "dem_tim"], "a new player: Tốc Độ FM and Đêm Tím FM only (%s)" % str(ids))
	var un0: Array[String] = RadioData.unlocked("song_xua", ["d1_start"], [])
	_check(un0.has("cine_d0_midnight") and not un0.has("cine_d1"), "after Day 0 the Day 0 songs join, not Day 1's")
	_check(RadioData.unlocked("toc_do", [], []) == ["side_drift"], "Tốc Độ FM starts with the drift race song only")
	var un7: Array[String] = RadioData.unlocked("toc_do", ["d1_start", "d2_start", "d3_start", "d4_start", "d5_start", "d6_start", "d7_start"], [])
	_check(un7.has("mission_boat") and not un7.has("mission_tower"), "the Day 7 songs wait for an ending")
	_check(RadioData.playable("dem_tim", [], []).is_empty(), "no owner files here: nothing playable")
	MusicDirector.test_streams = {"menu": _loop(3.0)}
	_check(RadioData.playable("dem_tim", [], []) == ["menu"], "a test stream counts as a file")
	MusicDirector.test_streams = {}


func _folder() -> void:
	var dir: String = CineAudio.test_music_dir + "radio/song_xua/"
	DirAccess.make_dir_recursive_absolute(dir)
	var f: FileAccess = FileAccess.open(dir + "Bai cua toi.ogg", FileAccess.WRITE)
	f.store_8(0)
	f.close()
	var g: FileAccess = FileAccess.open(dir + "ghi chu.txt", FileAccess.WRITE)
	g.store_8(0)
	g.close()
	_check(RadioData.folder_tracks("song_xua") == ["radio/song_xua/Bai cua toi"], "the owner's radio folder lists its songs only (%s)" % str(RadioData.folder_tracks("song_xua")))
	_check(RadioData.has_file("radio/song_xua/Bai cua toi"), "a folder song resolves to its file")
	var ids: Array[String] = []
	for s: Dictionary in RadioData.stations([], []):
		ids.append(String(s["id"]))
	_check(ids.has("song_xua"), "a station with an owner folder song is on the air from the start")
	DirAccess.remove_absolute(dir + "Bai cua toi.ogg")
	DirAccess.remove_absolute(dir + "ghi chu.txt")


# ---------------------------------------------------------------------------
func _radio() -> void:
	MusicDirector.clear_cache()
	MusicDirector.test_streams = {"roam_day": _loop(30.0), "roam_night": _loop(30.0), "side_drift": _loop(30.0),
		"menu": _loop(4.0), "roam_wanted": _loop(30.0), "stage1_race": _loop(30.0)}
	var roam: Node3D = _mk(FAKE_ROAM) as Node3D
	var wanted: Node = _mk(FAKE_WANTED) as Node
	roam.add_child(wanted)
	roam.set("wanted", wanted)
	world.add_child(roam)
	_check(MusicDirector.roam_slot("morning", true) == "roam_day", "no radio: the roam track, mounted or not")
	var r: BikeRadio = BikeRadio.attach(roam) as BikeRadio
	r.test_beats = []
	r.test_endings = []
	r.test_now_ms = 1000
	roam.add_child(r)
	await process_frame
	(r.get_node("Tick") as Timer).stop()
	_check(MusicDirector.radio == r, "the radio registers with MusicDirector")
	_check(r.on_air.size() == 2, "two stations on the air for a new player")
	roam.call("roam_music")
	_check(md.slot == "roam_day", "on foot: roam_day")
	# [N] on foot: nothing
	var ev := InputEventKey.new()
	ev.keycode = KEY_N
	ev.pressed = true
	r._unhandled_input(ev)
	_check(r.station == -1 and r.changes == 0, "[N] on foot does nothing")
	roam.set("mounted", true)
	roam.call("roam_music")
	_check(md.slot == "roam_day", "mounted with the radio off: today's roam track")
	# mission, cinematic, room: refused
	roam.set("mission", true)
	_check(not r.cycle(), "no radio change in a story mission")
	roam.set("mission", false)
	roam.set("cine_player", Node.new())
	_check(not r.cycle(), "no radio change in a cinematic")
	(roam.get("cine_player") as Node).free()
	roam.set("cine_player", null)
	roam.set_meta(&"in_room", true)
	_check(not r.cycle(), "no radio in the room")
	roam.remove_meta(&"in_room")
	var race := Node.new()   # a side race holds the HUD (StorySideActivities: HudSlots.hold)
	HudSlots.hold(race)
	_check(HudSlots.quiet() and not r.cycle(), "no radio change during a side race")
	HudSlots.drop(race)
	race.free()
	_check(not HudSlots.quiet(), "the side race let go of the HUD")
	# [N]: Tốc Độ FM, its song
	var played0: int = StingerAudio.played.size()
	r._unhandled_input(ev)
	_check(r.station == 0 and r.station_name() == "Tốc Độ FM" and r.current == "radio:side_drift", "[N]: Tốc Độ FM plays radio:side_drift (%s)" % r.current)
	_check(md.slot == "radio:side_drift" and md.players[md.cur].playing and md.current_stream() == MusicDirector.test_streams["side_drift"],
		"MusicDirector plays the station's song (%s)" % md.slot)
	_check(r._static.playing and r._static_t.time_left > 0.0 and r._static_t.time_left <= BikeRadio.STATIC_S + 0.01, "a 0.3 s static burst on the change")
	_check(r.dj_visible() and r.last_dj.contains("Tốc Độ FM") and r.last_dj.find("Tốc Độ FM") == r.last_dj.rfind("Tốc Độ FM"),
		"the DJ line names the station once (%s)" % r.last_dj)
	_check(r._static.stream == StoryAudio.stream("static_burst") and StoryAudio.is_cached("static_burst") and played0 >= 0,
		"the static is the story's static_burst cue (warmed at the radio's start)")
	# the tension filter on a radio slot, from the stars
	r.tick()
	_check(is_equal_approx(md.tension, BikeRadio.TENSION_BIKE), "calm riding: tension %.2f" % md.tension)
	wanted.set("stars", 1)
	r.tick()
	_check(is_equal_approx(md.tension, BikeRadio.TENSION_BIKE + BikeRadio.TENSION_PER_STAR), "one star: the tension rises (%.2f)" % md.tension)
	_check(MusicDirector.tension_slot(md.slot) and MusicDirector.tension_slot("roam_day"), "radio and roam slots are tension slots")
	# two stars: roam_wanted (the owner's optional slot) while riding
	wanted.set("stars", 2)
	r.tick()
	_check(md.slot == "roam_wanted", "two stars on the bike: roam_wanted (%s)" % md.slot)
	wanted.set("stars", 0)
	r.tick()
	_check(md.slot == "radio:side_drift", "the search ends: back to the radio (%s)" % md.slot)
	# Đêm Tím FM: menu (a short song) advances before its end
	r._unhandled_input(ev)
	_check(r.station_name() == "Đêm Tím FM" and r.current == "radio:menu", "[N] again: Đêm Tím FM (%s)" % r.current)
	var pos0: float = md.players[md.cur].get_playback_position()
	await _wait(0.4)
	r.tick()
	_check(r.advances == 0, "no advance mid-song")
	await _wait(4.0 - BikeRadio.ADVANCE_S - 0.4 - pos0 + 0.25)
	r.tick()
	_check(r.advances == 1, "the next song comes before the end (%d advances)" % r.advances)
	_check(r.current == "radio:roam_night" and md.slot == "radio:roam_night", "the station's next song cross-fades in (%s)" % md.slot)
	var song: String = r.current
	# getting off: the parked bike
	await _wait(0.5)
	roam.set("mounted", false)
	roam.call("roam_music")
	_check(md.slot == song and r.parked(), "getting off: the radio's song stays for the parked bike")
	md._process(0.3)
	_check(md.park_target == 1.0 and md.filter_cutoff() < 1200.0, "the parked song is low-passed to 900 Hz (%.0f Hz)" % md.filter_cutoff())
	_check(md.duck_requests.has(BikeRadio.PARK_KEY) and float((md.duck_requests[BikeRadio.PARK_KEY] as Array)[0]) == BikeRadio.PARK_DB, "and -12 dB")
	r.test_now_ms = 1000 + int(BikeRadio.PARK_S * 1000.0) + 5000
	r.tick()
	_check(md.slot == "roam_day" and not r.parked() and md.park_target == 0.0, "after 2 s: the roam track on foot (%s)" % md.slot)
	await _wait(MusicDirector.CROSSFADE + 0.3)   # the parked song fades out and is halted: its point is kept
	var saved: float = float(MusicDirector._resume.get(song, -1.0))
	# back on: it resumes
	roam.set("mounted", true)
	roam.call("roam_music")
	_check(md.slot == song and md.players[md.cur].get_playback_position() >= saved - 0.05, "back on the bike: the radio's song resumes (%.2f s)" % md.players[md.cur].get_playback_position())
	_check(saved >= 0.0, "the radio song kept its own resume point (%.2f s)" % saved)
	# a radio slot and the mission's slot do not share a resume point
	MusicDirector._resume["radio:stage1_race"] = 12.0
	md.play("radio:stage1_race", 0.0)
	_check(md.players[md.cur].get_playback_position() >= 11.9, "a radio slot resumes at its own point (%.2f s)" % md.players[md.cur].get_playback_position())
	md.play("stage1_race", 0.0)
	_check(md.players[md.cur].get_playback_position() < 1.0, "a mission's song starts at 0:00 though the radio played it")
	roam.call("roam_music")
	await _b1(roam, r, song)
	# off
	r._unhandled_input(ev)
	_check(r.station == -1 and r.current == "" and md.slot == "roam_day" and r.last_dj == RadioData.T_OFF, "[N] once more: off, today's roam track (%s)" % md.slot)
	# a station with no file: static and the DJ only
	MusicDirector.test_streams.erase("side_drift")
	r._unhandled_input(ev)
	_check(r.current == BikeRadio.SILENT_SLOT and md.slot == BikeRadio.SILENT_SLOT and md.current_stream() == null and not md.players[md.cur].playing,
		"a station without a file: silence (%s)" % md.slot)
	_check(r.last_dj.ends_with(RadioData.T_NO_SONG), "its DJ line says so")
	# freed: MusicDirector forgets it
	r.queue_free()
	await process_frame
	await process_frame
	_check(MusicDirector.radio == null and MusicDirector.roam_slot("night", true) == "roam_night", "freed: the plain roam slots again")
	_check(md.park_target == 0.0 and _no_park_duck(), "freed: no muffle or duck left behind")
	roam.queue_free()
	await process_frame


func _no_park_duck() -> bool:
	return not md.duck_requests.has(BikeRadio.PARK_KEY) or float((md.duck_requests[BikeRadio.PARK_KEY] as Array)[0]) == 0.0


## B1: getting off at a story marker whose cinematic or mission starts in the same call: the park ends at once, with no
## roam_music hand-over, and the park muffle never lands on the cinematic's or the mission's music.
func _b1(roam: Node3D, r: BikeRadio, song: String) -> void:
	roam.set("mounted", true)
	roam.call("roam_music")
	_check(md.slot == song, "B1 setup: the radio's song on the bike (%s)" % md.slot)
	# a cinematic
	r.test_now_ms = 40000
	roam.set("mounted", false)
	roam.call("roam_music")                 # dismount_bike() at the marker
	_check(r.parked(), "B1: getting off parks the radio's song")
	roam.set("cine_player", Node.new())     # the marker's intro cinematic starts in the same call
	md.stop()
	var calls0: int = int(roam.get("music_calls"))
	r.tick()
	_check(not r.parked() and md.park_target == 0.0 and _no_park_duck(), "B1: a cinematic ends the park at once (no muffle, no duck)")
	r.test_now_ms = 40000 + int(BikeRadio.PARK_S * 1000.0) + 3000
	r.tick()
	_check(int(roam.get("music_calls")) == calls0 and md.slot != "roam_day" and md.target_gain == 0.0,
		"B1: no roam_music over the cinematic after 2 s (slot %s, gain %.1f)" % [md.slot, md.target_gain])
	var c0: float = md.filter_cutoff()
	md.park = 1.0
	_check(is_equal_approx(md.filter_cutoff(), c0) and c0 > 2000.0, "B1: a park muffle never filters a stopped bed (the cinematic's song shares MusicBed)")
	md.park = 0.0
	(roam.get("cine_player") as Node).free()
	roam.set("cine_player", null)
	# a mission with its own track
	roam.set("mounted", true)
	roam.call("roam_music")
	r.test_now_ms = 60000
	roam.set("mounted", false)
	roam.call("roam_music")
	_check(r.parked(), "B1: parked again")
	roam.set("mission", true)
	md.play("stage1_race", 0.0)             # the mission's own track
	calls0 = int(roam.get("music_calls"))
	r.tick()
	r.test_now_ms = 60000 + int(BikeRadio.PARK_S * 1000.0) + 3000
	r.tick()
	_check(md.slot == "stage1_race" and int(roam.get("music_calls")) == calls0 and not r.parked(),
		"B1: the mission's track stays, no hand-over (%s)" % md.slot)
	var c1: float = md.filter_cutoff()
	md.park = 1.0
	_check(is_equal_approx(md.filter_cutoff(), c1) and c1 > 2000.0, "B1: a park muffle never filters a mission's track (%.0f Hz)" % md.filter_cutoff())
	md.park = 0.0
	_check(r.slot_for("morning", false) == "" and not r.parked(), "B1: no park starts inside a mission")
	roam.set("mission", false)
	roam.set("mounted", true)
	roam.call("roam_music")
