# File: res://scripts/audio/RadioData.gd
# The bike radio's stations (Wave 10 stream sound2, spec 2026-11-17-waves-8-9-master-design.md 15.6). Only the owner's
# own tracks: every station is a list of existing music slots grouped by mood (from docs/NHAC_CAN_TAI.md and
# docs/dev/MUSIC_CUTS.md), plus the owner's optional folder user://music/radio/<station id>/ (any .ogg / .mp3, always
# on the air). Nothing is synthesized and nothing is downloaded: a song without a file is skipped, a station without a
# playable song is static and the DJ line only.
# Unlock: a song joins the radio once the story day it plays in has been finished (the next day's first beat reached in
# StoryChapters' unlock file; Day 7 = an ending reached), so the radio never spoils a mission's first hearing. Day -1 =
# on the air from the start (the menu and roam tracks, the free-roam drift race). A station shows once one of its songs
# is unlocked (its folder counts).
# Pure statics: the unlock state comes in as arguments (beats reached, endings), stations() / tracks() read the files
# through CineAudio (tests point CineAudio.test_music_dir at a temp folder).
class_name RadioData
extends RefCounted

## [slot, story day it belongs to (-1 = always)].
const STATIONS: Array[Dictionary] = [
	{"id": "song_xua", "name": "Sóng Xưa FM", "dj": [
		"Bạn đang nghe Sóng Xưa FM: nhạc cũ hơn cả đề thi năm ngoái.",
		"Sóng Xưa FM: băng cát-xét ở đây chưa bao giờ bị rối.",
		"Sóng Xưa FM: bài này ông bà mình từng nhảy trong đám cưới."],
		"tracks": [["cine_d0_midnight", 0], ["cine_d0_exam", 0], ["cine_d0_brief", 0], ["cine_d0_wake", 0],
			["cine_d1", 1], ["mission_stakeout", 1], ["seg_d1_chase", 1], ["cine_d2", 2], ["mission_gunfight", 3],
			["boss_d3", 3], ["cine_d3", 3], ["cine_d4_intro", 4], ["mission_canteen", 4], ["mission_fire_hack", 5],
			["cine_d6_intro", 6], ["end_d", 7], ["end_c", 7], ["end_b", 7], ["end_f", 7]]},
	{"id": "toc_do", "name": "Tốc Độ FM", "dj": [
		"Tốc Độ FM: đội mũ bảo hiểm vào, nhạc này không có phanh.",
		"Tốc Độ FM: nhạc chạy nhanh hơn cả deadline đồ án.",
		"Bạn đang nghe Tốc Độ FM: đèn đỏ vẫn là đèn đỏ nha."],
		"tracks": [["side_drift", -1], ["stage1_race", 0], ["seg_d0_race", 0], ["mission_chase", 1],
			["mission_bike_chase", 2], ["seg_d2_chase", 2], ["mission_bike_chase_b", 2], ["boss_d2", 2],
			["mission_gunfight_d5", 5], ["seg_d5_gunfight", 5], ["seg_d5_hack", 5], ["mission_boat", 6],
			["mission_tower", 7], ["seg_d7_floors", 7]]},
	{"id": "dem_tim", "name": "Đêm Tím FM", "dj": [
		"Đêm Tím FM: nhạc cho người chạy xe một mình lúc nửa đêm.",
		"Đêm Tím FM: đèn đường tím, lòng cũng tím.",
		"Bạn đang nghe Đêm Tím FM: tắt đèn xe thì bị phạt, tắt nhạc thì tiếc."],
		"tracks": [["menu", -1], ["roam_night", -1], ["roam_day", -1], ["night_escape", 1], ["stage6_capstone", 1],
			["cine_d3_intro", 3], ["mission_basement", 5], ["cine_d5_intro", 5], ["mission_typing", 5],
			["cine_d5_monitors", 5], ["cine_d7_monologue", 7]]},
]
const RADIO_DIR: String = "radio/"
const LAST_DAY: int = 7
## The DJ's line when the station has no song on this machine (it plays static only).
const T_NO_SONG: String = "(Đài này chưa có bài nào trong máy, chỉ có tiếng rè.)"
const T_OFF: String = "Radio: tắt"


static func station(id: String) -> Dictionary:
	for s: Dictionary in STATIONS:
		if String(s["id"]) == id:
			return s
	return {}


## true when the story day `day` is finished: -1 always; 0..6 when the next day's first beat was reached; 7 when an ending
## was reached.
static func day_done(day: int, beats: Array, endings: Array) -> bool:
	if day < 0:
		return true
	if day >= LAST_DAY:
		return not endings.is_empty()
	return beats.has("d%d_start" % (day + 1))


## The owner's own radio folder of a station: "radio/<id>/<file name>" slots (the file's base name), sorted.
static func folder_tracks(id: String) -> Array[String]:
	var out: Array[String] = []
	var dir: String = CineAudio._music_dir() + RADIO_DIR + id + "/"
	var d: DirAccess = DirAccess.open(dir)
	if d == null:
		return out
	for f: String in d.get_files():
		var ext: String = f.get_extension().to_lower()
		if ext == "ogg" or ext == "mp3":
			var slot: String = RADIO_DIR + id + "/" + f.get_basename()
			if not out.has(slot):
				out.append(slot)
	out.sort()
	return out


## The unlocked songs of a station in order (the folder's after the story's), whether a file exists or not.
static func unlocked(id: String, beats: Array, endings: Array) -> Array[String]:
	var out: Array[String] = []
	for row: Array in station(id).get("tracks", []):
		if day_done(int(row[1]), beats, endings):
			out.append(String(row[0]))
	for f: String in folder_tracks(id):
		out.append(f)
	return out


## The unlocked songs that have a file to play (or a test stream).
static func playable(id: String, beats: Array, endings: Array) -> Array[String]:
	var out: Array[String] = []
	for s: String in unlocked(id, beats, endings):
		if has_file(s):
			out.append(s)
	return out


static func has_file(slot: String) -> bool:
	return MusicDirector.test_streams.has(slot) or CineAudio.music_file(slot) != ""


## The stations on the air: those with at least one unlocked song (STATIONS order).
static func stations(beats: Array, endings: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: Dictionary in STATIONS:
		if not unlocked(String(s["id"]), beats, endings).is_empty():
			out.append(s)
	return out


## Every slot named by a station (tests: each must be a known music slot).
static func all_slots() -> Array[String]:
	var out: Array[String] = []
	for s: Dictionary in STATIONS:
		for row: Array in s["tracks"]:
			out.append(String(row[0]))
	return out
