# File: res://tests/support/ally_director.gd
# A stand-in story director for tests/test_story_allies.gd (Wave 9 stream allies): the members StoryAllies, StoryPhone and
# PhoneChat read (active, day, step, choices, flags, texts, beat(), add_text, fmt, unread_count, mark_read, save_game)
# plus stream week's contract (spec 5.3, 5.4): `week` and use_slot(kind, id, info), end_free_beat(). Not a subclass of
# StoryDirector on purpose: once stream week adds `week` and use_slot there, a subclass would define them twice.
extends Node

signal step_changed(step: String)
signal text_received(msg: Dictionary)

var active: bool = true
var day: int = 1
var step: String = "d1_morning"
var choices: Dictionary = {"phuc": "", "zaman_offer": "", "bribe": ""}
var flags: Dictionary = {}
var texts: Array[Dictionary] = []
var objective: String = ""
var evidence: Array[String] = []
var week: Dictionary = {"slots": {}, "classes": [], "hangouts": [], "retake": false, "revive_day": -1}
## true: beat() is the day's free slot (kind "free").
var free_beat: bool = false
var ended: int = 0
var saves: int = 0
var slot_calls: Array = []


func beat() -> Dictionary:
	if free_beat:
		return {"id": "d%d_free" % day, "kind": "free", "day": day, "title": "Ban ngày tự do"}
	return {"id": step, "kind": "mission", "day": day, "title": "Nhiệm vụ"}


func enter_free(d: int) -> void:
	day = d
	free_beat = true
	step = "d%d_free" % d
	step_changed.emit(step)


func use_slot(kind: String, id: String, info: Dictionary = {}) -> bool:
	slot_calls.append([kind, id, info])
	var slots: Dictionary = week["slots"]
	if String(slots.get(day, "")) != "":
		return false
	slots[day] = "%s:%s" % [kind, id]
	if kind == "ally" and not (week["hangouts"] as Array).has(id):
		(week["hangouts"] as Array).append(id)
	return true


func end_free_beat() -> void:
	ended += 1
	free_beat = false


func fmt(text: String) -> String:
	return text.replace("{name}", "Thảo Vy")


func add_text(from: String, text: String) -> void:
	var msg: Dictionary = {"from": from, "text": fmt(text), "day": day, "read": false}
	texts.append(msg)
	text_received.emit(msg)


func unread_count(from: String = "") -> int:
	var n: int = 0
	for m: Dictionary in texts:
		if not bool(m["read"]) and (from == "" or String(m["from"]) == from):
			n += 1
	return n


func mark_read(from: String = "") -> void:
	for m: Dictionary in texts:
		if from == "" or String(m["from"]) == from:
			m["read"] = true


func save_game(_path: String = "") -> bool:
	saves += 1
	return true


func day_chip_text() -> String:
	return "NGÀY %d" % day


func days_left() -> int:
	return 8 - day


func has_evidence(_id: String) -> bool:
	return false
