## Écran titre : nom du jeu, nouvelle partie, reprise de la sauvegarde.
class_name TitleScreen
extends CanvasLayer

signal new_game
signal continue_game
signal quit_game

var _first: Button


func _ready() -> void:
	layer = 5
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiTheme.get_theme()
	add_child(root)
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.02, 0.05, 0.25)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	root.add_child(Embers.new())

	var top := UiTheme.heading("LES CENDRES", 54)
	var name := UiTheme.heading("de Brumeval", 120)
	for label in [top, name]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.set_anchors_preset(Control.PRESET_CENTER_TOP)
		label.size = Vector2(1600, 0)
		label.position = Vector2(160, 0)
		root.add_child(label)
	top.position.y = 150
	name.position.y = 205
	name.add_theme_constant_override("outline_size", 14)
	var tagline := UiTheme.text("Une démo d'action-RPG en pixel art", 28, Color(0.92, 0.86, 0.75))
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline.position = Vector2(160, 370)
	tagline.size = Vector2(1600, 0)
	root.add_child(tagline)

	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 14)
	menu.position = Vector2(760, 560)
	menu.size = Vector2(400, 0)
	root.add_child(menu)
	_first = _button(menu, "Nouvelle partie", func() -> void: new_game.emit())
	var resume := _button(menu, "Continuer", func() -> void: continue_game.emit())
	resume.disabled = not App.saves.has_save(0)
	if not resume.disabled:
		_first = resume
	_button(menu, "Quitter", func() -> void: quit_game.emit())
	var footer := UiTheme.text("v%s  ·  Clavier, souris ou manette" % ProjectSettings.get_setting("application/config/version"), 20, Color(0.8, 0.78, 0.74, 0.8))
	footer.position = Vector2(40, 1030)
	root.add_child(footer)
	_first.grab_focus.call_deferred()


func _button(parent: Control, label: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(400, 64)
	button.add_theme_font_size_override("font_size", 32)
	button.pressed.connect(func() -> void:
		Sfx.play_ui("confirm")
		action.call()
	)
	button.focus_entered.connect(func() -> void: Sfx.play_ui("cursor"))
	parent.add_child(button)
	return button
