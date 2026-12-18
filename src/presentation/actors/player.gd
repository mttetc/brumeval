## Le héros, au clavier et à la souris ou à la manette : déplacement en 8
## directions, visée, enchaînement léger, attaque lourde, compétences, mobilité
## et Élan. Ce qui distingue les classes (geste lourd, mobilité, ressource,
## mécaniques cachées) vit dans leur kit (ClassKit).
class_name Player
extends Actor

signal boost_armed(pips: int)
signal action_refused(reason: String)
signal defeated

const SPEED := 4.6
## Eau : à gué au-delà de WADE (on ralentit, ça éclabousse), à la nage au-delà de SWIM
## (plus lent, ni attaque ni roulade, la tête seule hors de l'eau).
const WADE_DEPTH := 0.3
const SWIM_DEPTH := 0.75
const WADE_FACTOR := 0.75
const SWIM_FACTOR := 0.55
## Course (Maj maintenue) : plus vite, poussière aux pieds.
const SPRINT_FACTOR := 1.55
## Au-delà de cette durée, l'attaque maintenue devient le coup chargé de la classe.
const HOLD_TIME := 0.22
const COMBO_GRACE := 0.35
const BUFFER_TIME := 0.28
## Aide à la visée à la manette : angle et portée où l'on se cale sur un ennemi.
const PAD_ASSIST := Vector2(70.0, 5.5)
## Ciblage automatique : portée de recherche, et cône autour de la visée au-delà
## duquel on « vise ailleurs » (la cible change, ou la visée devient libre).
const TARGET_RANGE_MELEE := 7.0
const TARGET_RANGE_RANGED := 15.0
const TARGET_CONE := 62.0
const TARGET_CONE_MOVING := 80.0
## Une nouvelle cible ne remplace l'ancienne que si elle est nettement meilleure.
const TARGET_SWITCH := 0.75
const DRAWN_AFTER_COMBAT := 5.0
const DRAW_RANGE := 9.0

var hero: Hero
var job: JobDefinition
var family: WeaponFamily
var drawn: bool = false
var kit: ClassKit
var combo: Array[AttackSpec] = []
var heavy: AttackSpec
var skills: Array[AttackSpec] = []
var hotbar: Array[String] = InputSetup.hotbar()
var cooldowns: Dictionary[String, float] = {}
var armed: int = 0
var input_enabled: bool = true
## Point visé au sol : sous la souris, ou devant le héros à la manette.
var aim_point := Vector3.ZERO
## Vrai tant que la souris est le dernier outil de visée utilisé.
var mouse_aim: bool = false
## Ennemi visé par le ciblage automatique, ou null (visée libre).
var target: Actor = null
var target_marker := TargetMarker.new()
## Voile de lumière (clerc) : absorbe les coups avant les PV.
var veil: float = 0.0
## Secondes depuis la dernière dépense de ressource, et depuis le dernier échange de coups.
var since_spend: float = 99.0
var since_combat: float = 99.0
var moving: bool = false
var sprinting: bool = false

var _combo_step: int = 0
var _combo_timer: float = 0.0
var _buffered: String = ""
var _buffer_left: float = 0.0
var _stun_left: float = 0.0
var _dash: Dictionary = {}
var _afterimage_timer: float = 0.0
var _move := Vector3.ZERO
var water_depth: float = 0.0
var _splash_left: float = 0.0
var _swim_clock: float = 0.0
var _was_swimming: bool = false
var _stroke_frame: int = -1
var _against_bank: float = 0.0
var _attack_hold: float = 0.0
var _charge_started: bool = false
var _stride_left: float = 0.0
var _step_frame: int = -1


func setup(player_hero: Hero, palette: Texture2D, camera_pitch: float) -> void:
	hero = player_hero
	job = App.catalog.get_job(hero.job_id)
	team = 0
	add_to_group("team_0")
	add_to_group("player")
	_init_body(0.32, 1.3)
	combatant = App.heroes.to_combatant(hero)
	combatant.sp = combatant.stats.max_sp * job.resource.start
	var appearance := hero.appearance
	attach_sprite("heroes/%s_%s_%d" % [hero.job_id, appearance.body, appearance.hair_style], palette, camera_pitch)
	_show_weapon()
	kit = KitRegistry.create(job.signature)
	kit.attach(self)
	reload_moveset()


