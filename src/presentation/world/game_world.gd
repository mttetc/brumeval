## Une partie en cours dans un lieu : lumière, caméra, combat, héros, interface.
## Le lieu lui-même (village, forêt, intérieur) est construit par un `level`.
class_name GameWorld
extends Node3D

var atmosphere := Atmosphere.new()
var rig := CameraRig.new()
var director := CombatDirector.new()
var hud := Hud.new()
var player: Player
var level: Node3D


func _init(level_node: Node3D) -> void:
	level = level_node


func _ready() -> void:
	add_child(atmosphere)
	add_child(director)
	add_child(level)
	add_child(rig)
	director.camera_rig = rig

	var hero := App.session.hero
	var palette := HeroLook.palette(hero)
	player = Player.new()
	player.setup(hero, palette, CameraRig.PITCH)
	add_child(player)
	player.global_position = level.get("spawn_point") if level.get("spawn_point") != null else Vector3.ZERO
	rig.target = player
	if level.get("camera_bounds") != null:
		rig.bounds = level.get("camera_bounds")
	rig.snap()

	add_child(hud)
	hud.bind(player, rig.camera)
	director.enemy_defeated.connect(_on_enemy_defeated)
	player.defeated.connect(_on_player_defeated)


func _process(delta: float) -> void:
	App.session.clock.advance(delta)
	atmosphere.update(App.session.clock.hour())


func _on_enemy_defeated(enemy: Actor) -> void:
	var definition := (enemy as Enemy).definition
	var gained := App.heroes.grant_experience(App.session.hero, definition.experience)
	if gained > 0:
		player.reload_moveset()
		player.combatant.hp = player.combatant.stats.max_hp
		hud.toast("Niveau %d !  +%d point de talent" % [App.session.hero.level, gained])
		Fx.element(director, player.global_position, "light", 1.4)
		Sfx.play_ui("level_up")


func _on_player_defeated() -> void:
	hud.toast("Vous vous relevez…", Color(0.9, 0.6, 0.55))
	await get_tree().create_timer(1.2).timeout
	player.dead = false
	player.combatant.hp = player.combatant.stats.max_hp
	player.global_position = level.get("spawn_point")
	player.invulnerable_left = 2.0
	rig.snap()
