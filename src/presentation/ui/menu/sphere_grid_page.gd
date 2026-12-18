class_name SphereGridPage
extends MenuPage

const AREA := Vector2(1430, 880)
const DETAIL_WIDTH := 460.0
const TOTALS_WIDTH := 360.0
const TOTALS_LINES := 14
const MARGIN := 18.0

var _view: SphereGridView
var _points: Label
var _detail: PanelContainer
var _detail_box: VBoxContainer
var _totals_box: VBoxContainer
var _grid: SphereGrid


func wide() -> bool:
	return true


func help() -> String:
	return "Glisser pour parcourir, molette pour zoomer, clic ou Entrée pour acquérir le chemin."


func build() -> void:
	size = AREA
	_grid = App.catalog.get_sphere_grid()
	_view = SphereGridView.new()
	_view.size = AREA
	for job in App.catalog.list_jobs():
		var start := _grid.start_of(job.id)
		var family := App.catalog.get_weapon_family(App.catalog.get_weapon(job.starting_weapon).family)
		_view.start_glyphs[start] = family.damage_type if family != null else "level"
	_view.setup(_grid, hero)
	_view.selected_changed.connect(_describe)
	_view.allocate_requested.connect(_allocate)
	add_child(_view)

	var band := UiBand.new(UiBand.Fade.RIGHT, Color(0, 0, 0, 0.7), 0.45)
	band.position = Vector2(1, MARGIN)
	band.size = Vector2(420, 70)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(band)
	var caption := UiTheme.label("Points de sphérier", 20, UiTheme.MUTED)
	caption.position = Vector2(MARGIN + 92, MARGIN + 22)
	add_child(caption)
	_points = UiTheme.label("", 50, UiTheme.GOLD, "numbers")
	_points.position = Vector2(MARGIN, MARGIN + 2)
	_points.size = Vector2(80, 64)
	_points.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_points)

	var totals := PanelContainer.new()
	totals.add_theme_stylebox_override("panel", UiTheme.plate(16.0))
	totals.position = Vector2(AREA.x - TOTALS_WIDTH - MARGIN, MARGIN)
	totals.custom_minimum_size = Vector2(TOTALS_WIDTH, 0)
	totals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(totals)
	_totals_box = VBoxContainer.new()
	_totals_box.add_theme_constant_override("separation", 2)
	totals.add_child(_totals_box)

	_detail = PanelContainer.new()
	_detail.add_theme_stylebox_override("panel", UiTheme.plate(18.0))
	_detail.custom_minimum_size = Vector2(320, 0)
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_detail)
	_detail_box = VBoxContainer.new()
	_detail_box.add_theme_constant_override("separation", 4)
	_detail.add_child(_detail_box)

	var reset := Button.new()
	reset.text = "Réinitialiser"
	reset.icon = UiTheme.glyph("exit")
	reset.add_theme_constant_override("icon_max_width", 24)
	reset.custom_minimum_size = Vector2(230, 50)
	reset.position = Vector2(AREA.x - 230 - MARGIN, AREA.y - 50 - MARGIN)
	reset.pressed.connect(_reset)
	add_child(reset)

	_refresh()


func focus_first() -> void:
	if _view != null:
		_view.grab_focus()


func _refresh() -> void:
	_points.text = str(hero.grid_points)
	_view.refresh()
	_fill_totals()
	_describe(_view.selected)


func _fill_totals() -> void:
	for child in _totals_box.get_children():
		_totals_box.remove_child(child)
		child.queue_free()
	_totals_box.add_child(UiTheme.label("Bonus acquis", 22, UiTheme.MUTED))
	var sums := GridLabels.totals(_grid, hero)
	if sums.is_empty():
		_totals_box.add_child(UiTheme.label("Aucun pour l'instant", 20, UiTheme.FAINT))
		return
	var keys := sums.keys()
	for i in mini(keys.size(), TOTALS_LINES):
		_totals_box.add_child(_effect_row(keys[i], float(sums[keys[i]]), 19))
	if keys.size() > TOTALS_LINES:
		_totals_box.add_child(UiTheme.label("… et %d autres" % (keys.size() - TOTALS_LINES), 18, UiTheme.FAINT))