func reload_moveset() -> void:
	var moveset := App.heroes.moveset_of(hero)
	combo.clear()
	for id: String in moveset["combo"]:
		combo.append(App.catalog.get_attack(id))
	heavy = App.catalog.get_attack(moveset["heavy"])
	skills.clear()
	for id in App.heroes.hotbar_of(hero, hotbar.size()):
		skills.append(App.catalog.get_attack(id) if not id.is_empty() else null)
	var stats := App.heroes.stats_of(hero)
	var hp_ratio := combatant.hp / maxf(combatant.stats.max_hp, 1.0)
	combatant.stats = stats
	combatant.hp = stats.max_hp * hp_ratio
	combatant.sp = minf(combatant.sp, stats.max_sp)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton or (event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 2.0):
		mouse_aim = true
	elif event is InputEventKey and (event.is_action_pressed("attack") or event.is_action_pressed("dodge")):
		# Frapper ou esquiver au clavier : on joue sans souris, la visée suit le héros.
		mouse_aim = false
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.4):
		mouse_aim = false


func _exit_tree() -> void:
	if kit != null:
		kit.detach()


# --- Boucle -------------------------------------------------------------------

func _act(delta: float) -> Vector3:
	_combo_timer = maxf(_combo_timer - delta, 0.0)
	for id in cooldowns.keys():
		cooldowns[id] = maxf(cooldowns[id] - delta, 0.0)
	since_spend += delta
	since_combat += delta
	_update_drawn()
	if _combo_timer == 0.0 and not runner.busy():
		_combo_step = 0

	_move = Vector3.ZERO
	water_depth = Level.active.water_depth(global_position) if Level.active != null else 0.0
	if input_enabled:
		var stick := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		_move = Vector3(stick.x, 0.0, stick.y)
		_update_aim()
		_update_target()
		for action in hotbar:
			if Input.is_action_just_pressed(action):
				_buffered = action
				_buffer_left = BUFFER_TIME
		if not swimming():
			_attack_input(delta)
			kit.mobility_input(Input.is_action_just_pressed("dodge"), Input.is_action_pressed("dodge"), Input.is_action_just_released("dodge"))
		if Input.is_action_just_pressed("boost"):
			_arm_boost()
	else:
		kit.release_all()
	moving = _move.length() > 0.15
	_tick_resource(delta)
	kit.tick(delta)
	_buffer_left -= delta
	if _buffer_left <= 0.0:
		_buffered = ""

	if swimming() and _dash.is_empty():
		return _swim(delta)
	_was_swimming = false
	if not _dash.is_empty():
		var velocity_now := _dash_step(delta)
		if _dash.get("actions", false) and not _buffered.is_empty() and not runner.busy():
			_try(_buffered)
		return velocity_now
	if _stun_left > 0.0:
		_stun_left -= delta
		return Vector3.ZERO
	if kit.holding():
		face(_attack_aim())
		return _move.normalized() * SPEED * kit.move_factor() * minf(_move.length(), 1.0) if moving else Vector3.ZERO

	if runner.busy():
		if not _buffered.is_empty() and runner.recovering():
			_try(_buffered)
		return runner.motion()
	if not _buffered.is_empty() and _try(_buffered):
		return runner.motion()

	sprite.position.y = 0.0
	sprinting = false
	if moving:
		face(_move)
		var factor := 1.0
		if water_depth >= WADE_DEPTH:
			factor = WADE_FACTOR
			_wake(delta, 0.3, 0.6)
		elif input_enabled and Input.is_action_pressed("sprint") and _move.length() > 0.5:
			sprinting = true
			factor = SPRINT_FACTOR
			_stride(delta)
		sprite.play(anim_for("run" if sprinting else "walk"))
		sprite.speed_scale = 1.0 if sprinting else clampf(_move.length(), 0.5, 1.0)
		_footstep()
		return _move.normalized() * SPEED * factor * minf(_move.length(), 1.0)
	sprite.play(anim_for("idle"))
	sprite.speed_scale = 1.0
	return Vector3.ZERO


