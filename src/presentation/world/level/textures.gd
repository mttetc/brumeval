## Textures du décor (assets/textures) et matériaux qui les plaquent à
## 32 pixels par mètre, comme les sprites.
class_name Textures
extends RefCounted

static var _materials: Dictionary[String, Material] = {}


static func get_texture(name: String) -> Texture2D:
	return load("res://assets/textures/%s.png" % name)


## Matériau plaqué par projection sur les axes de l'objet : pas d'UV à écrire,
## une texture de 64 pixels couvre 2 mètres sur chaque face.
static func surface(name: String) -> StandardMaterial3D:
	if not _materials.has(name):
		var material := StandardMaterial3D.new()
		material.albedo_texture = get_texture(name)
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		material.uv1_triplanar = true
		material.uv1_triplanar_sharpness = 40.0
		material.uv1_scale = Vector3.ONE * 0.5
		material.roughness = 1.0
		material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_materials[name] = material
	return _materials[name]


## Matériau pour une face qui porte une seule image (porte, fenêtre, tapis).
static func decal(name: String, glow: String = "") -> StandardMaterial3D:
	var key := name + "|" + glow
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_texture = get_texture(name)
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		material.roughness = 1.0
		material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		if not glow.is_empty():
			material.emission_enabled = true
			material.emission_texture = get_texture(glow)
			material.emission = Color.WHITE
			material.emission_energy_multiplier = 0.0
		_materials[key] = material
	return _materials[key]
