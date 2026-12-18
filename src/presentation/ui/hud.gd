## Interface en jeu : héros (PV, ressource de classe), barre de compétences, heure, plaques des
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

var _card := HeroCard.new()
var _skill_bar := SkillBar.new()
var _clock: Label
var _boss: Control
var _boss_bar: Gauge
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

	root.add_child(_card)
	_card.position = Vector2(28, 24)
	root.add_child(_skill_bar)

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
	_boss_bar = Gauge.new(Color(0.84, 0.28, 0.24), 18.0)
	_boss_bar.set_look(0.6, 0.14, 10)
	_boss_bar.position = Vector2(16, 36)
	_boss_bar.size = Vector2(788, 18)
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
	_card.bind(player)
	_skill_bar.bind(player)


func refresh_skills() -> void:
	_skill_bar.refresh()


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
		_boss_bar.set_ratio(boss.combatant.hp / maxf(boss.combatant.stats.max_hp, 1.0))
		_boss_shield.text = _shield_text(boss.combatant.shield)


func _make_plate() -> Control:
	var plate := Control.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar := Gauge.new(Color(0.84, 0.28, 0.24), 10.0)
	bar.set_look(0.6, 0.12)
	bar.position = Vector2(0, 26)
	bar.size = Vector2(140, 10)
	bar.name = "Bar"
	plate.add_child(bar)
	var shield := _label("", 18, Color(0.8, 0.9, 1.0))
	shield.name = "Shield"
	shield.position = Vector2(0, -2)
	plate.add_child(shield)
	return plate


func _fill_plate(plate: Control, enemy: Enemy) -> void:
	(plate.get_node("Bar") as Gauge).set_ratio(enemy.combatant.hp / maxf(enemy.combatant.stats.max_hp, 1.0))
	(plate.get_node("Shield") as Label).text = _shield_text(enemy.combatant.shield)


func _shield_text(shield: BreakShield) -> String:
	if shield.is_broken():
		return "BRISÉ"
	var parts: Array[String] = []
	for weakness in shield.weaknesses:
		parts.append(TYPE_ICONS[weakness] if weakness in shield.revealed else "?")
	return "Bouclier %d   %s" % [shield.points, " ".join(parts)]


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
