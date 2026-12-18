## Musique de fond : deux lecteurs en fondu enchaîné, morceaux en boucle
## (assets/audio/music/<nom>.ogg). Survit aux changements d'écran.
class_name Music
extends Node

const FADE := 1.6

static var instance: Music

var current: String = ""
var _players: Array[AudioStreamPlayer] = []
var _active: int = 0


func _init() -> void:
	instance = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = &"Music"
		player.volume_db = -80.0
		add_child(player)
		_players.append(player)


static func play(track: String) -> void:
	if instance != null:
		instance._switch(track)


func _switch(track: String) -> void:
	if track == current or track.is_empty():
		return
	var path := "res://assets/audio/music/%s.ogg" % track
	if not ResourceLoader.exists(path):
		return
	current = track
	var stream := load(path) as AudioStreamOggVorbis
	stream.loop = true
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


## Bus de mixage : musique un peu en retrait, bruitages devant.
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
