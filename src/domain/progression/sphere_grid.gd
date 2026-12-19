class_name SphereGrid
extends RefCounted


class GridNode:
	var id: String
	var kind: String
	var name: String
	var text: String
	var sector: String
	var position: Vector2
	var stats: Stats
	var mods: Dictionary = {}
	var skill: String
	var icon: String
	var job: String
	var links: Array[String] = []

	static func from_dict(data: Dictionary) -> GridNode:
		var node := GridNode.new()
		node.id = data["id"]
		node.kind = data.get("kind", "minor")
		node.name = data.get("name", "")
		node.text = data.get("text", "")
		node.sector = data.get("sector", "")
		var at: Array = data.get("pos", [0, 0])
		node.position = Vector2(float(at[0]), float(at[1]))
		node.stats = Stats.from_dict(data.get("stats", {}))
		node.mods = data.get("mods", {})
		node.skill = data.get("skill", "")
		node.icon = data.get("icon", "")
		node.job = data.get("job", "")
		node.links.assign(data.get("links", []))
		return node

	func effects() -> Dictionary:
		var merged := {}
		var flat := stats.to_dict()
		for key: String in Stats.KEYS:
			if not is_zero_approx(float(flat[key])):
				merged[key] = float(flat[key])
		for key: String in mods:
			merged[key] = float(mods[key])
		return merged


var points_per_level: int = 1
var starts: Dictionary[String, String] = {}
var sectors: Dictionary[String, Dictionary] = {}
var nodes: Dictionary[String, GridNode] = {}
var mechanics: Dictionary = {}
var sizes: Dictionary = {}


static func from_dict(data: Dictionary) -> SphereGrid:
	var grid := SphereGrid.new()
	grid.points_per_level = int(data.get("points_per_level", 1))
	grid.starts.assign(data.get("starts", {}))
	grid.mechanics = data.get("mechanics", {})
	grid.sizes = data.get("sizes", {})
	for sector: Dictionary in data.get("sectors", []):
		grid.sectors[sector["id"]] = sector
	for node_data: Dictionary in data.get("nodes", []):
		var node := GridNode.from_dict(node_data)
		grid.nodes[node.id] = node
	return grid


func start_of(job_id: String) -> String:
	return starts.get(job_id, "")


func owned(hero: Hero) -> Array[String]:
	var result: Array[String] = hero.grid_nodes.duplicate()
	var start := start_of(hero.job_id)
	if not start.is_empty() and start not in result:
		result.append(start)
	return result


func path_to(hero: Hero, target: String) -> Array[String]:
	var empty: Array[String] = []
	if not nodes.has(target):
		return empty
	var taken := owned(hero)
	if target in taken:
		return empty
	var came_from := {}
	var queue: Array[String] = []
	for id in taken:
		came_from[id] = ""
		queue.append(id)
	var head := 0
	while head < queue.size():
		var current := queue[head]
		head += 1
		if current == target:
			break
		for next in nodes[current].links:
			if not came_from.has(next) and nodes.has(next):
				came_from[next] = current
				queue.append(next)
	if not came_from.has(target):
		return empty
	var path: Array[String] = []
	var step := target
	while not step.is_empty() and step not in taken:
		path.push_front(step)
		step = came_from[step]
	return path


func check_path(hero: Hero, target: String) -> String:
	if not nodes.has(target):
		return "grid_unknown"
	if target in owned(hero):
		return "grid_owned"
	var path := path_to(hero, target)
	if path.is_empty():
		return "grid_unreachable"
	if hero.grid_points < path.size():
		return "grid_no_points"
	return ""


func bonus_for(hero: Hero) -> Stats:
	var total := Stats.new()
	for id in owned(hero):
		if nodes.has(id):
			total = total.plus(nodes[id].stats)
	return total


func passives_for(hero: Hero) -> Passives:
	var passives := Passives.new()
	for id in owned(hero):
		if nodes.has(id):
			passives.add(nodes[id].mods)
	return passives


func sector_of_job(job_id: String) -> String:
	var start := start_of(job_id)
	return nodes[start].sector if nodes.has(start) else ""


func links() -> Array[PackedStringArray]:
	var pairs: Array[PackedStringArray] = []
	for node: GridNode in nodes.values():
		for other in node.links:
			if node.id < other:
				pairs.append(PackedStringArray([node.id, other]))
	return pairs


func reachable(hero: Hero) -> Dictionary[String, bool]:
	var result: Dictionary[String, bool] = {}
	var taken := owned(hero)
	for id in taken:
		for other in nodes[id].links:
			if other not in taken:
				result[other] = true
	return result


func skill_usable(hero: Hero, node: GridNode) -> bool:
	return not node.skill.is_empty() and sector_of_job(hero.job_id) == node.sector


func skills_for(hero: Hero) -> Array[String]:
	var skills: Array[String] = []
	for id in owned(hero):
		if nodes.has(id) and skill_usable(hero, nodes[id]):
			skills.append(nodes[id].skill)
	return skills
