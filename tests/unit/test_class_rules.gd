extends GutTest


func _fighter(attack := 40.0, crit := 0.0, hp := 500.0) -> Combatant:
	return Combatant.new("f", Stats.from_dict({
		"max_hp": hp, "max_sp": 100, "attack": attack, "magic": 20, "defense": 0, "resistance": 0, "crit": crit,
	}))


func _attack(data := {}) -> AttackSpec:
	var base := {"id": "t", "damage_type": "sword", "power": 1.0}
	base.merge(data, true)
	return AttackSpec.from_dict(base)


func test_fury_decays_only_out_of_combat() -> void:
	var fury := JobResource.from_dict({"regen": 0, "decay": 6, "decay_delay": 4, "gains": {"hit": 7}})
	assert_eq(fury.rate(false, 99.0, 1.0), 0.0, "en combat, la Fureur ne bouge pas")
	assert_eq(fury.rate(false, 99.0, 4.5), -6.0, "hors combat, elle se vide")
	assert_eq(fury.gain("hit"), 7.0)
	assert_eq(fury.gain("parry"), 0.0)


func test_mana_waits_after_a_spell() -> void:
	var mana := JobResource.from_dict({"regen": 8, "regen_delay": 1.2})
	assert_eq(mana.rate(false, 0.5, 0.0), 0.0)
	assert_eq(mana.rate(true, 1.5, 0.0), 8.0)


func test_focus_regenerates_slower_while_moving() -> void:
	var focus := JobResource.from_dict({"regen": 6, "regen_moving": 2})
	assert_eq(focus.rate(false, 9.0, 0.0), 6.0)
	assert_eq(focus.rate(true, 9.0, 0.0), 2.0)


func test_reactions_follow_the_table() -> void:
	assert_eq(ElementalReaction.between("ice", "fire"), ElementalReaction.STEAM)
	assert_eq(ElementalReaction.between("fire", "wind"), ElementalReaction.WILDFIRE)
	assert_eq(ElementalReaction.between("ice", "lightning"), ElementalReaction.CONDUCTION)
	assert_eq(ElementalReaction.between("wind", "ice"), ElementalReaction.BLIZZARD)
	assert_eq(ElementalReaction.between("fire", "ice"), ElementalReaction.NONE, "l'ordre compte")
	assert_eq(ElementalReaction.between("", "fire"), ElementalReaction.NONE)


func test_modifiers_scale_power_and_mitigate() -> void:
	var mods := HitModifiers.new()
	mods.power = 1.5
	var boosted := DamageFormula.compute(_fighter(), _fighter(), _attack(), 0, 0.5, 1.0, mods)
	assert_eq(boosted.amount, 60.0)
	var guard := HitModifiers.new()
	guard.mitigation = 0.25
	var blocked := DamageFormula.compute(_fighter(), _fighter(), _attack(), 0, 0.5, 1.0, guard)
	assert_eq(blocked.amount, 10.0)


func test_forced_and_bonus_crits() -> void:
	var mods := HitModifiers.new()
	mods.force_crit = true
	assert_true(DamageFormula.compute(_fighter(), _fighter(), _attack(), 0, 0.5, 0.99, mods).critical)
	assert_true(DamageFormula.compute(_fighter(), _fighter(), _attack({"always_crit": true}), 0, 0.5, 0.99).critical)
	var bonus := HitModifiers.new()
	bonus.crit_bonus = 0.15
	assert_true(DamageFormula.compute(_fighter(40, 0.0), _fighter(), _attack(), 0, 0.5, 0.1, bonus).critical)
	assert_false(DamageFormula.compute(_fighter(40, 0.0), _fighter(), _attack(), 0, 0.5, 0.2, bonus).critical)


func test_execution_needs_a_broken_and_weakened_enemy() -> void:
	var victim := _fighter(40, 0, 1000)
	victim.shield = BreakShield.new(1, ["sword"] as Array[String])
	victim.hp = 250
	var finisher := _attack({"executes": true, "power": 0.1})
	assert_false(DamageFormula.compute(_fighter(), victim, finisher, 0, 0.5, 1.0).executed, "pas d'exécution sans bouclier brisé")
	victim.shield.strike("sword", 1)
	var result := DamageFormula.compute(_fighter(), victim, finisher, 0, 0.5, 1.0)
	assert_true(result.executed)
	assert_eq(result.amount, 250.0)
	victim.hp = 400
	assert_false(DamageFormula.compute(_fighter(), victim, finisher, 0, 0.5, 1.0).executed, "trop de PV restants")


func test_veil_absorbs_before_health() -> void:
	var service := CombatService.new()
	var defender := _fighter()
	var mods := HitModifiers.new()
	mods.absorb = 15.0
	var result := service.resolve(_fighter(), defender, _attack({"power": 1.0}), 0, null, mods)
	assert_eq(result.absorbed, 15.0)
	assert_almost_eq(defender.hp, 500.0 - (result.amount - 15.0), 0.01)


func test_empowered_copy_keeps_the_original() -> void:
	var base := _attack({"power": 2.0, "shield_hits": 1, "presentation": {"windup": 0.4}})
	var strong := base.empowered(1.5, 2, {"windup": 0.0})
	assert_eq(strong.power, 3.0)
	assert_eq(strong.shield_hits, 3)
	assert_eq(float(strong.presentation["windup"]), 0.0)
	assert_eq(float(base.presentation["windup"]), 0.4, "l'original ne change pas")


func test_extra_shield_hits_from_modifiers() -> void:
	var service := CombatService.new()
	var defender := _fighter()
	defender.shield = BreakShield.new(3, ["sword"] as Array[String])
	var mods := HitModifiers.new()
	mods.extra_shield_hits = 1
	service.resolve(_fighter(), defender, _attack({"shield_hits": 1}), 0, null, mods)
	assert_eq(defender.shield.points, 1)
