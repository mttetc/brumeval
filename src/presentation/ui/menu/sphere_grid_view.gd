class_name SphereGridView
extends Control

signal selected_changed(node_id: String)
signal allocate_requested(node_id: String)

const UNIT := 30.0
const ZOOM_MIN := 0.3
const ZOOM_MAX := 1.9
const ZOOM_STEP := 1.12
const ZOOM_START := 1.1
const FOLLOW := 12.0
const CLICK_SLOP := 6.0
const HIT_SLOP := 6.0
const LIMIT := 40.0
const RADII := {"minor": 8.0, "notable": 15.0, "keystone": 22.0, "skill": 17.0, "start": 20.0}
const MIN_RADIUS := 2.5
const ORB_PIXELS := 96
const BACKDROP := Color(0.012, 0.016, 0.04, 0.84)
const LINK_IDLE := Color(0.62, 0.68, 0.86, 0.16)
const LINK_OWNED := Color(1.0, 0.88, 0.58, 0.95)
const STARS := 260
const STAR_FIELD := 48.0
const SECTOR_LABEL := 38.6
const NEBULA_RADIUS := 21.0
const NEBULA_SIZE := 30.0
const LABEL_ZOOM := 0.72
const PULSE := 2.6

static var _orb: Texture2D
static var _gloss: Texture2D
static var _halo: Texture2D

var grid: SphereGrid
var hero: Hero
var selected: String = ""
var zoom: float = ZOOM_START
var center := Vector2.ZERO
var start_glyphs: Dictionary[String, String] = {}
var _target := Vector2.ZERO
var _following: bool = false
var _owned: Dictionary[String, bool] = {}
var _reachable: Dictionary[String, bool] = {}
var _path: Dictionary[String, bool] = {}
var _links: Array[PackedStringArray] = []
var _stars: PackedVector3Array = []
var _dragging: bool = false
var _drag_travel: float = 0.0
var _clock: float = 0.0
var _labels: Array[Array] = []


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _orb == null:
		_build_textures()


func setup(source: SphereGrid, current: Hero) -> void:
	grid = source
	hero = current
	_links = grid.links()
	var random := RandomNumberGenerator.new()
	random.seed = hash("sphere_grid")
	_stars.clear()
	for i in STARS:
		var at := Vector2.from_angle(random.randf() * TAU) * sqrt(random.randf()) * STAR_FIELD
		_stars.append(Vector3(at.x, at.y, random.randf()))
	refresh()
	var start := grid.start_of(hero.job_id)
	if selected.is_empty() or not grid.nodes.has(selected):
		selected = start
	center = grid.nodes[selected].position if grid.nodes.has(selected) else Vector2.ZERO
	_target = center
	_update_path()


func refresh() -> void:
	_owned.clear()
	for id in grid.owned(hero):
		_owned[id] = true
	_reachable = grid.reachable(hero)
	_update_path()
	queue_redraw()


func select(node_id: String, follow: bool) -> void:
	if node_id == selected or not grid.nodes.has(node_id):
		return
	selected = node_id
	if follow:
		_target = grid.nodes[node_id].position
		_following = true
	_update_path()
	selected_changed.emit(node_id)
	queue_redraw()


func to_screen(at: Vector2) -> Vector2:
	return size * 0.5 + (at - center) * Vector2(1.0, -1.0) * UNIT * zoom


func to_grid(at: Vector2) -> Vector2:
	return center + (at - size * 0.5) / (UNIT * zoom) * Vector2(1.0, -1.0)


func radius_of(node: SphereGrid.GridNode) -> float:
	return maxf(float(RADII.get(node.kind, RADII["minor"])) * zoom, MIN_RADIUS)


func node_at(screen: Vector2) -> String:
	var best := ""
	var best_distance := INF
	for node: SphereGrid.GridNode in grid.nodes.values():
		var distance := to_screen(node.position).distance_to(screen)
		if distance < radius_of(node) + HIT_SLOP and distance < best_distance:
			best = node.id
			best_distance = distance
	return best


