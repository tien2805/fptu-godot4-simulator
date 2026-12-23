# File: res://tests/test_photo_spots.gd
# Wave 11 stream move (spec 11.6): the ten photo spots and the phone camera in the real FreeRoam (no crowd).
#   A. the table: ten ids, names and captions, a keep-out disc round each (StreetLayer.KEEPOUT_SCRIPTS asks for them);
#   B. the places: dry free floor off the carriageways, a clear line to the landmark, no collider; CINE_CLEAR m from every
#      baked cinematic stage point, the BE6 / campus ones instead outside every stage box and keep-clear circle;
#   C. the camera: [E] raises it (he stands still, combat off), off the landmark "off", moving "blur", steady and centred
#      "clear": +50 CV and [done] photo once, a second picture pays nothing; the phone down restores everything;
#      with a gun in the hand the button takes the picture only: no shot, no wheel, the gun put away;
#   D. a cinematic hides the spots before its first frame and lowers the phone; a mission lowers it; none while mounted;
#   E. the album: a picture is saved small under album_dir and read back; headless nothing is written;
#   F. the "Hồ sơ" page has the group and its list.
# Run:  bash tools/gdtest.sh tests/test_photo_spots.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")

var fails: Array[String] = []
var fr: Node3D
var p: ThirdPersonController
var ps: PhotoSpots
var cam: PhoneCamera


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("FAIL: ", msg)
	else:
		print("ok: ", msg)


func _initialize() -> void:
	Engine.max_fps = 0
	print("--- TEST PHOTO SPOTS ---")
	Progress.path = TmpUser.file("photo_profile.cfg")
	Progress.reset_for_test()
	PhoneCamera.album_dir = TmpUser.dir("album")
	_run.call_deferred()


func frames(n: int) -> void:
	for i: int in n:
		await process_frame


func ticks(n: int) -> void:
	for i: int in n:
		await physics_frame


func _run() -> void:
	_table()
	fr = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate()
	fr.set("crowd_enabled", false)
	root.add_child(fr)
	for i: int in 200:                       # the street layer builds behind it
		await physics_frame
	p = fr.get("player")
	ps = fr.get_node_or_null(^"PhotoSpots") as PhotoSpots
	_check(ps != null, "RoamExtras attaches the spots")
	if ps != null:
		cam = ps.camera
		_places()
		await _camera()
		await _armed()
		await _clean()
		await _stops()
		_album()
		await _page()
	print("SUCCESS" if fails.is_empty() else "FAIL: %d (%s)" % [fails.size(), ", ".join(fails)])
	fr.free()
	PhoneCamera.album_dir = PhoneCamera.ALBUM_DIR
	TmpUser.cleanup()
	quit(0 if fails.is_empty() else 1)


func _table() -> void:
	var ids: Dictionary = {}
	var words: bool = true
	for s: Dictionary in PhotoSpots.SPOTS:
		ids[String(s["id"])] = true
		words = words and String(s["name"]) != "" and String(s["caption"]) != "" and not String(s["caption"]).contains("…")
	_check(PhotoSpots.SPOTS.size() == 10 and ids.size() == 10 and words, "ten spots with their own id, name and caption")
	var ko: Array = PhotoSpots.keepout(null)
	var all: bool = ko.size() == 10
	for i: int in ko.size():
		all = all and (ko[i][0] as Vector2) == PhotoSpots.SPOTS[i]["at"] and float(ko[i][1]) >= 2.0
	_check(all and StreetLayer.KEEPOUT_SCRIPTS.has("res://scripts/roam/PhotoSpots.gd"), "a keep-out disc round each, asked for by StreetLayer")


static func stage_box(q: Vector2, grow: float) -> String:
	for sig: String in CineStageBake.TABLE.keys():
		var e: Array = CineStageBake.TABLE[sig]
		if e.size() < 10:
			continue
		var sz: PackedStringArray = sig.split("|")[3].split(",")
		var l: Vector2 = (q - Vector2(float(e[0]), float(e[2]))).rotated(float(e[3]))
		if absf(l.x) < float(sz[0]) * 0.5 + grow and absf(l.y) < float(sz[1]) * 0.5 + grow:
			return sig
	return ""


