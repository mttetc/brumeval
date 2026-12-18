## Pilote automatique pour les tests : s'approche de l'ennemi le plus proche (ou
## garde ses distances pour les classes à distance) et joue un plan propre à sa
## classe, touches maintenues comprises (charge, arc bandé, garde).
extends Node

const PLANS := {
	"charge": [["attack", 0.0], ["attack", 0.0], ["attack", 0.0], ["attack", 1.6], ["skill_1", 0.0], ["skill_3", 0.0], ["skill_2", 0.0], ["dodge", 0.0]],
	"resonance": [["skill_2", 0.0], ["skill_1", 0.0], ["skill_3", 0.0], ["attack", 0.4], ["attack", 0.0], ["attack", 0.0], ["dodge", 0.0], ["attack", 0.0]],
	"draw": [["attack", 0.78], ["attack", 0.0], ["attack", 0.0], ["skill_3", 0.0], ["skill_2", 0.0], ["dodge", 0.0], ["attack", 0.0], ["skill_1", 0.0]],
	"seals": [["attack", 0.0], ["attack", 0.0], ["attack", 0.0], ["attack", 0.4], ["dodge", 0.9], ["attack", 0.0], ["skill_3", 0.0], ["skill_1", 0.0]],
}

var player_world: GameWorld
var _t: float = 0.0
var _holding: String = ""
var _hold_left: float = 0.0
var _pressed: Array[String] = []
var _step: int = 0


func _physics_process(delta: float) -> void:
	for action in _pressed:
		Input.action_release(action)
	_pressed.clear()
	if player_world == null or player_world.player == null:
		return
	var player := player_world.player
	if not _holding.is_empty():
		_hold_left -= delta
		if _hold_left <= 0.0:
			Input.action_release(_holding)
			_holding = ""
		return
	for action in ["move_left", "move_right", "move_up", "move_down", "sprint"]:
		Input.action_release(action)
	# Une arme au sol tout près : on va la ramasser avant de reprendre le combat.
	for loot: Node3D in player.get_tree().get_nodes_in_group("loot"):
		var to_loot := loot.global_position - player.global_position
		to_loot.y = 0.0
		if to_loot.length() < 10.0:
			if to_loot.x < -0.2: Input.action_press("move_left")
			if to_loot.x > 0.2: Input.action_press("move_right")
			if to_loot.z < -0.2: Input.action_press("move_up")
			if to_loot.z > 0.2: Input.action_press("move_down")
			return
	var target: Actor = null
	for enemy in player.hostiles():
		if enemy.definition.boss:
			continue
		if target == null or enemy.global_position.distance_to(player.global_position) < target.global_position.distance_to(player.global_position):
			target = enemy
	if target == null:
		return
	var to := target.global_position - player.global_position
	to.y = 0.0
	var ranged := player.kit.ranged()
	var wanted := 6.0 if ranged else 1.6
	var step := Vector3.ZERO
	if to.length() > wanted + 0.4:
		step = to
	elif ranged and to.length() < wanted - 2.0:
		step = -to
	if step != Vector3.ZERO:
		if step.x < -0.3: Input.action_press("move_left")
		if step.x > 0.3: Input.action_press("move_right")
		if step.z < -0.3: Input.action_press("move_up")
		if step.z > 0.3: Input.action_press("move_down")
		if to.length() > wanted + 1.5:
			if to.length() > wanted + 4.0:
				Input.action_press("sprint")
			return
	player.aim_point = target.global_position
	_t -= delta
	if _t <= 0.0:
		var plan: Array = PLANS.get(player.job.signature, PLANS["charge"])
		var entry: Array = plan[_step % plan.size()]
		_step += 1
		Input.action_press(entry[0])
		if float(entry[1]) > 0.0:
			_holding = entry[0]
			_hold_left = float(entry[1])
		else:
			_pressed.append(entry[0])
		_t = 0.45
