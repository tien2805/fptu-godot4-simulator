# File: res://scripts/audio/Footsteps.gd
# The player's footsteps and landings (Wave 8 stream sound, spec 2026-11-17-waves-8-9-master-design.md 15.3).
# Driven by ThirdPersonController.stepped(speed_class) (one emit per stride of floor distance: walk 0.7 m, jog 1.1 m,
# sprint 1.6 m) and landed(kind, drop); no _process, no timer.
#   - free roam: RoamExtras calls attach(roam); the surface comes from MapData, indexed once at attach into 64 m buckets
#     (building footprints = tile, park and pitch areas = grass, the campus areas = tile, else asphalt, in that priority)
#     and cached per 4 m cell;
#   - a scene with one surface (a lair, a stage): Footsteps.attach_to(player, "tile" | "metal" | ..., stealth).
# Four surfaces x four variants, synthesized once per run on a worker (no pack is granted); plus or minus 1 semitone,
# never the same variant twice in a row. Levels walk -18, jog -12, sprint -8 dB; +4 dB in the stealth missions (the
# enemies' noise model becomes audible). Silent while mounted, in cover (move_lock), in a cinematic, or hidden.
# Landings: soft = a double step 70 ms apart, roll = a cloth rustle over a thump, splat = CineAudio "body_fall".
class_name Footsteps
extends Node

const SURFACES: Array[String] = ["asphalt", "tile", "grass", "metal"]
const VARIANTS: int = 4
const LEVEL_DB: Dictionary = {"walk": -18.0, "jog": -12.0, "sprint": -8.0}
const STEALTH_DB: float = 4.0
## A mission script whose file name holds one of these is a stealth mission.
const STEALTH_MISSIONS: Array[String] = ["Stealth", "Sneak", "Stakeout", "Backroom"]
const LAND_DB: Dictionary = {"LAND_SOFT": -12.0, "LAND_ROLL": -8.0, "SPLAT": -4.0}
const DOUBLE_STEP_S: float = 0.07
const BUCKET_M: float = 64.0
const CELL_M: float = 4.0
const CACHE_MAX: int = 4096
const POOL: int = 3
const LOG_MAX: int = 32
## Surface priority when polygons overlap (higher wins).
const PRIO_BUILDING: int = 3
const PRIO_GRASS: int = 2
const PRIO_CAMPUS: int = 1

## Synthesized banks, shared by every instance: surface -> Array[AudioStreamWAV]; "land_roll" -> [AudioStreamWAV].
static var _banks: Dictionary = {}
static var _task: int = -1
static var _box: Array = []

var player: ThirdPersonController = null
var roam: Node = null
var fixed_surface: String = ""
var fixed_stealth: bool = false
## Tests: every sound played as {cue, surface, variant, db, pitch} (the last LOG_MAX).
var played: Array[Dictionary] = []
var steps: int = 0
var skipped: int = 0

var _polys: Array[PackedVector2Array] = []
var _rects: Array[Rect2] = []
var _surf: PackedStringArray = []
var _prio: PackedInt32Array = []
var _buckets: Dictionary = {}   # Vector2i (64 m) -> PackedInt32Array of polygon indices, highest priority first
var _cache: Dictionary = {}     # Vector2i (4 m) -> surface
var _last_variant: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _rng := RandomNumberGenerator.new()


## RoamExtras: the free-roam footsteps (null when the roam has no player).
static func attach(r: Node3D) -> Node:
	var p: ThirdPersonController = r.get(&"player") as ThirdPersonController
	if p == null:
		return null
	var f := Footsteps.new()
	f.name = "Footsteps"
	f.roam = r
	f.player = p
	var md: MapData = r.get(&"md") as MapData
	if md != null:
		f.index_map(md)
	f._hook()
	return f


## A scene with one fixed surface (a lair, a stage, the yard's gantries = "metal"). Parented to the player.
static func attach_to(p: ThirdPersonController, surface: String, stealth: bool = false) -> Footsteps:
	var f := Footsteps.new()
	f.name = "Footsteps"
	f.player = p
	f.fixed_surface = surface if surface in SURFACES else "asphalt"
	f.fixed_stealth = stealth
	p.add_child(f)
	f._hook()
	return f


