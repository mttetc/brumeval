class_name Hud
extends CanvasLayer

const BOSS_WIDTH := 900.0
const PLATE_WIDTH := 124.0
const CLOCK_WIDTH := 340.0
const FEED_TOP := 104.0

var player: Player
var camera: Camera3D

var _card := HeroCard.new()
var _skill_bar := SkillBar.new()
var _clock_day: Label
var _clock_time: Label
var _boss: Control
var _boss_bar: UiBar
var _boss_name: Label
var _boss_shield: UiShield
var _plates: Dictionary[int, Control] = {}
var _toast: Control
var _toast_text: Label
var _prompt: Control
var _prompt_text: Label
var _hurt: ColorRect
var _feed := LootFeed.new()
var dock := MenuDock.new()


func _ready() -> void:
	layer = 5
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_hurt = ColorRect.new()
	_hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt.color = Color(0.7, 0.05, 0.05, 0.0)
	_hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hurt)

	root.add_child(_card)
	_card.position = Vector2(28, 24)
	root.add_child(_skill_bar)
	root.add_child(_make_clock())
	root.add_child(_make_boss())
	_feed.anchor_left = 1.0
	_feed.anchor_right = 1.0
	_feed.offset_left = -LootFeed.ENTRY.x
	_feed.offset_right = 0.0
	_feed.offset_top = FEED_TOP
	root.add_child(_feed)
	root.add_child(dock)

	_toast = _centered_band(Vector2(820, 52), 150.0)
	_toast_text = _toast.get_meta("label")
	_toast.modulate.a = 0.0
	root.add_child(_toast)

	_prompt = _centered_band(Vector2(560, 46), 0.0)
	_prompt.anchor_top = 1.0
	_prompt.anchor_bottom = 1.0
	_prompt.offset_top = -184
	_prompt.offset_bottom = -138
	_prompt_text = _prompt.get_meta("label")
	_prompt.visible = false
	root.add_child(_prompt)


func _make_clock() -> Control:
	var clock := Control.new()
	clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock.anchor_left = 1.0
	clock.anchor_right = 1.0
	clock.offset_left = -CLOCK_WIDTH
	clock.offset_top = 24
	clock.offset_bottom = 72
	var band := UiBand.new(UiBand.Fade.LEFT, Color(0, 0, 0, 0.6), 0.5)
	band.set_anchors_preset(Control.PRESET_FULL_RECT)
	clock.add_child(band)
	var glyph := UiTheme.icon(UiTheme.glyph("time"), 24.0, UiTheme.MUTED)
	glyph.position = Vector2(CLOCK_WIDTH - 196, 12)
	clock.add_child(glyph)
	_clock_day = UiTheme.label("", 20, UiTheme.MUTED)
	_clock_day.position = Vector2(CLOCK_WIDTH - 166, 12)
	clock.add_child(_clock_day)
	_clock_time = UiTheme.label("", 30, UiTheme.TEXT, "numbers")
	_clock_time.position = Vector2(CLOCK_WIDTH - 110, 4)
	_clock_time.size = Vector2(84, 40)
	_clock_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	clock.add_child(_clock_time)
	return clock


func _make_boss() -> Control:
	_boss = Control.new()
	_boss.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss.anchor_left = 0.5
	_boss.anchor_right = 0.5
	_boss.offset_left = -BOSS_WIDTH * 0.5
	_boss.offset_right = BOSS_WIDTH * 0.5
	_boss.offset_top = 22
	_boss.offset_bottom = 104
	_boss.visible = false
	var band := UiBand.new(UiBand.Fade.BOTH, Color(0, 0, 0, 0.62), 0.6)
	band.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss.add_child(band)
	_boss_name = UiTheme.label("", 30, UiTheme.TEXT, "title")
	_boss_name.position = Vector2(150, 8)
	_boss_name.size = Vector2(BOSS_WIDTH - 300, 40)
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss.add_child(_boss_name)
	_boss_bar = UiBar.new(UiTheme.DANGER, 7.0)
	_boss_bar.segments = 10
	_boss_bar.position = Vector2(150, 56)
	_boss_bar.size = Vector2(BOSS_WIDTH - 300, 7)
	_boss.add_child(_boss_bar)
	_boss_shield = UiShield.new()
	_boss_shield.position = Vector2(BOSS_WIDTH - 146, 40)
	_boss.add_child(_boss_shield)
	return _boss


