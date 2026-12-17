## Point d'entrée : installe les touches, puis lance l'écran voulu.
## Options de développement (après `--`) :
##   --map=inn               lieu de départ (brumeval par défaut, arena pour l'arène de test)
##   --job=lame              job du héros par défaut
##   --hour=19.5             heure de départ
##   --capture=chemin.png    capture d'écran après --capture-delay secondes, puis quitte
##   --bot                   le héros attaque tout seul l'ennemi le plus proche
extends Node

var _args := {}


func _ready() -> void:
	InputSetup.install()
	for raw in OS.get_cmdline_user_args():
		var parts := raw.trim_prefix("--").split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else "true"
	if _args.has("hour"):
		App.session.clock.minute = float(_args["hour"]) * 60.0
	_start_dev_game()
	if _args.has("capture"):
		_capture(String(_args["capture"]), float(_args.get("capture-delay", "3")))


func _start_dev_game() -> void:
	var look := Appearance.new()
	look.hair_style = int(_args.get("hair", "0"))
	look.body = String(_args.get("body", "a"))
	look.hair_color = int(_args.get("hair-color", "0"))
	look.skin_tone = 1
	look.outfit_color = -1
	App.session.hero = App.heroes.create("Aldric", String(_args.get("job", "lame")), look).value
	var world := GameWorld.new()
	add_child(world)
	world.start(String(_args.get("map", "brumeval")))
	if _args.has("at"):
		var at := String(_args["at"]).split(",")
		world.player.global_position = Vector3(float(at[0]), 0.0, float(at[1]))
		world.rig.snap()
	if _args.has("bot"):
		var bot: Node = load("res://src/presentation/dev/bot.gd").new()
		bot.set("player_world", world)
		add_child(bot)


func _capture(path: String, delay: float) -> void:
	await get_tree().create_timer(delay, true, false, true).timeout
	if _args.has("debug"):
		var w := get_tree().root.find_children("*", "GameWorld", true, false)
		if not w.is_empty():
			var gw := w[0] as GameWorld
			print("player ", gw.player.global_position, " cam ", gw.rig.camera.global_position, " level ", gw.level.id, " children ", gw.level.get_child_count(), " nav ", gw.level.navigation.get_child_count())
		print("fade alpha: ", get_tree().root.find_children("*", "ColorRect", true, false).map(func(n: ColorRect) -> String: return "%s %.2f" % [n.get_path(), n.color.a]))
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()
