## Faux dépôt de sauvegardes pour les tests : tout reste en mémoire.
class_name InMemorySaveRepository
extends SaveRepository

var slots: Dictionary[int, Dictionary] = {}


func write(slot: int, data: Dictionary) -> Error:
	slots[slot] = JSON.parse_string(JSON.stringify(data))
	return OK


func read(slot: int) -> Dictionary:
	return slots.get(slot, {})


func has(slot: int) -> bool:
	return slots.has(slot)
