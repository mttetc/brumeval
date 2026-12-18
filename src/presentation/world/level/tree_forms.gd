## Arbres en volume, à la manière d'Octopath Traveler : un tronc, et une couronne
## faite de centaines de touffes peintes (cartes tournées vers la caméra, qui ne
## tourne jamais). Chaque carte reçoit une normale qui part du cœur de la couronne,
## pour que le volume s'éclaire comme une boule de feuillage, et une occlusion qui
## assombrit le dedans et le dessous.
##
## Couleur des sommets : r = occlusion, g = souplesse au vent, b = nuance.
class_name TreeForms
extends RefCounted

const ATLAS := "res://assets/sprites/foliage/leaves.json"
const LEAF_SHADER := preload("res://src/presentation/world/level/tree_leaves.gdshader")

static var _atlas: Dictionary = {}
static var _leaf_material: ShaderMaterial


static func leaf_material() -> ShaderMaterial:
	if _leaf_material == null:
		_leaf_material = ShaderMaterial.new()
		_leaf_material.shader = LEAF_SHADER
		_leaf_material.set_shader_parameter("atlas", load("res://assets/sprites/foliage/leaves.png"))
	return _leaf_material


static func _cells(species: String) -> Array:
	if _atlas.is_empty():
		_atlas = JSON.parse_string(FileAccess.get_file_as_string(ATLAS))
	return _atlas["species"][species]


## Repère des cartes : face à la caméra (inclinée de `pitch` degrés vers le bas).
class Facing:
	var right := Vector3.RIGHT
	var up := Vector3.UP

	func _init(pitch: float) -> void:
		var p := deg_to_rad(-pitch)
		up = Vector3(0.0, cos(p), -sin(p))


class Builder:
	var leaves := SurfaceTool.new()
	var bark := SurfaceTool.new()
	var facing: Facing
	var rng := RandomNumberGenerator.new()
	var atlas_size := Vector2(256.0, 224.0)

	func _init(seed: int, pitch: float) -> void:
		rng.seed = seed
		facing = Facing.new(pitch)
		leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
		bark.begin(Mesh.PRIMITIVE_TRIANGLES)
		var image: Texture2D = load("res://assets/sprites/foliage/leaves.png")
		atlas_size = Vector2(image.get_width(), image.get_height())

	## Une touffe : carte carrée de `size` mètres centrée en `at`.
	func card(species: String, at: Vector3, size: float, normal: Vector3, occlusion: float, bend: float) -> void:
		var cells := TreeForms._cells(species)
		var cell: Array = cells[rng.randi() % cells.size()]
		var uv0 := Vector2(cell[0], cell[1]) / atlas_size
		var uv1 := (Vector2(cell[0], cell[1]) + Vector2(32, 32)) / atlas_size
		if rng.randf() < 0.5:
			var swap := uv0.x
			uv0.x = uv1.x
			uv1.x = swap
		var roll := rng.randf_range(-0.35, 0.35)
		var r := facing.right.rotated(facing.right.cross(facing.up), roll) * size * 0.5
		var u := facing.up.rotated(facing.right.cross(facing.up), roll) * size * 0.5
		var color := Color(clampf(occlusion, 0.0, 1.0), clampf(bend, 0.0, 1.0), rng.randf())
		var corners := [at - r - u, at + r - u, at + r + u, at - r + u]
		var uvs := [Vector2(uv0.x, uv1.y), Vector2(uv1.x, uv1.y), Vector2(uv1.x, uv0.y), Vector2(uv0.x, uv0.y)]
		for i in [0, 2, 1, 0, 3, 2]:
			leaves.set_normal(normal)
			leaves.set_color(color)
			leaves.set_uv(uvs[i])
			leaves.add_vertex(corners[i])

	## Tronc ou branche : prisme effilé à huit pans.
	func limb(from: Vector3, to: Vector3, r0: float, r1: float) -> void:
		has_bark = true
		var axis := (to - from).normalized()
		var side := axis.cross(Vector3.FORWARD if absf(axis.z) < 0.9 else Vector3.RIGHT).normalized()
		var other := axis.cross(side)
		var sides := 8
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var d0 := side * cos(a0) + other * sin(a0)
			var d1 := side * cos(a1) + other * sin(a1)
			var quad := [from + d0 * r0, from + d1 * r0, to + d1 * r1, to + d0 * r1]
			var normals := [d0, d1, d1, d0]
			for k in [0, 2, 1, 0, 3, 2]:
				bark.set_normal(normals[k])
				bark.add_vertex(quad[k])

	var has_bark: bool = false

	func commit() -> ArrayMesh:
		var mesh := ArrayMesh.new()
		if has_bark:
			bark.commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, Textures.surface("bark"))
		leaves.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, TreeForms.leaf_material())
		return mesh


