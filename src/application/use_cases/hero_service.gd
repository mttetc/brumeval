## Cas d'usage autour du héros : création, statistiques, talents, expérience.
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


## Renvoie le nombre de niveaux gagnés.
func grant_experience(hero: Hero, amount: int) -> int:
	return Leveling.grant(hero, amount)
