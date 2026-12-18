class_name Level
extends Node3D

signal travel_requested(destination: String)

var id: String
var title: String
var kind: String = "outdoor"
var music: String = ""
var grade: String = ""
var spawn_point := Vector3.ZERO
var camera_bounds := Rect2(-1000, -1000, 2000, 2000)
var terrain: Terrain
var river = null
var camera_distance: float = 19.0
var spots: Dictionary[String, Vector3] = {}
var hidden_spots: Dictionary[String, bool] = {}
var exits: Dictionary[String, Vector3] = {}
var zones: Array = []
var navigation := NavigationRegion3D.new()
var lamps: Array[OmniLight3D] = []
var window_material: ShaderMaterial
var _lamp_energy: Dictionary[OmniLight3D, float] = {}
var _river_points := PackedVector2Array()
var floor_kind: String = "grass"
var splat: Image
var splat_rect := Rect2()

const BANKS_LAYER := 1 << 3
static var active: Level


func _enter_tree() -> void:
	active = self


func _exit_tree() -> void:
	if active == self:
		active = null


static func material_of(collider: Object, shape_index: int, point: Vector3, normal: Vector3 = Vector3.UP) -> String:
	var body := collider as CollisionObject3D
	if body != null:
		var shape := body.shape_owner_get_owner(body.shape_find_owner(shape_index)) as Node
		if shape != null and shape.has_meta("material"):
			return String(shape.get_meta("material"))
		if body.has_meta("material"):
			return String(body.get_meta("material"))
		if body.has_meta("surface"):
			return String(body.get_meta("surface"))
	if normal.y < 0.5:
		return "stone"
	if active != null:
		match active.surface_at(point):
			"water":
				return "water"
			"stone":
				return "stone"
			"wood":
				return "wood"
	return "ground"


func surface_at(point: Vector3) -> String:
	if water_depth(point) > 0.05:
		return "water"
	if splat != null and splat_rect.has_point(Vector2(point.x, point.z)):
		var uv := (Vector2(point.x, point.z) - splat_rect.position) / splat_rect.size
		var px := Vector2i(uv * Vector2(splat.get_size()))
		var layers := splat.get_pixelv(px.clamp(Vector2i.ZERO, splat.get_size() - Vector2i.ONE))
		if layers.g > 0.5:
			return "stone"
	return floor_kind


func water_depth(point: Vector3) -> float:
	if river == null:
		return 0.0
	if _river_points.is_empty():
		for p: Array in river["center"]:
			_river_points.append(Vector2(p[0], p[1]))
	var at := Vector2(point.x, point.z)
	var half := float(river["width"]) * 0.5 + 0.7
	var best := INF
	var index := -1
	for i in _river_points.size():
		var d := at.distance_squared_to(_river_points[i])
		if d < best:
			best = d
			index = i
	if index < 0 or best > half * half:
		return 0.0
	return maxf(OutdoorBuilder._level(river, index) - point.y, 0.0)


func add_lamp(light: OmniLight3D, energy: float) -> void:
	lamps.append(light)
	_lamp_energy[light] = energy


func apply_night(night: float) -> void:
	if window_material != null:
		var lit := night if kind == "outdoor" else 1.0 - night
		window_material.set_shader_parameter("glow_energy", lerpf(0.0, 0.9, lit))
	for lamp in lamps:
		var energy := _lamp_energy[lamp] * (night if kind == "outdoor" else 1.0)
		if lamp is Flicker:
			(lamp as Flicker).base_energy = energy
		else:
			lamp.light_energy = energy
		lamp.visible = energy > 0.02


func request_travel(destination: String) -> void:
	travel_requested.emit(destination)


func zone_at(point: Vector3) -> Dictionary:
	for zone: Dictionary in zones:
		var r: Array = zone["rect"]
		if Rect2(r[0], r[1], r[2], r[3]).has_point(Vector2(point.x, point.z)):
			return zone
	return {}


func bake_navigation() -> void:
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	mesh.agent_radius = 0.5
	mesh.agent_height = 1.5
	mesh.agent_max_climb = 0.25
	mesh.cell_size = 0.25
	mesh.cell_height = 0.25
	mesh.detail_sample_distance = 1.0
	mesh.detail_sample_max_error = 0.2
	navigation.navigation_mesh = mesh
	navigation.bake_navigation_mesh(true)
