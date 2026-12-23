# File: res://scripts/audio/RoamAmbience.gd
# The city's sound bed (Wave 10 stream sound2, spec 2026-11-17-waves-8-9-master-design.md 15.5). A RoamExtras system:
#   beds      2D loops cross-faded by zone and time of day, updated at 4 Hz: crickets at night everywhere, cicadas on
#             campus by day, birds in the residential blocks by day, lapping water and frogs by the canal (AmbienceSynth,
#             built once on a worker task). Zones from MapData (zone_at): the campus, the mall, the canal, the BE6
#             residential blocks, the road corridor. Optional owner layers (sound effects, not music; silent without the
#             file): user://sfx/amb_city_day (the city wash by day) and user://sfx/amb_walla (a crowd murmur that scales
#             with the pedestrians nearby). LEVELS: one linear level per layer; 0 turns a layer off (a poor synthetic bed
#             is worse than silence).
#   traffic   TRAFFIC_EMITTERS 3D engine loops re-attached every tick to the nearest active vehicles
#             (RoamTraffic.vehicles_near, reading .speed and .kind, no edit there), pitched by speed, a bus an octave
#             down, TRAFFIC_DB at TRAFFIC_RANGE_M. Parented to the vehicle body (no Doppler: recycled vehicles teleport).
#   quiet     everything stops while roam.cine_player != null; -MISSION_DUCK_DB during a story mission; inside the room
#             (home's roam meta "in_room") the beds and the traffic stop and a quiet room tone plays instead.
#   rain      Wave 11: while RainNight.raining() (stream look3's script, read by path: without it the layer is silent) the
#             "rain" bed fades in over the zone's beds, which drop to RAIN_HUSH (crickets, birds and cicadas shelter);
#             inside the room it is heard through the wall (RAIN_INDOORS).
# The 15.7 jokes (the karaoke, the vendor megaphones, the school drum, the animals, the neighbour's radio) hang below
# it as the child AudioJokes when that script exists.
# No _process: one Timer at 4 Hz. Its cost per tick is kept (tick_us_last / tick_us_max) for the reports.
class_name RoamAmbience
extends Node

const POLL_S: float = 0.25
const FADE_S: float = 2.0
const TRAFFIC_EMITTERS: int = 4
const TRAFFIC_RANGE_M: float = 45.0
const TRAFFIC_DB: float = -10.0
const IDLE_DB: float = -6.0
const MISSION_DUCK_DB: float = -10.0
const ENGINE_FILE: String = "res://assets/audio/bike_engine_loop.wav"
## Pitch factor per RoamTraffic kind (0 motorbike, 1 car, 2 bus: an octave down, 3 police bike).
const KIND_PITCH: Array[float] = [1.0, 0.72, 0.5, 1.05]
const ZONES: Array[String] = ["campus", "mall", "canal", "residential", "road"]
const CAMPUS_R: float = 450.0
const MALL_R: float = 190.0
const CANAL_CELL_M: float = 24.0
const WALLA_R: float = 30.0
const WALLA_FULL: int = 12
## Optional owner layers (user://sfx/<name>.ogg | .mp3), sound effects.
const OWNER_LAYERS: Array[String] = ["amb_city_day", "amb_walla"]
## Linear level per layer (0 = off). The bed levels sit well under the music and the gameplay cues.
const LEVELS_DEFAULT: Dictionary = {"crickets": 0.16, "cicadas": 0.11, "birds": 0.14, "water": 0.13, "frogs": 0.1,
	"room": 0.09, "rain": 0.2, "amb_city_day": 0.3, "amb_walla": 0.25}

const RAIN_SCRIPT: String = "res://scripts/look/RainNight.gd"
const RAIN_HUSH: float = 0.25
const RAIN_INDOORS: float = 0.25

## Tests: another script with a static raining() -> bool (read when an ambience enters the tree).
static var rain_script: String = RAIN_SCRIPT
## Tuning and tests: the level table (copy of LEVELS_DEFAULT).
static var levels: Dictionary = LEVELS_DEFAULT.duplicate()

