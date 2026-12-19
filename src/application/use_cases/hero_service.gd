class_name HeroService
extends RefCounted

var _catalog: ContentCatalog
var _random: RandomNumberGenerator


func _init(catalog: ContentCatalog, random: RandomNumberGenerator = null) -> void:
	_catalog = catalog
	_random = random if random != null else RandomNumberGenerator.new()
	if random == null:
		_random.randomize()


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
	_give_starter(hero)
	return Result.ok(hero)


func stats_of(hero: Hero) -> Stats:
	return Leveling.stats_for(hero, _catalog.get_job(hero.job_id), _catalog.get_sphere_grid())


func stats_with(hero: Hero, extra_nodes: Array[String]) -> Stats:
	var trial := Hero.from_dict(hero.to_dict())
	for node_id in extra_nodes:
		if node_id not in trial.grid_nodes:
			trial.grid_nodes.append(node_id)
	return stats_of(trial)


func passives_of(hero: Hero) -> Passives:
	return Leveling.passives_for(hero, _catalog.get_sphere_grid())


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
	var legacy_held := hero.legacy_weapons[0] if not hero.legacy_weapons.is_empty() else ""
	for weapon_id in hero.legacy_weapons:
		var weapon := _catalog.get_weapon(weapon_id)
		if weapon != null:
			var item := make_item(hero, weapon_id, "common", "", 1)
			hero.items.append(item)
			if weapon_id == legacy_held and _catalog.get_job(hero.job_id).can_wield(weapon):
				hero.equipped = item.uid
	hero.legacy_weapons.clear()
	if hero.items.is_empty():
		_give_starter(hero)


func _give_starter(hero: Hero) -> void:
	var item := make_item(hero, _catalog.get_job(hero.job_id).starting_weapon, "common", "", 1)
	hero.items.append(item)
	hero.equipped = item.uid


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


func make_item(hero: Hero, weapon_id: String, rarity: String, element: String, level: int) -> Item:
	var table := _catalog.get_loot_table()
	return table.make(hero.next_uid(), _catalog.get_weapon(weapon_id), table.tier(rarity), level, _random, element)


func roll_loot(hero: Hero, enemy: EnemyDefinition, bonus: float = 1.0) -> Item:
	if _random.randf() >= enemy.weapon_drop * bonus:
		return null
	var job := _catalog.get_job(hero.job_id)
	var candidates: Array[String] = []
	for weapon in _catalog.list_weapons():
		if job.can_wield(weapon):
			candidates.append(weapon.id)
	if candidates.is_empty():
		return null
	var table := _catalog.get_loot_table()
	var chosen := table.pick_tier(enemy.loot_luck, _random.randf())
	var weapon_id := candidates[_random.randi_range(0, candidates.size() - 1)]
	return table.make(hero.next_uid(), _catalog.get_weapon(weapon_id), chosen, maxi(enemy.level, hero.level), _random)


func pick_up(hero: Hero, item: Item) -> Result:
	if _catalog.get_weapon(item.base) == null:
		return Result.fail("weapon_unknown")
	hero.items.append(item)
	var wieldable := _catalog.get_job(hero.job_id).can_wield(_catalog.get_weapon(item.base))
	if wieldable and _catalog.get_loot_table().better(item, hero.equipped_item()):
		hero.equipped = item.uid
		return Result.ok(true)
	return Result.ok(false)


func equip(hero: Hero, uid: String) -> Result:
	var item := hero.item(uid)
	if item == null:
		return Result.fail("item_not_owned")
	if not _catalog.get_job(hero.job_id).can_wield(_catalog.get_weapon(item.base)):
		return Result.fail("weapon_wrong_family")
	hero.equipped = uid
	return Result.ok(uid)


func tier_of(item: Item) -> LootTable.Tier:
	return _catalog.get_loot_table().tier(item.rarity)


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
