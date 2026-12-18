class_name SeasonMap
extends RefCounted

const METERS_PER_TEXEL := 2.0
const BLUR := 3


static func clear() -> void:
	var blank := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	blank.fill(Color(0, 0, 0, 0))
	var texture := ImageTexture.create_from_image(blank)
	RenderingServer.global_shader_parameter_set("season_light", texture)
	RenderingServer.global_shader_parameter_set("season_dark", texture)
	RenderingServer.global_shader_parameter_set("season_lift", texture)
	RenderingServer.global_shader_parameter_set("season_rect", Vector4(0, 0, 1, 1))


static func apply(level: Level) -> void:
	if level.kind != "outdoor" or level.zones.is_empty():
		clear()
		return
	var area := Rect2()
	for zone: Dictionary in level.zones:
		var r: Array = zone["rect"]
		var rect := Rect2(r[0], r[1], r[2], r[3])
		area = rect if area.size == Vector2.ZERO else area.merge(rect)
	area = area.grow(METERS_PER_TEXEL * BLUR)
	var width := ceili(area.size.x / METERS_PER_TEXEL)
	var height := ceili(area.size.y / METERS_PER_TEXEL)
	var light := Image.create(width, height, false, Image.FORMAT_RGBAF)
	var dark := Image.create(width, height, false, Image.FORMAT_RGBAF)
	var lift := Image.create(width, height, false, Image.FORMAT_RGBAF)
	var grades: Dictionary[String, ZoneGrade] = {}
	for y in height:
		for x in width:
			var point := area.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * METERS_PER_TEXEL
			var id := ZoneGrade.default_id()
			for zone: Dictionary in level.zones:
				var r: Array = zone["rect"]
				if Rect2(r[0], r[1], r[2], r[3]).has_point(point):
					id = String(zone.get("grade", id))
					break
			if not grades.has(id):
				grades[id] = ZoneGrade.named(id)
			var grade := grades[id]
			light.set_pixel(x, y, Color(grade.foliage_light, grade.foliage))
			dark.set_pixel(x, y, Color(grade.foliage_dark, grade.wash))
			lift.set_pixel(x, y, Color(grade.lift, 0.0, 0.0, 1.0))
	RenderingServer.global_shader_parameter_set("season_light", ImageTexture.create_from_image(_blurred(light)))
	RenderingServer.global_shader_parameter_set("season_dark", ImageTexture.create_from_image(_blurred(dark)))
	RenderingServer.global_shader_parameter_set("season_lift", ImageTexture.create_from_image(_blurred(lift)))
	RenderingServer.global_shader_parameter_set("season_rect", Vector4(area.position.x, area.position.y, area.size.x, area.size.y))


static func _blurred(source: Image) -> Image:
	var result := source
	for axis in 2:
		var pass_image := Image.create(source.get_width(), source.get_height(), false, Image.FORMAT_RGBAF)
		for y in source.get_height():
			for x in source.get_width():
				var sum := Color(0, 0, 0, 0)
				var count := 0
				for k in range(-BLUR, BLUR + 1):
					var sx := x + (k if axis == 0 else 0)
					var sy := y + (k if axis == 1 else 0)
					if sx < 0 or sy < 0 or sx >= source.get_width() or sy >= source.get_height():
						continue
					var c := result.get_pixel(sx, sy)
					sum = Color(sum.r + c.r, sum.g + c.g, sum.b + c.b, sum.a + c.a)
					count += 1
				pass_image.set_pixel(x, y, Color(sum.r / count, sum.g / count, sum.b / count, sum.a / count))
		result = pass_image
	return result