func _places() -> void:
	var md: MapData = fr.get("md")
	var space: PhysicsDirectSpaceState3D = fr.get_world_3d().direct_space_state
	for i: int in PhotoSpots.SPOTS.size():
		var s: Dictionary = PhotoSpots.SPOTS[i]
		var at: Vector2 = s["at"]
		var why: PackedStringArray = []
		var f: Variant = fr.call("free_spot_at", Vector3(at.x, 0.0, at.y), 0.0)
		if not (f is Vector3):
			why.append("no free floor")
		for r: Dictionary in md.roads():
			if int(r.get("lanes", 0)) <= 0:
				continue
			var pts: PackedVector2Array = MapData.poly(r.get("points", []))
			for k: int in range(pts.size() - 1):
				if Geometry2D.get_closest_point_to_segment(at, pts[k], pts[k + 1]).distance_to(at) < float(r.get("width", 6.0)) * 0.5 + 0.5:
					why.append("on a carriageway")
		var gap: float = INF
		for c: Vector2 in NightRoads.cine_clear_points():
			gap = minf(gap, c.distance_to(at))
		if bool(s.get("near", false)):
			if stage_box(at, 1.0) != "" or gap < BE6Site.KEEP_RADIUS:
				why.append("in a stage box or a keep-clear circle (%s, %.1f m)" % [stage_box(at, 1.0), gap])
		elif gap < NightRoads.CINE_CLEAR:
			why.append("%.1f m from a stage" % gap)
		var eye: Vector3 = ps.points[i] + Vector3(0.0, MissionStakeout.EYE_STAND, 0.0)
		var to: Vector3 = s["target"]
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, to))
		if not hit.is_empty() and (hit["position"] as Vector3).distance_to(to) > float(s["half"]) * 1.5 + 2.0:
			why.append("%s hides it, %.1f m short" % [(hit["collider"] as Node).name, (hit["position"] as Vector3).distance_to(to)])
		_check(why.is_empty(), "%s stands well (%.0f m from its landmark, %.0f m from a stage) %s" % [s["id"], eye.distance_to(to), gap, "; ".join(why)])
	_check(ps.find_children("*", "CollisionObject3D", true, false).is_empty() and ps.find_children("*", "CollisionShape3D", true, false).is_empty(), "nothing of it has a collider")


## Stand at spot i, look at the landmark `off` degrees beside it.
func _aim(i: int, off: float = 0.0) -> void:
	var to: Vector3 = PhotoSpots.SPOTS[i]["target"] as Vector3 - (p.global_position + Vector3(0.0, MissionStakeout.EYE_STAND, 0.0))
	p.yaw = atan2(-to.x, -to.z) + deg_to_rad(off)
	p.pitch = atan2(to.y, Vector2(to.x, to.z).length())


func _at(i: int) -> void:
	p.teleport(ps.points[i] + Vector3(0.0, 0.03, 0.0), 0.0)
	for k: int in 20:
		await physics_frame


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	root.push_input(e, true)


