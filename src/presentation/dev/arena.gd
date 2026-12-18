## Arène de test : un sol, quelques rochers, des torches et des monstres.
## Sert à régler le rendu et le combat sans passer par le village.
extends Level


func _init() -> void:
	id = "arena"
	title = "Arène"
	spawn_point = Vector3(0, 0, 6)
	camera_bounds = Rect2(-30, -30, 60, 60)
	add_child(navigation)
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
	mesh.material_override = Textures.surface("grass")
	ground.add_child(mesh)
	navigation.add_child(ground)
	var props := PropField.new()
	navigation.add_child(props)
	var items := []
	# Une couronne d'arbres et de rochers au fond seulement : rien entre la caméra et le combat.
	for i in 14:
		var angle := i * 0.45
		if sin(angle) > 0.1:
			continue
		items.append(["rock_a" if i % 2 else "oak_a", cos(angle) * 13.0, sin(angle) * 11.0 - 6.0, i % 3 == 0])
	props.build(items, CameraRig.PITCH)
	var spawns := [["slime", Vector3(-3, 0, -2)], ["slime", Vector3(3, 0, -3)], ["wolf", Vector3(-6, 0, -7)], ["wisp", Vector3(5, 0, -8)], ["golem", Vector3(0, 0, -16)]]
	for entry in spawns:
		var enemy := Enemy.new()
		enemy.setup(App.catalog.get_enemy(entry[0]), CameraRig.PITCH)
		enemy.position = entry[1]
		add_child(enemy)
