# File: res://scripts/roam/HideSpots.gd
# The hide spots of the wanted ladder (Wave 10 stream world2, spec 2026-11-17-waves-8-9-master-design.md 10.3 "Hide"):
# a RoamExtras system. SPOTS: 40 places (8 on the BE6 grounds, 10 on campus, 22 at the bus stops and stalls), each a
# green wheelie bin, a bush or a trà đá table with stools. The table was computed once on the real map (free floor, off
# the roads, every spot NightRoads.CINE_CLEAR + 1 m clear of every baked cinematic stage, the BE6 ones outside home's
# BE6Site.center() disc and the landmarks' keep-outs, the passing traffic left out), floor height and all, so attach makes
# no physics query. One MultiMesh per kind and part draws them all (a handful of draw calls); bins and tables have a box
# collider.
#   [E] "Núp" (Interact, on foot, only while wanted with stars and nobody is hidden): the player hides (hidden, his
#   process off, the shared HidingSpot's peek camera, mouse look ±45° / ±20°). Entering unseen (no pursuer with line of
#   sight within SEEN_R) makes the lose timer run UNSEEN_K times as fast (WantedDirector.hide_k); entering while seen:
#   found after FOUND_S ("Ra đi em" from the nearest officer) and out. [E] again leaves (the exit point in front). A
#   cinematic or a mission start puts him out. While hidden [F], [M], [P] and [T] are swallowed.
# keepout(m): [Vector2 centre, radius] discs for StreetLayer (props stay off the spots). The ZoneRules child is the
# "Dắt xe" rule (scripts/wanted/ZoneRules.gd). 4 Hz tick; nothing per frame except while hidden (mouse look only).
class_name HideSpots
extends Node3D

