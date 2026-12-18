## Banc d'essai des effets : rejoue un effet devant le héros à intervalle fixe, pour
## comparer deux versions sur des captures prises au même instant.
##   --fx=slam --fx-every=1.5   (slam, hit_<type>, crit, weak, break, <élément>)
extends Node

var player_world: GameWorld
var effect: String = "slam"
var every: float = 1.5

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
