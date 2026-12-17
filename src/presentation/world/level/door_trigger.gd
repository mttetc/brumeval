## Zone devant une porte : le héros qui y entre change de lieu.
class_name DoorTrigger
extends Area3D

signal entered(destination: String)

var destination: String
var size := Vector3(1.4, 2.0, 0.6)


func _ready() -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	add_child(shape)
	body_entered.connect(func(body: Node3D) -> void:
		if body is Player:
			entered.emit(destination)
	)
