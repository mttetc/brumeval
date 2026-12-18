## Point d'entrée : titre, puis créateur de personnage, puis le monde.
## Options de développement (après `--`) :
##   --play                  saute les menus avec un héros par défaut
##   --map=inn               lieu de départ (brumeval par défaut, arena pour l'arène de test)
##   --at=x,z                position de départ
##   --job=lame              job du héros par défaut (avec --play)
##   --weapon=sabre          arme équipée au départ (content/weapons.json)
##   --loot                  chaque ennemi vaincu lâche une arme (tant qu'il en reste à trouver)
##   --hour=19.5             heure de départ
##   --rain=0.8              force la pluie (0 à 1)
##   --screen=creator        ouvre directement un écran (title, creator, pause)
##   --capture=chemin.png    capture d'écran après --capture-delay secondes, puis quitte
##   --capture-count=8       prend plusieurs captures (chemin_0.png...) toutes les --capture-every secondes
##   --bot                   le héros attaque tout seul l'ennemi le plus proche
##   --log-hits              écrit chaque coup dans la console
##   --walk-paths            le héros parcourt chaque chemin et liste où il se coince
##   --wander=200            avec --walk-paths : autant de marches au hasard dans le lieu
##   --river-exits           avec --walk-paths : sortir de la rivière par chaque rive, tout du long
##   --npc-routes            un habitant fait chaque trajet entre deux lieux ; liste où il cale
##   --fx=slam               rejoue un effet devant le héros toutes les --fx-every secondes
##   --fx=shoot:<attaque> --fx-at=x,z   tire cette attaque vers ce point (impacts sur le décor)
extends Node

var _args := {}
var _screen: Node


func _ready() -> void:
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
			(_screen as GameWorld).open_menu()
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
	if _args.has("weapon"):
		App.session.hero.weapon_id = String(_args["weapon"])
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
	if _args.has("loot"):
		GameWorld.loot_bonus = 100.0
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
