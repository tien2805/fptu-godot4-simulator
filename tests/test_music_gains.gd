# File: res://tests/test_music_gains.gd
# Headless test of the music levelling (Wave 8 stream sound, spec 15.2): every slot of MusicDirector.all_slots()
# resolves a gain (its own entry or its SLOT_FALLBACK parent's), every shipped gain keeps the measured file at or under
# -14 LUFS and its true peak under -1 dBTP, a user table overrides the shipped one (clamped), the real user file is never
# read headless, the jokes and the canteen trim sit on top (SLOT_DB), the MusicDirector bed plays at the slot's gain,
# the five music players use slot_gain_db, and the default Music level is 0.9.
# Run:  bash tools/gdtest.sh tests/test_music_gains.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const CALL_SITES: Array[String] = ["res://scripts/MusicDirector.gd", "res://scripts/cine/CinePlayer.gd",
	"res://scripts/cine/CineReplay.gd", "res://scripts/story/NightMusic.gd", "res://scripts/story/StoryVideo.gd"]

var fails: Array[String] = []


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_music_gains")
	await process_frame
	CineAudio.gains_file = CineAudio.GAINS_FILE
	CineAudio.gains_user_path = CineAudio.GAINS_USER
	CineAudio.reload_gains()
	_coverage_and_cap()
	_user_file()
	_trims()
	await _bed_level()
	_call_sites()
	var fx: Node = root.get_node_or_null("GameFX")
	_check(fx != null and is_equal_approx(float((fx.get("volumes") as Dictionary)["Music"]), 0.9) if fx else false,
		"the default Music level is 0.9 (a fresh sandbox has no settings file)")
	CineAudio.gains_file = CineAudio.GAINS_FILE
	CineAudio.gains_user_path = CineAudio.GAINS_USER
	CineAudio.reload_gains()
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS test_music_gains")
		quit(0)
	else:
		print("FAILED test_music_gains: %d" % fails.size())
		quit(1)


func _coverage_and_cap() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CineAudio.GAINS_FILE))
	var gains: Dictionary = data["gains"]
	var measured: Dictionary = data["measured"]
	var target: float = float(data["target_lufs"])
	var ceiling: float = float(data["ceiling_dbtp"])
	_check(target == -14.0 and ceiling == -1.0, "the table aims at -14 LUFS under -1 dBTP")
	var missing: PackedStringArray = []
	for s: String in MusicDirector.all_slots():
		if not CineAudio.has_gain(s):
			missing.append(s)
	_check(missing.is_empty(), "every slot of all_slots() resolves a gain (missing: %s)" % ", ".join(missing))
	var bad: PackedStringArray = []
	for s2: String in gains.keys():
		var m: Array = measured.get(s2, [])
		if m.size() < 3:
			bad.append(s2 + " (not measured)")
			continue
		var g: float = float(gains[s2])
		if g > target - float(m[0]) + 0.051 or g > ceiling - float(m[2]) + 0.051:
			bad.append("%s %+.1f (%.1f LUFS, %.1f dBTP)" % [s2, g, float(m[0]), float(m[2])])
		if not is_equal_approx(CineAudio.level_db(s2), g):
			bad.append(s2 + " read back wrong")
	_check(bad.is_empty(), "every gain holds the target and the peak cap: %s" % ", ".join(bad))
	for q: String in ["stage3_classroom", "mission_corridor", "stage5_canteen"]:
		var m2: Array = measured[q]
		_check(float(m2[2]) + float(gains[q]) <= ceiling + 0.051, "%s (quiet, wide range) is capped by its peak (%+.1f dB)" % [q, float(gains[q])])
	_check(is_equal_approx(CineAudio.level_db("cine_d1_choice_cover"), float(gains["cine_d1_choice"])), "a choice tail takes its parent's gain")
	_check(is_equal_approx(CineAudio.level_db("ai_true_end"), float(gains["end_a"])), "ai_true_end takes end_a's gain")
	_check(CineAudio.level_db("no_such_slot") == 0.0 and not CineAudio.has_gain("no_such_slot"), "an unknown slot plays at 0 dB")
	_check(CineAudio.level_db("") == 0.0, "the empty slot is 0 dB")


func _user_file() -> void:
	var p: String = TmpUser.file("music_gains.cfg")
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string("; test\n\n[gains]\n\nroam_day=-5.5\nmy_new_song=1.0\nloud=99.0\ntext=\"oops\"\n")
	f.close()
	CineAudio.gains_user_path = p
	CineAudio.reload_gains()
	_check(is_equal_approx(CineAudio.level_db("roam_day"), -5.5), "the user file overrides the shipped gain (%.1f)" % CineAudio.level_db("roam_day"))
	_check(is_equal_approx(CineAudio.level_db("my_new_song"), 1.0), "the user file adds a slot")
	_check(is_equal_approx(CineAudio.level_db("loud"), CineAudio.GAIN_MAX_DB), "a user value is clamped (%.1f)" % CineAudio.level_db("loud"))
	_check(CineAudio.user_gains == 3, "a non-number is skipped (%d read)" % CineAudio.user_gains)
	_check(CineAudio.level_db("roam_night") != 0.0, "the other shipped gains stay")
	CineAudio.gains_user_path = CineAudio.GAINS_USER
	CineAudio.reload_gains()
	_check(CineAudio.user_gains == 0 and not SaveFile.user_files_ok(), "headless, the real user://music_gains.cfg is never read")


func _trims() -> void:
	for pair: Array in [["meme_coffin_dance", 3.0], ["night_escape", 3.0], ["mission_canteen", -6.0]]:
		var s: String = pair[0]
		_check(is_equal_approx(CineAudio.slot_gain_db(s), CineAudio.level_db(s) + float(pair[1])), "%s: SLOT_DB %+.0f dB on top of the levelling" % [s, float(pair[1])])
	_check(is_equal_approx(CineAudio.slot_gain_db("roam_day"), CineAudio.level_db("roam_day")), "a slot without a trim plays at its gain")


func _bed_level() -> void:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	var d := PackedByteArray()
	d.resize(22050 * 2 * 2)
	w.data = d
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = 44100
	MusicDirector.test_streams = {"roam_night": w}
	var md := MusicDirector.new()
	root.add_child(md)
	await process_frame
	md.process_mode = Node.PROCESS_MODE_DISABLED
	md.set_tension(1.0)
	for i: int in 60:
		md._process(0.1)
	md.play("roam_night", 0.0)
	md._process(0.1)
	var want: float = CineAudio.slot_gain_db("roam_night")
	_check(absf(md.players[md.cur].volume_db - want) < 0.2, "the bed plays roam_night at its gain (%.1f dB, want %.1f)" % [md.players[md.cur].volume_db, want])
	md.free()
	MusicDirector.test_streams = {}


func _call_sites() -> void:
	for path: String in CALL_SITES:
		var src: String = FileAccess.get_file_as_string(path)
		_check(src.contains("slot_gain_db("), "%s applies CineAudio.slot_gain_db" % path.get_file())