## Le bouton d'attaque : appui bref, l'enchaînement (dès l'appui, pour la réactivité) ;
## maintenu au-delà de HOLD_TIME, le coup chargé de la classe prend le relais, une fois
## le coup en cours fini, comme l'épée tournoyante de Zelda. Une classe dont la charge
## commence dès l'appui (l'arc) décide seule entre tir vif et tir bandé.
func _attack_input(delta: float) -> void:
	var pressed := Input.is_action_just_pressed("attack")
	var held := Input.is_action_pressed("attack")
	var released := Input.is_action_just_released("attack")
	if kit.charge_on_press():
		kit.heavy_input(pressed, held, released)
		return
	if pressed:
		queue_action("attack")
		_attack_hold = 0.0
		_charge_started = false
	if held:
		_attack_hold += delta
		if not _charge_started and _attack_hold >= HOLD_TIME:
			kit.heavy_input(true, true, false)
			# Une charge qui se tient (Lame) attend que le héros soit libre ; un coup
			# lourd immédiat (Arcaniste, Clerc) part une fois, par la file d'actions.
			_charge_started = kit.holding() or not kit.charges()
	if released:
		if _charge_started:
			kit.heavy_input(false, false, true)
		_charge_started = false
		_attack_hold = 0.0


## Un pas à chaque appui du cycle (images 0 et 4 de la marche et de la course), avec
## le son du sol sous le pied : herbe, pavés, bois d'un pont ou d'un plancher, eau.
func _footstep() -> void:
	var count := sprite.frame_count()
	var contact := sprite.frame % maxi(count / 2, 1) == 0
	if not contact or sprite.frame == _step_frame:
		if not contact:
			_step_frame = -1
		return
	_step_frame = sprite.frame
	var surface := "grass"
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		if hit.get_normal().y > 0.7 and hit.get_collider() is Node and (hit.get_collider() as Node).has_meta("surface"):
			surface = String((hit.get_collider() as Node).get_meta("surface"))
	if surface == "grass" and Level.active != null:
		surface = Level.active.surface_at(global_position)
	Sfx.play_at("step_" + surface, global_position, -2.0 if sprinting else -6.0)


## Poussière soulevée à chaque foulée de course.
func _stride(delta: float) -> void:
	_stride_left -= delta
	if _stride_left > 0.0:
		return
	_stride_left = 0.27
	Fx.dust(get_parent() as Node3D, global_position - _move.normalized() * 0.2, 3)


func weapon_family() -> WeaponFamily:
	return family


func impact_style() -> String:
	return family.impact if family != null else ""


func anim_for(role: String) -> String:
	if not drawn:
		var stowed := WeaponFamily.sheathed_anim(role)
		if sprite.has_anim(stowed):
			return stowed
	var held := family.anim(role) if family != null else ""
	return held if not held.is_empty() else role


func move_for(role: String) -> MoveDefinition:
	if family != null and family.has_role(role):
		return App.catalog.get_move(family.move_id(role))
	return super(role)


func _update_drawn() -> void:
	var wanted := not swimming() and (since_combat < DRAWN_AFTER_COMBAT or runner.busy() or kit.holding() or _threat_near())
	_set_drawn(wanted)


func _set_drawn(value: bool) -> void:
	if value == drawn:
		return
	drawn = value
	if family != null:
		Sfx.play_at(family.sound("draw" if drawn else "sheathe"), global_position)


func _threat_near() -> bool:
	for enemy in hostiles():
		if not enemy.dead and enemy.global_position.distance_to(global_position) < DRAW_RANGE:
			return true
	return false