const TICK_S: float = 0.25
const USE_R: float = 1.8
const NEAR_R: float = 4.0
const SEEN_R: float = 25.0
const UNSEEN_K: float = 3.0
const FOUND_S: float = 2.0
const KEEP_R: float = 2.2
const TABLE_Z: float = 0.75              # the trà đá table behind the seat (local +Z; the way out is -Z)
const LOOK_K: float = 0.004
const T_HIDE: String = "Núp"
const T_LEAVE: String = "Ra khỏi chỗ núp"
const T_FOUND: String = "Ra đi em"
const T_FOUND_HINT: String = "Bị phát hiện: \"Ra đi em\""
const KINDS: Array[String] = ["bin", "bush", "stool"]
## The peek camera of each kind: [HidingSpot kind, the HidingSpot node's local offset]. The bin: the locker's 1.55 m vent
## peek lowered to just over the rim (1.05 m), looking out. The bush: the stall's 0.3 m door-gap peek raised to 0.75 m
## inside the front of the leaves. The trà đá seat: the desk's back-looking peek at a sitting eye height, over the table.
const PEEK: Dictionary = {
	"bin": ["locker", Vector3(0.0, -0.5, 0.0)],
	"bush": ["stall", Vector3(0.0, 0.45, 0.45)],
	"stool": ["desk", Vector3(0.0, 0.8, -0.3)],
}
## [id, kind, Vector2 map x / z, yaw degrees (the way out, ThirdPersonController convention: 0 = -Z), floor y].
const SPOTS: Array = [
	["be6_1", "bin", Vector2(3969.7, -384.6), 22, 0.00],
	["be6_2", "bush", Vector2(3799.0, -453.2), -158, 0.00],
	["be6_3", "bin", Vector2(3928.1, -527.8), -54, 0.00],
	["be6_4", "stool", Vector2(3842.1, -310.5), -157, 0.00],
	["be6_5", "bush", Vector2(3938.0, -292.2), -158, 0.00],
	["be6_6", "bin", Vector2(4010.5, -475.5), -53, 0.00],
	["be6_7", "bush", Vector2(3849.7, -389.3), 22, 0.00],
	["be6_8", "stool", Vector2(3850.6, -513.0), 22, 0.00],
	["campus_1", "bush", Vector2(31.5, -30.2), 135, 0.00],
	["campus_2", "bin", Vector2(-87.6, -49.3), 151, 0.00],
	["campus_3", "bush", Vector2(60.7, 60.5), 123, 0.00],
	["campus_4", "stool", Vector2(-45.9, -92.5), -90, 0.00],
	["campus_5", "bin", Vector2(80.9, 5.0), -90, 0.00],
	["campus_6", "bush", Vector2(-53.8, -58.4), 138, 0.00],
	["campus_7", "bin", Vector2(83.6, 36.8), -90, 0.00],
	["campus_8", "bush", Vector2(51.1, -2.9), 135, 0.00],
	["campus_9", "stool", Vector2(-68.4, -39.1), 138, 0.00],
	["campus_10", "bin", Vector2(98.2, 21.7), -90, 0.00],
	["stop_1", "stool", Vector2(1965.2, -67.2), 129, 0.00],
	["stop_2", "bin", Vector2(3010.5, 171.2), 66, 0.00],
	["stop_3", "bush", Vector2(3784.9, 442.4), -18, 0.00],
	["stop_4", "stool", Vector2(3136.2, -568.2), -99, 0.00],
	["stop_5", "bin", Vector2(366.3, 579.7), -90, 0.00],
	["stop_6", "bush", Vector2(-159.5, 581.8), -129, 0.00],
	["stop_7", "stool", Vector2(3393.2, -193.7), -24, 0.00],
	["stop_8", "bin", Vector2(2591.5, 227.5), -70, 0.00],
	["stop_9", "bush", Vector2(3513.8, -664.6), -90, 0.00],
	["stop_10", "stool", Vector2(3674.5, 183.2), -63, 0.00],
	["stop_11", "bin", Vector2(3120.3, -68.0), 65, 0.00],
	["stop_12", "bush", Vector2(3917.8, 219.1), 5, 0.00],
	["stop_13", "stool", Vector2(3572.2, -39.4), -63, 0.00],
	["stop_14", "bin", Vector2(302.7, 136.6), 47, 0.00],
	["stop_15", "bush", Vector2(3425.4, -457.1), 78, 0.00],
	["stop_16", "stool", Vector2(1.5, 467.0), 46, 0.00],
	["stop_17", "bin", Vector2(3700.9, -690.0), 8, 0.00],
	["stop_18", "bush", Vector2(3607.9, -464.1), 79, 0.00],
	["stop_19", "stool", Vector2(3235.5, -662.2), 179, 0.00],
	["stop_20", "bin", Vector2(3292.6, -471.8), 76, 0.00],
	["stop_21", "bush", Vector2(3182.6, -183.4), 66, 0.00],
	["stop_22", "stool", Vector2(3000.5, -60.7), -33, 0.00],
]

static var _meshes: Dictionary = {}      # kind -> Array of [Mesh, Transform3D local]

var roam: Node3D = null
var wanted: WantedDirector = null
var player: ThirdPersonController = null
var zones: ZoneRules = null
var spots: Array[Dictionary] = []        # {id, kind, pos: Vector3, yaw: float}
## The spot [E] is offered at: the hidden one, else the nearest within NEAR_R at the last 4 Hz tick (-1: none). One
## Interact entry follows it (not one per spot: Interact.best walks every entry at the HUD cadence).
var near_i: int = -1
var iid: int = 0
var hidden_i: int = -1
var hides: int = 0
var found_n: int = 0
var peek: HidingSpot = null
var _t: float = 0.0
var _found_t: float = -1.0


static func attach(r: Node3D) -> Node:
	if r == null or r.get("player") == null or not (r.get("wanted") is WantedDirector):
		return null
	var h := HideSpots.new()
	h.name = "HideSpots"
	h.roam = r
	r.add_child(h)
	h._setup()
	return h


## The hide spots of a roam, or null (the zone rule: ZoneRules.of(roam)).
static func of(r: Node) -> HideSpots:
	if r == null:
		return null
	return r.get_node_or_null("HideSpots") as HideSpots


