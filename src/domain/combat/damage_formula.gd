class_name DamageFormula
extends RefCounted

const DEFENSE_CURVE := 60.0
const WEAKNESS_BONUS := 1.3
const BROKEN_BONUS := 2.0
const CRIT_BONUS := 1.5
const VARIANCE := 0.08
const EXECUTE_THRESHOLD := 0.3


static func compute(
	attacker: Combatant,
	defender: Combatant,
	attack: AttackSpec,
	boost_pips: int,
	variance_roll: float,
	crit_roll: float,
	mods: HitModifiers = null,
) -> HitResult:
	if mods == null:
		mods = HitModifiers.new()
	var result := HitResult.new()
	result.boost_pips = boost_pips
	var offense := attacker.stats.magic if attack.scaling == AttackSpec.Scaling.MAGIC else attacker.stats.attack
	var raw := attack.power * mods.power * offense * BoostGauge.power_for(boost_pips)
	raw *= 1.0 + VARIANCE * (variance_roll * 2.0 - 1.0)

	if attack.heals:
		result.healed = true
		result.amount = roundf(raw)
		return result

	var guard := defender.stats.resistance if DamageType.is_element(attack.damage_type) else defender.stats.defense
	raw *= DEFENSE_CURVE / (DEFENSE_CURVE + guard)
	result.struck_type = attack.damage_type
	if defender.shield != null and not defender.shield.is_weak_to(attack.damage_type):
		for extra in mods.extra_types:
			if defender.shield.is_weak_to(extra):
				result.struck_type = extra
				break
	result.weakness = defender.shield != null and defender.shield.is_weak_to(result.struck_type)
	result.target_was_broken = defender.is_broken()
	if result.weakness:
		raw *= WEAKNESS_BONUS
	if result.target_was_broken:
		raw *= BROKEN_BONUS + mods.broken_bonus
	result.critical = attack.always_crit or mods.force_crit or crit_roll < attacker.stats.crit + mods.crit_bonus
	if result.critical:
		raw *= CRIT_BONUS + mods.crit_power
	raw *= mods.mitigation
	result.amount = maxf(roundf(raw), 1.0)
	if attack.executes and result.target_was_broken and defender.hp <= defender.stats.max_hp * EXECUTE_THRESHOLD:
		result.executed = true
		result.amount = maxf(result.amount, ceilf(defender.hp))
	return result
