# File: res://tools/shots/shot_ops.gd
# The staging library of the screenshot tool (tools/shots/shoot.gd): opens a session (a real game scene in a known
# state), runs the "steps" of a shot (op_<name> methods), places the camera and hides / shows the HUD.
# Everything here drives the game the way the tests and the old preview scripts do (FreeRoam.set_time_of_day,
# ThirdPersonController.teleport, StoryDirector._enter + StoryRoam.start_marker, CinePlayer.step, ...).
extends RefCounted

const DT: float = 1.0 / 60.0
const PROTAGONIST: Dictionary = {"female": false, "name": "Tiến", "variant": 1, "hair_style": "short", "hair_color": 0, "skin": 1}

var t                                 # the runner (shoot.gd), untyped: its fields are read dynamically
var kind: String = ""
var roam: Node3D = null               # FreeRoam of a roam / story / cine session
var sr: Node = null                   # StoryRoam
var hidden: Array = []                # CanvasLayers this tool hid for a HUD-off shot
var gas: bool = false
var keep: Dictionary = {}             # values an op wants held every frame until the capture ("hold")
var cur_tod: String = ""
var track: Dictionary = {}            # {"node", "off", "h"}: the tool camera follows a node until the capture
var extras: Array = []                # nodes this tool added to the scene (cast line-ups)
var held: Array[String] = []          # input actions an op holds down
var prev_cam: Camera3D = null         # the game camera a "free" shot took the view from


# ---------------------------------------------------------------------------------------------------------------
# Sessions
# ---------------------------------------------------------------------------------------------------------------
func open_session(s: Dictionary) -> bool:
	kind = String(s.get("scene", "roam"))
	keep.clear()
	cur_tod = ""
	t.sd.call("reset_state")
	t.sm.set("story_context", {})
	t.sm.set("roam_spawn", null)
	t.sm.set("wallet", 1250)          # a sample wallet for the HUD, in memory only
	match kind:
		"roam":
			return await _open_roam(s, false)
		"story":
			return await _open_roam(s, true)
		"file", "stage":
			if s.has("beat"):   # a study stage launched by the story (StoryDirector.launch_stage_beat sets this context)
				var b: Dictionary = _story_state(s)
				if b.is_empty():
					return false
				t.sm.set("story_context", {"beat": String(s["beat"]), "stage": int(b.get("stage", 0)), "replay": "",
					"name": t.sd.call("display_name"), "opts": t.sd.call("protagonist_opts"), "win_xf": null, "fail_xf": null})
			return await _open_file(String(s["path"]))
		"menu":
			return await _open_menu(s)
		"lair":
			return await _open_lair(s)
		"horror":
			return await _open_horror(s)
	print("  unknown scene kind %s" % kind)
	return false


func close_session() -> void:
	_release_inputs()
	t.sm.call("resume_game")          # a pause menu left open by a failed shot
	var pl: Variant = t.sm.get("pause_layer")
	if pl is CanvasLayer:
		(pl as CanvasLayer).visible = false
	show_hud()
	hidden.clear()
	Engine.time_scale = 1.0
	t.paused = false
	if t.scene and is_instance_valid(t.scene):
		t.scene.queue_free()
	t.scene = null
	t.current_scene = null
	roam = null
	sr = null
	extras.clear()
	track.clear()
	await t.frames(4)
	t.sd.call("reset_state")
	t.sm.set("story_context", {})


func _add_scene(path: String) -> Node:
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return null
	var n: Node = packed.instantiate()
	t.root.add_child(n)
	t.current_scene = n
	t.scene = n
	return n


func _open_file(path: String) -> bool:
	var n: Node = _add_scene(path)
	if n == null:
		return false
	await t.frames(5)
	return true


func _open_roam(s: Dictionary, story: bool) -> bool:
	if story:
		if _story_state(s).is_empty():
			return false
	var packed: PackedScene = load("res://scenes/FreeRoam.tscn") as PackedScene
	roam = packed.instantiate()
	roam.set("crowd_enabled", bool(s.get("crowd", true)))
	t.root.add_child(roam)
	t.current_scene = roam
	t.scene = roam
	if roam.get("md") == null:
		return false
	sr = roam.get("story_roam")
	if sr:
		sr.set("cine_opts", {"manual": true, "music": false})
		sr.set("call_opts", {"manual": true})
		sr.set("mission_opts", {"manual_replay": true, "seed": 9})
	var player: Node = roam.get("player")
	player.set("capture_on_click", false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_roam_places()
	cur_tod = String(roam.get("tod_preset"))
	await t.frames(10)
	return true


## Named places of the open world: a Transform3D whose -Z is the place's facing. Shots refer to them as
## ["name", right, up, forward] (metres in the place's frame).
func _roam_places() -> void:
	var md: MapData = roam.get("md")
	var sp: Transform3D = md.spawn_transform()
	t.places["be6_door"] = sp                       # 6 m outside the BE6 lobby door, facing away from the tower
	var be6: Variant = md.landmark("be6_center")
	t.places["be6"] = Transform3D(sp.basis, Vector3(float(be6[0]), 0.0, float(be6[1])))
	t.places["bridge"] = _facing(Vector3(2133.0, 0.0, 184.0), Vector3(2145.0, 0.0, 150.0))   # Rạch Hầm bridge road
	t.places["lo_shop"] = _facing(Vector3(2122.3, 0.0, 118.5), Vector3(2113.2, 0.0, 110.87))
	var yx := Transform3D(Basis(Vector3.UP, deg_to_rad(LairYard.YAW)), Vector3(LairYard.CENTER.x, 0.0, LairYard.CENTER.y))
	t.places["yard"] = yx
	# Vincom Mega Mall (OSM building 1115566351): the wall point nearest the reference view, facing the mall
	for b: Dictionary in md.buildings("vinhomes"):
		if int(b.get("id", 0)) == 1115566351:
			var poly: PackedVector2Array = MapData.poly(b.get("outer", []))
			var c := Vector2.ZERO
			for q: Vector2 in poly:
				c += q
			c /= float(maxi(1, poly.size()))
			var best: Vector2 = poly[0]
			var best_d: float = INF
			var ref: Vector2 = c + Vector2(125.0, 75.0)
			for i: int in range(poly.size() - 1):
				var p: Vector2 = Geometry2D.get_closest_point_to_segment(ref, poly[i], poly[i + 1])
				if ref.distance_to(p) < best_d:
					best_d = ref.distance_to(p)
					best = p
			var outward: Vector2 = (best - c).normalized()
			var st: Vector2 = best + outward * 26.0
			t.places["vincom"] = _facing(Vector3(st.x, 0.0, st.y), Vector3(c.x, 0.0, c.y))
			# "mall_front": 60 m out from the middle of the longest wall of the mall, facing that wall
			var li: int = 0
			var ll: float = 0.0
			for i: int in range(poly.size() - 1):
				if poly[i].distance_to(poly[i + 1]) > ll:
					ll = poly[i].distance_to(poly[i + 1])
					li = i
			var mid: Vector2 = (poly[li] + poly[li + 1]) * 0.5
			var edge: Vector2 = (poly[li + 1] - poly[li]).normalized()
			var nrm := Vector2(-edge.y, edge.x)
			if nrm.dot(mid - c) < 0.0:
				nrm = -nrm
			var mf: Vector2 = mid + nrm * 60.0
			t.places["mall_front"] = _facing(Vector3(mf.x, 0.0, mf.y), Vector3(mid.x, 0.0, mid.y))
			print("  mall: longest wall %.0f m, centroid %s" % [ll, str(c)])
	# the canal by The Beverly (OSM water 1241266632): the bank point nearest BE6, facing the water
	for w: Dictionary in md.water("vinhomes"):
		if int(w.get("id", 0)) == 1241266632:
			var wp: PackedVector2Array = MapData.poly(w.get("outer", []))
			var wc := Vector2.ZERO
			for q: Vector2 in wp:
				wc += q
			wc /= float(maxi(1, wp.size()))
			var bc := Vector2(float(be6[0]), float(be6[1]))
			var bp: Vector2 = wp[0]
			var bd: float = INF
			for i: int in range(wp.size() - 1):
				var p2: Vector2 = Geometry2D.get_closest_point_to_segment(bc, wp[i], wp[i + 1])
				if bc.distance_to(p2) < bd:
					bd = bc.distance_to(p2)
					bp = p2
			var out2: Vector2 = (bp - wc).normalized()
			var st2: Vector2 = bp + out2 * 7.0
			t.places["canal"] = _facing(Vector3(st2.x, 0.0, st2.y), Vector3(wc.x, 0.0, wc.y))
	# campus places (campus-plot local u, v): the facing is +v (from the D1 road into the campus) unless noted
	var cxf: Transform3D = roam.get("campus_xf")
	var gate: Vector3 = FPTUCampusBuilder.main_gate_local()
	var ring: Rect2 = FPTUCampusBuilder.ring_courtyard_rect()
	var court := Vector3(ring.get_center().x, 0.0, ring.get_center().y)
	t.places["gate"] = _facing(cxf * gate, cxf * (gate + Vector3(0.0, 0.0, 10.0)))
	t.places["court"] = _facing(cxf * court, cxf * (court + Vector3(0.0, 0.0, 10.0)))
	t.places["canteen"] = _facing(cxf * FPTUCampusBuilder.canteen_center(), cxf * court)
	t.places["back_gate"] = _facing(cxf * FPTUCampusBuilder.back_gate_local(), cxf * court)
	t.places["pitch"] = _facing(cxf * FPTUCampusBuilder.pitch_center_local(), cxf * court)
	t.places["atrium"] = _facing(cxf * FPTUCampusBuilder.atrium_door_local(), cxf * court)
	var pk: Variant = md.landmark("campus_parking_center")
	t.places["parking"] = _facing(Vector3(float(pk[0]), 0.0, float(pk[1])), cxf * court)
	t.places["corridor"] = _facing(Vector3(-7.34, 0.0, 7.06), cxf * court)
	var r311: Vector3 = FPTUCampusBuilder.room311_center()
	t.places["room311"] = _facing(cxf * r311, cxf * (r311 + Vector3(0.0, 0.0, 10.0)))
	var lab: Vector3 = FPTUCampusBuilder.lab402_room_center()
	t.places["lab402"] = _facing(cxf * lab, cxf * (lab + Vector3(0.0, 0.0, 10.0)))
	# the veranda of the front wing on the courtyard side, below room 311 (facing along the wing, +u)
	var ver := Vector3(r311.x, 0.0, ring.position.y - 1.0)
	t.places["veranda"] = _facing(cxf * ver, cxf * (ver + Vector3(10.0, 0.0, 0.0)))
	# the route point nearest the Rach Ham bridge, facing along the route (towards FPTU)
	var rp: PackedVector2Array = md.route_points(0.0)
	var acc: float = 0.0
	var best_acc: float = 0.0
	var best_rd: float = INF
	for i: int in range(1, rp.size()):
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(Vector2(2133.0, 184.0), rp[i - 1], rp[i])
		if q.distance_to(Vector2(2133.0, 184.0)) < best_rd:
			best_rd = q.distance_to(Vector2(2133.0, 184.0))
			best_acc = acc + rp[i - 1].distance_to(q)
		acc += rp[i - 1].distance_to(rp[i])
	t.places["bridge_route"] = place("route", best_acc)
	print("  route: %.0f m long; the Rach Ham bridge is at %.0f m (%.0f m off the route)" % [acc, best_acc, best_rd])
	if sr:
		var anchors: Dictionary = sr.get("anchors")
		for k: String in anchors.keys():
			var a: Dictionary = anchors[k]
			t.places["a:" + k] = Transform3D(Basis(Vector3.UP, float(a.get("yaw", 0.0))), a["pos"])


static func _facing(pos: Vector3, toward: Vector3) -> Transform3D:
	var d: Vector3 = toward - pos
	return Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z)), pos)