## Keep-out discs for StreetLayer: one per spot.
static func keepout(_m: MapData) -> Array:
	var out: Array = []
	for row: Array in SPOTS:
		out.append([row[2] as Vector2, KEEP_R])
	return out


func _setup() -> void:
	wanted = roam.get("wanted")
	player = roam.get("player") as ThirdPersonController
	for i: int in SPOTS.size():
		var row: Array = SPOTS[i]
		var q: Vector2 = row[2]
		var y: float = float(row[4]) if row.size() > 4 else 0.0
		var d := {"id": String(row[0]), "kind": String(row[1]), "pos": Vector3(q.x, y, q.y), "yaw": deg_to_rad(float(row[3]))}
		spots.append(d)
	iid = Interact.add(self, func() -> Variant: return spots[near_i]["pos"] if near_i >= 0 else null, USE_R,
			func() -> String: return _label(near_i), func() -> void: toggle(near_i))
	_build()
	peek = HidingSpot.make("locker", Transform3D.IDENTITY)
	peek.name = "HidePeek"
	add_child(peek)
	zones = ZoneRules.new()
	zones.name = "ZoneRules"
	add_child(zones)
	zones.setup(roam, wanted)


func _label(i: int) -> String:
	if i < 0:
		return ""
	if hidden_i == i:
		return T_LEAVE
	if hidden_i >= 0 or wanted == null or wanted.stars <= 0 or wanted.state != "free":
		return ""
	return T_HIDE


## [E] at spot i: hide, or leave when hidden there.
func toggle(i: int) -> void:
	if i < 0:
		return
	if hidden_i == i:
		leave(false)
	else:
		hide_in(i)


## Hides the player in spot i (wanted, on foot, free state, no cinematic or mission). false when refused.
func hide_in(i: int) -> bool:
	if hidden_i >= 0 or i < 0 or i >= spots.size() or wanted == null or wanted.stars <= 0 or wanted.state != "free":
		return false
	if bool(roam.get("mounted")) or ZoneRules.busy(roam):
		return false
	var s: Dictionary = spots[i]
	var close_seen: bool = wanted.seen_within(SEEN_R)
	hidden_i = i
	near_i = i
	hides += 1
	wanted.hidden = true
	wanted.hide_k = 1.0 if close_seen else UNSEEN_K
	wanted.seen = false
	_found_t = FOUND_S if close_seen else -1.0
	var pos: Vector3 = s["pos"]
	var yaw: float = float(s["yaw"])
	var pk: Array = PEEK[String(s["kind"])]
	peek.kind = String(pk[0])
	var b := Basis(Vector3.UP, yaw)
	peek.transform = Transform3D(b, pos + b * (pk[1] as Vector3))
	peek.peek_reset()
	if player:
		player.velocity = Vector3.ZERO
		player.teleport(pos, yaw)
		player.visible = false
		player.process_mode = Node.PROCESS_MODE_DISABLED
	peek.peek_cam.make_current()
	return true


## Out of the spot to the exit point in front of it. found: an officer found him ("Ra đi em").
func leave(found: bool) -> void:
	if hidden_i < 0:
		return
	var s: Dictionary = spots[hidden_i]
	hidden_i = -1
	_found_t = -1.0
	if wanted:
		wanted.hidden = false
		wanted.hide_k = 1.0
	var pos: Vector3 = s["pos"]
	var yaw: float = float(s["yaw"])
	var out := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var at: Vector3 = pos + out * 1.2
	if roam.has_method("free_spot_at"):
		var f: Variant = roam.call("free_spot_at", at, pos.y)
		if not (f is Vector3) and roam.has_method("find_free_spot"):
			f = roam.call("find_free_spot", at, pos.y, 3)
		if f is Vector3:
			at = f
	if player:
		player.process_mode = Node.PROCESS_MODE_INHERIT
		player.visible = true
		player.teleport(at, yaw)
		if player.camera:
			player.camera.make_current()
	if found:
		found_n += 1
		var o: Officer = _nearest_officer(at)
		if o != null:
			o.say(T_FOUND)
		elif roam.has_method("flash_hint"):
			roam.call("flash_hint", T_FOUND_HINT)
		if wanted:
			wanted.last_seen = at


