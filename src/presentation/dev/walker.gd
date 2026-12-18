## Outil de développement : fait marcher le héros le long de chaque chemin du lieu, en
## poussant les touches de déplacement comme un joueur, et note chaque endroit où il
## n'avance plus (décor qui accroche, pont infranchissable, berge...). À chaque arrêt, il
## essaie huit directions : s'il ne peut aller nulle part, il est COINCÉ (le vrai bug) ;
## sinon c'est un obstacle posé sur le chemin, qu'un joueur contourne. Quitte à la fin.
## Avec --wander=N, il fait aussi N courtes marches de 8 m en ligne droite, depuis des
## points tirés au hasard dans le lieu (forêt, reliefs, berges, abords des maisons).
## Lancement : godot --path . -- --play --walk-paths [--wander=200]
extends Node

const LOOKAHEAD := 1.2
const STALL_TIME := 1.0
const STALL_DISTANCE := 0.25
const SKIP := 2.5

var player_world: GameWorld
var wander_lines: int = 0
## Avec --river-exits : le héros part du milieu de la rivière, tous les quelques mètres,
## et doit en sortir par chaque rive.
var river_exits: bool = false
var _river_lines: int = 0
var _path_count: int = 0
var _paths: Array[PackedVector3Array] = []
var _path: int = -1
var _index: int = 0
var _since_check: float = 0.0
var _last := Vector3.ZERO
var _stalls: Array[String] = []
var _walked: float = 0.0
var _trapped: int = 0
## Essai d'évasion en cours : direction testée, temps restant, point de départ, meilleur écart.
var _escape: int = -1
var _escape_left: float = 0.0
var _escape_from := Vector3.ZERO
var _escape_best: float = 0.0
const ESCAPE_STEP := 0.3


func _ready() -> void:
	var plan := App.catalog.get_map(player_world.level.id)
	for spec: Dictionary in plan.get("paths", []):
		var flat := _catmull_rom(spec["points"])
		var line := PackedVector3Array()
		for p in flat:
			line.append(Vector3(p.x, 0.0, p.y))
		_paths.append(line)
		_paths.append(_reversed(line))
	_path_count = _paths.size()
	var river = player_world.level.river
	if river_exits and river != null:
		var center: Array = river["center"]
		var since := INF
		for i in range(1, center.size() - 1):
			var here := Vector2(center[i][0], center[i][1])
			since += here.distance_to(Vector2(center[i - 1][0], center[i - 1][1]))
			if since < 6.0:
				continue
			since = 0.0
			var along := (Vector2(center[i + 1][0], center[i + 1][1]) - Vector2(center[i - 1][0], center[i - 1][1])).normalized()
			for side: float in [-1.0, 1.0]:
				var out: Vector2 = Vector2(-along.y, along.x) * side
				var line := PackedVector3Array()
				for k in 15:
					var p: Vector2 = here + out * k * 0.5
					line.append(Vector3(p.x, 0.0, p.y))
				_paths.append(line)
		# Puis des départs au hasard dans l'eau, dans une direction quelconque.
		var dice := RandomNumberGenerator.new()
		dice.seed = 11
		for n in 160:
			var i := dice.randi_range(1, center.size() - 2)
			var c := Vector2(center[i][0], center[i][1]) + Vector2(dice.randf_range(-1.8, 1.8), dice.randf_range(-1.8, 1.8))
			var heading := Vector2.RIGHT.rotated(dice.randf() * TAU)
			var line := PackedVector3Array()
			for k in 17:
				var p: Vector2 = c + heading * k * 0.5
				line.append(Vector3(p.x, 0.0, p.y))
			_paths.append(line)
		_river_lines = _paths.size() - _path_count
		_path_count = _paths.size()
	var bounds: Array = plan["bounds"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in wander_lines:
		var start := Vector3(rng.randf_range(bounds[0] + 2.0, bounds[0] + bounds[2] - 2.0), 0.0, rng.randf_range(bounds[1] + 2.0, bounds[1] + bounds[3] - 2.0))
		var direction := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
		var line := PackedVector3Array()
		for k in 17:
			line.append(start + direction * k * 0.5)
		_paths.append(line)
	_next_path()


func _physics_process(delta: float) -> void:
	var player := player_world.player
	if player == null or _path >= _paths.size():
		return
	player.invulnerable_left = 1.0
	if _escape >= 0:
		_escape_tick(delta)
		return
	var line := _paths[_path]
	var here := player.global_position
	while _index < line.size() - 1 and _flat(line[_index]).distance_to(_flat(here)) < LOOKAHEAD:
		_index += 1
	var to := _flat(line[_index]) - _flat(here)
	if _index >= line.size() - 1 and to.length() < 0.6:
		_next_path()
		return
	_steer(to.normalized())
	_since_check += delta
	if _since_check >= STALL_TIME:
		var moved := _flat(here).distance_to(_flat(_last))
		_walked += moved
		if moved < STALL_DISTANCE:
			_escape = 0
			_escape_left = ESCAPE_STEP
			_escape_from = here
			_escape_best = 0.0
			_steer(Vector2.RIGHT)
		_since_check = 0.0
		_last = player.global_position


func _escape_tick(delta: float) -> void:
	var player := player_world.player
	_escape_left -= delta
	if _escape_left > 0.0:
		return
	_escape_best = maxf(_escape_best, _flat(player.global_position).distance_to(_flat(_escape_from)))
	player.global_position = _escape_from
	player.velocity = Vector3.ZERO
	_escape += 1
	if _escape < 8:
		_escape_left = ESCAPE_STEP
		_steer(Vector2.RIGHT.rotated(TAU * _escape / 8.0))
		return
	_escape = -1
	var here := _escape_from
	var trapped := _escape_best < 0.15
	if trapped:
		_trapped += 1
	_stalls.append("%s, (%.1f, %.1f, sol %.2f) : %s, eau %.2f" % [_label(), here.x, here.z, here.y,
		"COINCÉ" if trapped else "obstacle", player.water_depth])
	_skip_ahead(_paths[_path])


func _label() -> String:
	if _path >= _path_count - _river_lines and _path < _path_count:
		return "sortie de rivière %d" % (_path - (_path_count - _river_lines))
	return "chemin %d" % (_path / 2) if _path < _path_count else "errance %d" % (_path - _path_count)


func _skip_ahead(line: PackedVector3Array) -> void:
	var travelled := 0.0
	while _index < line.size() - 1 and travelled < SKIP:
		travelled += line[_index].distance_to(line[_index + 1])
		_index += 1
	_teleport(line[_index])


func _next_path() -> void:
	_release()
	_path += 1
	if _path >= _paths.size():
		_finish()
		return
	_index = 0
	_teleport(_paths[_path][0])
	# Une marche d'errance qui commence sur un toit, un tronc ou dans l'eau profonde ne dit rien.
	if _path >= _path_count and player_world.level.terrain != null:
		var ground := player_world.level.terrain.on_ground(_paths[_path][0])
		if player_world.player.global_position.y - ground.y > 0.9:
			_next_path()


func _teleport(point: Vector3) -> void:
	var player := player_world.player
	# Le sol réel sous le point (pont compris), pas seulement le relief.
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 60.0, point + Vector3.DOWN * 60.0)
	query.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	var spot: Vector3 = hit["position"] if not hit.is_empty() else point
	player.global_position = spot + Vector3.UP * 0.3
	player.velocity = Vector3.ZERO
	_last = player.global_position
	_since_check = 0.0


