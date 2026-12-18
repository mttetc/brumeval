## Banc d'essai des effets : rejoue un effet devant le héros à intervalle fixe, pour
## comparer deux versions sur des captures prises au même instant.
##   --fx=slam --fx-every=1.5   (slam, hit_<type>, crit, weak, break, <élément>)
##   --fx=shoot:hunt_shot_1 --fx-at=x,z   tire la vraie attaque du héros vers ce point
##   (flèche qui se plante, sort qui éclate sur le décor)
##   --fx=telegraph:golem_slam   zone d'alerte de cette attaque, sous le héros
extends Node

var player_world: GameWorld
var effect: String = "slam"
var every: float = 1.5
var aim_at := Vector2.INF

var _clock: float = 1.0


func _process(delta: float) -> void:
	_clock -= delta
	if _clock > 0.0 or player_world == null or player_world.player == null:
		return
	_clock = every
	var at := player_world.player.global_position + Vector3(3.2, 0.0, -0.6)
	if player_world.level.terrain != null:
		at = player_world.level.terrain.on_ground(at)
	var head := at + Vector3.UP * 0.8
	if effect.begins_with("telegraph:"):
		var hero_actor := player_world.player
		var zone: Telegraph = Telegraph.spawn(hero_actor, App.catalog.get_attack(effect.trim_prefix("telegraph:")), hero_actor.facing, every * 0.8)
		if zone != null:
			zone.get_tree().create_timer(every * 0.8).timeout.connect(zone.queue_free)
		return
	if effect.begins_with("shoot:"):
		var hero := player_world.player
		var toward := Vector3(aim_at.x, hero.global_position.y, aim_at.y) if aim_at != Vector2.INF else hero.global_position + hero.facing
		var direction := toward - hero.global_position
		direction.y = 0.0
		hero.face(direction.normalized())
		CombatDirector.instance.fire(hero, App.catalog.get_attack(effect.trim_prefix("shoot:")), 0, direction.normalized())
		return
	match effect:
		"slam":
			Fx.ground_slam(player_world, at, 3.0)
			player_world.rig.shake(0.8)
		"crit":
			Fx.impact(player_world, head, Fx.color_for("sword"), 1.8)
		"break":
			Fx.impact(player_world, head, Fx.color_for("sword"), 1.0)
		_:
			if effect.begins_with("hit_"):
				var family := effect.trim_prefix("hit_")
				Fx.impact(player_world, head, Fx.color_for(family), 1.0, family)
			else:
				Fx.element(player_world, head, effect, 0.8)
	Sfx.play_at(effect if Sfx.has(effect) else "hit", at)
