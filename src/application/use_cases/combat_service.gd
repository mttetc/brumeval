class_name CombatService
extends RefCounted

const BOOST_PER_HIT := 9.0
const BOOST_PER_WEAKNESS := 14.0

var _rng: RandomNumberGenerator


func _init(rng: RandomNumberGenerator = RandomNumberGenerator.new()) -> void:
	_rng = rng


func resolve(
	attacker: Combatant,
	defender: Combatant,
	attack: AttackSpec,
	boost_pips: int = 0,
	gauge: BoostGauge = null,
	mods: HitModifiers = null,
) -> HitResult:
	if mods == null:
		mods = HitModifiers.new()
	var result := DamageFormula.compute(attacker, defender, attack, boost_pips, _rng.randf(), _rng.randf(), mods)
	if result.healed:
		defender.heal(result.amount)
		return result
	if defender.shield != null:
		var hits := attack.shield_hits + BoostGauge.extra_shield_hits(boost_pips) + mods.extra_shield_hits
		result.just_broke = defender.shield.strike(result.struck_type, hits)
	result.absorbed = minf(result.amount, maxf(mods.absorb, 0.0))
	defender.take_damage(result.amount - result.absorbed)
	result.killed = not defender.is_alive()
	if gauge != null:
		gauge.gain((BOOST_PER_HIT + (BOOST_PER_WEAKNESS if result.weakness else 0.0)) * (1.0 + mods.boost_gain))
	return result


func retaliate(target: Combatant, amount: float) -> HitResult:
	var result := HitResult.new()
	result.amount = maxf(roundf(amount), 1.0)
	target.take_damage(result.amount)
	result.killed = not target.is_alive()
	return result
