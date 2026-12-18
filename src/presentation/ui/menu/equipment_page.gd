class_name EquipmentPage
extends MenuPage


func help() -> String:
	return "Armes et objets portés."


func build() -> void:
	var job := App.catalog.get_job(hero.job_id)
	add_child(UiTheme.label("Équipement", 40))
	var header := section("Arme en main")
	header.position = Vector2(0, 70)
	add_child(header)
	var weapon := App.catalog.get_weapon(hero.weapon_for(job))
	var family := App.catalog.get_weapon_family(weapon.family)
	var glyph := UiTheme.icon(UiTheme.glyph(family.damage_type), 34.0)
	glyph.position = Vector2(14, 120)
	add_child(glyph)
	var name := UiTheme.label(weapon.name, 30)
	name.position = Vector2(64, 116)
	add_child(name)
	var kind := UiTheme.label(family.name, 22, UiTheme.MUTED)
	kind.position = Vector2(0, 122)
	kind.size = Vector2(WIDTH - 16, 30)
	kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(kind)

	var allowed := section("Armes de la classe")
	allowed.position = Vector2(0, 190)
	add_child(allowed)
	var index := 0
	for family_id in job.weapon_families:
		var entry := App.catalog.get_weapon_family(family_id)
		var icon := UiTheme.icon(UiTheme.glyph(entry.damage_type), 28.0)
		icon.position = Vector2(14 + (index % 2) * 520, 240 + int(index / 2) * 46)
		add_child(icon)
		var label := UiTheme.label(entry.name, 25)
		label.position = icon.position + Vector2(44, -4)
		add_child(label)
		index += 1
