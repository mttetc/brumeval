class_name BladeKit
extends ClassKit

const LEVEL_TIME := 0.35
const LEVELS := [
	[1.0, 0, {}],
	[1.7, 1, {"reach": 2.6, "shake": 0.8, "hitstop": 0.16, "trail": "#ffb45a"}],
	[2.6, 2, {"reach": 3.0, "arc": 170, "shake": 1.2, "hitstop": 0.22, "knockback": 9.0, "trail": "#ff7a3a"}],
]
const LEVEL_COLORS := [Color(1.7, 1.5, 1.1), Color(2.2, 1.2, 0.45), Color(2.6, 0.6, 0.3)]
const RELEASE_DUST := Color(0.62, 0.56, 0.47, 0.85)
const RAGE_THRESHOLD := 0.3
const RAGE_CRIT := 0.15
const COUNTER_STUN := 0.6

var charging: bool = false
var charge_time: float = 0.0
var level: int = 0
var _countered: Dictionary[int, bool] = {}
var _rage_timer: float = 0.0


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
		ChargeAura.end(player)


func tick(delta: float) -> void:
	super(delta)
	if charging:
		charge_time += delta
		var reached := mini(1 + int(charge_time / LEVEL_TIME), LEVELS.size())
		if reached > level:
			level = reached
			_level_fx()
		player.sprite.hold(player.anim_for("heavy"), 0)
	if player.hp_ratio() < RAGE_THRESHOLD and not player.dead:
		_rage_timer -= delta
		if _rage_timer <= 0.0:
			_rage_timer = 0.18
			Fx.burst(world(), player.global_position + Vector3.UP * 0.4, {"amount": 3, "lifetime": 0.6, "speed_min": 0.4, "speed_max": 1.0,
				"gravity": -2.5, "color": Color(2.2, 0.35, 0.2), "size": 0.05, "box": Vector3(0.25, 0.1, 0.25)})


func _level_fx() -> void:
	var color: Color = LEVEL_COLORS[level - 1]
	var aura := ChargeAura.on(player)
	aura.show_level(color, float(level) / LEVELS.size())
	if level > 1:
		aura.pulse()
	Sfx.play_at("charge_%d" % level, player.global_position, -2.0)
	player.flash(0.05, color.clamp(), 0.3)


func _release() -> void:
	charging = false
	player.sprite.set_emission(0.0)
	ChargeAura.end(player)
	var step: Array = LEVELS[level - 1]
	var spec := player.heavy.empowered(step[0], step[1], step[2])
	spec.executes = level == LEVELS.size()
	if level >= 2:
		Fx.card(world(), player.global_position, "dust_ring", 1, 0.9 + level * 0.45, RELEASE_DUST, 0.7, {"ground": true, "from": 0.3, "grow": 1.0, "expand": 0.7})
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
