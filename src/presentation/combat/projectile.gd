## Projectile : boule de feu, flèche, éclat de glace... Vole tout droit et
## touche le premier adversaire (ou les traverse tous s'il est perçant).
class_name Projectile
extends Node3D

## Apparence de chaque projectile. kind : orb (orbe de sort, orb.gdshader),
## arrow (flèche en volume), crystal (éclat de glace éclairé), spin (objet qui
## tournoie). tip : petit orbe à la pointe d'une flèche. trail : rampe de la traînée.
const LOOKS := {
	"fireball": {"kind": "orb", "size": 0.62, "core": Color(1.0, 0.93, 0.7), "rim": Color(1.0, 0.36, 0.08), "flames": 1.0,
		"light": Color(1.0, 0.55, 0.2), "trail": [Color(1.6, 1.0, 0.4, 1.0), Color(1.2, 0.35, 0.08, 0.8), Color(0.4, 0.08, 0.02, 0.0)],
		"trail_size": 0.12, "smoke": true},
	"wisp_fire": {"kind": "orb", "size": 0.55, "core": Color(0.85, 0.97, 1.0), "rim": Color(0.25, 0.6, 1.0), "flames": 1.0,
		"light": Color(0.4, 0.7, 1.0), "trail": [Color(0.8, 1.4, 2.0, 1.0), Color(0.3, 0.6, 1.4, 0.0)], "trail_size": 0.1},
	"spark": {"kind": "orb", "size": 0.42, "core": Color(1.0, 0.95, 1.0), "rim": Color(0.62, 0.36, 1.0), "swirl": 1.0,
		"light": Color(0.7, 0.5, 1.0), "trail": [Color(1.5, 1.2, 2.2, 1.0), Color(0.8, 0.4, 1.6, 0.0)], "trail_size": 0.06,
		"trail_texture": "spark"},
	"holy": {"kind": "orb", "size": 0.55, "core": Color(1.0, 0.98, 0.9), "rim": Color(1.0, 0.78, 0.35), "rays": 1.0,
		"light": Color(1.0, 0.88, 0.55), "trail": [Color(2.0, 1.8, 1.2, 1.0), Color(1.4, 1.1, 0.5, 0.0)], "trail_size": 0.06,
		"trail_texture": "spark"},
	"wind_blade": {"kind": "orb", "size": 0.5, "core": Color(0.9, 1.0, 0.92), "rim": Color(0.3, 0.85, 0.5), "swirl": 1.6,
		"light": Color(0.5, 1.0, 0.6), "trail": [Color(1.0, 2.0, 1.2, 0.9), Color(0.5, 1.4, 0.7, 0.0)], "trail_size": 0.07},
	"ice_shard": {"kind": "crystal", "size": 0.5, "core": Color(0.9, 0.97, 1.0), "rim": Color(0.35, 0.7, 1.0),
		"light": Color(0.5, 0.8, 1.0), "trail": [Color(0.9, 1.5, 2.0, 0.8), Color(0.5, 0.9, 1.6, 0.0)], "trail_size": 0.06,
		"trail_texture": "shard"},
	"arrow": {"kind": "arrow", "length": 0.8, "trail": [Color(1.0, 1.0, 0.95, 0.35), Color(1.0, 1.0, 0.95, 0.0)], "trail_size": 0.03},
	"arrow_big": {"kind": "arrow", "length": 1.0, "tip": {"core": Color(1.0, 0.98, 0.85), "rim": Color(1.0, 0.8, 0.35), "rays": 0.8, "size": 0.5},
		"light": Color(1.0, 0.85, 0.5), "trail": [Color(2.0, 1.8, 1.2, 1.0), Color(1.6, 1.2, 0.5, 0.0)], "trail_size": 0.06,
		"trail_texture": "spark"},
	"arrow_ice": {"kind": "arrow", "length": 0.85, "tip": {"core": Color(0.9, 0.97, 1.0), "rim": Color(0.3, 0.65, 1.0), "swirl": 0.5, "size": 0.38},
		"light": Color(0.5, 0.8, 1.0), "trail": [Color(0.9, 1.5, 2.0, 0.9), Color(0.5, 0.9, 1.6, 0.0)], "trail_size": 0.06,
		"trail_texture": "shard"},
	"arrow_fire": {"kind": "arrow", "length": 0.85, "tip": {"core": Color(1.0, 0.93, 0.7), "rim": Color(1.0, 0.36, 0.08), "flames": 1.0, "size": 0.42},
		"light": Color(1.0, 0.55, 0.2), "trail": [Color(1.6, 1.0, 0.4, 1.0), Color(1.0, 0.3, 0.06, 0.0)], "trail_size": 0.08},
	"holy_hammer": {"kind": "spin", "size": 0.75, "sprite": "res://assets/fx/holy_hammer.png",
		"halo": {"core": Color(1.0, 0.98, 0.9), "rim": Color(1.0, 0.78, 0.35), "rays": 1.0, "size": 1.1},
		"light": Color(1.0, 0.88, 0.55), "trail": [Color(2.0, 1.8, 1.2, 1.0), Color(1.4, 1.1, 0.5, 0.0)], "trail_size": 0.07,
		"trail_texture": "spark"},
}
const ORB_SHADER := preload("res://src/presentation/fx/orb.gdshader")
const SPIN_SHADER := preload("res://src/presentation/fx/spin_sprite.gdshader")