## Point spec -> world point: a Vector3; ["campus", u, y, v] (campus-plot local); ["route", metres, right, up, forward]
## (on the BE6 -> FPTU route); ["<place>", right, up, forward].
func pt(spec: Variant) -> Vector3:
	if spec is Vector3:
		return spec
	var a: Array = spec
	var name: String = String(a[0])
	if name == "lvl":
		var lv: Node = _level()
		if lv and lv.has_method("world"):
			return lv.call("world", Vector3(float(a[1]), float(a[2]), float(a[3])))
		return Vector3(float(a[1]), float(a[2]), float(a[3]))
	if name == "abs":
		return Vector3(float(a[1]), float(a[2]), float(a[3]))
	if name == "campus":
		var cxf: Transform3D = roam.get("campus_xf")
		return cxf * Vector3(float(a[1]), float(a[2]), float(a[3]))
	var xf: Transform3D = place(name, float(a[1]) if name == "route" else 0.0)
	var o: int = 2 if name == "route" else 1
	var r: float = float(a[o]) if a.size() > o else 0.0
	var u: float = float(a[o + 1]) if a.size() > o + 1 else 0.0
	var f: float = float(a[o + 2]) if a.size() > o + 2 else 0.0
	return xf.origin + xf.basis.x * r + Vector3.UP * u - xf.basis.z * f


func place(name: String, dist: float = 0.0) -> Transform3D:
	if name == "route":
		var md: MapData = roam.get("md")
		var pts: PackedVector2Array = md.route_points(0.0)
		var acc: float = 0.0
		for i: int in range(1, pts.size()):
			var seg: float = pts[i - 1].distance_to(pts[i])
			if acc + seg >= dist:
				var p: Vector2 = pts[i - 1].lerp(pts[i], (dist - acc) / maxf(seg, 0.001))
				return _facing(Vector3(p.x, 0.0, p.y), Vector3(pts[i].x, 0.0, pts[i].y) + Vector3(pts[i].x - pts[i - 1].x, 0.0, pts[i].y - pts[i - 1].y))
			acc += seg
		return Transform3D.IDENTITY
	if name == "player":
		var pl: Node3D = _player()
		return Transform3D(Basis(Vector3.UP, float(pl.call("facing_yaw"))), pl.global_position)
	if name == "bike":
		var bk: Node3D = roam.get("bike")
		return Transform3D(Basis(Vector3.UP, bk.global_rotation.y), bk.global_position)
	if not t.places.has(name):
		print("  unknown place %s" % name)
		return Transform3D.IDENTITY
	return t.places[name]


static func yaw_to(from: Vector3, to: Vector3) -> float:
	var d: Vector3 = to - from
	return atan2(-d.x, -d.z)


func _player() -> Node3D:
	if roam:
		return roam.get("player")
	if t.scene and "player" in t.scene:
		return t.scene.get("player")
	return null


# ---------------------------------------------------------------------------------------------------------------
# Camera
# ---------------------------------------------------------------------------------------------------------------
## "cam": "player" (the game's third-person camera: the player is teleported to "tp" facing "face"), "bike" (mounted,
## the bike's chase camera; "gas": true holds the throttle), "free" (the tool's camera at "pos" looking at "look";
## "tp" still moves the player there so crowds and traffic spawn around the view), "game" (whatever camera is current).
func place_camera(s: Dictionary) -> bool:
	var cam: String = String(s.get("cam", "game"))
	var player: Node3D = _player()
	if s.has("tod") and roam:
		roam.call("set_time_of_day", String(s["tod"]))
		cur_tod = String(roam.get("tod_preset"))
	if s.has("lookp"):
		LookPresets.apply(String(s["lookp"]), t.scene)
	# off the bike for an on-foot shot; a "game" shot keeps whatever the mission set up (the chase rides)
	if roam and bool(roam.get("mounted")) and cam in ["player", "free"] and not bool(s.get("mounted", false)):
		_release_inputs()
		roam.call("dismount_bike")
	if s.has("tp") and player and not s.has("_tp_done"):
		var p: Vector3 = pt(s["tp"])
		var yaw: float = yaw_to(p, pt(s["face"])) if s.has("face") else float(s.get("yaw", 0.0))
		player.call("teleport", p, yaw)
		player.set("pitch", float(s.get("pitch", -0.16)))
	if player:
		player.visible = not bool(s.get("hide_player", false)) and not (roam and bool(roam.get("mounted")))
	match cam:
		"player":
			if player == null:
				return false
			(player.get("camera") as Camera3D).make_current()
		"bike":
			if roam == null:
				return false
			roam.set("bike_parked", false)
			roam.call("mount_bike")
			if bool(s.get("gas", true)):
				Input.action_press("gas")
				gas = true
		"free":
			prev_cam = t.root.get_camera_3d() if not t.free_cam.is_inside_tree() else prev_cam
			t.free_camera(true)
			t.free_cam.fov = float(s.get("fov", 60.0))
			t.free_cam.look_at_from_position(pt(s["pos"]), pt(s["look"]), Vector3.UP)
		_:
			pass
	var vh: Variant = roam.get("vice_hud") if roam else null
	if vh is ViceHUD and bool(s.get("hud", false)):
		(vh as ViceHUD).reset_area()   # the area name shows again, as after a trip
	return true


