## Arcaniste : le Mana, la Résonance et le clignement. Combat à distance.
## Signature : chaque sort d'élément allume une rune ; trois runes différentes
## changent l'onde arcanique en Cataclysme.
## Cachées : les réactions élémentaires (Vapeur, Embrasement, Conduction, Blizzard).
class_name ArcanistKit
extends ClassKit

const BLINK_DISTANCE := 4.0
const BLINK_TIME := 0.08
const BLINK_COOLDOWN := 0.9
const RESONANCE := 3
const CATACLYSM := {"aoe": 5.1, "windup": 0.6, "cataclysm": true, "shake": 1.0, "hitstop": 0.16}
const REACTION_NAMES := {
	ElementalReaction.STEAM: "VAPEUR",
	ElementalReaction.WILDFIRE: "EMBRASEMENT",
	ElementalReaction.CONDUCTION: "CONDUCTION",
	ElementalReaction.BLIZZARD: "BLIZZARD",
}

## Runes allumées, dans l'ordre.
var runes: Array[String] = []
var _rune_sprites: Dictionary[String, Sprite3D] = {}
var _orbit: Node3D
## Trace élémentaire par ennemi : [élément, instant].
var _marks: Dictionary[int, Array] = {}
var _pending: Dictionary[int, String] = {}
var _clock: float = 0.0
var _announced: bool = false


func ranged() -> bool:
	return true


func attach(hero_player: Player) -> void:
	super(hero_player)
	_orbit = Node3D.new()
	player.add_child(_orbit)
	_orbit.position.y = 1.0


func detach() -> void:
	if is_instance_valid(_orbit):
		_orbit.queue_free()


func tick(delta: float) -> void:
	super(delta)
	_clock += delta
	_orbit.rotate_y(delta * (2.0 if runes.size() < RESONANCE else 4.5))
	var full := runes.size() >= RESONANCE
	for element in _rune_sprites:
		var sprite := _rune_sprites[element]
		var glow := 1.0 + (0.6 + 0.4 * sin(_clock * 9.0) if full else 0.0)
		sprite.modulate = Fx.color_for(element) * glow
	for id in _marks.keys():
		if _clock - float(_marks[id][1]) > ElementalReaction.MEMORY:
			_marks.erase(id)


# --- Clignement --------------------------------------------------------------

func mobility_input(pressed: bool, _held: bool, _released: bool) -> void:
	if not pressed or mobility_cooldown > 0.0 or player.dashing():
		return
	if player.runner.phase == AttackRunner.Phase.WINDUP:
		return
	var direction := player.aim_direction()
	if not player.mouse_aim and player.moving:
		var stick := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		direction = Vector3(stick.x, 0.0, stick.y).normalized()
	Afterimage.spawn(player, Color(0.75, 0.55, 1.0), 0.55)
	_sparkle(player.global_position)
	player.dash(direction, BLINK_DISTANCE / BLINK_TIME, BLINK_TIME, {"invulnerable": 0.22, "ghost": true, "constant": true})
	start_mobility_cooldown(BLINK_TIME + BLINK_COOLDOWN)
	Sfx.play_at("blink", player.global_position)


func dash_ended() -> void:
	_sparkle(player.global_position)
	Fx.ring(world(), player.global_position, 1.1, Color(1.4, 0.9, 2.4), 0.3, 0.2)


func _sparkle(at: Vector3) -> void:
	Fx.burst(world(), at + Vector3.UP * 0.7, {"amount": 16, "lifetime": 0.45, "speed_min": 1.0, "speed_max": 3.2, "gravity": -1.0,
		"color": Color(1.5, 1.0, 2.6), "size": 0.06, "sphere": 0.35, "damping": 3.0})
	Fx.light(world(), at + Vector3.UP, Color(0.7, 0.5, 1.0), 2.5, 4.0, 0.25)


# --- Résonance ---------------------------------------------------------------

func transform(action: String, spec: AttackSpec) -> AttackSpec:
	if action == "heavy" and runes.size() >= RESONANCE:
		return spec.empowered(1.6, 1, CATACLYSM)
	return spec


func started(action: String, spec: AttackSpec) -> void:
	if spec.presentation.get("cataclysm", false):
		_unleash(spec)
		return
	if action.begins_with("skill") and ElementalReaction.is_reactive(spec.damage_type) and spec.damage_type not in runes:
		runes.append(spec.damage_type)
		var sprite := Fx.glyph_sprite("rune", Fx.color_for(spec.damage_type), 0.26)
		_orbit.add_child(sprite)
		_rune_sprites[spec.damage_type] = sprite
		_place_runes()
		Sfx.play_at("rune", player.global_position, -4.0)
		if runes.size() >= RESONANCE and not _announced:
			_announced = true
			tag(player, "RÉSONANCE", Fx.WEAK, 2.0)
			Fx.ring(world(), player.global_position, 1.4, Color(1.6, 1.2, 2.4), 0.5, 0.2)


