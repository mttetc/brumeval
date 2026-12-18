## Barre de compétences à la MMORPG, en bas au centre : attaque, attaque lourde,
## compétences 1 à 4, mobilité, Élan. Les touches suivent le dernier appareil
## utilisé : clavier et souris, clavier seul (J, K...) ou manette.
##
## La barre se construit à partir d'entrées simples (configure), ce qui permet de
## la tester sans héros ; bind() la relie au héros et la tient à jour.
class_name SkillBar
extends PanelContainer

const MARGIN_BOTTOM := 22.0
const SKILL_KEYS := ["1", "2", "3", "4"]
const SKILL_PADS := ["LB", "RB", "LT", "Y"]
const SKILL_KEYS_ONLY := ["U", "I", "O", "P"]
const PIP_LIT := Color(0.86, 0.62, 0.26)
const PIP_ARMED := Color(1.0, 0.9, 0.55)
const CATACLYSM_GLOW := Color(0.75, 0.5, 1.0)
const COUNTER_GLOW := Color(1.0, 0.85, 0.4)
const DRAW_COLOR := Color(0.92, 0.9, 0.82)
const PERFECT_COLOR := Color(1.0, 0.82, 0.3)
const LATE_COLOR := Color(1.0, 0.4, 0.32)
const CHARGE_COLORS := [Color(1.0, 0.92, 0.7), Color(1.0, 0.62, 0.25), Color(1.0, 0.34, 0.2)]

var slots: Dictionary[String, SkillSlot] = {}
var player: Player

var _row: HBoxContainer
var _mode: String = "mouse"


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.05, 0.045, 0.08, 0.72)
	plate.border_color = Color(UiTheme.GOLD_DIM, 0.75)
	plate.set_border_width_all(2)
	plate.set_corner_radius_all(3)
	plate.shadow_color = Color(0, 0, 0, 0.35)
	plate.shadow_size = 6
	plate.content_margin_left = 12
	plate.content_margin_right = 12
	plate.content_margin_top = 2
	plate.content_margin_bottom = 10
	add_theme_stylebox_override("panel", plate)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 8)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	set_process(false)


## entries : une entrée par emplacement (voir SkillSlot.setup), plus "group" : un
## écart sépare deux groupes voisins.
func configure(entries: Array[Dictionary]) -> void:
	for child in _row.get_children():
		_row.remove_child(child)
		child.queue_free()
	slots.clear()
	var group := -1
	for entry in entries:
		var entry_group: int = entry.get("group", 0)
		if group != -1 and entry_group != group:
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(10, 0)
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_row.add_child(gap)
		group = entry_group
		var slot := SkillSlot.new()
		_row.add_child(slot)
		slot.setup(entry)
		slot.show_keys(_mode)
		slots[slot.action] = slot
	_place()


func bind(hero_player: Player) -> void:
	player = hero_player
	refresh()
	set_process(true)


## Reconstruit les emplacements depuis le héros (classe, compétences apprises).
func refresh() -> void:
	if player == null:
		return
	var color := Color.html(player.job.resource.color).lightened(0.3)
	var entries: Array[Dictionary] = []
	if not player.combo.is_empty():
		entries.append({"action": "attack", "icon": SkillIcons.texture(player.combo[0].id),
			"keyboard": "mouse_left", "keys": "J", "pad": "X", "group": 0})
	if player.heavy != null:
		# Le coup chargé n'a pas de touche à lui : c'est l'attaque, maintenue.
		entries.append({"action": "heavy", "input": "", "icon": SkillIcons.texture(player.heavy.id),
			"keyboard": "mouse_left", "keys": "J", "pad": "X", "hold": true, "group": 0})
	for i in mini(player.skills.size(), Player.SKILL_SLOTS):
		var skill := player.skills[i]
		entries.append({"action": "skill_%d" % (i + 1), "icon": SkillIcons.texture(skill.id),
			"keyboard": SKILL_KEYS[i], "keys": SKILL_KEYS_ONLY[i], "pad": SKILL_PADS[i], "cost": skill.sp_cost, "cost_color": color, "group": 1})
	entries.append({"action": "dodge", "icon": SkillIcons.texture(player.job.mobility),
		"keyboard": "mouse_right", "keys": "K", "pad": "B", "group": 2})
	entries.append({"action": "boost", "icon": SkillIcons.texture("boost"), "keyboard": "R", "keys": "L", "pad": "RT", "group": 2})
	configure(entries)


