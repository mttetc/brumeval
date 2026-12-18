## Fait le lien entre l'action à l'écran et les règles : chaque coup passe par
## le cas d'usage CombatService, puis le directeur joue le retour visuel.
class_name CombatDirector
extends Node3D

signal enemy_defeated(enemy: Actor)
signal hero_hit(result: HitResult)

static var instance: CombatDirector
## Journal des coups dans la console (option de développement --log-hits).
static var log_hits: bool = false

var camera_rig: CameraRig
## Ralenti en cours : fin (microsecondes réelles) et vitesse à rendre ensuite.
var _slow_until: int = 0
var _speed_before: float = 1.0


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	_end_slow_motion()
	if instance == self:
		instance = null


func _process(_delta: float) -> void:
	if _slow_until > 0 and Time.get_ticks_usec() >= _slow_until:
		_end_slow_motion()


## Résout un coup. Le kit du héros, qu'il frappe ou qu'il soit frappé, peut le
## modifier (mécaniques cachées, garde) ou l'annuler (parade) : renvoie alors null.
func resolve(attacker: Actor, target: Actor, spec: AttackSpec, pips: int, at: Vector3) -> HitResult:
	var gauge: BoostGauge = App.session.boost if attacker.team == 0 else null
	var mods := HitModifiers.new()
	var tags: Array[String] = []
	var hero_attacker := attacker as Player
	var hero_target := target as Player
	if hero_attacker != null and hero_attacker.kit != null:
		tags = hero_attacker.kit.outgoing(target, spec, mods)
	if hero_target != null and hero_target.kit != null and attacker != target:
		if hero_target.kit.incoming(attacker, spec, mods):
			return null
		mods.absorb = hero_target.veil
	var result := App.combat.resolve(attacker.combatant, target.combatant, spec, pips, gauge, mods)
	if hero_target != null and result.absorbed > 0.0:
		hero_target.veil = maxf(hero_target.veil - result.absorbed, 0.0)
	target.receive_hit(result, attacker, spec)
	_feedback(attacker, target, spec, result, at)
	if log_hits:
		print("[coup] %s -> %s : %s %d%s%s%s%s %s" % [attacker.combatant.display_name, target.combatant.display_name, spec.id, int(result.amount),
			" crit" if result.critical else "", " faiblesse" if result.weakness else "", " BRISE" if result.just_broke else "",
			" exécution" if result.executed else "", tags])
	var head := target.global_position + Vector3.UP * (2.15 if target.radius < 0.8 else 4.1)
	for i in tags.size():
		Fx.tag(self, head + Vector3.UP * 0.32 * i, tags[i], Fx.WEAK)
	if hero_attacker != null:
		hero_attacker.on_landed(target, spec, result)
	if target.team == 0:
		hero_hit.emit(result)
	if result.killed and target.team == 1:
		enemy_defeated.emit(target)
	return result


func fire(attacker: Actor, spec: AttackSpec, pips: int, aim: Vector3) -> void:
	var p := spec.presentation
	var count := int(p.get("count", 1))
	var spread := float(p.get("spread", 0.0))
	for i in count:
		var offset := 0.0 if count == 1 else lerpf(-spread * 0.5, spread * 0.5, float(i) / float(count - 1))
		var direction := aim.rotated(Vector3.UP, deg_to_rad(offset))
		var projectile := Projectile.new()
		projectile.setup(attacker, spec, pips, direction)
		add_child(projectile)
		projectile.global_position = attacker.global_position + Vector3.UP * 0.8 + direction * 0.5


func area_strike(attacker: Actor, spec: AttackSpec, pips: int, center: Vector3, radius: float, hits: int) -> void:
	var element := String(spec.presentation.get("element_fx", ""))
	if spec.presentation.get("ground_fx", "") == "slam":
		Fx.ground_slam(self, center, radius)
		Sfx.play_at("slam", center)
	else:
		Fx.area(self, center, radius, element if not element.is_empty() else spec.damage_type, hits)
	for i in hits:
		if i > 0:
			await get_tree().create_timer(0.12).timeout
		if not is_instance_valid(attacker):
			return
		for target in attacker.hostiles():
			var to := target.global_position - center
			to.y = 0.0
			if to.length() <= radius + target.radius and target.invulnerable_left <= 0.0:
				resolve(attacker, target, spec, pips, target.global_position + Vector3.UP * 0.7)


