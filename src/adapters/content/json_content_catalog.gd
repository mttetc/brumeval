class_name JsonContentCatalog
extends ContentCatalog

var _jobs: Dictionary[String, JobDefinition] = {}
var _job_order: Array[String] = []
var _attacks: Dictionary[String, AttackSpec] = {}
var _grid: SphereGrid
var _loot: LootTable
var _enemies: Dictionary[String, EnemyDefinition] = {}
var _weapons: Dictionary[String, WeaponDefinition] = {}
var _weapon_order: Array[String] = []
var _families: Dictionary[String, WeaponFamily] = {}
var _moves: Dictionary[String, MoveDefinition] = {}
var _projectiles: Dictionary[String, Dictionary] = {}
var _surfaces: Dictionary[String, Dictionary] = {}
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
	var families: Dictionary = _read(root.path_join("weapon_families.json"))
	for data: Dictionary in families["families"]:
		var family := WeaponFamily.from_dict(data, families.get("common_moves", {}))
		_families[family.id] = family
	for data: Dictionary in _read(root.path_join("moves.json")):
		var move := MoveDefinition.from_dict(data)
		_moves[move.id] = move
	for data: Dictionary in _read(root.path_join("projectiles.json")):
		_projectiles[data["id"]] = data
	for data: Dictionary in _read(root.path_join("surfaces.json")):
		_surfaces[data["id"]] = data
	for data: Dictionary in _read(root.path_join("weapons.json")):
		var weapon := WeaponDefinition.from_dict(data)
		_weapons[weapon.id] = weapon
		_weapon_order.append(weapon.id)
	for data: Dictionary in _read(root.path_join("npcs.json")):
		_npcs[data["id"]] = data
	_grid = SphereGrid.from_dict(_read(root.path_join("grid.json")))
	_loot = LootTable.from_dict(_read(root.path_join("rarities.json")), _read(root.path_join("affixes.json")))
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


func get_sphere_grid() -> SphereGrid:
	return _grid


func get_loot_table() -> LootTable:
	return _loot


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


func list_weapons() -> Array[WeaponDefinition]:
	var result: Array[WeaponDefinition] = []
	for id in _weapon_order:
		result.append(_weapons[id])
	return result


func get_weapon(id: String) -> WeaponDefinition:
	return _weapons.get(id)


func get_weapon_family(id: String) -> WeaponFamily:
	return _families.get(id)


func get_move(id: String) -> MoveDefinition:
	return _moves.get(id)


func get_projectile(id: String) -> Dictionary:
	return _projectiles.get(id, {})


func get_surface(id: String) -> Dictionary:
	return _surfaces.get(id, {})


func get_palette(group: String, name: String) -> Dictionary:
	return _palettes.get(group, {}).get(name, {})


func get_materials() -> Dictionary:
	return _palettes.get("materials", {})


func validate() -> Array[String]:
	var problems: Array[String] = []
	for job: JobDefinition in _jobs.values():
		for attack_id in job.combo + [job.heavy] + job.skills:
			if not _attacks.has(attack_id):
				problems.append("%s : attaque inconnue %s" % [job.id, attack_id])
		if _grid.start_of(job.id).is_empty():
			problems.append("%s : aucun départ dans le sphérier" % job.id)
		var weapon: WeaponDefinition = _weapons.get(job.starting_weapon)
		if weapon == null:
			problems.append("%s : arme de départ inconnue %s" % [job.id, job.starting_weapon])
		elif not job.can_wield(weapon):
			problems.append("%s : ne peut pas manier %s" % [job.id, weapon.id])
		for family_id in job.weapon_families:
			var family: WeaponFamily = _families.get(family_id)
			if family == null:
				problems.append("%s : famille d'arme inconnue %s" % [job.id, family_id])
				continue
			for attack_id in job.combo + [job.heavy] + job.skills:
				var role := String(_attacks[attack_id].presentation.get("anim", "")) if _attacks.has(attack_id) else ""
				if not role.is_empty() and not family.has_role(role):
					problems.append("%s : la famille %s n'a pas de geste pour le rôle %s (%s)" % [job.id, family_id, role, attack_id])
	for node: SphereGrid.GridNode in _grid.nodes.values():
		for other in node.links:
			if not _grid.nodes.has(other) or node.id not in _grid.nodes[other].links:
				problems.append("%s : lien rompu vers %s" % [node.id, other])
		if not node.skill.is_empty() and not _attacks.has(node.skill):
			problems.append("%s : compétence inconnue %s" % [node.id, node.skill])
	for job_id: String in _grid.starts:
		if not _jobs.has(job_id):
			problems.append("sphérier : départ pour une classe inconnue %s" % job_id)
	for family: WeaponFamily in _families.values():
		for role: String in family.moves:
			if not _moves.has(family.move_id(role)):
				problems.append("%s : geste inconnu %s (rôle %s)" % [family.id, family.move_id(role), role])
	for weapon: WeaponDefinition in _weapons.values():
		if not _families.has(weapon.family):
			problems.append("%s : famille d'arme inconnue %s" % [weapon.id, weapon.family])
		if get_palette("weapons", weapon.id).is_empty():
			problems.append("%s : palette d'arme absente (tools/spritegen/build.py weapons)" % weapon.id)
		for key: String in weapon.implicit:
			if key not in Stats.KEYS:
				problems.append("%s : stat implicite inconnue %s" % [weapon.id, key])
	for affix: Dictionary in _loot.affixes:
		for key: String in affix.get("stats", {}):
			if key not in Stats.KEYS:
				problems.append("affixe %s : stat inconnue %s" % [affix["id"], key])
	for entry: Dictionary in _loot.elements:
		if not DamageType.is_element(entry["id"]):
			problems.append("enchantement %s : élément inconnu" % entry["id"])
	for attack: AttackSpec in _attacks.values():
		var projectile := String(attack.presentation.get("projectile", ""))
		if not projectile.is_empty() and not _projectiles.has(projectile):
			problems.append("%s : projectile inconnu %s" % [attack.id, projectile])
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
