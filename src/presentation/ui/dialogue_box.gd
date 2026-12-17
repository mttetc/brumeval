## Boîte de dialogue en bas d'écran : nom en capitales dorées, texte qui
## s'écrit lettre à lettre. « Interagir » termine la phrase, puis ferme.
class_name DialogueBox
extends CanvasLayer

signal closed

const CHARS_PER_SECOND := 48.0

var open: bool = false
var _panel: Panel
var _name: Label
var _text: Label
var _arrow: Label
var _tween: Tween


func _ready() -> void:
	layer = 6
	_panel = Panel.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -620
	_panel.offset_right = 620
	_panel.offset_top = -250
	_panel.offset_bottom = -40
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.05, 0.09, 0.9)
	style.border_color = Color(0.95, 0.8, 0.45, 0.85)
	style.set_border_width_all(3)
	style.set_corner_radius_all(4)
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 8
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	_name = Label.new()
	_name.add_theme_font_override("font", load("res://assets/fonts/Cinzel.ttf"))
	_name.add_theme_font_size_override("font_size", 34)
	_name.add_theme_color_override("font_color", Color(0.98, 0.84, 0.5))
	_name.position = Vector2(36, 16)
	_panel.add_child(_name)
	_text = Label.new()
	_text.add_theme_font_override("font", Fx.font())
	_text.add_theme_font_size_override("font_size", 34)
	_text.add_theme_color_override("font_color", Color(0.96, 0.94, 0.9))
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.position = Vector2(36, 72)
	_text.size = Vector2(1168, 120)
	_panel.add_child(_text)
	_arrow = Label.new()
	_arrow.text = "▼"
	_arrow.add_theme_font_override("font", Fx.font())
	_arrow.add_theme_font_size_override("font_size", 24)
	_arrow.add_theme_color_override("font_color", Color(0.98, 0.84, 0.5))
	_arrow.position = Vector2(1190, 168)
	_panel.add_child(_arrow)
	visible = false


func show_line(speaker: String, text: String) -> void:
	open = true
	visible = true
	_name.text = speaker
	_text.text = text
	_text.visible_ratio = 0.0
	_arrow.visible = false
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_text, "visible_ratio", 1.0, text.length() / CHARS_PER_SECOND)
	_tween.tween_callback(func() -> void: _arrow.visible = true)
	Sfx.play_ui("talk")


func advance() -> void:
	if _text.visible_ratio < 1.0:
		_tween.kill()
		_text.visible_ratio = 1.0
		_arrow.visible = true
		return
	open = false
	visible = false
	closed.emit()


func _process(delta: float) -> void:
	if _arrow.visible:
		_arrow.position.y = 168 + sin(Time.get_ticks_msec() * 0.008) * 4.0