## Équipe une arme possédée : elle se voit aussitôt dans chaque geste.
func equip_weapon(weapon_id: String) -> bool:
	if not App.heroes.equip_weapon(hero, weapon_id).is_ok():
		return false
	_show_weapon()
	return true


## Ramasse une arme au sol ; vrai si le héros l'a empoignée.
func pick_up_weapon(weapon_id: String) -> bool:
	var result := App.heroes.pick_up_weapon(hero, weapon_id)
	if result.is_ok() and bool(result.value):
		_show_weapon()
		return true
	return false


func _show_weapon() -> void:
	var weapon_id := hero.weapon_for(job)
	family = App.heroes.family_of(hero)
	var path := HeroLook.weapon_sheet(hero)
	if App.catalog.get_weapon(weapon_id) == null or not ResourceLoader.exists("res://assets/sprites/%s.png" % path):
		sprite.clear_weapon()
		return
	sprite.set_weapon(SpriteLibrary.sheet(path), SpriteLibrary.layout(path), HeroLook.weapon_palette(weapon_id))


func swimming() -> bool:
	return water_depth >= SWIM_DEPTH


## Nage, dans les fosses seulement (le gué se passe à pied, arme en main) : pas
## d'attaque ni de geste de classe ; le héros flotte, la ligne d'eau à la poitrine, et
## avance à la brasse, une éclaboussure et un bruit d'eau à chaque mouvement de bras.
func _swim(delta: float) -> Vector3:
	kit.release_all()
	_buffered = ""
	if runner.busy():
		runner.cancel()
	if not _was_swimming:
		_was_swimming = true
		Sfx.play_at("splash", global_position)
		Fx.burst(get_parent() as Node3D, global_position + Vector3.UP * water_depth, {"amount": 14, "lifetime": 0.5,
			"speed_min": 1.5, "speed_max": 3.2, "gravity": 9.0, "spread": 40.0, "size": 0.05,
			"ramp": [Color(0.95, 1.0, 1.0, 0.9), Color(0.8, 0.92, 1.0, 0.0)]})
	_swim_clock += delta
	sprite.position.y = maxf(water_depth - 0.95, 0.0) + sin(_swim_clock * 3.1) * 0.03
	sprite.play(anim_for("swim"))
	if moving:
		face(_move)
		sprite.speed_scale = clampf(_move.length(), 0.6, 1.0)
		_stroke()
		_climb_out(delta)
		return _move.normalized() * SPEED * SWIM_FACTOR * minf(_move.length(), 1.0)
	# Sur place : on se maintient à la surface, à petits gestes.
	sprite.speed_scale = 0.35
	_wake(delta, 0.9, 0.5)
	return Vector3.ZERO


## Une brasse : quand les bras s'ouvrent, l'eau gicle de chaque côté.
func _stroke() -> void:
	var stroke := sprite.frame == 2
	if not stroke:
		_stroke_frame = -1
		return
	if _stroke_frame == sprite.frame:
		return
	_stroke_frame = sprite.frame
	var surface := global_position + Vector3.UP * water_depth
	Sfx.play_at("swim", surface, -2.0)
	Fx.ring(get_parent() as Node3D, surface + Vector3.UP * 0.03, 1.3, Color(0.85, 0.95, 1.0), 0.8, 0.08)
	var side := _move.normalized().cross(Vector3.UP)
	for s in [-1.0, 1.0]:
		Fx.burst(get_parent() as Node3D, surface + side * s * 0.35, {"amount": 6, "lifetime": 0.4, "speed_min": 1.0,
			"speed_max": 2.0, "gravity": 9.0, "spread": 30.0, "size": 0.04, "direction": (Vector3.UP + side * s * 0.6).normalized(),
			"ramp": [Color(0.95, 1.0, 1.0, 0.9), Color(0.8, 0.92, 1.0, 0.0)]})