var roam: Node = null
var traffic: Node = null
var md: MapData = null
## zone_at's index (index_map).
var zidx: Dictionary = {}
## layer -> AudioStreamPlayer (beds and owner layers).
var beds: Dictionary = {}
## layer -> current gain (0..1, before LEVELS) and the target of this tick.
var gain: Dictionary = {}
var target: Dictionary = {}
var emitters: Array[AudioStreamPlayer3D] = []
## Vehicle index each emitter rides (-1 = free).
var emitter_on: PackedInt32Array = []
var zone: String = "road"
var night: bool = false
var in_room: bool = false
var quiet_cine: bool = false
var raining: bool = false
var _rain: Script = null
var ducked: bool = false
var jokes: Node = null
var tick_us_last: int = 0
var tick_us_max: int = 0
var ticks: int = 0
## Tests: a fixed listener position (else roam.roam_position()).
var test_pos: Variant = null
var _engine: AudioStream = null
var _streams: Dictionary = {}
var _task: int = -1
var _box: Array = []
var _timer: Timer
var _rng := RandomNumberGenerator.new()


static func attach(r: Node3D) -> Node:
	var a := RoamAmbience.new()
	a.name = "RoamAmbience"
	a.roam = r
	a.traffic = r.get(&"traffic") as Node
	a.md = r.get(&"md") as MapData
	return a


func _ready() -> void:
	_rng.seed = 1010
	_rain = rain_source(rain_script)
	if md == null:
		md = MapData.load_default()
	zidx = index_map(md)
	var bus: StringName = WeaponAudio.bus()
	for layer: String in AmbienceSynth.BEDS + OWNER_LAYERS:
		var p := AudioStreamPlayer.new()
		p.name = "Bed_" + layer
		p.bus = bus
		p.volume_db = -80.0
		add_child(p)
		beds[layer] = p
		gain[layer] = 0.0
		target[layer] = 0.0
	for i: int in TRAFFIC_EMITTERS:
		emitters.append(_new_emitter())
		emitter_on.append(-1)
	_start_build()
	var fx: Node = get_tree().root.get_node_or_null(^"GameFX")
	if fx != null and fx.has_method(&"load_wav"):
		_engine = fx.call(&"load_wav", ENGINE_FILE, true)
	_timer = Timer.new()
	_timer.name = "Tick"
	_timer.wait_time = POLL_S
	_timer.timeout.connect(tick)
	add_child(_timer)
	_timer.start()
	var jp: String = "res://scripts/audio/AudioJokes.gd"
	if ResourceLoader.exists(jp):
		jokes = (load(jp) as GDScript).call(&"make", self)
		if jokes != null:
			add_child(jokes)


func _new_emitter() -> AudioStreamPlayer3D:
	var e := AudioStreamPlayer3D.new()
	e.name = "Engine"
	e.bus = WeaponAudio.bus()
	e.unit_size = 5.0
	e.max_distance = TRAFFIC_RANGE_M
	e.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	add_child(e)
	return e


## The beds on one worker task (and the owner layers' files, read there too).
func _start_build() -> void:
	var names: Array = AmbienceSynth.BEDS + AmbienceSynth.SHOTS   # the jokes' one-shots too (AudioJokes.shot_stream)
	var files: Dictionary = {}
	for l: String in OWNER_LAYERS:
		var f: String = WeaponAudio.owner_file(l)
		if f != "":
			files[l] = f
	_box = [null]
	var box: Array = _box
	_task = WorkerThreadPool.add_task(_build_job(box, names, files), false, "RoamAmbience beds")


static func _build_job(box: Array, names: Array, files: Dictionary) -> Callable:
	return func() -> void:
		var out: Dictionary = AmbienceSynth.build(names)
		for k: String in files.keys():
			var st: AudioStream = CineAudio._load_file(String(files[k]))
			if st != null and "loop" in st:
				st.set("loop", true)
			if st != null:
				out[k] = st
		box[0] = out


## Adopts the beds once the worker finished (block: wait for it; tests and _exit_tree).
func adopt(block: bool = false) -> bool:
	if _task < 0:
		return not _streams.is_empty()
	if not block and not WorkerThreadPool.is_task_completed(_task):
		return false
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_streams = _box[0] if _box[0] is Dictionary else {}
	for k: String in _streams.keys():
		if beds.has(k):
			(beds[k] as AudioStreamPlayer).stream = _streams[k]
	return true


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	for e: AudioStreamPlayer3D in emitters:   # an emitter riding a vehicle goes back to be freed with us
		if is_instance_valid(e) and e.get_parent() != self and e.get_parent() != null:
			e.get_parent().remove_child(e)
			e.free()


