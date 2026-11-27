# File: res://tests/support/street_spots_stub.gd
# Wave 10 fight2 test stub of the street contract: StreetLayer.finisher_spots(p, r) -> Array[Dictionary]
# {"kind", "xform", "mesh"}: a bin 2 m east and a bike 2 m west of p, plus an unknown kind Finishers must skip.
extends RefCounted

static var calls: int = 0


static func finisher_spots(p: Vector2, r: float) -> Array[Dictionary]:
	calls += 1
	var m := BoxMesh.new()
	m.size = Vector3(0.6, 1.0, 0.6)
	var out: Array[Dictionary] = []
	if r <= 0.0:
		return out
	out.append({"kind": "bin", "xform": Transform3D(Basis(), Vector3(p.x + 2.0, 0.0, p.y)), "mesh": m})
	out.append({"kind": "bike", "xform": Transform3D(Basis(Vector3.UP, 0.5), Vector3(p.x - 2.0, 0.0, p.y)), "mesh": m})
	out.append({"kind": "boat", "xform": Transform3D(), "mesh": m})
	return out
