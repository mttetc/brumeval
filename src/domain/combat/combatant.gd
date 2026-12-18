## Tout ce qui se bat : héros ou ennemi. Ne connaît ni la scène ni le moteur.
class_name Combatant
extends RefCounted

var id: String
var display_name: String
var level: int = 1
var stats: Stats
var hp: float
var sp: float
## Bouclier à briser ; null pour les héros.
var shield: BreakShield


func _init(combatant_id: String = "", base_stats: Stats = Stats.new(), combatant_level: int = 1) -> void:
	id = combatant_id
	display_name = combatant_id
	level = combatant_level
	stats = base_stats
	hp = stats.max_hp
	sp = stats.max_sp


func is_alive() -> bool:
	return hp > 0.0


func is_broken() -> bool:
	return shield != null and shield.is_broken()


func take_damage(amount: float) -> void:
	hp = maxf(hp - amount, 0.0)


func heal(amount: float) -> void:
	hp = minf(hp + amount, stats.max_hp)


func can_pay(cost: int) -> bool:
	return sp >= cost


func pay(cost: int) -> void:
	sp = maxf(sp - cost, 0.0)


func restore_sp(amount: float) -> void:
	sp = minf(sp + amount, stats.max_sp)


## Ajoute ou retire des points de ressource, entre zéro et le maximum.
func change_sp(amount: float) -> void:
	sp = clampf(sp + amount, 0.0, stats.max_sp)
