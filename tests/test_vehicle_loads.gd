# File: res://tests/test_vehicle_loads.gd
# Wave 11 look3 (spec 14.8), headless: the loads, the underbone and the loud cars of RoamTraffic are looks only.
#   A: twenty scooters: 25 to 40 % loaded, every load of PropBuilder.MOTO_LOADS once, both outlines; a load is baked into
#      the scooter's own mesh (one surface more, the glass two); the passengers hang under "Rider" (they flee with him);
#      one collision box per vehicle, KIND_SIZE unchanged; the surfaces (draw calls) per kind stay under a cap.
#   B: the cars: every look of CAR_LOOKS once baked and shared; a car that comes back wears the next look; the van of the
#      ward loudspeaker has the van body and its horns; the sign words are StreetNames' (or the plain word TAXI).
#   C: the traffic's own random sequence: the paints and riders do not depend on the loads (_rng is not drawn for them).
# Run:  godot --headless --path . --script tests/test_vehicle_loads.gd
extends SceneTree

const MOTO_SURFACES: int = 42            # scooter + rider + up to two passengers
const CAR_SURFACES: int = 26

var failed: bool = false


func _initialize() -> void:
	CharacterBuilder.ps2 = true
	CharacterBuilder.toon = false
	CharacterBuilder.head_scale_default = 1.0
	_run()
	if not failed:
		print("✅ SUCCESS: VEHICLE LOADS")
	quit(1 if failed else 0)


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		print("❌ FAILED: " + msg)
		failed = true
	return ok


static func _surfaces(n: Node) -> int:
	var out: int = 0
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		out += mi.mesh.get_surface_count()
	return out


func _boxes(c: RoamTraffic.Vehicle) -> bool:
	var cs: Array = c.body.find_children("*", "CollisionShape3D", true, false)
	return cs.size() == 1 and ((cs[0] as CollisionShape3D).shape as BoxShape3D).size.is_equal_approx(RoamTraffic.KIND_SIZE[c.kind])


