extends Node

var _args := {}
var _screen: Node


func _ready() -> void:
	Cursors.use("pointer")
	SeasonMap.clear()
	InputSetup.install()
	Music.install_buses()
	add_child(Music.new())
	get_tree().root.theme = UiTheme.get_theme()
	for raw in OS.get_cmdline_user_args():
		var parts := raw.trim_prefix("--").split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else "true"
	if _args.has("hour"):
		App.session.clock.minute = float(_args["hour"]) * 60.0
	if _args.has("rain"):
		Weather.force_rain = float(_args["rain"])
	match String(_args.get("screen", "")):
		"creator":
			_show_creator()
		"pause":
			_start_dev_game()
			await get_tree().create_timer(2.0).timeout
			(_screen as GameWorld).open_menu(int(_args.get("page", "0")))
		_:
			if _args.has("play") or _args.has("map") or _args.has("at"):
				_start_dev_game()
			else:
				_show_title()
	if _args.has("capture"):
		_capture(String(_args["capture"]), float(_args.get("capture-delay", "3")))


func _swap(next: Node) -> void:
	if _screen != null:
		_screen.queue_free()
	_screen = next
	add_child(next)


func _show_title() -> void:
	Music.play("title")
	var holder := Node.new()
	holder.add_child(MenuBackdrop.new())
	var title := TitleScreen.new()
	title.new_game.connect(_show_creator)
	title.continue_game.connect(_continue)
	title.quit_game.connect(get_tree().quit)
	holder.add_child(title)
	_swap(holder)


func _show_creator() -> void:
	Music.play("title")
	var holder := Node.new()
	holder.add_child(MenuBackdrop.new())
	var creator := CharacterCreator.new()
	creator.confirmed.connect(func(hero: Hero) -> void:
		App.session = GameSession.new()
		if _args.has("hour"):
			App.session.clock.minute = float(_args["hour"]) * 60.0
		App.session.hero = hero
		_start_world("brumeval")
	)
	creator.cancelled.connect(_show_title)
	holder.add_child(creator)
	_swap(holder)


func _continue() -> void:
	App.session = GameSession.new()
	var result := App.saves.load_into(0, App.session)
	if result.is_ok():
		App.heroes.prepare(App.session.hero)
		_start_world(App.session.place)


func _start_world(level_id: String) -> void:
	var world := GameWorld.new()
	world.quit_to_title.connect(_show_title)
	_swap(world)
	world.start(level_id)


func _start_dev_game() -> void:
	var look := Appearance.new()
	look.hair_style = int(_args.get("hair", "0"))
	look.body = String(_args.get("body", "a"))
	look.hair_color = int(_args.get("hair-color", "0"))
	look.skin_tone = 1
	look.outfit_color = -1
	App.session.hero = App.heroes.create("Aldric", String(_args.get("job", "lame")), look).value
	if _args.has("level"):
		App.heroes.grant_experience(App.session.hero, App.heroes.experience_for(int(_args["level"])))
	if _args.has("weapon"):
		var held := _dev_item(String(_args["weapon"]))
		App.heroes.pick_up(App.session.hero, held)
		App.heroes.equip(App.session.hero, held.uid)
	if _args.has("grid"):
		for node_id in String(_args["grid"]).split(","):
			App.heroes.allocate(App.session.hero, node_id)
	_start_world(String(_args.get("map", "brumeval")))
	var world := _screen as GameWorld
	if _args.has("at"):
		var at := String(_args["at"]).split(",")
		var spot := Vector3(float(at[0]), 0.0, float(at[1]))
		if world.level.terrain != null:
			spot = world.level.terrain.on_ground(spot)
		world.player.global_position = spot + Vector3.UP * 0.1
		world.rig.snap()
	CombatDirector.log_hits = _args.has("log-hits")
	if _args.has("drop"):
		var specs := String(_args["drop"]).split(",")
		for i in specs.size():
			var angle := TAU * float(i) / float(specs.size()) + 0.6
			world.drop_item(_dev_item(specs[i]), world.player.global_position + Vector3(cos(angle), 0.0, sin(angle)) * float(_args.get("drop-radius", "2.2")), Vector3(cos(angle), 0.0, sin(angle)))
	if _args.has("loot"):
		GameWorld.loot_bonus = 100.0
	if _args.has("charge"):
		var parts := String(_args["charge"]).split(":")
		var aura := ChargeAura.on(world.player)
		aura.show_level(Color.html(parts[0]) * float(parts[2]) if parts.size() > 2 else Color.html(parts[0]), float(parts[1]) if parts.size() > 1 else 1.0)
	if _args.has("bot"):
		var bot: Node = load("res://src/presentation/dev/bot.gd").new()
		bot.set("player_world", world)
		add_child(bot)
	if _args.has("walk-paths"):
		var walker: Node = load("res://src/presentation/dev/walker.gd").new()
		walker.set("player_world", world)
		walker.set("wander_lines", int(_args.get("wander", "0")))
		walker.set("river_exits", _args.has("river-exits"))
		add_child(walker)
	if _args.has("npc-routes"):
		var routes: Node = load("res://src/presentation/dev/npc_routes.gd").new()
		routes.set("player_world", world)
		add_child(routes)
	if _args.has("fx"):
		var preview: Node = load("res://src/presentation/dev/fx_preview.gd").new()
		preview.set("player_world", world)
		preview.set("effect", String(_args["fx"]))
		preview.set("every", float(_args.get("fx-every", "1.5")))
		if _args.has("fx-at"):
			var parts := String(_args["fx-at"]).split(",")
			preview.set("aim_at", Vector2(float(parts[0]), float(parts[1])))
		add_child(preview)


func _capture(path: String, delay: float) -> void:
	await get_tree().create_timer(delay, true, false, true).timeout
	var count := int(_args.get("capture-count", "1"))
	for i in count:
		await RenderingServer.frame_post_draw
		var target := path if count == 1 else path.get_basename() + "_%d.png" % i
		get_viewport().get_texture().get_image().save_png(target)
		if i < count - 1:
			await get_tree().create_timer(float(_args.get("capture-every", "0.5")), true, false, true).timeout
	get_tree().quit()


func _dev_item(spec: String) -> Item:
	var parts := spec.split(":")
	var rarity := parts[1] if parts.size() > 1 else "common"
	var element := parts[2] if parts.size() > 2 else ""
	return App.heroes.make_item(App.session.hero, parts[0], rarity, element, App.session.hero.level)
