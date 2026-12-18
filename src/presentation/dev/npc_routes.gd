## Sonde des trajets des habitants : un habitant va de chaque lieu du village (places,
## portes, pont, quai) à chacun des autres, par le maillage de navigation, et l'on note
## où il cale. Avec --npc-routes ; liste les arrêts puis quitte.
extends Node

const STALL_TIME := 1.5
const STALL_DISTANCE := 0.3
const GIVE_UP := 40.0

var player_world: GameWorld
var _points: Dictionary = {}
var _pairs: Array = []
var _index: int = -1
var _npc: Npc
var _since: float = 0.0
var _elapsed: float = 0.0
var _last := Vector3.ZERO
var _stalls: Array[String] = []
var _wait: float = 1.0


func _ready() -> void:
	var level := player_world.level
	for name: String in level.spots:
		_points[name] = level.spots[name]
	for name: String in level.exits:
		_points["porte " + name] = level.exits[name]
	for a: String in _points:
		for b: String in _points:
			if a != b:
				_pairs.append([a, b])
	var id: String = player_world.npcs._data.keys()[0]
	_npc = Npc.new()
	_npc.setup(player_world.npcs._data[id], player_world.npcs.camera_pitch)
	level.add_child(_npc)
	_npc.arrived.connect(func(_n: Npc) -> void: _next())


func _physics_process(delta: float) -> void:
	# Le maillage de navigation se cuit en tâche de fond : on lui laisse un instant.
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			# Les habitants postés à leurs lieux gêneraient le passage : on ne teste ici
			# que le décor et la navigation.
			for other in get_tree().get_nodes_in_group("npcs"):
				if other != _npc:
					other.collision_layer = 0
					other.collision_mask = 0
					other.visible = false
					other.process_mode = Node.PROCESS_MODE_DISABLED
			player_world.player.global_position = Vector3(0.0, -50.0, 0.0)
			player_world.player.process_mode = Node.PROCESS_MODE_DISABLED
			_next()
		return
	if _index >= _pairs.size():
		return
	_elapsed += delta
	if OS.has_environment("NPC_TRACE") and String(_pairs[_index][0]) == OS.get_environment("NPC_TRACE") and int(_elapsed * 60) % 20 == 0:
		var hits := []
		for i in _npc.get_slide_collision_count():
			var c := _npc.get_slide_collision(i)
			hits.append("%s n=%s" % [(c.get_collider() as Node).name if c.get_collider() is Node else "?", c.get_normal().snapped(Vector3.ONE * 0.01)])
		print("%s→%s t=%.2f pos=%s vel=%s sol=%s prochain=%s %s" % [_pairs[_index][0], _pairs[_index][1], _elapsed, _npc.global_position.snapped(Vector3.ONE * 0.01),
			_npc.velocity.snapped(Vector3.ONE * 0.01), _npc.is_on_floor(), _npc.agent.get_next_path_position().snapped(Vector3.ONE * 0.01), hits])
	_since += delta
	if _since >= STALL_TIME:
		var here := _npc.global_position
		var moved := Vector2(here.x, here.z).distance_to(Vector2(_last.x, _last.z))
		if moved < STALL_DISTANCE or _elapsed > GIVE_UP:
			var pair: Array = _pairs[_index]
			_stalls.append("%s → %s : calé en (%.1f, %.1f, sol %.2f)%s" % [pair[0], pair[1], here.x, here.z, here.y,
				"" if moved < STALL_DISTANCE else " (trop long)"])
			_next()
			return
		_last = here
		_since = 0.0


func _next() -> void:
	_index += 1
	if _index >= _pairs.size():
		print("Trajets des habitants : %d trajets, %d arrêts" % [_pairs.size(), _stalls.size()])
		for line in _stalls:
			print("  " + line)
		get_tree().quit()
		return
	var pair: Array = _pairs[_index]
	_npc.walking = false
	_npc.global_position = _points[pair[0]] + Vector3.UP * 0.1
	_npc.velocity = Vector3.ZERO
	_npc.walk_to(_points[pair[1]])
	_last = _npc.global_position
	_since = 0.0
	_elapsed = 0.0
