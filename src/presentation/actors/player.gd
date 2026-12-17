## Le héros contrôlé au clavier ou à la manette : déplacement en 8 directions,
## enchaînement léger, attaque lourde, compétences, esquive et Élan.
class_name Player
extends Actor

signal boost_armed(pips: int)
signal action_refused(reason: String)
signal defeated

const SPEED := 4.6
const DODGE_SPEED := 13.5
const DODGE_TIME := 0.24
const DODGE_COOLDOWN := 0.35
const COMBO_GRACE := 0.35
const BUFFER_TIME := 0.28
const SP_REGEN := 1.5
const ACTIONS: Array[String] = ["attack", "heavy", "skill_1", "skill_2", "skill_3", "dodge"]

var hero: Hero
var combo: Array[AttackSpec] = []
var heavy: AttackSpec
var skills: Array[AttackSpec] = []
var cooldowns: Dictionary[String, float] = {}
var armed: int = 0
var input_enabled: bool = true

var _combo_step: int = 0
var _combo_timer: float = 0.0
var _buffered: String = ""
var _buffer_left: float = 0.0
var _dodge_left: float = 0.0
var _dodge_cooldown: float = 0.0
var _dodge_dir := Vector3.BACK
var _afterimage_timer: float = 0.0
var _stun_left: float = 0.0


func setup(player_hero: Hero, palette: Texture2D, camera_pitch: float) -> void:
	hero = player_hero
	team = 0
	add_to_group("team_0")
	add_to_group("player")
	_init_body(0.32, 1.3)
	combatant = App.heroes.to_combatant(hero)
	var appearance := hero.appearance
	attach_sprite("heroes/%s_%s_%d" % [hero.job_id, appearance.body, appearance.hair_style], palette, camera_pitch)
	reload_moveset()


func reload_moveset() -> void:
	var moveset := App.heroes.moveset_of(hero)
	combo.clear()
	for id: String in moveset["combo"]:
		combo.append(App.catalog.get_attack(id))
	heavy = App.catalog.get_attack(moveset["heavy"])
	skills.clear()
	for id: String in moveset["skills"].slice(0, 3):
		skills.append(App.catalog.get_attack(id))
	var stats := App.heroes.stats_of(hero)
	var hp_ratio := combatant.hp / maxf(combatant.stats.max_hp, 1.0)
	combatant.stats = stats
	combatant.hp = stats.max_hp * hp_ratio
	combatant.sp = minf(combatant.sp, stats.max_sp)


func _act(delta: float) -> Vector3:
	_dodge_cooldown = maxf(_dodge_cooldown - delta, 0.0)
	_combo_timer = maxf(_combo_timer - delta, 0.0)
	for id in cooldowns.keys():
		cooldowns[id] = maxf(cooldowns[id] - delta, 0.0)
	combatant.restore_sp(SP_REGEN * delta)
	if _combo_timer == 0.0 and not runner.busy():
		_combo_step = 0

	var move := Vector3.ZERO
	if input_enabled:
		var stick := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		move = Vector3(stick.x, 0.0, stick.y)
		for action in ACTIONS:
			if Input.is_action_just_pressed(action):
				_buffered = action
				_buffer_left = BUFFER_TIME
		if Input.is_action_just_pressed("boost"):
			_arm_boost()
	_buffer_left -= delta
	if _buffer_left <= 0.0:
		_buffered = ""

	if _dodge_left > 0.0:
		_dodge_left -= delta
		_afterimage_timer -= delta
		if _afterimage_timer <= 0.0:
			_afterimage_timer = 0.045
			Afterimage.spawn(self)
		return _dodge_dir * DODGE_SPEED * (0.4 + 0.6 * _dodge_left / DODGE_TIME)
	if _stun_left > 0.0:
		_stun_left -= delta
		return Vector3.ZERO

	if runner.busy():
		var can_chain := runner.recovering() or (_buffered == "dodge" and runner.phase != AttackRunner.Phase.WINDUP)
		if not _buffered.is_empty() and can_chain:
			_try(_buffered, move)
		return runner.motion()
	if not _buffered.is_empty() and _try(_buffered, move):
		return runner.motion()

	if move.length() > 0.15:
		face(move)
		sprite.play("walk")
		sprite.speed_scale = clampf(move.length(), 0.5, 1.0)
		return move.normalized() * SPEED * minf(move.length(), 1.0)
	sprite.play("idle")
	sprite.speed_scale = 1.0
	return Vector3.ZERO


