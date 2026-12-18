extends GutTest

const SIZE := 10

var catalog: JsonContentCatalog
var heroes: HeroService


func before_each() -> void:
	catalog = JsonContentCatalog.new("res://content")
	heroes = HeroService.new(catalog)


func _hero(job_id := "arcaniste") -> Hero:
	return heroes.create("Test", job_id, Appearance.new()).value


func test_learned_skills_fill_the_bar_in_order() -> void:
	var hero := _hero()
	var bar := heroes.hotbar_of(hero, SIZE)
	assert_eq(bar.size(), SIZE)
	assert_eq(bar.slice(0, 3), catalog.get_job("arcaniste").skills)
	assert_eq(bar[SIZE - 1], "")


func test_a_skill_moved_to_another_slot_stays_there_and_is_saved() -> void:
	var hero := _hero()
	var first := catalog.get_job("arcaniste").skills[0]
	assert_true(heroes.assign_skill(hero, 9, first, SIZE).is_ok())
	var bar := heroes.hotbar_of(Hero.from_dict(hero.to_dict()), SIZE)
	assert_eq(bar[9], first)
	assert_eq(bar.count(first), 1, "une compétence n'occupe qu'un emplacement")


func test_only_learned_skills_go_on_the_bar() -> void:
	var hero := _hero()
	assert_eq(heroes.assign_skill(hero, 0, "clerc_heal", SIZE).error, "skill_not_learned")
	assert_eq(heroes.assign_skill(hero, SIZE, catalog.get_job("arcaniste").skills[0], SIZE).error, "slot_unknown")


func test_every_hotbar_slot_has_a_key() -> void:
	for action in InputSetup.hotbar():
		assert_true(InputSetup.actions().has(action), action)
		assert_false(InputSetup.labels(action)["keyboard"].is_empty(), action)
