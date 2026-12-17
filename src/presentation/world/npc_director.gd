## Fait vivre les habitants : chacun suit son emploi du temps, même hors de vue.
## Dans le lieu où se trouve le héros, on les voit sortir par les portes,
## traverser la place et rentrer chez eux.
class_name NpcDirector
extends Node

var level: Level
var camera_pitch: float
var present: Dictionary[String, Npc] = {}
var _schedules: Dictionary[String, Schedule] = {}
var _place: Dictionary[String, String] = {}
var _data: Dictionary[String, Dictionary] = {}
var _tick: float = 0.0


func setup(ids: Array, pitch: float) -> void:
	camera_pitch = pitch
	for id: String in ids:
		var data := App.catalog.get_npc(id)
		if data.is_empty():
			continue
		_data[id] = data
		_schedules[id] = Schedule.from_list(data["schedule"])


## Le héros arrive dans un lieu : chacun est déjà à sa place.
func enter(new_level: Level) -> void:
	level = new_level
	present.clear()
	for id in _schedules:
		var place := _current(id)
		_place[id] = place
		var parts := place.split("/")
		if parts[0] == level.id and level.spots.has(parts[1]) and not level.hidden_spots.has(parts[1]):
			_spawn(id, level.spots[parts[1]])


func activity_of(id: String) -> String:
	return _schedules[id].slot_at(App.session.clock.minute).activity


func _current(id: String) -> String:
	return _schedules[id].slot_at(App.session.clock.minute).place


func _process(delta: float) -> void:
	_tick -= delta
	if level == null or _tick > 0.0:
		return
	_tick = 0.5
	for id in _schedules:
		var place := _current(id)
		if place != _place.get(id, ""):
			_move(id, _place.get(id, place), place)
			_place[id] = place


func _move(id: String, from: String, to: String) -> void:
	var source := from.split("/")
	var target := to.split("/")
	var here := level.id
	if present.has(id) and is_instance_valid(present[id]):
		var npc := present[id]
		if target[0] == here and level.spots.has(target[1]):
			npc.walk_to(level.spots[target[1]], level.hidden_spots.has(target[1]))
		else:
			npc.walk_to(_exit_towards(target[0], npc.global_position), true)
		return
	if target[0] != here or not level.spots.has(target[1]) or level.hidden_spots.has(target[1]):
		return
	var start := level.spawn_point
	if source[0] == here and level.spots.has(source[1]):
		start = level.spots[source[1]]
	elif level.exits.has(source[0]):
		start = level.exits[source[0]]
	elif not level.exits.is_empty():
		start = level.exits.values()[0]
	var npc := _spawn(id, start)
	npc.walk_to(level.spots[target[1]])


func _exit_towards(destination: String, from: Vector3) -> Vector3:
	if level.exits.has(destination):
		return level.exits[destination]
	var best := from
	var best_distance := INF
	for exit: Vector3 in level.exits.values():
		if exit.distance_to(from) < best_distance:
			best_distance = exit.distance_to(from)
			best = exit
	return best


func _spawn(id: String, at: Vector3) -> Npc:
	var npc := Npc.new()
	npc.setup(_data[id], camera_pitch)
	level.add_child(npc)
	npc.global_position = at
	npc.arrived.connect(_on_arrived)
	present[id] = npc
	return npc


func _on_arrived(npc: Npc) -> void:
	if npc.vanish_on_arrival:
		present.erase(npc.id)
		var tween := npc.create_tween()
		tween.tween_property(npc.sprite, "scale", Vector3(1, 1, 1) * 0.01, 0.25)
		tween.tween_callback(npc.queue_free)


func nearest(point: Vector3, reach: float) -> Npc:
	var best: Npc = null
	for npc: Npc in present.values():
		if is_instance_valid(npc) and npc.global_position.distance_to(point) <= reach:
			if best == null or npc.global_position.distance_to(point) < best.global_position.distance_to(point):
				best = npc
	return best