func _try(action: String, move: Vector3) -> bool:
	_buffered = ""
	match action:
		"attack":
			if combo.is_empty():
				return false
			var spec := combo[_combo_step % combo.size()]
			_combo_step = (_combo_step + 1) % combo.size()
			runner.cancel()
			runner.start(spec, 0, _aim(move))
			_combo_timer = float(spec.presentation.get("duration", 0.35)) + COMBO_GRACE
			return true
		"heavy":
			runner.cancel()
			runner.start(heavy, _spend_boost(), _aim(move))
			_combo_step = 0
			return true
		"skill_1", "skill_2", "skill_3":
			var index := int(action.right(1)) - 1
			if index >= skills.size():
				return false
			var skill := skills[index]
			if cooldowns.get(skill.id, 0.0) > 0.0:
				action_refused.emit("cooldown")
				return false
			if not combatant.can_pay(skill.sp_cost):
				action_refused.emit("sp")
				return false
			combatant.pay(skill.sp_cost)
			cooldowns[skill.id] = skill.cooldown
			runner.cancel()
			runner.start(skill, _spend_boost(), _aim(move))
			_combo_step = 0
			return true
		"dodge":
			if _dodge_cooldown > 0.0:
				return false
			runner.cancel()
			_dodge_dir = move.normalized() if move.length() > 0.15 else facing
			face(_dodge_dir)
			_dodge_left = DODGE_TIME
			_dodge_cooldown = DODGE_TIME + DODGE_COOLDOWN
			invulnerable_left = DODGE_TIME + 0.06
			sprite.play("dash", true)
			Fx.dust(get_parent() as Node3D, global_position, 8)
			Sfx.play_at("dodge", global_position)
			return true
	return false


## Visée : la direction tenue, attirée vers l'ennemi le plus proche devant soi.
func _aim(move: Vector3) -> Vector3:
	var wanted := move.normalized() if move.length() > 0.15 else facing
	var best: Actor = null
	var best_score := INF
	for enemy in hostiles():
		var to := enemy.global_position - global_position
		to.y = 0.0
		var distance := to.length()
		if distance > 5.5 or distance < 0.01:
			continue
		var angle := rad_to_deg(wanted.angle_to(to))
		if angle > 70.0:
			continue
		var score := distance + angle * 0.04
		if score < best_score:
			best_score = score
			best = enemy
	if best != null:
		var to := best.global_position - global_position
		to.y = 0.0
		return to.normalized()
	return wanted


func _arm_boost() -> void:
	var available := mini(App.session.boost.pips(), BoostGauge.MAX_SPEND)
	armed = 0 if armed >= available else armed + 1
	boost_armed.emit(armed)
	if armed > 0:
		Fx.burst(get_parent() as Node3D, global_position + Vector3.UP * 0.8, {"amount": 8 * armed, "lifetime": 0.4, "speed_min": 1.5, "speed_max": 3.0,
			"gravity": -2.0, "color": Color(1.8, 1.3, 0.5), "size": 0.06, "ring": 0.5})
		Sfx.play_at("boost", global_position)


func _spend_boost() -> int:
	var spent := App.session.boost.spend(armed)
	armed = 0
	boost_armed.emit(0)
	return spent


func receive_hit(result: HitResult, from: Actor, spec: AttackSpec) -> void:
	super(result, from, spec)
	if result.healed or dead:
		return
	invulnerable_left = 0.7
	runner.cancel()
	_stun_left = 0.22
	sprite.play("hurt", true)


func _die() -> void:
	dead = true
	defeated.emit()
