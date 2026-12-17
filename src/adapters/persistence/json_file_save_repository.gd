## Adaptateur : une sauvegarde par fichier JSON dans le dossier utilisateur.
class_name JsonFileSaveRepository
extends SaveRepository

var _directory: String


func _init(directory: String = "user://saves") -> void:
	_directory = directory
	DirAccess.make_dir_recursive_absolute(_directory)


func write(slot: int, data: Dictionary) -> Error:
	var temp_path := _path(slot) + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	# Écriture puis renommage : une coupure ne laisse jamais de fichier à moitié écrit.
	return DirAccess.rename_absolute(temp_path, _path(slot))


func read(slot: int) -> Dictionary:
	if not has(slot):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_path(slot)))
	return parsed if parsed is Dictionary else {}


func has(slot: int) -> bool:
	return FileAccess.file_exists(_path(slot))


func _path(slot: int) -> String:
	return _directory.path_join("slot_%d.json" % slot)
