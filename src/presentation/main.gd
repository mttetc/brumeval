## Point d'entrée : installe les touches, puis lance l'écran voulu.
## Options de développement (après `--`) :
##   --arena                 arène de test avec un héros par défaut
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
	var level: Node3D = load("res://src/presentation/dev/arena.gd").new()
	var world := GameWorld.new(level)
	add_child(world)
	if _args.has("bot"):
		var bot: Node = load("res://src/presentation/dev/bot.gd").new()
		bot.set("player_world", world)
		add_child(bot)


func _capture(path: String, delay: float) -> void:
	await get_tree().create_timer(delay, true, false, true).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()
