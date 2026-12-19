extends GutTest

var catalog: JsonContentCatalog
var heroes: HeroService


func before_each() -> void:
	catalog = JsonContentCatalog.new("res://content")
	heroes = HeroService.new(catalog)


func _hero(job := "lame") -> Hero:
	return heroes.create("Aldric", job, Appearance.new()).value


func _small_grid() -> SphereGrid:
	return SphereGrid.from_dict({
		"points_per_level": 3,
		"sectors": [{"id": "lame", "name": "Voie de la Lame", "color": "#ff0000", "angle": 0}, {"id": "arc", "name": "Voie des Arcanes", "color": "#0000ff", "angle": 180}],
		"starts": {"lame": "s"},
		"nodes": [
			{"id": "s", "kind": "start", "sector": "lame", "links": ["a"]},
			{"id": "a", "kind": "minor", "sector": "lame", "stats": {"attack": 5}, "links": ["s", "b", "k"]},
			{"id": "b", "kind": "notable", "sector": "lame", "mods": {"attack_pct": 0.5, "crit_power": 0.2}, "links": ["a", "c"]},
			{"id": "c", "kind": "skill", "sector": "lame", "skill": "lame_whirl", "links": ["b"]},
			{"id": "k", "kind": "skill", "sector": "arc", "skill": "arc_wind", "links": ["a"]},
			{"id": "far", "kind": "minor", "sector": "arc", "links": []},
		],
	})


func test_content_references_are_consistent() -> void:
	assert_eq(catalog.validate(), [] as Array[String])
	assert_eq(catalog.list_jobs().size(), 4)


func test_every_job_starts_on_the_grid_next_to_its_first_skill() -> void:
	var grid := catalog.get_sphere_grid()
	for job in catalog.list_jobs():
		var hero := _hero(job.id)
		var costs: Array[int] = []
		for node: SphereGrid.GridNode in grid.nodes.values():
			if node.kind == "skill" and grid.skill_usable(hero, node):
				costs.append(grid.path_to(hero, node.id).size())
		costs.sort()
		assert_eq(costs.size(), 3, job.id)
		assert_lt(costs[0], 4, job.id)


func _nearest_skill(hero: Hero, grid: SphereGrid) -> SphereGrid.GridNode:
	var best: SphereGrid.GridNode = null
	for node: SphereGrid.GridNode in grid.nodes.values():
		if node.kind == "skill" and grid.skill_usable(hero, node):
			if best == null or grid.path_to(hero, node.id).size() < grid.path_to(hero, best.id).size():
				best = node
	return best


func test_create_rejects_bad_input() -> void:
	assert_eq(heroes.create("   ", "lame", Appearance.new()).error, "name_empty")
	assert_eq(heroes.create("Aldric", "nope", Appearance.new()).error, "job_unknown")
	assert_eq(heroes.create("Un nom bien trop long ici", "lame", Appearance.new()).error, "name_too_long")


func test_leveling_grants_grid_points() -> void:
	var hero := _hero()
	var gained := heroes.grant_experience(hero, Leveling.experience_to_next(1) + Leveling.experience_to_next(2))
	assert_eq(gained, 2)
	assert_eq(hero.level, 3)
	assert_eq(hero.grid_points, 2 * catalog.get_sphere_grid().points_per_level)


func test_allocation_walks_the_shortest_path_and_costs_each_node() -> void:
	var grid := _small_grid()
	var hero := Hero.new()
	hero.job_id = "lame"
	assert_eq(grid.check_path(hero, "c"), "grid_no_points")
	assert_eq(grid.path_to(hero, "c"), ["a", "b", "c"] as Array[String])
	assert_eq(grid.check_path(hero, "far"), "grid_unreachable")
	assert_eq(grid.check_path(hero, "s"), "grid_owned")
	hero.grid_points = 3
	assert_eq(grid.check_path(hero, "c"), "")
	hero.grid_nodes.append_array(["a", "b"])
	assert_eq(grid.path_to(hero, "c"), ["c"] as Array[String])
	var open := grid.reachable(hero).keys()
	open.sort()
	assert_eq(open, ["c", "k"])


func test_grid_changes_stats_passives_and_skills() -> void:
	var grid := _small_grid()
	var job := catalog.get_job("lame")
	var hero := Hero.new()
	hero.job_id = "lame"
	var before := Leveling.stats_for(hero, job, grid).attack
	hero.grid_nodes.append_array(["a", "b", "c", "k"])
	assert_almost_eq(Leveling.stats_for(hero, job, grid).attack, (before + 5.0) * 1.5, 0.001)
	assert_almost_eq(grid.passives_for(hero).value("crit_power"), 0.2, 0.001)
	assert_eq(grid.skills_for(hero), ["lame_whirl"] as Array[String])


