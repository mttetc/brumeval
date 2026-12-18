## Sprite de personnage en HD-2D : un quad face caméra pour l'image, un quad
## vertical invisible qui projette l'ombre. Lit une planche indexée et sa
## disposition (animations, 8 directions) produites par tools/spritegen.
class_name PixelSprite
extends Node3D

signal animation_finished(anim: String)
signal frame_changed(anim: String, frame: int)

const PIXEL_SIZE := 1.0 / 32.0
const SHADER := preload("res://src/presentation/sprites/pixel_sprite.gdshader")

var layout: Dictionary
var anim: String = ""
var frame: int = 0
var direction: int = 0
var speed_scale: float = 1.0
var paused: bool = false

var _material: ShaderMaterial
var _visual: MeshInstance3D
var _shadow: MeshInstance3D
var _time: float = 0.0
var _weapon_layout: Dictionary = {}


func setup(sheet: Texture2D, sheet_layout: Dictionary, palette: Texture2D, camera_pitch_deg: float) -> void:
	layout = sheet_layout
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("sheet", sheet)
	_material.set_shader_parameter("palette", palette)

	var frame_size := Vector2(layout["frame"][0], layout["frame"][1])
	var origin := Vector2(layout["origin"][0], layout["origin"][1])
	var quad := QuadMesh.new()
	quad.size = frame_size * PIXEL_SIZE
	quad.center_offset = Vector3((frame_size.x * 0.5 - origin.x) * PIXEL_SIZE, (origin.y - frame_size.y * 0.5) * PIXEL_SIZE, 0.0)

	_visual = MeshInstance3D.new()
	_visual.mesh = quad
	_visual.material_override = _material
	_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.rotation_degrees.x = camera_pitch_deg
	add_child(_visual)

	_shadow = MeshInstance3D.new()
	_shadow.mesh = quad
	_shadow.material_override = _material
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(_shadow)
	play("idle")


func set_palette(palette: Texture2D) -> void:
	_material.set_shader_parameter("palette", palette)


## Arme tenue : sa planche (mêmes animations que le corps), sa disposition et sa palette.
## La couche la plus proche de la caméra l'emporte pixel par pixel.
func set_weapon(sheet: Texture2D, sheet_layout: Dictionary, palette: Texture2D) -> void:
	_weapon_layout = sheet_layout
	_material.set_shader_parameter("weapon_sheet", sheet)
	_material.set_shader_parameter("weapon_palette", palette)
	_apply()


func clear_weapon() -> void:
	_weapon_layout = {}
	_material.set_shader_parameter("has_weapon", false)


func has_anim(name: String) -> bool:
	return layout.get("anims", {}).has(name)


func play(name: String, restart: bool = false) -> void:
	if not has_anim(name):
		return
	if name == anim and not restart:
		return
	anim = name
	frame = 0
	_time = 0.0
	paused = false
	_apply()


## Montre une image précise et fige l'animation (anticipation tenue, par exemple).
func hold(name: String, index: int) -> void:
	if not has_anim(name):
		return
	anim = name
	frame = clampi(index, 0, frame_count() - 1)
	paused = true
	_apply()


func frame_count() -> int:
	return int(layout["anims"][anim]["frames"])


func set_direction(value: int) -> void:
	if value != direction:
		direction = value
		_apply()


func set_flash(amount: float, color: Color = Color.WHITE) -> void:
	_material.set_shader_parameter("flash", amount)
	_material.set_shader_parameter("flash_color", color)


func set_dissolve(amount: float) -> void:
	_material.set_shader_parameter("dissolve", amount)


func set_emission(amount: float) -> void:
	_material.set_shader_parameter("emission_strength", amount)


func set_casts_shadow(enabled: bool) -> void:
	_shadow.visible = enabled


func advance(delta: float) -> void:
	if anim.is_empty() or paused:
		return
	var info: Dictionary = layout["anims"][anim]
	_time += delta * speed_scale
	var step := 1.0 / float(info["fps"])
	while _time >= step:
		_time -= step
		if frame + 1 < int(info["frames"]):
			frame += 1
			frame_changed.emit(anim, frame)
		elif info["loop"]:
			frame = 0
			frame_changed.emit(anim, frame)
		else:
			paused = true
			animation_finished.emit(anim)
			break
	_apply()


func _apply() -> void:
	if _material == null or anim.is_empty():
		return
	var info: Dictionary = layout["anims"][anim]
	var size := Vector2(layout["frame"][0], layout["frame"][1])
	var row := int(info["row"]) + direction
	_material.set_shader_parameter("frame_rect", Vector4(frame * size.x, row * size.y, size.x, size.y))
	var held: Dictionary = _weapon_layout.get("anims", {}).get(anim, {})
	_material.set_shader_parameter("has_weapon", not held.is_empty())
	if not held.is_empty():
		var weapon_row := int(held["row"]) + direction
		var weapon_frame := mini(frame, int(held["frames"]) - 1)
		_material.set_shader_parameter("weapon_rect", Vector4(weapon_frame * size.x, weapon_row * size.y, size.x, size.y))


## Direction de sprite (0 = face caméra, sens horaire vu du dessus) pour un vecteur au sol.
static func direction_for(vector: Vector3) -> int:
	if vector.length_squared() < 0.0001:
		return -1
	var angle := atan2(vector.x, vector.z)
	return posmod(int(round(angle / (PI / 4.0))), 8)
