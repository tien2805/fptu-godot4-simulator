# File: res://tests/test_decor_shop.gd
# Headless test of "Chợ mạng Chốt Đơn" and the speakers (Wave 11 stream shops2, spec 13.3), the room on a stand-in roam:
#   the catalogue  sixteen things, 4 400 together, each with a place and a name of its own in RoomDecor.KNOWN;
#   buying         every item once at its price, in its slot at once; short wallet, failed write, twice;
#   the room       the tablet's [E] opens the panel (not outside, not wanted), the full room builds (glow, lights, fan,
#                  colliders, the old chair gone), the shelf counts the keepsakes only, the da_cau lies on it;
#   the speakers   [E] only once bought; off -> each station with a song -> off through MusicDirector; no owner's track =
#                  silence and a line; off when he leaves.
# Run:  bash tools/gdtest.sh tests/test_decor_shop.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")


class Hero extends Node3D:
	var controls_enabled: bool = true
	func teleport(at: Vector3, _yaw: float) -> void:
		global_position = at


class Wanted extends Node:
	var stars: int = 0
	var state: String = "free"
	var seen: bool = false


class Roam extends Node3D:
	var player: Node3D
	var wanted: Node
	var bike: Node3D = null
	var mounted: bool = false
	var cine_player: Object = null
	var tod_preset: String = "noon"
	var hint: String = ""
	var music_calls: int = 0
	func flash_hint(t: String) -> void:
		hint = t
	func roam_music() -> void:
		music_calls += 1
		var fx: Node = get_node_or_null("/root/GameFX")
		if fx:
			fx.call("music_play", "roam_day", 0.15)


class Host extends Node:
	var u: ShopUI
	func ui() -> ShopUI:
		return u


var fails: Array[String] = []
var roam: Roam
var room: HomeRoom
var dc: RoomDecor
var ui: ShopUI


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	else:
		print("  ok   ", msg)
	return ok


func _initialize() -> void:
	print("== test_decor_shop")
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"]]:
		if not root.has_node(pair[0]):
			var n: Node = (load(pair[1]) as Script).new()
			n.name = pair[0]
			root.add_child(n)
	Progress.path = TmpUser.file("decor_profile.cfg")
	Progress.reset_for_test()
	call_deferred("_run")


func _run() -> void:
	roam = Roam.new()
	roam.name = "FreeRoam"
	roam.player = Hero.new()
	roam.add_child(roam.player)
	roam.wanted = Wanted.new()
	roam.add_child(roam.wanted)
	root.add_child(roam)
	var host := Host.new()
	host.name = "ShopHost"
	roam.add_child(host)
	ui = ShopUI.new()
	host.u = ui
	host.add_child(ui)
	room = HomeRoom.new()
	roam.add_child(room)
	room.setup(roam)
	dc = room.decor as RoomDecor
	await process_frame
	_catalogue()
	await _buying()
	await _in_room()
	await _speakers()
	_finish()


func _catalogue() -> void:
	print("-- the catalogue")
	var total: int = 0
	var places: bool = true
	for it: Dictionary in DecorShop.ITEMS:
		total += int(it["price"])
		var id: String = it["id"]
		if not RoomDecor.KNOWN.has(id) or String(RoomDecor.KNOWN[id][3]) == "" or String(it["desc"]) == "":
			places = false
			print("    no place, name or line: ", id)
	_check(DecorShop.ITEMS.size() == 16 and total == 4400, "sixteen things, 4 400 together (%d, %d)" % [DecorShop.ITEMS.size(), total])
	_check(places, "each has a place, a name and a line")


func _buying() -> void:
	print("-- buying")
	var sm: Node = root.get_node("StageManager")
	sm.set("wallet", 99)
	_check(DecorShop.buy("decor.poster_coc") == ShopUI.T_SHORT and not Progress.has("decor.poster_coc"), "a short wallet buys nothing")
	sm.set("wallet", 5000)
	ShopUI.assume_writable = true
	Progress.fail_writes = true
	_check(DecorShop.buy("decor.poster_coc") == ShopUI.T_NOSAVE and Progress.wallet() == 5000 and not Progress.has("decor.poster_coc"), "a failed write costs nothing")
	Progress.fail_writes = false
	ShopUI.assume_writable = false
	room.enter_room()
	var bad: Array[String] = []
	for it: Dictionary in DecorShop.ITEMS:
		var id: String = it["id"]
		var w: int = Progress.wallet()
		var why: String = DecorShop.buy(id, room)
		await process_frame
		if why != "" or w - Progress.wallet() != int(it["price"]) or not dc.slots.has(id) \
				or (dc.slots[id]["pos"] as Vector3) != RoomDecor.KNOWN[id][1] or not bool(dc.slots[id]["known"]):
			bad.append(id)
	_check(bad.is_empty() and Progress.wallet() == 600, "every item once at its price, in its slot at once (%s)" % ", ".join(bad))
	_check(DecorShop.buy("decor.be_ca") == DecorShop.T_HAVE and Progress.wallet() == 600, "nothing is sold twice")
	ShopHost.register_groups()
	var row: Dictionary = {}
	for g: Dictionary in Progress.completion()["groups"]:
		if String(g["id"]) == "room":
			row = g
	_check(int(row.get("done", 0)) == 16 and int(row.get("total", 0)) == 16, "the completion page counts 16/16 (%s)" % str(row))
	Progress.reset_for_test()
	_check(DecorShop.ids().all(func(i: String) -> bool: return Progress.has(i)), "all of it comes back from the file")