func _hook() -> void:
	_rng.randomize()
	warm()
	if not player.stepped.is_connected(_on_step):
		player.stepped.connect(_on_step)
	if not player.landed.is_connected(_on_landed):
		player.landed.connect(_on_landed)


func _ready() -> void:
	var bus: StringName = WeaponAudio.bus()
	for i: int in POOL:
		var a := AudioStreamPlayer.new()
		a.bus = bus
		add_child(a)
		_players.append(a)


# ---------------------------------------------------------------------------
# Surface
# ---------------------------------------------------------------------------
## Builds the polygon buckets from MapData once (buildings, park / pitch areas, campus areas).
func index_map(md: MapData) -> void:
	_polys.clear()
	_rects.clear()
	_surf.clear()
	_prio.clear()
	_buckets.clear()
	_cache.clear()
	for b: Dictionary in md.buildings():
		_add_poly(b.get("outer", []), "tile", PRIO_BUILDING)
	for a: Dictionary in md.areas():
		var k: String = String(a.get("kind", ""))
		if k == "park" or k == "pitch":
			_add_poly(a.get("outer", []), "grass", PRIO_GRASS)
		elif k == "campus":
			_add_poly(a.get("outer", []), "tile", PRIO_CAMPUS)
	for key: Vector2i in _buckets.keys():
		var ids: Array = Array(_buckets[key])
		ids.sort_custom(func(x: int, y: int) -> bool: return _prio[x] > _prio[y])
		_buckets[key] = PackedInt32Array(ids)


func _add_poly(pts: Variant, surface: String, prio: int) -> void:
	if not (pts is Array) or (pts as Array).size() < 3:
		return
	var poly: PackedVector2Array = MapData.poly(pts)
	var r := Rect2(poly[0], Vector2.ZERO)
	for v: Vector2 in poly:
		r = r.expand(v)
	var idx: int = _polys.size()
	_polys.append(poly)
	_rects.append(r)
	_surf.append(surface)
	_prio.append(prio)
	for bx: int in range(floori(r.position.x / BUCKET_M), floori(r.end.x / BUCKET_M) + 1):
		for bz: int in range(floori(r.position.y / BUCKET_M), floori(r.end.y / BUCKET_M) + 1):
			var key := Vector2i(bx, bz)
			if not _buckets.has(key):
				_buckets[key] = PackedInt32Array()
			var arr: PackedInt32Array = _buckets[key]
			arr.append(idx)
			_buckets[key] = arr


## The surface under a world position: the fixed one, else the MapData lookup (cached per 4 m cell).
func surface_at(pos: Vector3) -> String:
	if fixed_surface != "":
		return fixed_surface
	var cell := Vector2i(floori(pos.x / CELL_M), floori(pos.z / CELL_M))
	if _cache.has(cell):
		return _cache[cell]
	if _cache.size() >= CACHE_MAX:
		_cache.clear()
	var s: String = _lookup(Vector2((float(cell.x) + 0.5) * CELL_M, (float(cell.y) + 0.5) * CELL_M))
	_cache[cell] = s
	return s


func _lookup(p: Vector2) -> String:
	var key := Vector2i(floori(p.x / BUCKET_M), floori(p.y / BUCKET_M))
	if not _buckets.has(key):
		return "asphalt"
	for i: int in (_buckets[key] as PackedInt32Array):
		if _rects[i].has_point(p) and Geometry2D.is_point_in_polygon(p, _polys[i]):
			return _surf[i]
	return "asphalt"


# ---------------------------------------------------------------------------
# Steps and landings
# ---------------------------------------------------------------------------
func _on_step(speed_class: String) -> void:
	if not audible():
		skipped += 1
		return
	steps += 1
	play_step(surface_at(player.global_position), float(LEVEL_DB.get(speed_class, -12.0)) + (STEALTH_DB if stealth() else 0.0))


