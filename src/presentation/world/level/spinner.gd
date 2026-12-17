## Fait tourner son nœud sur lui-même (roue du moulin, girouette).
class_name Spinner
extends Node3D

@export var axis := Vector3.RIGHT
@export var speed: float = 0.6


func _process(delta: float) -> void:
	rotate_object_local(axis, speed * delta)
