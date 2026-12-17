## Garde-fou de l'architecture hexagonale : le domaine ne connaît ni le moteur
## de scène ni les couches extérieures ; l'application ne connaît pas les adaptateurs.
extends GutTest

const FORBIDDEN_IN_DOMAIN: Array[String] = [
	"extends Node", "get_tree(", "Input.", "FileAccess", "DirAccess", "ResourceLoader",
	"App.", "load(", "preload(", "Json", "Service", "GameSession",
]
const FORBIDDEN_IN_APPLICATION: Array[String] = [
	"extends Node", "get_tree(", "Input.", "FileAccess", "DirAccess",
	"JsonContentCatalog", "JsonFileSaveRepository", "App.",
]


func _scripts_in(dir: String) -> Array[String]:
	var found: Array[String] = []
	for file_name in DirAccess.get_files_at(dir):
		if file_name.ends_with(".gd"):
			found.append(dir.path_join(file_name))
	for sub in DirAccess.get_directories_at(dir):
		found.append_array(_scripts_in(dir.path_join(sub)))
	return found


func _check(dir: String, forbidden: Array[String]) -> void:
	var scripts := _scripts_in(dir)
	assert_gt(scripts.size(), 0, "aucun script trouvé dans %s" % dir)
	for path in scripts:
		var source := FileAccess.get_file_as_string(path)
		for token in forbidden:
			assert_false(source.contains(token), "%s utilise « %s »" % [path, token])


func test_domain_is_pure() -> void:
	_check("res://src/domain", FORBIDDEN_IN_DOMAIN)


func test_application_depends_only_on_ports() -> void:
	_check("res://src/application", FORBIDDEN_IN_APPLICATION)
