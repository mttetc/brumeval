## Aperçu 2D d'un sprite indexé (créateur de personnage, menus) : même
## planche et même palette qu'en jeu, agrandies au pixel près.
class_name SpritePreview
extends TextureRect

const SHADER := preload("res://src/presentation/ui/sprite_preview.gdshader")

var anim: String = "idle"
var direction: int = 0
var turn_every: float = 0.0
## Partie de la case à montrer (portrait) ; vide = la case entière.
var crop := Rect2()
var _layout: Dictionary
var _time: float = 0.0
var _turn_time: float = 0.0


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	material = ShaderMaterial.new()
	(material as ShaderMaterial).shader = SHADER


func show_sprite(sheet_path: String, palette: Texture2D) -> void:
	_layout = SpriteLibrary.layout(sheet_path)
	var sheet := SpriteLibrary.sheet(sheet_path)
	(material as ShaderMaterial).set_shader_parameter("sheet", sheet)
	(material as ShaderMaterial).set_shader_parameter("palette", palette)
	# Image de la bonne proportion pour que le cadre garde la forme d'une case.
	var frame := Vector2(_layout["frame"][0], _layout["frame"][1])
	texture = PlaceholderTexture2D.new()
	(texture as PlaceholderTexture2D).size = crop.size if crop.has_area() else frame
	_apply()


func _process(delta: float) -> void:
	if _layout.is_empty():
		return
	_time += delta
	if turn_every > 0.0:
		_turn_time += delta
		if _turn_time >= turn_every:
			_turn_time = 0.0
			direction = (direction + 7) % 8
	_apply()


func _apply() -> void:
	var info: Dictionary = _layout["anims"].get(anim, _layout["anims"]["idle"])
	var frame_index := int(_time * float(info["fps"])) % int(info["frames"])
	var size := Vector2(_layout["frame"][0], _layout["frame"][1])
	var row := int(info["row"]) + direction
	var rect := Rect2(Vector2(frame_index * size.x, row * size.y), size)
	if crop.has_area():
		rect = Rect2(rect.position + crop.position, crop.size)
	(material as ShaderMaterial).set_shader_parameter("frame_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
