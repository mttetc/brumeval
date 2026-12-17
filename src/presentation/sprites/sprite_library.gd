## Charge et met en cache les planches de sprites et les palettes.
class_name SpriteLibrary
extends RefCounted

static var _layouts: Dictionary[String, Dictionary] = {}
static var _palettes: Dictionary[String, ImageTexture] = {}


static func sheet(path: String) -> Texture2D:
	return load("res://assets/sprites/%s.png" % path)


static func layout(path: String) -> Dictionary:
	if not _layouts.has(path):
		_layouts[path] = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/%s.json" % path))
	return _layouts[path]


## Palette 16 x 16 : une ligne par matériau, une colonne par ton.
static func palette(ramps: Dictionary, materials: Dictionary, overrides: Dictionary = {}) -> ImageTexture:
	var image := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	var merged := ramps.duplicate()
	merged.merge(overrides, true)
	for material_name: String in merged:
		if not materials.has(material_name):
			continue
		var row := int(materials[material_name])
		var tones: Array = merged[material_name]
		for tone in tones.size():
			image.set_pixel(tone, row, Color.html(tones[tone]))
	return ImageTexture.create_from_image(image)


static func cached_palette(key: String, ramps: Dictionary, materials: Dictionary) -> ImageTexture:
	if not _palettes.has(key):
		_palettes[key] = palette(ramps, materials)
	return _palettes[key]
