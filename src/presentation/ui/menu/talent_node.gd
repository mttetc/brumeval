class_name TalentNode
extends Control

signal pressed
signal focused

enum State { OWNED, OPEN, LOCKED }

const SIDE := 76.0
const LABEL_WIDTH := 240.0

var talent: TalentTree.Talent
var state: State

var _icon: TextureRect


func _init(entry: TalentTree.Talent, current: State) -> void:
	talent = entry
	state = current
	custom_minimum_size = Vector2.ONE * SIDE
	size = custom_minimum_size
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	var skill := not talent.unlocks_skill.is_empty()
	var texture := SkillIcons.texture(talent.unlocks_skill) if skill else UiTheme.glyph(_glyph())
	var inset := 5.0 if skill else 16.0
	_icon = UiTheme.icon(texture, SIDE - inset * 2.0)
	_icon.position = Vector2.ONE * inset
	add_child(_icon)
	if state == State.LOCKED:
		_icon.modulate = Color(0.45, 0.45, 0.5, 0.7)
	elif state == State.OWNED and not skill:
		_icon.modulate = UiTheme.GOLD
	var name := UiTheme.label(talent.name, 19, UiTheme.TEXT if state != State.LOCKED else UiTheme.FAINT)
	name.position = Vector2((SIDE - LABEL_WIDTH) * 0.5, SIDE + 4.0)
	name.size = Vector2(LABEL_WIDTH, 26)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(name)
	if state != State.OWNED and talent.cost > 1:
		var cost := UiTheme.label("%d" % talent.cost, 17, UiTheme.GOLD, "bold")
		cost.position = Vector2(SIDE - 18.0, -4.0)
		add_child(cost)
	focus_entered.connect(func() -> void:
		queue_redraw()
		focused.emit()
	)
	focus_exited.connect(queue_redraw)
	mouse_entered.connect(grab_focus)


func _glyph() -> String:
	var bonus := talent.stat_bonus.to_dict()
	for key: String in Stats.KEYS:
		if not is_zero_approx(float(bonus[key])):
			return String(MenuPage.stat_label(key)["glyph"])
	return "unknown"


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or event.is_action_pressed("ui_accept"):
		pressed.emit()
		accept_event()


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	var colors := {
		State.OWNED: [Color(0.16, 0.12, 0.05, 0.92), UiTheme.GOLD, 2.0],
		State.OPEN: [Color(0.05, 0.05, 0.08, 0.9), Color(1, 1, 1, 0.8), 1.5],
		State.LOCKED: [Color(0.03, 0.03, 0.04, 0.8), Color(1, 1, 1, 0.18), 1.0],
	}
	var look: Array = colors[state]
	if state == State.OWNED:
		for ring in 3:
			draw_rect(box.grow(2.0 + ring * 2.5), Color(UiTheme.GOLD, 0.16 - ring * 0.045), false, 2.5)
	draw_rect(box, look[0])
	draw_rect(box, look[1], false, look[2])
	if has_focus():
		draw_rect(box.grow(5.0), Color(1, 1, 1, 0.9), false, 2.0)
