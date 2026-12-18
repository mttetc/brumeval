## Palette d'un héros : celle de son job, recolorée selon le créateur.
class_name HeroLook
extends RefCounted


static func palette(hero: Hero) -> ImageTexture:
	return palette_for(hero.job_id, hero.appearance)


static func palette_for(job_id: String, look: Appearance) -> ImageTexture:
	var options := App.catalog.get_appearance_options()
	var overrides := {}
	_pick(overrides, "hair", options.get("hair_colors", []), look.hair_color)
	_pick(overrides, "skin", options.get("skin_tones", []), look.skin_tone)
	_pick(overrides, "eye", options.get("eye_colors", []), look.eye_color)
	if look.outfit_color >= 0:
		_pick(overrides, "main", options.get("outfit_colors", []), look.outfit_color)
	return SpriteLibrary.palette(App.catalog.get_palette("jobs", job_id), App.catalog.get_materials(), overrides)


static func anim(hero: Hero, role: String) -> String:
	return job_anim(hero.job_id, App.heroes.family_of(hero), role)


static func job_anim(job_id: String, family: WeaponFamily, role: String) -> String:
	if family == null:
		family = App.catalog.get_weapon_family(App.catalog.get_job(job_id).weapon_families[0])
	return family.anim(role)


## Planche de l'arme tenue par ce héros (même carrure que son corps).
static func weapon_sheet(hero: Hero) -> String:
	return weapon_sheet_for(hero.weapon_for(App.catalog.get_job(hero.job_id)), hero.appearance.body)


static func weapon_sheet_for(weapon_id: String, body: String) -> String:
	return "weapons/%s_%s" % [weapon_id, body]


static func weapon_palette(weapon_id: String) -> Texture2D:
	return SpriteLibrary.cached_palette("weapon:" + weapon_id, App.catalog.get_palette("weapons", weapon_id), App.catalog.get_materials())


static func _pick(overrides: Dictionary, material: String, choices: Array, index: int) -> void:
	if index >= 0 and index < choices.size():
		overrides[material] = choices[index]["ramp"]