## Called every settle frame: things that must be re-applied until the capture.
func hold(s: Dictionary) -> void:
	if String(s.get("cam", "")) == "free" and not t.free_cam.current:
		t.free_camera(true)
	if not track.is_empty() and is_instance_valid(track["node"]):
		var xf: Transform3D = _node_frame(track["node"])
		var off: Vector3 = track["off"]
		t.free_cam.look_at_from_position(xf.origin + xf.basis.x * off.x + Vector3.UP * off.y - xf.basis.z * off.z,
			(track["node"] as Node3D).global_position + Vector3.UP * float(track["h"]), Vector3.UP)
	for k: Variant in keep.keys():
		var v: Array = keep[k]
		if is_instance_valid(v[0]):
			(v[0] as Object).set(String(v[1]), v[2])


func after_shot(s: Dictionary) -> void:
	keep.clear()
	track.clear()
	if (gas or not held.is_empty()) and not bool(s.get("keep_riding", false)):
		_release_inputs()
	if String(s.get("cam", "")) == "free":
		t.free_camera(false)
		# the view goes back to the camera the game had before the free shot (else the player camera)
		if prev_cam != null and is_instance_valid(prev_cam) and prev_cam.is_inside_tree():
			prev_cam.make_current()
		else:
			var player: Node3D = _player()
			if player and player.get("camera") is Camera3D and not (roam and bool(roam.get("mounted"))):
				(player.get("camera") as Camera3D).make_current()
		prev_cam = null
	await t.frames(1)


func _release_inputs() -> void:
	for a: String in ["gas", "brake", "steer_left", "steer_right"] + held:
		if InputMap.has_action(a) and Input.is_action_pressed(a):
			Input.action_release(a)
	held.clear()
	gas = false


# ---------------------------------------------------------------------------------------------------------------
# HUD
# ---------------------------------------------------------------------------------------------------------------
## HUD-off shots: every visible CanvasLayer outside GameFX (its vignette / flash layer is part of the picture) is hidden.
func hide_hud() -> void:
	_hide_layers(t.root)


func _hide_layers(n: Node) -> void:
	if n == t.fx or n == t.holder:
		return
	if n is CanvasLayer and (n as CanvasLayer).visible:
		(n as CanvasLayer).visible = false
		if not hidden.has(n):
			hidden.append(n)
	for c: Node in n.get_children():
		_hide_layers(c)


func show_hud() -> void:
	for n: Variant in hidden:
		if is_instance_valid(n):
			(n as CanvasLayer).visible = true
	hidden.clear()


func tod_of(s: Dictionary) -> String:
	if roam:
		return String(roam.get("tod_preset"))
	return String(s.get("tod", cur_tod))


func look_of() -> String:
	if t.scene and is_instance_valid(t.scene):
		return LookPresets.active(t.scene)
	return ""


# ---------------------------------------------------------------------------------------------------------------
# Steps (op_<name>(shot, args...))
# ---------------------------------------------------------------------------------------------------------------
## Before the steps: the time of day and the player at "tp", so the steps act in the right place.
func pre_steps(s: Dictionary) -> void:
	var player: Node3D = _player()
	if s.has("tod") and roam:
		roam.call("set_time_of_day", String(s["tod"]))
		cur_tod = String(roam.get("tod_preset"))
	if not s.has("steps"):
		return
	if roam and bool(roam.get("mounted")) and s.has("tp") and String(s.get("cam", "")) != "bike":
		_release_inputs()
		roam.call("dismount_bike")
	if s.has("tp") and player and roam:
		var p: Vector3 = pt(s["tp"])
		var yaw: float = yaw_to(p, pt(s["face"])) if s.has("face") else float(s.get("yaw", 0.0))
		player.call("teleport", p, yaw)
		player.set("pitch", float(s.get("pitch", -0.16)))
		s["_tp_done"] = true
		await t.frames(int(s.get("tp_wait", 20)))


func op_wait(_s: Dictionary, n: int) -> void:
	await t.frames(n)


# ----- people and vehicles (free roam) -----
## Aims the tool camera at a node and keeps it there while the picture settles (people walk, vehicles drive).
## off = camera offset in the node frame (right, up, forward), h = look height on the node.
func _track(s: Dictionary, node: Node3D, off: Vector3, h: float, fov: float) -> void:
	track = {"node": node, "off": off, "h": h}
	s["cam"] = "free"
	s["fov"] = fov
	var xf: Transform3D = _node_frame(node)
	s["pos"] = xf.origin + xf.basis.x * off.x + Vector3.UP * off.y - xf.basis.z * off.z
	s["look"] = node.global_position + Vector3.UP * h


## The frame of a node with -Z = the way it faces. The player reports facing_yaw(); pedestrians and officers turn
## their model (CharacterBuilder models face +Z); a node with the meta "shots_front" faces rotation.y + that angle.
func _node_frame(node: Node3D) -> Transform3D:
	var yaw: float = node.global_rotation.y
	if node.has_method("facing_yaw"):
		yaw = float(node.call("facing_yaw"))
	elif node.has_meta("shots_front"):
		yaw = node.global_rotation.y + float(node.get_meta("shots_front"))
	elif node.get("model") is Node3D:
		yaw = (node.get("model") as Node3D).global_rotation.y   # Pedestrian._face: model yaw 0 = facing -Z
	return Transform3D(Basis(Vector3.UP, yaw), node.global_position)


func _nearest(list: Array, from: Vector3, min_d: float = 0.0, max_d: float = 80.0) -> Array:
	var out: Array = []
	for n: Variant in list:
		if not is_instance_valid(n) or not (n is Node3D) or not (n as Node3D).visible:
			continue
		var d: float = (n as Node3D).global_position.distance_to(from)
		if d >= min_d and d <= max_d:
			out.append([d, n])
	out.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var nodes: Array = []
	for a: Array in out:
		nodes.append(a[1])
	return nodes


## The camera on the pedestrian nearest the player: off (right, up, forward of the pedestrian), look height h.
func op_cam_ped(s: Dictionary, off: Vector3 = Vector3(0.3, 1.5, 3.0), h: float = 1.2, fov: float = 55.0, wait_frames: int = 240) -> bool:
	var sp: Variant = roam.get("pedestrians")
	if sp == null:
		return false
	var player: Node3D = _player()
	var near: Array = []
	for i: int in range(wait_frames):
		var full: Array = []
		for p: Variant in (sp as PedestrianSpawner).pedestrians():
			if is_instance_valid(p) and p is Pedestrian and not (p as Pedestrian).lod_far:
				full.append(p)
		near = _nearest(full, player.global_position, 2.0, 30.0)
		if not near.is_empty():
			break
		await t.frames(1)
	if near.is_empty():
		print("  no pedestrian near the player")
		return false
	var idx: int = clampi(int(s.get("ped_index", 0)), 0, near.size() - 1)
	_track(s, near[idx], off, h, fov)
	print("  pedestrians within 30 m: %d (identity %s)" % [near.size(), str((near[idx] as Pedestrian).identity)])
	return true


