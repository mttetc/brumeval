## Créateur de personnage : nom, classe, carrure, coiffure et couleurs, avec
## l'aperçu du sprite en jeu qui marche et se tourne.
class_name CharacterCreator
extends CanvasLayer

signal confirmed(hero: Hero)
signal cancelled

const STAT_ROWS := [["max_hp", "PV"], ["max_sp", "PT"], ["attack", "Attaque"], ["magic", "Magie"], ["defense", "Défense"], ["resistance", "Résistance"], ["speed", "Vitesse"]]

var _jobs: Array[JobDefinition] = []
var _options: Dictionary
var _look := Appearance.new()
var _job_index: int = 0
var _name_field := LineEdit.new()
var _preview := SpritePreview.new()
var _job_name: Label
var _job_title: Label
var _job_text: Label
var _stats := GridContainer.new()
var _error: Label
var _steppers: Array[OptionStepper] = []


func _ready() -> void:
	layer = 5
	_jobs = App.catalog.list_jobs()
	_options = App.catalog.get_appearance_options()
	_look.outfit_color = -1
	_look.skin_tone = 1
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiTheme.get_theme()
	add_child(root)
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.02, 0.05, 0.45)
	root.add_child(shade)

	var left := PanelContainer.new()
	left.position = Vector2(70, 70)
	left.size = Vector2(880, 940)
	root.add_child(left)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	left.add_child(column)
	column.add_child(UiTheme.heading("Votre héros", 52))
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 12)
	var name_label := UiTheme.text("Nom", 28, UiTheme.MUTED)
	name_label.custom_minimum_size = Vector2(210, 0)
	name_row.add_child(name_label)
	_name_field.text = "Aldric"
	_name_field.max_length = Hero.NAME_MAX_LENGTH
	_name_field.custom_minimum_size = Vector2(420, 56)
	_name_field.add_theme_font_size_override("font_size", 30)
	name_row.add_child(_name_field)
	column.add_child(name_row)

	_stepper(column, "Classe", _jobs.map(func(job: JobDefinition) -> String: return job.name), [], func(i: int) -> void: _job_index = i)
	_stepper(column, "Carrure", _options["builds"].map(func(b: Dictionary) -> String: return b["name"]), [], func(i: int) -> void: _look.body = _options["builds"][i]["id"])
	_stepper(column, "Coiffure", _options["hair_styles"], [], func(i: int) -> void: _look.hair_style = i)
	_color_stepper(column, "Cheveux", _options["hair_colors"], 0, func(i: int) -> void: _look.hair_color = i)
	_color_stepper(column, "Peau", _options["skin_tones"], 1, func(i: int) -> void: _look.skin_tone = i)
	_color_stepper(column, "Yeux", _options["eye_colors"], 0, func(i: int) -> void: _look.eye_color = i)
	var outfits: Array = [{"name": "Couleurs du job", "ramp": ["#000000", "#000000", "#000000", "#888888"]}] + _options["outfit_colors"]
	_color_stepper(column, "Tenue", outfits, 0, func(i: int) -> void: _look.outfit_color = i - 1)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
	_error = UiTheme.text("", 24, Color(1.0, 0.55, 0.5))
	column.add_child(_error)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 18)
	column.add_child(buttons)
	var back := Button.new()
	back.text = "Retour"
	back.pressed.connect(func() -> void: cancelled.emit())
	buttons.add_child(back)
	var start := Button.new()
	start.text = "Commencer l'aventure"
	start.add_theme_font_size_override("font_size", 32)
	start.custom_minimum_size = Vector2(480, 64)
	start.pressed.connect(_confirm)
	buttons.add_child(start)

	var right := PanelContainer.new()
	right.position = Vector2(990, 70)
	right.size = Vector2(860, 940)
	root.add_child(right)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 10)
	right.add_child(info)
	_preview.custom_minimum_size = Vector2(800, 470)
	_preview.turn_every = 0.9
	info.add_child(_preview)
	_job_name = UiTheme.heading("", 44)
	info.add_child(_job_name)
	_job_title = UiTheme.text("", 26, UiTheme.GOLD_DIM)
	info.add_child(_job_title)
	_job_text = UiTheme.text("", 25)
	_job_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_job_text.custom_minimum_size = Vector2(800, 90)
	info.add_child(_job_text)
	_stats.columns = 4
	_stats.add_theme_constant_override("h_separation", 16)
	_stats.add_theme_constant_override("v_separation", 6)
	info.add_child(_stats)
	_refresh()
	_steppers[0].grab_focus.call_deferred()


func _stepper(parent: Control, title: String, values: Array, colors: Array, apply: Callable) -> OptionStepper:
	var stepper := OptionStepper.new(title, values, colors)
	stepper.changed.connect(func(i: int) -> void:
		apply.call(i)
		_refresh()
	)
	parent.add_child(stepper)
	_steppers.append(stepper)
	return stepper


func _color_stepper(parent: Control, title: String, entries: Array, start: int, apply: Callable) -> void:
	var names := entries.map(func(e: Dictionary) -> String: return e["name"])
	var colors := entries.map(func(e: Dictionary) -> Color: return Color.html(e["ramp"][3]))
	var stepper := _stepper(parent, title, names, colors, apply)
	stepper.index = start
	stepper._refresh()


func _refresh() -> void:
	var job := _jobs[_job_index]
	_preview.anim = HeroLook.job_anim(job.id, App.catalog.get_weapon_family(App.catalog.get_weapon(job.starting_weapon).family), "walk")
	_preview.show_sprite("heroes/%s_%s_%d" % [job.id, _look.body, _look.hair_style], HeroLook.palette_for(job.id, _look),
		HeroLook.weapon_sheet_for(job.starting_weapon, _look.body), HeroLook.weapon_palette(job.starting_weapon))
	_job_name.text = job.name
	_job_title.text = job.title
	_job_text.text = job.description
	for child in _stats.get_children():
		child.queue_free()
	for row: Array in STAT_ROWS:
		var value := float(job.base_stats.value_of(row[0]))
		var best := 0.0
		for other in _jobs:
			best = maxf(best, other.base_stats.value_of(row[0]))
		var label: String = job.resource.name if row[0] == "max_sp" else row[1]
		_stats.add_child(UiTheme.text(label, 22, UiTheme.MUTED))
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(200, 14)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.max_value = best
		bar.value = value
		var fill := StyleBoxFlat.new()
		fill.bg_color = UiTheme.GOLD
		var back := StyleBoxFlat.new()
		back.bg_color = Color(0.12, 0.11, 0.15)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", back)
		_stats.add_child(bar)


func _confirm() -> void:
	var result := App.heroes.create(_name_field.text, _jobs[_job_index].id, _look)
	if not result.is_ok():
		_error.text = {"name_empty": "Choisissez un nom.", "name_too_long": "Ce nom est trop long."}.get(result.error, result.error)
		Sfx.play_ui("cancel")
		return
	Sfx.play_ui("confirm")
	confirmed.emit(result.value)
