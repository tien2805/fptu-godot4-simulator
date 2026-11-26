# File: res://scripts/home/BE6Regulars.gd
# The BE6 regulars (Wave 10 stream home, spec 13.1): chú Tám the guard, cô Ổ Bự (bánh mì), cô Sáu Hóng (trà đá), the lift
# repairman and a jogger, each with a day and a night post, an idle loop (a base clip plus a one-shot now and then) and one
# line in a bubble when the player walks up (SAY_R). BE6Home ticks it at 4 Hz (tick); the jogger's walk is the only
# per-frame work: one lerp along a loop precomputed in setup (no allocation, no node lookup, the model cached).
#   - chú Tám and the repairman: posts in the door frame (r along BE6Site.right(), f along fwd()), outside every baked
#     cinematic stage box and keep-clear circle, on the forecourt floor.
#   - The two stall ladies stand at their REAL carts: ShopHost.place_all(roam) (cached, ShopHost attaches first) gives the
#     cart's pos and front; each lady stands CART_SPOTS behind or beside her own counter (1.5 m or more from the cart,
#     outside its Interact radius ShopHost.USE_M round the front), facing the customers. Without ShopHost (or no free
#     spot) she falls back to her BE6Site post.
#   - Built in setup when the player is within BUILD_R (attach runs under the loading card); otherwise one per tick once
#     he comes within BUILD_R, never while _blocked(), with a PerfOverlay mark.
#   - Hidden and not processed during a story mission or beyond SHOW_R (tick), and during a cinematic: the cinematic
#     pauses the tree, BE6Home's tick runs on (PROCESS_MODE_ALWAYS) and only calls hide_all() while paused.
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
## The jogger's loop: a rounded rectangle round the playground pad, PAD_MARGIN outside it, CORNER_R corners, sampled
## into JOG_SAMPLES points once.
const PAD_MARGIN: float = 1.3
const CORNER_R: float = 1.8
const JOG_SAMPLES: int = 96
## A stall lady's spot in her cart's frame: [metres along the cart's front direction (minus = behind the counter),
## metres to its side]. The first free one is her day post, the next free one her night post.
const CART_SPOTS: Array[Vector2] = [Vector2(-1.35, 0.75), Vector2(-1.35, -0.75), Vector2(-0.5, 1.7), Vector2(-0.5, -1.7)]
## id -> preset, female, name, line, day post, night post (a fallback for the stall ladies), "cart" (ShopData place id).
## A post: [r, f, face_r, face_f, base clip, one-shots].
const REGULARS: Array[Dictionary] = [
	{"id": "chu_tam", "preset": "chu_bung_bia", "female": false, "name": "Chú Tám", "line": "Xe dắt bộ nha con", "seed": 6101,
		"day": [-9.0, 8.8, -9.0, 14.0, "", ["nod"]], "night": [-9.6, 9.6, -7.0, 12.0, "sleepy", ["nod"]]},
	{"id": "co_o_bu", "preset": "co_do_bo", "female": true, "name": "Cô Ổ Bự", "line": "Ổ bự không con?", "seed": 6117, "cart": "banh_mi",
		"day": [12.4, 12.2, 8.9, 13.6, "", ["wave", "nod"]], "night": [12.0, 11.0, 8.9, 13.6, "phone_stand", ["nod"]]},
	{"id": "co_sau_hong", "preset": "co_do_bo", "female": true, "name": "Cô Sáu Hóng", "line": "Nghe gì chưa?", "seed": 6133, "cart": "tra_da",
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
var posts: Dictionary = {}           # id -> [day [pos, face], night [pos, face]] (world, resolved in setup)
var carts: Dictionary = {}           # id -> the ShopHost spot of her cart ({"pos", "yaw", "front"}), stall ladies only
var jog_s: float = 0.0               # arc length along the loop
var _jog_pts := PackedVector3Array() # JOG_SAMPLES + 1 points (the last = the first)
var _jog_yaw := PackedFloat32Array() # the model's yaw along each segment
var _jog_seg: float = 1.0
var _jog_len: float = 1.0
var _jog_root: Node3D = null
var _jog_model: Node3D = null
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


## The fallback (door-frame) post of a regular, y 0; the jogger's loop start.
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


## The point at arc length s (wraps) along the loop, anticlockwise seen from above, y 0. Not for per-frame use
## (setup samples it once).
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


## A stall lady's free spots round her cart (CART_SPOTS order), world, on the cart's floor. [] = none free.
static func cart_spots(cart: Dictionary, r: Node) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var pos: Vector3 = cart["pos"]
	var fr: Vector3 = (cart["front"] as Vector3) - pos
	fr.y = 0.0
	if fr.length_squared() < 1e-4:
		return out
	fr = fr.normalized()
	var rt := Vector3(-fr.z, 0.0, fr.x)
	for o: Vector2 in CART_SPOTS:
		var q: Vector3 = pos + fr * o.x + rt * o.y
		var s: Variant = r.call("free_spot_at", Vector3(q.x, 0.0, q.z), 0.0) if r != null and r.has_method("free_spot_at") else null
		if s is Vector3 and absf((s as Vector3).y - pos.y) < 0.3:
			out.append(Vector3(q.x, (s as Vector3).y, q.z))
	return out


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
	_resolve_posts()
	_build_loop()
	var pp: Vector3 = _player_pos()
	if _door_dist(pp) < BUILD_R:
		build_all()   # under the loading card: no hitch in play


func _door_dist(pp: Vector3) -> float:
	return Vector2(pp.x, pp.z).distance_to(Vector2(BE6Site.door().x, BE6Site.door().z))


func _resolve_posts() -> void:
	var placed: Dictionary = ShopHost.place_all(roam) if roam != null and roam.has_method("free_spot_at") else {}
	for id: String in ids():
		var day: Array = [post(id, false), face_point(id, false)]
		var nt: Array = [post(id, true), face_point(id, true)]
		var cid: String = String(entry(id).get("cart", ""))
		if cid != "" and placed.has(cid):
			var cart: Dictionary = placed[cid]
			var free: Array[Vector3] = cart_spots(cart, roam)
			if not free.is_empty():
				carts[id] = cart
				day = [free[0], cart["front"]]
				nt = [free[1 if free.size() > 1 else 0], cart["front"]]
		posts[id] = [day, nt]


## A regular's post now (world).
func post_of(id: String, at_night: bool) -> Vector3:
	return (posts[id][1 if at_night else 0] as Array)[0] if posts.has(id) else post(id, at_night)


func _build_loop() -> void:
	_jog_len = jog_length()
	_jog_seg = _jog_len / float(JOG_SAMPLES)
	_jog_pts.resize(JOG_SAMPLES + 1)
	_jog_yaw.resize(JOG_SAMPLES)
	for i: int in JOG_SAMPLES + 1:
		_jog_pts[i] = jog_point(_jog_seg * float(i % JOG_SAMPLES))
	for k: int in JOG_SAMPLES:
		var d: Vector3 = _jog_pts[k + 1] - _jog_pts[k]
		_jog_yaw[k] = atan2(-d.x, -d.z)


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


## Builds every regular now (setup near BE6, tests, shots).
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
	root.visible = shown
	root.process_mode = Node.PROCESS_MODE_INHERIT if shown else Node.PROCESS_MODE_DISABLED
	people[id] = root
	said[id] = 0.0
	_fidget[id] = 6.0 + float(int(e["seed"]) % 7)
	if id == "jogger":
		_jog_root = root
		_jog_model = model
		CharacterBuilder.set_speed(model, JOG_SPEED)
	build_ms[id] = float(Time.get_ticks_usec() - t0) / 1000.0
	_place(id)


func _place_all() -> void:
	for id: String in people.keys():
		_place(id)


func _place(id: String) -> void:
	var root: Node3D = people.get(id)
	if root == null:
		return
	if id == "jogger":
		_jog_step(0.0)
		return
	var model: Node3D = root.get_node_or_null("Model") as Node3D
	var pa: Array = posts[id][1 if night else 0] if posts.has(id) else [post(id, night), face_point(id, night)]
	root.global_position = pa[0]
	_face(root, pa[1])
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
		_bubble_left = 0.0


## Called by BE6Home's tick while the tree is paused (a cinematic, the pause menu): hide, nothing else.
func hide_all() -> void:
	_set_shown(false)


## BE6Home's 4 Hz tick (unpaused).
func tick(dt: float) -> void:
	_clock += dt
	var pp: Vector3 = _player_pos()
	var near_d: float = _door_dist(pp)
	var blocked: bool = _blocked()
	# lazy build (the player came from far away): one regular per tick, never in a mission or a cinematic
	if people.size() < REGULARS.size() and near_d < BUILD_R and not blocked:
		for id: String in ids():
			if not people.has(id):
				PerfOverlay.mark("BE6: người quen " + id)
				_build_one(id)
				break
	_set_shown(near_d < SHOW_R and not blocked)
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


## The jogger's walk: one lerp between two precomputed loop points, the model's yaw from the table.
func _jog_step(delta: float) -> void:
	jog_s += JOG_SPEED * delta
	if jog_s >= _jog_len:
		jog_s -= _jog_len
	var t: float = jog_s / _jog_seg
	var i: int = mini(int(t), JOG_SAMPLES - 1)
	_jog_root.global_position = _jog_pts[i].lerp(_jog_pts[i + 1], t - float(i))
	_jog_model.rotation.y = _jog_yaw[i]


func _process(delta: float) -> void:
	if not shown or _jog_root == null:
		return
	_jog_step(delta)
	if speaker == "jogger":
		bubble.global_position = _jog_root.global_position + Vector3(0.0, 2.25, 0.0)
