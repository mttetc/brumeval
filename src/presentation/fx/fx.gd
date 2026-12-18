## Fabrique d'effets ponctuels : chiffres, étincelles, éléments, ondes, brise.
## Tout est créé à la volée puis se détruit seul.
class_name Fx
extends RefCounted

const NORMAL := 0
const CRIT := 1
const WEAK := 2
const HEAL := 3
const HURT := 4

const STYLE := {
	NORMAL: {"color": Color(1.0, 0.97, 0.9), "size": 40},
	CRIT: {"color": Color(1.0, 0.82, 0.3), "size": 56},
	WEAK: {"color": Color(1.0, 0.62, 0.25), "size": 50},
	HEAL: {"color": Color(0.55, 1.0, 0.6), "size": 44},
	HURT: {"color": Color(1.0, 0.4, 0.38), "size": 44},
}

const RING_SHADER := preload("res://src/presentation/fx/ring.gdshader")
const STAR_SHADER := preload("res://src/presentation/fx/star.gdshader")
const CARD_ADD := preload("res://src/presentation/fx/fx_card_add.gdshader")
const CARD_MIX := preload("res://src/presentation/fx/fx_card_mix.gdshader")

## Planches de particules (Kenney, CC0 ; tools/fxgen/particles.py) : colonnes, lignes,
## et mélange par défaut : "add" pour ce qui brille, "mix" pour la matière.
const SHEETS := {
	"smoke": [4, 2, "mix"], "dust_ring": [2, 1, "mix"], "debris": [3, 1, "mix"], "crater": [3, 1, "mix"],
	"shock": [2, 2, "add"], "flame": [3, 2, "add"], "tongue": [4, 1, "add"], "bolt": [4, 1, "add"],
	"star": [4, 2, "add"], "slash": [4, 2, "add"], "streak": [4, 1, "add"],
}
## Cases de la planche "slash" : coups de lame, volutes, griffures.
const SLASH_ARCS := [0, 1, 2, 3]
const SLASH_TWIRLS := [4, 5, 6]
const SLASH_CLAW := 7

static var _font: Font
static var _additive_quad: QuadMesh
static var _soft_quad: QuadMesh
static var _soft_dot: Texture2D
static var _glyphs: Dictionary[String, Texture2D] = {}
static var _particle_textures: Dictionary[String, Texture2D] = {}
static var _sheets: Dictionary[String, Texture2D] = {}


static func font() -> Font:
	if _font == null:
		_font = load("res://assets/fonts/PixelifySans.ttf")
	return _font


static func color_for(damage_type: String) -> Color:
	match damage_type:
		"fire": return Color(2.4, 0.95, 0.3)
		"ice": return Color(0.75, 1.7, 2.4)
		"wind": return Color(0.9, 2.1, 1.2)
		"lightning": return Color(2.0, 1.8, 0.6)
		"light": return Color(2.3, 2.0, 1.1)
		"dark": return Color(1.3, 0.5, 2.0)
		"heal": return Color(0.9, 2.2, 1.0)
	return Color(1.8, 1.65, 1.35)


# --- Texte ------------------------------------------------------------------

static func number(parent: Node3D, at: Vector3, text: String, style: int) -> void:
	var info: Dictionary = STYLE[style]
	var label := _label(text, int(info["size"]), info["color"])
	parent.add_child(label)
	label.global_position = at + Vector3(randf_range(-0.25, 0.25), 0.0, 0.0)
	var tween := label.create_tween()
	label.scale = Vector3.ONE * 1.7
	tween.tween_property(label, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "global_position", label.global_position + Vector3.UP * 0.7, 0.75).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.3).set_delay(0.5)
	tween.tween_callback(label.queue_free)


static func tag(parent: Node3D, at: Vector3, text: String, style: int) -> void:
	var label := _label(text, 26, STYLE[style]["color"])
	parent.add_child(label)
	label.global_position = at
	var tween := label.create_tween()
	tween.tween_property(label, "global_position", at + Vector3.UP * 0.35, 0.6)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.25).set_delay(0.4)
	tween.tween_callback(label.queue_free)


