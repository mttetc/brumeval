class_name MoveDefinition
extends RefCounted

var id: String
var frames: int = 1
var fps: float = 10.0
var loop: bool = false
var windup_frame: int = 0
var trail: String = ""
var sound: String = ""


static func from_dict(data: Dictionary) -> MoveDefinition:
	var move := MoveDefinition.new()
	move.id = data["id"]
	move.frames = int(data.get("frames", 1))
	move.fps = float(data.get("fps", 10.0))
	move.loop = bool(data.get("loop", false))
	move.windup_frame = int(data.get("windup", 0))
	move.trail = data.get("trail", "")
	move.sound = data.get("sound", "")
	return move