## The camera on the traffic vehicle nearest the player.
func op_cam_vehicle(s: Dictionary, off: Vector3 = Vector3(3.5, 1.6, 5.0), h: float = 0.9, fov: float = 55.0, wait_frames: int = 300) -> bool:
	var tr: Variant = roam.get("traffic")
	if tr == null:
		return false
	var player: Node3D = _player()
	var near: Array = []
	for i: int in range(wait_frames):
		var bodies: Array = []
		var all: Array = (tr as RoamTraffic).bodies()
		for idx: int in (tr as RoamTraffic).active_indices():
			bodies.append(all[idx])
		near = _nearest(bodies, player.global_position, 3.0, 60.0)
		if not near.is_empty():
			break
		await t.frames(1)
	if near.is_empty():
		print("  no traffic vehicle near the player")
		return false
	var pick: int = clampi(int(s.get("vehicle_index", 0)), 0, near.size() - 1)
	(near[pick] as Node3D).set_meta("shots_front", float(s.get("vehicle_front", 0.0)))
	_track(s, near[pick], off, h, fov)
	print("  traffic vehicles within 60 m: %d" % near.size())
	return true


## A wanted-system officer spawned in front of the player (WantedDirector.spawn_officer), the camera on him.
func op_officer(s: Dictionary, role: String = "guard", off: Vector3 = Vector3(0.4, 1.5, 2.8), h: float = 1.25, fov: float = 50.0) -> bool:
	var w: Variant = roam.get("wanted")
	if w == null:
		return false
	var xf: Transform3D = place("player")
	var o: Officer = (w as WantedDirector).spawn_officer(role, xf.origin - xf.basis.z * 7.0)
	if o == null:
		return false
	await t.frames(20)
	_track(s, o, off, h, fov)
	return true


## Story characters built by StoryCast / CastD7 (the builders the game uses) and stood in a row in front of the
## player, facing back at him: a staged line-up, not a gameplay moment.
func op_cast(_s: Dictionary, ids: Array, spacing: float = 1.3, dist: float = 6.0) -> bool:
	var xf: Transform3D = place("player")
	var n: int = 0
	for id: Variant in ids:
		var body: Node3D = CastD7.build(String(id)) if String(id) == "van_lo" else StoryCast.build(String(id))
		if body == null:
			print("  no cast member %s" % String(id))
			continue
		t.scene.add_child(body)
		var x: float = (float(n) - float(ids.size() - 1) * 0.5) * spacing
		body.global_position = xf.origin - xf.basis.z * dist + xf.basis.x * x
		body.rotation.y = atan2(-xf.basis.z.x, -xf.basis.z.z)   # models face -Z at yaw 0: look back at the player
		CharacterBuilder.set_speed(body, 0.0)
		extras.append(body)
		n += 1
	await t.frames(10)
	return n > 0


## The player bike parked beside the player (mount, then dismount: FreeRoam leaves the bike where it stood).
func op_bike_park(_s: Dictionary) -> bool:
	roam.set("bike_parked", false)
	roam.call("mount_bike")
	await t.frames(30)
	var ok: bool = roam.call("dismount_bike")
	await t.frames(10)
	return ok


## On the bike, stopped (FreeRoam.mount_bike), without switching to the bike camera shot kind.
func op_mount(_s: Dictionary) -> void:
	roam.set("bike_parked", false)
	roam.call("mount_bike")
	await t.frames(20)


## w7-travel: the free-roam loading card over the current view (RoamLoading), and its release.
func op_loading_card(_s: Dictionary, story: bool = true) -> void:
	RoamLoading.show_card(t, story)


func op_loading_done(_s: Dictionary) -> void:
	RoamLoading.release()


## w7-travel: one key event handed to a node's _unhandled_input (path as in "call"), e.g. ["key_event", "sr.travel", "T", true].
func op_key_event(_s: Dictionary, path: String, key: String, down: bool) -> bool:
	var o: Variant = obj(path)
	if o == null or not (o is Node):
		print("  key_event: no %s" % path)
		return false
	var k := InputEventKey.new()
	k.physical_keycode = OS.find_keycode_from_string(key)
	k.pressed = down
	(o as Node).call("_unhandled_input", k)
	return true


func op_free_extras(_s: Dictionary) -> void:
	for n: Variant in extras:
		if is_instance_valid(n):
			(n as Node).queue_free()
	extras.clear()


func op_tod(_s: Dictionary, preset: String) -> void:
	if roam:
		roam.call("set_time_of_day", preset)
		cur_tod = preset


func op_tp(_s: Dictionary, where: Variant, face: Variant = null) -> void:
	var p: Vector3 = pt(where)
	_player().call("teleport", p, yaw_to(p, pt(face)) if face != null else 0.0)


func op_places(_s: Dictionary) -> void:
	for k: String in t.places.keys():
		var xf: Transform3D = t.places[k]
		print("  place %s: %s facing %s" % [k, str(xf.origin), str(-xf.basis.z)])


# ---------------------------------------------------------------------------------------------------------------
# More sessions: menu, stage / file, story lairs, the Night Building
# ---------------------------------------------------------------------------------------------------------------
## A story save and the chapter unlocks, written to this run's temp files only (the main menu then shows TIEP TUC and
## Chon canh as on a played install). Every beat up to `beat` is entered in order, as a playthrough would.
func _seed_story(beat: String, ranks: Dictionary = {}) -> void:
	t.sd.call("new_story", PROTAGONIST)
	for id: String in StoryMissions.all_ids():
		if id == StoryMissions.FIRST or id == "d5_end_c":
			continue   # the first beat is entered by new_story; ending C is a branch
		if String(t.sd.get("step")) != id:   # (a "day" beat enters the beat after it itself)
			t.sd.call("_enter", id)
		if id == beat:
			break
		var b: Dictionary = StoryMissions.beat(id)
		if b.has("evidence"):
			t.sd.call("add_evidence", String(b["evidence"]))
		for sd_side: Variant in b.get("side", []):
			if sd_side is Dictionary and (sd_side as Dictionary).has("evidence"):
				t.sd.call("add_evidence", String((sd_side as Dictionary)["evidence"]))
	for k: String in ranks.keys():
		t.sd.call("record_rank", k, String(ranks[k]))
	t.sd.call("save_game")


func _open_menu(s: Dictionary) -> bool:
	if s.has("save_beat"):
		_seed_story(String(s["save_beat"]), s.get("ranks", {}))
		t.sd.call("reset_state")
	return await _open_file(String(s.get("path", "res://scenes/MainMenu.tscn")))


func _lair_opts(s: Dictionary) -> Dictionary:
	return {"missions": s.get("mission_opts", {"seed": 9}), "cine": {"manual": true, "music": false}, "capture_mouse": false,
		"go_roam": false}


func _story_state(s: Dictionary) -> Dictionary:
	var b: Dictionary = StoryMissions.beat(String(s["beat"]))
	if b.is_empty():
		return {}
	if bool(s.get("history", false)):
		_seed_story(String(s["beat"]), s.get("ranks", {}))   # every earlier beat entered in order: texts, evidence, unlocks
		return b
	t.sd.call("new_story", s.get("protagonist", PROTAGONIST))
	t.sd.set("day", int(b["day"]))
	for e: String in s.get("evidence", []):
		t.sd.call("add_evidence", e)
	var ch: Dictionary = s.get("choices", {})
	for k: String in ch.keys():
		(t.sd.get("choices") as Dictionary)[k] = ch[k]
	t.sd.call("_enter", String(s["beat"]))
	return b


func _open_lair(s: Dictionary) -> bool:
	var b: Dictionary = _story_state(s)
	if b.is_empty():
		return false
	var path: String = StoryMissions.lair_scene(b)
	if path == "":
		return false
	t.sm.set("story_context", {"beat": String(s["beat"]), "lair": String(b["lair"]), "fail_xf": null})
	StoryBasement.test_opts = _lair_opts(s)
	StoryCanal.test_opts = _lair_opts(s)
	StoryTower.test_opts = _lair_opts(s)
	return await _open_file(path)


