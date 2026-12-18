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
var _look: Dictionary
var _kind: String
var _projectile_id: String
var _velocity := Vector3.ZERO
var _falling: bool = false
var _fall_left: float = 2.0

## Projectiles qui se plantent (flèches ; plus tard kunaïs et shurikens).
const STICKS := ["arrow"]
## Hauteur de vol au-dessus des pentes qu'il suit, et pente qui ne l'arrête pas.
const CLEARANCE := 0.8
const CLIMB_NORMAL := 0.55
const FALL_GRAVITY := 22.0
## Temps qu'une flèche reste plantée dans le décor, et combien en restent au plus.
const PLANTED_TIME := 6.0
const MAX_PLANTED := 24
## Profondeur à laquelle la pointe s'enfonce, selon la matière.
const STICK_DEPTH := {"wood": 0.2, "soft": 0.3, "ground": 0.3, "stone": 0.07}
## Vibration du fût à l'impact, en degrés.
const QUIVER := [5.0, -3.5, 2.2, -1.2, 0.5, 0.0]
## Bruit de la flèche qui se plante, et de l'impact sourd d'un sort, selon la matière.
const STICK_SOUNDS := {"wood": "wood", "soft": "ground", "ground": "ground", "stone": "stone", "metal": "stone", "water": "water"}
const THUD_SOUNDS := {"wood": "wood", "soft": "ground", "ground": "ground", "stone": "stone", "metal": "stone"}
## Élément de l'éclat des projectiles de sort dont l'attaque n'en donne pas.
const SPELL_ELEMENTS := {"spark": "arcane", "holy": "light", "holy_hammer": "light", "wind_blade": "wind",
	"fireball": "fire", "wisp_fire": "fire", "ice_shard": "ice"}

## Flèches plantées encore visibles (non typé : certaines sont libérées avec leur porteur).
static var _planted: Array = []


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
	_projectile_id = String(p.get("projectile", "spark"))
	_look = LOOKS.get(_projectile_id, LOOKS["spark"])
	_kind = String(_look.get("kind", "orb"))
	_build(_look)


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
	_velocity = direction * speed


func _physics_process(delta: float) -> void:
	if not is_instance_valid(shooter):
		queue_free()
		return
	if _falling:
		_velocity.y -= FALL_GRAVITY * delta
		_fall_left -= delta
		if _fall_left <= 0.0:
			queue_free()
			return
	var from := global_position
	var to := from + _velocity * delta
	var hit := _cast(from, to)
	# Les pentes qu'on gravit à pied ne l'arrêtent pas : il les suit à la même hauteur.
	if not hit.is_empty() and not _falling and hit["normal"].y > CLIMB_NORMAL:
		to.y = hit["position"].y + CLEARANCE
		hit = _cast(Vector3(from.x, to.y, from.z), to)
	global_position = hit["position"] if not hit.is_empty() else to
	if _velocity.length() > 0.1:
		look_at(global_position + _velocity, Vector3.UP if absf(_velocity.normalized().y) < 0.99 else Vector3.FORWARD)
	if _strike_enemies():
		return
	if not hit.is_empty():
		_hit_world(hit)
		return
	range_left -= (to - from).length()
	if range_left <= 0.0 and not _falling:
		if _kind in STICKS:
			# Une flèche à bout de course retombe et se plante où elle tombe.
			_falling = true
			_velocity *= 0.5
		else:
			_fizzle()


## Premier obstacle du décor entre deux points (les combattants et les habitants ne
## comptent pas : ils sont traités à part, ou traversés).
func _cast(from: Vector3, to: Vector3) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	var exclude: Array[RID] = []
	for attempt in 4:
		query.exclude = exclude
		var hit := space.intersect_ray(query)
		if hit.is_empty() or hit["collider"] is StaticBody3D:
			return hit
		exclude.append(hit["rid"])
	return {}


## Touche le premier adversaire à portée de sa position ; vrai si le projectile s'arrête.
func _strike_enemies() -> bool:
	for target in shooter.hostiles():
		if _struck.has(target) or target.invulnerable_left > 0.0:
			continue
		var to := target.global_position - global_position
		var flat := Vector2(to.x, to.z).length()
		if flat <= target.radius + 0.3 and global_position.y < target.global_position.y + target.radius * 4.0 + 0.6:
			_struck[target] = true
			CombatDirector.instance.resolve(shooter, target, spec, pips, global_position)
			if not pierce:
				if _kind in STICKS:
					_plant_in(target, global_position, 1.6)
				_explode(global_position)
				queue_free()
				return true
	return false


