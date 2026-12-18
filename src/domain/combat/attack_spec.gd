class_name AttackSpec
extends RefCounted

enum Kind { LIGHT, HEAVY, SKILL }
enum Scaling { ATTACK, MAGIC }

var id: String
var name: String
var description: String
var kind: Kind = Kind.LIGHT
var damage_type: String = "sword"
var scaling: Scaling = Scaling.ATTACK
var power: float = 1.0
var shield_hits: int = 1
var sp_cost: int = 0
var cooldown: float = 0.0
var heals: bool = false
var always_crit: bool = false
var executes: bool = false
var presentation: Dictionary = {}


static func from_dict(data: Dictionary) -> AttackSpec:
	var spec := AttackSpec.new()
	spec.id = data["id"]
	spec.name = data.get("name", spec.id)
	spec.description = data.get("description", "")
	spec.kind = Kind[String(data.get("kind", "light")).to_upper()]
	spec.damage_type = data.get("damage_type", "sword")
	assert(DamageType.is_valid(spec.damage_type), "Type de dégât inconnu : %s" % spec.damage_type)
	spec.scaling = Scaling[String(data.get("scaling", "attack")).to_upper()]
	spec.power = float(data.get("power", 1.0))
	spec.shield_hits = int(data.get("shield_hits", 1))
	spec.sp_cost = int(data.get("sp_cost", 0))
	spec.cooldown = float(data.get("cooldown", 0.0))
	spec.heals = bool(data.get("heals", false))
	spec.always_crit = bool(data.get("always_crit", false))
	spec.executes = bool(data.get("executes", false))
	spec.presentation = data.get("presentation", {})
	return spec


func empowered(power_factor: float, extra_shield_hits: int = 0, overrides: Dictionary = {}) -> AttackSpec:
	var copy := AttackSpec.new()
	for property in ["id", "name", "description", "kind", "damage_type", "scaling", "sp_cost", "cooldown", "heals", "always_crit", "executes"]:
		copy.set(property, get(property))
	copy.power = power * power_factor
	copy.shield_hits = shield_hits + extra_shield_hits
	copy.presentation = presentation.duplicate()
	copy.presentation.merge(overrides, true)
	return copy
