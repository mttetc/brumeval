class_name ContentColors
extends RefCounted


static func decode(value: Variant) -> Variant:
	if value is Dictionary:
		var out := {}
		for key: Variant in value:
			out[key] = decode(value[key])
		return out
	if value is Array:
		if _is_color(value):
			return Color(value[0], value[1], value[2], value[3] if value.size() > 3 else 1.0)
		return (value as Array).map(func(item: Variant) -> Variant: return decode(item))
	return value


static func _is_color(values: Array) -> bool:
	if values.size() < 3 or values.size() > 4:
		return false
	for item: Variant in values:
		if not (item is float or item is int):
			return false
	return true