func _find_near() -> void:
	if hidden_i >= 0:
		near_i = hidden_i
		return
	near_i = -1
	if wanted == null or wanted.stars <= 0 or player == null:
		return                               # nobody is after him: no [E] to offer
	var p: Vector3 = player.global_position
	var bd: float = NEAR_R * NEAR_R
	for i: int in spots.size():
		var d: float = p.distance_squared_to(spots[i]["pos"])
		if d < bd:
			bd = d
			near_i = i


func _nearest_officer(p: Vector3) -> Officer:
	var best: Officer = null
	var bd: float = INF
	for v: Variant in wanted.officers():
		var o: Officer = v
		var d: float = o.global_position.distance_to(p)
		if d < bd:
			bd = d
			best = o
	return best


func is_hidden() -> bool:
	return hidden_i >= 0


func _process(delta: float) -> void:
	if _found_t > 0.0:
		_found_t -= delta
		if _found_t <= 0.0:
			leave(true)
	_t -= delta
	if _t > 0.0:
		return
	_t = TICK_S
	tick()


## The 4 Hz step (tests call it): a cinematic or a mission puts him out of the spot; the spot [E] follows; the zone rule.
func tick() -> void:
	if hidden_i >= 0:
		if ZoneRules.busy(roam) or wanted == null or wanted.state != "free":
			leave(false)
	_find_near()
	if zones:
		zones.tick()


func _unhandled_input(event: InputEvent) -> void:
	if hidden_i < 0:
		return
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		peek.peek_look(-mm.relative.x * LOOK_K, -mm.relative.y * LOOK_K)
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey):
		return
	var k: InputEventKey = event
	if not k.pressed or k.echo:
		return
	match k.physical_keycode:
		KEY_E:
			leave(false)
			get_viewport().set_input_as_handled()
		KEY_F, KEY_M, KEY_P, KEY_T:
			get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if hidden_i >= 0 and player != null and is_instance_valid(player):
		player.process_mode = Node.PROCESS_MODE_INHERIT
		player.visible = true
	Interact.clear(self)


# ---------------------------------------------------------------------------
# The props: one MultiMesh per kind and part, colliders for the bins and tables
# ---------------------------------------------------------------------------
func _build() -> void:
	_shared()
	var by_kind: Dictionary = {}
	for i: int in spots.size():
		var k: String = spots[i]["kind"]
		if not by_kind.has(k):
			by_kind[k] = []
		(by_kind[k] as Array).append(i)
	for k: String in by_kind.keys():
		var idx: Array = by_kind[k]
		var parts: Array = _meshes[k]
		for pi: int in parts.size():
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = parts[pi][0]
			mm.instance_count = idx.size()
			for j: int in idx.size():
				var s: Dictionary = spots[int(idx[j])]
				var xf := Transform3D(Basis(Vector3.UP, float(s["yaw"])), s["pos"])
				mm.set_instance_transform(j, xf * (parts[pi][1] as Transform3D))
			var mi := MultiMeshInstance3D.new()
			mi.name = "Hide_%s_%d" % [k, pi]
			mi.multimesh = mm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if k == "bush" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			add_child(mi)
		if k == "bush":
			continue
		for j: int in idx.size():
			var s2: Dictionary = spots[int(idx[j])]
			var body := StaticBody3D.new()
			body.name = "HideBody_%s" % String(s2["id"])
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.6, 1.0, 0.72) if k == "bin" else Vector3(0.62, 0.5, 0.62)
			cs.shape = box
			cs.position = Vector3(0.0, box.size.y * 0.5, 0.0 if k == "bin" else TABLE_Z)
			body.add_child(cs)
			body.transform = Transform3D(Basis(Vector3.UP, float(s2["yaw"])), s2["pos"])
			add_child(body)


