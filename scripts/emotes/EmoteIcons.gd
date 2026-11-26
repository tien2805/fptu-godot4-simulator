# File: res://scripts/emotes/EmoteIcons.gd
# Emote icons drawn in code (no image files, never AI images), same format as WeaponIcons: polygons in [-1, 1]² (y down).
# Icon 0: "Siuuu!" – a figure landed wide with the arms swung down and out; 1..6 the clip emotes in EMOTES order (Cúi chào,
# Bó tay, Tấn Vovinam, Ngủ gật, Vẫy gọi, Nằm ăn vạ); -1: an empty slot (a ring).
class_name EmoteIcons
extends RefCounted


static func _circle(c: Vector2, r: float, n: int = 16) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in n:
		var a: float = TAU * float(i) / float(n)
		out.append(c + Vector2(cos(a), sin(a)) * r)
	return out


static func shapes(icon: int) -> Array:
	var s: Array = []
	match icon:
		0:
			s.append({"pts": _circle(Vector2(0.0, -0.7), 0.18, 12), "dark": false})
			s.append({"pts": PackedVector2Array([Vector2(-0.16, -0.5), Vector2(0.16, -0.5), Vector2(0.12, 0.15), Vector2(-0.12, 0.15)]), "dark": false})
			s.append({"pts": PackedVector2Array([Vector2(-0.16, -0.45), Vector2(-0.1, -0.35), Vector2(-0.75, 0.1), Vector2(-0.85, 0.0)]), "dark": false})
			s.append({"pts": PackedVector2Array([Vector2(0.16, -0.45), Vector2(0.85, 0.0), Vector2(0.75, 0.1), Vector2(0.1, -0.35)]), "dark": false})
			s.append({"pts": PackedVector2Array([Vector2(-0.12, 0.1), Vector2(0.0, 0.15), Vector2(-0.45, 0.9), Vector2(-0.62, 0.88)]), "dark": false})
			s.append({"pts": PackedVector2Array([Vector2(0.12, 0.1), Vector2(0.62, 0.88), Vector2(0.45, 0.9), Vector2(0.0, 0.15)]), "dark": false})
		1:   # Cúi chào: bent forward from the hips, head low, arms down
			s.append({"pts": _circle(Vector2(0.42, -0.2), 0.17, 12), "dark": false})
			s.append({"pts": _limb(Vector2(-0.1, 0.15), Vector2(0.28, -0.22), 0.32), "dark": false})
			s.append({"pts": _limb(Vector2(0.22, -0.18), Vector2(0.3, 0.25), 0.1), "dark": false})
			s.append({"pts": _limb(Vector2(-0.12, 0.12), Vector2(-0.2, 0.9), 0.14), "dark": false})
			s.append({"pts": _limb(Vector2(-0.02, 0.12), Vector2(0.08, 0.9), 0.14), "dark": false})
		2:   # Bó tay: a hand over the face
			s.append({"pts": _circle(Vector2(0.0, -0.62), 0.2, 12), "dark": false})
			s.append({"pts": _limb(Vector2(0.0, -0.4), Vector2(0.0, 0.2), 0.34), "dark": false})
			s.append({"pts": _limb(Vector2(0.15, -0.35), Vector2(0.42, -0.1), 0.1), "dark": false})
			s.append({"pts": _limb(Vector2(0.42, -0.1), Vector2(0.06, -0.62), 0.1), "dark": false})
			s.append({"pts": _circle(Vector2(0.04, -0.64), 0.1, 8), "dark": true})
			s.append({"pts": _limb(Vector2(-0.15, -0.35), Vector2(-0.32, 0.15), 0.1), "dark": false})
			s.append({"pts": _limb(Vector2(-0.08, 0.18), Vector2(-0.2, 0.9), 0.14), "dark": false})
			s.append({"pts": _limb(Vector2(0.08, 0.18), Vector2(0.2, 0.9), 0.14), "dark": false})
		3:   # Tấn Vovinam: a low wide stance, one fist forward
			s.append({"pts": _circle(Vector2(0.0, -0.6), 0.17, 12), "dark": false})
			s.append({"pts": _limb(Vector2(0.0, -0.42), Vector2(0.0, 0.1), 0.3), "dark": false})
			s.append({"pts": _limb(Vector2(0.12, -0.32), Vector2(0.8, -0.32), 0.11), "dark": false})
			s.append({"pts": _limb(Vector2(-0.12, -0.32), Vector2(-0.35, -0.05), 0.11), "dark": false})
			s.append({"pts": _limb(Vector2(-0.1, 0.08), Vector2(-0.55, 0.42), 0.14), "dark": false})
			s.append({"pts": _limb(Vector2(-0.55, 0.42), Vector2(-0.62, 0.9), 0.14), "dark": false})
			s.append({"pts": _limb(Vector2(0.1, 0.08), Vector2(0.55, 0.42), 0.14), "dark": false})
			s.append({"pts": _limb(Vector2(0.55, 0.42), Vector2(0.62, 0.9), 0.14), "dark": false})
		4:   # Ngủ gật: the head dropped to one side and two little z's
			s.append({"pts": _circle(Vector2(-0.22, -0.45), 0.18, 12), "dark": false})
			s.append({"pts": _limb(Vector2(-0.05, -0.3), Vector2(-0.05, 0.25), 0.32), "dark": false})
			s.append({"pts": _limb(Vector2(-0.1, 0.22), Vector2(-0.2, 0.9), 0.14), "dark": false})
			s.append({"pts": _limb(Vector2(0.05, 0.22), Vector2(0.15, 0.9), 0.14), "dark": false})
			s.append_array(_zee(Vector2(0.3, -0.55), 0.18))
			s.append_array(_zee(Vector2(0.62, -0.85), 0.12))
		5:   # Vẫy gọi: one arm raised high
			s.append({"pts": _circle(Vector2(0.0, -0.6), 0.18, 12), "dark": false})
			s.append({"pts": _limb(Vector2(0.0, -0.4), Vector2(0.0, 0.2), 0.32), "dark": false})
			s.append({"pts": _limb(Vector2(0.14, -0.34), Vector2(0.48, -0.62), 0.1), "dark": false})
			s.append({"pts": _limb(Vector2(0.48, -0.62), Vector2(0.56, -0.95), 0.1), "dark": false})
			s.append({"pts": _limb(Vector2(-0.14, -0.34), Vector2(-0.3, 0.15), 0.1), "dark": false})
			s.append({"pts": _limb(Vector2(-0.08, 0.18), Vector2(-0.2, 0.9), 0.14), "dark": false})
			s.append({"pts": _limb(Vector2(0.08, 0.18), Vector2(0.2, 0.9), 0.14), "dark": false})
		6:   # Nằm ăn vạ: flat on the ground, one arm flung up
			s.append({"pts": _circle(Vector2(-0.7, 0.35), 0.17, 12), "dark": false})
			s.append({"pts": _limb(Vector2(-0.52, 0.42), Vector2(0.1, 0.42), 0.3), "dark": false})
			s.append({"pts": _limb(Vector2(0.08, 0.38), Vector2(0.85, 0.32), 0.13), "dark": false})
			s.append({"pts": _limb(Vector2(0.08, 0.48), Vector2(0.85, 0.6), 0.13), "dark": false})
			s.append({"pts": _limb(Vector2(-0.4, 0.32), Vector2(-0.3, -0.1), 0.1), "dark": false})
			s.append({"pts": PackedVector2Array([Vector2(-0.95, 0.65), Vector2(0.95, 0.65), Vector2(0.95, 0.72), Vector2(-0.95, 0.72)]), "dark": false})
		_:
			s.append({"pts": _circle(Vector2.ZERO, 0.45, 16), "dark": false})
			s.append({"pts": _circle(Vector2.ZERO, 0.3, 16), "dark": true})
	return s


