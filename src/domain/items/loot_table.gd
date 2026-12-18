class_name LootTable
extends RefCounted

const WHOLE_STATS := ["max_hp", "max_sp", "attack", "magic", "defense", "resistance", "speed"]
const PRECISION := 0.001


class Tier:
	var id: String
	var name: String
	var color: String
	var weight: float
	var affixes: int
	var power: float
	var element_chance: float
	var beam: float
	var rank: int

	static func from_dict(data: Dictionary, rank: int) -> Tier:
		var tier := Tier.new()
		tier.id = data["id"]
		tier.name = data.get("name", tier.id)
		tier.color = data.get("color", "#ffffff")
		tier.weight = float(data.get("weight", 1.0))
		tier.affixes = int(data.get("affixes", 0))
		tier.power = float(data.get("power", 1.0))
		tier.element_chance = float(data.get("element_chance", 0.0))
		tier.beam = float(data.get("beam", 0.0))
		tier.rank = rank
		return tier


var tiers: Array[Tier] = []
var level_scale: float = 0.0
var affix_level_scale: float = 0.0
var elements: Array[Dictionary] = []
var affixes: Array[Dictionary] = []


static func from_dict(rarities: Dictionary, affix_data: Dictionary) -> LootTable:
	var table := LootTable.new()
	table.level_scale = float(rarities.get("level_scale", 0.0))
	var tier_list: Array = rarities.get("tiers", [])
	for rank in tier_list.size():
		table.tiers.append(Tier.from_dict(tier_list[rank], rank))
	table.affix_level_scale = float(affix_data.get("level_scale", 0.0))
	table.elements.assign(affix_data.get("elements", []))
	table.affixes.assign(affix_data.get("affixes", []))
	return table


func tier(id: String) -> Tier:
	for entry in tiers:
		if entry.id == id:
			return entry
	return tiers[0]


func element(id: String) -> Dictionary:
	for entry in elements:
		if entry["id"] == id:
			return entry
	return {}


func pick_tier(luck: float, roll: float) -> Tier:
	var total := 0.0
	for entry in tiers:
		total += entry.weight * pow(luck, entry.rank)
	var cursor := roll * total
	for entry in tiers:
		cursor -= entry.weight * pow(luck, entry.rank)
		if cursor <= 0.0:
			return entry
	return tiers.back()


func better(candidate: Item, current: Item) -> bool:
	if current == null:
		return true
	var a := tier(candidate.rarity).rank
	var b := tier(current.rarity).rank
	return a > b or (a == b and candidate.level > current.level)


func make(uid: String, base: WeaponDefinition, chosen: Tier, level: int, random: RandomNumberGenerator, forced_element: String = "") -> Item:
	var item := Item.new()
	item.uid = uid
	item.base = base.id
	item.rarity = chosen.id
	item.level = level
	var growth := 1.0 + level_scale * float(level - 1)
	for key: String in base.implicit:
		_add(item.stats, key, float(base.implicit[key]) * chosen.power * growth)
	item.element = forced_element
	if item.element.is_empty() and not elements.is_empty() and random.randf() < chosen.element_chance:
		item.element = elements[random.randi_range(0, elements.size() - 1)]["id"]
	var affix_growth := 1.0 + affix_level_scale * float(level - 1)
	if not item.element.is_empty():
		_roll_into(item, element(item.element), affix_growth, random)
	var picked := _pick_affixes(base.family, chosen.affixes, random)
	for affix in picked:
		_roll_into(item, affix, affix_growth, random)
	item.name = base.name
	if not item.element.is_empty():
		item.name += " " + String(element(item.element).get("suffix", ""))
	elif not picked.is_empty() and chosen.beam > 0.0:
		item.name += " " + String(picked[0].get("suffix", ""))
	return item


func _pick_affixes(family: String, count: int, random: RandomNumberGenerator) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for affix in affixes:
		var families: Array = affix.get("families", [])
		if families.is_empty() or family in families:
			pool.append(affix)
	var picked: Array[Dictionary] = []
	while picked.size() < count and not pool.is_empty():
		var total := 0.0
		for affix in pool:
			total += float(affix.get("weight", 1.0))
		var cursor := random.randf() * total
		var index := pool.size() - 1
		for i in pool.size():
			cursor -= float(pool[i].get("weight", 1.0))
			if cursor <= 0.0:
				index = i
				break
		picked.append(pool[index])
		pool.remove_at(index)
	return picked


func _roll_into(item: Item, affix: Dictionary, growth: float, random: RandomNumberGenerator) -> void:
	for section: String in ["stats", "mods"]:
		var target: Dictionary[String, float] = item.stats if section == "stats" else item.mods
		var ranges: Dictionary = affix.get(section, {})
		for key: String in ranges:
			var span: Array = ranges[key]
			_add(target, key, lerpf(float(span[0]), float(span[1]), random.randf()) * growth)


func _add(target: Dictionary[String, float], key: String, value: float) -> void:
	var total: float = target.get(key, 0.0) + value
	target[key] = roundf(total) if key in WHOLE_STATS else snappedf(total, PRECISION)
