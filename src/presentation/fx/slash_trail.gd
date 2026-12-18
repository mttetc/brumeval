## Ruban en arc qui suit le geste : taille, revers, estoc, coup vertical, tourbillon.
class_name SlashTrail
extends MeshInstance3D

const SHADER := preload("res://src/presentation/fx/slash_trail.gdshader")
const SEGMENTS := 28

var _mesh := ImmediateMesh.new()
var _material := ShaderMaterial.new()
var _from: float
var _to: float
var _inner: float
var _outer: float
var _height: float
var _tilt: float
var _vertical: bool
var _sweep: float
var _delay: float
var _age: float = 0.0
var _aim: Vector3


static func spawn(actor: Actor, shape: String, aim: Vector3, p: Dictionary, sweep: float, delay: float) -> void:
	var family := actor.weapon_family()
	var style := family.trail if family != null else "bright"
	if style == "none":
		return
	var trail := SlashTrail.new()
	var reach := float(p.get("reach", 1.6))
	var arc := float(p.get("arc", 120.0))
	trail._aim = aim
	trail._sweep = sweep
	trail._delay = delay
	trail._inner = 0.35
	trail._outer = reach + 0.25
	trail._height = 0.8
	match shape:
		"arc_left":
			trail._from = arc * 0.5
			trail._to = -arc * 0.5
			trail._tilt = 22.0
		"thrust":
			trail._from = -7.0
			trail._to = 7.0
			trail._inner = 0.2
			trail._outer = reach + 0.6
		"overhead":
			trail._vertical = true
			trail._from = 115.0
			trail._to = -25.0
		"spin":
			trail._from = 0.0
			trail._to = -360.0
			trail._height = 0.7
		_:
			trail._from = -arc * 0.5
			trail._to = arc * 0.5
			trail._tilt = 22.0
	trail._material.shader = SHADER
	var tint := Color.html(String(p.get("trail", "#fff3d0")))
	if style == "dull":
		# Arme contondante : pas de croissant lumineux, une traînée de mouvement étroite et
		# sourde sur le chemin de la tête de l'arme.
		trail._inner = maxf(trail._outer - 0.55, 0.3)
		trail._material.set_shader_parameter("intensity", 0.9)
		trail._material.set_shader_parameter("core_color", Color(0.86, 0.86, 0.84))
		tint = Color(0.62, 0.64, 0.68)
	trail._material.set_shader_parameter("edge_color", tint)
	trail.mesh = trail._mesh
	trail.material_override = trail._material
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	actor.add_child(trail)


func _process(delta: float) -> void:
	_age += delta
	var t := (_age - _delay) / _sweep
	if t < 0.0:
		return
	var head := clampf(t, 0.0, 1.0)
	var tail := clampf(t - 0.55, 0.0, 1.0)
	var fade := 1.0 - clampf((t - 1.0) / 0.6, 0.0, 1.0)
	if fade <= 0.0:
		queue_free()
		return
	_material.set_shader_parameter("fade", fade)
	_build(_ease(tail), _ease(head))


func _ease(x: float) -> float:
	return 1.0 - pow(1.0 - x, 2.2)


func _point(angle_deg: float, radius: float) -> Vector3:
	var a := deg_to_rad(angle_deg)
	if _vertical:
		return _aim * cos(a) * radius + Vector3.UP * (_height + sin(a) * radius)
	# Angle négatif : côté droit du personnage (main de l'arme). La taille part haut à droite.
	var direction := _aim.rotated(Vector3.UP, a)
	var lift := -sin(a) * sin(deg_to_rad(_tilt)) * radius
	return direction * radius + Vector3.UP * (_height + lift)


func _build(tail: float, head: float) -> void:
	_mesh.clear_surfaces()
	if head - tail < 0.01:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in SEGMENTS + 1:
		var u := float(i) / SEGMENTS
		var k := lerpf(tail, head, u)
		var angle := lerpf(_from, _to, k)
		_mesh.surface_set_uv(Vector2(u, 0.0))
		_mesh.surface_add_vertex(_point(angle, _inner))
		_mesh.surface_set_uv(Vector2(u, 1.0))
		_mesh.surface_add_vertex(_point(angle, _outer))
	_mesh.surface_end()
