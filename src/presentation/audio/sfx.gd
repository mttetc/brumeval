## Bruitages ponctuels, montés à partir de vraies prises de son (voir
## assets/audio/sfx/CREDITS.md et tools/audiogen/sfxbank.py).
## sfx.json donne, pour chaque bruitage, son nombre de variantes : à chaque lecture
## on en tire une autre que la précédente, pour que rien ne sonne en boucle.
class_name Sfx
extends RefCounted

const FOLDER := "res://assets/audio/sfx/"

static var _cache: Dictionary[String, AudioStream] = {}
static var _variants: Dictionary = {}
static var _aliases: Dictionary = {}
static var _last: Dictionary[String, int] = {}
static var _loaded: bool = false


static func _load_manifest() -> void:
	_loaded = true
	var file := FileAccess.open(FOLDER + "sfx.json", FileAccess.READ)
	if file == null:
		return
	var data: Dictionary = JSON.parse_string(file.get_as_text())
	_aliases = data.get("aliases", {})
	for sound: String in data.get("sounds", {}):
		_variants[sound] = int(data["sounds"][sound]["variants"])


## Vrai si ce bruitage existe (alias compris).
static func has(sound: String) -> bool:
	if not _loaded:
		_load_manifest()
	return _variants.has(String(_aliases.get(sound, sound)))


static func stream(sound: String) -> AudioStream:
	if not _loaded:
		_load_manifest()
	sound = String(_aliases.get(sound, sound))
	var count: int = _variants.get(sound, 0)
	if count == 0:
		return null
	var index := 0
	if count > 1:
		index = randi() % (count - 1)
		if index >= _last.get(sound, -1):
			index += 1
	_last[sound] = index
	var path := FOLDER + sound + (".ogg" if index == 0 else "_v%d.ogg" % (index + 1))
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]


static func play_at(sound: String, at: Vector3, volume_db: float = 0.0) -> void:
	var audio := stream(sound)
	var tree := Engine.get_main_loop() as SceneTree
	if audio == null or tree == null or tree.current_scene == null:
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = audio
	player.volume_db = volume_db
	player.pitch_scale = randf_range(0.93, 1.07)
	player.unit_size = 8.0
	player.bus = &"Sfx" if AudioServer.get_bus_index(&"Sfx") >= 0 else &"Master"
	tree.current_scene.add_child(player)
	player.global_position = at
	player.finished.connect(player.queue_free)
	player.play()


static func play_ui(sound: String, volume_db: float = -4.0) -> void:
	var audio := stream(sound)
	var tree := Engine.get_main_loop() as SceneTree
	if audio == null or tree == null or tree.current_scene == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = audio
	player.volume_db = volume_db
	player.bus = &"Sfx" if AudioServer.get_bus_index(&"Sfx") >= 0 else &"Master"
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.current_scene.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
