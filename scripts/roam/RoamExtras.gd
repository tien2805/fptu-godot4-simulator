# File: res://scripts/roam/RoamExtras.gd
# Optional free-roam systems without touching FreeRoam.gd (Wave 8 step 0, spec 2026-11-17-waves-8-9-master-design.md
# section 2.4). FreeRoam._ready calls RoamExtras.attach_all(self) once, after the world, the crowd, the weapons
# (_build_mayhem), the story layer and the FX pool are built. PATHS is the full, ordered list of the optional systems of
# Waves 8 to 11; a path whose script does not exist yet is skipped (ResourceLoader.exists), so a stream adds its system
# by adding its file.
#
# Each script has   static func attach(roam: Node3D) -> Node
#   - builds its system once and returns its node (attach_all adds a node without a parent under roam), or null to stay
#     out (for example when roam.story_mode does not fit);
#   - updates on its own timer at 4 Hz or less, or on signals; no node lookup or allocation in _process;
#   - is freed with the scene; stays silent while roam.cine_player != null; asks roam.mayhem_blocked() and
#     roam.story_mission_active() before reacting to the player;
#   - keeps 45 m clear of every baked cinematic stage (NightRoads.cine_clear_points(), spec 2.7).
# enabled = false keeps every extra out (the perf tests that measure the bare world set it before the world is built).
class_name RoamExtras
extends RefCounted

const PATHS: Array[String] = [
	"res://scripts/look/LookSwitch.gd",        # W8 city
	"res://scripts/audio/Footsteps.gd",        # W8 sound
	"res://scripts/audio/RoamStingers.gd",     # W8 sound
	"res://scripts/roam/RideFeel.gd",          # W8 ride
	"res://scripts/roam/SideHost.gd",          # W8 world
	"res://scripts/roam/Collectibles.gd",      # W8 world
	"res://scripts/roam/Reactions.gd",         # W8 world
	"res://scripts/mischief/MischiefBook.gd",  # W8 mischief
	"res://scripts/mischief/PrankWheel.gd",    # W8 mischief
	"res://scripts/shops/ShopHost.gd",         # W9 shops
	"res://scripts/roam/StreetLayer.gd",       # W10 street
	"res://scripts/home/BE6Home.gd",           # W10 home
	"res://scripts/audio/RoamAmbience.gd",     # W10 sound2
	"res://scripts/audio/BikeRadio.gd",        # W10 sound2
	"res://scripts/roam/HideSpots.gd",         # W10 world2
	"res://scripts/roam/RoamEvents.gd",        # W10 world2
	"res://scripts/look/SkyDome.gd",           # W11 look3
	"res://scripts/look/RainNight.gd",         # W11 look3
	"res://scripts/roam/PhotoSpots.gd",        # W11 move
	"res://scripts/city/RoadDress.gd",         # phố thật roads
	"res://scripts/city/Landmarks.gd",         # phố thật landmarks
	"res://scripts/city/ParkLife.gd",          # phố thật parks
]
const META: StringName = &"roam_extras"

static var enabled: bool = true
## Test seam: when not empty, attach_all uses these paths instead of PATHS.
static var paths_override: Array[String] = []


## Attaches every extra that exists to roam, in PATHS order. Returns the nodes attached (also kept on roam as the meta
## "roam_extras", see attached()).
static func attach_all(roam: Node3D) -> Array[Node]:
	var out: Array[Node] = []
	if roam == null or not enabled:
		return out
	for p: String in (paths_override if not paths_override.is_empty() else PATHS):
		var n: Node = attach_one(roam, p)
		if n != null:
			out.append(n)
	roam.set_meta(META, out)
	return out


## One extra: null when the script is missing, has no static attach(roam), or chose to stay out.
static func attach_one(roam: Node3D, path: String) -> Node:
	if not ResourceLoader.exists(path):
		return null
	var s: Script = load(path) as Script
	if s == null or not s.can_instantiate():
		push_warning("RoamExtras: %s does not load" % path)
		return null
	if not _has_static_attach(s):
		push_warning("RoamExtras: %s has no static func attach(roam)" % path)
		return null
	PerfOverlay.mark("roam extra " + path.get_file())
	var r: Variant = s.call("attach", roam)
	if not is_instance_valid(r) or not (r is Node):
		return null
	var n: Node = r
	if n.get_parent() == null:
		if n.name == "" or String(n.name).begins_with("@"):
			n.name = path.get_file().get_basename()
		roam.add_child(n)
	return n


static func _has_static_attach(s: Script) -> bool:
	for m: Dictionary in s.get_script_method_list():
		if String(m.get("name", "")) == "attach" and (int(m.get("flags", 0)) & METHOD_FLAG_STATIC) != 0:
			return true
	return false


## The extras attach_all put on roam (empty when none, or when it was not called).
static func attached(roam: Node) -> Array:
	if roam == null or not roam.has_meta(META):
		return []
	var out: Array = []
	for n: Variant in roam.get_meta(META):
		if is_instance_valid(n):
			out.append(n)
	return out
