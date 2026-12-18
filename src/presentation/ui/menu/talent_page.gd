class_name TalentPage
extends MenuPage

const COLUMN := 300.0
const ROW := 150.0
const TOP := 128.0
const DETAIL_TOP := 650.0
const LINK_OWNED := Color(0.96, 0.82, 0.5, 0.95)
const LINK_OPEN := Color(1.0, 1.0, 1.0, 0.5)
const LINK_LOCKED := Color(1.0, 1.0, 1.0, 0.14)

var _tree: TalentTree
var _nodes: Dictionary[String, TalentNode] = {}
var _detail_name: Label
var _detail_text: Label
var _detail_state: Label
var _focus_id: String = ""


func help() -> String:
	return "Choisissez un talent à débloquer."


func build() -> void:
	var job := App.catalog.get_job(hero.job_id)
	_tree = App.catalog.get_talent_tree(job.talent_tree)
	_nodes.clear()
	add_child(UiTheme.label("Talents", 40))
	var subtitle := UiTheme.label(job.name, 24, UiTheme.MUTED)
	subtitle.position = Vector2(160, 14)
	add_child(subtitle)
	var points := UiTheme.label("Points disponibles   %d" % hero.talent_points, 26, UiTheme.GOLD if hero.talent_points > 0 else UiTheme.MUTED)
	points.size = Vector2(WIDTH, 40)
	points.position = Vector2(0, 8)
	points.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(points)
	var rule := UiRule.new(false, true, WIDTH)
	rule.position = Vector2(0, 58)
	rule.size = Vector2(WIDTH, 9)
	add_child(rule)

	var columns := 1
	for talent: TalentTree.Talent in _tree.nodes.values():
		columns = maxi(columns, talent.cell.x + 1)
	var left := (WIDTH - columns * COLUMN) * 0.5
	for i in _tree.branches.size():
		var title := UiTheme.label(_tree.branches[i], 22, UiTheme.MUTED)
		title.position = Vector2(left + i * COLUMN, 80)
		title.size = Vector2(COLUMN, 30)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(title)

	var links := Control.new()
	links.mouse_filter = Control.MOUSE_FILTER_IGNORE
	links.size = size
	links.draw.connect(_draw_links.bind(links))
	add_child(links)
	for talent: TalentTree.Talent in _tree.nodes.values():
		var node := TalentNode.new(talent, _state(talent))
		node.position = Vector2(left + talent.cell.x * COLUMN + (COLUMN - TalentNode.SIDE) * 0.5, TOP + talent.cell.y * ROW)
		node.pressed.connect(_unlock.bind(talent.id))
		node.focused.connect(_describe.bind(talent))
		add_child(node)
		_nodes[talent.id] = node

	var band := UiBand.new(UiBand.Fade.RIGHT, Color(0, 0, 0, 0.55), 0.6)
	band.position = Vector2(0, DETAIL_TOP)
	band.size = Vector2(WIDTH, 150)
	add_child(band)
	_detail_name = UiTheme.label("", 30)
	_detail_name.position = Vector2(24, DETAIL_TOP + 12)
	add_child(_detail_name)
	_detail_state = UiTheme.label("", 22, UiTheme.MUTED)
	_detail_state.position = Vector2(24, DETAIL_TOP + 12)
	_detail_state.size = Vector2(WIDTH - 48, 40)
	_detail_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_detail_state)
	_detail_text = UiTheme.label("", 24)
	_detail_text.position = Vector2(24, DETAIL_TOP + 58)
	_detail_text.size = Vector2(WIDTH - 48, 80)
	_detail_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_detail_text)


func focus_first() -> void:
	var target: TalentNode = _nodes.get(_focus_id)
	if target == null:
		for node: TalentNode in _nodes.values():
			if target == null or node.state == TalentNode.State.OPEN and target.state != TalentNode.State.OPEN:
				target = node
	if target != null:
		target.grab_focus.call_deferred()


func _state(talent: TalentTree.Talent) -> TalentNode.State:
	if talent.id in hero.unlocked_talents:
		return TalentNode.State.OWNED
	for required in talent.requires:
		if required not in hero.unlocked_talents:
			return TalentNode.State.LOCKED
	return TalentNode.State.OPEN


func _draw_links(canvas: Control) -> void:
	for talent: TalentTree.Talent in _tree.nodes.values():
		var node := _nodes[talent.id]
		for required in talent.requires:
			if not _nodes.has(required):
				continue
			var parent := _nodes[required]
			var from := parent.position + Vector2(TalentNode.SIDE * 0.5, TalentNode.SIDE + 32.0)
			var to := node.position + Vector2(TalentNode.SIDE * 0.5, -6.0)
			var color := LINK_LOCKED
			if parent.state == TalentNode.State.OWNED:
				color = LINK_OWNED if node.state == TalentNode.State.OWNED else LINK_OPEN
			var bend := (from.y + to.y) * 0.5
			canvas.draw_polyline(PackedVector2Array([from, Vector2(from.x, bend), Vector2(to.x, bend), to]), color, 2.0, true)


func _describe(talent: TalentTree.Talent) -> void:
	_focus_id = talent.id
	_detail_name.text = talent.name
	_detail_text.text = talent.description
	var error := _tree.check_unlock(hero, talent.id)
	var cost := "%d point" % talent.cost if talent.cost == 1 else "%d points" % talent.cost
	_detail_state.text = {
		"talent_already_unlocked": "Acquis",
		"talent_locked": "Verrouillé · " + cost,
		"talent_no_points": "Pas assez de points · " + cost,
	}.get(error, "Disponible · " + cost)


func _unlock(talent_id: String) -> void:
	var result := App.heroes.unlock_talent(hero, talent_id)
	if not result.is_ok():
		Sfx.play_ui("cancel")
		return
	Sfx.play_ui("unlock")
	_focus_id = talent_id
	changed.emit()
	open(hero)
	focus_first()
