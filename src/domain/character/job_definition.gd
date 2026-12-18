## Une classe jouable (le mot « job » évite la confusion avec les classes GDScript).
class_name JobDefinition
extends RefCounted

var id: String
var name: String
var title: String
var description: String
var weapon: String
## Famille d'arme (épée, bâton, masse, arc, dague...) ; `weapon` est son type de dégâts.
var weapon_family: String
var base_stats: Stats
## Gain de statistiques par niveau.
var growth: Stats
## Identifiants d'attaques : enchaînement léger, attaque lourde, compétences de départ.
var combo: Array[String] = []
var heavy: String
var skills: Array[String] = []
var talent_tree: String
## Ressource propre à la classe (Fureur, Mana, Concentration, Foi).
var resource := JobResource.new()
## Geste de mobilité : roll, blink, leap, guard.
var mobility: String = "roll"
## Mécanique signature : charge, resonance, draw, seals.
var signature: String = ""


static func from_dict(data: Dictionary) -> JobDefinition:
	var job := JobDefinition.new()
	job.id = data["id"]
	job.name = data.get("name", job.id)
	job.title = data.get("title", "")
	job.description = data.get("description", "")
	job.weapon = data.get("weapon", "sword")
	job.weapon_family = data.get("weapon_family", job.weapon)
	job.base_stats = Stats.from_dict(data.get("base_stats", {}))
	job.growth = Stats.from_dict(data.get("growth", {}))
	job.combo.assign(data.get("combo", []))
	job.heavy = data.get("heavy", "")
	job.skills.assign(data.get("skills", []))
	job.talent_tree = data.get("talent_tree", "")
	job.resource = JobResource.from_dict(data.get("resource", {}))
	job.mobility = data.get("mobility", "roll")
	job.signature = data.get("signature", "")
	return job
