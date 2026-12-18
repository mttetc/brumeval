## Menu de pause : arbre de talents, fiche du héros, commandes, sauvegarde.
## Le monde est figé tant qu'il est ouvert.
class_name PauseMenu
extends CanvasLayer

signal resumed
signal talents_changed
signal save_requested
signal quit_to_title

const TABS := ["Talents", "Héros", "Commandes", "Système"]
const CONTROLS := [
	["Se déplacer", "ZQSD / flèches", "Stick gauche"],
	["Courir (maintenir)", "Maj", "L3"],
	["Attaque (enchaînement)", "J / clic gauche", "X"],
	["Coup chargé (maintenir l'attaque)", "J / clic gauche", "X"],
	["Esquive, geste de classe", "K / clic droit", "B"],
	["Compétences 1 · 2 · 3 · 4", "1 2 3 4 / U I O P", "LB · RB · LT · Y"],
	["Armer l'Élan (x1 à x3)", "R / L", "RT"],
	["Parler, entrer", "E / Entrée", "A"],
	["Menu", "Échap / Tab", "Start"],
]

var hero: Hero
var _content: Control
var _tab_buttons: Array[Button] = []
var _detail: Label
var _points: Label


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiTheme.get_theme()
	add_child(root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.05, 0.6)
	root.add_child(dim)
	var panel := PanelContainer.new()
	panel.position = Vector2(210, 90)
	panel.size = Vector2(1500, 900)
	root.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 20)
	panel.add_child(column)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 14)
	column.add_child(tabs)
	for i in TABS.size():
		var button := Button.new()
		button.text = TABS[i]
		button.custom_minimum_size = Vector2(220, 56)
		button.pressed.connect(_show.bind(i))
		tabs.add_child(button)
		_tab_buttons.append(button)
	_content = VBoxContainer.new()
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	(_content as VBoxContainer).add_theme_constant_override("separation", 14)
	column.add_child(_content)
	visible = false


func open(current: Hero) -> void:
	hero = current
	visible = true
	get_tree().paused = true
	Sfx.play_ui("open")
	_show(0)


func close() -> void:
	visible = false
	get_tree().paused = false
	resumed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("menu") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _show(tab: int) -> void:
	for child in _content.get_children():
		child.queue_free()
	for i in _tab_buttons.size():
		_tab_buttons[i].add_theme_color_override("font_color", UiTheme.GOLD if i == tab else UiTheme.TEXT)
	match tab:
		0: _talents()
		1: _hero_sheet()
		2: _controls()
		3: _system()
	_tab_buttons[tab].grab_focus.call_deferred()


func _talents() -> void:
	var job := App.catalog.get_job(hero.job_id)
	var tree := App.catalog.get_talent_tree(job.talent_tree)
	var header := HBoxContainer.new()
	header.add_child(UiTheme.heading("Talents · %s" % job.name, 40))
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(fill)
	_points = UiTheme.heading("", 32)
	header.add_child(_points)
	_content.add_child(header)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 28)
	_content.add_child(grid)
	var cells: Dictionary[Vector2i, TalentTree.Talent] = {}
	var size := Vector2i.ZERO
	for talent: TalentTree.Talent in tree.nodes.values():
		cells[talent.cell] = talent
		size = Vector2i(maxi(size.x, talent.cell.x + 1), maxi(size.y, talent.cell.y + 1))
	grid.columns = size.x
	for row in size.y:
		for col in size.x:
			var cell := Vector2i(col, row)
			if not cells.has(cell):
				grid.add_child(Control.new())
				continue
			grid.add_child(_talent_button(tree, cells[cell]))
	_detail = UiTheme.text("", 26)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.custom_minimum_size = Vector2(1400, 100)
	_content.add_child(_detail)
	_points.text = "Points : %d" % hero.talent_points


func _talent_button(tree: TalentTree, talent: TalentTree.Talent) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(440, 120)
	var owned := talent.id in hero.unlocked_talents
	var error := tree.check_unlock(hero, talent.id)
	var cost := "%d pt" % talent.cost if talent.cost == 1 else "%d pts" % talent.cost
	button.text = "%s\n%s" % [talent.name, "Acquis" if owned else cost]
	if owned:
		button.add_theme_color_override("font_color", UiTheme.GOLD)
		button.add_theme_stylebox_override("normal", UiTheme.button(Color(0.3, 0.22, 0.1, 0.9), UiTheme.GOLD, 3))
	elif error == "talent_locked":
		button.add_theme_color_override("font_color", Color(0.5, 0.5, 0.55))
	var describe := func() -> void:
		var state: String = "Acquis." if owned else {"": "Appuyez pour débloquer.", "talent_locked": "Débloquez d'abord le talent au-dessus.", "talent_no_points": "Pas assez de points de talent."}.get(error, "")
		var skill := ""
		if not talent.unlocks_skill.is_empty():
			skill = "  Nouvelle compétence."
		_detail.text = "%s — %s%s\n%s" % [talent.name, talent.description, skill, state]
	button.focus_entered.connect(describe)
	button.mouse_entered.connect(describe)
	button.pressed.connect(func() -> void:
		var result := App.heroes.unlock_talent(hero, talent.id)
		if result.is_ok():
			Sfx.play_ui("unlock")
			talents_changed.emit()
			_show(0)
		else:
			Sfx.play_ui("cancel")
	)
	return button