func _feedback(attacker: Actor, target: Actor, spec: AttackSpec, result: HitResult, at: Vector3) -> void:
	var p := spec.presentation
	var head := target.global_position + Vector3.UP * (1.7 if target.radius < 0.8 else 3.6)
	if result.healed:
		Fx.number(self, head, "+%d" % int(result.amount), Fx.HEAL)
		Fx.element(self, target.global_position, "heal", 1.0)
		Sfx.play_at("heal", at)
		return
	var stop := float(p.get("hitstop", 0.045))
	if result.critical:
		stop += 0.03
	if result.just_broke:
		stop = 0.22
	attacker.hitstop_left = maxf(attacker.hitstop_left, stop)
	target.hitstop_left = maxf(target.hitstop_left, stop)

	var style := Fx.NORMAL
	if target.team == 0:
		style = Fx.HURT
	elif result.critical:
		style = Fx.CRIT
	elif result.weakness:
		style = Fx.WEAK
	Fx.number(self, head, str(int(result.amount)), style)
	var element := String(p.get("element_fx", ""))
	var family := attacker.weapon_family()
	Fx.impact(self, at, Fx.color_for(spec.damage_type), 1.0 + result.boost_pips * 0.5 + (0.8 if result.critical else 0.0),
		attacker.impact_style() if element.is_empty() else "")
	if not element.is_empty():
		Fx.element(self, at, element, 0.8)
		Sfx.play_at(element, at, -3.0)

	var shake := float(p.get("shake", 0.08)) + result.boost_pips * 0.1
	if target.team == 0:
		shake += 0.25
	if result.weakness and not result.just_broke and target.team == 1:
		Fx.tag(self, head + Vector3.UP * 0.45, "FAIBLESSE", Fx.WEAK)
	if result.just_broke:
		shake += 0.6
		Fx.break_burst(self, target)
		slow_motion(0.3, 0.32)
		Sfx.play_at("break", at)
	elif result.weakness:
		Sfx.play_at("hit_weak", at)
	elif target.team == 0:
		Sfx.play_at("hurt", at)
	else:
		# L'impact a la matière de l'arme : lame qui entaille, masse qui écrase,
		# flèche qui se plante ; un sort élémentaire a déjà son propre son.
		var hit := "hit_magic" if not element.is_empty() else (family.sound("hit", "hit") if family != null else "hit")
		Sfx.play_at(hit, at, -4.0 if not element.is_empty() else 0.0)
		if result.critical:
			Sfx.play_at("crit", at, -3.0)
	if result.executed:
		Fx.tag(self, head + Vector3.UP * 0.5, "EXÉCUTION", Fx.CRIT)
		Fx.star(self, at, Color(2.6, 1.6, 0.9), 4.0, 0.4)
		Fx.ring(self, target.global_position, 4.0, Color(2.2, 0.8, 0.4), 0.6, 0.2)
		Fx.light(self, at, Color(1.0, 0.6, 0.4), 8.0, 9.0, 0.5)
		Sfx.play_at("break", at)
		shake += 0.9
		slow_motion(0.15, 0.55)
	if result.killed and target.team == 1:
		Sfx.play_at("enemy_die", at)
		Fx.impact(self, target.global_position + Vector3.UP * 0.6, Color(1.6, 1.4, 1.1), 2.2)
		if target.combatant.shield != null and target.radius > 0.8:
			slow_motion(0.25, 0.6)
	if camera_rig != null:
		camera_rig.shake(shake)


## Ralenti bref (brise, parade, exécution), en secondes réelles.
## Les ralentis qui se chevauchent (parade puis brise) gardent la vitesse la plus
## lente jusqu'à la dernière échéance ; un lieu quitté en plein ralenti rend la
## vitesse normale.
func slow_motion(scale: float, real_seconds: float) -> void:
	if real_seconds <= 0.0 or not is_inside_tree():
		return
	if _slow_until == 0:
		_speed_before = Engine.time_scale
	_slow_until = maxi(_slow_until, Time.get_ticks_usec() + ceili(real_seconds * 1_000_000))
	Engine.time_scale = minf(Engine.time_scale, maxf(scale, 0.0))


func _end_slow_motion() -> void:
	if _slow_until > 0:
		Engine.time_scale = _speed_before
		_slow_until = 0
