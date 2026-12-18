class_name EquipmentPage
extends MenuPage

const AREA := Vector2(1430, 880)
const LIST_WIDTH := 640.0
const ROW_HEIGHT := 68.0
const ROW_ICON := 54.0
const DETAIL_LEFT := 690.0
const DETAIL_WIDTH := 720.0
const DETAIL_ICON := 128.0
const GAIN := Color(0.5, 0.88, 0.5)
const LOSS := Color(0.95, 0.45, 0.4)

var _rows: Array[Button] = []
var _detail: VBoxContainer
var _focused: String = ""


func wide() -> bool:
	return true


func help() -> String:
	return "Choisir une arme du sac pour la prendre en main."


func build() -> void:
	size = AREA
	add_child(UiTheme.label("Équipement", 40))
	var header := section("Sac  ·  %d objets" % hero.items.size(), LIST_WIDTH)
	header.position = Vector2(0, 70)
	add_child(header)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(0, 116)
	scroll.size = Vector2(LIST_WIDTH + 14.0, AREA.y - 130.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	list.custom_minimum_size = Vector2(LIST_WIDTH, 0)
	scroll.add_child(list)
	_rows.clear()
	for item in _sorted():
		var row := _row(item)
		list.add_child(row)
		_rows.append(row)
	_detail = VBoxContainer.new()
	_detail.position = Vector2(DETAIL_LEFT, 70)
	_detail.custom_minimum_size = Vector2(DETAIL_WIDTH, 0)
	_detail.add_theme_constant_override("separation", 6)
	add_child(_detail)
	_describe(hero.equipped if _focused.is_empty() or hero.item(_focused) == null else _focused)


func focus_first() -> void:
	for row in _rows:
		if row.get_meta("uid") == _focused:
			row.grab_focus()
			return
	if not _rows.is_empty():
		_rows[0].grab_focus()


func _sorted() -> Array[Item]:
	var items := hero.items.duplicate()
	var table := App.catalog.get_loot_table()
	items.sort_custom(func(a: Item, b: Item) -> bool:
		if (a.uid == hero.equipped) != (b.uid == hero.equipped):
			return a.uid == hero.equipped
		var ra := table.tier(a.rarity).rank
		var rb := table.tier(b.rarity).rank
		if ra != rb:
			return ra > rb
		return a.level > b.level
	)
	return items


func _row(item: Item) -> Button:
	var tier := App.heroes.tier_of(item)
	var tint := Color.html(tier.color).lightened(0.15)
	var usable := _usable(item)
	var row := Button.new()
	row.custom_minimum_size = Vector2(LIST_WIDTH, ROW_HEIGHT)
	row.set_meta("uid", item.uid)
	var icon := LootIcon.new(item, tier, ROW_ICON)
	icon.position = Vector2(12, (ROW_HEIGHT - ROW_ICON) * 0.5)
	row.add_child(icon)
	var name := UiTheme.label(item.name, 25, tint if usable else UiTheme.FAINT)
	name.position = Vector2(ROW_ICON + 28, 6)
	row.add_child(name)
	var family := App.catalog.get_weapon_family(App.catalog.get_weapon(item.base).family)
	var sub := UiTheme.label("%s  ·  %s" % [tier.name, family.name], 18, UiTheme.MUTED)
	sub.position = Vector2(ROW_ICON + 28, 36)
	row.add_child(sub)
	var level := UiTheme.label("En main" if item.uid == hero.equipped else "Niv. %d" % item.level, 21,
		UiTheme.GOLD if item.uid == hero.equipped else UiTheme.MUTED, "numbers")
	level.position = Vector2(0, 20)
	level.size = Vector2(LIST_WIDTH - 18, 30)
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(level)
	var labels: Array[Label] = [name, sub, level]
	var colors: Array[Color] = [name.get_theme_color("font_color"), sub.get_theme_color("font_color"), level.get_theme_color("font_color")]
	for label in labels:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.focus_entered.connect(func() -> void:
		for label in labels:
			label.add_theme_color_override("font_color", UiTheme.INK)
			label.add_theme_constant_override("shadow_offset_x", 0)
			label.add_theme_constant_override("shadow_offset_y", 0)
		_describe(item.uid)
	)
	row.focus_exited.connect(func() -> void:
		for i in labels.size():
			labels[i].add_theme_color_override("font_color", colors[i])
			labels[i].remove_theme_constant_override("shadow_offset_x")
			labels[i].remove_theme_constant_override("shadow_offset_y")
	)
	row.mouse_entered.connect(row.grab_focus)
	row.pressed.connect(_equip.bind(item.uid))
	return row


func _usable(item: Item) -> bool:
	return App.catalog.get_job(hero.job_id).can_wield(App.catalog.get_weapon(item.base))


func _describe(uid: String) -> void:
	_focused = uid
	for child in _detail.get_children():
		_detail.remove_child(child)
		child.queue_free()
	var item := hero.item(uid)
	if item == null:
		return
	var tier := App.heroes.tier_of(item)
	var tint := Color.html(tier.color)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 22)
	top.add_child(LootIcon.new(item, tier, DETAIL_ICON))
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 2)
	titles.add_child(UiTheme.label(item.name, 34, tint.lightened(0.2), "title"))
	var family := App.catalog.get_weapon_family(App.catalog.get_weapon(item.base).family)
	titles.add_child(UiTheme.label("%s  ·  Niveau %d  ·  %s" % [tier.name, item.level, family.name], 21, UiTheme.MUTED))
	top.add_child(titles)
	_detail.add_child(top)
	_detail.add_child(section("Effets", DETAIL_WIDTH))
	var held := hero.equipped_item()
	var compare := held.effects() if held != null and held.uid != item.uid else {}
	var effects := item.effects()
	for key: String in effects:
		_detail.add_child(_effect_row(key, float(effects[key]), compare))
	for key: String in compare:
		if not effects.has(key):
			_detail.add_child(_effect_row(key, 0.0, compare))
	if not item.element.is_empty():
		var element := App.catalog.get_loot_table().element(item.element)
		var note := UiTheme.label("Enchantement : %s. Les attaques d'arme touchent aussi les faiblesses à cet élément." % String(element.get("name", item.element)).to_lower(),
			19, Fx.color_for(item.element).clamp().lightened(0.2))
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size = Vector2(DETAIL_WIDTH, 0)
		_detail.add_child(note)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 12)
	_detail.add_child(spacer)
	if item.uid == hero.equipped:
		_detail.add_child(UiTheme.label("En main", 22, UiTheme.GOLD))
	elif not _usable(item):
		_detail.add_child(UiTheme.label("Votre classe ne manie pas cette arme.", 22, UiTheme.DANGER))
	else:
		_detail.add_child(UiTheme.label("Entrée ou clic : prendre en main", 22, UiTheme.ACCENT))
		if not compare.is_empty():
			_detail.add_child(UiTheme.label("Les écarts sont comparés à l'arme en main.", 18, UiTheme.FAINT))


func _effect_row(key: String, value: float, compare: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var tint := GridLabels.color(key)
	row.add_child(UiTheme.icon(UiTheme.glyph(GridLabels.glyph(key)), 26.0, tint))
	var gone := is_zero_approx(value) and compare.has(key)
	row.add_child(UiTheme.label(GridLabels.line(key, float(compare[key]) if gone else value), 23, UiTheme.FAINT if gone else UiTheme.TEXT))
	if compare.is_empty():
		return row
	var delta := value - float(compare.get(key, 0.0))
	if absf(delta) < 0.0005:
		return row
	var good := delta > 0.0 if key != "damage_taken" else delta < 0.0
	var shown := GridLabels.amount(key, absf(delta))
	row.add_child(UiTheme.label("%s %s" % ["▲" if delta > 0.0 else "▼", shown], 20, GAIN if good else LOSS, "numbers"))
	return row


func _equip(uid: String) -> void:
	if uid == hero.equipped:
		return
	if not App.heroes.equip(hero, uid).is_ok():
		Sfx.play_ui("cancel")
		return
	Sfx.play_ui("equip")
	changed.emit()
	open(hero)
	focus_first()