static func _label(text: String, size: int, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = font()
	label.font_size = size
	label.outline_size = 14
	label.outline_modulate = Color(0.08, 0.05, 0.1)
	label.modulate = color
	label.pixel_size = 0.006
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.render_priority = 10
	label.outline_render_priority = 9
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return label


# --- Particules -------------------------------------------------------------

static func burst(parent: Node3D, at: Vector3, options: Dictionary) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	var one_shot: bool = options.get("one_shot", true)
	particles.one_shot = one_shot
	particles.amount = int(options.get("amount", 12))
	particles.lifetime = float(options.get("lifetime", 0.4))
	particles.explosiveness = float(options.get("explosiveness", 1.0 if one_shot else 0.0))
	particles.local_coords = false
	var process := ParticleProcessMaterial.new()
	process.direction = options.get("direction", Vector3.UP)
	process.spread = float(options.get("spread", 180.0))
	process.initial_velocity_min = float(options.get("speed_min", 2.0))
	process.initial_velocity_max = float(options.get("speed_max", 5.0))
	process.gravity = Vector3(0.0, -float(options.get("gravity", 9.0)), 0.0)
	process.damping_min = float(options.get("damping", 2.0))
	process.damping_max = float(options.get("damping", 2.0))
	process.scale_min = float(options.get("scale_min", 0.6))
	process.scale_max = float(options.get("scale_max", 1.2))
	process.color = options.get("color", Color.WHITE)
	if options.has("box"):
		process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		process.emission_box_extents = options["box"]
	elif options.has("sphere"):
		process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		process.emission_sphere_radius = options["sphere"]
	elif options.has("ring"):
		process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		process.emission_ring_axis = Vector3.UP
		process.emission_ring_radius = options["ring"]
		process.emission_ring_inner_radius = options["ring"] * 0.8
		process.emission_ring_height = 0.1
	# Planche : chaque particule tire une case au hasard et une orientation.
	var sheet := String(options.get("sheet", "smoke" if options.get("soft", false) else ""))
	if not sheet.is_empty():
		var layout: Array = SHEETS[sheet]
		var total := int(layout[0]) * int(layout[1])
		var cells: Array = options.get("frames", [0, total - 1])
		process.anim_offset_min = float(cells[0]) / total
		process.anim_offset_max = (float(cells[1]) + 0.999) / total
		process.angle_min = -180.0
		process.angle_max = 180.0
		var spin := float(options.get("spin", 20.0))
		process.angular_velocity_min = -spin
		process.angular_velocity_max = spin
	if options.has("orbit"):
		process.orbit_velocity_min = options["orbit"]
		process.orbit_velocity_max = options["orbit"]
	if options.has("tangential"):
		process.tangential_accel_min = options["tangential"]
		process.tangential_accel_max = options["tangential"]
	# Couleur au fil de la vie : une rampe donnée (braise : blanc, orange, rouge), sinon
	# la couleur qui s'éteint.
	var colors: Array = options.get("ramp", [Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array(range(colors.size()).map(func(i: int) -> float: return float(i) / (colors.size() - 1)))
	ramp.colors = PackedColorArray(colors)
	var ramp_texture := GradientTexture1D.new()
	ramp_texture.gradient = ramp
	process.color_ramp = ramp_texture
	if options.has("ramp") and not options.has("color"):
		process.color = Color.WHITE
	if options.has("grow") or options.has("shrink"):
		var curve := Curve.new()
		curve.add_point(Vector2(0.0, 0.6 if options.has("grow") else 1.0))
		curve.add_point(Vector2(1.0, float(options.get("grow", 0.0)) if options.has("grow") else 0.15))
		var curve_texture := CurveTexture.new()
		curve_texture.curve = curve
		process.scale_curve = curve_texture
	particles.process_material = process
	if sheet.is_empty():
		particles.draw_pass_1 = _quad(float(options.get("size", 0.07)), String(options.get("texture", "glow")))
	else:
		particles.draw_pass_1 = _sheet_quad(float(options.get("size", 0.07)), sheet, String(options.get("blend", SHEETS[sheet][2])))
	parent.add_child(particles)
	if particles.is_inside_tree():
		particles.global_position = at
	else:
		particles.position = at
	particles.emitting = true
	if one_shot:
		particles.finished.connect(particles.queue_free)
	return particles


## Petit disque doux en pixels (fumée, brume, poussière).
static func soft_dot() -> Texture2D:
	if _soft_dot == null:
		var image := Image.create(8, 8, false, Image.FORMAT_RGBA8)
		for y in 8:
			for x in 8:
				var d := Vector2(x - 3.5, y - 3.5).length() / 4.0
				image.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) * (1.0 if d < 0.75 else 0.5)))
		_soft_dot = ImageTexture.create_from_image(image)
	return _soft_dot