func _open_horror(s: Dictionary) -> bool:
	var b: Dictionary = _story_state(s)
	if b.is_empty():
		return false
	t.sm.set("story_context", {"beat": String(s["beat"]), "horror": true, "replay": String(b.get("replay", "")), "win_xf": null, "fail_xf": null})
	var o: Dictionary = {"go_roam": false}
	o.merge(s.get("horror_opts", {}), true)
	StoryNightEscape.test_opts = o
	return await _open_file(String(b.get("scene", StoryMissions.HORROR_SCENE)))


func _mission() -> Node:
	if sr:
		return sr.get("mission_node")
	if t.scene and is_instance_valid(t.scene) and "mission_node" in t.scene:
		return t.scene.get("mission_node")
	return null


func _cine_host() -> Node:
	if roam:
		return roam
	return t.scene


func _cine_player() -> CinePlayer:
	var h: Node = _cine_host()
	if h and is_instance_valid(h) and "cine_player" in h:
		return h.get("cine_player") as CinePlayer
	return null


## The level a ["lvl", x, y, z] point is local to: the container yard in story free roam, else the lair scene level.
func _level() -> Node:
	if sr and sr.get("yard") != null:
		return sr.get("yard")
	if t.scene and "level" in t.scene:
		return t.scene.get("level")
	return null


## Object by dotted path from the scene: "" = the scene, "/root/X" = a node path, "sr" = StoryRoam, "mission" = the
## running mission, "player", then property names ("story_roam.phone", "mission.fight").
func obj(path: String) -> Variant:
	if path == "":
		return t.scene
	var o: Variant = t.scene
	if path.begins_with("/"):   # "/root/StageManager.pause_layer": a node path, then property names
		var dot: int = path.find(".")
		o = t.root.get_node_or_null(path if dot < 0 else path.substr(0, dot))
		if dot < 0:
			return o
		path = path.substr(dot + 1)
	for part: String in path.split("."):
		if part == "sr":
			o = sr
		elif part == "mission":
			o = _mission()
		elif part == "player":
			o = _player()
		elif part == "cine":
			o = _cine_player()
		elif part == "level":
			o = _level()
		elif o == null or not (o is Object):
			return null
		else:
			o = (o as Object).get(part)
	return o


func op_call(_s: Dictionary, path: String, method: String, args: Array = []) -> bool:
	var o: Variant = obj(path)
	if o == null or not (o is Object) or not (o as Object).has_method(method):
		print("  call: no %s.%s" % [path, method])
		return false
	(o as Object).callv(method, args)
	return true


func op_set(_s: Dictionary, path: String, prop: String, value: Variant) -> bool:
	var o: Variant = obj(path)
	if o == null or not (o is Object):
		print("  set: no %s" % path)
		return false
	(o as Object).set(prop, value)
	return true


## Holds a property at a value every frame until the capture (things the game resets each frame).
func op_keep(_s: Dictionary, path: String, prop: String, value: Variant) -> bool:
	var o: Variant = obj(path)
	if o == null or not (o is Object):
		return false
	keep[path + "." + prop] = [o, prop, value]
	return true


func op_print(_s: Dictionary, path: String, prop: String = "") -> void:
	var o: Variant = obj(path)
	print("  %s%s = %s" % [path, ("." + prop) if prop != "" else "", str((o as Object).get(prop) if prop != "" and o is Object else o)])


## Lets the game run live for n frames.
func op_run(_s: Dictionary, n: int) -> void:
	await t.frames(n)


## Holds an input action for n frames (then releases it), or until the capture when n < 0.
func op_press(_s: Dictionary, action: String, n: int = 30) -> void:
	if not InputMap.has_action(action):
		print("  no input action %s" % action)
		return
	Input.action_press(action)
	held.append(action)
	if n >= 0:
		await t.frames(n)
		Input.action_release(action)
		held.erase(action)


## [E] at a story marker: the player is put at the marker first, then StoryRoam.start_marker (as the tests do).
func op_marker(_s: Dictionary, id: String) -> bool:
	if sr == null:
		return false
	var markers: Dictionary = sr.get("markers")
	if markers.has(id) and is_instance_valid(markers[id]):
		var p: Vector3 = (markers[id] as Node3D).global_position
		_player().call("teleport", p + Vector3(0.6, 0.0, 0.6), 0.0)
		await t.frames(3)
	var ok: bool = sr.call("start_marker", id)
	if not ok:
		print("  start_marker(%s) refused (step %s, hint %s)" % [id, String(t.sd.get("step")), String(sr.call("hint_text"))])
	return ok


## Steps the running cinematic (manual CinePlayer) to its end, as the tests do; false when it does not end.
func op_cine_finish(_s: Dictionary) -> bool:
	var cp: CinePlayer = _cine_player()
	if cp == null:
		return true
	var n: int = 0
	while _cine_player() != null and n < 9000:
		if is_instance_valid(cp.choice_node):
			print("  a story choice is open: the cinematic cannot be finished")
			return false
		cp.step(DT)
		n += 1
	await t.frames(2)
	return _cine_player() == null


## Plays the running cinematic up to `at` and holds it there. `at` is real seconds, "NN%" of the timeline length, or a
## hit name of the timeline clock with an optional offset in seconds ("H3", "H3+0.1", "A1-0.2": CineClock.ramp r_hit).
## The cinematic is stepped in real time, one step of the real frame time per rendered frame, exactly as it plays for
## the player: stepping it there in one go would leave every impact FX of the earlier hits alive in the frame at once
## (they live on real time). fast = true steps in one go (dialogue scenes without FX, when time matters).
func op_cine_to(_s: Dictionary, at: Variant, fast: bool = false) -> bool:
	var cp: CinePlayer = _cine_player()
	if cp == null:
		print("  no cinematic is playing")
		return false
	var time: float = 0.0
	if at is String:
		var spec: String = at
		if spec.ends_with("%"):
			time = cp.timeline.length * float(spec.trim_suffix("%")) / 100.0
		else:
			var off: float = 0.0
			var name: String = spec
			for sign: String in ["+", "-"]:
				var i: int = spec.rfind(sign)
				if i > 0:
					name = spec.substr(0, i)
					off = float(spec.substr(i))
					break
			var ramp: Dictionary = cp.timeline.clock.ramp(name)
			if ramp.is_empty():
				print("  no hit %s in %s" % [name, cp.timeline.slot])
				return false
			time = float(ramp["r_hit"]) + off
	else:
		time = float(at)
	var n: int = 0
	if fast:
		while is_instance_valid(cp) and _cine_player() == cp and cp.r < time and n < 9000:
			cp.step(DT)
			n += 1
	else:
		var last: int = Time.get_ticks_usec()
		while is_instance_valid(cp) and _cine_player() == cp and cp.r < time and n < 3000:
			await t.frames(1)
			var now: int = Time.get_ticks_usec()
			var dt: float = clampf(float(now - last) / 1000000.0, 0.001, 0.05)
			last = now
			if is_instance_valid(cp) and _cine_player() == cp:
				cp.step(minf(dt, maxf(time - cp.r, 0.0005)))
			n += 1
	if _cine_player() != cp:
		print("  the cinematic ended before %.2f s" % time)
		return false
	print("  cinematic %s at %.2f s (shot %s)" % [cp.timeline.slot, cp.r, cp.current_shot])
	return true


