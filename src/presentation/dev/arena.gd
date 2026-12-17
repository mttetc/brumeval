## Arène de test : un sol, quelques rochers, des torches et des monstres.
## Sert à régler le rendu et le combat sans passer par le village.
extends Node3D

var spawn_point := Vector3(0, 0, 6)
var camera_bounds := Rect2(-30, -30, 60, 60)


func _ready() -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position.y = -0.5
	ground.add_child(shape)
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	mesh.mesh = plane
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.34, 0.5, 0.27)
	material.roughness = 1.0
	mesh.material_override = material
	ground.add_child(mesh)
	add_child(ground)

	for i in 8:
		var rock := MeshInstance3D.new()
		var rock_mesh := BoxMesh.new()
		rock_mesh.size = Vector3(1.2, 0.9 + randf(), 1.0)
		rock.mesh = rock_mesh
		var rock_mat := StandardMaterial3D.new()
		rock_mat.albedo_color = Color(0.55, 0.53, 0.5)
		rock.material_override = rock_mat
		add_child(rock)
		rock.position = Vector3(cos(i * 0.8 + 0.4) * 11.0, 0.45, sin(i * 0.8 + 0.4) * 9.0 - 4.0)
	for x in [-4.0, 4.0]:
		var torch := OmniLight3D.new()
		torch.light_color = Color(1.0, 0.6, 0.3)
		torch.light_energy = 2.0
		torch.omni_range = 6.0
		torch.shadow_enabled = true
		torch.position = Vector3(x, 1.6, 0.0)
		add_child(torch)

	var spawns := [["slime", Vector3(-3, 0, -2)], ["slime", Vector3(3, 0, -3)], ["wolf", Vector3(-6, 0, -7)], ["wisp", Vector3(5, 0, -8)], ["golem", Vector3(0, 0, -16)]]
	for entry in spawns:
		var enemy := Enemy.new()
		enemy.setup(App.catalog.get_enemy(entry[0]), CameraRig.PITCH)
		add_child(enemy)
		enemy.global_position = entry[1]
