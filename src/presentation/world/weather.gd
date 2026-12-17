## Météo et petites vies de l'air autour du héros : pluie certains jours,
## feuilles en forêt, lucioles la nuit, poussières dorées au soleil.
class_name Weather
extends Node3D

## Pluie forcée pour les tests (--rain=0.8) ; négatif = météo normale.
static var force_rain: float = -1.0

var raining: float = 0.0
var target: Node3D
var _rain: GPUParticles3D
var _splash: GPUParticles3D
var _leaves: GPUParticles3D
var _fireflies: GPUParticles3D
var _motes: GPUParticles3D
var _rain_sound := AudioStreamPlayer.new()


func _ready() -> void:
	_rain = _particles(1400, 0.9, Vector3(16, 0.5, 16), Vector3(0, 11, 0), _streak())
	var rain_process := _rain.process_material as ParticleProcessMaterial
	rain_process.direction = Vector3(0.15, -1, 0)
	rain_process.spread = 2.0
	rain_process.initial_velocity_min = 16.0
	rain_process.initial_velocity_max = 19.0
	rain_process.gravity = Vector3(0, -10, 0)
	rain_process.color = Color(0.72, 0.8, 0.95, 0.3)

	_splash = _particles(150, 0.16, Vector3(14, 0.02, 14), Vector3(0, 0.04, 0), _dot(0.05, false))
	var splash_process := _splash.process_material as ParticleProcessMaterial
	splash_process.direction = Vector3.UP
	splash_process.spread = 50.0
	splash_process.initial_velocity_min = 0.8
	splash_process.initial_velocity_max = 1.6
	splash_process.gravity = Vector3(0, -9, 0)
	splash_process.color = Color(0.8, 0.88, 1.0, 0.35)

	_leaves = _particles(28, 9.0, Vector3(14, 1, 10), Vector3(0, 7, -2), _dot(0.09, false))
	var leaf_process := _leaves.process_material as ParticleProcessMaterial
	leaf_process.direction = Vector3(0.4, -1, 0.1)
	leaf_process.spread = 30.0
	leaf_process.initial_velocity_min = 0.4
	leaf_process.initial_velocity_max = 0.9
	leaf_process.gravity = Vector3(0.25, -0.35, 0)
	leaf_process.turbulence_enabled = true
	leaf_process.turbulence_noise_strength = 1.4
	leaf_process.turbulence_noise_scale = 3.0
	leaf_process.angle_min = -180.0
	leaf_process.angle_max = 180.0
	leaf_process.angular_velocity_min = -160.0
	leaf_process.angular_velocity_max = 160.0
	var leaf_colors := Gradient.new()
	leaf_colors.set_color(0, Color(0.85, 0.5, 0.2))
	leaf_colors.set_color(1, Color(0.55, 0.65, 0.25))
	var leaf_texture := GradientTexture1D.new()
	leaf_texture.gradient = leaf_colors
	leaf_process.color_initial_ramp = leaf_texture

	_fireflies = _particles(46, 7.0, Vector3(13, 1.0, 10), Vector3(0, 1.2, 0), _dot(0.07, true))
	var fly_process := _fireflies.process_material as ParticleProcessMaterial
	fly_process.gravity = Vector3.ZERO
	fly_process.initial_velocity_min = 0.1
	fly_process.initial_velocity_max = 0.3
	fly_process.spread = 180.0
	fly_process.turbulence_enabled = true
	fly_process.turbulence_noise_strength = 0.8
	fly_process.turbulence_noise_scale = 2.0
	fly_process.color = Color(1.6, 2.2, 0.6)
	_blink(fly_process)

	_motes = _particles(60, 8.0, Vector3(12, 1.5, 9), Vector3(0, 1.5, 0), _dot(0.04, true))
	var mote_process := _motes.process_material as ParticleProcessMaterial
	mote_process.gravity = Vector3(0.05, 0.02, 0)
	mote_process.initial_velocity_min = 0.02
	mote_process.initial_velocity_max = 0.1
	mote_process.spread = 180.0
	mote_process.turbulence_enabled = true
	mote_process.turbulence_noise_strength = 0.3
	mote_process.color = Color(1.4, 1.2, 0.8, 0.7)
	_blink(mote_process)

	var rain_stream := load("res://assets/audio/music/rain.ogg") as AudioStreamOggVorbis
	if rain_stream != null:
		rain_stream.loop = true
		_rain_sound.stream = rain_stream
	_rain_sound.bus = &"Sfx"
	_rain_sound.volume_db = -80.0
	add_child(_rain_sound)


## Pluie du jour : un jour sur trois environ, quelques heures l'après-midi.
static func rain_amount(day: int, hour: float) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = day * 7919 + 17
	if rng.randf() > 0.34 and day != 2:
		return 0.0
	var start := rng.randf_range(10.0, 17.0)
	var length := rng.randf_range(2.0, 5.0)
	var into := hour - start
	if into < 0.0 or into > length:
		return 0.0
	return clampf(minf(into, length - into) / 0.4, 0.0, 1.0)


func update(hour: float, day: int, zone_music: String, night: float, interior: bool) -> void:
	if target != null:
		global_position = target.global_position
	raining = 0.0 if interior else (force_rain if force_rain >= 0.0 else rain_amount(day, hour))
	_rain.emitting = raining > 0.05
	_splash.emitting = raining > 0.05
	_rain.amount_ratio = raining
	_splash.amount_ratio = raining
	_leaves.emitting = not interior and zone_music == "forest" and raining < 0.5
	_fireflies.emitting = not interior and night > 0.6 and raining < 0.2
	_motes.emitting = not interior and night < 0.3 and raining < 0.1
	if _rain_sound.stream != null:
		var volume := linear_to_db(maxf(raining, 0.0001)) - 6.0
		_rain_sound.volume_db = volume
		if raining > 0.01 and not _rain_sound.playing:
			_rain_sound.play()
		elif raining <= 0.01 and _rain_sound.playing:
			_rain_sound.stop()


func _particles(amount: int, lifetime: float, box: Vector3, offset: Vector3, mesh: Mesh) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = lifetime
	particles.local_coords = false
	particles.emitting = false
	particles.preprocess = minf(lifetime, 3.0)
	particles.visibility_aabb = AABB(Vector3(-20, -14, -20), Vector3(40, 30, 40))
	particles.position = offset
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = box
	particles.process_material = process
	particles.draw_pass_1 = mesh
	add_child(particles)
	return particles


func _blink(process: ParticleProcessMaterial) -> void:
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.2, Color(1, 1, 1, 1))
	fade.add_point(0.5, Color(1, 1, 1, 0.3))
	fade.add_point(0.75, Color(1, 1, 1, 1))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	var texture := GradientTexture1D.new()
	texture.gradient = fade
	process.color_ramp = texture


func _streak() -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.02, 0.5)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	material.billboard_keep_scale = true
	material.disable_fog = true
	quad.material = material
	return quad


func _dot(size: float, glow: bool) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.disable_fog = true
	if glow:
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	quad.material = material
	return quad