## Sapin : un cône de rameaux en verticilles, plus serrés vers la cime.
static func pine(seed: int, pitch: float, height: float, radius: float) -> ArrayMesh:
	var b := Builder.new(seed, pitch)
	var base := height * 0.16
	b.limb(Vector3.ZERO, Vector3(0, height * 0.9, 0), 0.2, 0.06)
	var y := base
	var layer := 0
	while y < height - 0.5:
		var t := (y - base) / (height - base)
		var r := radius * pow(1.0 - t, 0.9) + 0.18
		var count := maxi(3, int(TAU * r / 0.24))
		var twist := b.rng.randf() * TAU
		for i in count:
			var a := twist + TAU * i / count + b.rng.randf_range(-0.15, 0.15)
			var reach := r * b.rng.randf_range(0.82, 1.05)
			var droop := -reach * 0.22
			var at := Vector3(cos(a) * reach, y + droop + b.rng.randf_range(-0.06, 0.06), sin(a) * reach)
			var normal := Vector3(cos(a), 0.55, sin(a)).normalized()
			var shade := 0.15 + (1.0 - t) * 0.25 + (0.25 if sin(a) < -0.3 else 0.0)
			b.card("pine", at, b.rng.randf_range(0.38, 0.5), normal, shade, t * 0.8 + 0.2)
		# Remplissage du cœur, plus sombre, pour que le cône soit plein.
		for i in maxi(1, count / 3):
			var a := b.rng.randf() * TAU
			var reach := r * 0.45
			var at := Vector3(cos(a) * reach, y - 0.1, sin(a) * reach)
			b.card("pine", at, 0.48, Vector3(cos(a), 0.3, sin(a)).normalized(), 0.55, t * 0.7)
		y += lerpf(0.28, 0.18, t)
		layer += 1
	b.card("pine_tip", Vector3(0, height - 0.25, 0.05), 0.62, Vector3(0, 1, 0.3).normalized(), 0.0, 1.0)
	return b.commit()


## Feuillu : un tronc, deux ou trois branches maîtresses, une couronne en lobes.
static func broadleaf(seed: int, pitch: float, height: float, crown: float, species: String) -> ArrayMesh:
	var b := Builder.new(seed, pitch)
	var top := Vector3(b.rng.randf_range(-0.2, 0.2), height * 0.58, 0)
	b.limb(Vector3.ZERO, top, 0.26, 0.15)
	var lobes: Array[Vector4] = [Vector4(top.x, height * 0.66, 0, crown)]
	var count := b.rng.randi_range(3, 5)
	for i in count:
		var a := TAU * i / count + b.rng.randf_range(-0.4, 0.4)
		var r := crown * b.rng.randf_range(0.5, 0.68)
		var c := Vector3(cos(a) * crown * 0.62, height * b.rng.randf_range(0.6, 0.8), sin(a) * crown * 0.5)
		lobes.append(Vector4(c.x, c.y, c.z, r))
		b.limb(top, Vector3(c.x * 0.7, c.y - r * 0.4, c.z * 0.7), 0.12, 0.05)
	for lobe in lobes:
		var center := Vector3(lobe.x, lobe.y, lobe.z)
		var r := lobe.w
		var cards := int(4.0 * PI * r * r / 0.085)
		for i in cards:
			# Répartition de Fibonacci sur la sphère, un peu aplatie.
			var k := (float(i) + 0.5) / cards
			var phi := acos(1.0 - 2.0 * k)
			var theta := PI * (1.0 + sqrt(5.0)) * i
			var dir := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
			var depth := b.rng.randf_range(0.78, 1.0)
			var at := center + Vector3(dir.x, dir.y * 0.78, dir.z) * r * depth
			var shade := clampf(0.05 + (1.0 - dir.y) * 0.18 + (1.0 - depth) * 0.8, 0.0, 1.0)
			b.card(species, at, b.rng.randf_range(0.4, 0.52), (dir + Vector3(0, 0.35, 0)).normalized(), shade, (at.y / height))
		for i in int(cards * 0.2):
			var dir := Vector3(b.rng.randf_range(-1, 1), b.rng.randf_range(-0.6, 0.8), b.rng.randf_range(-1, 1)).normalized()
			b.card(species, center + dir * r * 0.5, 0.5, dir, 0.5, at_height(center.y, height))
	return b.commit()


static func at_height(y: float, height: float) -> float:
	return y / height


## Buisson : une ou deux boules de feuilles posées au sol.
static func bush(seed: int, pitch: float, radius: float, species: String) -> ArrayMesh:
	var b := Builder.new(seed, pitch)
	var lobes := [Vector4(0, radius * 0.7, 0, radius)]
	if b.rng.randf() < 0.7:
		lobes.append(Vector4(radius * 0.7 * (1 if b.rng.randf() < 0.5 else -1), radius * 0.5, radius * 0.2, radius * 0.7))
	for lobe: Vector4 in lobes:
		var center := Vector3(lobe.x, lobe.y, lobe.z)
		var r := lobe.w
		var cards := int(2.6 * PI * r * r / 0.08) + 6
		for i in cards:
			var k := (float(i) + 0.5) / cards
			var phi := acos(1.0 - 1.6 * k)
			var theta := PI * (1.0 + sqrt(5.0)) * i
			var dir := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
			var at := center + Vector3(dir.x, dir.y * 0.7, dir.z) * r * b.rng.randf_range(0.8, 1.0)
			at.y = maxf(at.y, 0.18)
			var shade := clampf(0.1 + (1.0 - dir.y) * 0.3, 0.0, 1.0)
			b.card(species, at, b.rng.randf_range(0.36, 0.46), (dir + Vector3(0, 0.3, 0)).normalized(), shade, 0.5)
	return b.commit()
