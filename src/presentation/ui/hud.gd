## Interface en jeu : héros (PV, ressource de classe, Élan), compétences, heure, plaques des
## ennemis (PV, bouclier, faiblesses découvertes), barre du boss, messages.
class_name Hud
extends CanvasLayer

const GOLD := Color(0.95, 0.8, 0.45)
const INK := Color(0.07, 0.06, 0.1, 0.82)
const TYPE_ICONS := {
	"sword": "Épée", "spear": "Lance", "dagger": "Dague", "axe": "Hache", "bow": "Arc", "staff": "Bâton",
	"fire": "Feu", "ice": "Glace", "wind": "Vent", "lightning": "Foudre", "light": "Lumière", "dark": "Ténèbres",
}

var player: Player
var camera: Camera3D

var _hp: ProgressBar
var _sp: ProgressBar
var _hp_text: Label
var _name: Label
var _pips: Array[Panel] = []
var _skills: Array[Dictionary] = []
var _clock: Label
var _boss: Control
var _boss_bar: ProgressBar
var _boss_name: Label
var _boss_shield: Label
## Plaques des ennemis, par identifiant d'instance : un ennemi libéré (mort,
## changement de carte) ne laisse pas de référence invalide derrière lui.
var _plates: Dictionary[int, Control] = {}
var _toast: Label
var _prompt: Label
var _hurt: ColorRect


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

	var card := _panel(Vector2(36, 30), Vector2(420, 132))
	root.add_child(card)
	_name = _label("", 30, GOLD)
	_name.position = Vector2(18, 8)
	card.add_child(_name)
	_hp = _bar(Vector2(18, 52), Vector2(384, 18), Color(0.45, 0.85, 0.45))
	card.add_child(_hp)
	_hp_text = _label("", 18, Color(0.95, 0.95, 0.9))
	_hp_text.position = Vector2(300, 28)
	card.add_child(_hp_text)
	_sp = _bar(Vector2(18, 78), Vector2(384, 10), Color(0.45, 0.7, 1.0))
	card.add_child(_sp)
	for i in BoostGauge.MAX_PIPS:
		var pip := Panel.new()
		pip.position = Vector2(18 + i * 30, 100)
		pip.size = Vector2(22, 22)
		card.add_child(pip)
		_pips.append(pip)
	var elan := _label("ÉLAN", 16, Color(0.9, 0.8, 0.6, 0.8))
	elan.position = Vector2(176, 101)
	card.add_child(elan)

	var keys := ["1", "2", "3", "4"]
	for i in keys.size():
		var slot := _panel(Vector2(36 + i * 152, 0), Vector2(140, 64))
		slot.anchor_top = 1.0
		slot.anchor_bottom = 1.0
		slot.offset_top = -96
		slot.offset_bottom = -32
		root.add_child(slot)
		var title := _label("", 18, Color(0.95, 0.92, 0.85))
		title.position = Vector2(10, 6)
		title.size = Vector2(124, 24)
		title.clip_text = true
		slot.add_child(title)
		var cost := _label("", 16, Color(0.55, 0.75, 1.0))
		cost.position = Vector2(10, 34)
		slot.add_child(cost)
		var key := _label(keys[i], 16, GOLD)
		key.position = Vector2(118, 34)
		slot.add_child(key)
		var shade := ColorRect.new()
		shade.color = Color(0, 0, 0, 0.55)
		shade.position = Vector2.ZERO
		shade.size = Vector2(140, 0)
		slot.add_child(shade)
		_skills.append({"title": title, "cost": cost, "shade": shade, "slot": slot})

	_clock = _label("", 26, Color(0.95, 0.92, 0.85))
	_clock.anchor_left = 1.0
	_clock.anchor_right = 1.0
	_clock.offset_left = -170
	_clock.offset_top = 30
	root.add_child(_clock)

	_boss = _panel(Vector2.ZERO, Vector2(820, 64))
	_boss.anchor_left = 0.5
	_boss.anchor_right = 0.5
	_boss.offset_left = -410
	_boss.offset_right = 410
	_boss.offset_top = 28
	_boss.offset_bottom = 92
	_boss.visible = false
	root.add_child(_boss)
	_boss_name = _label("", 24, GOLD)
	_boss_name.position = Vector2(16, 4)
	_boss.add_child(_boss_name)
	_boss_shield = _label("", 22, Color(0.75, 0.88, 1.0))
	_boss_shield.position = Vector2(600, 4)
	_boss.add_child(_boss_shield)
	_boss_bar = _bar(Vector2(16, 38), Vector2(788, 14), Color(0.9, 0.35, 0.3))
	_boss.add_child(_boss_bar)

	_toast = _label("", 34, GOLD)
	_toast.anchor_left = 0.5
	_toast.anchor_right = 0.5
	_toast.offset_left = -500
	_toast.offset_right = 500
	_toast.offset_top = 160
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.modulate.a = 0.0
	root.add_child(_toast)

	_prompt = _label("", 24, Color(1, 1, 1))
	_prompt.anchor_left = 0.5
	_prompt.anchor_right = 0.5
	_prompt.anchor_top = 1.0
	_prompt.anchor_bottom = 1.0
	_prompt.offset_left = -300
	_prompt.offset_right = 300
	_prompt.offset_top = -170
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_prompt)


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
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color.html(player.job.resource.color)
	_sp.add_theme_stylebox_override("fill", fill)
	refresh_skills()


func refresh_skills() -> void:
	for i in _skills.size():
		var slot: Dictionary = _skills[i]
		var has := i < player.skills.size()
		slot["slot"].visible = has
		if has:
			slot["title"].text = player.skills[i].name
			slot["cost"].text = "%d %s" % [player.skills[i].sp_cost, player.job.resource.name]
			slot["cost"].add_theme_color_override("font_color", Color.html(player.job.resource.color).lightened(0.25))


