## Construit un intérieur : plancher, murs du fond et des côtés, soubassement,
## poutres, tapis, meubles, feu de cheminée et chandelles. Le mur de devant
## est omis, comme une maison de poupée ; la pièce flotte dans le noir.
class_name InteriorBuilder
extends RefCounted

const WALL_HEIGHT := 3.6


static func build(plan: Dictionary, camera_pitch: float) -> Level:
	var level := Level.new()
	level.id = plan["id"]
	level.title = plan.get("name", "")
	level.kind = "interior"
	var floor_name := String(plan.get("floor", ""))
	level.floor_kind = "stone" if floor_name.contains("stone") or floor_name.contains("cobble") else "wood"
	level.music = plan.get("music", "")
	level.camera_distance = 13.0
	var w := float(plan["size"][0])
	var d := float(plan["size"][1])
	level.camera_bounds = Rect2(-w * 0.25, -d * 0.25, w * 0.5, d * 0.5)
	var world := level.navigation
	level.add_child(world)

	var floor_material := Textures.surface(plan["floor"])
	var wall := Textures.surface(plan["wall"])
	var trim := Textures.surface(plan.get("trim", "timber"))
	var wainscot := Textures.surface(plan.get("wainscot", "planks"))
	BuildingBuilder.box(world, Vector3(w, 0.4, d), Vector3(0, -0.2, 0), floor_material)
	BuildingBuilder.box(world, Vector3(w + 0.8, WALL_HEIGHT, 0.4), Vector3(0, WALL_HEIGHT * 0.5, -d * 0.5 - 0.2), wall)
	BuildingBuilder.box(world, Vector3(w, 1.0, 0.1), Vector3(0, 0.5, -d * 0.5 + 0.05), wainscot)
	BuildingBuilder.beam(world, Vector3(-w * 0.5, WALL_HEIGHT - 0.15, -d * 0.5 + 0.1), Vector3(w * 0.5, WALL_HEIGHT - 0.15, -d * 0.5 + 0.1), trim, 0.24)
	for x in [-w * 0.5 - 0.2, w * 0.5 + 0.2]:
		BuildingBuilder.box(world, Vector3(0.4, WALL_HEIGHT, d), Vector3(x, WALL_HEIGHT * 0.5, 0), wall)
		BuildingBuilder.box(world, Vector3(0.1, 1.0, d), Vector3(x - signf(x) * 0.25, 0.5, 0), wainscot)
	for i in range(1, int(w / 3.0) + 1):
		var x := -w * 0.5 + i * w / (int(w / 3.0) + 1)
		BuildingBuilder.beam(world, Vector3(x, 0, -d * 0.5 + 0.1), Vector3(x, WALL_HEIGHT, -d * 0.5 + 0.1), trim, 0.22)

	var exit_x := float(plan["exit"]["x"])
	for side in [-1.0, 1.0]:
		var from: float = exit_x + side * 1.0
		var to: float = w * 0.5 * side
		var length := absf(to - from)
		BuildingBuilder.box(world, Vector3(length, 0.6, 0.3), Vector3((from + to) * 0.5, 0.3, d * 0.5 + 0.15), wainscot)
	var mat := Textures.decal("rug")
	for rug: Array in plan.get("rugs", []):
		var quad := PlaneMesh.new()
		quad.size = Vector2(rug[2], rug[3])
		var instance := MeshInstance3D.new()
		instance.mesh = quad
		instance.material_override = mat
		instance.position = Vector3(rug[0], 0.01, rug[1])
		world.add_child(instance)
	var glass := Textures.decal("window", "window_glow")
	level.window_material = glass
	for x in plan.get("windows", []):
		var pane := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(1.0, 1.1)
		pane.mesh = quad
		pane.material_override = glass
		pane.position = Vector3(x, 2.0, -d * 0.5 + 0.02)
		world.add_child(pane)

	var props := PropField.new()
	world.add_child(props)
	var items: Array = []
	for item: Array in plan.get("props", []):
		items.append([item[0], item[1], item[2], false])
	props.build(items, camera_pitch, false)
	for light: Array in plan.get("lights", []):
		var lamp := Flicker.new() if light[3] == "fire" else OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.62, 0.3) if light[3] == "fire" else Color(1.0, 0.8, 0.55)
		lamp.omni_range = 7.0 if light[3] == "fire" else 4.5
		lamp.shadow_enabled = light[3] == "fire"
		lamp.position = Vector3(light[0], light[1], light[2])
		world.add_child(lamp)
		level.add_lamp(lamp, 2.2 if light[3] == "fire" else 1.2)

	var body := StaticBody3D.new()
	world.add_child(body)
	for wall_box in [[Vector3(0, -0.5, 0), Vector3(w + 2, 1, d + 2)], [Vector3(0, 1.5, -d * 0.5 - 0.2), Vector3(w, 3, 0.4)], [Vector3(-w * 0.5 - 0.2, 1.5, 0), Vector3(0.4, 3, d)],
			[Vector3(w * 0.5 + 0.2, 1.5, 0), Vector3(0.4, 3, d)], [Vector3(0, 1.5, d * 0.5 + 0.2), Vector3(w, 3, 0.4)]]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = wall_box[1]
		shape.shape = box
		shape.position = wall_box[0]
		shape.set_meta("material", level.floor_kind if wall_box[0].y < 0.0 else ("stone" if String(plan["wall"]).contains("stone") else "wood"))
		body.add_child(shape)

	var to := String(plan["exit"]["to"])
	var trigger := DoorTrigger.new()
	trigger.destination = to
	trigger.size = Vector3(1.8, 2.0, 0.5)
	trigger.position = Vector3(exit_x, 1.0, d * 0.5 - 0.1)
	world.add_child(trigger)
	trigger.entered.connect(level.request_travel)
	level.exits[to] = Vector3(exit_x, 0, d * 0.5 - 1.2)
	level.spawn_point = level.exits[to]
	for name: String in plan.get("spots", {}):
		var at: Array = plan["spots"][name]
		level.spots[name] = Vector3(at[0], 0.0, at[1])
	return level
