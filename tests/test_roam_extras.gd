# File: res://tests/test_roam_extras.gd
# Headless test of RoamExtras (Wave 8 step 0, spec 2.4): PATHS is the full ordered list of spec 2.4; a missing script,
# a script without a static attach(roam) and an extra that returns null are skipped; an extra's node is added under the
# roam with the script's name and kept in attached(); enabled = false attaches nothing; and the real FreeRoam calls
# attach_all once from _ready, after the story layer exists (a probe extra sees the built world).
# Run:  bash tools/gdtest.sh tests/test_roam_extras.gd
extends SceneTree

const PROBE: String = "res://tests/support/extra_probe.gd"
const OUT: String = "res://tests/support/extra_stays_out.gd"
const NO_ATTACH: String = "res://tests/support/extra_no_attach.gd"
const MISSING: String = "res://scripts/roam/NoSuchExtra.gd"
const SPEC_PATHS: Array[String] = [
	"res://scripts/look/LookSwitch.gd", "res://scripts/audio/Footsteps.gd", "res://scripts/audio/RoamStingers.gd",
	"res://scripts/roam/RideFeel.gd", "res://scripts/roam/SideHost.gd", "res://scripts/roam/Collectibles.gd",
	"res://scripts/roam/Reactions.gd", "res://scripts/mischief/MischiefBook.gd", "res://scripts/mischief/PrankWheel.gd",
	"res://scripts/shops/ShopHost.gd", "res://scripts/roam/StreetLayer.gd", "res://scripts/home/BE6Home.gd",
	"res://scripts/audio/RoamAmbience.gd", "res://scripts/audio/BikeRadio.gd", "res://scripts/roam/HideSpots.gd",
	"res://scripts/roam/RoamEvents.gd", "res://scripts/look/SkyDome.gd", "res://scripts/look/RainNight.gd",
	"res://scripts/roam/PhotoSpots.gd", "res://scripts/city/RoadDress.gd", "res://scripts/city/Landmarks.gd",
	"res://scripts/city/ParkLife.gd",
]
const WATCHDOG_FRAMES: int = 3000

var fails: Array[String] = []
var probe: Script
var out_s: Script
var roam: Node3D
var frames: int = 0
var phase: int = 0


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_roam_extras")
	probe = load(PROBE) as Script
	out_s = load(OUT) as Script


func _process(_d: float) -> bool:
	frames += 1
	if frames > WATCHDOG_FRAMES:
		fails.append("watchdog")
		_finish()
		return true
	match phase:
		0:
			_unit()
			phase = 1
		1:
			RoamExtras.paths_override = [MISSING, PROBE]
			(probe.get("attached_to") as Array).clear()
			roam = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate() as Node3D
			roam.set("crowd_enabled", false)
			root.add_child(roam)
			phase = 2
		2:
			if frames < 6:
				return false
			var got: Array = probe.get("attached_to")
			_check(got.size() == 1 and got[0] == roam, "FreeRoam attaches the extras once (%d)" % got.size())
			var ex: Array = RoamExtras.attached(roam)
			_check(ex.size() == 1 and (ex[0] as Node).get_parent() == roam and String((ex[0] as Node).name) == "extra_probe", "the probe hangs under FreeRoam (%s)" % str(ex))
			_check(ex.size() == 1 and (ex[0] as Node).has_meta("story_mode") and not bool((ex[0] as Node).get_meta("story_mode")), "attach saw the built world (story_mode read)")
			_check(roam.get_node_or_null("Wanted") != null or not bool(roam.get("mayhem_enabled")), "extras come after _build_mayhem")
			_finish()
			return true
	return false


func _unit() -> void:
	_check(RoamExtras.PATHS == SPEC_PATHS, "PATHS is the full list of spec 2.4, in order")
	_check(RoamExtras.enabled, "enabled by default")
	var stub := Node3D.new()
	stub.name = "StubRoam"
	root.add_child(stub)
	RoamExtras.paths_override = [MISSING, NO_ATTACH, OUT, PROBE]
	var got: Array[Node] = RoamExtras.attach_all(stub)
	_check(got.size() == 1 and got[0].get_parent() == stub, "only the probe attaches (%s)" % str(got))
	_check(int(out_s.get("asked")) == 1, "an extra that stays out was asked once")
	_check(stub.get_node_or_null("extra_probe") != null, "a nameless node gets the script's name")
	_check(RoamExtras.attached(stub).size() == 1, "attached() lists it")
	RoamExtras.enabled = false
	var stub2 := Node3D.new()
	root.add_child(stub2)
	_check(RoamExtras.attach_all(stub2).is_empty() and stub2.get_child_count() == 0 and int(out_s.get("asked")) == 1, "enabled = false attaches nothing (nothing is even asked)")
	RoamExtras.enabled = true
	RoamExtras.paths_override = []
	var exist: int = 0
	for p: String in RoamExtras.PATHS:
		if ResourceLoader.exists(p):
			exist += 1
	print("  PATHS present now: %d of %d" % [exist, RoamExtras.PATHS.size()])
	for n: Node in [stub, stub2]:
		n.queue_free()


func _finish() -> void:
	RoamExtras.paths_override = []
	RoamExtras.enabled = true
	if roam and is_instance_valid(roam):
		roam.queue_free()
	if fails.is_empty():
		print("SUCCESS: ROAM EXTRAS (paths, skips, enabled, FreeRoam hook)")
		quit(0)
	else:
		print("FAILED: %d issues" % fails.size())
		quit(1)
