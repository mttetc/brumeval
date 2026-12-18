## Habitant du village : suit son emploi du temps à pied, s'arrête pour parler.
class_name Npc
extends CharacterBody3D

signal arrived(npc: Npc)

const SPEED := 1.8
const GRAVITY := 22.0
## Sans avancer de STUCK_DISTANCE en STUCK_TIME, l'habitant redemande son chemin et
## fait un pas de côté.
const STUCK_TIME := 1.0
const STUCK_DISTANCE := 0.25
const SIDESTEP_TIME := 0.35

var id: String
var data: Dictionary
var sprite: PixelSprite
var agent := NavigationAgent3D.new()
var talking: bool = false
var vanish_on_arrival: bool = false
var walking: bool = false
var _target := Vector3.ZERO
var _line: int = 0
var _stuck_clock: float = 0.0
var _stuck_from := Vector3.ZERO
var _sidestep_left: float = 0.0
var _sidestep := Vector3.ZERO
var _route := PackedVector3Array()
var _route_index: int = 0


func setup(npc_data: Dictionary, camera_pitch: float) -> void:
	data = npc_data
	id = data["id"]
	add_to_group("npcs")
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.4
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.7
	add_child(collider)
	set_collision_mask_value(4, true)
	floor_snap_length = 0.4
	var sheet := "npcs/" + String(data["sprite"])
	var palette := SpriteLibrary.cached_palette("npc_" + String(data["sprite"]), App.catalog.get_palette("npcs", data["sprite"]), App.catalog.get_materials())
	sprite = PixelSprite.new()
	add_child(sprite)
	sprite.setup(SpriteLibrary.sheet(sheet), SpriteLibrary.layout(sheet), palette, camera_pitch)
	agent.path_desired_distance = 0.6
	agent.target_desired_distance = 0.4
	agent.radius = 0.35
	# Le maillage pose ses points un peu au-dessus du sol.
	agent.path_height_offset = 0.45
	agent.path_changed.connect(func() -> void:
		_route = agent.get_current_navigation_path()
		_route_index = 0)
	add_child(agent)


func walk_to(point: Vector3, vanish: bool = false) -> void:
	_target = point
	agent.target_position = point
	walking = true
	vanish_on_arrival = vanish
	_stuck_clock = 0.0
	_stuck_from = global_position
	_sidestep_left = 0.0


func next_line(activity: String) -> String:
	var lines: Array = data.get("lines", {}).get(activity, data.get("lines", {}).values()[0])
	var line: String = lines[_line % lines.size()]
	_line += 1
	return line


func face_towards(point: Vector3) -> void:
	var to := point - global_position
	to.y = 0.0
	if to.length() > 0.01:
		sprite.set_direction(PixelSprite.direction_for(to))


func _physics_process(delta: float) -> void:
	var fall := 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	velocity = Vector3.ZERO
	if walking and not talking:
		var to_target := _target - global_position
		to_target.y = 0.0
		# Arrivé : sur le lieu, ou au bout du chemin tout près (un lieu contre un étal,
		# une enclume ou un mur n'est pas toujours atteignable au centimètre).
		if to_target.length() < 0.45 or (to_target.length() < 1.2 and agent.is_navigation_finished()):
			walking = false
			arrived.emit(self)
		elif _sidestep_left > 0.0:
			_sidestep_left -= delta
			velocity = _sidestep * SPEED
		else:
			var next := _next_waypoint()
			var step := next - global_position
			step.y = 0.0
			if step.length() < 0.05 or (agent.is_navigation_finished() and _route_index >= _route.size() - 1):
				step = to_target
			velocity = step.normalized() * SPEED
			sprite.set_direction(PixelSprite.direction_for(velocity))
		_watch_progress(delta)
	sprite.play("walk" if Vector2(velocity.x, velocity.z).length() > 0.1 else "idle")
	velocity.y = fall
	move_and_slide()
	sprite.advance(delta)


## Le prochain point du chemin. Un point est atteint dès qu'on est dessus à
## l'horizontale, même si le maillage le place un peu au-dessus ou au-dessous du sol.
## Le chemin est suivi ici, point après point, sans jamais revenir en arrière.
func _next_waypoint() -> Vector3:
	var next := agent.get_next_path_position()
	if _route.is_empty():
		return next
	while _route_index < _route.size() - 1 and Vector2(_route[_route_index].x - global_position.x, _route[_route_index].z - global_position.z).length() < 0.4:
		_route_index += 1
	return _route[_route_index]


## Un habitant qui n'avance plus (un autre habitant, le héros, un objet sur son chemin)
## redemande sa route et s'écarte d'un pas, d'un côté puis de l'autre.
func _watch_progress(delta: float) -> void:
	_stuck_clock += delta
	if _stuck_clock < STUCK_TIME:
		return
	var moved := Vector2(global_position.x - _stuck_from.x, global_position.z - _stuck_from.z).length()
	_stuck_clock = 0.0
	_stuck_from = global_position
	if moved >= STUCK_DISTANCE:
		return
	var heading := Vector3(velocity.x, 0.0, velocity.z).normalized()
	if heading == Vector3.ZERO:
		heading = (_target - global_position).normalized()
	var side := 1.0 if randf() < 0.5 else -1.0
	_sidestep = (heading.cross(Vector3.UP) * side - heading * 0.3).normalized()
	_sidestep_left = SIDESTEP_TIME
	agent.target_position = _target