func _describe(node_id: String) -> void:
	for child in _detail_box.get_children():
		_detail_box.remove_child(child)
		child.queue_free()
	if not _grid.nodes.has(node_id):
		_detail.visible = false
		return
	_detail.visible = true
	var node: SphereGrid.GridNode = _grid.nodes[node_id]
	var title := node.name
	if node.kind == "skill":
		var attack := App.catalog.get_attack(node.skill)
		title = attack.name if attack != null else node.skill
	var name := UiTheme.label(title, 30, _view.color_of(node).lightened(0.25), "title")
	_detail_box.add_child(name)
	var sector := String(_grid.sectors.get(node.sector, {}).get("name", ""))
	_detail_box.add_child(UiTheme.label("%s  ·  %s" % [GridLabels.KINDS.get(node.kind, ""), sector], 18, UiTheme.MUTED))
	var effects := node.effects()
	for key: String in effects:
		_detail_box.add_child(_effect_row(key, float(effects[key]), 22))
	if node.kind == "skill":
		var attack := App.catalog.get_attack(node.skill)
		if attack != null and not attack.description.is_empty():
			_detail_box.add_child(_paragraph(attack.description))
	if not node.text.is_empty():
		_detail_box.add_child(_paragraph(node.text))
	_detail_box.add_child(_state_line(node))
	_detail.size = Vector2.ZERO
	_detail.position = Vector2(MARGIN, AREA.y - _detail.get_combined_minimum_size().y - MARGIN)


func _state_line(node: SphereGrid.GridNode) -> Label:
	if node.kind == "skill" and not _grid.skill_usable(hero, node):
		var owner := String(_grid.sectors.get(node.sector, {}).get("name", ""))
		return UiTheme.label("Utilisable seulement depuis la %s" % owner, 19, UiTheme.DANGER)
	var error := _grid.check_path(hero, node.id)
	var cost := _grid.path_to(hero, node.id).size()
	var plural := "point" if cost == 1 else "points"
	match error:
		"grid_owned":
			return UiTheme.label("Acquis", 20, UiTheme.GOLD)
		"grid_no_points":
			return UiTheme.label("Il faut %d %s (vous en avez %d)" % [cost, plural, hero.grid_points], 20, UiTheme.DANGER)
		"grid_unreachable":
			return UiTheme.label("Hors d'atteinte", 20, UiTheme.FAINT)
	return UiTheme.label("Acquérir : %d %s" % [cost, plural], 20, UiTheme.ACCENT)


func _effect_row(key: String, value: float, font_size: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tint := GridLabels.color(key)
	row.add_child(UiTheme.icon(UiTheme.glyph(GridLabels.glyph(key)), font_size + 4.0, tint))
	row.add_child(UiTheme.label(GridLabels.line(key, value), font_size, UiTheme.TEXT))
	return row


func _paragraph(text: String) -> Label:
	var label := UiTheme.label(text, 19, UiTheme.MUTED)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(DETAIL_WIDTH - 36.0, 0)
	return label


func _allocate(node_id: String) -> void:
	var node: SphereGrid.GridNode = _grid.nodes.get(node_id)
	if node != null and node.kind == "skill" and not _grid.skill_usable(hero, node):
		Sfx.play_ui("cancel")
		return
	var result := App.heroes.allocate(hero, node_id)
	if not result.is_ok():
		Sfx.play_ui("cancel")
		return
	Sfx.play_ui("unlock")
	_refresh()
	changed.emit()


func _reset() -> void:
	if App.heroes.reset_grid(hero) == 0:
		Sfx.play_ui("cancel")
		return
	Sfx.play_ui("confirm")
	_refresh()
	changed.emit()
	_view.grab_focus()