var shooter: Actor
var spec: AttackSpec
var pips: int
var direction: Vector3
var speed: float
var range_left: float
var pierce: bool
var splash: float
var _struck: Dictionary = {}


func setup(from: Actor, attack: AttackSpec, boost_pips: int, aim: Vector3) -> void:
	shooter = from
	spec = attack
	pips = boost_pips
	direction = aim.normalized()
	var p := attack.presentation
	speed = float(p.get("speed", 14.0))
	range_left = float(p.get("range", 10.0))
	pierce = bool(p.get("pierce", false))
	splash = float(p.get("splash", 0.0))
	_build(LOOKS.get(String(p.get("projectile", "spark")), LOOKS["spark"]))


func _build(look: Dictionary) -> void:
	match String(look.get("kind", "orb")):
		"orb":
			add_child(orb(look, look["size"]))
		"arrow":
			_arrow(float(look["length"]))
			if look.has("tip"):
				var tip: Dictionary = look["tip"]
				var glow := orb(tip, float(tip["size"]))
				glow.position = Vector3(0.0, 0.0, -float(look["length"]) * 0.5)
				add_child(glow)
		"crystal":
			_crystal(float(look["size"]), look["rim"])
			var halo := orb(look, float(look["size"]) * 0.9)
			(halo.material_override as ShaderMaterial).set_shader_parameter("fade", 0.55)
			add_child(halo)
		"spin":
			add_child(orb(look["halo"], float(look["halo"]["size"])))
			add_child(_spinner(look["sprite"], float(look["size"])))
	if look.has("light"):
		var lamp := OmniLight3D.new()
		lamp.light_color = look["light"]
		lamp.light_energy = 2.2
		lamp.omni_range = 3.5
		add_child(lamp)
	var trail := GPUParticles3D.new()
	trail.amount = 32
	trail.lifetime = 0.32
	trail.local_coords = false
	var process := ParticleProcessMaterial.new()
	process.spread = 180.0
	process.initial_velocity_min = 0.1
	process.initial_velocity_max = 0.6
	process.gravity = Vector3.ZERO
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.06
	var ramp := Gradient.new()
	var colors: Array = look["trail"]
	ramp.offsets = PackedFloat32Array(range(colors.size()).map(func(i: int) -> float: return float(i) / (colors.size() - 1)))
	ramp.colors = PackedColorArray(colors)
	var ramp_texture := GradientTexture1D.new()
	ramp_texture.gradient = ramp
	process.color_ramp = ramp_texture
	process.scale_min = 0.6
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 0.2))
	var curve_texture := CurveTexture.new()
	curve_texture.curve = curve
	process.scale_curve = curve_texture
	trail.process_material = process
	trail.draw_pass_1 = Fx._quad(float(look["trail_size"]), String(look.get("trail_texture", "glow")))
	add_child(trail)
	if look.get("smoke", false):
		var smoke := Fx.burst(self, Vector3.ZERO, {"amount": 14, "lifetime": 0.7, "one_shot": false, "speed_min": 0.2,
			"speed_max": 0.6, "gravity": -1.0, "soft": true, "size": 0.22, "grow": 1.8, "sphere": 0.1,
			"ramp": [Color(0.3, 0.26, 0.24, 0.0), Color(0.26, 0.23, 0.21, 0.35), Color(0.2, 0.19, 0.19, 0.0)]})
		smoke.local_coords = false