func _camera() -> void:
	await _at(1)
	var best: Dictionary = Interact.best(p.global_position, false, fr)
	_check(String(best.get("label", "")) == PhotoSpots.T_TAKE % String(PhotoSpots.SPOTS[1]["name"]), "[E] offers the picture (%s)" % best.get("label", "-"))
	var c: Object = fr.get("combat")
	var was: bool = bool(c.get("enabled")) if c else true
	_key(KEY_E)
	await frames(2)
	_check(cam.up and p.move_lock and cam.cam.current and not ps.root.visible and (c == null or not bool(c.get("enabled"))), "it raises the phone: he stands, combat off, no ring in the picture")
	_aim(1, 40.0)
	await frames(3)
	_check(cam.shoot() == "off" and cam.guide_text().begins_with("Quay sang phải"), "beside the landmark nothing counts, the finder says where it is")
	_aim(1)
	await frames(2)
	_check(cam.framed() and cam.shoot() == "blur", "just turned: blurred")
	var w0: int = Progress.count("photo")
	await create_timer(MissionStakeout.steady_s() + 0.7).timeout
	_check(cam.framed() and cam.steady() and cam.guide_text() == PhoneCamera.T_READY, "held steady: ready")
	_key(KEY_E)
	await frames(6)
	var id: String = String(PhotoSpots.SPOTS[1]["id"])
	_check(Progress.done("photo", id) and Progress.count("photo") == w0 + 1 and Progress.paid("photo." + id) != "", "clear: ticked and paid (%s)" % ps.last_line)
	_check(PhotoSpots.PAY == 50 and Progress.stat("cv_earned") == 50.0, "50 Cóc Vàng (%s)" % str(Progress.stat("cv_earned")))
	_check(not cam.up and not p.move_lock and p.camera.current and ps.root.visible and (c == null or bool(c.get("enabled")) == was), "the phone is down, everything as before")
	_check(ps.rings[1].material_override == PhotoSpots._mat_done and ps.rings[0].material_override == PhotoSpots._mat_new, "its ring is green now")
	ps.start(1)
	_aim(1)
	await create_timer(MissionStakeout.steady_s() + 0.9).timeout
	_check(cam.shoot() == "clear", "a second picture there")
	await frames(6)
	_check(Progress.stat("cv_earned") == 50.0 and Progress.count("photo") == w0 + 1, "... pays nothing")
	# every landmark can be framed from its spot
	var ok: int = 0
	for i: int in PhotoSpots.SPOTS.size():
		await _at(i)
		ps.start(i)
		_aim(i)
		await frames(2)
		var near: bool = p.global_position.distance_to(ps.points[i]) < 0.6
		ok += int(cam.up and cam.framed() and near)
		if not (cam.up and cam.framed() and near):
			print("  %s: up %s, off %.1f of %.1f deg, %s" % [PhotoSpots.SPOTS[i]["id"], cam.up, cam.off_deg(), cam.allowed_deg(), p.global_position])
		cam.lower()
	_check(ok == 10, "all ten can be framed (%d)" % ok)


## Fix round S1: the camera up with a pistol in the hand.
func _armed() -> void:
	await _at(1)
	var w: WeaponDirector = fr.get("weapons")
	w.equip(WeaponData.Slot.PISTOL)
	w.fire_override = false
	await ticks(3)
	var a0: int = w.ammo[WeaponData.Slot.PISTOL]
	ps.start(1)
	_aim(1)
	w.fire_override = true
	await ticks(12)
	var ew: RadialWheel = fr.get("emote_wheel")
	_key(w.wheel.trigger_key)
	_key(ew.trigger_key)
	await create_timer(0.4).timeout
	_check(cam.up and w.current == WeaponData.Slot.PISTOL and w.ammo[WeaponData.Slot.PISTOL] == a0 and not w.held.visible, "the camera up: the button fires nothing, the gun is put away (%d of %d)" % [w.ammo[WeaponData.Slot.PISTOL], a0])
	_check(w.wheel.is_blocked() and not w.wheel.is_open() and ew.is_blocked() and not ew.is_open(), "... and no wheel opens")
	w.fire_override = false
	await create_timer(MissionStakeout.steady_s() + 0.7).timeout
	w.fire_override = true                   # the click of the picture: held while the phone goes down
	_check(cam.shoot() == "clear", "... it takes the picture")
	await ticks(12)
	_check(not cam.up and w.ammo[WeaponData.Slot.PISTOL] == a0 and w.held.visible and not bool(fr.get_meta(&"mayhem_off", false)), "... which is no shot after it either; the gun is back in the hand")
	w.fire_override = false
	await ticks(2)
	w.fire_override = true
	await ticks(4)
	_check(w.ammo[WeaponData.Slot.PISTOL] == a0 - 1, "the next press fires again (%d)" % w.ammo[WeaponData.Slot.PISTOL])
	w.fire_override = null
	w.equip(WeaponData.Slot.UNARMED)


func _hud_shown() -> int:
	var n: int = 0
	for l: Node in fr.find_children("*", "CanvasLayer", true, false):
		n += int(l.name != "Viewfinder" and (l as CanvasLayer).layer < PhoneCamera.CARD_LAYER and (l as CanvasLayer).scale == Vector2.ONE)
	return n


