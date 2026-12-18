## Clerc : la Foi, les Sceaux et la garde de lumière.
## Signature : chaque coup de masse pose un sceau ; le Châtiment les fait
## éclater. La garde (Maj maintenue) bloque les coups de face ; au tout début,
## elle pare.
## Cachées : Contre-sacré (après une parade), Grâce (le soin en trop devient un
## voile), Martyr (soins renforcés à l'agonie).
class_name ClericKit
extends ClassKit

const GUARD_MITIGATION := 0.25
const PARRY_WINDOW := 0.2
const PARRY_STUN := 1.2
const GUARD_COOLDOWN := 0.25
const COUNTER_WINDOW := 1.5
const SEAL_MAX := 3
const SEAL_POWER := 0.6
const SEAL_HEAL := 0.04
const VEIL_MAX := 0.2
const MARTYR := 0.25
const MARTYR_POWER := 1.5
const GOLD := Color(2.2, 1.8, 0.8)

var guarding: bool = false
var guard_time: float = 0.0
var counter_left: float = 0.0
## Sceaux par ennemi.
var seals: Dictionary[int, int] = {}
var _seal_marks: Dictionary[int, Node3D] = {}
var _detonating: Dictionary[int, int] = {}
var _ward: Sprite3D
var _hp_before: float = 0.0
var _veil_timer: float = 0.0


func holding() -> bool:
	return guarding


func poised() -> bool:
	return guarding


func move_factor() -> float:
	return 0.35


func detach() -> void:
	_lower()
	for id in _seal_marks:
		if is_instance_valid(_seal_marks[id]):
			_seal_marks[id].queue_free()


# --- Garde -------------------------------------------------------------------

func mobility_input(pressed: bool, held: bool, released: bool) -> void:
	if pressed and not guarding and mobility_cooldown <= 0.0 and player.can_act():
		player.runner.cancel()
		guarding = true
		guard_time = 0.0
		player.sprite.hold(player.anim_for("cast"), 0)
		_ward = Fx.glyph_sprite("ward", GOLD, 1.05)
		_ward.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		_ward.no_depth_test = false
		world().add_child(_ward)
		Sfx.play_at("guard", player.global_position, -3.0)
	elif guarding and (released or not held):
		_lower()


func release_all() -> void:
	_lower()


func _lower() -> void:
	if guarding:
		start_mobility_cooldown(GUARD_COOLDOWN)
	guarding = false
	if is_instance_valid(_ward):
		_ward.queue_free()
	_ward = null


func tick(delta: float) -> void:
	super(delta)
	counter_left = maxf(counter_left - delta, 0.0)
	if guarding:
		guard_time += delta
		player.sprite.hold(player.anim_for("cast"), 0)
		var aim := player.facing
		_ward.global_position = player.global_position + Vector3.UP * 0.75 + aim * 0.5
		_ward.look_at(_ward.global_position + aim, Vector3.UP)
		var fresh := guard_time <= PARRY_WINDOW
		_ward.modulate = (Color(2.8, 2.5, 1.6) if fresh else GOLD) * (0.85 + 0.15 * sin(guard_time * 12.0))
	if counter_left > 0.0:
		player.sprite.set_emission(0.3 + 0.2 * sin(counter_left * 20.0))
	if player.veil > 0.0:
		_veil_timer -= delta
		if _veil_timer <= 0.0:
			# Voile de Grâce : quelques paillettes qui montent lentement, sans éblouir.
			_veil_timer = 0.4
			Fx.burst(world(), player.global_position + Vector3.UP * 0.7, {"amount": 2, "lifetime": 0.8, "speed_min": 0.15, "speed_max": 0.4,
				"gravity": -0.8, "color": Color(1.25, 1.1, 0.75), "size": 0.035, "ring": 0.45})
	for id in _seal_marks.keys():
		var mark := _seal_marks[id]
		if not is_instance_valid(mark):
			_seal_marks.erase(id)
			seals.erase(id)
			continue
		mark.rotate_y(delta * 2.5)


func incoming(attacker: Actor, spec: AttackSpec, mods: HitModifiers) -> bool:
	if not guarding or spec.heals or attacker == null:
		return false
	var to := attacker.global_position - player.global_position
	to.y = 0.0
	if to.length() > 0.01 and player.facing.dot(to.normalized()) < 0.2:
		return false
	if guard_time <= PARRY_WINDOW:
		_parry(attacker)
		return true
	mods.mitigation *= GUARD_MITIGATION
	var at := player.global_position + Vector3.UP * 0.8 + player.facing * 0.5
	Fx.burst(world(), at, {"amount": 10, "lifetime": 0.3, "speed_min": 2.0, "speed_max": 4.5, "gravity": 8.0, "color": GOLD, "size": 0.05})
	Sfx.play_at("block", at)
	return false


