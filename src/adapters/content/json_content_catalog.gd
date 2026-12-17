## Adaptateur : lit les données du jeu dans des fichiers JSON (dossier content/).
class_name JsonContentCatalog
extends ContentCatalog

var _jobs: Dictionary[String, JobDefinition] = {}
var _job_order: Array[String] = []
var _attacks: Dictionary[String, AttackSpec] = {}
var _trees: Dictionary[String, TalentTree] = {}
var _enemies: Dictionary[String, EnemyDefinition] = {}
var _npcs: Dictionary[String, Dictionary] = {}
var _maps: Dictionary[String, Dictionary] = {}
var _root: String
var _appearance: Dictionary = {}
var _palettes: Dictionary = {}


func _init(root: String = "res://content") -> void:
	_root = root
	for data: Dictionary in _read(root.path_join("jobs.json")):
		var job := JobDefinition.from_dict(data)
		_jobs[job.id] = job
		_job_order.append(job.id)
	for data: Dictionary in _read(root.path_join("attacks.json")):
		var attack := AttackSpec.from_dict(data)
		_attacks[attack.id] = attack
	for data: Dictionary in _read(root.path_join("enemies.json")):
		var enemy := EnemyDefinition.from_dict(data)
		_enemies[enemy.id] = enemy
	for data: Dictionary in _read(root.path_join("npcs.json")):
		_npcs[data["id"]] = data
	var talents_dir := root.path_join("talents")
	for file_name in DirAccess.get_files_at(talents_dir):
		if file_name.ends_with(".json"):
			var tree := TalentTree.from_dict(_read(talents_dir.path_join(file_name)))
			_trees[tree.id] = tree
	_appearance = _read(root.path_join("appearance.json"))
	_palettes = _read(root.path_join("palettes.json"))


func list_jobs() -> Array[JobDefinition]:
	var jobs: Array[JobDefinition] = []
	for id in _job_order:
		jobs.append(_jobs[id])
	return jobs


func get_job(id: String) -> JobDefinition:
	return _jobs.get(id)


func get_attack(id: String) -> AttackSpec:
	return _attacks.get(id)


func get_talent_tree(id: String) -> TalentTree:
	return _trees.get(id)


func get_enemy(id: String) -> EnemyDefinition:
	return _enemies.get(id)


func get_npc(id: String) -> Dictionary:
	return _npcs.get(id, {})


func get_map(id: String) -> Dictionary:
	if not _maps.has(id):
		var path := _root.path_join("maps/%s.json" % id)
		_maps[id] = _read(path) if FileAccess.file_exists(path) else {}
	return _maps[id]


func get_appearance_options() -> Dictionary:
	return _appearance


func get_palette(group: String, name: String) -> Dictionary:
	return _palettes.get(group, {}).get(name, {})


func get_materials() -> Dictionary:
	return _palettes.get("materials", {})


## Vérifie que chaque référence pointe vers un contenu existant.
## Renvoie la liste des problèmes trouvés (vide si tout va bien).
func validate() -> Array[String]:
	var problems: Array[String] = []
	for job: JobDefinition in _jobs.values():
		for attack_id in job.combo + [job.heavy] + job.skills:
			if not _attacks.has(attack_id):
				problems.append("%s : attaque inconnue %s" % [job.id, attack_id])
		if not _trees.has(job.talent_tree):
			problems.append("%s : arbre inconnu %s" % [job.id, job.talent_tree])
	for tree: TalentTree in _trees.values():
		for talent: TalentTree.Talent in tree.nodes.values():
			for required in talent.requires:
				if not tree.nodes.has(required):
					problems.append("%s : prérequis inconnu %s" % [talent.id, required])
			if not talent.unlocks_skill.is_empty() and not _attacks.has(talent.unlocks_skill):
				problems.append("%s : compétence inconnue %s" % [talent.id, talent.unlocks_skill])
	for enemy: EnemyDefinition in _enemies.values():
		for attack_id in enemy.attacks:
			if not _attacks.has(attack_id):
				problems.append("%s : attaque inconnue %s" % [enemy.id, attack_id])
	return problems


static func _read(path: String) -> Variant:
	var text := FileAccess.get_file_as_string(path)
	assert(not text.is_empty(), "Fichier de contenu introuvable : %s" % path)
	var parsed: Variant = JSON.parse_string(text)
	assert(parsed != null, "JSON invalide : %s" % path)
	return parsed
