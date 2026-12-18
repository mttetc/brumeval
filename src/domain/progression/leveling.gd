class_name Leveling
extends RefCounted

const MAX_LEVEL := 50


static func experience_to_next(level: int) -> int:
	return int(round(30.0 * pow(float(level), 1.6)))


static func grant(hero: Hero, amount: int, points_per_level: int) -> int:
	var gained := 0
	hero.experience += amount
	while hero.level < MAX_LEVEL and hero.experience >= experience_to_next(hero.level):
		hero.experience -= experience_to_next(hero.level)
		hero.level += 1
		hero.grid_points += points_per_level
		gained += 1
	return gained


static func stats_for(hero: Hero, job: JobDefinition, grid: SphereGrid) -> Stats:
	var stats := job.base_stats.plus(job.growth.times(hero.level - 1))
	if grid != null:
		stats = stats.plus(grid.bonus_for(hero))
	var held := hero.equipped_item()
	if held != null:
		stats = stats.plus(held.stat_bonus())
	return passives_for(hero, grid).scale_stats(stats)


static func passives_for(hero: Hero, grid: SphereGrid) -> Passives:
	var passives := grid.passives_for(hero) if grid != null else Passives.new()
	var held := hero.equipped_item()
	if held != null:
		passives.add(held.mods)
	return passives
