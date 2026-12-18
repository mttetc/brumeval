class_name SystemPage
extends MenuPage

signal resume_requested
signal save_requested
signal title_requested

var _status: Label
var _first: Button


func help() -> String:
	return "Sauvegarder, revenir au titre ou quitter."


func build() -> void:
	add_child(UiTheme.label("Système", 40))
	var list := VBoxContainer.new()
	list.position = Vector2(0, 80)
	list.size = Vector2(520, 300)
	list.add_theme_constant_override("separation", 6)
	add_child(list)
	_first = null
	for entry in [["Reprendre", "resume", resume_requested.emit], ["Sauvegarder", "save", _save], ["Retour au titre", "exit", title_requested.emit],
			["Quitter le jeu", "system", func() -> void: get_tree().quit()]]:
		var button := Button.new()
		button.text = entry[0]
		button.icon = UiTheme.glyph(entry[1])
		button.expand_icon = false
		button.add_theme_constant_override("icon_max_width", 28)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(520, 54)
		button.pressed.connect(entry[2])
		button.mouse_entered.connect(button.grab_focus)
		list.add_child(button)
		if _first == null:
			_first = button
	_status = UiTheme.label("", 24, UiTheme.MUTED)
	_status.position = Vector2(0, 360)
	add_child(_status)


func focus_first() -> void:
	if _first != null:
		_first.grab_focus.call_deferred()


func _save() -> void:
	save_requested.emit()
	_status.text = "Partie sauvegardée."
	Sfx.play_ui("confirm")
