## Types de dégâts : armes et éléments, comme les faiblesses d'Octopath.
class_name DamageType
extends RefCounted

const WEAPONS: Array[String] = ["sword", "spear", "dagger", "axe", "bow", "staff"]
const ELEMENTS: Array[String] = ["fire", "ice", "wind", "lightning", "light", "dark"]


static func is_valid(id: String) -> bool:
	return id in WEAPONS or id in ELEMENTS


static func is_element(id: String) -> bool:
	return id in ELEMENTS
