extends GutTest

var catalog: JsonContentCatalog
var heroes: HeroService


func before_each() -> void:
	catalog = JsonContentCatalog.new("res://content")
	heroes = HeroService.new(catalog)


func _hero(job := "lame") -> Hero:
	return heroes.create("Aldric", job, Appearance.new()).value


func test_content_references_are_consistent() -> void:
	assert_eq(catalog.validate(), [] as Array[String])
	assert_eq(catalog.list_jobs().size(), 4)


func test_create_rejects_bad_input() -> void:
	assert_eq(heroes.create("   ", "lame", Appearance.new()).error, "name_empty")
	assert_eq(heroes.create("Aldric", "nope", Appearance.new()).error, "job_unknown")
	assert_eq(heroes.create("Un nom bien trop long ici", "lame", Appearance.new()).error, "name_too_long")


func test_leveling_grants_talent_points() -> void:
	var hero := _hero()
	var gained := heroes.grant_experience(hero, Leveling.experience_to_next(1) + Leveling.experience_to_next(2))
	assert_eq(gained, 2)
	assert_eq(hero.level, 3)
	assert_eq(hero.talent_points, 2)


func test_talent_requires_parent_and_points() -> void:
	var hero := _hero()
	assert_eq(heroes.unlock_talent(hero, "lame_force_1").error, "talent_no_points")
	hero.talent_points = 5
	assert_eq(heroes.unlock_talent(hero, "lame_force_2").error, "talent_locked")
	assert_true(heroes.unlock_talent(hero, "lame_force_1").is_ok())
	assert_eq(heroes.unlock_talent(hero, "lame_force_1").error, "talent_already_unlocked")
	assert_eq(hero.talent_points, 4)


func test_talents_change_stats_and_moveset() -> void:
	var hero := _hero()
	var before := heroes.stats_of(hero).attack
	hero.talent_points = 10
	for id in ["lame_force_1", "lame_force_2", "lame_whirl"]:
		assert_true(heroes.unlock_talent(hero, id).is_ok(), id)
	assert_eq(heroes.stats_of(hero).attack, before + 10.0)
	assert_has(heroes.moveset_of(hero)["skills"], "lame_whirl")


func test_save_round_trip() -> void:
	var repository := InMemorySaveRepository.new()
	var saves := SaveService.new(repository)
	var session := GameSession.new()
	session.hero = _hero("clerc")
	session.hero.unlocked_talents.append("clerc_oath_1")
	session.clock.minute = 1234.0
	assert_eq(saves.save(1, session), OK)
	var restored := GameSession.new()
	assert_true(saves.load_into(1, restored).is_ok())
	assert_eq(restored.hero.to_dict(), session.hero.to_dict())
	assert_eq(restored.clock.minute, 1234.0)
	assert_eq(saves.load_into(2, restored).error, "save_missing")
