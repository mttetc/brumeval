## Choix du créateur de personnage. Des index dans les catalogues de contenu.
class_name Appearance
extends RefCounted

var body: String = "a"
var hair_style: int = 0
var hair_color: int = 0
var skin_tone: int = 0
var eye_color: int = 0
var outfit_color: int = 0


static func from_dict(data: Dictionary) -> Appearance:
	var appearance := Appearance.new()
	appearance.body = data.get("body", "a")
	appearance.hair_style = int(data.get("hair_style", 0))
	appearance.hair_color = int(data.get("hair_color", 0))
	appearance.skin_tone = int(data.get("skin_tone", 0))
	appearance.eye_color = int(data.get("eye_color", 0))
	appearance.outfit_color = int(data.get("outfit_color", 0))
	return appearance


func to_dict() -> Dictionary:
	return {
		"body": body,
		"hair_style": hair_style,
		"hair_color": hair_color,
		"skin_tone": skin_tone,
		"eye_color": eye_color,
		"outfit_color": outfit_color,
	}
