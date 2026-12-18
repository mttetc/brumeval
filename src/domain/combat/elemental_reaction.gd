class_name ElementalReaction
extends RefCounted

const NONE := ""
const STEAM := "steam"
const WILDFIRE := "wildfire"
const CONDUCTION := "conduction"
const BLIZZARD := "blizzard"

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
