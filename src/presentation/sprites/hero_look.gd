## Palette d'un héros : celle de son job, recolorée selon le créateur.
class_name HeroLook
extends RefCounted


static func palette(hero: Hero) -> ImageTexture:
	var options := App.catalog.get_appearance_options()
	var look := hero.appearance
	var overrides := {}
	_pick(overrides, "hair", options.get("hair_colors", []), look.hair_color)
	_pick(overrides, "skin", options.get("skin_tones", []), look.skin_tone)
	_pick(overrides, "eye", options.get("eye_colors", []), look.eye_color)
	if look.outfit_color >= 0:
		_pick(overrides, "main", options.get("outfit_colors", []), look.outfit_color)
	return SpriteLibrary.palette(App.catalog.get_palette("jobs", hero.job_id), App.catalog.get_materials(), overrides)


static func _pick(overrides: Dictionary, material: String, choices: Array, index: int) -> void:
	if index >= 0 and index < choices.size():
		overrides[material] = choices[index]["ramp"]
