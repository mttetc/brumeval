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
	_panel.offset_top = -236
	_panel.offset_bottom = -44
	_panel.add_theme_stylebox_override("panel", UiTheme.plate(0.0, Color(0.015, 0.015, 0.03, 0.82)))
	add_child(_panel)
	var tab := PanelContainer.new()
	tab.position = Vector2(24, -26)
	tab.add_theme_stylebox_override("panel", UiTheme.plate(0.0, Color(0.015, 0.015, 0.03, 0.92)))
	_panel.add_child(tab)
	_name = UiTheme.label("", 28)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 6)
	margin.add_child(_name)
	tab.add_child(margin)
	_text = UiTheme.label("", 32)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.position = Vector2(40, 40)
	_text.size = Vector2(1160, 120)
	_panel.add_child(_text)
	_arrow = UiTheme.label("▼", 20, UiTheme.TEXT)
	_arrow.position = Vector2(1196, 150)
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
		_arrow.position.y = 150 + sin(Time.get_ticks_msec() * 0.008) * 4.0
