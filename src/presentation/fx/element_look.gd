class_name ElementLook
extends RefCounted

const SOURCE := "res://content/element_looks.json"

static var _looks: Dictionary = {}


static func of(element: String) -> Dictionary:
	if _looks.is_empty():
		_looks = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	return _looks.get(element, {})


static func glow(element: String) -> Color:
	var look := of(element)
	return Color.html(String(look.get("glow", "#ffffff"))) * float(look.get("energy", 1.0))


static func base(element: String) -> Color:
	return Color.html(String(of(element).get("glow", "#ffffff")))


static func core(element: String) -> Color:
	return Color.html(String(of(element).get("core", "#ffffff")))


static func emitter(parent: Node3D, at: Vector3, element: String, extent: Vector3, scale: float = 1.0) -> GPUParticles3D:
	var look := of(element)
	if look.is_empty():
		return null
	var sheet := String(look["sheet"])
	var cells := int(Fx.SHEETS[sheet][0]) * int(Fx.SHEETS[sheet][1])
	var color := glow(element)
	var speed: Array = look["speed"]
	return Fx.burst(parent, at, {"one_shot": false, "amount": int(float(look["amount"]) * scale), "lifetime": float(look["lifetime"]),
		"speed_min": float(speed[0]), "speed_max": float(speed[1]), "gravity": float(look["gravity"]), "spread": 30.0, "damping": 0.6,
		"box": extent, "sheet": sheet, "frames": [0, cells - 1], "size": float(look["size"]) * scale, "shrink": true,
		"ramp": [Color(core(element) * 1.6, 0.0), Color(color, 0.95), Color(color * 0.55, 0.55), Color(color * 0.25, 0.0)]})
