class_name ControlsPage
extends MenuPage

const LABEL_WIDTH := 420.0
const MAX_CHIPS := 4

var _targeting: OptionStepper


func help() -> String:
	return "Touches du clavier, de la souris et de la manette."


func build() -> void:
	add_child(UiTheme.label("Commandes", 40))
	var header := section("Action")
	header.position = Vector2(0, 70)
	add_child(header)
	for column in [["Clavier · souris", LABEL_WIDTH + 54], ["Manette", LABEL_WIDTH + 414]]:
		var title := UiTheme.label(column[0], 20, UiTheme.MUTED)
		title.position = Vector2(column[1], 5)
		header.add_child(title)
	var y := 116.0
	for line: Dictionary in InputSetup.help():
		var label := UiTheme.label(String(line["label"]), 24)
		label.position = Vector2(14, y)
		add_child(label)
		var keyboard: Array[String] = []
		var pad: Array[String] = []
		for action: String in line["actions"]:
			var bound := InputSetup.bindings(action)
			for key: String in bound["keyboard"]:
				if key not in keyboard:
					keyboard.append(key)
			for button: String in bound["pad"]:
				if button not in pad:
					pad.append(button)
		add_child(_chips(_shorten(keyboard), Vector2(LABEL_WIDTH + 40, y)))
		add_child(_chips(_shorten(pad), Vector2(LABEL_WIDTH + 400, y)))
		y += 48.0
	var options := section("Options")
	options.position = Vector2(0, y + 16)
	add_child(options)
	_targeting = OptionStepper.new("Ciblage", GameSettings.TARGETING_NAMES)
	_targeting.index = maxi(GameSettings.TARGETING.find(GameSettings.targeting()), 0)
	_targeting._refresh()
	_targeting.changed.connect(func(index: int) -> void: GameSettings.set_targeting(GameSettings.TARGETING[index]))
	_targeting.position = Vector2(14, y + 64)
	_targeting.size = Vector2(WIDTH - 28, 48)
	add_child(_targeting)


func focus_first() -> void:
	if _targeting != null:
		_targeting.grab_focus.call_deferred()


func _shorten(keys: Array[String]) -> Array[String]:
	if keys.size() <= MAX_CHIPS:
		return keys
	return [keys[0], "…", keys[-1]]


func _chips(keys: Array[String], at: Vector2) -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	row.position = at + Vector2(0, 4)
	for key in keys:
		if key == "…":
			row.add_child(UiTheme.label("à", 20, UiTheme.MUTED))
			continue
		row.add_child(PromptBar.key_chip(InputSetup.display(key), 17))
	return row