func test_passives_shape_hits() -> void:
	var passives := Passives.new()
	passives.add({"damage_pct": 0.1, "element_fire": 0.2, "family_staff": 0.1, "low_hp_damage": 0.3, "crit_power": 0.25, "broken_damage": 0.4,
		"shield_hits": 1, "boost_gain": 0.5, "damage_taken": -0.3, "cooldown": 0.9, "heal_power": 0.5})
	var mods := HitModifiers.new()
	passives.outgoing("fire", "staff", false, 1.0, mods)
	assert_almost_eq(mods.power, 1.4, 0.001)
	assert_almost_eq(mods.crit_power, 0.25, 0.001)
	assert_almost_eq(mods.broken_bonus, 0.4, 0.001)
	assert_eq(mods.extra_shield_hits, 1)
	var desperate := HitModifiers.new()
	passives.outgoing("ice", "bow", false, 0.2, desperate)
	assert_almost_eq(desperate.power, 1.4, 0.001)
	var healing := HitModifiers.new()
	passives.outgoing("light", "mace", true, 1.0, healing)
	assert_almost_eq(healing.power, 1.5, 0.001)
	assert_eq(healing.crit_power, 0.0)
	var taken := HitModifiers.new()
	passives.incoming(taken)
	assert_almost_eq(taken.mitigation, 0.7, 0.001)
	assert_almost_eq(passives.cooldown_factor(), 1.0 - Passives.MAX_COOLDOWN, 0.001)


func test_talent_mechanics() -> void:
	var passives := Passives.new()
	passives.add({"convert_defense_to_attack": 0.5, "defense_pct": 1.0, "imbue_fire": 1, "imbue_ice": 1, "imbue_wind": 0,
		"splash": 0.3, "chain": 2, "pierce": 1, "projectiles": 1, "kill_burst": 0.8, "kill_heal": 0.05, "thorns": 0.4, "opening": 0.5})
	var stats := passives.scale_stats(Stats.from_dict({"attack": 10, "defense": 20}))
	assert_almost_eq(stats.defense, 40.0, 0.001)
	assert_almost_eq(stats.attack, 30.0, 0.001)
	assert_eq(passives.imbued(), ["fire", "ice"] as Array[String])
	assert_almost_eq(passives.splash(), 0.3, 0.001)
	assert_eq(passives.chain(), 2)
	assert_eq(passives.pierce(), 1)
	assert_eq(passives.extra_projectiles(), 1)
	assert_almost_eq(passives.kill_burst(), 0.8, 0.001)
	assert_almost_eq(passives.kill_heal(), 0.05, 0.001)
	assert_almost_eq(passives.thorns(), 0.4, 0.001)
	var fresh := HitModifiers.new()
	passives.outgoing("sword", "sword_1h", false, 1.0, fresh, true)
	assert_almost_eq(fresh.power, 1.5, 0.001)
	var worn := HitModifiers.new()
	passives.outgoing("sword", "sword_1h", false, 1.0, worn, false)
	assert_almost_eq(worn.power, 1.0, 0.001)


func test_stat_preview_does_not_touch_the_hero() -> void:
	var hero := _hero()
	var grid := catalog.get_sphere_grid()
	var target := ""
	for node: SphereGrid.GridNode in grid.nodes.values():
		if node.kind == "minor" and node.stats.max_hp > 0.0 and not grid.path_to(hero, node.id).is_empty():
			target = node.id
			break
	var path := grid.path_to(hero, target)
	var before := heroes.stats_of(hero).max_hp
	var preview := heroes.stats_with(hero, path)
	assert_gt(preview.max_hp, before)
	assert_eq(hero.grid_nodes.size(), 0)
	assert_almost_eq(heroes.stats_of(hero).max_hp, before, 0.001)


func test_allocate_and_reset_through_the_service() -> void:
	var hero := _hero()
	var grid := catalog.get_sphere_grid()
	var nearest := _nearest_skill(hero, grid)
	var skill_node := nearest.id
	assert_eq(heroes.allocate(hero, skill_node).error, "grid_no_points")
	hero.grid_points = 9
	var cost := grid.path_to(hero, skill_node).size()
	assert_true(heroes.allocate(hero, skill_node).is_ok())
	assert_eq(hero.grid_points, 9 - cost)
	assert_has(heroes.moveset_of(hero)["skills"], nearest.skill)
	assert_eq(heroes.reset_grid(hero), cost)
	assert_eq(hero.grid_points, 9)
	assert_does_not_have(heroes.moveset_of(hero)["skills"], nearest.skill)


func test_old_saves_get_their_points_back() -> void:
	var data := _hero().to_dict()
	data.erase("grid_points")
	data.erase("grid_nodes")
	data["level"] = 5
	var hero := Hero.from_dict(data)
	heroes.prepare(hero)
	assert_eq(hero.grid_points, 4 * catalog.get_sphere_grid().points_per_level)
	assert_eq(hero.grid_nodes.size(), 0)


func test_save_round_trip() -> void:
	var repository := InMemorySaveRepository.new()
	var saves := SaveService.new(repository)
	var session := GameSession.new()
	session.hero = _hero("clerc")
	session.hero.grid_nodes.append("clerc_l1_00")
	session.clock.minute = 1234.0
	assert_eq(saves.save(1, session), OK)
	var restored := GameSession.new()
	assert_true(saves.load_into(1, restored).is_ok())
	assert_eq(restored.hero.to_dict(), session.hero.to_dict())
	assert_eq(restored.clock.minute, 1234.0)
	assert_eq(saves.load_into(2, restored).error, "save_missing")
