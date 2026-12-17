## Emploi du temps d'un PNJ : à partir de telle heure, être à tel endroit
## pour telle activité. Le dernier créneau de la journée continue après minuit.
class_name Schedule
extends RefCounted


class Slot:
	var start_minute: float
	var place: String
	var activity: String


var slots: Array[Slot] = []


static func from_list(entries: Array) -> Schedule:
	var schedule := Schedule.new()
	for entry: Dictionary in entries:
		var slot := Slot.new()
		var parts := String(entry["at"]).split(":")
		slot.start_minute = int(parts[0]) * 60.0 + int(parts[1])
		slot.place = entry["place"]
		slot.activity = entry.get("activity", "idle")
		schedule.slots.append(slot)
	schedule.slots.sort_custom(func(a: Slot, b: Slot) -> bool: return a.start_minute < b.start_minute)
	return schedule


func slot_at(minute: float) -> Slot:
	assert(not slots.is_empty(), "Emploi du temps vide")
	var current: Slot = slots.back()
	for slot in slots:
		if slot.start_minute <= minute:
			current = slot
	return current