## Starts timeline `slot` (StoryRoam._start_cinematic at anchor `at_id` when in story roam, else FreeRoam.play_cinematic
## at the timeline's own stage) and steps it to `time` s.
func op_cine(s: Dictionary, slot: String, at_id: String = "", time: Variant = 1.0) -> bool:
	if roam == null:
		return false
	await op_cine_finish(s)
	var cp: Variant = null
	if sr and (at_id != "" or bool(s.get("story_cine", false))):
		cp = sr.call("_start_cinematic", slot, at_id)
	else:
		var tl: CineTimeline = CineTimeline.load_slot(slot)
		if tl == null:
			print("  no timeline %s" % slot)
			return false
		cp = roam.call("play_cinematic", tl, {"manual": true, "music": false})
	if cp == null:
		print("  cinematic %s did not start" % slot)
		return false
	await t.frames(2)
	return await op_cine_to(s, time)


## Starts timeline `slot` in the loaded lair scene itself (StoryBasement / StoryCanal / StoryTower.play_cinematic: the
## host's own exposure / ambient handling, its look preset) and steps it to `time`.
func op_cine_host(s: Dictionary, slot: String, time: Variant = 1.0) -> bool:
	var h: Node = _cine_host()
	if h == null or not h.has_method("play_cinematic"):
		print("  no cinematic host for %s" % slot)
		return false
	await op_cine_finish(s)
	var tl: CineTimeline = CineTimeline.load_slot(slot)
	if tl == null:
		print("  no timeline %s" % slot)
		return false
	var cp: Variant = h.call("play_cinematic", tl, {"manual": true, "music": false, "fade": false})
	if cp == null:
		print("  cinematic %s did not start" % slot)
		return false
	await t.frames(2)
	return await op_cine_to(s, time)


## Lists the timeline events of a slot (scouting: where the hits are).
func op_cine_events(_s: Dictionary, slot: String) -> void:
	var tl: CineTimeline = CineTimeline.load_slot(slot)
	if tl == null:
		return
	print("  timeline %s: length %.2f" % [slot, float(tl.get("length"))])
	for k: String in ["shots", "sfx", "fx", "punches", "scare_hits"]:
		var v: Variant = tl.get(k)
		if v is Array:
			for e: Variant in v:
				print("    %s %s" % [k, str(e).substr(0, 200)])


## Runs the game until a condition holds, finishing cinematics and answering the 3 a.m. call on the way:
## "mission:<ClassName>", "step:<beat id>", "cine:<slot>" (stops with that cinematic running), "prop:<path>.<prop>".
func op_until(_s: Dictionary, what: String, max_frames: int = 900) -> bool:
	var kind: String = what.get_slice(":", 0)
	var arg: String = what.substr(kind.length() + 1)
	for i: int in range(max_frames):
		var cp: CinePlayer = _cine_player()
		match kind:
			"mission":
				var m: Node = _mission()
				if m != null and (arg == "*" or _is_class(m, arg)) and cp == null:
					return true
			"step":
				if String(t.sd.get("step")) == arg and cp == null:
					return true
			"cine":
				if cp != null and cp.timeline != null and cp.timeline.slot == arg:
					return true
			"prop":
				var dot: int = arg.rfind(".")
				var o: Variant = obj(arg.substr(0, dot))
				if o is Object and (o as Object).get(arg.substr(dot + 1)):
					return true
		if cp != null:
			if is_instance_valid(cp.choice_node):
				print("  a story choice is open while waiting for %s" % what)
				return false
			var n: int = 0
			while _cine_player() == cp and n < 9000 and not is_instance_valid(cp.choice_node):
				cp.step(DT)
				n += 1
		elif sr and sr.get("call") != null:
			var c: StoryCall = sr.get("call")
			var k: int = 0
			while c.phase != "ring" and k < 300:
				c.step(DT)
				k += 1
			c.answer()
			while sr.get("call") != null and k < 3000:
				c.step(DT)
				k += 1
		var m2: Node = _mission()
		if m2 != null and m2.get("replay") != null and is_instance_valid(m2.get("replay")):
			var rp: Object = m2.get("replay")
			if rp.has_method("step"):
				var q: int = 0
				while is_instance_valid(m2) and m2.get("replay") != null and q < 1200:
					rp.call("step", DT)
					q += 1
		await t.frames(1)
	print("  until %s: not reached (step %s, mission %s)" % [what, String(t.sd.get("step")), str(_mission())])
	return false


static func _is_class(o: Object, cls: String) -> bool:
	var sc: Script = o.get_script()
	while sc != null:
		if String(sc.get_global_name()) == cls:
			return true
		sc = sc.get_base_script()
	return false


## The player turned to look at a point (camera yaw and pitch of ThirdPersonController).
func op_aim(_s: Dictionary, at: Variant, pitch: float = -0.12) -> void:
	var pl: Node3D = _player()
	if pl == null:
		return
	var p: Vector3 = pt(at)
	pl.call("set_facing", yaw_to(pl.global_position, p))
	pl.set("yaw", yaw_to(pl.global_position, p))
	pl.set("pitch", pitch)


## The player moved to a point (any scene with a ThirdPersonController), facing `face`.
func op_move(_s: Dictionary, where: Variant, face: Variant = null, pitch: float = -0.14) -> void:
	var pl: Node3D = _player()
	var p: Vector3 = pt(where)
	var yaw: float = yaw_to(p, pt(face)) if face != null else float(pl.call("facing_yaw"))
	pl.call("teleport", p, yaw)
	pl.set("pitch", pitch)
	await t.frames(2)


## A results card (StoryRankCard) for sample stats of a ranked beat, added to the scene as the mission would.
func op_rank_card(_s: Dictionary, beat: String, stats: Dictionary, info: Dictionary = {}, best_before: String = "B") -> bool:
	var ev: Dictionary = StoryRank.evaluate(beat, stats, info)
	if ev.is_empty():
		return false
	var c: StoryRankCard = StoryRankCard.make(ev, String(StoryMissions.beat(beat).get("title", "")), best_before)
	c.manual = true
	t.scene.add_child(c)
	extras.append(c)
	for i: int in range(120):
		c.step(DT)
	await t.frames(2)
	return true


## Wave 11 story2: the results card with its feat lines (Feats.record pays into the run's temp ledger) and, rewound, the
## three buttons of a mission played from a rewind (for the picture: they do nothing).
func op_feats_card(_s: Dictionary, beat: String, stats: Dictionary, rewound: bool = false) -> bool:
	var ev: Dictionary = StoryRank.evaluate(beat, stats, stats)
	if ev.is_empty():
		return false
	var c: StoryRankCard = StoryRankCard.make(ev, String(StoryMissions.beat(beat).get("title", "")), "B")
	c.manual = true
	c.extra_texts.append_array(Feats.card_lines(beat, Feats.record(beat, stats, stats)))
	if rewound:
		var none := func() -> bool: return true
		c.actions = [{"key": "Enter", "label": StoryRankCard.T_GO_ON, "fn": Callable()},
			{"key": "L", "label": StoryRankCard.T_AGAIN, "ask": StoryRankCard.T_ASK_AGAIN, "instead": true, "fn": none},
			{"key": "V", "label": StoryRankCard.T_BACK, "ask": StoryRankCard.T_ASK_BACK, "instead": true, "fn": none}]
	t.scene.add_child(c)
	extras.append(c)
	for i: int in range(120):
		c.step(DT)
	if rewound:
		c.press("V")            # the question under the buttons (review S1)
	await t.frames(2)
	return true


## The wanted system: heat for n stars (WantedDirector.add_heat), so officers are sent after the player.
func op_heat(_s: Dictionary, amount: float) -> bool:
	var w: Variant = roam.get("wanted") if roam else null
	if w == null:
		return false
	(w as WantedDirector).add_heat(amount, _player().global_position, "shots")
	await t.frames(5)
	print("  wanted: %d star(s), state %s" % [(w as WantedDirector).stars, (w as WantedDirector).state])
	return true


## Caught by an officer: WantedDirector.bust (the stamp).
func op_bust(_s: Dictionary) -> bool:
	var w: Variant = roam.get("wanted") if roam else null
	if w == null:
		return false
	var wd: WantedDirector = w
	var xf: Transform3D = place("player")
	var o: Officer = wd.spawn_officer("guard", xf.origin - xf.basis.z * 2.0 + xf.basis.x * 0.8)
	await t.frames(10)
	wd.bust(o)
	await t.frames(2)
	return wd.state == "stamp"


