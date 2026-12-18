## Lumière et ambiance : soleil et lune qui suivent l'heure, brouillard
## volumétrique, lueur, occlusion, étalonnage. `night_factor` sert aux fenêtres
## et aux torches.
class_name Atmosphere
extends Node3D

# heure : [élévation du soleil, couleur, énergie, couleur ambiante, énergie ambiante, couleur du brouillard]
const KEYS := [
	[0.0, 40.0, Color(0.6, 0.72, 1.0), 0.7, Color(0.34, 0.44, 0.74), 0.8, Color(0.16, 0.21, 0.36)],
	[4.5, 40.0, Color(0.6, 0.72, 1.0), 0.7, Color(0.34, 0.44, 0.74), 0.8, Color(0.16, 0.21, 0.36)],
	[6.0, 6.0, Color(1.0, 0.56, 0.38), 1.1, Color(0.42, 0.4, 0.58), 0.5, Color(0.62, 0.5, 0.52)],
	[8.5, 28.0, Color(1.0, 0.85, 0.64), 2.5, Color(0.4, 0.52, 0.78), 0.36, Color(0.7, 0.74, 0.78)],
	[12.5, 58.0, Color(1.0, 0.95, 0.84), 2.9, Color(0.42, 0.55, 0.82), 0.34, Color(0.74, 0.8, 0.86)],
	[16.5, 32.0, Color(1.0, 0.83, 0.58), 2.6, Color(0.44, 0.5, 0.76), 0.34, Color(0.78, 0.72, 0.66)],
	[19.0, 7.0, Color(1.0, 0.48, 0.28), 1.2, Color(0.44, 0.36, 0.56), 0.48, Color(0.66, 0.42, 0.42)],
	[20.8, 40.0, Color(0.6, 0.72, 1.0), 0.7, Color(0.34, 0.44, 0.74), 0.8, Color(0.16, 0.21, 0.36)],
	[24.0, 40.0, Color(0.6, 0.72, 1.0), 0.7, Color(0.34, 0.44, 0.74), 0.8, Color(0.16, 0.21, 0.36)],
]

var sun := DirectionalLight3D.new()
var environment := Environment.new()
var night_factor: float = 0.0
var interior: bool = false
## Ciel couvert (pluie) : moins de soleil, plus de brume, couleurs plus froides.
var overcast: float = 0.0

var _world := WorldEnvironment.new()
var _sky := ProceduralSkyMaterial.new()


func _ready() -> void:
	var sky := Sky.new()
	sky.sky_material = _sky
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 1.12
	# Courbe AgX plus tendue : noirs plus profonds, lumières plus franches (mieux que le
	# contraste d'étalonnage, qui écrase les couleurs).
	environment.tonemap_agx_contrast = 1.55
	environment.glow_enabled = true
	environment.glow_intensity = 0.9
	environment.glow_strength = 1.0
	# Lueur réservée aux vraies sources (lampes, sorts) : pas de halo sur le sol au soleil.
	environment.glow_bloom = 0.02
	environment.glow_hdr_threshold = 1.1
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	for level in 7:
		environment.set_glow_level(level, 1.0 if level in [1, 2, 3, 4] else 0.0)
	environment.ssao_enabled = true
	environment.ssao_radius = 1.4
	environment.ssao_intensity = 1.6
	environment.fog_enabled = true
	environment.fog_density = 0.006
	environment.fog_sun_scatter = 0.25
	environment.fog_height = -0.5
	environment.fog_height_density = 0.08
	environment.volumetric_fog_enabled = true
	environment.volumetric_fog_density = 0.012
	environment.volumetric_fog_anisotropy = 0.65
	environment.volumetric_fog_length = 48.0
	environment.adjustment_enabled = true
	environment.adjustment_saturation = 1.1
	environment.adjustment_contrast = 1.04
	_world.environment = environment
	add_child(_world)

	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 45.0
	sun.light_angular_distance = 1.2
	sun.shadow_blur = 1.0
	sun.light_volumetric_fog_energy = 2.6
	add_child(sun)


func update(hour: float) -> void:
	var a: Array = KEYS[0]
	var b: Array = KEYS[1]
	for i in KEYS.size() - 1:
		if hour >= float(KEYS[i][0]) and hour <= float(KEYS[i + 1][0]):
			a = KEYS[i]
			b = KEYS[i + 1]
			break
	var t := inverse_lerp(float(a[0]), float(b[0]), hour) if b[0] != a[0] else 0.0
	var elevation := lerpf(a[1], b[1], t)
	sun.light_color = (a[2] as Color).lerp(b[2], t)
	sun.light_energy = lerpf(a[3], b[3], t) * (0.0 if interior else 1.0)
	environment.ambient_light_color = (a[4] as Color).lerp(b[4], t)
	environment.ambient_light_energy = lerpf(a[5], b[5], t)
	var fog: Color = (a[6] as Color).lerp(b[6], t)
	environment.fog_light_color = fog
	environment.volumetric_fog_albedo = fog.lightened(0.2)
	_sky.sky_top_color = fog.darkened(0.3)
	_sky.sky_horizon_color = fog
	_sky.ground_horizon_color = fog
	night_factor = clampf(1.0 - inverse_lerp(0.7, 1.1, lerpf(a[3], b[3], t)), 0.0, 1.0)
	if hour >= 20.0 or hour < 5.0:
		night_factor = 1.0
	# Soleil venant du fond à gauche : les ombres tombent vers le bas de l'écran, à droite.
	sun.rotation_degrees = Vector3(-elevation, -35.0, 0.0)
	if overcast > 0.0:
		sun.light_energy *= lerpf(1.0, 0.3, overcast)
		environment.ambient_light_color = environment.ambient_light_color.lerp(Color(0.5, 0.56, 0.66), overcast * 0.6)
		environment.fog_light_color = environment.fog_light_color.lerp(Color(0.52, 0.56, 0.62), overcast)
		_sky.sky_top_color = _sky.sky_top_color.lerp(Color(0.4, 0.44, 0.5), overcast)
	# De jour, l'air reste clair : la brume monte le soir, la nuit et sous la pluie.
	environment.volumetric_fog_density = (0.004 + 0.018 * night_factor + 0.02 * overcast) if not interior else 0.0
	environment.fog_density = 0.0025 + 0.0045 * maxf(night_factor, overcast)
	environment.adjustment_saturation = lerpf(1.1, 0.85, overcast)
	environment.background_mode = Environment.BG_COLOR if interior else Environment.BG_SKY
	environment.background_color = Color(0.02, 0.015, 0.025)
	environment.fog_enabled = not interior
	if interior:
		environment.ambient_light_color = Color(0.62, 0.5, 0.42).lerp(Color(0.3, 0.3, 0.45), night_factor * 0.5)
		environment.ambient_light_energy = 0.55
