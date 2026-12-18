## Relief d'un lieu extérieur, échantillonné sur une grille régulière : sert à
## poser objets, maisons, monstres et points de rendez-vous à la bonne hauteur.
class_name Terrain
extends RefCounted

var origin := Vector2.ZERO
var spacing: float = 0.5
var nx: int = 0
var nz: int = 0
var heights := PackedFloat32Array()


static func from_data(ground: Dictionary) -> Terrain:
	var terrain := Terrain.new()
	terrain.origin = Vector2(ground["origin"][0], ground["origin"][1])
	terrain.spacing = float(ground["spacing"])
	terrain.nx = int(ground["size"][0])
	terrain.nz = int(ground["size"][1])
	terrain.heights = Marshalls.base64_to_raw(ground["heights"]).to_float32_array()
	return terrain


func height_at(x: float, z: float) -> float:
	var fx := clampf((x - origin.x) / spacing, 0.0, nx - 1.001)
	var fz := clampf((z - origin.y) / spacing, 0.0, nz - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var top := lerpf(heights[iz * nx + ix], heights[iz * nx + ix + 1], tx)
	var bottom := lerpf(heights[(iz + 1) * nx + ix], heights[(iz + 1) * nx + ix + 1], tx)
	return lerpf(top, bottom, tz)


func on_ground(point: Vector3) -> Vector3:
	return Vector3(point.x, height_at(point.x, point.z), point.z)
