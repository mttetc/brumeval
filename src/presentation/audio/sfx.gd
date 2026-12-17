## Bruitages ponctuels. Charge assets/audio/sfx/<nom>.ogg s'il existe.
class_name Sfx
extends RefCounted

static var _cache: Dictionary[String, AudioStream] = {}
static var _missing: Dictionary[String, bool] = {}


static func stream(sound: String) -> AudioStream:
	if _cache.has(sound):
		return _cache[sound]
	if _missing.has(sound):
		return null
	var path := "res://assets/audio/sfx/%s.ogg" % sound
	if not ResourceLoader.exists(path):
		_missing[sound] = true
		return null
	_cache[sound] = load(path)
	return _cache[sound]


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