func color_of(node: SphereGrid.GridNode) -> Color:
	if node.kind in ["keystone", "skill", "start"]:
		return Color.html(String(grid.sectors.get(node.sector, {}).get("color", "#ffffff")))
	var key := GridLabels.primary(node)
	return GridLabels.color(key) if not key.is_empty() else UiTheme.MUTED


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += delta
	if _following:
		center = center.lerp(_target, 1.0 - exp(-FOLLOW * delta))
		if center.distance_to(_target) < 0.01:
			center = _target
			_following = false
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if grid == null:
		return
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		match button.button_index:
			MOUSE_BUTTON_WHEEL_UP when button.pressed:
				_zoom_at(button.position, ZOOM_STEP)
			MOUSE_BUTTON_WHEEL_DOWN when button.pressed:
				_zoom_at(button.position, 1.0 / ZOOM_STEP)
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				if button.pressed:
					_dragging = true
					_drag_travel = 0.0
					grab_focus()
				else:
					_dragging = false
					if button.button_index == MOUSE_BUTTON_LEFT and _drag_travel < CLICK_SLOP:
						var hit := node_at(button.position)
						if not hit.is_empty():
							select(hit, false)
							allocate_requested.emit(hit)
		accept_event()
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if _dragging:
			_drag_travel += motion.relative.length()
			center -= motion.relative / (UNIT * zoom) * Vector2(1.0, -1.0)
			center = center.limit_length(LIMIT)
			_target = center
			_following = false
		else:
			var hit := node_at(motion.position)
			if not hit.is_empty():
				select(hit, false)
	else:
		for entry: Array in [["ui_left", Vector2.LEFT], ["ui_right", Vector2.RIGHT], ["ui_up", Vector2.DOWN], ["ui_down", Vector2.UP]]:
			if event.is_action_pressed(entry[0], true):
				_step(entry[1])
				accept_event()
				return
		if event.is_action_pressed("ui_accept"):
			allocate_requested.emit(selected)
			accept_event()


func _zoom_at(screen: Vector2, factor: float) -> void:
	var before := to_grid(screen)
	zoom = clampf(zoom * factor, ZOOM_MIN, ZOOM_MAX)
	center += before - to_grid(screen)
	_target = center
	_following = false


func _step(direction: Vector2) -> void:
	var from: SphereGrid.GridNode = grid.nodes[selected]
	var best := ""
	var best_score := INF
	for node: SphereGrid.GridNode in grid.nodes.values():
		if node.id == from.id:
			continue
		var offset := node.position - from.position
		var alignment := offset.normalized().dot(direction)
		if alignment < 0.35:
			continue
		var score := offset.length() / (alignment * alignment)
		if node.id in from.links:
			score *= 0.5
		if score < best_score:
			best_score = score
			best = node.id
	if not best.is_empty():
		Sfx.play_ui("cursor")
		select(best, true)