func _parry(attacker: Actor) -> void:
	var at := player.global_position + Vector3.UP * 0.8 + player.facing * 0.5
	tag(player, "PARADE !", Fx.CRIT, 2.0)
	Fx.star(world(), at, Color(2.6, 2.3, 1.4), 2.2, 0.25)
	Fx.ring(world(), player.global_position, 2.2, GOLD, 0.35, 0.16)
	Fx.light(world(), at, Color(1.0, 0.9, 0.6), 5.0, 5.0, 0.3)
	Sfx.play_at("parry", at)
	var enemy := attacker as Enemy
	if enemy != null:
		enemy.stun(PARRY_STUN)
		var away := enemy.global_position - player.global_position
		away.y = 0.0
		enemy.knockback = away.normalized() * 5.0
	player.gain("parry")
	player.invulnerable_left = maxf(player.invulnerable_left, 0.3)
	counter_left = COUNTER_WINDOW
	if CombatDirector.instance != null:
		CombatDirector.instance.slow_motion(0.2, 0.18)


# --- Coups -------------------------------------------------------------------

func transform(action: String, spec: AttackSpec) -> AttackSpec:
	if action == "attack" and counter_left > 0.0:
		counter_left = 0.0
		player.sprite.set_emission(0.0)
		tag(player, "CONTRE-SACRÉ", Fx.WEAK, 2.0)
		return player.heavy.empowered(1.0, 0, {"windup": 0.0})
	return spec


func outgoing(target: Actor, spec: AttackSpec, mods: HitModifiers) -> Array[String]:
	var tags: Array[String] = []
	if spec.heals:
		_hp_before = player.combatant.hp
		if player.hp_ratio() < MARTYR:
			mods.power *= MARTYR_POWER
			tags.append("MARTYR")
		return tags
	if spec.id == player.heavy.id:
		var id := enemy_id(target)
		var count: int = seals.get(id, 0)
		if count > 0:
			mods.power *= 1.0 + SEAL_POWER * count
			_detonating[id] = count
	return tags


func landed(target: Actor, spec: AttackSpec, result: HitResult) -> void:
	_hit_gains(spec, result, 1.0)
	if spec.heals:
		var overflow := result.amount - (player.combatant.hp - _hp_before)
		if overflow > 1.0:
			var cap := player.combatant.stats.max_hp * VEIL_MAX
			player.veil = minf(player.veil + overflow, cap)
			tag(player, "GRÂCE", Fx.HEAL, 2.0)
		return
	var id := enemy_id(target)
	if _detonating.has(id):
		var count: int = _detonating[id]
		_detonating.erase(id)
		_clear_seals(id)
		var heal := player.combatant.stats.max_hp * SEAL_HEAL * count
		player.combatant.heal(heal)
		Fx.number(world(), player.global_position + Vector3.UP * 1.9, "+%d" % int(heal), Fx.HEAL)
		for i in count:
			Fx.star(world(), target.global_position + Vector3.UP * (1.0 + i * 0.3), GOLD, 1.4, 0.25)
		Fx.ring(world(), target.global_position, 1.0 + count * 0.5, GOLD, 0.35, 0.2)
		tag(target, "SCEAUX ×%d" % count, Fx.CRIT, 2.3)
		Sfx.play_at("seal_burst", target.global_position)
		return
	if spec.presentation.get("seal", false) and not target.dead:
		var count := mini(int(seals.get(id, 0)) + 1, SEAL_MAX)
		seals[id] = count
		_show_seals(target, count)


func _show_seals(target: Actor, count: int) -> void:
	var id := enemy_id(target)
	var mark: Node3D = _seal_marks.get(id)
	if not is_instance_valid(mark):
		mark = Node3D.new()
		target.add_child(mark)
		mark.position.y = 1.55 if target.radius < 0.8 else 4.4
		_seal_marks[id] = mark
	for child in mark.get_children():
		child.queue_free()
	for i in count:
		var sprite := Fx.glyph_sprite("seal", GOLD, 0.34)
		var angle := TAU * i / count
		sprite.position = Vector3(cos(angle), 0.0, sin(angle)) * (0.0 if count == 1 else 0.38)
		mark.add_child(sprite)
		if i == count - 1:
			# Le nouveau sceau se frappe comme un tampon : il arrive grand et s'imprime.
			sprite.scale = Vector3.ONE * 1.8
			sprite.create_tween().tween_property(sprite, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _clear_seals(id: int) -> void:
	seals.erase(id)
	if _seal_marks.has(id) and is_instance_valid(_seal_marks[id]):
		_seal_marks[id].queue_free()
	_seal_marks.erase(id)


func indicators() -> Dictionary:
	return {"counter": counter_left > 0.0, "veil": player.veil}