func _centered_band(band_size: Vector2, top: float) -> Control:
	var holder := UiBand.new(UiBand.Fade.BOTH, Color(0, 0, 0, 0.6), 0.55)
	holder.anchor_left = 0.5
	holder.anchor_right = 0.5
	holder.offset_left = -band_size.x * 0.5
	holder.offset_right = band_size.x * 0.5
	holder.offset_top = top
	holder.offset_bottom = top + band_size.y
	var text := UiTheme.label("", 26)
	text.set_anchors_preset(Control.PRESET_FULL_RECT)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	holder.add_child(text)
	holder.set_meta("label", text)
	return holder


func bind(hero_player: Player, world_camera: Camera3D) -> void:
	player = hero_player
	camera = world_camera
	player.hit_taken.connect(func(_a: Actor, result: HitResult) -> void:
		if not result.healed:
			_hurt.color.a = 0.28
	)
	player.action_refused.connect(func(reason: String) -> void:
		toast(("Pas assez de " + player.job.resource.name) if reason == "sp" else "Compétence en recharge", Color(0.9, 0.6, 0.5))
	)
	_card.bind(player)
	_skill_bar.bind(player)


func refresh_skills() -> void:
	_skill_bar.refresh()


func toast(text: String, color: Color = UiTheme.TEXT) -> void:
	_toast_text.text = text
	_toast_text.add_theme_color_override("font_color", color)
	var tween := _toast.create_tween()
	_toast.modulate.a = 1.0
	tween.tween_interval(1.6)
	tween.tween_property(_toast, "modulate:a", 0.0, 0.5)


func loot(item: Item, tier: LootTable.Tier, equipped: bool) -> void:
	_feed.push(item, tier, equipped)


func banner(text: String) -> void:
	var holder := _centered_band(Vector2(1100, 86), 220.0)
	var label: Label = holder.get_meta("label")
	label.text = text
	label.add_theme_font_override("font", UiTheme.font("title"))
	label.add_theme_font_size_override("font_size", 44)
	label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.84))
	holder.modulate.a = 0.0
	add_child(holder)
	var tween := holder.create_tween()
	tween.tween_property(holder, "modulate:a", 1.0, 0.5)
	tween.tween_interval(1.8)
	tween.tween_property(holder, "modulate:a", 0.0, 0.8)
	tween.tween_callback(holder.queue_free)


func prompt(text: String) -> void:
	_prompt_text.text = text
	_prompt.visible = not text.is_empty()


func _process(delta: float) -> void:
	if player == null:
		return
	_clock_day.text = "Jour %d" % App.session.clock.day
	_clock_time.text = App.session.clock.label()
	_hurt.color.a = maxf(_hurt.color.a - delta * 0.9, 0.0)
	_update_plates()


func _update_plates() -> void:
	var boss: Enemy = null
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy.definition.boss and enemy.engaged and not enemy.dead:
			boss = enemy
			if _plates.has(enemy.get_instance_id()):
				_plates[enemy.get_instance_id()].queue_free()
				_plates.erase(enemy.get_instance_id())
			continue
		var id := enemy.get_instance_id()
		if not _plates.has(id):
			_plates[id] = _make_plate()
			add_child(_plates[id])
	for id: int in _plates.keys():
		var plate := _plates[id]
		var enemy := instance_from_id(id) as Enemy
		if enemy == null or enemy.dead:
			plate.queue_free()
			_plates.erase(id)
			continue
		var head := enemy.global_position + Vector3.UP * (1.25 if enemy.radius < 0.8 else 4.2)
		var visible := enemy.engaged and not camera.is_position_behind(head)
		plate.visible = visible
		if visible:
			plate.position = camera.unproject_position(head) - Vector2(PLATE_WIDTH * 0.5, 0)
			_fill_plate(plate, enemy)
	_boss.visible = boss != null
	if boss != null:
		_boss_name.text = boss.definition.name
		_boss_bar.set_ratio(boss.combatant.hp / maxf(boss.combatant.stats.max_hp, 1.0))
		_boss_shield.show_shield(boss.combatant.shield)


func _make_plate() -> Control:
	var plate := Control.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shield := UiShield.new()
	shield.name = "Shield"
	shield.position = Vector2(0, -18)
	plate.add_child(shield)
	var bar := UiBar.new(UiTheme.DANGER, 4.0)
	bar.name = "Bar"
	bar.position = Vector2(0, 20)
	bar.size = Vector2(PLATE_WIDTH, 4)
	plate.add_child(bar)
	return plate


func _fill_plate(plate: Control, enemy: Enemy) -> void:
	(plate.get_node("Bar") as UiBar).set_ratio(enemy.combatant.hp / maxf(enemy.combatant.stats.max_hp, 1.0))
	(plate.get_node("Shield") as UiShield).show_shield(enemy.combatant.shield)
