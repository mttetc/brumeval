## Cas d'usage : sauvegarder et reprendre une partie.
class_name SaveService
extends RefCounted

const FORMAT_VERSION := 1

var _repository: SaveRepository


func _init(repository: SaveRepository) -> void:
	_repository = repository


func save(slot: int, session: GameSession) -> Error:
	return _repository.write(slot, {
		"version": FORMAT_VERSION,
		"hero": session.hero.to_dict(),
		"clock": {"day": session.clock.day, "minute": session.clock.minute},
		"place": session.place,
	})


func load_into(slot: int, session: GameSession) -> Result:
	var data := _repository.read(slot)
	if data.is_empty():
		return Result.fail("save_missing")
	if int(data.get("version", 0)) != FORMAT_VERSION:
		return Result.fail("save_incompatible")
	session.hero = Hero.from_dict(data["hero"])
	session.clock.day = int(data["clock"]["day"])
	session.clock.minute = float(data["clock"]["minute"])
	session.place = data.get("place", "brumeval")
	return Result.ok(session)


func has_save(slot: int) -> bool:
	return _repository.has(slot)
