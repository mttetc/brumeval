## Textures du décor (assets/textures) et matériaux qui les plaquent. Les
## anciennes textures (64 pixels) sont à 32 pixels par mètre, comme les sprites ;
## les nouvelles (256 pixels, groundgen.py) à 64 pixels par mètre, plus fines,
## comme le décor du HD-2D. Une carte de normales <nom>_n.png est prise si elle existe.
## Tous les matériaux partagent surface.gdshader (fondu devant le héros compris).
class_name Textures
extends RefCounted

const SHADER := preload("res://src/presentation/world/level/surface.gdshader")
## Les pierres prennent de la mousse sur leurs faces tournées vers le ciel.
const MOSSY := {"stone_wall": 0.55, "stone_dark": 0.4, "cliff": 0.6}

static var _materials: Dictionary[String, Material] = {}


static func get_texture(name: String) -> Texture2D:
	return load("res://assets/textures/%s.png" % name)


## Matériau plaqué par projection sur les axes de l'objet : pas d'UV à écrire.
static func surface(name: String) -> ShaderMaterial:
	if not _materials.has(name):
		var material := ShaderMaterial.new()
		material.shader = SHADER
		var texture := get_texture(name)
		material.set_shader_parameter("albedo_tex", texture)
		var per_meter := 64.0 if texture.get_width() >= 128 else 32.0
		material.set_shader_parameter("uv_scale", per_meter / texture.get_width())
		var normals := "res://assets/textures/%s_n.png" % name
		if ResourceLoader.exists(normals):
			material.set_shader_parameter("normal_tex", load(normals))
			material.set_shader_parameter("has_normal", true)
		material.set_shader_parameter("noise_tex", get_texture("noise"))
		material.set_shader_parameter("top_moss", float(MOSSY.get(name, 0.0)))
		_materials[name] = material
	return _materials[name]


## Matériau pour une face qui porte une seule image (porte, fenêtre, tapis).
## `glow` : image de la lueur, réglée ensuite par le paramètre `glow_energy`.
static func decal(name: String, glow: String = "") -> ShaderMaterial:
	var key := name + "|" + glow
	if not _materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("albedo_tex", get_texture(name))
		material.set_shader_parameter("use_uv", true)
		if not glow.is_empty():
			material.set_shader_parameter("glow_tex", get_texture(glow))
		_materials[key] = material
	return _materials[key]
