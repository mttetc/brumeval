extends GutTest


func test_clock_wraps_days_and_reports_phase() -> void:
	var clock := GameClock.new()
	clock.real_seconds_per_day = 1440.0
	clock.minute = 23.0 * 60.0
	clock.advance(120.0)
	assert_eq(clock.day, 2)
	assert_eq(clock.label(), "01:00")
	assert_eq(clock.phase(), GameClock.Phase.NIGHT)
	clock.minute = 12.0 * 60.0
	assert_eq(clock.phase(), GameClock.Phase.DAY)


func test_schedule_picks_current_slot_and_wraps_midnight() -> void:
	var schedule := Schedule.from_list([
		{"at": "22:00", "place": "home/bed", "activity": "sleep"},
		{"at": "06:00", "place": "village/mill", "activity": "work"},
	])
	assert_eq(schedule.slot_at(7.0 * 60.0).activity, "work")
	assert_eq(schedule.slot_at(23.0 * 60.0).activity, "sleep")
	assert_eq(schedule.slot_at(2.0 * 60.0).activity, "sleep", "avant le premier créneau, on reste sur celui de la veille")


func test_every_npc_schedule_parses() -> void:
	var catalog := JsonContentCatalog.new("res://content")
	for id in ["aubin", "lise", "maelle", "pip", "gaspard"]:
		var npc := catalog.get_npc(id)
		assert_false(npc.is_empty(), id)
		var schedule := Schedule.from_list(npc["schedule"])
		for slot in schedule.slots:
			assert_true(npc["lines"].has(slot.activity), "%s n'a pas de réplique pour %s" % [id, slot.activity])
