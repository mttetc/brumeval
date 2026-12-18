## Base de tout ce qui bouge et se bat : corps physique, sprite, gel d'impact,
## recul, clignotement. Les sous-classes décident du mouvement dans `_act`.
class_name Actor
extends CharacterBody3D

signal died(actor: Actor)
signal hit_taken(actor: Actor, result: HitResult)

const GRAVITY := 22.0

var combatant: Combatant
var sprite: PixelSprite
var runner: AttackRunner
var team: int = 0
var radius: float = 0.35
var facing := Vector3.BACK
var hitstop_left: float = 0.0
var invulnerable_left: float = 0.0
var knockback := Vector3.ZERO
var dead: bool = false
var _flash_left: float = 0.0
var _flash_color := Color.WHITE
var _flash_amount: float = 1.0


func _init_body(body_radius: float, height: float) -> void:
	radius = body_radius
	var shape := CapsuleShape3D.new()
	shape.radius = body_radius
	shape.height = maxf(height, body_radius * 2.0)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = shape.height * 0.5
	add_child(collider)
	floor_snap_length = 0.4
	runner = AttackRunner.new()
	runner.actor = self
	add_child(runner)


func weapon_family() -> WeaponFamily:
	return null


func impact_style() -> String:
	return "claw"


func anim_for(role: String) -> String:
	return role


func move_for(role: String) -> MoveDefinition:
	return App.catalog.get_move(role)


func attach_sprite(sheet_path: String, palette: Texture2D, camera_pitch: float) -> void:
	sprite = PixelSprite.new()
	add_child(sprite)
	sprite.setup(SpriteLibrary.sheet(sheet_path), SpriteLibrary.layout(sheet_path), palette, camera_pitch)


func face(vector: Vector3) -> void:
	vector.y = 0.0
	if vector.length_squared() < 0.0001:
		return
	facing = vector.normalized()
	sprite.set_direction(PixelSprite.direction_for(facing))


## Vrai si `point` se trouve dans le dos de l'acteur.
func is_behind(point: Vector3) -> bool:
	var to := point - global_position
	to.y = 0.0
	return to.length_squared() > 0.0001 and facing.dot(to.normalized()) < -0.35


func hostiles() -> Array[Actor]:
	var found: Array[Actor] = []
	for node in get_tree().get_nodes_in_group("team_%d" % (1 - team)):
		var actor := node as Actor
		if actor != null and not actor.dead:
			found.append(actor)
	return found


func flash(duration: float, color: Color = Color.WHITE, amount: float = 1.0) -> void:
	_flash_left = duration
	_flash_color = color
	_flash_amount = amount


func _physics_process(delta: float) -> void:
	if dead:
		return
	invulnerable_left = maxf(invulnerable_left - delta, 0.0)
	_flash_left = maxf(_flash_left - delta, 0.0)
	sprite.set_flash(_flash_amount if _flash_left > 0.0 else 0.0, _flash_color)
	if hitstop_left > 0.0:
		hitstop_left -= delta
		return
	var desired := _act(delta)
	velocity.x = desired.x + knockback.x
	velocity.z = desired.z + knockback.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	knockback = knockback.move_toward(Vector3.ZERO, 26.0 * delta)
	move_and_slide()
	sprite.advance(delta)


## Vitesse horizontale voulue pour cette frame. À redéfinir.
func _act(_delta: float) -> Vector3:
	return Vector3.ZERO


func receive_hit(result: HitResult, from: Actor, spec: AttackSpec) -> void:
	hit_taken.emit(self, result)
	if result.healed:
		return
	var push := float(spec.presentation.get("knockback", 1.5))
	var away := global_position - from.global_position
	away.y = 0.0
	if away.length_squared() > 0.0001:
		knockback = away.normalized() * push * (1.6 if result.target_was_broken else 1.0)
	flash(0.09, Color(1.0, 0.95, 0.85))
	if result.killed:
		_die()


func _die() -> void:
	dead = true
	died.emit(self)
	collision_layer = 0
	var tween := create_tween()
	tween.tween_method(func(v: float) -> void: sprite.set_dissolve(v), 0.0, 1.0, 0.7).set_delay(0.15)
	tween.tween_callback(queue_free)