## Orbe face caméra (orb.gdshader). Partagé avec d'autres effets (pointes de flèche, halos).
static func orb(look: Dictionary, size: float) -> MeshInstance3D:
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * size
	quad.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = ORB_SHADER
	material.set_shader_parameter("core", look.get("core", Color.WHITE))
	material.set_shader_parameter("rim", look.get("rim", Color.WHITE))
	material.set_shader_parameter("flames", float(look.get("flames", 0.0)))
	material.set_shader_parameter("swirl", float(look.get("swirl", 0.0)))
	material.set_shader_parameter("rays", float(look.get("rays", 0.0)))
	material.set_shader_parameter("seed", randf() * 50.0)
	quad.material_override = material
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return quad


## Flèche en volume, éclairée par la scène : fût de bois, pointe d'acier, empennage
## rouge. Le nœud regarde vers -Z (look_at), la pointe est donc devant.
func _arrow(length: float) -> void:
	var wood := _lit(Color(0.55, 0.38, 0.22), 0.8)
	var steel := _lit(Color(0.78, 0.82, 0.88), 0.35, 0.6)
	var feather := _lit(Color(0.78, 0.22, 0.18), 0.9)
	var shaft := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.035, 0.035, length)
	shaft.mesh = box
	shaft.material_override = wood
	add_child(shaft)
	var head := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.055
	cone.height = 0.16
	cone.radial_segments = 4
	cone.rings = 1
	head.mesh = cone
	head.material_override = steel
	head.rotation.x = -PI * 0.5
	head.position = Vector3(0.0, 0.0, -length * 0.5 - 0.06)
	add_child(head)
	for side in [-1.0, 1.0]:
		var vane := MeshInstance3D.new()
		var plate := BoxMesh.new()
		plate.size = Vector3(0.01, 0.075, 0.16)
		vane.mesh = plate
		vane.material_override = feather
		vane.position = Vector3(0.0, 0.0, length * 0.5 - 0.1)
		vane.rotation.z = side * PI * 0.25
		add_child(vane)
	for child in get_children():
		(child as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Éclat de glace : double pyramide à quatre faces, translucide, avec un reflet vif.
func _crystal(size: float, rim: Color) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.72, 0.9, 1.0, 0.85)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.emission_enabled = true
	material.emission = rim
	material.emission_energy_multiplier = 1.4
	material.roughness = 0.12
	material.metallic_specular = 1.0
	material.rim_enabled = true
	material.rim = 0.8
	for half in [-1.0, 1.0]:
		var piece := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = size * 0.16
		cone.height = size * (0.7 if half < 0.0 else 0.35)
		cone.radial_segments = 4
		cone.rings = 1
		piece.mesh = cone
		piece.material_override = material
		piece.rotation.x = -PI * 0.5 * half
		piece.position = Vector3(0.0, 0.0, half * cone.height * 0.5)
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(piece)


## Objet en pixel art qui tournoie face caméra (marteau sacré).
func _spinner(path: String, size: float) -> MeshInstance3D:
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * size
	quad.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = SPIN_SHADER
	material.set_shader_parameter("sprite", load(path))
	material.set_shader_parameter("spin", -14.0)
	quad.material_override = material
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return quad


static func _lit(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


func _ready() -> void:
	look_at(global_position + direction, Vector3.UP)


func _physics_process(delta: float) -> void:
	var step := speed * delta
	global_position += direction * step
	range_left -= step
	if range_left <= 0.0 or not is_instance_valid(shooter):
		_end(false)
		return
	for target in shooter.hostiles():
		if _struck.has(target) or target.invulnerable_left > 0.0:
			continue
		var to := target.global_position - global_position
		var flat := Vector2(to.x, to.z).length()
		if flat <= target.radius + 0.3 and global_position.y < target.global_position.y + target.radius * 4.0 + 0.6:
			_struck[target] = true
			CombatDirector.instance.resolve(shooter, target, spec, pips, global_position)
			if not pierce:
				_end(true)
				return


func _end(hit: bool) -> void:
	var director := CombatDirector.instance
	if hit and splash > 0.0 and director != null and is_instance_valid(shooter):
		var center := global_position
		for target in shooter.hostiles():
			if _struck.has(target):
				continue
			if Vector2(target.global_position.x - center.x, target.global_position.z - center.z).length() <= splash + target.radius:
				director.resolve(shooter, target, spec, pips, target.global_position + Vector3.UP * 0.7)
		Fx.element(director, center, String(spec.presentation.get("element_fx", "fire")), 1.2)
	elif director != null:
		Fx.burst(director, global_position, {"amount": 6, "lifetime": 0.25, "speed_min": 1.0, "speed_max": 2.5, "color": Fx.color_for(spec.damage_type), "size": 0.05})
	queue_free()
