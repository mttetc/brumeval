## Heure du monde. Une journée de jeu dure `real_seconds_per_day` secondes.
class_name GameClock
extends RefCounted

const MINUTES_PER_DAY := 1440.0

enum Phase { NIGHT, DAWN, DAY, DUSK }

var day: int = 1
var minute: float = 8.0 * 60.0
var real_seconds_per_day: float = 24.0 * 60.0


func advance(real_seconds: float) -> void:
	minute += real_seconds * MINUTES_PER_DAY / real_seconds_per_day
	while minute >= MINUTES_PER_DAY:
		minute -= MINUTES_PER_DAY
		day += 1


func hour() -> float:
	return minute / 60.0


func phase() -> Phase:
	var h := hour()
	if h < 5.0 or h >= 20.5:
		return Phase.NIGHT
	if h < 7.5:
		return Phase.DAWN
	if h < 18.0:
		return Phase.DAY
	return Phase.DUSK


func label() -> String:
	return "%02d:%02d" % [int(minute / 60.0), int(minute) % 60]
