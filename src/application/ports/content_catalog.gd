## Port : accès aux données du jeu (jobs, attaques, talents, ennemis, PNJ).
@abstract
class_name ContentCatalog
extends RefCounted


@abstract func list_jobs() -> Array[JobDefinition]
@abstract func get_job(id: String) -> JobDefinition
@abstract func get_attack(id: String) -> AttackSpec
@abstract func get_talent_tree(id: String) -> TalentTree
@abstract func get_enemy(id: String) -> EnemyDefinition
## Armes équipables, et une arme par son identifiant (null si inconnue).
@abstract func list_weapons() -> Array[WeaponDefinition]
@abstract func get_weapon(id: String) -> WeaponDefinition
@abstract func get_weapon_family(id: String) -> WeaponFamily
@abstract func get_move(id: String) -> MoveDefinition
@abstract func get_projectile(id: String) -> Dictionary
@abstract func get_surface(id: String) -> Dictionary
## Données libres d'un PNJ : nom, répliques, emploi du temps.
@abstract func get_npc(id: String) -> Dictionary
## Options du créateur : coiffures, couleurs de cheveux, de peau, d'yeux.
@abstract func get_appearance_options() -> Dictionary
## Rampes de couleurs d'un personnage ou d'une créature : {matériau: [6 couleurs hex]}.
## `group` vaut "jobs", "npcs", "creatures" ou "weapons".
@abstract func get_palette(group: String, name: String) -> Dictionary
## Identifiants des matériaux, partagés avec les planches de sprites.
@abstract func get_materials() -> Dictionary


## Plan d'un lieu (village, forêt, intérieur), tel qu'écrit dans content/maps.
@abstract func get_map(id: String) -> Dictionary