func _update_path() -> void:
	_path.clear()
	if grid == null or selected.is_empty():
		return
	for id in grid.path_to(hero, selected):
		_path[id] = true


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKDROP)
	if grid == null:
		return
	var scale := UNIT * zoom
	for star in _stars:
		var at := to_screen(Vector2(star.x, star.y) * (0.6 + star.z * 0.4) + center * (0.4 - star.z * 0.4))
		if Rect2(Vector2.ZERO, size).has_point(at):
			draw_circle(at, 0.6 + star.z * 1.2, Color(0.85, 0.9, 1.0, 0.12 + star.z * 0.3))
	for sector: Dictionary in grid.sectors.values():
		var tint := Color.html(String(sector["color"]))
		var middle := Vector2.from_angle(deg_to_rad(float(sector["angle"]))) * NEBULA_RADIUS
		var extent := Vector2.ONE * NEBULA_SIZE * scale
		draw_texture_rect(_halo, Rect2(to_screen(middle) - extent, extent * 2.0), false, Color(tint, 0.1))
	for pair in _links:
		_draw_link(grid.nodes[pair[0]], grid.nodes[pair[1]])
	_labels.clear()
	for node: SphereGrid.GridNode in grid.nodes.values():
		_draw_node(node)
	var label_font := UiTheme.font("body")
	for entry in _labels:
		var spot: Vector2 = entry[0]
		var text: String = entry[1]
		var font_size: int = entry[2]
		var width := label_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var plate := Rect2(spot + Vector2(-width * 0.5 - 8.0, -font_size - 2.0), Vector2(width + 16.0, font_size + 10.0))
		draw_rect(plate, Color(0.0, 0.0, 0.0, 0.62))
		draw_string(label_font, spot + Vector2(-width * 0.5 + 1.5, 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UiTheme.SHADOW)
		draw_string(label_font, spot + Vector2(-width * 0.5, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, entry[3])
	if zoom < LABEL_ZOOM * 1.4:
		var font := UiTheme.font("title")
		for sector: Dictionary in grid.sectors.values():
			var at := to_screen(Vector2.from_angle(deg_to_rad(float(sector["angle"]))) * SECTOR_LABEL)
			var text := String(sector["name"])
			var font_size := 26
			var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			var tint := Color(Color.html(String(sector["color"])).lightened(0.35), 0.85)
			draw_string(font, at + Vector2(-width * 0.5 + 2, 10), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UiTheme.SHADOW)
			draw_string(font, at + Vector2(-width * 0.5, 8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)
	if grid.nodes.has(selected):
		_draw_cursor(grid.nodes[selected])
	draw_rect(Rect2(Vector2.ZERO, size), UiTheme.LINE, false, 1.0)


func _draw_link(a: SphereGrid.GridNode, b: SphereGrid.GridNode) -> void:
	var from := to_screen(a.position)
	var to := to_screen(b.position)
	var view := Rect2(Vector2.ZERO, size).grow(40.0)
	if not view.has_point(from) and not view.has_point(to):
		return
	var a_on := _owned.has(a.id)
	var b_on := _owned.has(b.id)
	if a_on and b_on:
		draw_line(from, to, Color(LINK_OWNED, 0.22), maxf(7.0 * zoom, 3.0), true)
		draw_line(from, to, LINK_OWNED, maxf(2.6 * zoom, 1.4), true)
	elif (_path.has(a.id) or a_on) and (_path.has(b.id) or b_on):
		var glow := 0.55 + 0.25 * sin(_clock * PULSE)
		draw_line(from, to, Color(UiTheme.ACCENT, 0.2 * glow), maxf(7.0 * zoom, 3.0), true)
		draw_line(from, to, Color(UiTheme.ACCENT, glow + 0.2), maxf(2.4 * zoom, 1.4), true)
	else:
		draw_line(from, to, LINK_IDLE, maxf(2.0 * zoom, 1.0), true)


func _draw_node(node: SphereGrid.GridNode) -> void:
	var at := to_screen(node.position)
	var radius := radius_of(node)
	if not Rect2(Vector2.ZERO, size).grow(radius * 3.0).has_point(at):
		return
	var base := color_of(node)
	var owned := _owned.has(node.id)
	var planned := _path.has(node.id)
	var open := _reachable.has(node.id)
	var pulse := 0.5 + 0.5 * sin(_clock * PULSE + node.position.x * 0.3)
	var body := base
	if owned:
		var halo := Vector2.ONE * radius * 2.6
		draw_texture_rect(_halo, Rect2(at - halo, halo * 2.0), false, Color(base, 0.55))
	elif planned:
		body = base.darkened(0.08)
	elif open:
		body = base.darkened(0.22)
	else:
		body = base.darkened(0.42).lerp(Color(0.3, 0.31, 0.36), 0.2)
	var rect := Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
	draw_circle(at, radius + maxf(1.6 * zoom, 1.0), Color(0.0, 0.0, 0.0, 0.7))
	if node.kind == "skill":
		draw_texture_rect(_orb, rect, false, body.darkened(0.55))
		var icon := Rect2(at - Vector2.ONE * radius * 0.72, Vector2.ONE * radius * 1.44)
		draw_texture_rect(SkillIcons.texture(node.skill), icon, false, Color(1, 1, 1, 1.0 if owned else 0.55))
	else:
		draw_texture_rect(_orb, rect, false, body)
		draw_texture_rect(_gloss, rect, false, Color(1, 1, 1, 0.95 if owned else 0.55))
	var ring := maxf(1.5 * zoom, 1.0)
	match node.kind:
		"notable":
			draw_arc(at, radius + 3.0 * zoom, 0.0, TAU, 40, Color(UiTheme.GOLD, 0.95 if owned else 0.5), ring * 1.4, true)
		"keystone":
			draw_arc(at, radius + 3.0 * zoom, 0.0, TAU, 48, Color(UiTheme.GOLD, 0.95 if owned else 0.55), ring * 1.6, true)
			draw_arc(at, radius + 7.0 * zoom, 0.0, TAU, 48, Color(base, 0.8 if owned else 0.35), ring, true)
		"skill", "start":
			draw_arc(at, radius + 2.5 * zoom, 0.0, TAU, 40, Color(base.lightened(0.3), 0.95 if owned else 0.5), ring * 1.4, true)
	if open and not owned:
		draw_arc(at, radius + 1.5 * zoom, 0.0, TAU, 32, Color(1, 1, 1, 0.25 + 0.35 * pulse), ring, true)
	if planned:
		draw_arc(at, radius + 2.0 * zoom, 0.0, TAU, 32, Color(UiTheme.ACCENT, 0.9), ring * 1.3, true)
	var glyph_id := ""
	if node.kind == "start":
		glyph_id = start_glyphs.get(node.id, "level")
	elif node.kind in ["notable", "keystone"]:
		glyph_id = GridLabels.glyph(GridLabels.primary(node))
	if not glyph_id.is_empty() and radius >= 7.0:
		var glyph_rect := Rect2(at - Vector2.ONE * radius * 0.62, Vector2.ONE * radius * 1.24)
		draw_texture_rect(UiTheme.glyph(glyph_id), glyph_rect, false, Color(1, 1, 1, 0.95 if owned else 0.6))
	if zoom >= LABEL_ZOOM and node.kind in ["notable", "keystone", "start"]:
		var font_size := 17 if node.kind == "notable" else 20
		_labels.append([at + Vector2(0.0, radius + 6.0 * zoom + font_size), node.name, font_size, UiTheme.TEXT if owned else UiTheme.MUTED])


func _draw_cursor(node: SphereGrid.GridNode) -> void:
	var at := to_screen(node.position)
	var radius := radius_of(node) + 6.0 + 1.5 * sin(_clock * 5.0)
	var turn := _clock * 0.8
	for i in 4:
		var start := turn + i * TAU / 4.0
		draw_arc(at, radius, start, start + TAU / 8.0, 10, UiTheme.TEXT, 2.0, true)
	var hand := UiTheme.glyph("pointer")
	var side := 34.0
	var bob := sin(_clock * 6.0) * 3.0
	var anchor := at + Vector2(-radius - side * 0.9 + bob, radius * 0.2)
	draw_set_transform(anchor + Vector2.ONE * side * 0.5, -PI * 0.25, Vector2.ONE)
	draw_texture_rect(hand, Rect2(-Vector2.ONE * side * 0.5, Vector2.ONE * side), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _build_textures() -> void:
	var body := Image.create(ORB_PIXELS, ORB_PIXELS, false, Image.FORMAT_RGBA8)
	var gloss := Image.create(ORB_PIXELS, ORB_PIXELS, false, Image.FORMAT_RGBA8)
	var light := Vector3(-0.42, -0.58, 0.7).normalized()
	var half := (light + Vector3(0, 0, 1)).normalized()
	for y in ORB_PIXELS:
		for x in ORB_PIXELS:
			var p := (Vector2(x, y) + Vector2.ONE * 0.5) / ORB_PIXELS * 2.0 - Vector2.ONE
			var d := p.length()
			var alpha := clampf((1.0 - d) * ORB_PIXELS * 0.5, 0.0, 1.0)
			if alpha <= 0.0:
				body.set_pixel(x, y, Color(0, 0, 0, 0))
				gloss.set_pixel(x, y, Color(1, 1, 1, 0))
				continue
			var normal := Vector3(p.x, p.y, sqrt(maxf(1.0 - d * d, 0.0)))
			var diffuse := maxf(normal.dot(light), 0.0)
			var bounce := maxf(normal.dot(Vector3(0.4, 0.7, 0.3).normalized()), 0.0) * 0.25
			var shade := clampf(0.3 + diffuse * 0.72 + bounce, 0.0, 1.0)
			if d > 0.9:
				shade *= lerpf(1.0, 0.55, (d - 0.9) / 0.1)
			body.set_pixel(x, y, Color(shade, shade, shade, alpha))
			var spark := pow(maxf(normal.dot(half), 0.0), 36.0)
			var sheen := clampf(1.0 - Vector2(p.x + 0.3, p.y + 0.42).length() / 0.42, 0.0, 1.0) * 0.35
			gloss.set_pixel(x, y, Color(1, 1, 1, clampf((spark + sheen) * alpha, 0.0, 1.0)))
	body.generate_mipmaps()
	gloss.generate_mipmaps()
	_orb = ImageTexture.create_from_image(body)
	_gloss = ImageTexture.create_from_image(gloss)
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.35, Color(1, 1, 1, 0.45))
	var halo := GradientTexture2D.new()
	halo.gradient = fade
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(0.5, 0.5)
	halo.fill_to = Vector2(1.0, 0.5)
	halo.width = 128
	halo.height = 128
	_halo = halo
