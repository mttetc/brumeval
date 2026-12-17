extends GutTest


func _fighter(attack := 40.0, defense := 0.0, crit := 0.0) -> Combatant:
	return Combatant.new("f", Stats.from_dict({
		"max_hp": 500, "max_sp": 50, "attack": attack, "magic": 20, "defense": defense, "resistance": defense, "crit": crit,
	}))


func _attack(damage_type := "sword", power := 1.0, hits := 1) -> AttackSpec:
	return AttackSpec.from_dict({"id": "t", "damage_type": damage_type, "power": power, "shield_hits": hits})


func test_shield_only_drops_on_weakness() -> void:
	var shield := BreakShield.new(2, ["fire"] as Array[String])
	assert_false(shield.strike("sword", 1))
	assert_eq(shield.points, 2)
	assert_false(shield.strike("fire", 1))
	assert_eq(shield.points, 1)
	assert_eq(shield.revealed, ["fire"] as Array[String])


func test_shield_breaks_then_recovers() -> void:
	var shield := BreakShield.new(1, ["fire"] as Array[String])
	assert_true(shield.strike("fire", 1))
	assert_true(shield.is_broken())
	assert_false(shield.strike("fire", 1), "un bouclier brisé ne se brise pas deux fois")
	assert_false(shield.tick(1.0))
	assert_true(shield.tick(BreakShield.DEFAULT_BREAK_DURATION))
	assert_false(shield.is_broken())
	assert_eq(shield.points, 1)


func test_damage_is_reduced_by_defense() -> void:
	var attacker := _fighter(40.0)
	var soft := DamageFormula.compute(attacker, _fighter(40, 0), _attack(), 0, 0.5, 1.0)
	var hard := DamageFormula.compute(attacker, _fighter(40, 60), _attack(), 0, 0.5, 1.0)
	assert_eq(soft.amount, 40.0)
	assert_eq(hard.amount, 20.0)


func test_weakness_broken_and_crit_stack() -> void:
	var attacker := _fighter(40.0, 0.0, 1.0)
	var target := _fighter(40.0)
	target.shield = BreakShield.new(1, ["sword"] as Array[String])
	target.shield.strike("sword", 1)
	var hit := DamageFormula.compute(attacker, target, _attack(), 0, 0.5, 0.0)
	assert_true(hit.weakness and hit.target_was_broken and hit.critical)
	assert_eq(hit.amount, roundf(40.0 * DamageFormula.WEAKNESS_BONUS * DamageFormula.BROKEN_BONUS * DamageFormula.CRIT_BONUS))


func test_boost_spends_whole_pips_and_caps() -> void:
	var gauge := BoostGauge.new()
	gauge.gain(250.0)
	assert_eq(gauge.pips(), 2)
	assert_eq(gauge.spend(3), 2)
	assert_eq(gauge.pips(), 0)
	gauge.gain(10000.0)
	assert_eq(gauge.pips(), BoostGauge.MAX_PIPS)
	assert_eq(gauge.spend(5), BoostGauge.MAX_SPEND)


func test_combat_service_breaks_and_fills_gauge() -> void:
	var service := CombatService.new()
	var gauge := BoostGauge.new()
	var target := _fighter()
	target.shield = BreakShield.new(3, ["sword"] as Array[String])
	var hit := service.resolve(_fighter(), target, _attack("sword", 1.0, 1), 2, gauge)
	assert_true(hit.just_broke, "un coup renforcé de 2 crans retire 1 + 2 points")
	assert_lt(target.hp, 500.0)
	assert_gt(gauge.charge, 0.0)


func test_heal_skill_restores_hp() -> void:
	var service := CombatService.new()
	var cleric := _fighter()
	cleric.take_damage(300.0)
	var spec := AttackSpec.from_dict({"id": "h", "heals": true, "scaling": "magic", "power": 2.0, "damage_type": "light"})
	var hit := service.resolve(cleric, cleric, spec)
	assert_true(hit.healed)
	assert_gt(cleric.hp, 200.0)