# ---------------------------------------------------------------------------
# Zones
# ---------------------------------------------------------------------------
## The zone index of a map: the campus centre, the mall plaza, the residential centre and radius, the canal cells.
static func index_map(m: MapData) -> Dictionary:
	var out: Dictionary = {"campus": Vector2.ZERO, "mall": Vector2(3568.0, -231.0), "res": Vector2(3910.58, -409.06),
		"res_r": 900.0, "canal": {}}
	if m == null:
		return out
	var sc: Variant = m.data.get("scope")
	if sc is Dictionary:
		var vc: Variant = (sc as Dictionary).get("vinhomes_center")
		if vc is Array and (vc as Array).size() >= 2:
			out["res"] = Vector2(float(vc[0]), float(vc[1]))
		out["res_r"] = float((sc as Dictionary).get("vinhomes_radius", 900.0))
	var mp: Variant = m.landmark("mall_plaza")
	if mp is Array and (mp as Array).size() >= 2:
		out["mall"] = Vector2(float(mp[0]), float(mp[1]))
	var cells: Dictionary = out["canal"]
	for w: Dictionary in m.water():
		var pts: Variant = w.get("points", w.get("outer", []))
		if not (pts is Array):
			continue
		var prev: Variant = null
		for q: Variant in pts:
			if not (q is Array) or (q as Array).size() < 2:
				continue
			var p := Vector2(float(q[0]), float(q[1]))
			if prev is Vector2:   # sample the edge every half cell
				var seg: float = (prev as Vector2).distance_to(p)
				var steps: int = maxi(1, int(seg / (CANAL_CELL_M * 0.5)))
				for s: int in steps + 1:
					var c: Vector2 = (prev as Vector2).lerp(p, float(s) / float(steps))
					cells[Vector2i(floori(c.x / CANAL_CELL_M), floori(c.y / CANAL_CELL_M))] = true
			prev = p
	return out


## The zone at a ground point: "campus" | "mall" | "canal" | "residential" | "road".
static func zone_at(idx: Dictionary, p: Vector2) -> String:
	if p.distance_to(idx.get("campus", Vector2.ZERO)) < CAMPUS_R:
		return "campus"
	if p.distance_to(idx.get("mall", Vector2.INF)) < MALL_R:
		return "mall"
	var cells: Dictionary = idx.get("canal", {})
	var ci := Vector2i(floori(p.x / CANAL_CELL_M), floori(p.y / CANAL_CELL_M))
	for dx: int in [-1, 0, 1]:
		for dz: int in [-1, 0, 1]:
			if cells.has(ci + Vector2i(dx, dz)):
				return "canal"
	if p.distance_to(idx.get("res", Vector2.INF)) < float(idx.get("res_r", 0.0)):
		return "residential"
	return "road"


## The script that says whether it rains, or null (not merged, or without a static raining()).
static func rain_source(path: String) -> Script:
	if not ResourceLoader.exists(path):
		return null
	var s: Script = load(path) as Script
	if s != null:
		for m: Dictionary in s.get_script_method_list():
			if String(m["name"]) == "raining" and int(m["flags"]) & METHOD_FLAG_STATIC:
				return s
	return null