## Le projectile heurte le décor : la flèche s'y plante, le sort y éclate.
func _hit_world(hit: Dictionary) -> void:
	var point: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]
	var material := Level.material_of(hit["collider"], int(hit["shape"]), point, normal)
	if material == "none":
		_fizzle()
		return
	var director := CombatDirector.instance
	if _kind in STICKS:
		Fx.surface_hit(director, point, normal, material, 0.8)
		Sfx.play_at("stick_" + STICK_SOUNDS.get(material, "ground"), point, -2.0)
		if material == "water":
			pass
		elif material == "metal":
			_glance(point, normal)
		else:
			_plant_in(hit["collider"] as Node3D, point, PLANTED_TIME, material)
		if _tip_element() != "":
			Fx.element(director, point + normal * 0.2, _tip_element(), 0.5)
			Sfx.play_at(_tip_element(), point, -4.0)
	else:
		var element := _spell_element()
		var at := point + normal * 0.25
		Fx.element(director, at, element, 0.8)
		Fx.surface_hit(director, point, normal, material, 1.2)
		if material != "water" and material != "soft":
			Fx.mark(director, point, normal, element, 0.9 + splash * 0.4)
		if _look.has("light"):
			Fx.light(director, at, _look["light"], 4.0, 5.0, 0.3)
		Sfx.play_at(element if Sfx.has(element) else "hit_magic", point, -2.0)
		Sfx.play_at("thud_" + THUD_SOUNDS.get(material, "ground") if material != "water" else "stick_water", point, -4.0)
	_explode(point)
	queue_free()


## Élément de l'éclat d'un sort : celui de l'attaque, sinon celui du projectile.
func _spell_element() -> String:
	var element := String(spec.presentation.get("element_fx", ""))
	if not element.is_empty():
		return element
	return String(SPELL_ELEMENTS.get(_projectile_id, "arcane"))


## Élément d'une flèche enchantée (pointe de glace, de feu, de lumière), ou "".
func _tip_element() -> String:
	if not _look.has("tip"):
		return ""
	return String(spec.presentation.get("element_fx", "light"))


## Dégâts de zone à l'impact (boule de feu, flèche de feu), où qu'il ait lieu.
func _explode(center: Vector3) -> void:
	var director := CombatDirector.instance
	if splash <= 0.0 or director == null or not is_instance_valid(shooter):
		return
	for target in shooter.hostiles():
		if _struck.has(target):
			continue
		if Vector2(target.global_position.x - center.x, target.global_position.z - center.z).length() <= splash + target.radius:
			_struck[target] = true
			director.resolve(shooter, target, spec, pips, target.global_position + Vector3.UP * 0.7)
	Fx.element(director, center, String(spec.presentation.get("element_fx", "fire")), 1.2)


## Sort à bout de portée : il s'éteint en un petit éclat de son élément.
func _fizzle() -> void:
	var director := CombatDirector.instance
	if director != null and _kind not in STICKS:
		Fx.element(director, global_position, _spell_element(), 0.35)
	queue_free()


## Plante le corps de la flèche (sans lueur ni traînée) dans ce qu'elle a touché : la
## pointe s'enfonce, le fût vibre un instant, puis elle reste avant de disparaître.
func _plant_in(holder: Node3D, point: Vector3, time: float, material: String = "flesh") -> void:
	if holder == null or not is_instance_valid(holder):
		holder = CombatDirector.instance
	var stuck := Node3D.new()
	holder.add_child(stuck)
	var forward := -global_basis.z.normalized()
	var length := float(_look.get("length", 0.8))
	var depth := float(STICK_DEPTH.get(material, 0.2))
	if holder is Actor:
		# Dans un combattant, la pointe va jusqu'au plan de son image, en son milieu.
		var to_center := holder.global_position - point
		depth = clampf(Vector2(to_center.x, to_center.z).dot(Vector2(forward.x, forward.z)), 0.0, 0.6) + 0.06
	stuck.global_basis = global_basis.orthonormalized().rotated(global_basis.x.normalized(), randf_range(-0.08, 0.08)) \
		.rotated(Vector3.UP, randf_range(-0.1, 0.1))
	stuck.global_position = point - forward * (length * 0.5 + 0.14 - depth)
	for child in get_children():
		if child is MeshInstance3D and not (child as MeshInstance3D).material_override is ShaderMaterial:
			child.reparent(stuck, false)
	_planted = _planted.filter(func(node: Variant) -> bool: return is_instance_valid(node))
	_planted.append(stuck)
	while _planted.size() > MAX_PLANTED:
		(_planted.pop_front() as Node3D).queue_free()
	var rest := stuck.rotation
	var axis := Vector3(1.0, 0.0, 0.0)
	var tween := stuck.create_tween()
	for i in QUIVER.size():
		tween.tween_property(stuck, "rotation", rest + axis * deg_to_rad(QUIVER[i]), 0.045)
	tween.tween_interval(time)
	tween.tween_property(stuck, "scale", Vector3.ONE * 0.01, 0.25)
	tween.tween_callback(stuck.queue_free)


## Une flèche qui frappe du métal ricoche et retombe.
func _glance(point: Vector3, normal: Vector3) -> void:
	var bounce := Node3D.new()
	CombatDirector.instance.add_child(bounce)
	bounce.global_transform = global_transform
	bounce.global_position = point + normal * 0.3
	for child in get_children():
		if child is MeshInstance3D and not (child as MeshInstance3D).material_override is ShaderMaterial:
			child.reparent(bounce, false)
	var away := (_velocity.normalized().bounce(normal) * 1.5 + Vector3.UP).normalized() * 1.2
	var tween := bounce.create_tween().set_parallel()
	tween.tween_property(bounce, "global_position", bounce.global_position + away + Vector3.DOWN * 1.4, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(bounce, "rotation", bounce.rotation + Vector3(randf_range(4.0, 8.0), randf_range(-3.0, 3.0), 0.0), 0.5)
	tween.chain().tween_property(bounce, "scale", Vector3.ONE * 0.01, 0.2)
	tween.chain().tween_callback(bounce.queue_free)
