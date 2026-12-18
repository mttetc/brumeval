class_name Passives
extends RefCounted

const LOW_HP := 0.4
const MAX_COOLDOWN := 0.6
const MIN_TAKEN := 0.1

var values: Dictionary[String, float] = {}


func value(key: String) -> float:
	return values.get(key, 0.0)


func add(mods: Dictionary) -> void:
	for key: String in mods:
		values[key] = value(key) + float(mods[key])


func scale_stats(stats: Stats) -> Stats:
	var result := Stats.from_dict(stats.to_dict())
	for key in Stats.KEYS:
		var factor := 1.0 + value(key + "_pct")
		if not is_equal_approx(factor, 1.0):
			result.set(key, maxf(float(result.get(key)) * factor, 0.0))
	return result


func outgoing(damage_type: String, family: String, heals: bool, hp_ratio: float, mods: HitModifiers) -> void:
	if heals:
		mods.power *= 1.0 + value("heal_power")
		return
	var bonus := value("damage_pct") + value("element_" + damage_type) + value("family_" + family)
	for extra in mods.extra_types:
		if extra != damage_type:
			bonus += value("element_" + extra)
	if hp_ratio < LOW_HP:
		bonus += value("low_hp_damage")
	mods.power *= maxf(1.0 + bonus, 0.1)
	mods.crit_power += value("crit_power")
	mods.broken_bonus += value("broken_damage")
	mods.extra_shield_hits += int(value("shield_hits"))
	mods.boost_gain += value("boost_gain")


func incoming(mods: HitModifiers) -> void:
	mods.mitigation *= maxf(1.0 + value("damage_taken"), MIN_TAKEN)


func cooldown_factor() -> float:
	return 1.0 - clampf(value("cooldown"), 0.0, MAX_COOLDOWN)


func resource_factor() -> float:
	return 1.0 + value("resource_gain")


func lifesteal() -> float:
	return value("lifesteal")