func op_unpause(_s: Dictionary) -> void:
	t.paused = false


## Scouting: prints what lights the scene (the environments, the active look, the lights).
func op_envinfo(_s: Dictionary) -> void:
	var envs: Array = t.root.find_children("*", "WorldEnvironment", true, false)
	print("  look %s; %d WorldEnvironment(s); camera %s" % [look_of(), envs.size(), str(t.root.get_camera_3d())])
	for w: Variant in envs:
		var e: Environment = (w as WorldEnvironment).environment
		if e:
			print("    %s: bg %d %s, ambient src %d %s x %.2f, exposure %.2f, fog %s %s %.0f..%.0f d %.2f, adj b %.2f c %.2f" % [str((w as Node).get_path()),
				e.background_mode, str(e.background_color), e.ambient_light_source, str(e.ambient_light_color), e.ambient_light_energy,
				e.tonemap_exposure, str(e.fog_enabled), str(e.fog_light_color), e.fog_depth_begin, e.fog_depth_end, e.fog_density,
				e.adjustment_brightness, e.adjustment_contrast])
	var n_dir: int = 0
	var n_omni: int = 0
	var n_vis: int = 0
	for l: Variant in t.root.find_children("*", "Light3D", true, false):
		var li: Light3D = l
		if li is DirectionalLight3D:
			n_dir += 1
			print("    directional %s visible %s energy %.2f" % [str(li.get_path()), str(li.is_visible_in_tree()), li.light_energy])
		else:
			n_omni += 1
			if li.is_visible_in_tree():
				n_vis += 1
	print("    %d directional, %d other lights (%d visible in the tree)" % [n_dir, n_omni, n_vis])


## The 3 a.m. call (StoryCall, manual): stepped to the ringing screen ("ring"), or answered and `secs` into the voice.
func op_call_to(_s: Dictionary, phase: String = "ring", secs: float = 1.0) -> bool:
	if sr == null or sr.get("call") == null:
		return false
	var c: StoryCall = sr.get("call")
	var k: int = 0
	while c.phase != "ring" and k < 600:
		c.step(DT)
		k += 1
	if phase == "ring":
		for i: int in range(int(secs / DT)):
			c.step(DT)
		return c.phase == "ring"
	c.answer()
	for i: int in range(int(secs / DT)):
		c.step(DT)
	print("  call phase %s" % c.phase)
	return sr.get("call") != null


## Stage 1 (Main.tscn): the bike put on the route at `where` m (a number, or "flood:<m>" = metres past the start of the
## flooded street, "jam:<m>", "bus:<m>"), `lat` m to the right, at `speed` m/s (as tests/test_stage1_events.gd does).
func op_route_put(_s: Dictionary, where: Variant, lat: float = 0.0, speed: float = 15.0) -> bool:
	var bike: Node3D = t.scene.get_node_or_null("PlayerBike")
	var road: Node = t.scene.get_node_or_null("RoadSystem")
	var path: Path3D = t.scene.get_node_or_null("RoadSystem/RoadTrack/RoadPath") as Path3D
	if bike == null or road == null or path == null:
		return false
	var off: float = 0.0
	if where is String:
		var ev: Variant = road.get("road_events")
		var sp: Variant = (ev as Object).get("set_pieces") if ev is Object else null
		if sp == null:
			print("  no set pieces on this route")
			return false
		var key: String = String(where).get_slice(":", 0)
		var base: float = float((sp as Object).get({"flood": "flood_from", "jam": "jam_from", "bus": "bus_at"}.get(key, "flood_from")))
		off = base + float(String(where).get_slice(":", 1))
	else:
		off = float(where)
	var curve: Curve3D = path.curve
	var xf: Transform3D = curve.sample_baked_with_rotation(clampf(off, 0.0, curve.get_baked_length() - 0.1))
	bike.global_transform = Transform3D(xf.basis, xf.origin + xf.basis.x * lat + Vector3(0.0, 0.3, 0.0))
	bike.set("current_speed_ms", speed)
	bike.set("velocity", -xf.basis.z * speed)
	await t.frames(2)
	return true


## The player walks: ThirdPersonController.input_override (x right, y -1 = forward) for n frames, optionally sprinting.
func op_walk(_s: Dictionary, n: int = 120, dir: Vector2 = Vector2(0.0, -1.0), sprint: bool = false) -> void:
	var pl: Node3D = _player()
	if pl == null:
		return
	pl.set("input_override", dir)
	pl.set("sprint_override", sprint)
	await t.frames(n)
	pl.set("input_override", null)
	pl.set("sprint_override", false)


## A cinematic with a story choice, stepped until the choice is asked (CinePlayer.choice_pending: the clock holds).
func op_cine_choice(s: Dictionary, slot: String, at_id: String = "") -> bool:
	if sr == null:
		return false
	await op_cine_finish(s)
	var cp: Variant = sr.call("_start_cinematic", slot, at_id)
	if cp == null:
		return false
	var p: CinePlayer = cp
	await t.frames(2)
	var n: int = 0
	while _cine_player() == p and p.choice_pending() and n < 9000:   # (pending = not asked yet)
		p.step(DT)
		n += 1
	for i: int in range(90):   # the prompt's own animation (a manual player drives the overlay)
		if _cine_player() == p:
			p.step(DT)
	print("  %s: choice open %s at %.2f s" % [slot, str(is_instance_valid(p.choice_node)), p.r])
	return _cine_player() == p and is_instance_valid(p.choice_node)


## The player knocked out in the running fight mission (as the tests do: the fight's PlayerCombat takes 999 damage from
## the first enemy), so the game raises its own fail card.
func op_down(_s: Dictionary) -> bool:
	var m: Node = _mission()
	if m == null or m.get("fight") == null:
		return false
	var f: Object = m.get("fight")
	var enemies: Array = f.call("alive") if f.has_method("alive") else []
	var combat: Variant = f.get("combat")
	if enemies.is_empty() or not (combat is Object):
		return false
	(combat as Object).call("receive_attack", enemies[0], {"damage": 999.0})
	return true


## Scouting: lists the visible CanvasLayers (what a HUD-off shot hides), to check none of them is a screen effect.
func op_layers(_s: Dictionary) -> void:
	for n: Variant in t.root.find_children("*", "CanvasLayer", true, false):
		var cl: CanvasLayer = n
		if cl.visible:
			var kids: PackedStringArray = PackedStringArray()
			for c: Node in cl.get_children():
				if c is CanvasItem and (c as CanvasItem).visible:
					kids.append("%s:%s" % [c.name, c.get_class()])
			print("    layer %d %s [%s]" % [cl.layer, str(cl.get_path()), ", ".join(kids).substr(0, 160)])


## W8 brands: the camera on the first city bus (not the F-Bus) of a Màn 1 TrafficSpawner, off (right, up, forward of
## the bus), look height h. The bus is the one that pulls out of the stop at the start (TrafficSpawner._spawn_buses).
func op_cam_bus(s: Dictionary, off: Vector3 = Vector3(7.0, 1.8, 0.0), h: float = 1.6, fov: float = 55.0) -> bool:
	var root: Node = t.current_scene
	if root == null:
		return false
	for n: Node in root.find_children("*", "Node3D", true, false):
		if n is TrafficSpawner:
			for a: Variant in (n as TrafficSpawner).active_buses:
				if a != null and a.body is Node3D and is_instance_valid(a.body) and float(a.speed_ms) < 14.0:
					_track(s, a.body as Node3D, off, h, fov)
					return true
	print("  no city bus in the scene")
	return false


