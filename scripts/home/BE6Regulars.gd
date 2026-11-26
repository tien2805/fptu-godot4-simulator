# File: res://scripts/home/BE6Regulars.gd
# The BE6 regulars (Wave 10 stream home, spec 13.1): chú Tám the guard, cô Ổ Bự (bánh mì), cô Sáu Hóng (trà đá), the lift
# repairman and a jogger, each with a day and a night post, an idle loop (a base clip plus a one-shot now and then) and one
# line in a bubble when the player walks up (SAY_R). BE6Home ticks it at 4 Hz; only the jogger moves every frame.
#   - Posts are in the door frame (r along BE6Site.right(), f along fwd()): outside every baked cinematic stage box and
#     keep-clear circle, 3 m or more from the stalls (sound2's speaker and stools), on the forecourt floor (y 0).
#   - Built lazily, one per tick, once the player is within BUILD_R (a character build is tens of ms).
#   - Hidden and not processed during a cinematic (roam.cine_player), a story mission, or beyond SHOW_R.
#   - Preset ids are the street stream's contract (CharacterBuilder falls back to casual until they exist).
# No autoload identifiers (compiled before the autoloads in tests).
class_name BE6Regulars
extends Node3D

const SAY_R: float = 4.0
const SAY_S: float = 3.0
const SAY_COOLDOWN_S: float = 30.0
const BUILD_R: float = 110.0
const SHOW_R: float = 90.0
const JOG_SPEED: float = 2.4
## The jogger's loop: a rounded rectangle round the playground pad, PAD_MARGIN outside it, CORNER_R corners.
const PAD_MARGIN: float = 1.3
const CORNER_R: float = 1.8
## id -> preset, female, name, line, day post, night post. A post: [r, f, face_r, face_f, base clip, one-shots].
const REGULARS: Array[Dictionary] = [
	{"id": "chu_tam", "preset": "chu_bung_bia", "female": false, "name": "Chú Tám", "line": "Xe dắt bộ nha con", "seed": 6101,
		"day": [-9.0, 8.8, -9.0, 14.0, "", ["nod"]], "night": [-9.6, 9.6, -7.0, 12.0, "sleepy", ["nod"]]},
	{"id": "co_o_bu", "preset": "co_do_bo", "female": true, "name": "Cô Ổ Bự", "line": "Ổ bự không con?", "seed": 6117,
		"day": [12.4, 12.2, 8.9, 13.6, "", ["wave", "nod"]], "night": [12.0, 11.0, 8.9, 13.6, "phone_stand", ["nod"]]},
	{"id": "co_sau_hong", "preset": "co_do_bo", "female": true, "name": "Cô Sáu Hóng", "line": "Nghe gì chưa?", "seed": 6133,
		"day": [-9.6, 12.2, -9.0, 8.8, "phone_stand", ["nod", "facepalm"]], "night": [-9.2, 11.6, -9.6, 9.6, "", ["nod", "facepalm"]]},
	{"id": "tho_thang", "preset": "cong_nhan", "female": false, "name": "Chú thợ thang", "line": "Mai có thang.", "seed": 6149,
		"day": [15.4, 3.4, 13.4, 2.8, "slump", ["facepalm"]], "night": [15.6, 4.6, 10.0, 8.0, "sleepy", ["nod"]]},
	{"id": "jogger", "preset": "chay_bo", "female": false, "name": "Anh chạy bộ", "line": "Vòng thứ 40 rồi.", "seed": 6163,
		"day": [], "night": []},
]

var roam: Node3D = null
var people: Dictionary = {}          # id -> root Node3D (a child "Model")
var night: bool = false
var shown: bool = true
var said: Dictionary = {}            # id -> seconds left of the cooldown
var bubble: Label3D = null
var speaker: String = ""             # id of the regular whose bubble shows
var build_ms: Dictionary = {}        # id -> ms of its character build
var jog_s: float = 0.0               # arc length along the loop
var _bubble_left: float = 0.0
var _fidget: Dictionary = {}         # id -> seconds to the next one-shot
var _clock: float = 0.0


static func entry(id: String) -> Dictionary:
	for e: Dictionary in REGULARS:
		if String(e["id"]) == id:
			return e
	return {}


static func ids() -> PackedStringArray:
	var out := PackedStringArray()
	for e: Dictionary in REGULARS:
		out.append(String(e["id"]))
	return out


static func _site(r: float, f: float) -> Vector3:
	return BE6Site.door() + BE6Site.right() * r + BE6Site.fwd() * f


