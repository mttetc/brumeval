class_name Music
extends Node

const FADE := 1.6
const FOLDER := "res://assets/audio/music/%s.ogg"
const VARIANT := "%s_%d"

static var instance: Music

var current: String = ""
var _players: Array[AudioStreamPlayer] = []
var _active: int = 0
var _queue: Array[String] = []
var _turns: Dictionary[String, int] = {}


func _init() -> void:
	instance = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = &"Music"
		player.volume_db = -80.0
		player.finished.connect(_on_finished.bind(player))
		add_child(player)
		_players.append(player)


static func play(track: String) -> void:
	if instance != null:
		instance._switch(track)


func _switch(track: String) -> void:
	if track == current or track.is_empty():
		return
	var versions := _versions(track)
	if versions.is_empty():
		return
	current = track
	_queue = versions
	_start(_queue[_turns.get(track, 0) % _queue.size()])


func _versions(track: String) -> Array[String]:
	var found: Array[String] = []
	var path := FOLDER % track
	var index := 2
	while ResourceLoader.exists(path):
		found.append(path)
		path = FOLDER % (VARIANT % [track, index])
		index += 1
	return found


func _on_finished(player: AudioStreamPlayer) -> void:
	if player != _players[_active] or _queue.size() < 2:
		return
	_turns[current] = _turns.get(current, 0) + 1
	_start(_queue[_turns[current] % _queue.size()])


func _start(path: String) -> void:
	var stream := load(path) as AudioStreamOggVorbis
	stream.loop = _queue.size() == 1
	var old := _players[_active]
	_active = 1 - _active
	var new := _players[_active]
	new.stream = stream
	new.volume_db = -40.0
	new.play()
	var tween := create_tween().set_parallel()
	tween.tween_property(new, "volume_db", 0.0, FADE).set_trans(Tween.TRANS_SINE)
	tween.tween_property(old, "volume_db", -60.0, FADE).set_trans(Tween.TRANS_SINE)
	tween.chain().tween_callback(old.stop)


static func install_buses() -> void:
	for bus in [["Music", -7.0], ["Sfx", -2.0], ["Ambience", -5.0]]:
		if AudioServer.get_bus_index(bus[0]) >= 0:
			continue
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus[0])
		AudioServer.set_bus_volume_db(index, bus[1])
		AudioServer.set_bus_send(index, &"Master")


func _exit_tree() -> void:
	for player in _players:
		player.stop()
		player.stream = null
	if instance == self:
		instance = null
