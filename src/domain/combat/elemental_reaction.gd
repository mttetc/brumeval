## Réactions élémentaires de l'arcaniste : un ennemi garde un temps la trace du
## dernier élément qui l'a touché, et l'élément suivant réagit avec elle.
class_name ElementalReaction
extends RefCounted

const NONE := ""
## Glace puis feu : la glace fond d'un coup, dégâts augmentés.
const STEAM := "steam"
## Feu puis vent : le feu saute sur les ennemis proches.
const WILDFIRE := "wildfire"
## Glace puis foudre : la foudre rebondit sur d'autres ennemis.
const CONDUCTION := "conduction"
## Vent puis glace : l'ennemi est figé.
const BLIZZARD := "blizzard"

## Durée pendant laquelle un ennemi garde la trace d'un élément.
const MEMORY := 4.0
const STEAM_POWER := 1.6
const WILDFIRE_RADIUS := 2.5
const CONDUCTION_JUMPS := 2
const CONDUCTION_RANGE := 4.0
const BLIZZARD_FREEZE := 1.2

const ELEMENTS: Array[String] = ["fire", "ice", "lightning", "wind"]
const TABLE := {
	"ice>fire": STEAM,
	"fire>wind": WILDFIRE,
	"ice>lightning": CONDUCTION,
	"wind>ice": BLIZZARD,
}


static func is_reactive(element: String) -> bool:
	return element in ELEMENTS


static func between(previous: String, current: String) -> String:
	return TABLE.get("%s>%s" % [previous, current], NONE)
