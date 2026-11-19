# File: res://scripts/emotes/EmoteWheel.gd
# The emote wheel (spec W-D10, section 9; Wave 8 mischief, spec 9.5): the shared RadialWheel opened by holding B. One wedge
# per EmoteDirector.EMOTES entry in order (slot 0 "Siuuu!", then the six clip emotes), the eighth "Sắp có". An emote not
# owned yet is greyed with how to get it ("Làm 1 trò để có", "Mua ở Sổ tay"); the wedges are rebuilt on every press, so a
# purchase or an unlock shows at once. Nothing is highlighted in the dead zone and any highlighted slot plays on release
# (keep_current off); no scroll cycling.
class_name EmoteWheel
extends RadialWheel


func _init() -> void:
	trigger_key = KEY_B
	keep_current = false
	scroll_cycles = false
	hint = "Thả [B] để diễn"      # Wave 7: the old line was cut to "Thả B trên một" in the centre hole
	icon_fn = func(ci: CanvasItem, icon: int, c: Vector2, s: float, col: Color, dark: Color) -> void: EmoteIcons.draw(ci, icon, c, s, col, dark)
	refresh_slots()


## The eight wedges from EMOTES and what the profile owns.
func refresh_slots() -> void:
	var out: Array[Dictionary] = []
	for i: int in 8:
		if i < EmoteDirector.EMOTES.size():
			var e: Dictionary = EmoteDirector.EMOTES[i]
			out.append({"name": String(e["name"]), "icon": i, "enabled": EmoteDirector.owned(e), "off_text": String(e.get("how", RadialWheel.SOON))})
		else:
			out.append({"name": RadialWheel.SOON, "icon": -1, "enabled": false})
	slots = out


func press() -> void:
	refresh_slots()
	super.press()
