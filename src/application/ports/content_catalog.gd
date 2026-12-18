@abstract
class_name ContentCatalog
extends RefCounted


@abstract func list_jobs() -> Array[JobDefinition]
@abstract func get_job(id: String) -> JobDefinition
@abstract func get_attack(id: String) -> AttackSpec
@abstract func get_sphere_grid() -> SphereGrid
@abstract func get_loot_table() -> LootTable
@abstract func get_enemy(id: String) -> EnemyDefinition
@abstract func list_weapons() -> Array[WeaponDefinition]
@abstract func get_weapon(id: String) -> WeaponDefinition
@abstract func get_weapon_family(id: String) -> WeaponFamily
@abstract func get_move(id: String) -> MoveDefinition
@abstract func get_projectile(id: String) -> Dictionary
@abstract func get_surface(id: String) -> Dictionary
@abstract func get_npc(id: String) -> Dictionary
@abstract func get_appearance_options() -> Dictionary
@abstract func get_palette(group: String, name: String) -> Dictionary
@abstract func get_materials() -> Dictionary


@abstract func get_map(id: String) -> Dictionary
