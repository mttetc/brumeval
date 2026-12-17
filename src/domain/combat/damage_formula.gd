## Règles de calcul des dégâts. Pures : l'aléatoire est passé en paramètre.
class_name DamageFormula
extends RefCounted

const DEFENSE_CURVE := 60.0
const WEAKNESS_BONUS := 1.3
const BROKEN_BONUS := 2.0
const CRIT_BONUS := 1.5
const VARIANCE := 0.08


## `variance_roll` et `crit_roll` sont des tirages entre 0 et 1.
static func compute(
	attacker: Combatant,
	defender: Combatant,
	attack: AttackSpec,
	boost_pips: int,
	variance_roll: float,
	crit_roll: float,
) -> HitResult:
	var result := HitResult.new()
	result.boost_pips = boost_pips
	var offense := attacker.stats.magic if attack.scaling == AttackSpec.Scaling.MAGIC else attacker.stats.attack
	var raw := attack.power * offense * BoostGauge.power_for(boost_pips)
	raw *= 1.0 + VARIANCE * (variance_roll * 2.0 - 1.0)

	if attack.heals:
		result.healed = true
		result.amount = roundf(raw)
		return result

	var guard := defender.stats.resistance if DamageType.is_element(attack.damage_type) else defender.stats.defense
	raw *= DEFENSE_CURVE / (DEFENSE_CURVE + guard)
	result.weakness = defender.shield != null and defender.shield.is_weak_to(attack.damage_type)
	result.target_was_broken = defender.is_broken()
	if result.weakness:
		raw *= WEAKNESS_BONUS
	if result.target_was_broken:
		raw *= BROKEN_BONUS
	result.critical = crit_roll < attacker.stats.crit
	if result.critical:
		raw *= CRIT_BONUS
	result.amount = maxf(roundf(raw), 1.0)
	return result
