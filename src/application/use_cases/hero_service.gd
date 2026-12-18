## Cas d'usage autour du héros : création, statistiques, talents, expérience, armes.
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
	var job := _catalog.get_job(hero.job_id)
	return Leveling.stats_for(hero, job, _catalog.get_talent_tree(job.talent_tree))


## Combo, attaque lourde et compétences disponibles, débloquées comprises.
func moveset_of(hero: Hero) -> Dictionary:
	var job := _catalog.get_job(hero.job_id)
	var skills: Array[String] = job.skills.duplicate()
	var tree := _catalog.get_talent_tree(job.talent_tree)
	if tree != null:
		for skill in tree.skills_for(hero):
			if skill not in skills:
				skills.append(skill)
	return {"combo": job.combo, "heavy": job.heavy, "skills": skills}


func to_combatant(hero: Hero) -> Combatant:
	var combatant := Combatant.new("hero", stats_of(hero), hero.level)
	combatant.display_name = hero.name
	return combatant


func unlock_talent(hero: Hero, talent_id: String) -> Result:
	var tree := _catalog.get_talent_tree(_catalog.get_job(hero.job_id).talent_tree)
	if tree == null:
		return Result.fail("talent_unknown")
	var error := tree.check_unlock(hero, talent_id)
	if not error.is_empty():
		return Result.fail(error)
	hero.talent_points -= tree.nodes[talent_id].cost
	hero.unlocked_talents.append(talent_id)
	return Result.ok(tree.nodes[talent_id])


func family_of(hero: Hero) -> WeaponFamily:
	var weapon := _catalog.get_weapon(hero.weapon_for(_catalog.get_job(hero.job_id)))
	return _catalog.get_weapon_family(weapon.family) if weapon != null else null


## Armes que le héros possède : celle de départ, puis celles ramassées.
func weapons_of(hero: Hero) -> Array[String]:
	var owned: Array[String] = [_catalog.get_job(hero.job_id).starting_weapon]
	for id in hero.found_weapons:
		if id not in owned:
			owned.append(id)
	return owned


## Arme laissée par un ennemi vaincu : une arme que la classe manie et que le héros n'a
## pas encore, ou "" si le tirage `roll` (dans [0, 1[) dépasse `chance`. `pick` (dans
## [0, 1[) choisit parmi les candidates.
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


## Ramasse une arme : elle rejoint les armes du héros, et il l'empoigne aussitôt si sa
## classe la manie. Valeur : vrai si elle est équipée.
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


## Équipe une arme possédée que la classe sait manier.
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


## Renvoie le nombre de niveaux gagnés.
func grant_experience(hero: Hero, amount: int) -> int:
	return Leveling.grant(hero, amount)
