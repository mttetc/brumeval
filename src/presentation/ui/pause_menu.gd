class_name PauseMenu
extends CanvasLayer

signal resumed
signal hero_changed
signal save_requested
signal quit_to_title

var pages: Array[Dictionary] = [
	{"id": "grid", "label": "Sphérier", "glyph": "talents", "page": SphereGridPage},
	{"id": "status", "label": "Statut", "glyph": "status", "page": StatusPage},
	{"id": "equipment", "label": "Équipement", "glyph": "sword", "page": EquipmentPage},
	{"id": "controls", "label": "Commandes", "glyph": "controls", "page": ControlsPage},
	{"id": "system", "label": "Système", "glyph": "system", "page": SystemPage},
]
const TAB_TOP := 132.0
const TAB_LEFT := 44.0
const TAB_STEP := 66.0
const CONTENT := Vector2(450, 112)
const SIDE_WIDTH := 430.0
const BLUR := preload("res://src/presentation/ui/kit/menu_blur.gdshader")

var hero: Hero
var _tabs: Array[MenuTab] = []
var _pages: Array[MenuPage] = []
var _current: int = 0
var _bar: PromptBar
var _pointer: UiPointer
var _side: Control


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiTheme.get_theme()
	add_child(root)
	var blur := ColorRect.new()
	blur.set_anchors_preset(Control.PRESET_FULL_RECT)
	blur.material = ShaderMaterial.new()
	(blur.material as ShaderMaterial).shader = BLUR
	blur.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(blur)

	var header := UiBand.new(UiBand.Fade.RIGHT, Color(0, 0, 0, 0.7), 0.4)
	header.position = Vector2(0, 28)
	header.size = Vector2(560, 62)
	root.add_child(header)
	var title := UiTheme.label("Menu", 38)
	title.position = Vector2(56, 34)
	root.add_child(title)

	for i in pages.size():
		var tab := MenuTab.new(pages[i]["label"], pages[i]["glyph"])
		tab.rest_x = TAB_LEFT
		tab.position = Vector2(TAB_LEFT, TAB_TOP + i * TAB_STEP)
		tab.pressed.connect(_show.bind(i))
		tab.focus_entered.connect(func() -> void: _bar.set_help(_pages[i].help()))
		root.add_child(tab)
		_tabs.append(tab)
		var page: MenuPage = (pages[i]["page"] as GDScript).new()
		page.position = CONTENT
		page.visible = false
		page.changed.connect(_on_page_changed)
		root.add_child(page)
		_pages.append(page)
		if page is SystemPage:
			page.resume_requested.connect(close)
			page.save_requested.connect(func() -> void: save_requested.emit())
			page.title_requested.connect(func() -> void:
				get_tree().paused = false
				quit_to_title.emit()
			)

	_side = Control.new()
	_side.anchor_left = 1.0
	_side.anchor_right = 1.0
	_side.anchor_bottom = 1.0
	_side.offset_left = -SIDE_WIDTH
	_side.offset_bottom = -PromptBar.HEIGHT
	_side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_side)

	_bar = PromptBar.new()
	root.add_child(_bar)
	_pointer = UiPointer.new()
	root.add_child(_pointer)
	get_viewport().gui_focus_changed.connect(_on_focus)
	visible = false


func open(current: Hero, page: int = 0) -> void:
	hero = current
	visible = true
	get_tree().paused = true
	Sfx.play_ui("open")
	_build_side()
	_bar.set_prompts([["Enter", "Valider"], ["Escape", "Retour"]])
	_show(clampi(page, 0, _pages.size() - 1))


func index_of(id: String) -> int:
	for i in pages.size():
		if String(pages[i]["id"]) == id:
			return i
	return 0


func close() -> void:
	visible = false
	_pointer.visible = false
	get_tree().paused = false
	resumed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	for entry: Dictionary in InputSetup.dock():
		var action := String(entry["action"])
		if action.is_empty() or action == "menu" or not event.is_action_pressed(action):
			continue
		get_viewport().set_input_as_handled()
		var index := index_of(String(entry["page"]))
		if index == _current:
			close()
		else:
			_show(index)
		return
	if event.is_action_pressed("menu") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		var focus := get_viewport().gui_get_focus_owner()
		if focus != null and focus not in _tabs:
			_tabs[_current].grab_focus()
		else:
			close()