func _on_landed(kind: String, _drop: float) -> void:
	if not audible() or not LAND_DB.has(kind):
		return
	var db: float = float(LAND_DB[kind]) + (STEALTH_DB if stealth() else 0.0)
	match kind:
		"LAND_SOFT":
			var s: String = surface_at(player.global_position)
			play_step(s, db)
			get_tree().create_timer(DOUBLE_STEP_S).timeout.connect(func() -> void:
				if is_instance_valid(self):
					play_step(s, db - 2.0))
		"LAND_ROLL":
			if _ready_banks():
				_play(_banks["land_roll"][0], db, 1.0, "land_roll", "", 0)
		"SPLAT":
			_play(CineAudio.sfx("body_fall"), db, 1.0, "body_fall", "", 0)


## false while mounted, in a cinematic, in cover (move_lock) or hidden (the player node not visible).
func audible() -> bool:
	if player == null or not player.visible or player.move_lock:
		return false
	if roam != null:
		if roam.get(&"mounted") == true or roam.get(&"cine_player") != null:
			return false
	return true


## true in a stealth scene: the fixed flag, or a running stealth mission in free roam.
func stealth() -> bool:
	if fixed_stealth:
		return true
	if roam == null:
		return false
	var sr: Variant = roam.get(&"story_roam")
	if sr == null or not is_instance_valid(sr):
		return false
	var m: Variant = (sr as Object).get(&"mission_node")
	if m == null or not is_instance_valid(m) or (m as Object).get_script() == null:
		return false
	return is_stealth_script(((m as Object).get_script() as Script).resource_path)


## true for a stealth mission script (its file name holds Stealth, Sneak, Stakeout or Backroom).
static func is_stealth_script(path: String) -> bool:
	var f: String = path.get_file()
	for w: String in STEALTH_MISSIONS:
		if f.contains(w):
			return true
	return false


## One step on `surface` at `db`: a variant other than the last one, plus or minus 1 semitone.
func play_step(surface: String, db: float) -> void:
	if not _ready_banks():
		return
	var bank: Array = _banks.get(surface, _banks["asphalt"])
	var last: int = int(_last_variant.get(surface, -1))
	var v: int = _rng.randi_range(0, VARIANTS - 1 if last < 0 else VARIANTS - 2)
	if last >= 0 and v >= last:
		v += 1
	_last_variant[surface] = v
	_play(bank[v], db, pow(2.0, _rng.randf_range(-1.0, 1.0) / 12.0), "step", surface, v)


func _play(st: AudioStream, db: float, pitch: float, cue: String, surface: String, v: int) -> void:
	if _players.is_empty() or st == null:
		return
	var a: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	a.stream = st
	a.volume_db = db
	a.pitch_scale = pitch
	a.play()
	if played.size() >= LOG_MAX:
		played.pop_front()
	played.append({"cue": cue, "surface": surface, "variant": v, "db": db, "pitch": pitch})


# ---------------------------------------------------------------------------
# Synthesis (one worker task per run; the banks are shared statics)
# ---------------------------------------------------------------------------
## Starts the synthesis on a worker (once per run).
static func warm() -> void:
	if not _banks.is_empty() or _task >= 0:
		return
	_box = [null]
	var box: Array = _box
	_task = WorkerThreadPool.add_task(func() -> void: box[0] = build_banks(), false, "Footsteps synth")


## Blocks until the banks are built (tests, a scene that needs them at once).
static func wait_warm() -> void:
	warm()
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_banks = _box[0]


static func _ready_banks() -> bool:
	if not _banks.is_empty():
		return true
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_banks = _box[0]
	return not _banks.is_empty()


## Every bank (pure, thread-safe): four surfaces x VARIANTS wavs, plus the roll landing.
static func build_banks() -> Dictionary:
	var out: Dictionary = {}
	for s: String in SURFACES:
		var arr: Array = []
		for v: int in VARIANTS:
			arr.append(CineAudio._to_wav(step_buffer(s, v)))
		out[s] = arr
	out["land_roll"] = [CineAudio._to_wav(_roll_buffer())]
	return out


