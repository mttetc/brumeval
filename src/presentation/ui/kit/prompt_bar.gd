class_name PromptBar
extends Control

const HEIGHT := 64.0

var _help: Label
var _prompts: HBoxContainer


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_top = -HEIGHT
	var fill := ColorRect.new()
	fill.color = Color(0.0, 0.0, 0.0, 0.9)
	fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fill)
	_help = UiTheme.label("", 24, UiTheme.TEXT)
	_help.position = Vector2(56, 0)
	_help.size = Vector2(900, HEIGHT)
	_help.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_help)
	_prompts = HBoxContainer.new()
	_prompts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompts.add_theme_constant_override("separation", 34)
	_prompts.alignment = BoxContainer.ALIGNMENT_END
	_prompts.anchor_left = 1.0
	_prompts.anchor_right = 1.0
	_prompts.anchor_bottom = 1.0
	_prompts.offset_left = -1100
	_prompts.offset_right = -56
	add_child(_prompts)


func set_help(text: String) -> void:
	_help.text = text


func set_prompts(entries: Array) -> void:
	for child in _prompts.get_children():
		child.queue_free()
	for entry: Array in entries:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 10)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(key_chip(InputSetup.display(entry[0])))
		row.add_child(UiTheme.label(entry[1], 24))
		_prompts.add_child(row)


static func key_chip(text: String, font_size: int = 18) -> Control:
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UiTheme.chip()
	style.bg_color = Color(0.9, 0.9, 0.88, 0.95)
	style.set_corner_radius_all(4)
	style.content_margin_left = 9
	style.content_margin_right = 9
	style.content_margin_top = 1
	style.content_margin_bottom = 2
	chip.add_theme_stylebox_override("panel", style)
	var label := UiTheme.label(text, font_size, UiTheme.INK, "bold")
	label.add_theme_constant_override("shadow_outline_size", 0)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip.add_child(label)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return chip
