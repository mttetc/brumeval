class_name GridMechanics
extends RefCounted

static var _depth: int = 0


static func settings(key: String) -> Dictionary:
	return App.catalog.get_sphere_grid().mechanics.get(key, {})


static func echoing() -> bool:
	return _depth > 0


static func melee(spec: AttackSpec) -> bool:
	var p := spec.presentation
	return not spec.heals and not p.has("projectile") and not p.has("aoe") and not p.get("self", false)


static func after_hit(director: CombatDirector, hero: Player, target: Actor, spec: AttackSpec, result: HitResult) -> void:
	if result.healed or target == hero or not is_instance_valid(target):
		return
	var passives := hero.passives
	if not echoing():
		if passives.splash() > 0.0 and melee(spec):
			_splash(director, hero, target, spec, passives.splash())
		if passives.chain() > 0:
			_chain(director, hero, target, spec, passives.chain())
	if not result.killed:
		return
	if passives.kill_heal() > 0.0:
		var amount := hero.combatant.stats.max_hp * passives.kill_heal()
		hero.combatant.heal(amount)
		Fx.number(director, hero.global_position + Vector3.UP * 1.9, "+%d" % int(amount), Fx.HEAL)
	if passives.kill_burst() > 0.0:
		_burst(director, hero, target.global_position, spec, passives.kill_burst())


static func retaliate(director: CombatDirector, hero: Player, attacker: Actor, spec: AttackSpec, result: HitResult) -> void:
	var ratio := hero.passives.thorns()
	if ratio <= 0.0 or result.healed or result.amount <= 0.0 or not melee(spec) or not is_instance_valid(attacker) or attacker.dead:
		return
	var setup := settings("thorns")
	var echo := spec.empowered(0.0, -spec.shield_hits, setup.get("presentation", {}))
	var back := App.combat.retaliate(attacker.combatant, result.amount * ratio)
	attacker.receive_hit(back, hero, echo)
	var head := attacker.global_position + Vector3.UP * (1.7 if attacker.radius < 0.8 else 3.6)
	Fx.number(director, head, str(int(back.amount)), Fx.NORMAL)
	var tint := Color.html(String(setup.get("color", "#c8e070")))
	Fx.burst(director, attacker.global_position + Vector3.UP * 0.7, {"sheet": "debris", "amount": 7, "lifetime": 0.4, "spread": 70.0,
		"speed_min": 2.5, "speed_max": 5.0, "gravity": 10.0, "damping": 1.0, "size": 0.07, "spin": 400.0,
		"ramp": [tint, tint, Color(tint, 0.0)]})
	Sfx.play_at("hit_weak", attacker.global_position, -6.0)
	if back.killed:
		director.enemy_defeated.emit(attacker)


static func _echo(spec: AttackSpec, power: float, key: String) -> AttackSpec:
	return spec.empowered(power / maxf(spec.power, 0.001), -spec.shield_hits, settings(key).get("presentation", {}))


static func _near(hero: Player, origin: Vector3, radius: float, skip: Array) -> Array[Actor]:
	var found: Array[Actor] = []
	for enemy in hero.hostiles():
		if enemy in skip or enemy.dead or enemy.invulnerable_left > 0.0:
			continue
		var to := enemy.global_position - origin
		to.y = 0.0
		if to.length() <= radius + enemy.radius:
			found.append(enemy)
	found.sort_custom(func(a: Actor, b: Actor) -> bool:
		return a.global_position.distance_squared_to(origin) < b.global_position.distance_squared_to(origin))
	return found


static func _splash(director: CombatDirector, hero: Player, target: Actor, spec: AttackSpec, ratio: float) -> void:
	var setup := settings("splash")
	var radius := float(setup.get("radius", 2.4))
	var center := target.global_position
	var tint := Fx.color_for(spec.damage_type)
	Fx.card(director, center + Vector3.UP * 0.08, "shock", randi() % 4, radius * 2.0, Color(tint.lightened(0.3), 0.75), 0.28,
		{"ground": true, "from": 0.25, "grow": 1.0, "expand": 1.0})
	var echo := _echo(spec, spec.power * ratio, "splash")
	_depth += 1
	for victim in _near(hero, center, radius, [target]):
		director.resolve(hero, victim, echo, 0, victim.global_position + Vector3.UP * 0.7)
	_depth -= 1


static func _chain(director: CombatDirector, hero: Player, target: Actor, spec: AttackSpec, jumps: int) -> void:
	var setup := settings("chain")
	var reach := float(setup.get("range", 5.0))
	var echo := _echo(spec, spec.power * float(setup.get("ratio", 0.5)), "chain")
	var tint := Fx.color_for(spec.damage_type).lerp(Fx.color_for("lightning"), 0.5)
	var struck: Array = [target]
	var from := target
	var step := float(setup.get("delay", 0.08))
	for i in jumps:
		var next := _near(hero, from.global_position, reach, struck)
		if next.is_empty():
			return
		var victim := next[0]
		struck.append(victim)
		var start := from.global_position + Vector3.UP * 0.7
		director.get_tree().create_timer(step * (i + 1)).timeout.connect(func() -> void:
			if not is_instance_valid(victim) or victim.dead or not is_instance_valid(hero) or not is_instance_valid(director):
				return
			var end := victim.global_position + Vector3.UP * 0.7
			Bolt.arc(director, start, end, tint)
			_depth += 1
			director.resolve(hero, victim, echo, 0, end)
			_depth -= 1
		)
		from = victim


static func _burst(director: CombatDirector, hero: Player, center: Vector3, spec: AttackSpec, power: float) -> void:
	var setup := settings("kill_burst")
	var radius := float(setup.get("radius", 2.8))
	var echo := _echo(spec, power, "kill_burst")
	director.get_tree().create_timer(float(setup.get("delay", 0.14))).timeout.connect(func() -> void:
		if not is_instance_valid(hero) or not is_instance_valid(director):
			return
		var at := center + Vector3.UP * 0.6
		Fx.element_burst(director, at, spec.damage_type if DamageType.is_element(spec.damage_type) else "fire", radius * 0.6)
		Fx.card(director, center + Vector3.UP * 0.08, "shock", randi() % 4, radius * 2.2, Color(1.4, 1.0, 0.7, 0.8), 0.32,
			{"ground": true, "from": 0.2, "grow": 1.0, "expand": 1.0})
		Fx.light(director, at, Fx.color_for(spec.damage_type), 5.0, radius * 2.5, 0.25)
		Sfx.play_at("slam", center, -4.0)
		_depth += 1
		for victim in _near(hero, center, radius, []):
			director.resolve(hero, victim, echo, 0, victim.global_position + Vector3.UP * 0.7)
		_depth -= 1
	)
