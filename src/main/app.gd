## Racine de composition : le seul endroit qui choisit les adaptateurs et les
## branche aux cas d'usage. La présentation passe par ici, jamais par un adaptateur.
extends Node

var catalog: ContentCatalog
var heroes: HeroService
var combat: CombatService
var saves: SaveService
var session := GameSession.new()


func _init() -> void:
	catalog = JsonContentCatalog.new("res://content")
	heroes = HeroService.new(catalog)
	combat = CombatService.new()
	saves = SaveService.new(JsonFileSaveRepository.new("user://saves"))
