## Armes équipables : chaque classe a son arme de départ, une arme ramassée remplace
## celle-ci si la classe sait la manier, et chaque arme a sa planche avec tous les gestes
## de sa famille (le jeu superpose l'arme au corps image par image).
extends GutTest

var catalog: JsonContentCatalog


func before_each() -> void:
	catalog = JsonContentCatalog.new("res://content")


func test_each_job_starts_with_a_weapon_it_can_wield() -> void:
	for job in catalog.list_jobs():
		var weapon := catalog.get_weapon(job.starting_weapon)
		assert_not_null(weapon, job.id)
		assert_true(job.can_wield(weapon), job.id)


func test_equipped_weapon_replaces_the_starting_one_and_is_saved() -> void:
	var job := catalog.get_job("lame")
	var hero := Hero.new()
	hero.job_id = "lame"
	hero.appearance = Appearance.new()
	assert_eq(hero.weapon_for(job), "epee_courte")
	hero.weapon_id = "sabre"
	assert_eq(Hero.from_dict(hero.to_dict()).weapon_for(job), "sabre")


func test_a_class_only_wields_its_weapon_family() -> void:
	assert_true(catalog.get_job("clerc").can_wield(catalog.get_weapon("etoile_du_matin")))
	assert_false(catalog.get_job("clerc").can_wield(catalog.get_weapon("sabre")))


func test_every_weapon_sheet_matches_the_body_that_holds_it() -> void:
	for job in catalog.list_jobs():
		var body: Dictionary = _layout("heroes/%s_a_0" % job.id)
		for weapon in catalog.list_weapons():
			if not job.can_wield(weapon):
				continue
			var family := catalog.get_weapon_family(weapon.family)
			for build in ["a", "b"]:
				var held := _layout("weapons/%s_%s" % [weapon.id, build])
				assert_eq(held["frame"], body["frame"], weapon.id)
				assert_eq(held["origin"], body["origin"], weapon.id)
				for role: String in family.moves:
					var anim := family.anim(role)
					assert_true(body["anims"].has(anim), "%s : %s" % [job.id, anim])
					assert_true(held["anims"].has(anim), "%s : %s" % [weapon.id, anim])
					assert_eq(held["anims"][anim]["frames"], catalog.get_move(family.move_id(role)).frames, anim)


func test_every_attack_role_has_a_move_in_each_family_of_its_class() -> void:
	for job in catalog.list_jobs():
		for family_id in job.weapon_families:
			var family := catalog.get_weapon_family(family_id)
			for attack_id in job.combo + [job.heavy] + job.skills:
				var role := String(catalog.get_attack(attack_id).presentation.get("anim", ""))
				if not role.is_empty():
					assert_true(family.has_role(role), "%s / %s : %s" % [family_id, attack_id, role])


func test_sheathed_moves_exist_for_every_body_and_weapon() -> void:
	for role in ["idle", "walk", "run", "swim"]:
		var anim := WeaponFamily.sheathed_anim(role)
		assert_true(_layout("heroes/clerc_a_0")["anims"].has(anim), anim)
		assert_true(_layout("weapons/masse_fer_a")["anims"].has(anim), anim)


func _layout(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/%s.json" % path))


func test_enemies_drop_weapons_the_class_lacks_then_stop() -> void:
	var heroes := HeroService.new(catalog)
	var hero: Hero = heroes.create("Aldric", "clerc", Appearance.new()).value
	assert_eq(heroes.weapon_drop(hero, 0.9, 0.0, 0.2), "", "le tirage rate")
	var first := heroes.weapon_drop(hero, 0.1, 0.0, 0.2)
	assert_true(first in ["etoile_du_matin", "masse_benie"], first)
	assert_true(heroes.pick_up_weapon(hero, first).value, "une masse se manie aussitôt")
	assert_eq(hero.weapon_for(catalog.get_job("clerc")), first)
	var second := heroes.weapon_drop(hero, 0.1, 0.0, 0.2)
	assert_ne(second, first)
	heroes.pick_up_weapon(hero, second)
	assert_eq(heroes.weapon_drop(hero, 0.1, 0.5, 0.2), "", "plus rien à trouver")
	assert_true(heroes.equip_weapon(hero, "masse_fer").is_ok(), "on revient à l'arme de départ")
	assert_eq(heroes.equip_weapon(hero, "sabre").error, "weapon_not_owned")
	assert_eq(heroes.weapons_of(Hero.from_dict(hero.to_dict())).size(), 3)
