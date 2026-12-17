## Ligne de choix « ◀ valeur ▶ » : gauche et droite changent la valeur, au
## clavier, à la manette ou à la souris.
class_name OptionStepper
extends HBoxContainer

signal changed(index: int)

var choices: Array = []
var swatches: Array = []
var index: int = 0
var _title: Label
var _value: Label
var _swatch: ColorRect


func _init(title: String, values: Array, colors: Array = []) -> void:
	choices = values
	swatches = colors
	focus_mode = Control.FOCUS_ALL
	add_theme_constant_override("separation", 12)
	_title = UiTheme.text(title, 28, UiTheme.MUTED)
	_title.custom_minimum_size = Vector2(210, 0)
	add_child(_title)
	add_child(_arrow("◀", -1))
	if not swatches.is_empty():
		_swatch = ColorRect.new()
		_swatch.custom_minimum_size = Vector2(28, 28)
		_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(_swatch)
	_value = UiTheme.text("", 28)
	_value.custom_minimum_size = Vector2(300 if swatches.is_empty() else 260, 0)
	_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_value)
	add_child(_arrow("▶", 1))
	focus_entered.connect(_refresh)
	focus_exited.connect(_refresh)
	_refresh()


func step(amount: int) -> void:
	index = posmod(index + amount, choices.size())
	_refresh()
	Sfx.play_ui("cursor")
	changed.emit(index)


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left") or event.is_action_pressed("move_left"):
		step(-1)
		accept_event()
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("move_right"):
		step(1)
		accept_event()


func _arrow(text: String, amount: int) -> Button:
	var button := Button.new()
	button.text = text
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_color_override("font_color", UiTheme.GOLD_DIM)
	button.add_theme_color_override("font_hover_color", UiTheme.GOLD)
	button.pressed.connect(func() -> void:
		grab_focus()
		step(amount)
	)
	return button


func _refresh() -> void:
	_value.text = String(choices[index])
	var focused := has_focus()
	_title.add_theme_color_override("font_color", UiTheme.GOLD if focused else UiTheme.MUTED)
	_value.add_theme_color_override("font_color", UiTheme.GOLD if focused else UiTheme.TEXT)
	if _swatch != null:
		_swatch.color = swatches[index]
