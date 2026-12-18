## Le personnage du joueur, tel qu'il est sauvegardé.
class_name Hero
extends RefCounted

const NAME_MAX_LENGTH := 16

var name: String
var job_id: String
var appearance: Appearance
var level: int = 1
var experience: int = 0
var talent_points: int = 0
var unlocked_talents: Array[String] = []
## Arme équipée (content/weapons.json) ; vide = l'arme de départ de la classe.
var weapon_id: String = ""
## Armes ramassées (l'arme de départ n'y figure pas : on l'a toujours).
var found_weapons: Array[String] = []
var hotbar: Array[String] = []


static func from_dict(data: Dictionary) -> Hero:
	var hero := Hero.new()
	hero.name = data["name"]
	hero.job_id = data["job_id"]
	hero.appearance = Appearance.from_dict(data.get("appearance", {}))
	hero.level = int(data.get("level", 1))
	hero.experience = int(data.get("experience", 0))
	hero.talent_points = int(data.get("talent_points", 0))
	hero.unlocked_talents.assign(data.get("unlocked_talents", []))
	hero.weapon_id = data.get("weapon_id", "")
	hero.found_weapons.assign(data.get("found_weapons", []))
	hero.hotbar.assign(data.get("hotbar", []))
	return hero


func to_dict() -> Dictionary:
	return {
		"name": name,
		"job_id": job_id,
		"appearance": appearance.to_dict(),
		"level": level,
		"experience": experience,
		"talent_points": talent_points,
		"unlocked_talents": unlocked_talents.duplicate(),
		"weapon_id": weapon_id,
		"found_weapons": found_weapons.duplicate(),
		"hotbar": hotbar.duplicate(),
	}


## Arme effectivement tenue : celle équipée, sinon l'arme de départ de la classe.
func weapon_for(job: JobDefinition) -> String:
	return weapon_id if not weapon_id.is_empty() else job.starting_weapon


static func validate_name(candidate: String) -> String:
	var trimmed := candidate.strip_edges()
	if trimmed.is_empty():
		return "name_empty"
	if trimmed.length() > NAME_MAX_LENGTH:
		return "name_too_long"
	return ""