## World point of a regular's post (the jogger's loop start), y 0.
static func post(id: String, at_night: bool) -> Vector3:
	var e: Dictionary = entry(id)
	var p: Array = e.get("night" if at_night else "day", [])
	if p.is_empty():
		return jog_point(0.0)
	return _site(float(p[0]), float(p[1]))


static func face_point(id: String, at_night: bool) -> Vector3:
	var p: Array = entry(id).get("night" if at_night else "day", [])
	if p.is_empty():
		return jog_point(1.0)
	return _site(float(p[2]), float(p[3]))


## The jogger's loop: half extents in the pad frame (x along right, y along fwd).
static func jog_half() -> Vector2:
	return BE6Site.PLAYGROUND_SIZE * 0.5 + Vector2(PAD_MARGIN, PAD_MARGIN)


static func jog_length() -> float:
	var h: Vector2 = jog_half()
	return 4.0 * (h.x - CORNER_R) + 4.0 * (h.y - CORNER_R) + TAU * CORNER_R


## The point at arc length s (wraps) along the loop, anticlockwise seen from above, y 0.
static func jog_point(s: float) -> Vector3:
	var h: Vector2 = jog_half()
	var a: float = 2.0 * (h.x - CORNER_R)      # straight along right
	var b: float = 2.0 * (h.y - CORNER_R)      # straight along fwd
	var q: float = PI * 0.5 * CORNER_R          # one corner
	s = fposmod(s, jog_length())
	var p := Vector2.ZERO
	# legs: bottom (f -h.y, +r), corner, right side (+f), corner, top (-r), corner, left side (-f), corner
	var legs: Array = [[a, Vector2(-h.x + CORNER_R, -h.y), Vector2(1, 0)], [q, Vector2(h.x - CORNER_R, -h.y + CORNER_R), -PI * 0.5],
		[b, Vector2(h.x, -h.y + CORNER_R), Vector2(0, 1)], [q, Vector2(h.x - CORNER_R, h.y - CORNER_R), 0.0],
		[a, Vector2(h.x - CORNER_R, h.y), Vector2(-1, 0)], [q, Vector2(-h.x + CORNER_R, h.y - CORNER_R), PI * 0.5],
		[b, Vector2(-h.x, h.y - CORNER_R), Vector2(0, -1)], [q, Vector2(-h.x + CORNER_R, -h.y + CORNER_R), PI]]
	for leg: Array in legs:
		var ln: float = float(leg[0])
		if s <= ln:
			if leg[2] is Vector2:
				p = (leg[1] as Vector2) + (leg[2] as Vector2) * s
			else:
				var ang: float = float(leg[2]) + s / CORNER_R
				p = (leg[1] as Vector2) + Vector2(cos(ang), sin(ang)) * CORNER_R
			break
		s -= ln
	var c: Vector3 = BE6Site.playground()
	return Vector3(c.x, 0.0, c.z) + BE6Site.right() * p.x + BE6Site.fwd() * p.y


func setup(r: Node3D) -> void:
	roam = r
	name = "BE6Regulars"
	bubble = Label3D.new()
	bubble.name = "RegularBubble"
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.fixed_size = true
	bubble.pixel_size = 0.0011
	bubble.font_size = 40
	bubble.outline_size = 12
	bubble.modulate = Color("#FFFFFF")
	bubble.outline_modulate = Color(0.08, 0.04, 0.12, 0.95)
	bubble.no_depth_test = true
	bubble.top_level = true
	bubble.visible = false
	add_child(bubble)


func _player_pos() -> Vector3:
	if roam == null:
		return Vector3(1e9, 0.0, 1e9)
	if roam.has_method("roam_position"):
		return roam.call("roam_position")
	var pl: Node3D = roam.get("player")
	return pl.global_position if pl != null else Vector3(1e9, 0.0, 1e9)


func _blocked() -> bool:
	if roam == null:
		return true
	if roam.get("cine_player") != null:
		return true
	if roam.has_method("story_mission_active") and bool(roam.call("story_mission_active")):
		return true
	return false


## Builds every regular now (tests, shots); the game builds one per tick near BE6.
func build_all() -> void:
	for id: String in ids():
		if not people.has(id):
			_build_one(id)
	_place_all()


func _build_one(id: String) -> void:
	var e: Dictionary = entry(id)
	var t0: int = Time.get_ticks_usec()
	var root := Node3D.new()
	root.name = "Regular_" + id
	var model: Node3D = CharacterBuilder.build({"preset": e["preset"], "female": e["female"], "seed": e["seed"], "name": "Model"})
	model.name = "Model"
	root.add_child(model)
	add_child(root)
	people[id] = root
	said[id] = 0.0
	_fidget[id] = 6.0 + float(int(e["seed"]) % 7)
	build_ms[id] = float(Time.get_ticks_usec() - t0) / 1000.0
	_place(id)