## W8 city: prints the render counters of the frame just drawn (the F3 overlay's draw calls), for a before / after table.
func op_perf(s: Dictionary) -> void:
	print("  PERF %s draw_calls %d objects %d primitives %d" % [String(s.get("id", "")),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))])

	# PERF_BARE (review rs-data S8): the same view with the moving life hidden (traffic, pedestrians and their
	# impostors, the player and the bike), so two runs of the same map give the same numbers and a map change shows
	# up without the traffic noise. Measured after the picture is taken, so the picture keeps its traffic.
	var hid: Array[Node3D] = []
	if roam:
		for k: String in ["traffic", "pedestrians", "bike", "player"]:
			var n: Variant = roam.get(k)
			if n is Node3D and (n as Node3D).visible:
				(n as Node3D).visible = false
				hid.append(n)
	await t.frames(3)
	print("  PERF_BARE %s draw_calls %d objects %d primitives %d" % [String(s.get("id", "")),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))])
	for n: Node3D in hid:
		if is_instance_valid(n):
			n.visible = true


## W8 city: picks a look-switch set ("night", "A" | "B" | "C") or ("ground", "A" | "B") through LookSwitch.pick, loaded
## by path so the tool still compiles in a checkout without it. Never saved (the shots run in memory only).
func op_look(_s: Dictionary, kind: String, set_id: String) -> bool:
	var ls: Script = load("res://scripts/look/LookSwitch.gd") as Script if ResourceLoader.exists("res://scripts/look/LookSwitch.gd") else null
	if ls == null:
		print("  look: no LookSwitch")
		return false
	return bool(ls.call("pick", kind, set_id, false))


## w8-mischief: the notebook's pranks for a shot, without doing the prank by hand. what: "react" plays the reaction of
## prank `id` (PrankReactions.play, nothing ticked off: bam_chuong gets a resident at the first intercom, bam_het_tang
## the lift, cat_duoi a guard ahead), "reset" starts a fresh profile file in the sandbox (no line done, nothing paid),
## "info" logs the bubbles and actors, "clear" frees the joke actors, "mark" ticks lines off quietly (`id` = a comma
## list), "lift" opens the lift panel with a few floors lit (`id` = floor indexes), "lift_close"; w10-mischief2: "page"
## picks the Sổ tay tab the phone page shows next (`id` = be6 | street | campus; NotebookPage.sub_page).
func op_prank(_s: Dictionary, what: String, id: String = "") -> bool:
	var book: MischiefBook = roam.get_node_or_null("MischiefBook") as MischiefBook if roam else null
	if book == null:
		print("  prank: no MischiefBook")
		return false
	match what:
		"react":
			var ctx: Dictionary = {}
			if id == "bam_het_tang":
				ctx["at"] = BE6Site.lift(roam)
			elif id == "bam_chuong":
				ctx["resident"] = PrankReactions.resident(book, BE6Site.intercoms(roam)[0], true, true)
			elif id == "cat_duoi" and book.wanted():   # a guard 6 m ahead of the player, so his radio line is in view
				var o: Officer = book.wanted().spawn_officer("guard", book.ppos() + EmoteEffects.facing(book.player()) * 6.0)
				ctx["officers"] = [o] if o else book.wanted().officers()
			PrankReactions.play(book, id, ctx)
			return true
		"reset":
			Progress.path = "user://shots_w8_mischief_profile.cfg"
			for ext: String in ["", SaveFile.TMP_EXT, SaveFile.BAK_EXT]:   # the .bak too: SaveFile recovers from it
				if FileAccess.file_exists(Progress.path + ext):
					DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path + ext))
			Progress.reload_file()
			return true
		"info":   # the log: the bubbles showing and where, the joke actors
			var cam: Camera3D = roam.get_viewport().get_camera_3d()
			print("  camera %s at %s" % [str(cam.get_path()) if cam else "none", str(cam.global_position) if cam else "-"])
			for b: Label3D in book._bubbles:
				if b.visible:
					var seen: String = "-"
					if cam:
						seen = "in frustum %s, on screen %s" % [str(cam.is_position_in_frustum(b.global_position)),
							str(cam.unproject_position(b.global_position))]
					print("  bubble '%s' at %s (%s)" % [b.text, str(b.global_position), seen])
			for a: Node3D in book.actors():
				print("  actor %s at %s" % [a.name, str(a.global_position)])
			print("  player at %s" % str(book.ppos()))
			print("  cards %d (queued %d, showing %s), quiet %s, armed %s" % [book.cards.size(), book._card_queue.size(),
				str(book.card_visible()), str(HudSlots.quiet()), str(book.armed())])
			return true
		"clear":   # the joke actors, pending lines and bubbles of the last shot gone
			book._later.clear()
			for i: int in range(book._actors.size() - 1, -1, -1):
				book._free_actor(i)
			for b: Label3D in book._bubbles:
				b.visible = false
			return true
		"mark":   # notebook lines done (a comma list), the rewards they reach unlocked; no card, no reaction
			for p: String in id.split(",", false):
				Progress.mark("prank", p)
			book._rewards()
			return true
		"page":
			NotebookPage.sub_page = id if id in MischiefBook.PAGES else "be6"
			return true
		"lift", "lift_close":
			var d: Variant = book.detector("bam_het_tang")
			if d == null:
				print("  prank: no lift detector")
				return false
			if what == "lift_close":
				if d.panel and is_instance_valid(d.panel):
					d.panel.close()
				return true
			d.open_panel()
			for f: String in id.split(",", false):
				d.panel.press_floor(int(f))
			return true
	print("  prank: unknown '%s'" % what)
	return false
# ---------------------------------------------------------------------------------------------------------------
# W9 hearing: the disciplinary hearing, the end summary, the KẾT THÚC tab with hints
# ---------------------------------------------------------------------------------------------------------------
## The hearing (StoryHearing) for a sample state (evidence ids, the bribe taken or not), stepped by hand: every claim
## the state can refute is answered right until claim `upto` (0-based) comes up; then `present` shows its right card
## (the BÁC BỎ! stamp), and the scene runs `secs` more (claim 7 with the bribe: the photo, then the struck card).
func op_hearing(_s: Dictionary, evidence: Array, bribe: bool, upto: int, present: bool = false, secs: float = 0.3) -> bool:
	var st: Dictionary = {"evidence": evidence, "choices": {"bribe": "take" if bribe else "refuse"}}
	var h: StoryHearing = StoryHearing.open(t.root, st, {"manual": true, "audio": false})
	extras.append(h)
	var k: int = 0
	while h.phase != "done" and not (h.index == upto and h.phase in ["claim", "photo"]) and k < 9000:
		if h.phase == "claim" and h.can_break(h.index) and h.t > StoryHearing.ARM_S:
			h.present(String((StoryHearing.CLAIMS[h.index] as Dictionary)["id"]))
		h.step(DT)
		k += 1
	if not (h.phase in ["claim", "photo"]):
		print("  hearing: claim %d never came up (%s)" % [upto, h.phase])
		return false
	if present:
		while h.t <= StoryHearing.ARM_S:
			h.step(DT)
		if not h.present(String((StoryHearing.CLAIMS[upto] as Dictionary)["id"])):
			print("  hearing: claim %d cannot be refuted" % upto)
			return false
	for i: int in range(int(secs / DT)):
		h.step(DT)
	print("  hearing at claim %d, phase %s, refuted %d" % [h.index, h.phase, h.refuted])
	return h.phase != "done"


## The end summary (StoryEndSummary) of ending x for a sample state, over the current scene.
func op_end_summary(_s: Dictionary, x: String, evidence: Array, choices: Dictionary, study: Dictionary = {}, ranks: Dictionary = {}) -> bool:
	var sum := StoryEndSummary.new()
	t.root.add_child(sum)
	extras.append(sum)
	sum.show_for(x, {"evidence": evidence, "choices": choices, "study_ranks": study}, ranks)
	return sum.is_open


## Endings reached (this run's temp unlock file), then ChapterSelect's KẾT THÚC tab rebuilt: the hints and TUA TỚI ĐÓ.
func op_endings_tab(_s: Dictionary, reached: Array) -> bool:
	for x: Variant in reached:
		StoryChapters.record_ending(String(x))
	var cs: Variant = t.scene
	if not (cs is Node) or not (cs as Node).has_method("show_tab"):
		print("  endings: no chapter select")
		return false
	(cs as Node).call("show_tab", "endings")
	return true
