## Monstre : erre près de son point d'apparition, poursuit le héros, annonce ses
## attaques. Brisé, il ne peut plus rien faire et subit des dégâts doublés.
class_name Enemy
extends Actor

var definition: EnemyDefinition
var attacks: Array[AttackSpec] = []
var home := Vector3.ZERO
var target: Actor
var engaged: bool = false

var _p: Dictionary
var _think: float = 0.0
var _wander := Vector3.ZERO
var _cooldown: float = 1.2
var _stagger: float = 0.0
var _stars: Node3D
var _bob: float = 0.0


func impact_style() -> String:
	return String(definition.presentation.get("impact", "claw"))


func setup(enemy: EnemyDefinition, camera_pitch: float) -> void:
	definition = enemy
	_p = enemy.presentation
	team = 1
	add_to_group("team_1")
	add_to_group("enemies")
	combatant = enemy.spawn()
	_init_body(float(_p.get("radius", 0.45)), float(_p.get("radius", 0.45)) * 2.2)
	set_collision_mask_value(4, true)
	var sprite_name := String(_p.get("sprite", enemy.id))
	var palette := SpriteLibrary.cached_palette("creature_" + sprite_name, App.catalog.get_palette("creatures", sprite_name), App.catalog.get_materials())
	attach_sprite("creatures/" + sprite_name, palette, camera_pitch)
	if _p.get("floats", false):
		sprite.set_emission(0.9)
		var glow := OmniLight3D.new()
		glow.light_color = Color(0.5, 0.8, 1.0)
		glow.light_energy = 1.4
		glow.omni_range = 4.0
		glow.position.y = 0.9
		add_child(glow)
	for id in enemy.attacks:
		attacks.append(App.catalog.get_attack(id))
	runner.windup_scale = 1.0
	_cooldown = randf_range(0.8, 1.8)


func _ready() -> void:
	home = global_position
	_wander = home


func _act(delta: float) -> Vector3:
	if _p.get("floats", false):
		_bob += delta
		sprite.position.y = 0.15 + sin(_bob * 2.4) * 0.08
	var shield := combatant.shield
	if shield.tick(delta):
		Fx.ring(get_parent() as Node3D, global_position, 1.6, Color(0.8, 1.2, 1.8), 0.4)
		_clear_stars()
	if shield.is_broken():
		runner.cancel()
		sprite.hold("hurt", 1)
		_show_stars(delta)
		return Vector3.ZERO
	if _stagger > 0.0:
		_stagger -= delta
		return Vector3.ZERO
	if runner.busy():
		return runner.motion()

	target = _find_target()
	if target == null:
		return _wander_around(delta)
	engaged = true
	var to := target.global_position - global_position
	to.y = 0.0
	var distance := to.length()
	_cooldown -= delta
	var attack_range := float(_p.get("attack_range", 2.0))
	var keep := float(_p.get("keep_distance", 0.0))
	var speed := float(_p.get("move_speed", 2.0))
	if distance <= attack_range and _cooldown <= 0.0 and not attacks.is_empty():
		var spec := _choose_attack(distance)
		runner.start(spec, 0, to)
		_cooldown = randf_range(1.0, 2.2) * (0.75 if definition.boss else 1.0)
		return Vector3.ZERO
	face(to)
	if keep > 0.0 and distance < keep:
		sprite.play("move")
		return -to.normalized() * speed * 0.8
	if distance > attack_range * 0.75:
		sprite.play("move")
		return to.normalized() * speed
	sprite.play("idle")
	return Vector3.ZERO


## Vrai pendant l'anticipation d'une attaque (le moment de la contrer).
func winding_up() -> bool:
	return runner.phase == AttackRunner.Phase.WINDUP


## Interrompt l'attaque en cours et immobilise le monstre.
func stun(seconds: float) -> void:
	if dead:
		return
	runner.cancel()
	_stagger = maxf(_stagger, seconds * (0.5 if definition.boss else 1.0))
	sprite.play("hurt", true)


func _choose_attack(distance: float) -> AttackSpec:
	if attacks.size() == 1:
		return attacks[0]
	for spec in attacks:
		if spec.presentation.has("aoe") and distance < 2.6 and randf() < 0.6:
			return spec
	return attacks.pick_random()


func _find_target() -> Actor:
	var aggro := float(_p.get("aggro", 8.0)) * (1.6 if engaged else 1.0)
	var best: Actor = null
	for actor in hostiles():
		var distance := actor.global_position.distance_to(global_position)
		if distance <= aggro and (best == null or distance < best.global_position.distance_to(global_position)):
			best = actor
	if best == null and global_position.distance_to(home) > 14.0:
		engaged = false
	return best


func _wander_around(delta: float) -> Vector3:
	_think -= delta
	if _think <= 0.0:
		_think = randf_range(1.5, 3.5)
		_wander = home + Vector3(randf_range(-2.5, 2.5), 0.0, randf_range(-2.5, 2.5))
	var to := _wander - global_position
	to.y = 0.0
	if to.length() < 0.3:
		sprite.play("idle")
		return Vector3.ZERO
	face(to)
	sprite.play("move")
	return to.normalized() * float(_p.get("move_speed", 2.0)) * 0.45


func receive_hit(result: HitResult, from: Actor, spec: AttackSpec) -> void:
	super(result, from, spec)
	engaged = true
	if dead or result.healed or combatant.is_broken():
		return
	if not definition.boss or spec.kind == AttackSpec.Kind.HEAVY:
		runner.cancel()
		_stagger = 0.22 if spec.kind == AttackSpec.Kind.LIGHT else 0.45
		sprite.play("hurt", true)


func _show_stars(delta: float) -> void:
	if _stars == null:
		_stars = Node3D.new()
		add_child(_stars)
		_stars.position.y = 1.2 if radius < 0.8 else 3.8
		for i in 3:
			var star := Label3D.new()
			star.text = "✦"
			star.font = Fx.font()
			star.font_size = 36
			star.modulate = Color(1.0, 0.9, 0.4)
			star.outline_size = 8
			star.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			star.pixel_size = 0.006
			star.no_depth_test = true
			star.position = Vector3(cos(i * TAU / 3.0), 0.0, sin(i * TAU / 3.0)) * 0.45
			_stars.add_child(star)
	_stars.rotate_y(delta * 4.0)


func _clear_stars() -> void:
	if _stars != null:
		_stars.queue_free()
		_stars = null


func _die() -> void:
	_clear_stars()
	super()