func _hero_sheet() -> void:
	var job := App.catalog.get_job(hero.job_id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	_content.add_child(row)
	var preview := SpritePreview.new()
	preview.custom_minimum_size = Vector2(420, 520)
	preview.turn_every = 1.2
	preview.anim = HeroLook.anim(hero, "idle")
	preview.show_sprite("heroes/%s_%s_%d" % [hero.job_id, hero.appearance.body, hero.appearance.hair_style], HeroLook.palette(hero),
		HeroLook.weapon_sheet(hero), HeroLook.weapon_palette(hero.weapon_for(App.catalog.get_job(hero.job_id))))
	row.add_child(preview)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 10)
	row.add_child(info)
	info.add_child(UiTheme.heading(hero.name, 56))
	info.add_child(UiTheme.text("%s · %s · niveau %d" % [job.name, job.title, hero.level], 28, UiTheme.GOLD_DIM))
	info.add_child(UiTheme.text("Expérience : %d / %d" % [hero.experience, Leveling.experience_to_next(hero.level)], 26))
	info.add_child(UiTheme.text("Points de talent : %d" % hero.talent_points, 26))
	var stats := App.heroes.stats_of(hero)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 60)
	info.add_child(grid)
	for pair in [["PV", stats.max_hp], [job.resource.name, stats.max_sp], ["Attaque", stats.attack], ["Magie", stats.magic], ["Défense", stats.defense], ["Résistance", stats.resistance], ["Vitesse", stats.speed]]:
		grid.add_child(UiTheme.text(pair[0], 28, UiTheme.MUTED))
		grid.add_child(UiTheme.text(str(int(pair[1])), 28))
	grid.add_child(UiTheme.text("Critique", 28, UiTheme.MUTED))
	grid.add_child(UiTheme.text("%d %%" % int(round(stats.crit * 100.0)), 28))
	var moves := App.heroes.moveset_of(hero)
	var skills: Array[String] = []
	for id: String in moves["skills"]:
		skills.append(App.catalog.get_attack(id).name)
	info.add_child(UiTheme.text("Compétences : " + ", ".join(skills), 26))


func _controls() -> void:
	_content.add_child(UiTheme.heading("Commandes", 40))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 60)
	grid.add_theme_constant_override("v_separation", 12)
	_content.add_child(grid)
	for header in ["Action", "Clavier · souris", "Manette"]:
		grid.add_child(UiTheme.text(header, 26, UiTheme.GOLD))
	for line: Array in CONTROLS:
		for i in 3:
			grid.add_child(UiTheme.text(line[i], 26, UiTheme.TEXT if i == 0 else UiTheme.MUTED))
	var targeting := OptionStepper.new("Ciblage", GameSettings.TARGETING_NAMES)
	targeting.index = maxi(GameSettings.TARGETING.find(GameSettings.targeting()), 0)
	targeting._refresh()
	targeting.changed.connect(func(index: int) -> void: GameSettings.set_targeting(GameSettings.TARGETING[index]))
	_content.add_child(targeting)
	var aim_tip := UiTheme.text("Coups et sorts partent vers l'ennemi ciblé (marqué au sol) ; visez franchement ailleurs pour changer de cible ou viser librement.", 24, UiTheme.MUTED)
	aim_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aim_tip.custom_minimum_size = Vector2(1400, 0)
	_content.add_child(aim_tip)
	var tip := UiTheme.text("Frapper un ennemi avec son point faible use son bouclier. À zéro, il est brisé : il ne peut plus agir et subit le double de dégâts. Les coups remplissent l'Élan ; armez-le avant une attaque lourde ou une compétence pour la renforcer.", 24, UiTheme.TEXT)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(1400, 0)
	_content.add_child(tip)


func _system() -> void:
	_content.add_child(UiTheme.heading("Système", 40))
	var status := UiTheme.text("", 26, UiTheme.GOLD_DIM)
	for entry in [["Reprendre", close], ["Sauvegarder", func() -> void:
			save_requested.emit()
			status.text = "Partie sauvegardée."
			Sfx.play_ui("confirm")], ["Retour au titre", func() -> void:
			get_tree().paused = false
			quit_to_title.emit()], ["Quitter le jeu", func() -> void: get_tree().quit()]]:
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size = Vector2(420, 60)
		button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		button.pressed.connect(entry[1])
		_content.add_child(button)
	_content.add_child(status)
