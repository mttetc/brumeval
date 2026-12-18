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
	var heroes := HeroService.new(catalog)
	var hero: Hero = heroes.create("Aldric", "lame", Appearance.new()).value
	var job := catalog.get_job("lame")
	assert_eq(hero.weapon_for(job), "epee_courte")
	var sabre := heroes.make_item(hero, "sabre", "rare", "", 1)
	assert_true(heroes.pick_up(hero, sabre).value, "une arme plus rare se prend en main")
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


func _seeded(seed_value: int) -> RandomNumberGenerator:
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	return random


func test_rarer_items_roll_more_affixes_and_power() -> void:
	var table := catalog.get_loot_table()
	var base := catalog.get_weapon("epee_longue")
	var common := table.make("a", base, table.tier("common"), 1, _seeded(1))
	var epic := table.make("b", base, table.tier("epic"), 1, _seeded(1), "fire")
	assert_eq(common.mods.size(), 0)
	assert_eq(common.stats["attack"], 6.0)
	assert_gt(epic.stats["attack"], common.stats["attack"])
	assert_eq(epic.element, "fire")
	assert_eq(epic.name, "Épée longue de feu")
	assert_true(epic.mods.has("element_fire"))
	var rolled := epic.effects().size()
	assert_gte(rolled, 1 + 1 + 1, "implicite, enchantement et au moins un affixe distinct")
	var later := table.make("c", base, table.tier("common"), 11, _seeded(1))
	assert_gt(later.stats["attack"], common.stats["attack"], "le niveau de l'objet le renforce")


func test_luck_shifts_the_rarity_odds() -> void:
	var table := catalog.get_loot_table()
	assert_eq(table.pick_tier(1.0, 0.0).id, "common")
	assert_eq(table.pick_tier(1.0, 0.999999).id, "mythic")
	var plain := 0
	var lucky := 0
	for i in 200:
		var roll := float(i) / 200.0
		plain += table.pick_tier(1.0, roll).rank
		lucky += table.pick_tier(4.0, roll).rank
	assert_gt(lucky, plain)


func test_pickup_only_equips_a_better_wieldable_item() -> void:
	var heroes := HeroService.new(catalog, _seeded(7))
	var hero: Hero = heroes.create("Aldric", "clerc", Appearance.new()).value
	var starter := hero.equipped
	var junk := heroes.make_item(hero, "masse_benie", "common", "", 1)
	assert_false(heroes.pick_up(hero, junk).value, "même rareté, même niveau : on garde l'arme en main")
	var epic := heroes.make_item(hero, "etoile_du_matin", "epic", "dark", 3)
	assert_true(heroes.pick_up(hero, epic).value)
	var foreign := heroes.make_item(hero, "sabre", "legendary", "", 9)
	assert_false(heroes.pick_up(hero, foreign).value, "un clerc ne manie pas le sabre")
	assert_eq(heroes.equip(hero, foreign.uid).error, "weapon_wrong_family")
	assert_true(heroes.equip(hero, starter).is_ok())
	assert_eq(hero.items.size(), 4)
	var restored := Hero.from_dict(hero.to_dict())
	assert_eq(restored.to_dict(), hero.to_dict())


func test_enemy_drops_follow_the_class_and_the_level() -> void:
	var heroes := HeroService.new(catalog, _seeded(3))
	var hero: Hero = heroes.create("Aldric", "chasseur", Appearance.new()).value
	hero.level = 6
	var wolf := catalog.get_enemy("wolf")
	var drops := 0
	for i in 300:
		var item := heroes.roll_loot(hero, wolf)
		if item == null:
			continue
		drops += 1
		assert_eq(catalog.get_weapon(item.base).family, "bow")
		assert_eq(item.level, 6)
	assert_between(drops, 10, 60)


func test_item_bonuses_reach_stats_and_passives() -> void:
	var heroes := HeroService.new(catalog, _seeded(5))
	var hero: Hero = heroes.create("Aldric", "lame", Appearance.new()).value
	var before := heroes.stats_of(hero).attack
	var blade := heroes.make_item(hero, "epee_longue", "rare", "fire", 1)
	heroes.pick_up(hero, blade)
	assert_eq(heroes.stats_of(hero).attack, before - 4.0 + blade.stats["attack"])
	assert_almost_eq(heroes.passives_of(hero).value("element_fire"), blade.mods["element_fire"], 0.0001)


func test_old_saves_turn_found_weapons_into_items() -> void:
	var heroes := HeroService.new(catalog)
	var data: Dictionary = heroes.create("Aldric", "clerc", Appearance.new()).value.to_dict()
	data.erase("items")
	data.erase("equipped")
	data["weapon_id"] = "etoile_du_matin"
	data["found_weapons"] = ["etoile_du_matin", "masse_benie"]
	var hero := Hero.from_dict(data)
	heroes.prepare(hero)
	assert_eq(hero.items.size(), 2)
	assert_eq(hero.weapon_for(catalog.get_job("clerc")), "etoile_du_matin")
