# File: res://scripts/story/TravelZones.gd
# The zones of the story's markers and which of them a save has been to (plan 2026-11-17-w7-travel.md T5): the xe ôm trip
# skip of StoryTravel only goes to a zone the save already knows.
#   be6     home (the BE6 tower: the bed, Anh Duy's corner): always known;
#   campus  the FPTU campus and its gates;
#   canal   the Rạch Hầm bridge, the container yard and the Trà Sữa Lọ shop.
# known(flags, zone, step) is true for home, for a zone the player has been inside in story free roam
# (StoryTravel.note_zone keeps flags["rode_<zone>"] in the story save: the existing flags dictionary, no new save field),
# and for a zone the story itself has already taken this save to: the zones of the markers and return spots of every beat
# before `step` (story_zones). That last rule also covers saves from before the trip skip, with nothing rewritten in the
# save file (loading a save and saving it again gives the same data).
# What the rule means in play (coordinator's decision, fix round of Wave 7): a place the story has taken you to counts,
# and the story reaches each zone first in a stage or a mission, which are rides too: the Day 0 race ends at the campus,
# the Day 2 chase at the bridge. So from Day 0's ride home on, every free ride can be skipped, and "not known yet"
# (StoryTravel.R_NEW) cannot happen in a normal playthrough: it stays as a guard for states the story does not produce (an
# edited save, a later change of the beat order). The game's texts therefore say "nơi đã từng tới".
# Static only and light: it knows StoryMissions and nothing else.
class_name TravelZones
extends RefCounted

const HOME: String = "be6"
## Zone centre (map plane) and radius.
const ZONES: Dictionary = {"be6": [Vector2(3900.0, -415.0), 300.0], "campus": [Vector2(0.0, 30.0), 330.0],
	"canal": [Vector2(2150.0, 160.0), 260.0]}
const CAMPUS_ANCHORS: Array[String] = ["room311", "campus_gate", "chase_start", "west_gate", "corridor", "locker", "bench",
	"canteen", "lobby"]
const FLAG_PREFIX: String = "rode_"

static var _by_step: Dictionary = {}      # step -> {zone: true} (story_zones)


## The zone holding the map point p ("" = none).
static func zone_at(p: Vector2) -> String:
	for z: String in ZONES.keys():
		if p.distance_to(ZONES[z][0]) <= float(ZONES[z][1]):
			return z
	return ""


## The zone of a StoryRoam anchor id ("" = unknown anchor).
static func anchor_zone(id: String) -> String:
	if id.begins_with("be6_") or id == "duy_corner":
		return "be6"
	if id.begins_with("bridge_") or id.begins_with("yard_") or id == "lo_shop":
		return "canal"
	if id in CAMPUS_ANCHORS:
		return "campus"
	return ""


## The zones (other than home) the story has taken the player to before the beat `step`: {zone: true}. A step the
## registry does not know gives none.
static func story_zones(step: String) -> Dictionary:
	if _by_step.has(step):
		return _by_step[step]
	var out: Dictionary = {}
	if StoryMissions.BEATS.has(step):
		for id: String in StoryMissions.BEATS.keys():
			if id == step:
				break
			var b: Dictionary = StoryMissions.BEATS[id]
			for key: String in ["anchor", "return"]:
				var z: String = anchor_zone(String(b.get(key, "")))
				if z != "" and z != HOME:
					out[z] = true
	_by_step[step] = out
	return out


## true when the save (its flags, its current step) has been to `zone`.
static func known(flags: Dictionary, zone: String, step: String = "") -> bool:
	if zone == "":
		return false
	return zone == HOME or bool(flags.get(FLAG_PREFIX + zone, false)) or story_zones(step).has(zone)
