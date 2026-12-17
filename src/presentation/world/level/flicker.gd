## Lumière de feu : son intensité tremble doucement.
class_name Flicker
extends OmniLight3D

var _time: float = randf() * 10.0
var base_energy: float = -1.0


func _process(delta: float) -> void:
	_time += delta
	if base_energy < 0.0:
		base_energy = light_energy
	light_energy = base_energy * (0.86 + 0.1 * sin(_time * 7.3) + 0.06 * sin(_time * 17.1 + 1.3))