## Si le héros nage contre une berge sans avancer, il s'y hisse : on ne reste jamais
## prisonnier de l'eau.
func _climb_out(delta: float) -> void:
	var pushing := _move.normalized()
	var progress := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	if progress > SPEED * SWIM_FACTOR * 0.3:
		_against_bank = 0.0
		return
	_against_bank += delta
	if _against_bank < 0.35:
		return
	_against_bank = 0.0
	var space := get_world_3d().direct_space_state
	var ahead := global_position + pushing * 0.9
	var query := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * 2.5, ahead + Vector3.DOWN * 1.0, collision_mask)
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return
	var top: Vector3 = hit["position"]
	if top.y - global_position.y < 0.15 or top.y - global_position.y > 1.9:
		return
	var tween := create_tween()
	tween.tween_property(self, "global_position", top + Vector3.UP * 0.05, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Rides et gouttes autour du héros, à la surface de l'eau.
func _wake(delta: float, every: float, strength: float) -> void:
	_splash_left -= delta
	if _splash_left > 0.0:
		return
	_splash_left = every
	var surface := global_position + Vector3.UP * water_depth
	Fx.ring(get_parent() as Node3D, surface + Vector3.UP * 0.03, 0.7 + strength * 0.5, Color(0.85, 0.95, 1.0), 0.7, 0.08)
	if moving:
		Fx.burst(get_parent() as Node3D, surface, {"amount": int(4 + strength * 6), "lifetime": 0.45, "speed_min": 1.0,
			"speed_max": 2.2, "gravity": 9.0, "spread": 35.0, "size": 0.04, "damping": 1.0,
			"ramp": [Color(0.95, 1.0, 1.0, 0.9), Color(0.8, 0.92, 1.0, 0.0)]})


func _tick_resource(delta: float) -> void:
	var rate := job.resource.rate(moving, since_spend, since_combat)
	if rate != 0.0:
		combatant.change_sp(rate * delta)
	if veil > 0.0:
		veil = maxf(veil - combatant.stats.max_hp * 0.01 * delta, 0.0)


## Gain de ressource sur un événement (coup porté, coup reçu, tir parfait...).
func gain(event: String, factor: float = 1.0) -> void:
	var amount := job.resource.gain(event) * factor
	if amount != 0.0:
		combatant.change_sp(amount)


func hp_ratio() -> float:
	return combatant.hp / maxf(combatant.stats.max_hp, 1.0)


## Vrai si le héros peut entamer un geste (ni roulade, ni étourdi, ni en pleine frappe).
func can_act() -> bool:
	return input_enabled and not swimming() and _dash.is_empty() and _stun_left <= 0.0 and (not runner.busy() or runner.recovering())


# --- Actions ------------------------------------------------------------------

func _try(action: String) -> bool:
	_buffered = ""
	match action:
		"attack":
			if combo.is_empty():
				return false
			var spec := combo[_combo_step % combo.size()]
			_combo_step = (_combo_step + 1) % combo.size()
			perform("attack", spec, 0)
			_combo_timer = float(spec.presentation.get("duration", 0.35)) + COMBO_GRACE
			return true
		"heavy":
			perform("heavy", heavy, spend_boost())
			_combo_step = 0
			return true
		_ when action in hotbar:
			var skill := skills[hotbar.find(action)]
			if skill == null:
				return false
			if cooldowns.get(skill.id, 0.0) > 0.0:
				action_refused.emit("cooldown")
				return false
			if not combatant.can_pay(skill.sp_cost):
				action_refused.emit("sp")
				return false
			combatant.pay(skill.sp_cost)
			since_spend = 0.0
			cooldowns[skill.id] = skill.cooldown
			perform(action, skill, spend_boost())
			_combo_step = 0
			return true
	return false


## Lance une attaque : le kit peut la transformer (tir aérien, Cataclysme...).
func perform(action: String, spec: AttackSpec, pips: int) -> void:
	spec = kit.transform(action, spec)
	since_combat = 0.0
	_set_drawn(true)
	runner.cancel()
	var direction := _attack_aim()
	runner.target_point = _cursor_target(spec, direction)
	runner.start(spec, pips, direction)
	kit.started(action, spec)


## Met une action en attente, comme si sa touche venait d'être pressée.
func queue_action(action: String) -> void:
	_buffered = action
	_buffer_left = BUFFER_TIME


# --- Visée --------------------------------------------------------------------

func _update_aim() -> void:
	if mouse_aim:
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			var mouse := get_viewport().get_mouse_position()
			var origin := camera.project_ray_origin(mouse)
			var normal := camera.project_ray_normal(mouse)
			if normal.y < -0.001:
				aim_point = origin + normal * ((global_position.y - origin.y) / normal.y)
				return
	var wanted := _move.normalized() if _move.length() > 0.15 else facing
	aim_point = global_position + wanted * 4.0


## Direction de la visée, à plat.
func aim_direction() -> Vector3:
	var to := aim_point - global_position
	to.y = 0.0
	return to.normalized() if to.length() > 0.2 else facing


## Choisit la cible : parmi les ennemis à portée et dans le cône de la visée (tout autour
## si l'on ne vise rien de précis), celui que préfère le joueur. La cible tient tant
## qu'elle reste valable, sauf si une autre est nettement meilleure.
func _update_target() -> void:
	if target_marker.get_parent() == null and get_parent() != null:
		get_parent().add_child(target_marker)
	var reach := TARGET_RANGE_RANGED if kit.ranged() else TARGET_RANGE_MELEE
	var aim := aim_direction()
	var cone := 360.0
	if mouse_aim:
		cone = TARGET_CONE
	elif _move.length() > 0.5:
		cone = TARGET_CONE_MOVING
	var preference := GameSettings.targeting()
	var best: Actor = null
	var best_score := INF
	var current_score := INF
	for enemy in hostiles():
		var to := enemy.global_position - global_position
		to.y = 0.0
		var distance := to.length()
		var limit := reach * (1.2 if enemy == target else 1.0)
		if distance > limit:
			continue
		if cone < 360.0 and distance > enemy.radius + 0.6 and rad_to_deg(aim.angle_to(to)) > cone * (1.15 if enemy == target else 1.0):
			continue
		var score := _target_score(enemy, distance, reach, preference)
		if enemy == target:
			current_score = score
		if score < best_score:
			best_score = score
			best = enemy
	if target != null and current_score < INF and best != target and best_score > current_score * TARGET_SWITCH:
		best = target
	target = best
	target_marker.target = target


## Plus le score est bas, plus l'ennemi est préféré.
func _target_score(enemy: Actor, distance: float, reach: float, preference: String) -> float:
	match preference:
		"far":
			return reach - distance + 0.1
		"weak":
			var stats := enemy.combatant.stats
			return (enemy.combatant.hp / maxf(stats.max_hp, 1.0)) * 10.0 + distance * 0.05 + 0.1
	return distance + 0.1


## Direction d'une attaque : vers la cible s'il y en a une, sinon la visée, attirée
## vers un ennemi proche de l'axe.
func _attack_aim() -> Vector3:
	if target != null and is_instance_valid(target) and not target.dead:
		var to_target := target.global_position - global_position
		to_target.y = 0.0
		if to_target.length() > 0.05:
			return to_target.normalized()
	var wanted := aim_direction()
	var assist := kit.assist() if mouse_aim else PAD_ASSIST
	if not mouse_aim and kit.ranged():
		assist = Vector2(45.0, 14.0)
	var best: Actor = null
	var best_score := INF
	for enemy in hostiles():
		var to := enemy.global_position - global_position
		to.y = 0.0
		var distance := to.length()
		if distance > assist.y or distance < 0.01:
			continue
		var angle := rad_to_deg(wanted.angle_to(to))
		if angle > assist.x:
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


## Point d'impact d'un sort lancé au curseur, dans la limite de sa portée.
func _cursor_target(spec: AttackSpec, direction: Vector3) -> Vector3:
	var p := spec.presentation
	if p.get("target", "") != "cursor":
		return Vector3.INF
	var reach := float(p.get("max_distance", 8.0))
	if target != null and is_instance_valid(target) and not target.dead and target.global_position.distance_to(global_position) <= reach + 1.0:
		return target.global_position
	if mouse_aim:
		var to := aim_point - global_position
		to.y = 0.0
		return global_position + to.limit_length(reach)
	var best: Actor = null
	for enemy in hostiles():
		var distance := enemy.global_position.distance_to(global_position)
		if distance <= reach and (best == null or distance < best.global_position.distance_to(global_position)):
			best = enemy
	if best != null:
		return best.global_position
	return global_position + direction * minf(reach, 5.0)


# --- Mobilité -----------------------------------------------------------------

## Déplacement imposé : roulade, clignement, saut arrière.
## Options : invulnerable, hop (hauteur du bond), ghost (sprite caché),
## actions (on peut attaquer pendant), keep_facing, trail (couleur des images
## rémanentes), anim, constant (vitesse constante).
func dash(direction: Vector3, speed: float, duration: float, options: Dictionary = {}) -> void:
	runner.cancel()
	direction.y = 0.0
	_dash = options.duplicate()
	_dash["dir"] = direction.normalized()
	_dash["speed"] = speed
	_dash["left"] = duration
	_dash["total"] = duration
	invulnerable_left = maxf(invulnerable_left, float(options.get("invulnerable", 0.0)))
	if not options.get("keep_facing", false):
		face(direction)
	if options.get("ghost", false):
		sprite.visible = false
	if options.has("anim"):
		sprite.play(anim_for(String(options["anim"])), true)


func dashing() -> bool:
	return not _dash.is_empty()


func _dash_step(delta: float) -> Vector3:
	_dash["left"] = float(_dash["left"]) - delta
	var total := float(_dash["total"])
	var left := maxf(float(_dash["left"]), 0.0)
	var progress := 1.0 - left / total
	if _dash.has("trail"):
		_afterimage_timer -= delta
		if _afterimage_timer <= 0.0:
			_afterimage_timer = 0.045
			Afterimage.spawn(self, _dash["trail"])
	if _dash.has("hop"):
		sprite.position.y = sin(progress * PI) * float(_dash["hop"])
	var curve := 1.0 if _dash.get("constant", false) else 0.4 + 0.6 * left / total
	var velocity_now: Vector3 = _dash["dir"] * float(_dash["speed"]) * curve
	if left <= 0.0:
		_dash = {}
		sprite.visible = true
		sprite.position.y = 0.0
		kit.dash_ended()
	return velocity_now


# --- Élan ---------------------------------------------------------------------

func _arm_boost() -> void:
	var available := mini(App.session.boost.pips(), BoostGauge.MAX_SPEND)
	armed = 0 if armed >= available else armed + 1
	boost_armed.emit(armed)
	if armed > 0:
		Fx.burst(get_parent() as Node3D, global_position + Vector3.UP * 0.8, {"amount": 8 * armed, "lifetime": 0.4, "speed_min": 1.5, "speed_max": 3.0,
			"gravity": -2.0, "color": Color(1.8, 1.3, 0.5), "size": 0.06, "ring": 0.5})
		Sfx.play_at("boost", global_position)


func spend_boost() -> int:
	var spent := App.session.boost.spend(armed)
	armed = 0
	boost_armed.emit(0)
	return spent


# --- Coups --------------------------------------------------------------------

## Appelé par le directeur de combat quand un coup du héros a porté.
func on_landed(target: Actor, spec: AttackSpec, result: HitResult) -> void:
	if not result.healed:
		since_combat = 0.0
	kit.landed(target, spec, result)


func receive_hit(result: HitResult, from: Actor, spec: AttackSpec) -> void:
	super(result, from, spec)
	if result.healed or dead:
		return
	since_combat = 0.0
	kit.hurt(result)
	invulnerable_left = 0.7
	if kit.poised():
		return
	kit.release_all()
	runner.cancel()
	_stun_left = 0.22
	_set_drawn(true)
	sprite.play(anim_for("hurt"), true)


func _die() -> void:
	dead = true
	kit.release_all()
	defeated.emit()
