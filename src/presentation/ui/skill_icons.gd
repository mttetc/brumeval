class_name SkillIcons
extends RefCounted

const PATH := "res://assets/ui/icons/%s.png"
const FALLBACK := "lame_slash"


static func texture(id: String) -> Texture2D:
	var name := _base(id)
	if not ResourceLoader.exists(PATH % name):
		push_warning("Icône manquante : %s" % name)
		name = FALLBACK
	return UiTheme.smooth(PATH % name)


static func _base(id: String) -> String:
	var parts := id.split("_")
	if parts.size() > 1 and parts[-1].is_valid_int():
		parts.resize(parts.size() - 1)
	return "_".join(parts)