func _place() -> void:
	reset_size()
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	var minimum := get_combined_minimum_size()
	offset_left = -minimum.x * 0.5
	offset_right = minimum.x * 0.5
	offset_top = -minimum.y - MARGIN_BOTTOM
	offset_bottom = -MARGIN_BOTTOM


func _input(event: InputEvent) -> void:
	var mode := _mode
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		mode = "pad"
	elif event is InputEventMouseButton:
		mode = "mouse"
	elif event is InputEventKey and event.pressed:
		# Frapper ou esquiver au clavier : on joue sans souris. Les autres touches
		# (déplacement, compétences) servent aussi avec la souris et ne disent rien.
		if event.is_action("attack") or event.is_action("dodge"):
			mode = "keys"
		elif mode == "pad":
			mode = "mouse"
	set_mode(mode)
	for slot: SkillSlot in slots.values():
		if not slot.input_action.is_empty() and event.is_action_pressed(slot.input_action):
			slot.press()


func set_mode(mode: String) -> void:
	if mode == _mode:
		return
	_mode = mode
	for slot: SkillSlot in slots.values():
		slot.show_keys(_mode)


func _process(_delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var combatant := player.combatant
	for i in mini(player.skills.size(), Player.SKILL_SLOTS):
		var slot: SkillSlot = slots.get("skill_%d" % (i + 1))
		if slot == null:
			continue
		var skill := player.skills[i]
		slot.set_cooldown(player.cooldowns.get(skill.id, 0.0), skill.cooldown)
		slot.set_affordable(combatant.can_pay(skill.sp_cost))
	if slots.has("dodge"):
		slots["dodge"].set_cooldown(player.kit.mobility_cooldown, player.kit.mobility_cooldown_total)
	if slots.has("boost"):
		_show_boost(slots["boost"])
	if slots.has("heavy"):
		_show_heavy(slots["heavy"], player.kit.indicators())


func _show_boost(slot: SkillSlot) -> void:
	var pips := App.session.boost.pips()
	var dots: Array[Color] = []
	for i in BoostGauge.MAX_PIPS:
		dots.append(PIP_ARMED if i < player.armed else (PIP_LIT if i < pips else Color(0, 0, 0, 0)))
	slot.set_indicators(dots, 0.0, Color.WHITE, PIP_ARMED if player.armed > 0 else Color(0, 0, 0, 0))
	slot.set_affordable(pips > 0 or player.armed > 0)


## Ce que la classe montre sur l'attaque lourde : crans de charge (Lame), runes et
## Cataclysme (Arcaniste), arc bandé (Chasseur), riposte prête (Clerc).
func _show_heavy(slot: SkillSlot, state: Dictionary) -> void:
	var dots: Array[Color] = []
	var meter := 0.0
	var meter_color := Color.WHITE
	var glow := Color(0, 0, 0, 0)
	var icon := player.heavy.id
	if state.has("charge"):
		var level: int = state["charge"]
		for i in CHARGE_COLORS.size():
			dots.append(CHARGE_COLORS[i] if i < level else Color(0, 0, 0, 0))
		if level >= CHARGE_COLORS.size():
			glow = CHARGE_COLORS[-1]
	if state.has("runes"):
		var runes: Array = state["runes"]
		for i in ArcanistKit.RESONANCE:
			dots.append(Fx.color_for(runes[i]).clamp() if i < runes.size() else Color(0, 0, 0, 0))
		if runes.size() >= ArcanistKit.RESONANCE:
			icon = "arc_cata"
			glow = CATACLYSM_GLOW
	if state.has("draw"):
		meter = state["draw"]
		match int(state.get("phase", 0)):
			1:
				meter_color = PERFECT_COLOR
				glow = PERFECT_COLOR
			2:
				meter_color = LATE_COLOR
			_:
				meter_color = DRAW_COLOR
	if state.get("counter", false):
		glow = COUNTER_GLOW
	slot.set_icon(SkillIcons.texture(icon))
	slot.set_indicators(dots, meter, meter_color, glow)