static func draw(ci: CanvasItem, icon: int, center: Vector2, size: float, col: Color, dark: Color) -> void:
	var k: float = size * 0.5
	for sh: Dictionary in shapes(icon):
		var src: PackedVector2Array = sh["pts"]
		var pts := PackedVector2Array()
		pts.resize(src.size())
		for i: int in src.size():
			pts[i] = center + src[i] * k
		ci.draw_colored_polygon(pts, dark if bool(sh["dark"]) else col)


## A bar from a to b, w wide (an arm, a leg, a torso).
static func _limb(a: Vector2, b: Vector2, w: float) -> PackedVector2Array:
	var d: Vector2 = (b - a).normalized() if (b - a).length_squared() > 1e-6 else Vector2.DOWN
	var n := Vector2(-d.y, d.x) * w * 0.5
	return PackedVector2Array([a + n, b + n, b - n, a - n])


## A small "z" drawn as three bars (top, diagonal, bottom), size s, centred at c.
static func _zee(c: Vector2, s: float) -> Array:
	var h: float = s * 0.5
	var t: float = s * 0.22
	return [
		{"pts": _limb(c + Vector2(-h, -h), c + Vector2(h, -h), t), "dark": false},
		{"pts": _limb(c + Vector2(h, -h), c + Vector2(-h, h), t), "dark": false},
		{"pts": _limb(c + Vector2(-h, h), c + Vector2(h, h), t), "dark": false},
	]
