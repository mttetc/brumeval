class_name GridLabels
extends RefCounted

const SOURCE := "res://content/grid_mods.json"
const KINDS := {"minor": "Sphère", "notable": "Sphère majeure", "talent": "Talent", "keystone": "Clé de voûte", "skill": "Compétence", "start": "Origine"}

static var _specs: Dictionary = {}


static func spec(key: String) -> Dictionary:
	if _specs.is_empty():
		_specs = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	return _specs.get(key, {"name": key, "format": "%s", "color": "#ffffff", "glyph": "unknown"})


static func line(key: String, value: float) -> String:
	var entry := spec(key)
	var shown := value * float(entry.get("scale", 1.0))
	if not entry.get("signed", false):
		shown = absf(shown)
	var number := String.num(shown, 1).trim_suffix(".0").replace(".", ",")
	var pattern := String(entry.get("format_one", entry["format"])) if is_equal_approx(absf(shown), 1.0) else String(entry["format"])
	var text := pattern.replace("%%", "%").replace("%s", number)
	if value < 0.0 and not entry.get("signed", false):
		text = text.replace("+", "-")
	return ("%s %s" % [entry["name"], text]).strip_edges()


static func amount(key: String, value: float) -> String:
	var entry := spec(key)
	var number := String.num(absf(value) * float(entry.get("scale", 1.0)), 1).trim_suffix(".0").replace(".", ",")
	return number + (" %" if String(entry["format"]).contains("%%") else "")


static func color(key: String) -> Color:
	return Color.html(String(spec(key).get("color", "#ffffff")))


static func glyph(key: String) -> String:
	return String(spec(key).get("glyph", "unknown"))


static func primary(node: SphereGrid.GridNode) -> String:
	var effects := node.effects()
	return effects.keys()[0] if not effects.is_empty() else ""


static func totals(grid: SphereGrid, hero: Hero) -> Dictionary:
	var sums := {}
	for id in grid.owned(hero):
		var effects := grid.nodes[id].effects()
		for key: String in effects:
			sums[key] = float(sums.get(key, 0.0)) + float(effects[key])
	return sums
