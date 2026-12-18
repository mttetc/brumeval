## Habitant du village : suit son emploi du temps à pied, s'arrête pour parler.
class_name Npc
extends CharacterBody3D

signal arrived(npc: Npc)

const SPEED := 1.8

var id: String
var data: Dictionary
var sprite: PixelSprite
var agent := NavigationAgent3D.new()
var talking: bool = false
var vanish_on_arrival: bool = false
var walking: bool = false
var _target := Vector3.ZERO
var _line: int = 0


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
	var sheet := "npcs/" + String(data["sprite"])
	var palette := SpriteLibrary.cached_palette("npc_" + String(data["sprite"]), App.catalog.get_palette("npcs", data["sprite"]), App.catalog.get_materials())
	sprite = PixelSprite.new()
	add_child(sprite)
	sprite.setup(SpriteLibrary.sheet(sheet), SpriteLibrary.layout(sheet), palette, camera_pitch)
	agent.path_desired_distance = 0.5
	agent.target_desired_distance = 0.4
	agent.radius = 0.35
	add_child(agent)


func walk_to(point: Vector3, vanish: bool = false) -> void:
	_target = point
	agent.target_position = point
	walking = true
	vanish_on_arrival = vanish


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
	velocity = Vector3.ZERO
	if walking and not talking:
		var to_target := _target - global_position
		to_target.y = 0.0
		if to_target.length() < 0.45:
			walking = false
			arrived.emit(self)
		else:
			var next := agent.get_next_path_position()
			var step := next - global_position
			step.y = 0.0
			if step.length() < 0.05 or agent.is_navigation_finished():
				step = to_target
			velocity = step.normalized() * SPEED
			sprite.set_direction(PixelSprite.direction_for(velocity))
	sprite.play("walk" if velocity.length() > 0.1 else "idle")
	move_and_slide()
	sprite.advance(delta)
