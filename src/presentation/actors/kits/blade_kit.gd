## Lame errante : la Fureur et l'attaque lourde à trois crans.
## Cachées : Contre (frapper un ennemi qui prépare son coup), Rage du désespoir
## (sous 30 % des PV), Exécution (cran 3 sur un ennemi brisé et affaibli).
class_name BladeKit
extends ClassKit

const LEVEL_TIME := 0.35
## Par cran : puissance, points de bouclier en plus, indications de mise en scène.
const LEVELS := [
	[1.0, 0, {}],
	[1.7, 1, {"reach": 2.6, "shake": 0.8, "hitstop": 0.16, "trail": "#ffb45a"}],
	[2.6, 2, {"reach": 3.0, "arc": 170, "shake": 1.2, "hitstop": 0.22, "knockback": 9.0, "trail": "#ff7a3a"}],
]
const LEVEL_COLORS := [Color(1.7, 1.5, 1.1), Color(2.2, 1.2, 0.45), Color(2.6, 0.6, 0.3)]
const RAGE_THRESHOLD := 0.3
const RAGE_CRIT := 0.15
const COUNTER_STUN := 0.6

var charging: bool = false
var charge_time: float = 0.0
var level: int = 0
var _countered: Dictionary[int, bool] = {}
var _rage_timer: float = 0.0
var _pull_timer: float = 0.0


func holding() -> bool:
	return charging


func charges() -> bool:
	return true


func move_factor() -> float:
	return 0.33


func heavy_input(pressed: bool, _held: bool, released: bool) -> void:
	if pressed and not charging and player.can_act():
		player.runner.cancel()
		charging = true
		charge_time = 0.0
		level = 1
		player.sprite.hold(player.anim_for("heavy"), 0)
		_level_fx()
	elif released and charging:
		_release()


func release_all() -> void:
	if charging:
		charging = false
		player.sprite.set_emission(0.0)


func tick(delta: float) -> void:
	super(delta)
	if charging:
		charge_time += delta
		var reached := mini(1 + int(charge_time / LEVEL_TIME), LEVELS.size())
		if reached > level:
			level = reached
			_level_fx()
		player.sprite.hold(player.anim_for("heavy"), 0)
		var pulse := 0.5 + 0.5 * sin(charge_time * (10.0 + level * 6.0))
		player.sprite.set_emission(0.15 + 0.2 * level + 0.15 * pulse)
		_pull_timer -= delta
		if _pull_timer <= 0.0:
			_pull_timer = 0.12
			Fx.burst(world(), player.global_position + Vector3.UP * 0.7, {"amount": 4 + level * 2, "lifetime": 0.3, "speed_min": -3.0, "speed_max": -2.2,
				"gravity": 0.0, "sphere": 0.9, "color": LEVEL_COLORS[level - 1], "size": 0.05, "damping": 0.0})
	if player.hp_ratio() < RAGE_THRESHOLD and not player.dead:
		_rage_timer -= delta
		if _rage_timer <= 0.0:
			_rage_timer = 0.18
			Fx.burst(world(), player.global_position + Vector3.UP * 0.4, {"amount": 3, "lifetime": 0.6, "speed_min": 0.4, "speed_max": 1.0,
				"gravity": -2.5, "color": Color(2.2, 0.35, 0.2), "size": 0.05, "box": Vector3(0.25, 0.1, 0.25)})


func _level_fx() -> void:
	var color: Color = LEVEL_COLORS[level - 1]
	Fx.ring(world(), player.global_position, 0.6 + level * 0.35, color, 0.3, 0.18)
	Fx.star(world(), player.global_position + Vector3.UP * 0.9, color, 0.8 + level * 0.3, 0.18)
	Fx.light(world(), player.global_position + Vector3.UP, color, 1.5 + level, 3.0, 0.25)
	Sfx.play_at("charge_%d" % level, player.global_position, -2.0)
	player.flash(0.06, color.clamp(), 0.6)


func _release() -> void:
	charging = false
	player.sprite.set_emission(0.0)
	var step: Array = LEVELS[level - 1]
	var spec := player.heavy.empowered(step[0], step[1], step[2])
	spec.executes = level == LEVELS.size()
	if level >= 2:
		Fx.ring(world(), player.global_position, 1.2 + level, LEVEL_COLORS[level - 1], 0.4, 0.14)
		Fx.dust(world(), player.global_position, 6 + level * 4)
	player.perform("heavy", spec, player.spend_boost())


func outgoing(target: Actor, _spec: AttackSpec, mods: HitModifiers) -> Array[String]:
	var tags: Array[String] = []
	if player.hp_ratio() < RAGE_THRESHOLD:
		mods.crit_bonus += RAGE_CRIT
	var enemy := target as Enemy
	if enemy != null and enemy.winding_up():
		mods.extra_shield_hits += 1
		_countered[enemy_id(enemy)] = true
		tags.append("CONTRE !")
	return tags


func landed(target: Actor, spec: AttackSpec, result: HitResult) -> void:
	var factor := 2.0 if player.hp_ratio() < RAGE_THRESHOLD else 1.0
	var id := enemy_id(target)
	if _countered.has(id):
		_countered.erase(id)
		factor *= 2.0
		var enemy := target as Enemy
		if enemy != null:
			enemy.stun(COUNTER_STUN)
	_hit_gains(spec, result, factor)


func hurt(_result: HitResult) -> void:
	player.gain("hurt", 2.0 if player.hp_ratio() < RAGE_THRESHOLD else 1.0)


func indicators() -> Dictionary:
	return {"charge": level if charging else 0}
