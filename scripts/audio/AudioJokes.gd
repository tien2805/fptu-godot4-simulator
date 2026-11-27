# File: res://scripts/audio/AudioJokes.gd
# The audio jokes of the open world (Wave 10 stream sound2, spec 2026-11-17-waves-8-9-master-design.md 15.7), a child of
# RoamAmbience ticked by its 4 Hz timer (no _process of its own). Each is a 3D emitter:
#   karaoke    at night beside the real "Trà Đá Cô Sáu Hóng" cart (ShopHost.place_all(roam)["tra_da"], read once ShopHost
#              placed it: its search keeps 46 m off the baked cine stages, so the cart stands across the road, not at
#              BE6Site.stall_tra_da()): a loa kẹo kéo speaker and plastic stools on the cart's side (outside its [E] reach,
#              mirrored when that side is near a cine stage), the owner's loa_keo_keo file through the Karaoke bus (an echo of 0.18 s, feedback 0.5) and a blip
#              "singer" sliding off pitch over it, a feedback squeal now and then; without the owner's file it is silent
#              (no loa buzz, no singer). [E] "Đá loa": record_scratch, the crowd's "ồ", sad_trombone, the song stops for
#              KICK_QUIET_S and the neighbours give chase (one star). Refused under roam.mayhem_blocked().
#   megaphone  by day one vendor walker near the player (a vendor preset, else one walker in VENDOR_EVERY) carries a
#              Megaphone crying the bánh mì or the vé số cry; honk the bike horn at it and it answers with a longer cry.
#   drum       on campus by day the school drum (three hits and a roll) at each class change, CLASS_GAP_S of campus time.
#   animals    a gecko at night now and then, a far dog at night, a rooster at the dawn preset; the bike horn makes the
#              nearest dog answer (GagProps.live_dogs() of stream mischief2 when that script exists, else a far bark).
#   radio      the neighbour's radio: the owner's optional user://sfx/neighbor_radio through the SmallRadio bus from a BE6
#              window by day; silent without the file.
# Silent in a cinematic and in the room, and nothing reacts during a story mission (RoamAmbience's flags).
class_name AudioJokes
extends Node3D

const KARAOKE_R: float = 70.0
const KARAOKE_DB: float = -6.0
const SINGER_DB: float = -14.0
const SQUEAL_DB: float = -16.0
const SQUEAL_GAP: Vector2 = Vector2(25.0, 50.0)
const KICK_R: float = 1.7
const KICK_QUIET_S: float = 120.0
const KICK_HEAT_PAD: float = 0.5
## The speaker beside the cart (cart frame: x the cart's right, -z toward the road where its customer stands).
const SPEAKER_SIDE_M: float = 4.6
## The stools: around a spot behind the speaker (away from the road), this far out.
const STOOL_AT := Vector3(4.2, 0.0, 1.9)
const STOOL_R: float = 1.0
const CART_ID: String = "tra_da"
const STOOLS: int = 4
const VENDOR_R: float = 45.0
const VENDOR_DROP_R: float = 70.0
## The street stream's vendor presets; a walker with no preset at all falls back to one in VENDOR_EVERY by its seed.
const VENDOR_PRESETS: Array[String] = ["ve_so", "ganh_hang"]
const VENDOR_EVERY: int = 5
## The cry rests (spec 15.10, no nagging): CRIES_PER_SPELL cries, then CRY_REST seconds of quiet.
const CRIES_PER_SPELL: int = 3
const CRY_REST: Vector2 = Vector2(30.0, 60.0)
const HONK_R: float = 25.0
const CRY_BANH_MI: String = "Bánh mì Sài Gòn đặc biệt thơm bơ"
const CRY_BANH_MI_LONG: String = "Bánh mì đây, bánh mì Sài Gòn đặc biệt thơm bơ, nóng giòn đây, ai bánh mì không"
const CRY_VE_SO: String = "Vé số đây, vé số mua giùm con tờ vé số"
const CRY_VE_SO_LONG: String = "Vé số đây, xổ chiều nay nè, mua giùm con một tờ đi chú ơi, trúng là đổi đời"
const DRUM_AT := Vector3(-10.0, 6.0, 5.0)
const DRUM_FIRST_S: float = 20.0
const CLASS_GAP_S: float = 150.0
const DRUM_DB: float = -4.0
const GECKO_GAP: Vector2 = Vector2(25.0, 55.0)
const DOG_GAP: Vector2 = Vector2(40.0, 80.0)
const ROOSTER_DB: float = -8.0
const DOG_R: float = 40.0
const NEIGHBOR_FILE: String = "neighbor_radio"
const NEIGHBOR_R: float = 80.0
const NEIGHBOR_DB: float = -10.0
const GAG_PROPS: String = "res://scripts/mischief/GagProps.gd"
const POOL: int = 3
## Softened by "Giảm hù dọa" (the night dogs, the feedback squeal, the gecko in the dark).
const SCARY: Array[String] = ["far_dog", "bark", "squeal", "gecko"]
## Invented words (no real song's line): they only give the blip singer its tones.
const SINGER_LINE: String = "Ly trà đá vỉa hè sao ngọt thế, quạt máy quay đều cả xóm la đà"

