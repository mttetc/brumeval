## Exécute une attaque dans le temps : anticipation, frappe, fenêtre active,
## élan, puis récupération. Sert aux héros comme aux monstres.
class_name AttackRunner
extends Node

signal started(spec: AttackSpec)
signal finished(spec: AttackSpec)

enum Phase { IDLE, WINDUP, STRIKE }

## Images d'anticipation des planches de héros : la frappe démarre après elles.

var actor: Actor
var spec: AttackSpec
var phase := Phase.IDLE
var boost_pips: int = 0
var aim := Vector3.BACK
## Les monstres plus rapides anticipent moins longtemps.
var windup_scale: float = 1.0
## Point visé au sol, pour les sorts lancés au curseur.
var target_point := Vector3.INF

var _t: float = 0.0
var _p: Dictionary = {}
var _struck: Dictionary = {}
var _fired: bool = false
var _telegraph: Node3D


func busy() -> bool:
	return phase != Phase.IDLE


## Vrai une fois la fenêtre active passée : on peut enchaîner.
func recovering() -> bool:
	return phase == Phase.STRIKE and _t > _active()[1]


func elapsed() -> float:
	return _t


func start(attack: AttackSpec, pips: int, direction: Vector3) -> void:
	spec = attack
	_p = attack.presentation
	boost_pips = pips
	direction.y = 0.0
	aim = direction.normalized() if direction.length_squared() > 0.0001 else actor.facing
	actor.face(aim)
	_t = 0.0
	_struck.clear()
	_fired = false
	started.emit(spec)
	if _windup() > 0.0:
		phase = Phase.WINDUP
		_begin_windup()
	else:
		_begin_strike()


func cancel() -> void:
	if _telegraph != null:
		_telegraph.queue_free()
		_telegraph = null
	if phase != Phase.IDLE:
		_land()
	phase = Phase.IDLE


## Vitesse imposée par l'attaque (élan vers l'avant pendant la frappe).
func motion() -> Vector3:
	if phase != Phase.STRIKE:
		return Vector3.ZERO
	var lunge := float(_p.get("lunge", 0.0))
	var end := float(_active()[1]) + 0.04
	if lunge <= 0.0 or _t > end:
		return Vector3.ZERO
	return aim * lunge * (1.0 - _t / end)


func _windup() -> float:
	return float(_p.get("windup", 0.0)) * windup_scale


func _active() -> Array:
	return _p.get("active", [0.0, 0.1])


func _duration() -> float:
	return float(_p.get("duration", 0.4))


func _role() -> String:
	return String(_p.get("anim", "attack"))


func _begin_windup() -> void:
	var anim := actor.anim_for(_role())
	if actor.team == 0:
		if actor.sprite.has_anim(anim):
			actor.sprite.hold(anim, 0)
		Fx.charge(actor, _windup())
	else:
		actor.sprite.play(String(_p.get("windup_anim", "windup")), true)
		_telegraph = Telegraph.spawn(actor, spec, aim, _windup())


func _begin_strike() -> void:
	phase = Phase.STRIKE
	_t = 0.0
	if _telegraph != null:
		_telegraph.queue_free()
		_telegraph = null
	var anim := actor.anim_for(_role())
	var move := actor.move_for(_role())
	if actor.sprite.has_anim(anim):
		var start := move.windup_frame if move != null and actor.team == 0 and _windup() > 0.0 else 0
		actor.sprite.play(anim, true)
		actor.sprite.frame = mini(start, actor.sprite.frame_count() - 1)
		var info: Dictionary = actor.sprite.layout["anims"][anim]
		var natural := float(int(info["frames"]) - start) / float(info["fps"])
		actor.sprite.speed_scale = maxf(natural / maxf(_duration() * 0.9, 0.05), 0.3)
	if _p.has("trail") or _p.has("arc"):
		var sweep := maxf(float(_active()[1]) - float(_active()[0]), 0.08)
		SlashTrail.spawn(actor, move.trail if move != null else "", aim, _p, sweep, float(_active()[0]))
	Sfx.play_at(String(_p.get("sound", _swing_sound(move))), actor.global_position)


## Le souffle du geste : celui de la famille d'arme du héros (épée, bâton, masse...),
## plus ample pour un coup lourd ; la corde pour un tir, le scintillement pour un sort.
func _swing_sound(move: MoveDefinition) -> String:
	var kind := move.sound if move != null else ""
	if kind in ["cast", "shoot"]:
		return kind
	if actor.team == 1:
		return "enemy_attack"
	var family := actor.weapon_family()
	if family == null:
		return "swing"
	if spec.kind == AttackSpec.Kind.HEAVY and not family.sound("swing_heavy").is_empty():
		return family.sound("swing_heavy")
	return family.sound("swing", "swing")


func _physics_process(delta: float) -> void:
	if phase == Phase.IDLE or actor == null or actor.dead:
		return
	if actor.hitstop_left > 0.0:
		return
	_t += delta
	if phase == Phase.WINDUP:
		if _t >= _windup():
			_begin_strike()
		return
	var active := _active()
	if _t >= float(active[0]) and _t <= float(active[1]) + delta:
		_resolve_active()
	if _p.has("hop"):
		var rise := clampf(_t / maxf(float(active[0]), 0.01), 0.0, 1.0)
		actor.sprite.position.y = sin(rise * PI) * float(_p["hop"])
	if _t >= _duration():
		phase = Phase.IDLE
		actor.sprite.speed_scale = 1.0
		_land()
		finished.emit(spec)


## Le saut d'une attaque (Bond fendant) se termine au sol.
func _land() -> void:
	if _p.has("hop") and actor != null and actor.sprite != null:
		actor.sprite.position.y = 0.0


func _resolve_active() -> void:
	var director := CombatDirector.instance
	if spec.heals or _p.get("self", false):
		if not _fired:
			_fired = true
			director.resolve(actor, actor, spec, boost_pips, actor.global_position + Vector3.UP)
		return
	if _p.has("projectile"):
		if not _fired:
			_fired = true
			director.fire(actor, spec, boost_pips, aim)
		return
	if _p.has("aoe"):
		if not _fired:
			_fired = true
			var center := actor.global_position + aim * float(_p.get("at_distance", 0.0))
			if _p.get("target", "") == "cursor" and target_point != Vector3.INF:
				center = target_point
			director.area_strike(actor, spec, boost_pips, center, float(_p["aoe"]), int(_p.get("hits", 1)))
		return
	_melee()


func _melee() -> void:
	var reach := float(_p.get("reach", 1.5))
	var arc := float(_p.get("arc", 120.0))
	var hits := int(_p.get("hits", 1))
	var active := _active()
	var span := maxf(float(active[1]) - float(active[0]), 0.001)
	var slice := clampi(int((_t - float(active[0])) / span * hits), 0, hits - 1)
	for target in actor.hostiles():
		if target.invulnerable_left > 0.0:
			continue
		var key := target.get_instance_id() * 8 + slice
		if _struck.has(key):
			continue
		var to := target.global_position - actor.global_position
		to.y = 0.0
		var distance := to.length() - target.radius
		if distance > reach:
			continue
		if arc < 359.0 and to.length() > 0.5 and rad_to_deg(aim.angle_to(to)) > arc * 0.5 + 12.0:
			continue
		_struck[key] = true
		var contact := target.global_position + Vector3.UP * 0.7 - to.normalized() * target.radius
		CombatDirector.instance.resolve(actor, target, spec, boost_pips, contact)