## The samples of one step (variants change the noise seed and move the bands by a few percent).
static func step_buffer(surface: String, v: int) -> PackedFloat32Array:
	var k: float = 1.0 + 0.05 * float(v - 1)   # 0.95, 1.0, 1.05, 1.1
	var sd: int = 4100 + v * 37 + SURFACES.find(surface) * 1000
	var buf: PackedFloat32Array
	match surface:
		"tile":   # a sharper 8 ms click at 2.5 to 5 kHz
			buf = _bandpass(_burst(0.008, sd, 0.0005, 500.0), 3500.0 * k, 1.4)
			buf = CineAudio._mix([buf, _bandpass(_burst(0.03, sd + 1, 0.0, 160.0), 1200.0, 2.0)])
		"grass":   # 40 ms of soft noise at 400 to 1500 Hz with a slow attack
			buf = _bandpass(_burst(0.04, sd, 0.015, 60.0), 775.0 * k, 0.7)
		"metal":   # 180 Hz and 720 Hz ringing for 60 ms plus a click
			buf = CineAudio._mix([_bandpass(_burst(0.006, sd, 0.0, 600.0), 3000.0, 1.5),
				_scale(CineAudio._tone(0.06, 180.0 * k, 178.0 * k, 0.5, 45.0), 1.0),
				_scale(CineAudio._tone(0.06, 720.0 * k, 716.0 * k, 0.35, 55.0), 1.0)])
		_:   # asphalt, concrete: a 12 ms noise burst band-passed 1.2 to 3 kHz over a 60 Hz thump at -12 dB
			var burst: PackedFloat32Array = _bandpass(_burst(0.012, sd, 0.001, 260.0), 1900.0 * k, 1.05)
			_normalize(burst, 1.0)
			buf = CineAudio._mix([burst, _scale(CineAudio._tone(0.07, 60.0 * k, 48.0, 1.0, 50.0), 0.25)])
	_normalize(buf, 0.8)
	return buf


static func _roll_buffer() -> PackedFloat32Array:
	var rustle: PackedFloat32Array = _bandpass(_burst(0.32, 977, 0.06, 9.0), 1400.0, 0.6)
	_normalize(rustle, 0.5)
	var thump: PackedFloat32Array = CineAudio._mix([_scale(CineAudio._tone(0.14, 75.0, 45.0, 1.0, 28.0), 0.8),
		_bandpass(_burst(0.03, 978, 0.002, 90.0), 900.0, 1.0)])
	var out := PackedFloat32Array()
	out.resize(int(0.4 * CineAudio.SR))
	CineAudio._paste(out, rustle, 0.0, 1.0)
	CineAudio._paste(out, thump, 0.05, 1.0)
	_normalize(out, 0.8)
	return out


## White noise with a linear attack and an exponential decay.
static func _burst(dur: float, sd: int, attack: float, decay: float) -> PackedFloat32Array:
	var n: int = int(dur * CineAudio.SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	for i: int in n:
		var t: float = float(i) / CineAudio.SR
		var env: float = (t / attack if attack > 0.0 and t < attack else exp(-decay * (t - attack)))
		out[i] = rng.randf_range(-1.0, 1.0) * env
	return out


## RBJ band-pass biquad (constant 0 dB peak), centre fc, quality q.
static func _bandpass(x: PackedFloat32Array, fc: float, q: float) -> PackedFloat32Array:
	var w0: float = TAU * fc / CineAudio.SR
	var alpha: float = sin(w0) / (2.0 * q)
	var a0: float = 1.0 + alpha
	var b0: float = alpha / a0
	var b2: float = -alpha / a0
	var a1: float = -2.0 * cos(w0) / a0
	var a2: float = (1.0 - alpha) / a0
	var out := PackedFloat32Array()
	out.resize(x.size())
	var x1: float = 0.0
	var x2: float = 0.0
	var y1: float = 0.0
	var y2: float = 0.0
	for i: int in x.size():
		var y: float = b0 * x[i] + b2 * x2 - a1 * y1 - a2 * y2
		x2 = x1
		x1 = x[i]
		y2 = y1
		y1 = y
		out[i] = y
	return out


static func _scale(x: PackedFloat32Array, g: float) -> PackedFloat32Array:
	for i: int in x.size():
		x[i] *= g
	return x


static func _normalize(x: PackedFloat32Array, peak: float) -> void:
	var m: float = 0.0
	for v: float in x:
		m = maxf(m, absf(v))
	if m > 0.000001:
		_scale(x, peak / m)