func _place_runes() -> void:
	var count := runes.size()
	for i in count:
		var angle := TAU * i / count
		_rune_sprites[runes[i]].position = Vector3(cos(angle), 0.0, sin(angle)) * 0.75


## Cataclysme : l'onde de foudre de l'attaque lourde, suivie des autres runes.
func _unleash(spec: AttackSpec) -> void:
	var lit := runes.duplicate()
	for element in _rune_sprites:
		_rune_sprites[element].queue_free()
	_rune_sprites.clear()
	runes.clear()
	_announced = false
	var delay := float(spec.presentation.get("windup", 0.6)) + 0.1
	var tree := player.get_tree()
	var i := 0
	for element: String in lit:
		if element == spec.damage_type:
			continue
		var follow := App.catalog.get_attack("arc_cata_" + element)
		var at_time := delay + 0.14 * i
		i += 1
		tree.create_timer(at_time).timeout.connect(func() -> void:
			if is_instance_valid(player) and not player.dead and CombatDirector.instance != null:
				CombatDirector.instance.area_strike(player, follow, 0, player.global_position, float(follow.presentation["aoe"]), 1)
		)


# --- Réactions élémentaires --------------------------------------------------

func outgoing(target: Actor, spec: AttackSpec, mods: HitModifiers) -> Array[String]:
	var tags: Array[String] = []
	if target == player or not ElementalReaction.is_reactive(spec.damage_type):
		return tags
	var id := enemy_id(target)
	var reaction := ElementalReaction.NONE
	if _marks.has(id):
		reaction = ElementalReaction.between(String(_marks[id][0]), spec.damage_type)
	if reaction == ElementalReaction.NONE:
		_marks[id] = [spec.damage_type, _clock]
		return tags
	_marks.erase(id)
	tags.append(REACTION_NAMES[reaction])
	if reaction == ElementalReaction.STEAM:
		mods.power *= ElementalReaction.STEAM_POWER
		Fx.burst(world(), target.global_position + Vector3.UP * 0.6, {"amount": 22, "lifetime": 1.0, "speed_min": 0.6, "speed_max": 1.8,
			"gravity": -1.6, "color": Color(1.2, 1.25, 1.3, 0.6), "size": 0.22, "soft": true, "sphere": 0.4, "damping": 1.0})
	else:
		_pending[id] = reaction
	return tags


func landed(target: Actor, spec: AttackSpec, result: HitResult) -> void:
	_hit_gains(spec, result, 1.0)
	var id := enemy_id(target)
	if not _pending.has(id):
		return
	var reaction: String = _pending[id]
	_pending.erase(id)
	match reaction:
		ElementalReaction.WILDFIRE:
			_spread(target, "react_wildfire", ElementalReaction.WILDFIRE_RADIUS, 99)
		ElementalReaction.CONDUCTION:
			_spread(target, "react_conduction", ElementalReaction.CONDUCTION_RANGE, ElementalReaction.CONDUCTION_JUMPS)
		ElementalReaction.BLIZZARD:
			var enemy := target as Enemy
			if enemy != null and not enemy.dead:
				enemy.stun(ElementalReaction.BLIZZARD_FREEZE)
				enemy.flash(ElementalReaction.BLIZZARD_FREEZE, Color(0.6, 0.85, 1.0), 0.6)
				Fx.element(world(), enemy.global_position + Vector3.UP * 0.5, "ice", 1.4)


## Propage une réaction aux ennemis voisins (au plus `count`), un par un.
func _spread(origin: Actor, attack_id: String, radius: float, count: int) -> void:
	var spec := App.catalog.get_attack(attack_id)
	var from := origin.global_position + Vector3.UP * 0.7
	var others: Array[Actor] = []
	for enemy in player.hostiles():
		if enemy != origin and enemy.global_position.distance_to(origin.global_position) <= radius + enemy.radius:
			others.append(enemy)
	others.sort_custom(func(a: Actor, b: Actor) -> bool:
		return a.global_position.distance_to(origin.global_position) < b.global_position.distance_to(origin.global_position))
	var tree := player.get_tree()
	for i in mini(count, others.size()):
		var victim := others[i]
		tree.create_timer(0.07 * (i + 1)).timeout.connect(func() -> void:
			if not is_instance_valid(victim) or victim.dead or not is_instance_valid(player) or CombatDirector.instance == null:
				return
			var to := victim.global_position + Vector3.UP * 0.7
			if spec.damage_type == "lightning":
				Bolt.arc(world(), from, to, Fx.color_for("lightning"))
			else:
				Fx.burst(world(), from, {"amount": 10, "lifetime": 0.3, "direction": (to - from).normalized(), "spread": 12.0,
					"speed_min": 6.0, "speed_max": 9.0, "gravity": 0.0, "color": Fx.color_for("fire"), "size": 0.09})
			CombatDirector.instance.resolve(player, victim, spec, 0, to)
		)


func indicators() -> Dictionary:
	return {"runes": runes.duplicate()}