func _steer(direction: Vector2) -> void:
	_release()
	if direction.x < 0.0: Input.action_press("move_left", -direction.x)
	if direction.x > 0.0: Input.action_press("move_right", direction.x)
	if direction.y < 0.0: Input.action_press("move_up", -direction.y)
	if direction.y > 0.0: Input.action_press("move_down", direction.y)


func _release() -> void:
	for action in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(action)


func _finish() -> void:
	print("Marche : %d chemins dans les deux sens (dont %d sorties de rivière) et %d errances, %.0f m parcourus, %d arrêts dont %d où le héros est coincé" % [_path_count / 2, _river_lines, _paths.size() - _path_count, _walked, _stalls.size(), _trapped])
	for line in _stalls:
		print("  " + line)
	get_tree().quit()


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


static func _reversed(line: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(line.size() - 1, -1, -1):
		out.append(line[i])
	return out


## Même courbe que tools/spritegen/mapgen.py (Catmull-Rom uniforme, un point tous les 0,5 m).
static func _catmull_rom(raw: Array, step: float = 0.5) -> PackedVector2Array:
	var p := PackedVector2Array()
	for point: Array in raw:
		p.append(Vector2(point[0], point[1]))
	var out := PackedVector2Array()
	if p.size() < 3:
		out.append(p[0])
		for i in p.size() - 1:
			var n := maxi(1, int(p[i].distance_to(p[i + 1]) / step))
			for k in range(1, n + 1):
				out.append(p[i].lerp(p[i + 1], float(k) / n))
		return out
	var ext := PackedVector2Array([2.0 * p[0] - p[1]])
	ext.append_array(p)
	ext.append(2.0 * p[p.size() - 1] - p[p.size() - 2])
	for i in range(1, ext.size() - 2):
		var p0 := ext[i - 1]
		var p1 := ext[i]
		var p2 := ext[i + 1]
		var p3 := ext[i + 2]
		var n := maxi(2, int(p1.distance_to(p2) / step))
		for k in n:
			var t := float(k) / n
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
	out.append(p[p.size() - 1])
	return out