## Petits signes en pixels, blancs, à teinter : sceau (cercle et croix), rune
## (losange), bouclier de garde (disque cerclé).
static func glyph(kind: String) -> Texture2D:
	if _glyphs.has(kind):
		return _glyphs[kind]
	var rows: Array = {
		"seal": [
			"..xxxxx..",
			".x..x..x.",
			"x...x...x",
			"x...x...x",
			"xxxxxxxxx",
			"x...x...x",
			"x...x...x",
			".x..x..x.",
			"..xxxxx..",
		],
		"rune": [
			"....x....",
			"...xox...",
			"..xo.ox..",
			".xo...ox.",
			"xo..x..ox",
			".xo...ox.",
			"..xo.ox..",
			"...xox...",
			"....x....",
		],
		"ward": [
			"....xxxxxxx....",
			"..xxoooooooxx..",
			".xoo.......oox.",
			".xo....x....ox.",
			"xo.....x.....ox",
			"xo.....x.....ox",
			"xo...xxxxx...ox",
			"xo.....x.....ox",
			"xo.....x.....ox",
			"xo.....x.....ox",
			".xo.........ox.",
			".xoo.......oox.",
			"..xxoooooooxx..",
			"....xxxxxxx....",
		],
	}[kind]
	var size := 0
	for row: String in rows:
		size = maxi(size, row.length())
	var image := Image.create(size, rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			match row[x]:
				"x":
					image.set_pixel(x, y, Color(1, 1, 1, 1))
				"o":
					image.set_pixel(x, y, Color(1, 1, 1, 0.45))
	var texture := ImageTexture.create_from_image(image)
	_glyphs[kind] = texture
	return texture


## Signe flottant (sceau, rune) : un petit sprite lumineux tourné vers la caméra.
static func glyph_sprite(kind: String, color: Color, size: float) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = glyph(kind)
	sprite.modulate = color
	sprite.pixel_size = size / float(glyph(kind).get_width())
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.shaded = false
	sprite.no_depth_test = true
	sprite.render_priority = 5
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Halo doux derrière le signe : il se lit de loin, même sur l'herbe claire.
	var halo := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size * 2.2
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.albedo_texture = particle_texture("glow")
	material.albedo_color = Color(color.clamp(), 0.55)
	material.no_depth_test = true
	material.disable_fog = true
	material.render_priority = 4
	quad.material = material
	halo.mesh = quad
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.add_child(halo)
	return sprite


## Quad de particule. `size` garde le poids visuel des anciens carrés : les formes
## adoucies ont un bord qui s'éteint, leur quad est donc plus grand.
static func _quad(size: float, kind: String = "glow") -> QuadMesh:
	var quad := QuadMesh.new()
	var scale := {"glow": 2.2, "spark": 2.6, "shard": 1.8, "smoke": 1.5}
	quad.size = Vector2.ONE * size * float(scale.get(kind, 2.0))
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_MIX if kind == "smoke" else BaseMaterial3D.BLEND_MODE_ADD
	material.disable_fog = kind != "smoke"
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.albedo_texture = particle_texture(kind)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	quad.material = material
	return quad


## Particule tirée d'une planche. La matière (fumée, terre) prend la lumière du décor ;
## ce qui brille s'ajoute à l'image.
static func _sheet_quad(size: float, sheet: String, blend: String) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size * 2.4
	var material := StandardMaterial3D.new()
	var additive := blend == "add"
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if additive else BaseMaterial3D.SHADING_MODE_PER_VERTEX
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	material.disable_fog = additive
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.particles_anim_h_frames = int(SHEETS[sheet][0])
	material.particles_anim_v_frames = int(SHEETS[sheet][1])
	material.particles_anim_loop = false
	material.albedo_texture = sheet_texture(sheet)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	quad.material = material
	return quad


static func sheet_texture(sheet: String) -> Texture2D:
	if not _sheets.has(sheet):
		_sheets[sheet] = load("res://assets/fx/particles/%s.png" % sheet)
	return _sheets[sheet]


## Une case de planche, seule : un éclat face à la caméra, ou une trace à plat au sol
## (options "ground"). Elle passe de "from" à "grow" fois sa taille, tient "hold" de sa
## durée puis s'efface. "spin" la fait tourner (radians par seconde).
static func card(parent: Node3D, at: Vector3, sheet: String, cell: int, size: float, color: Color, duration: float, options: Dictionary = {}) -> MeshInstance3D:
	# "normal" : carte posée à plat sur une surface quelconque (mur, tronc), face à elle.
	var normal: Vector3 = options.get("normal", Vector3.ZERO)
	var ground: bool = options.get("ground", false) or normal != Vector3.ZERO
	var node := MeshInstance3D.new()
	if ground:
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE
		node.mesh = plane
	else:
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		node.mesh = quad
	var material := ShaderMaterial.new()
	var additive := String(options.get("blend", SHEETS[sheet][2])) == "add"
	material.shader = CARD_ADD if additive else CARD_MIX
	material.set_shader_parameter("sheet", sheet_texture(sheet))
	material.set_shader_parameter("frames", Vector2(SHEETS[sheet][0], SHEETS[sheet][1]))
	material.set_shader_parameter("frame", float(cell))
	material.set_shader_parameter("color", Color(color.r, color.g, color.b, 1.0).clamp() if additive else Color(color.r, color.g, color.b, 1.0))
	material.set_shader_parameter("intensity", maxf(maxf(color.r, color.g), maxf(color.b, 1.0)) * float(options.get("intensity", 1.0)))
	material.set_shader_parameter("billboard", not ground)
	var angle := float(options.get("angle", randf() * TAU))
	material.set_shader_parameter("angle", angle)
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	if normal != Vector3.ZERO:
		node.global_position = at + normal * 0.03
		var side := normal.cross(Vector3.FORWARD if absf(normal.z) < 0.9 else Vector3.RIGHT).normalized()
		node.global_basis = Basis(side, normal, side.cross(normal)).rotated(normal, angle)
	else:
		node.global_position = at + (Vector3.UP * 0.05 if ground else Vector3.ZERO)
		if ground:
			node.rotation.y = angle
	var start := float(options.get("from", 0.6))
	var end := float(options.get("grow", 1.0))
	node.scale = Vector3.ONE * size * start
	var alpha := color.a
	var tween := node.create_tween()
	tween.tween_property(node, "scale", Vector3.ONE * size * end, duration * float(options.get("expand", 0.6))) \
		.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	var hold := float(options.get("hold", 0.0))
	tween.parallel().tween_method(func(v: float) -> void: material.set_shader_parameter("fade", v * alpha), 1.0, 1.0, duration * hold)
	tween.parallel().tween_method(func(v: float) -> void: material.set_shader_parameter("fade", v * alpha), 1.0, 0.0, duration * (1.0 - hold)) \
		.set_delay(duration * hold)
	if options.has("spin"):
		tween.parallel().tween_method(func(v: float) -> void: material.set_shader_parameter("angle", v), angle, angle + float(options["spin"]) * duration, duration)
	tween.tween_callback(node.queue_free)
	return node


## Formes des particules : halo rond (glow), étincelle à quatre branches (spark),
## éclat de glace effilé (shard), volute de fumée irrégulière (smoke).
static func particle_texture(kind: String) -> Texture2D:
	if _particle_textures.has(kind):
		return _particle_textures[kind]
	var n := 32
	var image := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.12
	noise.seed = 3
	for y in n:
		for x in n:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / float(n) * 2.0 - Vector2.ONE
			var r := p.length()
			var a := 0.0
			match kind:
				"glow":
					a = exp(-r * r * 6.0) * 0.75 + clampf(1.0 - r * 3.2, 0.0, 1.0)
				"spark":
					var arms := maxf(exp(-absf(p.x) * 16.0 - absf(p.y) * 2.6), exp(-absf(p.y) * 16.0 - absf(p.x) * 2.6))
					a = arms + exp(-r * r * 22.0) + exp(-r * r * 4.0) * 0.25
				"shard":
					var d := absf(p.x) * 3.0 + absf(p.y) * 1.05
					a = clampf((1.0 - d) * 6.0, 0.0, 1.0) * (0.65 + 0.35 * clampf(1.0 - absf(p.x) * 6.0, 0.0, 1.0))
				"smoke":
					var wobble := noise.get_noise_2d(x, y) * 0.35
					a = clampf((1.0 - r + wobble) * 1.6, 0.0, 1.0) * 0.8
			image.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	image.generate_mipmaps()
	_particle_textures[kind] = ImageTexture.create_from_image(image)
	return _particle_textures[kind]


static func light(parent: Node3D, at: Vector3, color: Color, energy: float, radius: float, duration: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = color.clamp()
	lamp.light_energy = energy
	lamp.omni_range = radius
	parent.add_child(lamp)
	lamp.global_position = at
	var tween := lamp.create_tween()
	tween.tween_property(lamp, "light_energy", 0.0, duration)
	tween.tween_callback(lamp.queue_free)


static func star(parent: Node3D, at: Vector3, color: Color, size: float, duration: float) -> void:
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE
	quad.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = STAR_SHADER
	material.set_shader_parameter("color", color.clamp())
	material.set_shader_parameter("intensity", maxf(color.r, maxf(color.g, color.b)) * 1.5)
	quad.material_override = material
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(quad)
	quad.global_position = at
	quad.scale = Vector3.ONE * size * 0.4
	quad.rotation.z = randf() * TAU
	var tween := quad.create_tween()
	tween.tween_property(quad, "scale", Vector3.ONE * size, duration * 0.35).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_method(func(v: float) -> void: material.set_shader_parameter("fade", v), 1.0, 0.0, duration)
	tween.tween_callback(quad.queue_free)


static func ring(parent: Node3D, at: Vector3, radius: float, color: Color, duration: float, thickness: float = 0.12) -> void:
	var disc := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE * 2.0
	disc.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = RING_SHADER
	material.set_shader_parameter("color", color.clamp())
	material.set_shader_parameter("intensity", maxf(color.r, maxf(color.g, color.b)) * 1.2)
	material.set_shader_parameter("thickness", thickness)
	disc.material_override = material
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(disc)
	disc.global_position = at + Vector3.UP * 0.06
	disc.scale = Vector3.ONE * radius * 0.2
	var tween := disc.create_tween()
	tween.tween_property(disc, "scale", Vector3.ONE * radius, duration).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_method(func(v: float) -> void: material.set_shader_parameter("fade", v), 1.0, 0.0, duration)
	tween.tween_callback(disc.queue_free)


# --- Effets composés --------------------------------------------------------

## Impact d'un coup. Sa forme dit l'arme : une lame laisse une entaille de lumière en
## travers de la cible, une arme contondante un éclat rond, une griffe trois sillons.
static func impact(parent: Node3D, at: Vector3, color: Color, strength: float, style: String = "") -> void:
	var hot := Color(minf(color.r * 1.4 + 0.4, 2.4), minf(color.g * 1.4 + 0.4, 2.4), minf(color.b * 1.4 + 0.4, 2.4))
	card(parent, at, "star", [1, 2, 3].pick_random(), 1.1 + strength * 0.45, hot, 0.13, {"from": 0.35, "grow": 1.0, "expand": 0.4})
	if style == "blade":
		card(parent, at, "slash", SLASH_ARCS.pick_random(), 1.5 + strength * 0.4, Color(2.2, 2.1, 1.9), 0.17,
			{"from": 0.8, "grow": 1.15, "angle": randf_range(-0.9, 0.9) + (PI if randf() < 0.5 else 0.0)})
	elif style == "blunt":
		# Coup sourd : une onde de choc brève, la poussière chassée et quelques éclats, pas
		# de grande lueur (une masse écrase, elle ne brille pas).
		card(parent, at, "shock", randi() % 4, 1.0 + strength * 0.35, Color(1.3, 1.2, 1.05, 0.7), 0.16, {"from": 0.25, "grow": 1.0, "expand": 0.9})
		burst(parent, at, {"sheet": "smoke", "amount": 4, "lifetime": 0.5, "spread": 90.0, "speed_min": 0.6, "speed_max": 1.6,
			"gravity": -0.4, "damping": 3.0, "size": 0.2 + strength * 0.05, "grow": 1.8,
			"ramp": [Color(0.75, 0.72, 0.66, 0.0), Color(0.75, 0.72, 0.66, 0.55), Color(0.75, 0.72, 0.66, 0.0)]})
		burst(parent, at, {"sheet": "debris", "amount": 3 + int(strength * 2), "lifetime": 0.45, "spread": 70.0, "speed_min": 2.5,
			"speed_max": 4.5, "gravity": 16.0, "damping": 0.8, "size": 0.06, "spin": 500.0,
			"ramp": [Color(0.42, 0.4, 0.38, 1.0), Color(0.42, 0.4, 0.38, 1.0), Color(0.42, 0.4, 0.38, 0.0)]})
	elif style == "claw":
		card(parent, at, "slash", SLASH_CLAW, 1.3 + strength * 0.3, Color(2.0, 1.7, 1.6), 0.2, {"from": 0.9, "grow": 1.05})
	burst(parent, at, {"amount": int(8 + strength * 6), "lifetime": 0.35, "speed_min": 3.0, "speed_max": 6.0 + strength * 2.0,
		"gravity": 12.0, "color": color, "size": 0.05, "damping": 4.0, "texture": "spark", "shrink": true})
	light(parent, at, color, 1.6 * strength, 3.5, 0.14)


## Coup porté au sol (Écrasement du gardien, Bond fendant) : éclair du choc, onde qui
## court sur le sol, anneau de poussière, mottes de terre projetées, et la marque laissée
## dans le sol, qui reste un instant.
static func ground_slam(parent: Node3D, center: Vector3, radius: float) -> void:
	var dust := Color(0.58, 0.52, 0.44)
	var earth := Color(0.28, 0.22, 0.16)
	card(parent, center, "crater", randi() % 3, radius * 1.6, Color(0.13, 0.1, 0.07, 1.0), 2.6,
		{"ground": true, "from": 0.7, "grow": 1.0, "expand": 0.15, "hold": 0.55})
	card(parent, center, "shock", 0, radius * 2.4, Color(1.0, 0.92, 0.78, 0.55), 0.38, {"ground": true, "from": 0.2, "grow": 1.0, "expand": 1.0})
	card(parent, center, "dust_ring", 1, radius * 2.5, Color(dust.r, dust.g, dust.b, 0.9), 1.0, {"ground": true, "from": 0.3, "grow": 1.0, "expand": 0.7})
	card(parent, center + Vector3.UP * 0.3, "crater", randi() % 3, radius * 0.8, Color(0.9, 0.78, 0.6), 0.1, {"blend": "add", "from": 0.5, "expand": 0.5})
	burst(parent, center + Vector3.UP * 0.25, {"sheet": "smoke", "amount": int(10 + radius * 3), "lifetime": 1.3, "ring": radius * 0.6,
		"spread": 75.0, "speed_min": 1.0, "speed_max": 2.6, "gravity": -0.5, "damping": 2.2, "size": 0.28 + radius * 0.06, "grow": 2.2,
		"ramp": [Color(dust.r, dust.g, dust.b, 0.0), Color(dust.r, dust.g, dust.b, 0.85), Color(dust.r, dust.g, dust.b, 0.0)]})
	burst(parent, center + Vector3.UP * 0.2, {"sheet": "debris", "amount": int(10 + radius * 4), "lifetime": 0.75, "sphere": radius * 0.3,
		"spread": 40.0, "speed_min": 3.5, "speed_max": 7.0, "gravity": 18.0, "damping": 0.5, "size": 0.13, "spin": 400.0,
		"ramp": [Color(earth.r, earth.g, earth.b, 1.0), Color(earth.r, earth.g, earth.b, 1.0), Color(earth.r, earth.g, earth.b, 0.0)]})


static func charge(actor: Actor, duration: float) -> void:
	var color := Color(1.6, 1.4, 1.0)
	burst(actor, actor.global_position + Vector3.UP * 0.7, {"amount": 18, "lifetime": duration, "explosiveness": 0.3,
		"speed_min": -2.4, "speed_max": -1.6, "gravity": 0.0, "sphere": 1.1, "color": color, "size": 0.05, "damping": 0.0})
	var tween := actor.create_tween()
	tween.tween_method(func(v: float) -> void: actor.sprite.set_emission(v), 0.0, 0.5, duration)
	tween.tween_method(func(v: float) -> void: actor.sprite.set_emission(v), 0.5, 0.0, 0.15)


static func dust(parent: Node3D, at: Vector3, amount: int = 6) -> void:
	burst(parent, at + Vector3.UP * 0.05, {"amount": amount, "lifetime": 0.45, "speed_min": 0.6, "speed_max": 1.6, "gravity": -0.6,
		"spread": 70.0, "color": Color(0.75, 0.68, 0.55, 0.7), "size": 0.09, "damping": 3.0, "box": Vector3(0.2, 0.0, 0.2)})


static func area(parent: Node3D, center: Vector3, radius: float, element: String, hits: int) -> void:
	var color := color_for(element)
	ring(parent, center, radius, color, 0.45)
	element_burst(parent, center, element, radius)
	if hits > 1:
		burst(parent, center + Vector3.UP * 4.0, {"amount": hits * 6, "lifetime": 0.35, "explosiveness": 0.6, "direction": Vector3.DOWN,
			"spread": 6.0, "speed_min": 14.0, "speed_max": 18.0, "gravity": 0.0, "box": Vector3(radius * 0.8, 0.1, radius * 0.8),
			"color": Color(1.5, 1.4, 1.1), "size": 0.08})


static func element(parent: Node3D, at: Vector3, kind: String, scale: float) -> void:
	element_burst(parent, at, kind, scale)


## Éclat d'un élément. Chaque élément a sa matière : braises qui montent et fumée
## (feu), éclats qui retombent et brume (glace), étincelles (foudre), étoiles qui
## s'élèvent lentement (lumière), volutes qui tournent (vent).
static func element_burst(parent: Node3D, at: Vector3, kind: String, scale: float) -> void:
	var color := color_for(kind)
	# Fumée et brume se répartissent sur la zone sans grossir avec elle : un grand sort
	# ne doit pas masquer le combat.
	var puff := clampf(scale, 0.8, 1.3)
	var puffs := int(5 * minf(scale, 2.0)) + 3
	match kind:
		"fire":
			burst(parent, at, {"amount": int(22 * scale) + 8, "lifetime": 0.75, "speed_min": 1.0, "speed_max": 3.8, "gravity": -4.0,
				"ramp": [Color(1.6, 1.45, 1.0, 1.0), Color(1.5, 0.7, 0.2, 1.0), Color(0.9, 0.2, 0.06, 0.8), Color(0.4, 0.05, 0.02, 0.0)],
				"size": 0.1, "sphere": 0.35 * scale, "damping": 1.5, "shrink": true})
			burst(parent, at + Vector3.UP * 0.3, {"amount": puffs, "lifetime": 1.0, "speed_min": 0.4, "speed_max": 1.2,
				"gravity": -1.4, "soft": true, "size": 0.26 * puff, "sphere": 0.3 * scale, "damping": 1.0, "grow": 1.6,
				"ramp": [Color(0.3, 0.26, 0.24, 0.0), Color(0.28, 0.24, 0.22, 0.3), Color(0.2, 0.19, 0.19, 0.0)]})
			star(parent, at, Color(2.2, 1.3, 0.5), 1.4 * puff, 0.18)
			light(parent, at, Color(1.0, 0.55, 0.2), 3.0, 5.0, 0.35)
		"ice":
			burst(parent, at, {"amount": int(16 * scale) + 6, "lifetime": 0.6, "speed_min": 3.0, "speed_max": 7.0, "gravity": 14.0,
				"ramp": [Color(1.6, 1.9, 2.2, 1.0), Color(0.7, 1.3, 2.0, 1.0), Color(0.5, 0.9, 1.6, 0.0)],
				"size": 0.09, "damping": 2.5, "texture": "shard"})
			burst(parent, at, {"amount": puffs, "lifetime": 0.9, "speed_min": 0.3, "speed_max": 1.0, "gravity": -0.3,
				"soft": true, "size": 0.3 * puff, "sphere": 0.4 * scale, "grow": 1.5,
				"ramp": [Color(0.8, 0.92, 1.0, 0.0), Color(0.8, 0.92, 1.0, 0.28), Color(0.8, 0.92, 1.0, 0.0)]})
			ring(parent, Vector3(at.x, at.y - 0.7, at.z) if at.y > 0.5 else at, 1.2 * scale, color, 0.5, 0.3)
		"lightning":
			Bolt.strike(parent, at, color)
			burst(parent, at, {"amount": int(14 * scale) + 6, "lifetime": 0.3, "speed_min": 4.0, "speed_max": 9.0, "gravity": 6.0,
				"ramp": [Color(2.0, 2.0, 1.6, 1.0), Color(1.4, 1.3, 2.2, 0.0)], "size": 0.05, "texture": "spark", "damping": 5.0})
			light(parent, at, Color(0.9, 0.9, 1.0), 6.0, 8.0, 0.2)
		"light", "heal":
			burst(parent, at, {"amount": int(20 * scale) + 6, "lifetime": 1.0, "speed_min": 0.4, "speed_max": 1.8, "gravity": -2.2,
				"ramp": [Color(2.0, 1.9, 1.4, 0.0), Color(2.0, 1.8, 1.1, 1.0), Color(1.6, 1.3, 0.6, 0.0)],
				"size": 0.06, "ring": 0.6 * scale, "damping": 0.5, "texture": "spark"})
			burst(parent, at, {"amount": int(10 * scale) + 4, "lifetime": 0.7, "speed_min": 0.2, "speed_max": 0.8, "gravity": -1.0,
				"ramp": [Color(1.4, 1.3, 0.9, 0.8), Color(1.2, 1.0, 0.5, 0.0)], "size": 0.12, "sphere": 0.4 * scale, "grow": 1.4})
			light(parent, at, Color(1.0, 0.9, 0.6), 2.5, 5.0, 0.5)
		"arcane":
			burst(parent, at, {"amount": int(18 * scale) + 6, "lifetime": 0.45, "speed_min": 2.0, "speed_max": 5.0, "gravity": 0.0,
				"ramp": [Color(1.9, 1.6, 2.4, 1.0), Color(1.1, 0.6, 2.0, 1.0), Color(0.5, 0.2, 1.2, 0.0)],
				"size": 0.06, "damping": 6.0, "texture": "spark", "shrink": true})
			card(parent, at, "shock", randi() % 4, 1.5 * puff, Color(1.4, 0.9, 2.2, 0.9), 0.3, {"from": 0.2, "grow": 1.0, "expand": 0.8})
			star(parent, at, Color(1.8, 1.4, 2.4), 1.2 * puff, 0.16)
			light(parent, at, Color(0.75, 0.5, 1.0), 3.0, 4.5, 0.3)
		"wind":
			burst(parent, at, {"amount": int(24 * scale) + 6, "lifetime": 0.65, "speed_min": 1.0, "speed_max": 2.2, "gravity": -1.0,
				"ramp": [Color(1.4, 2.0, 1.5, 0.0), Color(1.2, 2.0, 1.3, 0.9), Color(0.8, 1.6, 1.0, 0.0)],
				"size": 0.06, "ring": 0.5 * scale, "orbit": 1.6, "damping": 0.5})


## Ce qui gicle de la surface touchée par un projectile, selon sa matière : copeaux
## (bois), étincelles et poussière grise (pierre, métal), mottes et poussière (terre),
## brins et feuilles (buisson, foin), gouttes et rond dans l'eau.
static func surface_hit(parent: Node3D, at: Vector3, normal: Vector3, material: String, strength: float = 1.0) -> void:
	var out := (normal + Vector3.UP * 0.4).normalized()
	match material:
		"wood":
			burst(parent, at, {"sheet": "debris", "amount": int(5 * strength) + 2, "lifetime": 0.5, "direction": out, "spread": 50.0,
				"speed_min": 1.8, "speed_max": 3.6, "gravity": 14.0, "damping": 1.0, "size": 0.07, "spin": 500.0,
				"ramp": [Color(0.4, 0.27, 0.15, 1.0), Color(0.34, 0.22, 0.12, 1.0), Color(0.34, 0.22, 0.12, 0.0)]})
		"stone", "metal":
			burst(parent, at, {"amount": int(8 * strength) + 3, "lifetime": 0.28, "direction": out, "spread": 60.0,
				"speed_min": 3.0, "speed_max": 6.5, "gravity": 12.0, "damping": 3.0, "size": 0.04, "texture": "spark", "shrink": true,
				"ramp": [Color(2.2, 2.0, 1.5, 1.0), Color(1.6, 1.0, 0.4, 0.0)]})
			burst(parent, at, {"sheet": "smoke", "amount": 3, "lifetime": 0.6, "direction": out, "spread": 40.0, "speed_min": 0.4,
				"speed_max": 1.0, "gravity": -0.3, "size": 0.16 * strength, "grow": 1.8,
				"ramp": [Color(0.62, 0.6, 0.56, 0.0), Color(0.62, 0.6, 0.56, 0.6), Color(0.62, 0.6, 0.56, 0.0)]})
		"ground":
			burst(parent, at, {"sheet": "debris", "amount": int(4 * strength) + 2, "lifetime": 0.45, "direction": out, "spread": 45.0,
				"speed_min": 1.5, "speed_max": 3.0, "gravity": 14.0, "damping": 1.0, "size": 0.06, "spin": 300.0,
				"ramp": [Color(0.3, 0.24, 0.17, 1.0), Color(0.3, 0.24, 0.17, 1.0), Color(0.3, 0.24, 0.17, 0.0)]})
			burst(parent, at, {"sheet": "smoke", "amount": 3, "lifetime": 0.55, "direction": out, "spread": 50.0, "speed_min": 0.3,
				"speed_max": 0.9, "gravity": -0.2, "size": 0.15 * strength, "grow": 1.8,
				"ramp": [Color(0.6, 0.53, 0.42, 0.0), Color(0.6, 0.53, 0.42, 0.65), Color(0.6, 0.53, 0.42, 0.0)]})
		"soft":
			burst(parent, at, {"amount": int(6 * strength) + 3, "lifetime": 0.7, "direction": out, "spread": 70.0,
				"speed_min": 1.0, "speed_max": 2.5, "gravity": 3.0, "damping": 2.5, "size": 0.06, "tangential": 2.0,
				"ramp": [Color(0.5, 0.62, 0.3, 1.0), Color(0.42, 0.52, 0.24, 1.0), Color(0.42, 0.52, 0.24, 0.0)]})
		"water":
			burst(parent, at, {"amount": int(10 * strength) + 4, "lifetime": 0.5, "spread": 25.0, "speed_min": 2.0,
				"speed_max": 3.8, "gravity": 12.0, "damping": 0.5, "size": 0.05, "texture": "shard",
				"ramp": [Color(1.2, 1.35, 1.45, 0.9), Color(0.85, 1.0, 1.1, 0.0)]})
			ring(parent, at, 0.5 * strength, Color(0.9, 1.0, 1.05, 0.7), 0.5, 0.06)


## Marque laissée par un sort sur ce qu'il touche, qui s'efface : suie (feu), givre
## (glace), brûlure claire (lumière), trace violette (arcane), roussi (foudre).
static func mark(parent: Node3D, at: Vector3, normal: Vector3, element: String, size: float = 1.0) -> void:
	var tint: Color
	match element:
		"fire":
			tint = Color(0.12, 0.08, 0.06, 0.85)
		"ice":
			tint = Color(0.82, 0.93, 1.0, 0.75)
		"light":
			tint = Color(0.95, 0.85, 0.55, 0.45)
		"arcane":
			tint = Color(0.45, 0.3, 0.65, 0.55)
		"lightning":
			tint = Color(0.18, 0.16, 0.2, 0.7)
		_:
			return
	card(parent, at, "crater", randi() % 3, size, tint, 3.2, {"normal": normal, "from": 0.6, "grow": 1.0, "expand": 0.12, "hold": 0.6})


static func break_burst(parent: Node3D, target: Actor) -> void:
	var at := target.global_position + Vector3.UP * (0.8 if target.radius < 0.8 else 2.0)
	var label := _label("BRISE !", 72, Color(1.0, 0.86, 0.35))
	parent.add_child(label)
	label.global_position = at + Vector3.UP * 1.1
	label.scale = Vector3.ONE * 2.2
	var tween := label.create_tween()
	tween.tween_property(label, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.55)
	tween.tween_property(label, "modulate:a", 0.0, 0.3)
	tween.tween_callback(label.queue_free)
	burst(parent, at, {"amount": 36, "lifetime": 0.8, "speed_min": 4.0, "speed_max": 9.0, "gravity": 10.0,
		"color": Color(1.4, 1.6, 2.2), "size": 0.12, "damping": 1.5})
	ring(parent, target.global_position, 3.5, Color(1.6, 1.4, 0.8), 0.6, 0.2)
	star(parent, at, Color(2.0, 1.8, 1.2), 3.0, 0.3)
	light(parent, at, Color(1.0, 0.9, 0.7), 8.0, 9.0, 0.35)
