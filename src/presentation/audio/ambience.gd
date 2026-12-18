## Sons de la nature et du village (assets/audio/ambience, voir ambience.py).
##
## Des nappes en boucle se fondent selon le lieu, l'heure et la pluie : vent dans
## les feuilles, insectes du jour, grillons de la nuit. La rivière murmure depuis
## le point de son cours le plus proche du héros. Des cris ponctuels naissent
## dans les arbres autour de lui : oiseaux le jour (davantage en forêt), chouette
## et grenouilles la nuit. L'enclume sonne à la forge aux heures de travail.
class_name Ambience
extends Node3D

const DIR := "res://assets/audio/ambience/%s.ogg"
const BIRDS := ["bird_00", "bird_01", "bird_10", "bird_11", "bird_20", "bird_21", "bird_30", "bird_31"]

var _loops: Dictionary[String, AudioStreamPlayer] = {}
var _river := AudioStreamPlayer3D.new()
var _river_line := PackedVector2Array()
var _river_levels: Array = []
var _forge := Vector3.INF
var _next_call: float = 2.0
var _next_anvil: float = 1.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for name in ["wind_leaves", "day_insects", "night_crickets"]:
		var player := AudioStreamPlayer.new()
		player.stream = _looped(name)
		player.bus = &"Ambience"
		player.volume_db = -80.0
		add_child(player)
		player.play()
		_loops[name] = player
	_river.stream = _looped("river")
	_river.bus = &"Ambience"
	_river.unit_size = 6.0
	_river.max_distance = 30.0
	_river.volume_db = -4.0
	add_child(_river)


## Nouveau lieu : tracé de la rivière et forge, s'il y en a.
func enter(level: Level) -> void:
	_river_line = PackedVector2Array()
	_river_levels = []
	_forge = level.spots.get("forge", Vector3.INF)
	if level.river != null:
		for point: Array in level.river.get("center", []):
			_river_line.append(Vector2(point[0], point[1]))
		_river_levels = level.river.get("levels", [])
	if _river_line.size() > 1:
		_river.play()
	else:
		_river.stop()


func update(listener: Vector3, hour: float, night: float, forest: float, rain: float, indoors: bool, delta: float) -> void:
	var outside := 0.0 if indoors else 1.0
	var day := 1.0 - night
	_fade("wind_leaves", outside * lerpf(0.35, 0.8, forest) * (1.0 - rain * 0.6), delta)
	_fade("day_insects", outside * day * lerpf(0.25, 0.55, forest) * (1.0 - rain), delta)
	_fade("night_crickets", outside * night * (1.0 - rain * 0.8) * 0.8, delta)
	_follow_river(listener, indoors)
	if indoors:
		return
	_next_call -= delta
	if _next_call <= 0.0:
		_call(listener, night, forest, rain)
	_next_anvil -= delta
	if _next_anvil <= 0.0 and _forge != Vector3.INF and hour > 8.0 and hour < 18.0:
		_next_anvil = _rng.randf_range(0.55, 0.8) if _rng.randf() < 0.8 else _rng.randf_range(3.0, 6.0)
		_spawn("anvil_%d" % _rng.randi_range(0, 2), _forge + Vector3(0, 0.8, 0), -2.0, _rng.randf_range(0.96, 1.04))


func _call(listener: Vector3, night: float, forest: float, rain: float) -> void:
	_next_call = _rng.randf_range(1.2, 4.0) / lerpf(0.6, 1.4, forest) * (1.0 + rain * 3.0)
	if rain > 0.6:
		return
	var angle := _rng.randf() * TAU
	var at := listener + Vector3(cos(angle), 0.0, sin(angle)) * _rng.randf_range(7.0, 18.0) + Vector3.UP * _rng.randf_range(2.5, 6.0)
	var name: String
	if night > 0.5:
		var near_water := _river_distance(listener) < 14.0
		name = ("frog_%d" % _rng.randi_range(0, 1)) if near_water and _rng.randf() < 0.6 else ("owl" if _rng.randf() < 0.35 else "rustle")
	else:
		var roll := _rng.randf()
		if roll < 0.08 * forest:
			name = "woodpecker"
		elif roll < 0.16:
			name = "dove"
		elif roll < 0.25:
			name = "rustle"
		else:
			name = BIRDS[_rng.randi() % BIRDS.size()]
	_spawn(name, at, -6.0, _rng.randf_range(0.92, 1.08))


func _spawn(name: String, at: Vector3, volume: float, pitch: float) -> void:
	var player := AudioStreamPlayer3D.new()
	player.stream = load(DIR % name)
	player.bus = &"Ambience"
	player.volume_db = volume
	player.pitch_scale = pitch
	player.unit_size = 8.0
	player.max_distance = 40.0
	add_child(player)
	player.global_position = at
	player.finished.connect(player.queue_free)
	player.play()


func _fade(name: String, target: float, delta: float) -> void:
	var player := _loops[name]
	var current := db_to_linear(player.volume_db)
	player.volume_db = linear_to_db(maxf(lerpf(current, target, 1.0 - exp(-1.2 * delta)), 0.0001))


func _follow_river(listener: Vector3, indoors: bool) -> void:
	if _river_line.size() < 2 or indoors:
		_river.volume_db = -80.0
		return
	var best := INF
	var best_point := Vector2.ZERO
	var best_index := 0
	var here := Vector2(listener.x, listener.z)
	for i in range(0, _river_line.size() - 1, 2):
		var point := Geometry2D.get_closest_point_to_segment(here, _river_line[i], _river_line[mini(i + 2, _river_line.size() - 1)])
		var d := here.distance_squared_to(point)
		if d < best:
			best = d
			best_point = point
			best_index = i
	var y := float(_river_levels[best_index]) if best_index < _river_levels.size() else 0.0
	_river.global_position = Vector3(best_point.x, y, best_point.y)
	_river.volume_db = -4.0


func _river_distance(listener: Vector3) -> float:
	if _river_line.size() < 2:
		return INF
	return Vector2(listener.x, listener.z).distance_to(Vector2(_river.global_position.x, _river.global_position.z))


static func _looped(name: String) -> AudioStream:
	var stream: AudioStreamOggVorbis = load(DIR % name)
	stream.loop = true
	return stream


func _exit_tree() -> void:
	for player in find_children("*", "AudioStreamPlayer", false, false) + find_children("*", "AudioStreamPlayer3D", false, false):
		player.stop()
		player.stream = null
