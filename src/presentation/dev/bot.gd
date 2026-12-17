## Pilote automatique pour les tests visuels : marche vers l'ennemi le plus
## proche et enchaîne coups légers, lourds et compétences.
extends Node

var player_world: GameWorld
var _t: float = 0.0
var _pressed: Array[String] = []
var _plan := ["attack", "attack", "attack", "heavy", "skill_1", "attack", "attack", "skill_2", "dodge"]
var _step: int = 0


func _physics_process(delta: float) -> void:
	for action in _pressed:
		Input.action_release(action)
	_pressed.clear()
	if player_world == null or player_world.player == null:
		return
	var player := player_world.player
	var target: Actor = null
	for enemy in player.hostiles():
		if enemy.definition.boss:
			continue
		if target == null or enemy.global_position.distance_to(player.global_position) < target.global_position.distance_to(player.global_position):
			target = enemy
	for action in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(action)
	if target == null:
		return
	var to := target.global_position - player.global_position
	to.y = 0.0
	if to.length() > 1.8:
		if to.x < -0.3: Input.action_press("move_left")
		if to.x > 0.3: Input.action_press("move_right")
		if to.z < -0.3: Input.action_press("move_up")
		if to.z > 0.3: Input.action_press("move_down")
		return
	_t -= delta
	if _t <= 0.0:
		var action: String = _plan[_step % _plan.size()]
		_step += 1
		Input.action_press(action)
		_pressed.append(action)
		_t = 0.3
