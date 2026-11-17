# File: res://scripts/settings/UserPrefs.gd
# The player's comfort and control preferences that gameplay code reads every frame or on every input event (Wave 7,
# stream system). Static, like Difficulty: no autoload is needed to read them, so class_name scripts compiled before the
# autoloads (the --script tests) can use them. GameFX loads them from settings.cfg, saves them, and is the only writer
# (GameFX.set_option). Defaults = the game as it was before the settings existed.
#   UserPrefs.look(relative, base_sens)  mouse motion -> (yaw, pitch) turn in radians with the sensitivity and invert Y
#   UserPrefs.shake                      0..1 multiplier on every camera shake and impact kick (0 = none)
#   UserPrefs.flash                      0..1 multiplier on full-screen flashes (0 = none)
#   UserPrefs.wheel_key                  the keyboard key that opens the weapon wheel (KEY_NONE = middle mouse only)
class_name UserPrefs
extends RefCounted

const SENS_MIN: float = 0.2
const SENS_MAX: float = 3.0
## Keys offered for the weapon wheel: [key, label]. Only keys no mission uses: Tab is free in free roam and the story
## (Ctrl / Shift + Tab is the hub), V and G are free everywhere. Not X: the yard gunfight's "ĐỨNG IM" is [X].
const WHEEL_KEYS: Array = [[KEY_TAB, "Tab"], [KEY_V, "V"], [KEY_G, "G"], [KEY_NONE, "Không dùng phím"]]

## Mouse sensitivity multiplier on each camera's own base sensitivity (1.0 = the old constant).
static var mouse_sens: float = 1.0
## Invert the vertical mouse axis.
static var invert_y: bool = false
static var shake: float = 1.0
static var flash: float = 1.0
static var wheel_key: Key = KEY_TAB


static func reset() -> void:
	mouse_sens = 1.0
	invert_y = false
	shake = 1.0
	flash = 1.0
	wheel_key = KEY_TAB


## Mouse motion (pixels) -> the turn to add: x = yaw, y = pitch (radians), for a camera whose base sensitivity is
## base_sens rad per pixel. The caller keeps its own signs (yaw -= d.x; pitch -= d.y): invert Y flips y here.
static func look(relative: Vector2, base_sens: float) -> Vector2:
	var k: float = base_sens * mouse_sens
	return Vector2(relative.x * k, relative.y * k * (-1.0 if invert_y else 1.0))


## The pitch factor for code that keeps its own lines (pitch -= relative.y * BASE * UserPrefs.pitch_sens()): the
## sensitivity, negative with invert Y. The yaw factor is mouse_sens itself.
static func pitch_sens() -> float:
	return -mouse_sens if invert_y else mouse_sens


static func wheel_key_valid(k: int) -> bool:
	for row: Array in WHEEL_KEYS:
		if int(row[0]) == k:
			return true
	return false


static func wheel_key_label(k: int = -1) -> String:
	var key: int = wheel_key if k < 0 else k
	for row: Array in WHEEL_KEYS:
		if int(row[0]) == key:
			return String(row[1])
	return ""