func toast(text: String, color: Color = GOLD) -> void:
	_toast.text = text
	_toast.add_theme_color_override("font_color", color)
	var tween := _toast.create_tween()
	_toast.modulate.a = 1.0
	tween.tween_interval(1.6)
	tween.tween_property(_toast, "modulate:a", 0.0, 0.5)


## Nom du lieu, en grand, qui apparaît puis s'efface.
func banner(text: String) -> void:
	var label := _label(text, 52, Color(0.98, 0.9, 0.7))
	label.add_theme_font_override("font", load("res://assets/fonts/Cinzel.ttf"))
	label.add_theme_constant_override("outline_size", 10)
	label.anchor_left = 0.5
	label.anchor_right = 0.5
	label.offset_left = -600
	label.offset_right = 600
	label.offset_top = 230
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.modulate.a = 0.0
	add_child(label)
	var tween := label.create_tween()
	tween.tween_property(label, "modulate:a", 1.0, 0.6)
	tween.tween_interval(1.8)
	tween.tween_property(label, "modulate:a", 0.0, 0.9)
	tween.tween_callback(label.queue_free)


func prompt(text: String) -> void:
	_prompt.text = text


func _process(delta: float) -> void:
	if player == null:
		return
	var c := player.combatant
	_name.text = "%s  ·  Niv. %d" % [player.hero.name, player.hero.level]
	_hp.max_value = c.stats.max_hp
	_hp.value = c.hp
	_hp_text.text = "%d / %d" % [int(c.hp), int(c.stats.max_hp)]
	_sp.max_value = c.stats.max_sp
	_sp.value = c.sp
	var pips := App.session.boost.pips()
	for i in _pips.size():
		var lit := i < pips
		var armed := i < player.armed
		_pips[i].add_theme_stylebox_override("panel", _pip_style(lit, armed))
	for i in mini(_skills.size(), player.skills.size()):
		var skill := player.skills[i]
		var left: float = player.cooldowns.get(skill.id, 0.0)
		var ratio := left / maxf(skill.cooldown, 0.01)
		_skills[i]["shade"].size.y = 64.0 * ratio
		_skills[i]["slot"].modulate = Color(1, 1, 1) if c.can_pay(skill.sp_cost) else Color(0.6, 0.6, 0.7)
	_clock.text = "Jour %d  %s" % [App.session.clock.day, App.session.clock.label()]
	_hurt.color.a = maxf(_hurt.color.a - delta * 0.9, 0.0)
	_update_plates()


func _update_plates() -> void:
	var boss: Enemy = null
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy.definition.boss and enemy.engaged and not enemy.dead:
			boss = enemy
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
			plate.position = camera.unproject_position(head) - Vector2(70, 0)
			_fill_plate(plate, enemy)
	_boss.visible = boss != null
	if boss != null:
		_boss_name.text = boss.definition.name
		_boss_bar.max_value = boss.combatant.stats.max_hp
		_boss_bar.value = boss.combatant.hp
		_boss_shield.text = _shield_text(boss.combatant.shield)


func _make_plate() -> Control:
	var plate := Control.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar := _bar(Vector2(0, 26), Vector2(140, 8), Color(0.9, 0.35, 0.3))
	bar.name = "Bar"
	plate.add_child(bar)
	var shield := _label("", 18, Color(0.8, 0.9, 1.0))
	shield.name = "Shield"
	shield.position = Vector2(0, -2)
	plate.add_child(shield)
	return plate


func _fill_plate(plate: Control, enemy: Enemy) -> void:
	var bar := plate.get_node("Bar") as ProgressBar
	bar.max_value = enemy.combatant.stats.max_hp
	bar.value = enemy.combatant.hp
	(plate.get_node("Shield") as Label).text = _shield_text(enemy.combatant.shield)


func _shield_text(shield: BreakShield) -> String:
	if shield.is_broken():
		return "BRISÉ"
	var parts: Array[String] = []
	for weakness in shield.weaknesses:
		parts.append(TYPE_ICONS[weakness] if weakness in shield.revealed else "?")
	return "Bouclier %d   %s" % [shield.points, " ".join(parts)]


func _pip_style(lit: bool, armed: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 0.75, 0.3) if armed else (Color(0.75, 0.55, 0.25) if lit else Color(0.15, 0.13, 0.18))
	style.border_color = GOLD if lit else Color(0.4, 0.35, 0.3)
	style.set_border_width_all(2)
	style.set_corner_radius_all(11)
	if armed:
		style.shadow_color = Color(1.0, 0.7, 0.3, 0.8)
		style.shadow_size = 6
	return style


func _panel(at: Vector2, size: Vector2) -> Panel:
	var panel := Panel.new()
	panel.position = at
	panel.size = size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = INK
	style.border_color = Color(GOLD, 0.7)
	style.set_border_width_all(2)
	style.set_corner_radius_all(3)
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 4
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _bar(at: Vector2, size: Vector2, fill: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.add_theme_font_size_override("font_size", 1)
	bar.custom_minimum_size = size
	bar.position = at
	bar.size = size
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.03, 0.03, 0.05, 0.9)
	back.border_color = Color(0.35, 0.3, 0.25)
	back.set_border_width_all(1)
	var front := StyleBoxFlat.new()
	front.bg_color = fill
	bar.add_theme_stylebox_override("background", back)
	bar.add_theme_stylebox_override("fill", front)
	return bar


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", Fx.font())
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.08))
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
