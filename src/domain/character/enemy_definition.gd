## Un type d'ennemi : statistiques, bouclier, faiblesses et attaques.
class_name EnemyDefinition
extends RefCounted

var id: String
var name: String
var level: int = 1
var stats: Stats
var shield_points: int = 3
var weaknesses: Array[String] = []
var attacks: Array[String] = []
var experience: int = 10
## Chance de lâcher une arme que la classe du héros manie et qu'il n'a pas encore.
var weapon_drop: float = 0.1
var boss: bool = false
var presentation: Dictionary = {}


static func from_dict(data: Dictionary) -> EnemyDefinition:
	var enemy := EnemyDefinition.new()
	enemy.id = data["id"]
	enemy.name = data.get("name", enemy.id)
	enemy.level = int(data.get("level", 1))
	enemy.stats = Stats.from_dict(data.get("stats", {}))
	enemy.shield_points = int(data.get("shield", 3))
	enemy.weaknesses.assign(data.get("weaknesses", []))
	enemy.attacks.assign(data.get("attacks", []))
	enemy.experience = int(data.get("experience", 10))
	enemy.weapon_drop = float(data.get("weapon_drop", 0.1))
	enemy.boss = bool(data.get("boss", false))
	enemy.presentation = data.get("presentation", {})
	return enemy


func spawn() -> Combatant:
	var combatant := Combatant.new(id, stats, level)
	combatant.display_name = name
	combatant.shield = BreakShield.new(shield_points, weaknesses.duplicate())
	return combatant