## Fix round M4, M5, M7: what the finder leaves out, and a phone that goes down before the picture is taken.
func _clean() -> void:
	await _at(5)
	var n0: int = _hud_shown()
	var mark: Node3D = null
	for n: Node in fr.get_children():
		if String(n.name).begins_with("SideSpot_"):
			mark = n
	if mark == null:                         # none stands near here now: a stand-in
		mark = Node3D.new()
		mark.name = "SideSpot_test"
		mark.add_child(MeshInstance3D.new())
		fr.add_child(mark)
	ps.start(5)
	await frames(2)
	var beam: VisualInstance3D = mark.find_children("*", "VisualInstance3D", true, false)[0]
	_check(n0 > 5 and _hud_shown() == 0, "the camera up: the roam's %d HUD layers are out of the way" % n0)
	_check((beam.layers & cam.cam.cull_mask) == 0 and (beam.layers & p.camera.cull_mask) != 0, "it does not see the markers' beams, the walking camera does")
	cam.lower()
	_check(_hud_shown() == n0, "down: every layer is back")
	if mark.name == "SideSpot_test":
		mark.free()
	cam.force_save = true
	for cut: bool in [true, false]:
		ps.start(5)
		_aim(5)
		await create_timer(MissionStakeout.steady_s() + 0.9).timeout
		_check(cam.shoot() == "clear" and cam.saving, "the picture is on its way")
		if cut:
			cam.lower()
		await frames(8)
		_check(Progress.done("photo", String(PhotoSpots.SPOTS[5]["id"])) == not cut and not cam.up and not cam.saving and _hud_shown() == n0,
			"the phone down before the frame: no picture, nothing counts" if cut else "left up: it counts")
	cam.force_save = false


func _stops() -> void:
	await _at(2)
	ps.start(2)
	await frames(2)
	HudSlots.hold(ps)
	await frames(2)
	_check(not cam.up and not p.move_lock, "a mission lowers the phone")
	HudSlots.drop(ps)
	ps.start(2)
	await frames(2)
	var was: bool = cam.up
	var cp := CinePlayer.new()
	fr.set("cine_player", cp)
	fr.add_child(cp)
	_check(was and not cam.up and not ps.root.visible, "a cinematic hides the spots and the phone before its first frame")
	await create_timer(0.4).timeout
	_check(not ps.root.visible, "... and as long as it runs")
	fr.set("cine_player", null)
	if is_instance_valid(cp):
		cp.free()
	await create_timer(0.5).timeout
	_check(ps.root.visible, "... and they are back after it")
	ps.start(2)
	await frames(2)
	p.teleport(p.global_position + Vector3(6.0, 0.2, 0.0), 0.0)
	await frames(3)
	_check(not cam.up and not p.move_lock, "moved away: the phone is down")


func _album() -> void:
	var img := Image.create(1280, 720, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.6, 0.9))
	var path: String = PhoneCamera.save_image(img, "be6")
	var back: Texture2D = PhotoSpots.picture("be6")
	_check(path == PhoneCamera.album_dir + "be6.jpg" and back != null and Vector2i(back.get_size()) == PhoneCamera.PHOTO_SIZE, "a picture is saved small and read back")
	_check(PhotoSpots.picture("rach_ham") == null, "no picture, no texture")
	if DisplayServer.get_name() == "headless":
		_check(not PhoneCamera.may_save() and not FileAccess.file_exists(PhoneCamera.path_of(String(PhotoSpots.SPOTS[1]["id"]))), "headless wrote no picture")
	PhoneCamera.album_dir = PhoneCamera.ALBUM_DIR
	_check(PhoneCamera.ALBUM_DIR == "user://album/" and not PhoneCamera.may_save() and PhotoSpots.picture("be6") == null, "the owner's album is out of reach of a test")
	PhoneCamera.album_dir = TmpUser.dir("album")


func _page() -> void:
	ProfilePage.ensure()
	var has: bool = false
	for g: Dictionary in Progress.groups():
		if String(g.get("id", "")) == "photo":
			has = int(g.get("total", 0)) == 10
	var box := VBoxContainer.new()
	root.add_child(box)
	PhotoSpots.build_list(box, null)
	var text: String = ""
	for n: Node in box.get_children():
		if n is Label:
			text += (n as Label).text + "\n"
	var hints: int = 0
	for i: int in PhotoSpots.SPOTS.size():
		hints += int(text.contains(PhotoSpots.T_AREA % String(PhotoSpots.SPOTS[i]["area"])))
	_check(hints == 8 and PhotoSpots.open_points().size() == 8, "an area hint for each spot not taken yet (%d)" % hints)
	_check(has and text.contains(String(PhotoSpots.SPOTS[1]["name"])) and text.contains("8 điểm"), "the profile page counts them and lists the taken ones")
	await frames(2)                          # (GameFX themes the new labels deferred)
	box.free()
