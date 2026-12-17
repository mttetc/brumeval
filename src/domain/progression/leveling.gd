## Courbe d'expérience et montée de niveau.
class_name Leveling
extends RefCounted

const MAX_LEVEL := 50
const TALENT_POINTS_PER_LEVEL := 1


static func experience_to_next(level: int) -> int:
	return int(round(30.0 * pow(float(level), 1.6)))


## Ajoute de l'expérience au héros. Renvoie le nombre de niveaux gagnés.
static func grant(hero: Hero, amount: int) -> int:
	var gained := 0
	hero.experience += amount
	while hero.level < MAX_LEVEL and hero.experience >= experience_to_next(hero.level):
		hero.experience -= experience_to_next(hero.level)
		hero.level += 1
		hero.talent_points += TALENT_POINTS_PER_LEVEL
		gained += 1
	return gained


## Statistiques effectives : base du job, croissance par niveau, talents.
static func stats_for(hero: Hero, job: JobDefinition, tree: TalentTree) -> Stats:
	var stats := job.base_stats.plus(job.growth.times(hero.level - 1))
	if tree != null:
		stats = stats.plus(tree.bonus_for(hero))
	return stats