var amb: Node = null
var roam: Node = null
var karaoke: Node3D
var speaker: MeshInstance3D
## The karaoke stands beside the cart (false until ShopHost placed it: no karaoke before).
var placed: bool = false
var cart_pos: Vector3 = Vector3.INF
var cart_front: Vector3 = Vector3.INF
var _stools: Array[MeshInstance3D] = []
var song: AudioStreamPlayer3D
var singer: AudioStreamPlayer3D
var neighbor: AudioStreamPlayer3D
var pool: Array[AudioStreamPlayer3D] = []
var megaphone: Megaphone = null
var vendor: Node3D = null
var _cry_base: int = 0
var _rest_until: int = -1
## Counters (tests, reports).
var kicks: int = 0
var drums: int = 0
var geckos: int = 0
var roosters: int = 0
var barks: int = 0
var squeals: int = 0
var honks: int = 0
## Tests: the clock in ms (-1 = Time.get_ticks_msec()), the dog list (Callable -> Array, else GagProps.live_dogs()),
## the neighbour's file ("" = WeaponAudio.owner_file).
var test_now_ms: int = -1
var test_dogs: Callable = Callable()
var _pool_next: int = 0
var _kick_until: int = -1
var _trombone_at: int = -1
var _next_squeal: int = 0
var _next_gecko: int = 0
var _next_dog: int = 0
var _bark_at: int = -1
var _bark_from: Variant = null
var _campus_s: float = 0.0
var _next_drum_s: float = DRUM_FIRST_S
var _last_tod: String = ""
var _rooster_left: int = 0
var _rooster_at: int = -1
var _horn_was: bool = false
var _singer_w: int = 0
var _singer_words: PackedStringArray = PackedStringArray()
var _singer_drift: float = 1.0
var _interact_id: int = -1
var _rng := RandomNumberGenerator.new()


static func make(a: Node) -> Node:
	var j := AudioJokes.new()
	j.name = "AudioJokes"
	j.amb = a
	j.roam = a.get(&"roam") as Node
	return j


func _ready() -> void:
	_rng.seed = 1507
	StoryAudio.warm(["record_scratch", "sad_trombone"])   # the kick's meme cues on workers (a 45 ms synth on first play)
	MissionSfx.stream("bark")   # the dog answering the horn (4 ms, built at load, not on the first honk)
	DialogueVoice.warm(["generic", "hero_f", Megaphone.VOICE])
	_singer_words = DialogueVoice.new_words(SINGER_LINE, 0, SINGER_LINE.length())
	var wb: StringName = WeaponAudio.bus()
	for i: int in POOL:
		var p := AudioStreamPlayer3D.new()
		p.name = "Joke%d" % i
		p.bus = wb
		p.unit_size = 8.0
		p.max_distance = 90.0
		add_child(p)
		pool.append(p)
	_build_karaoke()
	var np := AudioStreamPlayer3D.new()
	np.name = "NeighborRadio"
	np.bus = AmbienceSynth.small_radio_bus()
	np.unit_size = 6.0
	np.max_distance = NEIGHBOR_R
	np.volume_db = NEIGHBOR_DB
	add_child(np)
	np.global_position = BE6Site.door() + Vector3(0.0, 9.6, 0.0) + BE6Site.right() * 6.0
	var nf: String = WeaponAudio.owner_file(NEIGHBOR_FILE)
	if nf != "":
		var st: AudioStream = CineAudio._load_file(nf)
		if st != null and "loop" in st:
			st.set("loop", true)
		np.stream = st
	neighbor = np
	var now: int = _now()
	_next_squeal = now + int(_rng.randf_range(SQUEAL_GAP.x, SQUEAL_GAP.y) * 1000.0)
	_next_gecko = now + int(_rng.randf_range(GECKO_GAP.x, GECKO_GAP.y) * 1000.0)
	_next_dog = now + int(_rng.randf_range(DOG_GAP.x, DOG_GAP.y) * 1000.0)


