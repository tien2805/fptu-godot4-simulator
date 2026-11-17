# File: res://scripts/weapons/WeaponWheel.gd
# The weapon wheel (spec W-D1, section 2): a RadialWheel with the 8 WeaponData slots (W-D4 order) and their code-drawn
# icons, opened by holding the middle mouse button; mouse-wheel scroll cycles the weapons; inside the dead zone the
# equipped weapon stays highlighted; the centre shows the name and the ammo (info_fn, set by WeaponDirector).
# Wave 7: a keyboard key opens it too (UserPrefs.wheel_key, the "Phím vòng vũ khí" setting, Tab by default).
class_name WeaponWheel
extends RadialWheel


func _init() -> void:
	trigger_mouse = MOUSE_BUTTON_MIDDLE
	trigger_key = UserPrefs.wheel_key
	scroll_cycles = true
	keep_current = true
	for i: int in WeaponData.COUNT:
		slots.append({"name": WeaponData.name_of(i), "icon": i, "enabled": true})


## The key may change in the settings while the wheel exists: follow it (unless it is being held right now).
func _input(event: InputEvent) -> void:
	if event is InputEventKey and not _pressing and not _open:
		trigger_key = UserPrefs.wheel_key
	super._input(event)
