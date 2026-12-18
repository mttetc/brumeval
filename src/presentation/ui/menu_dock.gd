class_name MenuDock
extends Control

signal page_requested(page: String)

const MARGIN := Vector2(20, 18)
const GAP := 6.0
const TIP_HEIGHT := 34.0

var _row := HBoxContainer.new()
var _tip: Label
var _tip_band: UiBand


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override("separation", int(GAP))
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	_tip_band = UiBand.new(UiBand.Fade.LEFT, Color(0, 0, 0, 0.6), 0.5)
	_tip_band.visible = false
	_tip_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tip_band)
	_tip = UiTheme.label("", 22, UiTheme.TEXT)
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_tip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tip_band.add_child(_tip)
	for entry: Dictionary in InputSetup.dock():
		var button := DockButton.new(entry)
		var page := String(entry["page"])
		button.pressed.connect(func() -> void:
			Sfx.play_ui("confirm")
			page_requested.emit(page))
		button.mouse_entered.connect(_show_tip.bind(button))
		button.mouse_exited.connect(func() -> void: _tip_band.visible = false)
		_row.add_child(button)
	var count := _row.get_child_count()
	var width := count * DockButton.SIZE.x + (count - 1) * GAP
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -width - MARGIN.x
	offset_right = -MARGIN.x
	offset_top = -DockButton.SIZE.y - MARGIN.y
	offset_bottom = -MARGIN.y
	_row.size = Vector2(width, DockButton.SIZE.y)


func _show_tip(button: DockButton) -> void:
	_tip.text = button.label
	var width := _tip.get_minimum_size().x + 48.0
	_tip_band.size = Vector2(width, TIP_HEIGHT)
	_tip_band.position = Vector2(button.position.x + DockButton.SIZE.x - width, -TIP_HEIGHT - 8.0)
	_tip.size = Vector2(width - 14.0, TIP_HEIGHT)
	_tip_band.visible = true
