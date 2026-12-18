## Règles du relief des lieux générés (tools/spritegen/mapgen.py) : on doit toujours pouvoir
## sortir de l'eau à pied, et la rivière offre des gués (où l'on se bat) et des fosses
## (où l'on nage).
extends GutTest

const MAPS := ["brumeval", "testbed"]
## Pente qu'on monte en marchant : la berge est taillée à 30°, le lit d'une fosse à 35°.
const MAX_SLOPE_DEG := 37.0


func _map(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://assets/maps/%s.json" % id))


func test_river_banks_can_always_be_climbed_on_foot() -> void:
	for id in MAPS:
		var data := _map(id)
		var ground: Dictionary = data["ground"]
		var heights := Marshalls.base64_to_raw(ground["heights"]).to_float32_array()
		var nx := int(ground["size"][0])
		var nz := int(ground["size"][1])
		var spacing := float(ground["spacing"])
		var origin := Vector2(ground["origin"][0], ground["origin"][1])
		var river: Dictionary = data["river"]
		var center: Array = river["center"]
		var falls: Array = river["falls"]
		var limit := tan(deg_to_rad(MAX_SLOPE_DEG)) * spacing
		var too_steep := 0
		var first := ""
		for iz in range(1, nz - 1):
			for ix in range(1, nx - 1):
				var p := origin + Vector2(ix, iz) * spacing
				if not _near_river(p, center, float(river["width"]) * 0.5 + 1.5) or _near_fall(p, falls):
					continue
				var h := heights[iz * nx + ix]
				var steepest := maxf(absf(heights[iz * nx + ix + 1] - h), absf(heights[(iz + 1) * nx + ix] - h))
				if steepest > limit:
					too_steep += 1
					if first.is_empty():
						first = "%s (%.1f, %.1f)" % [id, p.x, p.y]
		assert_eq(too_steep, 0, "berge trop raide pour en sortir à pied, par exemple en " + first)


func test_river_has_fords_and_swimming_pools() -> void:
	var depths: Array = _map("brumeval")["river"]["depths"]
	var fords := depths.filter(func(d: float) -> bool: return d < 0.6).size()
	var pools := depths.filter(func(d: float) -> bool: return d > Player.SWIM_DEPTH + 0.3).size()
	assert_gt(fords, depths.size() / 2, "la rivière se passe à gué presque partout")
	assert_gt(pools, 0, "il y a au moins une fosse où l'on nage")


func _near_river(p: Vector2, center: Array, reach: float) -> bool:
	for c: Array in center:
		if p.distance_squared_to(Vector2(c[0], c[1])) < reach * reach:
			return true
	return false


func _near_fall(p: Vector2, falls: Array) -> bool:
	for fall: Dictionary in falls:
		if p.distance_to(Vector2(fall["at"][0], fall["at"][1])) < float(fall["width"]) + 3.0:
			return true
	return false
