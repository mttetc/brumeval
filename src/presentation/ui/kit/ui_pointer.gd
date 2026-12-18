class_name UiPointer
extends TextureRect

const BOB := 4.0
const SPEED := 6.0

var _clock: float = 0.0
var _rest := Vector2.ZERO


func _init(size_px: float = 34.0) -> void:
	texture = UiTheme.glyph("pointer")
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	size = Vector2.ONE * size_px
	pivot_offset = size * 0.5
	rotation_degrees = -45.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_level = true


func point_at(target: Control) -> void:
	if target == null or not is_instance_valid(target):
		visible = false
		return
	visible = true
	var rect := target.get_global_rect()
	_rest = Vector2(rect.position.x - size.x - 6.0, rect.get_center().y - size.y * 0.5)
	global_position = _rest


func _process(delta: float) -> void:
	_clock += delta
	if visible:
		global_position = _rest + Vector2(sin(_clock * SPEED) * BOB, 0.0)