## Bed targets (0..1, before LEVELS) for a zone and a time of day (night = the "night" preset, dawn counts as day).
static func bed_targets(z: String, is_night: bool, walla: float = 0.0, has_city: bool = false, rain: bool = false) -> Dictionary:
	var t: Dictionary = {"crickets": 0.0, "cicadas": 0.0, "birds": 0.0, "water": 0.0, "frogs": 0.0, "room": 0.0, "rain": 0.0,
		"amb_city_day": 0.0, "amb_walla": 0.0}
	if is_night:
		t["crickets"] = 0.45 if z == "mall" else 1.0
		if z == "canal":
			t["water"] = 0.8
			t["frogs"] = 1.0
		t["amb_walla"] = walla * 0.5
	else:
		match z:
			"campus":
				t["cicadas"] = 1.0
				t["birds"] = 0.3
			"residential":
				t["birds"] = 1.0
			"canal":
				t["water"] = 1.0
				t["frogs"] = 0.4
				t["birds"] = 0.4
			"mall":
				t["birds"] = 0.15
			_:
				t["birds"] = 0.3
		if has_city and z != "campus":
			t["amb_city_day"] = 0.6 if z == "residential" else 1.0
		t["amb_walla"] = walla
	if rain:
		for l: String in ["crickets", "cicadas", "birds"]:
			t[l] = float(t[l]) * RAIN_HUSH
		t["rain"] = 1.0
	return t


# ---------------------------------------------------------------------------
# Tick (4 Hz)
# ---------------------------------------------------------------------------
func listener() -> Vector3:
	if test_pos is Vector3:
		return test_pos
	if roam != null and is_instance_valid(roam) and roam.has_method(&"roam_position"):
		return roam.call(&"roam_position")
	return Vector3.ZERO


func tick() -> void:
	var t0: int = Time.get_ticks_usec()
	ticks += 1
	adopt(false)
	quiet_cine = roam != null and is_instance_valid(roam) and roam.get(&"cine_player") != null
	in_room = roam != null and is_instance_valid(roam) and bool(roam.get_meta(&"in_room", false))
	ducked = roam != null and is_instance_valid(roam) and roam.has_method(&"story_mission_active") \
		and bool(roam.call(&"story_mission_active"))
	night = roam != null and is_instance_valid(roam) and String(roam.get(&"tod_preset")) == "night"
	raining = _rain != null and bool(_rain.call(&"raining"))
	var pos: Vector3 = listener()
	zone = zone_at(zidx, Vector2(pos.x, pos.z))
	if quiet_cine:
		for l: String in beds.keys():
			gain[l] = 0.0
			_apply_bed(l)
		_traffic_off()
	elif in_room:
		for l2: String in beds.keys():
			target[l2] = 1.0 if l2 == "room" else (RAIN_INDOORS if l2 == "rain" and raining else 0.0)
		_fade_beds()
		_traffic_off()
	else:
		var tg: Dictionary = bed_targets(zone, night, _walla(pos), _streams.has("amb_city_day"), raining)
		for l3: String in beds.keys():
			target[l3] = float(tg.get(l3, 0.0))
		_fade_beds()
		_traffic(pos)
	if jokes != null and jokes.has_method(&"tick"):
		jokes.call(&"tick")
	tick_us_last = Time.get_ticks_usec() - t0
	tick_us_max = maxi(tick_us_max, tick_us_last)


func _walla(pos: Vector3) -> float:
	var sp: Node = roam.get(&"pedestrians") as Node if roam != null and is_instance_valid(roam) else null
	if sp == null or not sp.has_method(&"pedestrians"):
		return 0.0
	var n: int = 0
	for p: Variant in sp.call(&"pedestrians"):
		if p is Node3D and is_instance_valid(p) and (p as Node3D).global_position.distance_squared_to(pos) < WALLA_R * WALLA_R:
			n += 1
	return clampf(float(n) / float(WALLA_FULL), 0.0, 1.0)


func _fade_beds() -> void:
	var step: float = POLL_S / FADE_S
	for l: String in beds.keys():
		gain[l] = move_toward(float(gain[l]), float(target[l]), step)
		_apply_bed(l)


func _apply_bed(l: String) -> void:
	var p: AudioStreamPlayer = beds[l]
	var g: float = float(gain[l]) * float(levels.get(l, 0.0))
	if g <= 0.0005 or p.stream == null:
		if p.playing:
			p.stop()
		p.volume_db = -80.0
		return
	p.volume_db = linear_to_db(g) + (MISSION_DUCK_DB if ducked else 0.0)
	if not p.playing:
		p.play(_rng.randf_range(0.0, maxf(0.0, p.stream.get_length() - 0.5)))


## Layers playing right now (tests, reports).
func playing_layers() -> Array[String]:
	var out: Array[String] = []
	for l: String in beds.keys():
		if (beds[l] as AudioStreamPlayer).playing:
			out.append(l)
	return out