func _exit_tree() -> void:
	if _interact_id >= 0:
		Interact.remove(_interact_id)
		_interact_id = -1


func _now() -> int:
	return test_now_ms if test_now_ms >= 0 else Time.get_ticks_msec()


func _flag(n: StringName) -> bool:
	return amb != null and is_instance_valid(amb) and bool(amb.get(n))


## Nothing plays: a cinematic or the room.
func silent() -> bool:
	return _flag(&"quiet_cine") or _flag(&"in_room")


## Nothing reacts: silent, or a story mission.
func calm() -> bool:
	return silent() or _flag(&"ducked")


func is_night() -> bool:
	return _flag(&"night")


func _listener() -> Vector3:
	return amb.call(&"listener") if amb != null and is_instance_valid(amb) and amb.has_method(&"listener") else Vector3.ZERO


func _zone() -> String:
	return String(amb.get(&"zone")) if amb != null and is_instance_valid(amb) else "road"


# ---------------------------------------------------------------------------
# Tick (4 Hz, from RoamAmbience)
# ---------------------------------------------------------------------------
func tick() -> void:
	var now: int = _now()
	var pos: Vector3 = _listener()
	if silent():
		_karaoke_audio(false)
		if neighbor.playing:
			neighbor.stop()
		_drop_vendor()
		return
	_karaoke_tick(now, pos)
	_neighbor_tick(pos)
	if calm():
		_drop_vendor()
		return
	_vendor_tick(pos)
	_horn_tick(now, pos)
	_drum_tick(pos)
	_animals_tick(now, pos)


# ---------------------------------------------------------------------------
# Karaoke
# ---------------------------------------------------------------------------
func _build_karaoke() -> void:
	karaoke = Node3D.new()
	karaoke.name = "Karaoke"
	add_child(karaoke)
	# the loa kẹo kéo: a tall black cabinet on two wheels, a grille, a pink LED strip, a pull handle
	var cab := StandardMaterial3D.new()
	cab.albedo_color = Color(0.07, 0.07, 0.08)
	cab.roughness = 0.6
	speaker = _box(karaoke, "Speaker", Vector3(0.5, 1.05, 0.42), Vector3(SPEAKER_SIDE_M, 0.6, 0.0), cab)   # grille on -z: the road
	var grille := StandardMaterial3D.new()
	grille.albedo_color = Color(0.18, 0.18, 0.2)
	grille.metallic = 0.5
	_box(speaker, "Grille", Vector3(0.42, 0.8, 0.02), Vector3(0.0, -0.05, -0.215), grille)
	var led := StandardMaterial3D.new()
	led.albedo_color = Color(1.0, 0.3, 0.8)
	led.emission_enabled = true
	led.emission = Color(1.0, 0.3, 0.8)
	led.emission_energy_multiplier = 2.5
	led.set_meta("vice_done", true)
	_box(speaker, "Led", Vector3(0.44, 0.04, 0.02), Vector3(0.0, 0.42, -0.215), led)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.6, 0.6, 0.62)
	metal.metallic = 0.8
	_box(speaker, "Handle", Vector3(0.36, 0.04, 0.04), Vector3(0.0, 0.75, 0.12), metal)
	for sx: float in [-0.2, 0.2]:
		_box(speaker, "HandleBar", Vector3(0.03, 0.25, 0.03), Vector3(sx, 0.63, 0.12), metal)
		var w := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.08
		cm.bottom_radius = 0.08
		cm.height = 0.05
		w.mesh = cm
		w.material_override = cab
		speaker.add_child(w)
		w.position = Vector3(sx * 1.1, -0.52, 0.12)
		w.rotation = Vector3(0.0, 0.0, PI * 0.5)
	# the night stools: low plastic stools around the stall
	var cols: Array[Color] = [Color(0.85, 0.12, 0.12), Color(0.1, 0.35, 0.85), Color(0.85, 0.12, 0.12), Color(0.95, 0.75, 0.1)]
	for k: int in STOOLS:
		var a: float = TAU * float(k) / float(STOOLS) + 0.4
		var m := StandardMaterial3D.new()
		m.albedo_color = cols[k % cols.size()]
		m.roughness = 0.5
		var st := MeshInstance3D.new()
		st.name = "Stool%d" % k
		var c := CylinderMesh.new()
		c.top_radius = 0.16
		c.bottom_radius = 0.2
		c.height = 0.3
		st.mesh = c
		st.material_override = m
		karaoke.add_child(st)
		st.position = STOOL_AT + Vector3(cos(a), 0.0, sin(a)) * STOOL_R + Vector3(0.0, 0.15, 0.0)
		_stools.append(st)
	song = AudioStreamPlayer3D.new()
	song.name = "KaraokeSong"
	song.bus = AmbienceSynth.karaoke_bus()
	song.unit_size = 9.0
	song.max_distance = KARAOKE_R
	song.volume_db = KARAOKE_DB
	speaker.add_child(song)
	var lf: String = WeaponAudio.loa_file()
	if lf != "":
		var s2: AudioStream = CineAudio._load_file(lf)
		if s2 != null and "loop" in s2:
			s2.set("loop", true)
		song.stream = s2
	singer = AudioStreamPlayer3D.new()
	singer.name = "Singer"
	singer.bus = song.bus
	singer.unit_size = 7.0
	singer.max_distance = KARAOKE_R
	singer.volume_db = SINGER_DB
	speaker.add_child(singer)
	karaoke.visible = false
	_try_place()
	_interact_id = Interact.add(self, func() -> Vector3: return speaker.global_position, KICK_R,
		func() -> String: return "Đá loa" if karaoke_on() else "", kick, {"rim": speaker})


