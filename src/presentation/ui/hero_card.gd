class_name HeroCard
extends Control

const SIZE := Vector2(560, 142)
const BODY_CROP := Rect2(14, 4, 36, 64)
const BODY_SIZE := Vector2(81, 144)
const BODY_DIRECTION := 1
const TEXT_LEFT := 112.0
const BAR_WIDTH := 300.0
const LOW_HP := 0.3
const PIP_LIT := Color(1.0, 0.66, 0.26)
const PIP_ARMED := Color(1.0, 0.92, 0.6)
const PIP_EMPTY := Color(1.0, 1.0, 1.0, 0.22)

var player: Player

var _body: SpritePreview
var _name: Label
var _job: Label
var _hp: UiBar
var _hp_value: Label
var _hp_max: Label
var _sp: UiBar
var _sp_name: Label
var _sp_value: Label
var _sp_max: Label
var _pips: Control
var _shown := {}
var _pip_state: Array[Color] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SIZE
	custom_minimum_size = SIZE
	var band := UiBand.new(UiBand.Fade.RIGHT, Color(0.0, 0.0, 0.0, 0.62), 0.42)
	band.position = Vector2(-28, 0)
	band.size = SIZE + Vector2(28, 0)
	add_child(band)

	_body = SpritePreview.new()
	_body.crop = BODY_CROP
	_body.position = Vector2(8, -2)
	_body.size = BODY_SIZE
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)

	_name = UiTheme.label("", 30)
	_name.position = Vector2(TEXT_LEFT, 4)
	add_child(_name)
	_pips = Control.new()
	_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pips.size = Vector2(90, 12)
	_pips.draw.connect(_draw_pips)
	add_child(_pips)
	_job = UiTheme.label("", 18, UiTheme.MUTED)
	_job.position = Vector2(TEXT_LEFT + BAR_WIDTH - 240, 12)
	_job.size = Vector2(240, 24)
	_job.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_job)

	var hp_row := _gauge_row(48.0, "PV")
	_hp_value = hp_row[0]
	_hp_max = hp_row[1]
	_hp = UiBar.new(UiTheme.HP, 5.0)
	_hp.position = Vector2(TEXT_LEFT, 86)
	_hp.size = Vector2(BAR_WIDTH, 5)
	add_child(_hp)

	var sp_row := _gauge_row(94.0, "")
	_sp_value = sp_row[0]
	_sp_max = sp_row[1]
	_sp_name = sp_row[2]
	_sp = UiBar.new(Color.WHITE, 4.0)
	_sp.position = Vector2(TEXT_LEFT, 128)
	_sp.size = Vector2(BAR_WIDTH, 4)
	add_child(_sp)
	set_process(false)


func _gauge_row(top: float, title: String) -> Array:
	var caption := UiTheme.label(title, 17, UiTheme.MUTED)
	caption.position = Vector2(TEXT_LEFT + 2, top + 13)
	add_child(caption)
	var maximum := UiTheme.label("", 19, UiTheme.MUTED, "numbers")
	maximum.position = Vector2(TEXT_LEFT, top + 9)
	maximum.size = Vector2(BAR_WIDTH, 26)
	maximum.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(maximum)
	var value := UiTheme.label("", 30, UiTheme.TEXT, "numbers")
	value.position = Vector2(TEXT_LEFT, top)
	value.size = Vector2(BAR_WIDTH - 62, 36)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(value)
	return [value, maximum, caption]


func bind(hero_player: Player) -> void:
	player = hero_player
	var hero := player.hero
	var color := Color.html(player.job.resource.color)
	_body.anim = HeroLook.anim(hero, "idle")
	_body.show_sprite("heroes/%s_%s_%d" % [hero.job_id, hero.appearance.body, hero.appearance.hair_style], HeroLook.palette(hero),
		HeroLook.weapon_sheet(hero), HeroLook.weapon_palette(hero.weapon_for(App.catalog.get_job(hero.job_id))))
	_body.direction = BODY_DIRECTION
	_sp.set_fill(color.lightened(0.1))
	_sp_name.text = player.job.resource.name
	_sp_name.add_theme_color_override("font_color", color.lightened(0.45))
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
	_hp.set_fill(UiTheme.HP_LOW if low else UiTheme.HP)
	_hp.set_pulse(1.0 if low else 0.0)
	_sp.set_ratio(c.sp / maxf(c.stats.max_sp, 1.0))
	if _set_text(_name, "name", player.hero.name):
		_pips.position = Vector2(TEXT_LEFT + _name.get_minimum_size().x + 14.0, 22)
	_set_text(_job, "job", "%s   Nv %d" % [player.job.name, player.hero.level])
	var veil := "+%d  " % ceili(player.veil) if player.veil >= 1.0 else ""
	_set_text(_hp_value, "hp", "%s%d" % [veil, ceili(c.hp)])
	_set_text(_hp_max, "hp_max", "/ %d" % int(c.stats.max_hp))
	_set_text(_sp_value, "sp", str(int(c.sp)))
	_set_text(_sp_max, "sp_max", "/ %d" % int(c.stats.max_sp))
	var pips := App.session.boost.pips()
	var state: Array[Color] = []
	for i in BoostGauge.MAX_PIPS:
		state.append(PIP_ARMED if i < player.armed else (PIP_LIT if i < pips else PIP_EMPTY))
	if state != _pip_state:
		_pip_state = state
		_pips.queue_redraw()


func _draw_pips() -> void:
	for i in _pip_state.size():
		var center := Vector2(6.0 + i * 15.0, 6.0)
		var color := _pip_state[i]
		var lit := color != PIP_EMPTY
		if lit:
			_pips.draw_circle(center, 7.0, Color(color, 0.25))
		_pips.draw_circle(center, 4.0, color)
		if lit:
			_pips.draw_circle(center + Vector2(-1, -1), 1.6, Color(1, 1, 1, 0.9))


func _set_text(target: Label, key: String, value: String) -> bool:
	if _shown.get(key, "") == value:
		return false
	_shown[key] = value
	target.text = value
	return true
