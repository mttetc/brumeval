## Projectile : boule de feu, flèche, éclat de glace... Vole tout droit et
## touche le premier adversaire (ou les traverse tous s'il est perçant).
class_name Projectile
extends Node3D

const LOOKS := {
	"fireball": {"color": Color(2.6, 1.0, 0.3), "size": 0.28, "light": 2.5, "trail": 0.11},
	"wisp_fire": {"color": Color(0.7, 1.6, 2.6), "size": 0.26, "light": 2.0, "trail": 0.1},
	"spark": {"color": Color(1.6, 1.1, 2.4), "size": 0.16, "light": 1.2, "trail": 0.06},
	"ice_shard": {"color": Color(1.0, 1.9, 2.6), "size": 0.14, "light": 1.0, "trail": 0.06, "long": 0.5},
	"holy": {"color": Color(2.4, 2.1, 1.2), "size": 0.2, "light": 2.0, "trail": 0.08},
	"wind_blade": {"color": Color(1.0, 2.3, 1.3), "size": 0.18, "light": 1.0, "trail": 0.08, "long": 0.9},
	"arrow": {"color": Color(1.2, 1.1, 0.95), "size": 0.05, "light": 0.0, "trail": 0.035, "long": 0.7},
	"arrow_big": {"color": Color(2.2, 2.0, 1.4), "size": 0.08, "light": 1.5, "trail": 0.07, "long": 1.0},
	"arrow_ice": {"color": Color(1.0, 1.9, 2.6), "size": 0.06, "light": 1.0, "trail": 0.05, "long": 0.8},
	"arrow_fire": {"color": Color(2.6, 1.2, 0.4), "size": 0.06, "light": 1.8, "trail": 0.08, "long": 0.8},
	"holy_hammer": {"color": Color(2.4, 2.1, 1.2), "size": 0.3, "light": 2.2, "trail": 0.12},
}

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
	var color: Color = look["color"]
	var body := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	body.material_override = material
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if look.has("long"):
		var box := BoxMesh.new()
		box.size = Vector3(look["size"], look["size"], look["long"])
		body.mesh = box
	else:
		var ball := SphereMesh.new()
		ball.radius = look["size"]
		ball.height = look["size"] * 2.0
		ball.radial_segments = 8
		ball.rings = 4
		body.mesh = ball
	add_child(body)
	if look["light"] > 0.0:
		var lamp := OmniLight3D.new()
		lamp.light_color = color.clamp()
		lamp.light_energy = look["light"]
		lamp.omni_range = 3.5
		add_child(lamp)
	var trail := GPUParticles3D.new()
	trail.amount = 24
	trail.lifetime = 0.3
	trail.local_coords = false
	var process := ParticleProcessMaterial.new()
	process.spread = 180.0
	process.initial_velocity_min = 0.1
	process.initial_velocity_max = 0.5
	process.gravity = Vector3.ZERO
	process.color = color
	var ramp := Gradient.new()
	ramp.set_color(1, Color(1, 1, 1, 0))
	var ramp_texture := GradientTexture1D.new()
	ramp_texture.gradient = ramp
	process.color_ramp = ramp_texture
	process.scale_min = 0.5
	trail.process_material = process
	trail.draw_pass_1 = Fx._quad(look["trail"])
	add_child(trail)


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
