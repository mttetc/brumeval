class_name KitRegistry
extends RefCounted

const KITS := {
	"charge": preload("res://src/presentation/actors/kits/blade_kit.gd"),
	"resonance": preload("res://src/presentation/actors/kits/arcanist_kit.gd"),
	"draw": preload("res://src/presentation/actors/kits/hunter_kit.gd"),
	"seals": preload("res://src/presentation/actors/kits/cleric_kit.gd"),
}


static func create(signature: String) -> ClassKit:
	var script: GDScript = KITS.get(signature)
	return script.new() if script != null else ClassKit.new()


static func has(signature: String) -> bool:
	return KITS.has(signature)
