class_name Passives
extends RefCounted

const LOW_HP := 0.4
const MAX_COOLDOWN := 0.6
const MIN_TAKEN := 0.1
const CONVERT_PREFIX := "convert_"
const CONVERT_JOIN := "_to_"
const IMBUE_PREFIX := "imbue_"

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
	var scaled := Stats.from_dict(result.to_dict())
	for key: String in values:
		if not key.begins_with(CONVERT_PREFIX):
			continue
		var pair := key.trim_prefix(CONVERT_PREFIX).split(CONVERT_JOIN)
		if pair.size() == 2 and pair[0] in Stats.KEYS and pair[1] in Stats.KEYS:
			result.set(pair[1], float(result.get(pair[1])) + float(scaled.get(pair[0])) * values[key])
	return result


func outgoing(damage_type: String, family: String, heals: bool, hp_ratio: float, mods: HitModifiers, target_unhurt: bool = false) -> void:
	if heals:
		mods.power *= 1.0 + value("heal_power")
		return
	var bonus := value("damage_pct") + value("element_" + damage_type) + value("family_" + family)
	for extra in mods.extra_types:
		if extra != damage_type:
			bonus += value("element_" + extra)
	if hp_ratio < LOW_HP:
		bonus += value("low_hp_damage")
	if target_unhurt:
		bonus += value("opening")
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


func imbued() -> Array[String]:
	var found: Array[String] = []
	for key: String in values:
		if key.begins_with(IMBUE_PREFIX) and values[key] > 0.0:
			found.append(key.trim_prefix(IMBUE_PREFIX))
	found.sort()
	return found


func splash() -> float:
	return maxf(value("splash"), 0.0)


func chain() -> int:
	return maxi(int(value("chain")), 0)


func pierce() -> int:
	return maxi(int(value("pierce")), 0)


func extra_projectiles() -> int:
	return maxi(int(value("projectiles")), 0)


func kill_burst() -> float:
	return maxf(value("kill_burst"), 0.0)


func kill_heal() -> float:
	return maxf(value("kill_heal"), 0.0)


func thorns() -> float:
	return maxf(value("thorns"), 0.0)
