## Carte du héros, en haut à gauche : portrait tiré de son sprite (il suit
## l'apparence du créateur), niveau, nom et classe, jauge de vie avec le voile du
## clerc, jauge de la ressource de classe.
class_name HeroCard
extends PanelContainer

const WIDTH := 340.0
## Tête et épaules dans la case de 64 × 72 du sprite, vue de trois quarts.
const PORTRAIT_CROP := Rect2(18, 15, 26, 26)
const PORTRAIT_DIRECTION := 1
const LOW_HP := 0.3
const HP_COLOR := Color(0.36, 0.78, 0.38)
const HP_LOW_COLOR := Color(0.9, 0.42, 0.3)

var player: Player

var _portrait: SpritePreview
var _backdrop: TextureRect
var _level: Label
var _name: Label
var _job: Label
var _hp: Gauge
var _hp_text: Label
var _sp: Gauge
var _sp_name: Label
var _sp_text: Label
var _shown := {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.05, 0.045, 0.08, 0.78)
	plate.border_color = Color(UiTheme.GOLD_DIM, 0.8)
	plate.set_border_width_all(2)
	plate.set_corner_radius_all(3)
	plate.shadow_color = Color(0, 0, 0, 0.35)
	plate.shadow_size = 6
	plate.set_content_margin_all(12)
	plate.content_margin_right = 16
	add_theme_stylebox_override("panel", plate)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	row.add_child(_portrait_box())

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	column.custom_minimum_size.x = WIDTH
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(column)

	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(header)
	_name = _label(28, UiTheme.GOLD)
	header.add_child(_name)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(spacer)
	_job = _label(20, UiTheme.MUTED)
	header.add_child(_job)

	_hp = Gauge.new(HP_COLOR, 26.0)
	_hp.set_look(0.5, 0.1, 10)
	column.add_child(_hp)
	_hp_text = _label(20, Color(1, 1, 1))
	_hp_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hp_text.offset_right = -8.0
	_hp_text.offset_top = -1.0
	_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp.add_child(_hp_text)

	_sp = Gauge.new(Color.WHITE, 14.0)
	column.add_child(_sp)
	var resource := HBoxContainer.new()
	resource.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(resource)
	_sp_name = _label(20, Color.WHITE)
	resource.add_child(_sp_name)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resource.add_child(gap)
	_sp_text = _label(20, UiTheme.TEXT)
	resource.add_child(_sp_text)
	set_process(false)


func bind(hero_player: Player) -> void:
	player = hero_player
	var hero := player.hero
	var color := Color.html(player.job.resource.color)
	_portrait.anim = HeroLook.anim(hero, "idle")
	_portrait.show_sprite("heroes/%s_%s_%d" % [hero.job_id, hero.appearance.body, hero.appearance.hair_style], HeroLook.palette(hero),
		HeroLook.weapon_sheet(hero), HeroLook.weapon_palette(hero.weapon_for(App.catalog.get_job(hero.job_id))))
	_portrait.direction = PORTRAIT_DIRECTION
	_backdrop.modulate = color.lerp(Color(0.5, 0.5, 0.55), 0.35)
	_sp.set_fill(color)
	# Chaque ressource coule à sa façon : la Fureur bouillonne, la Foi luit à peine.
	var looks := {"fury": [2.2, 0.3], "mana": [1.2, 0.22], "focus": [0.7, 0.12], "faith": [0.4, 0.1]}
	var look: Array = looks.get(player.job.resource.id, [1.0, 0.18])
	_sp.set_look(look[0], look[1], 4)
	_sp_name.text = player.job.resource.name
	_sp_name.add_theme_color_override("font_color", color.lightened(0.35))
	_job.text = player.job.name
	_shown.clear()
	var c := player.combatant
	_hp.snap(c.hp / maxf(c.stats.max_hp, 1.0))
	_sp.snap(c.sp / maxf(c.stats.max_sp, 1.0))
	set_process(true)


func _process(_delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var c := player.combatant
	var hp_ratio := c.hp / maxf(c.stats.max_hp, 1.0)
	_hp.set_ratio(hp_ratio)
	_hp.set_shield(player.veil / maxf(c.stats.max_hp, 1.0))
	var low := hp_ratio < LOW_HP and hp_ratio > 0.0
	_hp.set_fill(HP_LOW_COLOR if low else HP_COLOR)
	_hp.set_pulse(1.0 if low else 0.0)
	_sp.set_ratio(c.sp / maxf(c.stats.max_sp, 1.0))
	# Les textes ne changent que lorsque les nombres changent.
	_set_text(_name, "name", player.hero.name)
	_set_text(_level, "level", str(player.hero.level))
	var veil := "  +%d" % ceili(player.veil) if player.veil >= 1.0 else ""
	_set_text(_hp_text, "hp", "%d / %d%s" % [ceili(c.hp), int(c.stats.max_hp), veil])
	_set_text(_sp_text, "sp", "%d / %d" % [int(c.sp), int(c.stats.max_sp)])


func _set_text(label: Label, key: String, text: String) -> void:
	if _shown.get(key, "") != text:
		_shown[key] = text
		label.text = text


## Portrait : fond teinté par la classe, sprite agrandi ×3, cadre doré, losange de niveau.
func _portrait_box() -> Control:
	var box := Control.new()
	box.custom_minimum_size = Vector2(96, 96)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop = _picture(SkillIcons.crisp((load("res://assets/ui/portrait_bg.png") as Texture2D).get_image()),
		Vector2(8, 8), Vector2(80, 80), true)
	box.add_child(_backdrop)
	_portrait = SpritePreview.new()
	_portrait.crop = PORTRAIT_CROP
	_portrait.position = Vector2(9, 9)
	_portrait.size = Vector2(78, 78)
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_portrait)
	box.add_child(_picture(SkillIcons.crisp((load("res://assets/ui/portrait_frame.png") as Texture2D).get_image()),
		Vector2.ZERO, Vector2(96, 96), true))
	var badge := LevelBadge.new()
	badge.position = Vector2(-8, 66)
	box.add_child(badge)
	_level = badge.label
	return box


func _picture(texture: Texture2D, at: Vector2, size_px: Vector2, smooth: bool = false) -> TextureRect:
	var rect := TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if smooth else CanvasItem.TEXTURE_FILTER_NEAREST
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.texture = texture
	rect.position = at
	rect.size = size_px
	return rect


func _label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", Fx.font())
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.07))
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Losange doré avec le niveau, posé sur le coin du portrait.
class LevelBadge extends Control:
	var label := Label.new()

	func _init() -> void:
		size = Vector2(36, 36)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_override("font", Fx.font())
		label.add_theme_font_size_override("font_size", 20)
		label.add_theme_color_override("font_color", Color(1.0, 0.97, 0.88))
		label.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0.02))
		label.add_theme_constant_override("outline_size", 6)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.position = Vector2.ZERO
		label.size = size
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)

	func _draw() -> void:
		var c := size * 0.5
		var r := size.x * 0.5
		var outer := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
		draw_colored_polygon(outer, Color(0.1, 0.07, 0.12))
		r -= 2.0
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]),
			Color(0.85, 0.64, 0.25))
		r -= 3.0
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]),
			Color(0.36, 0.2, 0.1))