func _in_room() -> void:
	print("-- the room")
	_check(dc.count() == 16 and dc.shelf_text() == RoomDecor.T_EMPTY, "bought things are no keepsakes: the shelf is still empty")
	Progress.unlock(RoomDecor.DA_CAU, true)
	await process_frame
	await process_frame
	_check(dc.slots.has(RoomDecor.DA_CAU) and dc.shelf_text().begins_with("Kỷ vật trong phòng: 1 món"), "the da_cau of story 8 lies on the shelf (%s)" % dc.shelf_text())
	_check(dc.mesh != null and dc.mesh.mesh.get_surface_count() == 1, "one merged mesh for the solid parts")
	_check(dc.find_child("FanBlades", false, false) != null and dc.find_child("Neon", false, false) != null and dc.find_child("DecorBody", false, false) != null, "fan blades, neon, colliders")
	var chair: Node3D = room.room_root.get_node("DeskChair") as Node3D
	_check(chair != null and not chair.visible, "the gaming chair replaces the old one")
	var a: MeshInstance3D = dc.find_child("Fairy0", false, false) as MeshInstance3D
	var was: bool = a.visible
	var flips: int = 0
	for i: int in 8:
		room.tick()
		if a.visible != was:
			flips += 1
			was = a.visible
	_check(flips == 4 and a.visible != (dc.find_child("Fairy1", false, false) as MeshInstance3D).visible, "the string lights swap twice a second (%d in 2 s)" % flips)
	var body_box: AABB = RoomBuilder.room_box().grow(0.02)
	_check(body_box.encloses(dc.mesh.mesh.get_aabb()), "everything is inside the room (%s)" % str(dc.mesh.mesh.get_aabb()))
	var e: Dictionary = Interact.best(RoomBuilder.fixture_point("market"), false, roam)
	_check(String(e.get("label", "")) == DecorShop.T_USE, "[E] at the tablet reads Chợ mạng (%s)" % e.get("label", ""))
	_check(room.use_market() and ui.rows.size() == 16 and ui.title == DecorShop.T_TITLE, "it opens the catalogue")
	ui.close()
	roam.wanted.set("stars", 1)
	_check(not room.use_market() and roam.hint == HomeRoom.T_MARKET_WANTED, "not while wanted")
	roam.wanted.set("stars", 0)


func _speakers() -> void:
	print("-- the speakers")
	var at: Vector3 = RoomBuilder.origin_xf() * HomeRoom.SPEAKER_AT
	_check(String(Interact.best(at, false, roam).get("label", "")) == HomeRoom.T_SPEAKER_ON, "[E] at the speakers")
	var all_beats: Array = []
	room.test_beats = all_beats
	room.test_endings = []
	var md: MusicDirector = root.get_node("GameFX").get("music")
	MusicDirector.test_streams = {}
	var old_dir: String = CineAudio.test_music_dir
	CineAudio.test_music_dir = TmpUser.file("no_music")
	room.use_speaker()
	_check(room.speaker_station == "" and roam.hint == RadioData.T_NO_SONG, "no owner's track: silence, and it says so")
	# two songs of two stations that are on the air from the start
	var slots: Array[String] = []
	var stations: Array[String] = []
	for st: Dictionary in RadioData.stations(all_beats, []):
		var l: Array[String] = RadioData.unlocked(String(st["id"]), all_beats, [])
		if not l.is_empty() and slots.size() < 2 and not slots.has(l[0]):
			slots.append(l[0])
			stations.append(String(st["id"]))
	for s: String in slots:
		var w := AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_8_BITS
		w.mix_rate = 8000
		var data := PackedByteArray()
		data.resize(8000 * 20)
		w.data = data
		MusicDirector.test_streams[s] = w
	if _check(slots.size() >= 1, "songs on the air from the start (%s)" % ", ".join(slots)):
		room.use_speaker()
		_check(room.speaker_station != "" and md.slot == room.speaker_slot() and md.slot.begins_with(MusicDirector.RADIO_PREFIX), "on: the first station's song through the MusicDirector (%s)" % md.slot)
		_check(String(Interact.best(at, false, roam).get("label", "")) == room.speaker_text() and room.speaker_text() != HomeRoom.T_SPEAKER_ON, "[E] now names the station (%s)" % room.speaker_text())
		md.play("roam_night", 0.0)
		room.tick()
		_check(md.slot == room.speaker_slot(), "something else put the roam track on: the song comes back")
		var n: int = 0
		while room.speaker_station != "" and n < 20:
			room.use_speaker()
			n += 1
		_check(room.speaker_station == "" and n >= 1 and roam.hint == HomeRoom.T_SPEAKER_OFF and md.slot == "roam_day", "after the last station: off, the roam's music again (%d)" % n)
		room.use_speaker()
		var calls: int = roam.music_calls
		room.leave_room()
		_check(room.speaker_station == "" and roam.music_calls == calls + 1, "leaving the room turns it off")
	MusicDirector.test_streams = {}
	CineAudio.test_music_dir = old_dir
	_check(String(Interact.best(at, false, roam).get("label", "")) == "", "no [E] outside the room")
	await process_frame


func _finish() -> void:
	var md: MusicDirector = root.get_node("GameFX").get("music")
	if md != null:
		md.stop(false)
	roam.free()
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS test_decor_shop")
		quit(0)
	else:
		print("FAIL test_decor_shop: %d" % fails.size())
		for f: String in fails:
			print("  - ", f)
		quit(1)
