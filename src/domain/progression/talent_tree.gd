## Arbre de talents d'un job. Chaque nœud coûte des points et peut exiger des
## nœuds précédents ; il donne des statistiques ou débloque une compétence.
class_name TalentTree
extends RefCounted


class Talent:
	var id: String
	var name: String
	var description: String
	var cost: int = 1
	var requires: Array[String] = []
	var stat_bonus: Stats
	var unlocks_skill: String
	## Place dans la grille de l'interface. Simple indication de mise en page.
	var cell: Vector2i


	static func from_dict(data: Dictionary) -> Talent:
		var talent := Talent.new()
		talent.id = data["id"]
		talent.name = data.get("name", talent.id)
		talent.description = data.get("description", "")
		talent.cost = int(data.get("cost", 1))
		talent.requires.assign(data.get("requires", []))
		talent.stat_bonus = Stats.from_dict(data.get("stats", {}))
		talent.unlocks_skill = data.get("unlocks_skill", "")
		var cell_data: Array = data.get("cell", [0, 0])
		talent.cell = Vector2i(int(cell_data[0]), int(cell_data[1]))
		return talent


var id: String
var nodes: Dictionary[String, Talent] = {}


static func from_dict(data: Dictionary) -> TalentTree:
	var tree := TalentTree.new()
	tree.id = data["id"]
	for node_data: Dictionary in data.get("nodes", []):
		var talent := Talent.from_dict(node_data)
		tree.nodes[talent.id] = talent
	return tree


## Code d'erreur, ou chaîne vide si le héros peut débloquer ce talent.
func check_unlock(hero: Hero, node_id: String) -> String:
	if not nodes.has(node_id):
		return "talent_unknown"
	if node_id in hero.unlocked_talents:
		return "talent_already_unlocked"
	var talent := nodes[node_id]
	for required in talent.requires:
		if required not in hero.unlocked_talents:
			return "talent_locked"
	if hero.talent_points < talent.cost:
		return "talent_no_points"
	return ""


func bonus_for(hero: Hero) -> Stats:
	var total := Stats.new()
	for node_id in hero.unlocked_talents:
		if nodes.has(node_id):
			total = total.plus(nodes[node_id].stat_bonus)
	return total


func skills_for(hero: Hero) -> Array[String]:
	var skills: Array[String] = []
	for node_id in hero.unlocked_talents:
		if nodes.has(node_id) and not nodes[node_id].unlocks_skill.is_empty():
			skills.append(nodes[node_id].unlocks_skill)
	return skills