func _show(index: int) -> void:
	_current = index
	for i in _pages.size():
		_tabs[i].current = i == index
		_pages[i].visible = i == index
	_side.visible = not _pages[index].wide()
	_pages[index].open(hero)
	_bar.set_help(_pages[index].help())
	if _tabs[index].has_focus():
		_pages[index].focus_first()
	else:
		_tabs[index].grab_focus.call_deferred()


func _on_page_changed() -> void:
	hero_changed.emit()
	_build_side()


func _on_focus(control: Control) -> void:
	if not visible or control == null or not is_ancestor_of(control):
		return
	if control is SphereGridView:
		_pointer.visible = false
		return
	_pointer.point_at(control)


func _build_side() -> void:
	for child in _side.get_children():
		child.queue_free()
	var band := UiBand.new(UiBand.Fade.LEFT, Color(0, 0, 0, 0.62), 0.75, false)
	band.set_anchors_preset(Control.PRESET_FULL_RECT)
	_side.add_child(band)
	var time := UiTheme.label("Jour %d   %s" % [App.session.clock.day, App.session.clock.label()], 26, UiTheme.TEXT, "numbers")
	time.position = Vector2(0, 40)
	time.size = Vector2(SIDE_WIDTH - 50, 40)
	time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_side.add_child(time)
	var clock := UiTheme.icon(UiTheme.glyph("time"), 26.0, UiTheme.MUTED)
	clock.position = Vector2(110, 46)
	_side.add_child(clock)
	var rule := UiRule.new(false, true, SIDE_WIDTH - 60)
	rule.position = Vector2(40, 96)
	rule.size = Vector2(SIDE_WIDTH - 60, 9)
	_side.add_child(rule)

	var job := App.catalog.get_job(hero.job_id)
	var body := SpritePreview.new()
	body.crop = HeroCard.BODY_CROP
	body.position = Vector2(40, 124)
	body.size = Vector2(84, 150)
	body.anim = HeroLook.anim(hero, "idle")
	body.show_sprite("heroes/%s_%s_%d" % [hero.job_id, hero.appearance.body, hero.appearance.hair_style], HeroLook.palette(hero),
		HeroLook.weapon_sheet(hero), HeroLook.weapon_palette(hero.weapon_for(job)))
	body.direction = HeroCard.BODY_DIRECTION
	_side.add_child(body)
	var left := 150.0
	var width := SIDE_WIDTH - left - 40.0
	var name := UiTheme.label(hero.name, 30)
	name.position = Vector2(left, 120)
	_side.add_child(name)
	var level := UiTheme.label("Nv %d" % hero.level, 24, UiTheme.MUTED, "numbers")
	level.position = Vector2(left, 126)
	level.size = Vector2(width, 32)
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_side.add_child(level)
	var stats := App.heroes.stats_of(hero)
	_gauge("hp", "PV", stats.max_hp, stats.max_hp, UiTheme.HP, Vector2(left, 166), width)
	_gauge("sp", job.resource.name, stats.max_sp, stats.max_sp, Color.html(job.resource.color), Vector2(left, 222), width)


func _gauge(glyph: String, caption: String, value: float, maximum: float, color: Color, at: Vector2, width: float) -> void:
	var icon := UiTheme.icon(UiTheme.glyph(glyph), 20.0, UiTheme.MUTED)
	icon.position = at + Vector2(0, 10)
	_side.add_child(icon)
	var label := UiTheme.label(caption, 18, UiTheme.MUTED)
	label.position = at + Vector2(26, 8)
	_side.add_child(label)
	var number := UiTheme.label("%d / %d" % [int(value), int(maximum)], 24, UiTheme.TEXT, "numbers")
	number.position = at
	number.size = Vector2(width, 34)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_side.add_child(number)
	var bar := UiBar.new(color, 4.0)
	bar.position = at + Vector2(0, 38)
	bar.size = Vector2(width, 4)
	bar.snap(value / maxf(maximum, 1.0))
	_side.add_child(bar)