func _place_all() -> void:
	for id: String in people.keys():
		_place(id)


func _place(id: String) -> void:
	var root: Node3D = people.get(id)
	if root == null:
		return
	var model: Node3D = root.get_node_or_null("Model") as Node3D
	if id == "jogger":
		root.global_position = jog_point(jog_s)
		_face(root, jog_point(jog_s + 1.0))
		if model:
			CharacterBuilder.set_speed(model, JOG_SPEED)
		return
	root.global_position = post(id, night)
	_face(root, face_point(id, night))
	var p: Array = entry(id)["night" if night else "day"]
	if model:
		CharacterBuilder.set_speed(model, 0.0)
		CharacterBuilder.set_base_clip(model, String(p[4]))


func _face(root: Node3D, to: Vector3) -> void:
	var m: Node3D = root.get_node_or_null("Model") as Node3D
	var d := Vector3(to.x - root.global_position.x, 0.0, to.z - root.global_position.z)
	if m and d.length_squared() > 1e-4:
		m.rotation.y = atan2(-d.x, -d.z)


func _set_shown(on: bool) -> void:
	if on == shown:
		return
	shown = on
	for id: String in people.keys():
		var root: Node3D = people[id]
		root.visible = on
		root.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if not on:
		bubble.visible = false
		speaker = ""


## BE6Home's 4 Hz tick.
func tick(dt: float) -> void:
	_clock += dt
	var pp: Vector3 = _player_pos()
	var near_d: float = Vector2(pp.x, pp.z).distance_to(Vector2(BE6Site.door().x, BE6Site.door().z))
	# lazy build: one regular per tick once the player is near
	if people.size() < REGULARS.size() and near_d < BUILD_R:
		for id: String in ids():
			if not people.has(id):
				_build_one(id)
				break
	var want_shown: bool = near_d < SHOW_R and not _blocked()
	_set_shown(want_shown)
	if not shown:
		return
	var n_now: bool = roam != null and String(roam.get("tod_preset")) == "night"
	if n_now != night:
		night = n_now
		_place_all()
	for id: String in people.keys():
		said[id] = maxf(0.0, float(said[id]) - dt)
		if id == "jogger":
			continue
		_fidget[id] = float(_fidget[id]) - dt
		if float(_fidget[id]) <= 0.0:
			var p: Array = entry(id)["night" if night else "day"]
			var shots: Array = p[5]
			var m: Node3D = (people[id] as Node3D).get_node_or_null("Model") as Node3D
			if m and not shots.is_empty():
				var clip: String = String(shots[int(_clock * 3.0) % shots.size()])
				CharacterBuilder.play(m, clip, 1.6 if clip == "wave" else -1.0)
			_fidget[id] = 9.0 + fmod(_clock * 1.7, 7.0)
	# the line: the nearest regular within SAY_R, off cooldown
	if _bubble_left > 0.0:
		_bubble_left -= dt
		if _bubble_left <= 0.0:
			bubble.visible = false
			speaker = ""
	if speaker == "":
		var best: String = ""
		var best_d: float = SAY_R
		for id2: String in people.keys():
			var d: float = (people[id2] as Node3D).global_position.distance_to(pp)
			if d < best_d and float(said[id2]) <= 0.0:
				best = id2
				best_d = d
		if best != "":
			say(best)
	_follow_bubble()


## Shows a regular's line over its head (SAY_S seconds, then SAY_COOLDOWN_S before it speaks again).
func say(id: String) -> void:
	var e: Dictionary = entry(id)
	if e.is_empty() or not people.has(id):
		return
	speaker = id
	said[id] = SAY_COOLDOWN_S
	_bubble_left = SAY_S
	bubble.text = "%s: %s" % [e["name"], e["line"]]
	bubble.visible = true
	_follow_bubble()


func _follow_bubble() -> void:
	if speaker != "" and people.has(speaker):
		bubble.global_position = (people[speaker] as Node3D).global_position + Vector3(0.0, 2.25, 0.0)


func _process(delta: float) -> void:
	if not shown or not people.has("jogger"):
		return
	jog_s += JOG_SPEED * delta
	if jog_s > jog_length():
		jog_s -= jog_length()
	_place("jogger")
	if speaker == "jogger":
		_follow_bubble()