# ---------------------------------------------------------------------------
# Traffic
# ---------------------------------------------------------------------------
func _traffic(pos: Vector3) -> void:
	if traffic == null or not is_instance_valid(traffic) or not traffic.has_method(&"vehicles_near") or _engine == null:
		_traffic_off()
		return
	var vs: Array = traffic.get(&"vehicles")
	var near: Array = traffic.call(&"vehicles_near", pos, TRAFFIC_RANGE_M)
	var p2 := Vector2(pos.x, pos.z)
	var want: Array[int] = []
	var dists: Array[float] = []
	for v: Variant in near:
		var i: int = int(v)
		if i < 0 or i >= vs.size():
			continue
		var c: Object = vs[i]
		if c == null or not bool(c.get(&"active")) or bool(c.get(&"halted")) or float(c.get(&"wreck_t")) >= 0.0:
			continue
		var body: Node3D = c.get(&"body") as Node3D
		if body == null or not is_instance_valid(body):
			continue
		var d: float = p2.distance_squared_to(c.get(&"pos") as Vector2)
		var k: int = 0
		while k < dists.size() and dists[k] <= d:
			k += 1
		dists.insert(k, d)
		want.insert(k, i)
	if want.size() > TRAFFIC_EMITTERS:
		want.resize(TRAFFIC_EMITTERS)
	for s: int in emitter_on.size():
		if emitter_on[s] >= 0 and not (emitter_on[s] in want):
			_emitter_off(s)
	for i2: int in want:
		var s2: int = emitter_on.find(i2)
		if s2 < 0:
			s2 = emitter_on.find(-1)
			if s2 < 0:
				continue
			_emitter_onto(s2, i2, (vs[i2] as Object).get(&"body") as Node3D)
		_emitter_level(s2, vs[i2] as Object)


func _emitter_onto(s: int, idx: int, body: Node3D) -> void:
	var e: AudioStreamPlayer3D = emitters[s]
	if not is_instance_valid(e):
		e = _new_emitter()
		emitters[s] = e
	if e.get_parent() != null:
		e.get_parent().remove_child(e)
	body.add_child(e)
	e.position = Vector3(0.0, 0.6, 0.0)   # placed before play(): no jump from the old vehicle
	e.stream = _engine
	emitter_on[s] = idx
	e.play(_rng.randf_range(0.0, maxf(0.0, _engine.get_length() - 0.1)))


func _emitter_level(s: int, c: Object) -> void:
	var e: AudioStreamPlayer3D = emitters[s]
	if not is_instance_valid(e):
		return
	var spd: float = absf(float(c.get(&"speed")))
	var kind: int = clampi(int(c.get(&"kind")), 0, KIND_PITCH.size() - 1)
	e.pitch_scale = clampf(0.6 + spd / 16.0 * 0.8, 0.55, 1.5) * KIND_PITCH[kind]
	e.volume_db = TRAFFIC_DB + (IDLE_DB if spd < 0.5 else 0.0) + (MISSION_DUCK_DB if ducked else 0.0)


func _emitter_off(s: int) -> void:
	emitter_on[s] = -1
	var e: AudioStreamPlayer3D = emitters[s]
	if is_instance_valid(e):
		e.stop()
		if e.get_parent() != self:
			if e.get_parent() != null:
				e.get_parent().remove_child(e)
			add_child(e)


func _traffic_off() -> void:
	for s: int in emitter_on.size():
		if emitter_on[s] >= 0:
			_emitter_off(s)


func traffic_playing() -> int:
	var n: int = 0
	for s: int in emitter_on.size():
		if emitter_on[s] >= 0 and is_instance_valid(emitters[s]) and emitters[s].playing:
			n += 1
	return n


## Every AudioStreamPlayer / 3D playing under `n` (the voice count of a scene, for the reports).
static func voices(n: Node) -> int:
	var c: int = 0
	if (n is AudioStreamPlayer and (n as AudioStreamPlayer).playing) or (n is AudioStreamPlayer3D and (n as AudioStreamPlayer3D).playing):
		c += 1
	for ch: Node in n.get_children():
		c += voices(ch)
	return c