static func _mat(c: Color, rough: float = 0.75) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


static func _box(size: Vector3, m: Material) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	b.material = m
	return b


static func _cyl(r: float, h: float, m: Material, seg: int = 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	c.material = m
	return c


## The shared meshes: the green wheelie bin (body, lid, wheels), the bush (two leafy blobs), the trà đá set (a low blue
## table, three red stools, a glass of iced tea).
static func _shared() -> void:
	if not _meshes.is_empty():
		return
	var green := _mat(Color("#2E7D32"), 0.6)
	var lid := _mat(Color("#1E5E24"), 0.55)
	var black := _mat(Color("#1B1B1F"), 0.9)
	var leaf := _mat(Color("#3E7B3A"), 0.95)
	var leaf2 := _mat(Color("#4F9446"), 0.95)
	var blue := _mat(Color("#2F6FD6"), 0.5)
	var red := _mat(Color("#D63031"), 0.5)
	var tea := _mat(Color("#C9853A"), 0.2)
	var wheel_xf := Transform3D(Basis(Vector3(0.0, 0.0, 1.0), PI * 0.5), Vector3(0.0, 0.1, 0.33))
	_meshes["bin"] = [
		[_box(Vector3(0.58, 0.92, 0.7), green), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0))],
		[_box(Vector3(0.64, 0.06, 0.78), lid), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.99, 0.02))],
		[_cyl(0.1, 0.66, black, 8), wheel_xf],
	]
	var blob := SphereMesh.new()
	blob.radius = 0.8
	blob.height = 1.3
	blob.radial_segments = 10
	blob.rings = 5
	blob.material = leaf
	var blob2 := SphereMesh.new()
	blob2.radius = 0.5
	blob2.height = 0.9
	blob2.radial_segments = 8
	blob2.rings = 4
	blob2.material = leaf2
	var tuft := SphereMesh.new()
	tuft.radius = 0.3
	tuft.height = 0.5
	tuft.radial_segments = 8
	tuft.rings = 4
	tuft.material = leaf2
	# the main blob round the hidden player (its back faces are culled, so the peek camera inside sees out), a second
	# blob to the right, two front tufts that frame the peek
	_meshes["bush"] = [
		[blob, Transform3D(Basis.IDENTITY.scaled(Vector3(1.1, 1.0, 0.9)), Vector3(0.0, 0.62, 0.1))],
		[blob2, Transform3D(Basis.IDENTITY, Vector3(0.7, 0.5, 0.2))],
		[tuft, Transform3D(Basis.IDENTITY, Vector3(-0.42, 0.55, -0.62))],
		[tuft, Transform3D(Basis.IDENTITY.scaled(Vector3(0.9, 0.8, 0.9)), Vector3(0.36, 0.98, -0.58))],
	]
	# the trà đá set: the seat stool at the spot, the low table behind it (TABLE_Z), two more stools across, a glass
	var stool := _cyl(0.15, 0.26, red, 8)
	_meshes["stool"] = [
		[_box(Vector3(0.62, 0.05, 0.62), blue), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.47, TABLE_Z))],
		[_box(Vector3(0.5, 0.45, 0.5), blue), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.225, TABLE_Z))],
		[stool, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.13, 0.0))],
		[stool, Transform3D(Basis.IDENTITY, Vector3(0.62, 0.13, TABLE_Z + 0.45))],
		[stool, Transform3D(Basis.IDENTITY, Vector3(-0.55, 0.13, TABLE_Z + 0.55))],
		[_cyl(0.035, 0.1, tea, 6), Transform3D(Basis.IDENTITY, Vector3(0.12, 0.545, TABLE_Z - 0.12))],
		[_cyl(0.035, 0.1, tea, 6), Transform3D(Basis.IDENTITY, Vector3(-0.14, 0.545, TABLE_Z + 0.1))],
	]
