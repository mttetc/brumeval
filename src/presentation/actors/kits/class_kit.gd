## Ce qui rend une classe unique : son geste lourd, sa mobilité, la façon dont
## sa ressource se remplit et ses mécaniques cachées. Le kit de base donne une
## attaque lourde classique et une roulade ; chaque classe le spécialise.
class_name ClassKit
extends RefCounted

const ROLL_SPEED := 13.5
const ROLL_TIME := 0.24
const ROLL_COOLDOWN := 0.35
## Aide à la visée à la souris : angle (degrés) et portée (mètres).
const MELEE_ASSIST := Vector2(30.0, 3.5)
const RANGED_ASSIST := Vector2(8.0, 14.0)

var player: Player
var mobility_cooldown: float = 0.0
## Durée de la dernière recharge de mobilité, pour l'affichage.
var mobility_cooldown_total: float = 0.0


static func create(signature: String) -> ClassKit:
	match signature:
		"charge":
			return BladeKit.new()
		"resonance":
			return ArcanistKit.new()
		"draw":
			return HunterKit.new()
		"seals":
			return ClericKit.new()
	return ClassKit.new()


func attach(hero_player: Player) -> void:
	player = hero_player


## Libère ce que le kit a créé dans la scène.
func detach() -> void:
	pass


func tick(delta: float) -> void:
	mobility_cooldown = maxf(mobility_cooldown - delta, 0.0)


func start_mobility_cooldown(seconds: float) -> void:
	mobility_cooldown = seconds
	mobility_cooldown_total = seconds


# --- Posture -----------------------------------------------------------------

## Vrai quand le kit tient le héros dans une posture (charge, arc bandé, garde).
func holding() -> bool:
	return false


## Vrai si le coup chargé se tient (charge, arc bandé) plutôt que de partir d'un coup.
func charges() -> bool:
	return false


## Vrai si la charge commence dès l'appui sur l'attaque (l'arc : un appui bref décoche
## un tir vif au relâchement, un appui long bande l'arc).
func charge_on_press() -> bool:
	return false


## Vitesse de marche pendant la posture.
func move_factor() -> float:
	return 1.0


## Vrai quand un coup reçu ne fait pas vaciller le héros (garde).
func poised() -> bool:
	return false


## Abandonne la posture sans rien déclencher (dialogue, coup reçu, mort).
func release_all() -> void:
	pass


func ranged() -> bool:
	return false


func assist() -> Vector2:
	return RANGED_ASSIST if ranged() else MELEE_ASSIST


# --- Entrées -----------------------------------------------------------------

func heavy_input(pressed: bool, _held: bool, _released: bool) -> void:
	if pressed:
		player.queue_action("heavy")


func mobility_input(pressed: bool, _held: bool, _released: bool) -> void:
	if pressed:
		roll()


## Roulade : courte, invulnérable, annule une frappe déjà partie.
func roll() -> void:
	if mobility_cooldown > 0.0 or player.dashing():
		return
	if player.runner.phase == AttackRunner.Phase.WINDUP:
		return
	var direction := player.aim_direction() if not player.moving else Vector3.ZERO
	if player.moving:
		var stick := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		direction = Vector3(stick.x, 0.0, stick.y)
	player.dash(direction if direction.length() > 0.1 else player.facing, ROLL_SPEED, ROLL_TIME,
		{"invulnerable": ROLL_TIME + 0.06, "trail": Color(0.55, 0.8, 1.0), "anim": "dash"})
	start_mobility_cooldown(ROLL_TIME + ROLL_COOLDOWN)
	Fx.dust(player.get_parent() as Node3D, player.global_position, 8)
	Sfx.play_at("dodge", player.global_position)


func dash_ended() -> void:
	pass


# --- Attaques ----------------------------------------------------------------

## Transforme une attaque au moment de la lancer.
func transform(_action: String, spec: AttackSpec) -> AttackSpec:
	return spec


func started(_action: String, _spec: AttackSpec) -> void:
	pass


## Coup du héros sur le point de toucher : remplit `mods`, renvoie les mots à
## afficher au-dessus de la cible (mécaniques cachées révélées).
func outgoing(_target: Actor, _spec: AttackSpec, _mods: HitModifiers) -> Array[String]:
	return []


## Coup reçu par le héros sur le point de toucher. Vrai s'il est annulé (parade).
func incoming(_attacker: Actor, _spec: AttackSpec, _mods: HitModifiers) -> bool:
	return false


## Coup du héros qui a porté : gains de ressource, effets différés.
func landed(_target: Actor, spec: AttackSpec, result: HitResult) -> void:
	_hit_gains(spec, result, 1.0)


func hurt(_result: HitResult) -> void:
	player.gain("hurt")


func _hit_gains(spec: AttackSpec, result: HitResult, factor: float) -> void:
	if result.healed:
		return
	player.gain("hit", factor)
	if spec.kind == AttackSpec.Kind.LIGHT:
		player.gain("hit_light", factor)
	if result.just_broke:
		player.gain("break", factor)


## Ce que l'interface affiche en plus pour la classe (runes, crans...).
func indicators() -> Dictionary:
	return {}


# --- Outils ------------------------------------------------------------------

func world() -> Node3D:
	return player.get_parent() as Node3D


func tag(target: Node3D, text: String, style: int = Fx.CRIT, height: float = 2.1) -> void:
	Fx.tag(world(), target.global_position + Vector3.UP * height, text, style)


static func enemy_id(target: Actor) -> int:
	return target.get_instance_id()
