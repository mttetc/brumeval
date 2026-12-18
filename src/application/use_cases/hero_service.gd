class_name HeroService
extends RefCounted

var _catalog: ContentCatalog


func _init(catalog: ContentCatalog) -> void:
	_catalog = catalog


func create(hero_name: String, job_id: String, appearance: Appearance) -> Result:
	var name_error := Hero.validate_name(hero_name)
	if not name_error.is_empty():
		return Result.fail(name_error)
	if _catalog.get_job(job_id) == null:
		return Result.fail("job_unknown")
	var hero := Hero.new()
	hero.name = hero_name.strip_edges()
	hero.job_id = job_id
	hero.appearance = appearance
	return Result.ok(hero)


func stats_of(hero: Hero) -> Stats:
	return Leveling.stats_for(hero, _catalog.get_job(hero.job_id), _catalog.get_sphere_grid())


func passives_of(hero: Hero) -> Passives:
	return _catalog.get_sphere_grid().passives_for(hero)


func moveset_of(hero: Hero) -> Dictionary:
	var job := _catalog.get_job(hero.job_id)
	var skills: Array[String] = job.skills.duplicate()
	for skill in _catalog.get_sphere_grid().skills_for(hero):
		if skill not in skills:
			skills.append(skill)
	return {"combo": job.combo, "heavy": job.heavy, "skills": skills}


func prepare(hero: Hero) -> void:
	if hero.grid_points < 0:
		hero.grid_points = (hero.level - 1) * _catalog.get_sphere_grid().points_per_level


func to_combatant(hero: Hero) -> Combatant:
	var combatant := Combatant.new("hero", stats_of(hero), hero.level)
	combatant.display_name = hero.name
	return combatant


func allocate(hero: Hero, node_id: String) -> Result:
	var grid := _catalog.get_sphere_grid()
	var error := grid.check_path(hero, node_id)
	if not error.is_empty():
		return Result.fail(error)
	var path := grid.path_to(hero, node_id)
	hero.grid_points -= path.size()
	hero.grid_nodes.append_array(path)
	return Result.ok(path)


func reset_grid(hero: Hero) -> int:
	var refunded := hero.grid_nodes.size()
	hero.grid_points += refunded
	hero.grid_nodes.clear()
	return refunded


func family_of(hero: Hero) -> WeaponFamily:
	var weapon := _catalog.get_weapon(hero.weapon_for(_catalog.get_job(hero.job_id)))
	return _catalog.get_weapon_family(weapon.family) if weapon != null else null


func weapons_of(hero: Hero) -> Array[String]:
	var owned: Array[String] = [_catalog.get_job(hero.job_id).starting_weapon]
	for id in hero.found_weapons:
		if id not in owned:
			owned.append(id)
	return owned


func weapon_drop(hero: Hero, roll: float, pick: float, chance: float) -> String:
	if roll >= chance:
		return ""
	var job := _catalog.get_job(hero.job_id)
	var owned := weapons_of(hero)
	var candidates: Array[String] = []
	for weapon in _catalog.list_weapons():
		if job.can_wield(weapon) and weapon.id not in owned:
			candidates.append(weapon.id)
	if candidates.is_empty():
		return ""
	return candidates[mini(int(pick * candidates.size()), candidates.size() - 1)]


func pick_up_weapon(hero: Hero, weapon_id: String) -> Result:
	var weapon := _catalog.get_weapon(weapon_id)
	if weapon == null:
		return Result.fail("weapon_unknown")
	if weapon_id not in weapons_of(hero):
		hero.found_weapons.append(weapon_id)
	if not _catalog.get_job(hero.job_id).can_wield(weapon):
		return Result.ok(false)
	hero.weapon_id = weapon_id
	return Result.ok(true)


func equip_weapon(hero: Hero, weapon_id: String) -> Result:
	if weapon_id not in weapons_of(hero):
		return Result.fail("weapon_not_owned")
	if not _catalog.get_job(hero.job_id).can_wield(_catalog.get_weapon(weapon_id)):
		return Result.fail("weapon_wrong_family")
	hero.weapon_id = weapon_id
	return Result.ok(weapon_id)


func hotbar_of(hero: Hero, size: int) -> Array[String]:
	var learned: Array[String] = moveset_of(hero)["skills"]
	var bar: Array[String] = []
	bar.resize(size)
	bar.fill("")
	for i in mini(hero.hotbar.size(), size):
		if hero.hotbar[i] in learned:
			bar[i] = hero.hotbar[i]
	for skill in learned:
		if skill in bar:
			continue
		var free := bar.find("")
		if free == -1:
			break
		bar[free] = skill
	return bar


func assign_skill(hero: Hero, slot: int, skill_id: String, size: int) -> Result:
	if slot < 0 or slot >= size:
		return Result.fail("slot_unknown")
	var bar := hotbar_of(hero, size)
	if not skill_id.is_empty() and skill_id not in moveset_of(hero)["skills"]:
		return Result.fail("skill_not_learned")
	var previous := bar.find(skill_id) if not skill_id.is_empty() else -1
	if previous != -1:
		bar[previous] = bar[slot]
	bar[slot] = skill_id
	hero.hotbar = bar
	return Result.ok(bar)


func experience_for(level: int) -> int:
	var total := 0
	for step in range(1, mini(level, Leveling.MAX_LEVEL)):
		total += Leveling.experience_to_next(step)
	return total


func grant_experience(hero: Hero, amount: int) -> int:
	return Leveling.grant(hero, amount, _catalog.get_sphere_grid().points_per_level)