func _box(parent: Node3D, nm: String, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	parent.add_child(mi)
	mi.position = at
	return mi


## The trà đá cart's spot {"pos", "yaw", "front"}: ShopHost's placement once it made it (never computed here first: its
## cache would miss the cards placed later); a bare roam without free_spot_at (tests, tools) takes the BE6 anchor.
func cart_spot() -> Dictionary:
	if roam == null or not is_instance_valid(roam):
		return {}
	if not roam.has_method(&"free_spot_at"):
		var f: Vector3 = BE6Site.fwd()
		var a: Vector3 = BE6Site.stall_tra_da(roam)
		return {"pos": a, "yaw": atan2(-f.x, -f.z), "front": a + f * 1.9}
	if not ResourceLoader.exists("res://scripts/shops/ShopHost.gd") or not ShopHost._placed.has(roam.get_instance_id()):
		return {}
	var d: Variant = ShopHost.place_all(roam).get(CART_ID, {})
	return d if d is Dictionary else {}


## Stands the set beside the cart (the speaker side mirrored when it is near a baked cine stage). true once placed.
func _try_place() -> bool:
	if placed:
		return true
	var sp: Dictionary = cart_spot()
	if not sp.has("pos"):
		return false
	cart_pos = sp["pos"]
	cart_front = sp.get("front", cart_pos)
	karaoke.global_transform = Transform3D(Basis(Vector3.UP, float(sp.get("yaw", 0.0))), cart_pos)
	var side: float = 1.0
	if Collectibles.near_cine(karaoke.to_global(Vector3(SPEAKER_SIDE_M, 0.0, 0.0))) \
			or Collectibles.near_cine(karaoke.to_global(STOOL_AT)):
		side = -1.0
	speaker.position.x = SPEAKER_SIDE_M * side
	for st: MeshInstance3D in _stools:
		st.position.x = absf(st.position.x) * side   # every stool stands at x > 0 (STOOL_AT.x > STOOL_R)
	placed = true
	return true


## Shot tool: the player on foot a few metres in front of the speaker, facing it (false before the cart is placed).
func shot_pose() -> bool:
	if not _try_place() or roam == null or not is_instance_valid(roam):
		return false
	var pl: Node3D = roam.get(&"player") as Node3D
	if pl == null:
		return false
	var at: Vector3 = speaker.to_global(Vector3(0.6, -0.6, -3.2))
	var d: Vector3 = speaker.global_position - at
	var yaw: float = atan2(-d.x, -d.z)
	if pl.has_method(&"teleport"):
		pl.call(&"teleport", at, yaw)
	else:
		pl.global_position = at
		pl.rotation.y = yaw
	return true


## The karaoke is on: placed, at night, not kicked recently, outside a cinematic / the room / a mission.
func karaoke_on() -> bool:
	return placed and is_night() and not calm() and _now() >= _kick_until


func _karaoke_tick(now: int, pos: Vector3) -> void:
	_try_place()
	karaoke.visible = placed and is_night()
	if _trombone_at >= 0 and now >= _trombone_at:
		_trombone_at = -1
		_play_pool("sad_trombone", speaker.global_position, -6.0)
	var near: bool = pos.distance_to(karaoke.global_position) < KARAOKE_R
	_karaoke_audio(karaoke_on() and near)
	if not song.playing:
		return
	# the singer: one blip a tick, along the lyric's tones, drifting off pitch
	var w: String = _singer_words[_singer_w % _singer_words.size()]
	_singer_w += 1
	_singer_drift = clampf(_singer_drift + _rng.randf_range(-0.035, 0.03) + (1.0 - _singer_drift) * 0.06, 0.82, 1.12)
	var st: AudioStream = DialogueVoice.blip("hero_f", w)
	if st != null and _singer_w % 3 != 0:
		singer.stream = st
		singer.pitch_scale = _singer_drift
		singer.play()
	if now >= _next_squeal:
		_next_squeal = now + int(_rng.randf_range(SQUEAL_GAP.x, SQUEAL_GAP.y) * 1000.0)
		squeals += 1
		_play_pool("squeal", speaker.global_position, SQUEAL_DB)


func _karaoke_audio(on: bool) -> void:
	if on and song.stream != null:
		if not song.playing:
			song.play()
	elif song.playing:
		song.stop()
		singer.stop()


## [E] "Đá loa": the scratch, the crowd's "ồ", the trombone, the song off for KICK_QUIET_S and one star.
func kick() -> void:
	if not karaoke_on():
		return
	if roam != null and is_instance_valid(roam) and roam.has_method(&"mayhem_blocked") and bool(roam.call(&"mayhem_blocked")):
		if roam.has_method(&"flash_hint"):
			roam.call(&"flash_hint", "Không phải lúc đá loa")
		return
	kicks += 1
	_kick_until = _now() + int(KICK_QUIET_S * 1000.0)
	_karaoke_audio(false)
	var at: Vector3 = speaker.global_position
	_play_pool("record_scratch", at, -2.0)
	for i: int in 2:
		var b: AudioStream = DialogueVoice.blip("generic" if i == 0 else "hero_f", "ồ")
		if b != null:
			var p: AudioStreamPlayer3D = _next_pool()
			p.global_position = at + Vector3(0.6 * float(i * 2 - 1), 0.4, 0.0)
			p.stream = b
			p.volume_db = -4.0
			p.pitch_scale = 0.85 + 0.25 * float(i)
			p.play()
	_trombone_at = _now() + 1200
	var wd: Variant = roam.get(&"wanted") if roam != null and is_instance_valid(roam) else null
	if wd is Object and is_instance_valid(wd) and (wd as Object).has_method(&"add_heat"):
		var heat: float = float((wd as Object).get(&"heat")) if &"heat" in (wd as Object) else 0.0
		(wd as Object).call(&"add_heat", maxf(WantedDirector.STAR_HEAT[0] + KICK_HEAT_PAD - heat, KICK_HEAT_PAD), at, "karaoke")
	if roam != null and is_instance_valid(roam) and roam.has_method(&"flash_hint"):
		roam.call(&"flash_hint", "Cả xóm đuổi theo kìa!")


# ---------------------------------------------------------------------------
# The neighbour's radio
# ---------------------------------------------------------------------------
func _neighbor_tick(pos: Vector3) -> void:
	var on: bool = neighbor.stream != null and not is_night() and not calm() \
		and pos.distance_to(neighbor.global_position) < NEIGHBOR_R
	if on and not neighbor.playing:
		neighbor.play()
	elif not on and neighbor.playing:
		neighbor.stop()


# ---------------------------------------------------------------------------
# The vendor's megaphone
# ---------------------------------------------------------------------------
func _vendor_tick(pos: Vector3) -> void:
	if is_night() or _zone() == "campus":
		_drop_vendor()
		return
	_cry_rest()
	if vendor != null and (not is_instance_valid(vendor) or not vendor.is_inside_tree()
			or vendor.global_position.distance_to(pos) > VENDOR_DROP_R):
		_drop_vendor()
	if vendor != null:
		return
	var sp: Node = roam.get(&"pedestrians") as Node if roam != null and is_instance_valid(roam) else null
	if sp == null or not sp.has_method(&"pedestrians"):
		return
	var best: Node3D = null
	var best_d: float = VENDOR_R * VENDOR_R
	for p: Variant in sp.call(&"pedestrians"):
		if not (p is Node3D) or not is_instance_valid(p) or not (p as Node3D).is_inside_tree():
			continue
		if not is_vendor(p as Node3D):
			continue
		var d: float = (p as Node3D).global_position.distance_squared_to(pos)
		if d < best_d:
			best_d = d
			best = p
	if best != null:
		vendor = best
		var cry: String = CRY_VE_SO if _preset(best) == "ve_so" else CRY_BANH_MI
		megaphone = Megaphone.attach(best, cry)
		_cry_base = 0
		_rest_until = -1


## Three cries, then 30 to 60 s of quiet, then the cry again (a honk still gets its answer while it rests).
func _cry_rest() -> void:
	if megaphone == null or not is_instance_valid(megaphone):
		return
	var now: int = _now()
	if megaphone.crying and megaphone.lines_done - _cry_base >= CRIES_PER_SPELL and not megaphone.speaking():
		megaphone.crying = false
		_rest_until = now + int(_rng.randf_range(CRY_REST.x, CRY_REST.y) * 1000.0)
	elif not megaphone.crying and _rest_until >= 0 and now >= _rest_until:
		_rest_until = -1
		megaphone.crying = true
		_cry_base = megaphone.lines_done
		megaphone.say(megaphone.cry)


func _preset(p: Node) -> String:
	var ident: Variant = p.get(&"identity")
	return String((ident as Dictionary).get("preset", "")) if ident is Dictionary else ""


## A vendor walker: a vendor preset (street stream's presets); only a walker with no preset at all falls back to one in
## VENDOR_EVERY by its seed (a student or an office worker never cries bánh mì).
func is_vendor(p: Node) -> bool:
	var pr: String = _preset(p)
	if pr in VENDOR_PRESETS:
		return true
	if pr != "":
		return false
	var ident: Variant = p.get(&"identity")
	return ident is Dictionary and absi(int((ident as Dictionary).get("seed", 1))) % VENDOR_EVERY == 0


func _drop_vendor() -> void:
	if megaphone != null and is_instance_valid(megaphone):
		megaphone.queue_free()
	megaphone = null
	vendor = null


# ---------------------------------------------------------------------------
# The bike horn: the vendor answers, a dog barks back
# ---------------------------------------------------------------------------
func _horn_tick(now: int, pos: Vector3) -> void:
	if _bark_at >= 0 and now >= _bark_at:
		_bark_at = -1
		if _bark_from is Vector3:
			barks += 1
			_play_pool("bark", _bark_from, -6.0)
		else:
			barks += 1
			_play_pool("far_dog", pos + Vector3(30.0, 2.0, -25.0), -10.0)
	var bike: Node = roam.get(&"bike") as Node if roam != null and is_instance_valid(roam) else null
	var hp: Variant = bike.get(&"horn_player") if bike != null and is_instance_valid(bike) else null
	var on: bool = hp is AudioStreamPlayer3D and is_instance_valid(hp) and (hp as AudioStreamPlayer3D).playing
	if on and not _horn_was:
		on_horn(now, pos)
	_horn_was = on


## The bike horn sounded (also called by tests): the vendor in reach answers, the nearest dog barks back.
func on_horn(now: int, pos: Vector3) -> void:
	honks += 1
	if megaphone != null and is_instance_valid(megaphone) and megaphone.global_position.distance_to(pos) < HONK_R:
		megaphone.say(CRY_VE_SO_LONG if megaphone.cry == CRY_VE_SO else CRY_BANH_MI_LONG)
	var dog: Node3D = _nearest_dog(pos)
	if dog != null:
		_bark_from = dog.global_position + Vector3(0.0, 0.5, 0.0)
		_bark_at = now + 500
	elif _zone() in ["residential", "road"] and _rng.randf() < 0.4:
		_bark_from = null
		_bark_at = now + 800


func _nearest_dog(pos: Vector3) -> Node3D:
	var dogs: Array = []
	if test_dogs.is_valid():
		dogs = test_dogs.call()
	elif ResourceLoader.exists(GAG_PROPS):
		var sc: Script = load(GAG_PROPS) as Script
		if sc != null and sc.has_method(&"live_dogs"):
			dogs = sc.call(&"live_dogs")
	var best: Node3D = null
	var bd: float = DOG_R * DOG_R
	for d: Variant in dogs:
		if d is Node3D and is_instance_valid(d) and (d as Node3D).is_inside_tree():
			var dd: float = (d as Node3D).global_position.distance_squared_to(pos)
			if dd < bd:
				bd = dd
				best = d
	return best


# ---------------------------------------------------------------------------
# The school drum, the gecko, the far dog, the rooster
# ---------------------------------------------------------------------------
func _drum_tick(_pos: Vector3) -> void:
	if is_night() or _zone() != "campus":
		return
	_campus_s += RoamAmbience.POLL_S
	if _campus_s >= _next_drum_s:
		_next_drum_s = _campus_s + CLASS_GAP_S
		drums += 1
		_play_pool("school_drum", DRUM_AT, DRUM_DB)


func _animals_tick(now: int, pos: Vector3) -> void:
	var tod: String = String(roam.get(&"tod_preset")) if roam != null and is_instance_valid(roam) else ""
	if tod == "dawn" and _last_tod != "dawn" and _zone() != "mall":
		_rooster_left = 2
		_rooster_at = now + 1500
	_last_tod = tod
	if _rooster_left > 0 and now >= _rooster_at:
		_rooster_left -= 1
		_rooster_at = now + 3500
		roosters += 1
		_play_pool("rooster", pos + Vector3(-35.0, 3.0, 28.0), ROOSTER_DB)
	if not is_night():
		return
	if now >= _next_gecko:
		_next_gecko = now + int(_rng.randf_range(GECKO_GAP.x, GECKO_GAP.y) * 1000.0)
		if _zone() != "mall":
			geckos += 1
			var a: float = _rng.randf_range(0.0, TAU)
			_play_pool("gecko", pos + Vector3(cos(a) * 11.0, 3.0, sin(a) * 11.0), -12.0)
	if now >= _next_dog:
		_next_dog = now + int(_rng.randf_range(DOG_GAP.x, DOG_GAP.y) * 1000.0)
		barks += 1
		var a2: float = _rng.randf_range(0.0, TAU)
		_play_pool("far_dog", pos + Vector3(cos(a2) * 50.0, 2.0, sin(a2) * 50.0), -12.0)


# ---------------------------------------------------------------------------
# The pool
# ---------------------------------------------------------------------------
## A synth one-shot (AmbienceSynth.SHOTS): built on RoamAmbience's worker task with its beds, not on the load path.
func shot_stream(cue: String) -> AudioStream:
	var bank: Variant = amb.get(&"_streams") if amb != null and is_instance_valid(amb) else null
	return (bank as Dictionary).get(cue, null) if bank is Dictionary else null


func _next_pool() -> AudioStreamPlayer3D:
	var p: AudioStreamPlayer3D = pool[_pool_next]
	_pool_next = (_pool_next + 1) % pool.size()
	return p


func _play_pool(cue: String, at: Vector3, db: float) -> void:
	var st: AudioStream = null
	if cue in AmbienceSynth.SHOTS:
		st = shot_stream(cue)   # null until RoamAmbience adopted its worker build: the cue is skipped
	elif cue == "bark":
		st = MissionSfx.stream("bark")
	else:
		st = StingerAudio.stream(cue)
	if st == null:
		return
	var p: AudioStreamPlayer3D = _next_pool()
	p.global_position = at
	p.stream = st
	p.volume_db = db + StingerAudio.scare_db(cue) + (StoryAudio.REDUCED_DB if cue in SCARY and StoryUtil.reduce_scares() else 0.0)
	p.pitch_scale = 1.0
	p.play()
	StingerAudio.note(cue)
