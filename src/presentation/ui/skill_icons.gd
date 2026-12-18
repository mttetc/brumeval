class_name SkillIcons
extends RefCounted

const UPSCALE := 4
const FALLBACK := "lame_slash"
const MOUSE := [
	".xxxxxxx.",
	"xaaaxbbbx",
	"xaaaxbbbx",
	"xaaaxbbbx",
	"xxxxxxxxx",
	"xooooooox",
	"xooooooox",
	"xooooooox",
	"xooooooox",
	".xooooox.",
	"..xxxxx..",
]

static var _cache: Dictionary[String, Texture2D] = {}


static func texture(id: String) -> Texture2D:
	var name := _base(id)
	if _cache.has(name):
		return _cache[name]
	var path := "res://assets/ui/icons/%s.png" % name
	if not ResourceLoader.exists(path):
		push_warning("Icône manquante : %s" % name)
		return texture(FALLBACK) if name != FALLBACK else null
	_cache[name] = crisp((load(path) as Texture2D).get_image())
	return _cache[name]


static func frame() -> Texture2D:
	if not _cache.has("@frame"):
		_cache["@frame"] = crisp((load("res://assets/ui/slot_frame.png") as Texture2D).get_image())
	return _cache["@frame"]


static func mouse(left: bool) -> Texture2D:
	var key := "@mouse_l" if left else "@mouse_r"
	if _cache.has(key):
		return _cache[key]
	var line := Color(0.07, 0.05, 0.1)
	var lit := Color(1.0, 0.76, 0.26)
	var body := Color(0.9, 0.87, 0.8)
	var image := Image.create_empty(MOUSE[0].length(), MOUSE.size(), false, Image.FORMAT_RGBA8)
	for y in MOUSE.size():
		var row: String = MOUSE[y]
		for x in row.length():
			match row[x]:
				"x":
					image.set_pixel(x, y, line)
				"a":
					image.set_pixel(x, y, lit if left else body)
				"b":
					image.set_pixel(x, y, body if left else lit)
				"o":
					image.set_pixel(x, y, body)
	_cache[key] = crisp(image)
	return _cache[key]


static func crisp(source: Image) -> ImageTexture:
	var image := source.duplicate() as Image
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	image.resize(image.get_width() * UPSCALE, image.get_height() * UPSCALE, Image.INTERPOLATE_NEAREST)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _base(id: String) -> String:
	var parts := id.split("_")
	if parts.size() > 1 and parts[-1].is_valid_int():
		parts.resize(parts.size() - 1)
	return "_".join(parts)