func _run() -> void:
	var t := RoamTraffic.new()
	get_root().add_child(t)
	# --- A
	var loads: Dictionary = {}
	var loaded: int = 0
	var worst: int = 0
	var n: int = int(RoamTraffic.KIND_COUNT[RoamTraffic.Kind.MOTO])
	var plain: int = 0
	for i: int in range(n):
		var c: RoamTraffic.Vehicle = t._make_vehicle(RoamTraffic.Kind.MOTO)
		var sc: MeshInstance3D = c.body.get_node_or_null("Scooter") as MeshInstance3D
		var rider: Node3D = c.body.get_node_or_null("Rider") as Node3D
		if not _check(sc != null and rider != null, "scooter %d has its Scooter and Rider nodes" % i):
			return
		_check(_boxes(c), "scooter %d keeps one box of the kind's size" % i)
		worst = maxi(worst, _surfaces(c.body))
		var people: int = rider.find_children("Passenger*", "MeshInstance3D", true, false).size()
		_check(c.body.find_children("Passenger*", "MeshInstance3D", true, false).size() == people, "passengers hang under the rider")
		_check(people == (1 if c.look == "pillion" else (2 if c.look == "family" else 0)), "load '%s': %d passengers" % [c.look, people])
		if c.look != "":
			loaded += 1
			loads[c.look] = int(loads.get(c.look, 0)) + 1
			var tinted: int = 0
			for si: int in range(sc.mesh.get_surface_count()):
				if sc.mesh.surface_get_material(si) == PropBuilder.tinted_material():
					tinted += 1
			_check(tinted == (0 if c.look == "pillion" else 1), "load '%s' is one surface of the scooter's mesh (got %d)" % [c.look, tinted])
		else:
			plain += 1
	var share: float = float(loaded) / float(n)
	_check(share >= 0.25 and share <= 0.40, "25 to 40 %% of the scooters carry something (%.0f %%)" % (share * 100.0))
	for l: String in PropBuilder.MOTO_LOADS:
		_check(int(loads.get(l, 0)) == 1, "load '%s' rides once in the twenty (got %d)" % [l, int(loads.get(l, 0))])
	_check(worst <= MOTO_SURFACES, "a scooter stays within %d surfaces (worst %d)" % [MOTO_SURFACES, worst])
	_check(RoamTraffic.UNDERBONE_CYCLE.has(true) and RoamTraffic.UNDERBONE_CYCLE.has(false), "both outlines ride")
	var holder := Node3D.new()
	get_root().add_child(holder)
	var a: MeshInstance3D = PropBuilder.build_scooter(holder, Vector3.ZERO, 0.0, Color.RED, {"baked": true, "traffic_lamps": true})["root"]
	var u: MeshInstance3D = PropBuilder.build_scooter(holder, Vector3.ZERO, 0.0, Color.RED, {"baked": true, "traffic_lamps": true, "underbone": true})["root"]
	_check(u.mesh.get_surface_count() <= a.mesh.get_surface_count(), "the underbone costs no more draw calls than the scooter (%d vs %d)" % [u.mesh.get_surface_count(), a.mesh.get_surface_count()])
	_check(u.mesh.get_aabb().size.z < 2.1 and u.mesh.get_aabb().size.x < 1.0, "the underbone is a motorbike's size %s" % u.mesh.get_aabb().size)
	# --- B
	var words: Array = StreetNames.all_names()
	words.append_array(["TAXI", "%s · %s" % [StreetNames.BUS, StreetNames.BUS_SLOGAN]])
	var seen: Dictionary = {}
	var car: RoamTraffic.Vehicle = t._make_vehicle(RoamTraffic.Kind.CAR)
	for i: int in range(RoamTraffic.CAR_LOOKS.size()):
		seen[car.look] = true
		_check(car.look == RoamTraffic.CAR_LOOKS[i % RoamTraffic.CAR_LOOKS.size()], "car round %d wears %s (got %s)" % [i, RoamTraffic.CAR_LOOKS[i], car.look])
		_check(_boxes(car), "the %s keeps the car's box" % car.look)
		var s: int = _surfaces(car.body)
		_check(s <= CAR_SURFACES, "the %s stays within %d surfaces (got %d)" % [car.look, CAR_SURFACES, s])
		_check(car.body.find_children("CarLook*", "", true, false).size() == 1, "one body at a time")
		for l: Label3D in car.body.find_children("*", "Label3D", true, false):
			_check(words.has(l.text), "sign word '%s' comes from StreetNames" % l.text)
			_check(l.visibility_range_end > 0.0 and l.visibility_range_end <= 60.0, "signs draw only near")
		car.used = true
		t._dress_car(car)
	_check(seen.size() == 4, "four car looks (got %s)" % str(seen.keys()))
	var before: int = RoamTraffic._car_looks.size()
	for i: int in range(10):
		t._dress_car(car)
	_check(RoamTraffic._car_looks.size() == before, "every look was baked behind the load, none while riding")
	var van: RoamTraffic.Vehicle = t._make_vehicle(RoamTraffic.Kind.LOA_VAN)
	var body: MeshInstance3D = van.body.get_node_or_null("CarModel") as MeshInstance3D
	_check(body != null and body.mesh.get_aabb().size.y > 1.9 and van.body.get_node_or_null("Loa0") != null, "the ward's loudspeaker rides on the 16-seat van")
	_check(_boxes(van), "its box is the kind's")
	# --- C
	var t1 := RoamTraffic.new()
	get_root().add_child(t1)
	t1._rng.seed = 77
	t1._make_vehicle(RoamTraffic.Kind.MOTO)     # loaded
	var r1: int = t1._rng.randi()
	var t2 := RoamTraffic.new()
	get_root().add_child(t2)
	t2._rng.seed = 77
	t2._motos = 1                               # unloaded, the other outline
	t2._make_vehicle(RoamTraffic.Kind.MOTO)
	_check(r1 == t2._rng.randi(), "the loads draw nothing from the traffic's generator")
	print("  scooters: %d of %d loaded, at most %d surfaces" % [loaded, n, worst])
	for x: Node in [t, t1, t2, holder]:
		x.free()
