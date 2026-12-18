class_name GameWorld
extends Node3D

signal quit_to_title

const NPCS := ["aubin", "lise", "maelle", "pip", "gaspard"]
const TALK_REACH := 1.8

var atmosphere := Atmosphere.new()
var rig := CameraRig.new()
var director := CombatDirector.new()
var npcs := NpcDirector.new()
var hud := Hud.new()
var dialogue := DialogueBox.new()
var menu := PauseMenu.new()
var weather := Weather.new()
var canopy := Canopy.new()
var ambience := Ambience.new()
var ears := AudioListener3D.new()
var player: Player
var level: Level

var _fade := ColorRect.new()
var _traveling: bool = false
var _talking_to: Npc
var _zone: String = ""
var _post: ShaderMaterial


func _ready() -> void:
	add_child(atmosphere)
	add_child(director)
	add_child(rig)
	add_child(npcs)
	add_child(weather)
	add_child(canopy)
	add_child(ambience)
	add_child(ears)
	ears.make_current()
	director.camera_rig = rig
	npcs.setup(NPCS, CameraRig.PITCH)

	var hero := App.session.hero
	player = Player.new()
	player.setup(hero, HeroLook.palette(hero), CameraRig.PITCH)
	add_child(player)
	rig.target = player
	weather.target = player

	add_child(hud)
	add_child(dialogue)
	add_child(menu)
	menu.hero_changed.connect(func() -> void:
		player.refresh_equipment()
		hud.refresh_skills()
	)
	menu.save_requested.connect(func() -> void:
		App.session.place = level.id if level.kind == "outdoor" else "brumeval"
		App.saves.save(0, App.session)
	)
	menu.quit_to_title.connect(func() -> void: quit_to_title.emit())
	hud.bind(player, rig.camera)
	hud.dock.page_requested.connect(func(page: String) -> void:
		if not dialogue.open and not _traveling:
			open_menu(menu.index_of(page)))
	dialogue.closed.connect(_end_talk)
	director.enemy_defeated.connect(_on_enemy_defeated)
	player.defeated.connect(_on_player_defeated)

	var post := CanvasLayer.new()
	post.layer = 1
	var grade := ColorRect.new()
	grade.set_anchors_preset(Control.PRESET_FULL_RECT)
	grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post = ShaderMaterial.new()
	_post.shader = preload("res://src/presentation/world/post_fx.gdshader")
	grade.material = _post
	post.add_child(grade)
	add_child(post)

	var layer := CanvasLayer.new()
	layer.layer = 20
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.color = Color(0.02, 0.02, 0.04, 1.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)
	add_child(layer)


func start(level_id: String) -> void:
	_load(level_id, "")
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 0.0, 0.8)


func _load(level_id: String, coming_from: String) -> void:
	if level != null:
		level.queue_free()
	level = LevelFactory.build(level_id, CameraRig.PITCH)
	add_child(level)
	level.travel_requested.connect(_travel)
	player.global_position = level.exits.get(coming_from, level.spawn_point)
	player.velocity = Vector3.ZERO
	if coming_from != "" and level.kind == "outdoor":
		player.face(Vector3.BACK)
	elif coming_from != "":
		player.face(Vector3.FORWARD)
	rig.bounds = level.camera_bounds
	rig.set_distance(level.camera_distance)
	rig.snap()
	atmosphere.interior = level.kind == "interior"
	SeasonMap.apply(level)
	atmosphere.grade = ZoneGrade.named(_grade_id(level.zone_at(player.global_position)))
	level.bake_navigation()
	npcs.enter(level)
	ambience.enter(level)
	_zone = ""
	if level.kind == "interior":
		hud.banner(level.title)
		Music.play(level.music)


func _travel(destination: String) -> void:
	if _traveling or player.dead:
		return
	_traveling = true
	player.input_enabled = false
	Sfx.play_ui("door")
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, 0.25)
	await tween.finished
	_load(destination, level.id)
	await get_tree().process_frame
	tween = create_tween()
	tween.tween_property(_fade, "color:a", 0.0, 0.35)
	await tween.finished
	player.input_enabled = true
	_traveling = false


func _grade_id(zone: Dictionary) -> String:
	return String(zone.get("grade", level.grade if not level.grade.is_empty() else ZoneGrade.default_id()))


func _process(delta: float) -> void:
	App.session.clock.advance(delta)
	atmosphere.overcast = weather.raining
	if level != null:
		atmosphere.grade.approach(ZoneGrade.named(_grade_id(level.zone_at(player.global_position))), 1.0 - exp(-delta * ZoneGrade.fade_rate()))
		atmosphere.grade.apply_post(_post)
	atmosphere.update(App.session.clock.hour())
	RenderingServer.global_shader_parameter_set("player_position", player.global_position)
	if level == null:
		return
	level.apply_night(atmosphere.night_factor)
	var here := level.zone_at(player.global_position)
	weather.update(App.session.clock.hour(), App.session.clock.day, String(here.get("music", level.music)), atmosphere.night_factor, level.kind == "interior")
	canopy.update(player.global_position, 0.0 if level.kind == "interior" else float(here.get("canopy", 0.15)), delta)
	ears.global_transform = Transform3D(rig.camera.global_basis, player.global_position + Vector3.UP * 1.5)
	ambience.update(player.global_position, App.session.clock.hour(), atmosphere.night_factor,
		clampf(float(here.get("canopy", 0.15)) / 0.5, 0.0, 1.0), weather.raining, level.kind == "interior", delta)
	if level.kind == "outdoor":
		var zone := here
		var name := String(zone.get("name", ""))
		if name != _zone and not name.is_empty():
			if not _zone.is_empty():
				hud.banner(name)
			_zone = name
		Music.play("boss" if _boss_engaged() else String(zone.get("music", level.music)))
	_update_talk()
	if not dialogue.open and not _traveling:
		if Input.is_action_just_pressed("menu"):
			open_menu()
		for entry: Dictionary in InputSetup.dock():
			var action := String(entry["action"])
			if not action.is_empty() and action != "menu" and Input.is_action_just_pressed(action):
				open_menu(menu.index_of(String(entry["page"])))


func _boss_engaged() -> bool:
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy.definition.boss and enemy.engaged and not enemy.dead:
			return true
	return false


func open_menu(page: int = 0) -> void:
	menu.open(App.session.hero, page)


func _update_talk() -> void:
	if dialogue.open:
		if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("attack"):
			dialogue.advance()
		return
	var npc := npcs.nearest(player.global_position, TALK_REACH)
	hud.prompt("E  ·  Parler à %s" % String(npc.data["name"]).split(" ")[0] if npc != null else "")
	if npc != null and player.input_enabled and Input.is_action_just_pressed("interact"):
		_talking_to = npc
		npc.talking = true
		npc.face_towards(player.global_position)
		player.face(npc.global_position - player.global_position)
		player.input_enabled = false
		hud.prompt("")
		dialogue.show_line(npc.data["name"], npc.next_line(npcs.activity_of(npc.id)))


func _end_talk() -> void:
	if is_instance_valid(_talking_to):
		_talking_to.talking = false
	_talking_to = null
	await get_tree().process_frame
	player.input_enabled = true


static var loot_bonus: float = 1.0


func _on_enemy_defeated(enemy: Actor) -> void:
	var definition := (enemy as Enemy).definition
	var item := App.heroes.roll_loot(App.session.hero, definition, loot_bonus)
	if item != null:
		var away := enemy.global_position - player.global_position
		away.y = 0.0
		drop_item(item, enemy.global_position, away)
	var gained := App.heroes.grant_experience(App.session.hero, definition.experience)
	if gained > 0:
		player.reload_moveset()
		player.combatant.hp = player.combatant.stats.max_hp
		hud.toast("Niveau %d !  +%d points de sphérier" % [App.session.hero.level, gained * App.catalog.get_sphere_grid().points_per_level])
		Fx.element(director, player.global_position, "light", 1.4)
		Sfx.play_ui("level_up")


func drop_item(item: Item, origin: Vector3, away: Vector3) -> LootDrop:
	var land := origin + (away.normalized() if away.length() > 0.1 else Vector3.FORWARD) * 0.9
	if level.terrain != null:
		land = level.terrain.on_ground(land)
	var drop := LootDrop.spawn(level, origin + Vector3.UP * 0.6, land, item, CameraRig.PITCH)
	drop.picked.connect(_on_item_picked)
	return drop


func _on_item_picked(item: Item, equipped: bool) -> void:
	var tier := App.heroes.tier_of(item)
	if CombatDirector.log_hits:
		print("[butin] %s (%s, niv %d) %s" % [item.name, tier.id, item.level, "en main" if equipped else "ramassée"])
	hud.loot(item, tier, equipped)
	if equipped:
		hud.refresh_skills()


func _on_player_defeated() -> void:
	hud.toast("Vous vous relevez…", Color(0.9, 0.6, 0.55))
	await get_tree().create_timer(1.2).timeout
	player.dead = false
	player.combatant.hp = player.combatant.stats.max_hp
	player.global_position = level.spawn_point
	player.invulnerable_left = 2.0
	rig.snap()
