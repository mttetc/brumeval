class_name LootDrop
extends Node3D

signal picked(item: Item, equipped: bool)

const PICK_RADIUS := 0.85
const FLIGHT := 0.55
const HOP := 1.1
const READABLE := [0, 1, 3, 4, 5, 7]
const BEAM_SIZE := Vector2(0.7, 26.0)
const BEAM_GROW := 0.7
const GLOW_SIZE := 2.8
const BEAM_STRENGTH := 1.8
const GLOW_STRENGTH := 1.3
const LIGHT_ENERGY := 1.6
const LIGHT_RANGE := 3.4
const LABEL_RANGE := 7.0
const LABEL_HEIGHT := 1.0
const AURA_AMOUNT := 28
const AURA_LIFETIME := 0.85
const AURA_SIZE := 0.34
const AURA_BOX := Vector3(0.36, 0.04, 0.14)
const AURA_RAMPS := {"fire": [Color(1.6, 1.45, 1.0, 0.0), Color(1.9, 0.85, 0.25, 1.0), Color(1.1, 0.25, 0.06, 0.75), Color(0.4, 0.05, 0.02, 0.0)]}
const MOTES := 22
const MOTE_LIFETIME := 1.6
const MOTE_SIZE := 0.07
const MOTE_RING := 0.2
const ELEMENT_CARDS := {"fire": "flame", "ice": "star", "lightning": "bolt", "wind": "streak", "light": "star", "dark": "flame"}
const BEAM := preload("res://src/presentation/world/loot_beam.gdshader")
const GLOW := preload("res://src/presentation/world/loot_glow.gdshader")

var item: Item
var tier: LootTable.Tier
var _sprite: PixelSprite
var _from: Vector3
var _to: Vector3
var _age: float = 0.0
var _landed: bool = false
var _glint_left: float = 0.6
var _taken: bool = false
var _label: Label3D


static func spawn(parent: Node3D, from: Vector3, to: Vector3, dropped: Item, camera_pitch: float) -> LootDrop:
	var drop := LootDrop.new()
	drop.item = dropped
	drop.tier = App.heroes.tier_of(dropped)
	drop.name = "Butin_%s" % dropped.uid
	parent.add_child(drop)
	drop._from = from
	drop._to = to
	drop.global_position = from
	var path := "loot/%s" % dropped.base
	drop._sprite = PixelSprite.new()
	drop.add_child(drop._sprite)
	drop._sprite.setup(SpriteLibrary.sheet(path), SpriteLibrary.layout(path), HeroLook.weapon_palette(dropped.base), camera_pitch)
	drop._sprite.play("ground")
	return drop


func tint() -> Color:
	return Color.html(tier.color)


func _physics_process(delta: float) -> void:
	_age += delta
	if not _landed:
		var t := clampf(_age / FLIGHT, 0.0, 1.0)
		var at := _from.lerp(_to, t)
		at.y += sin(t * PI) * HOP
		global_position = at
		_sprite.set_direction(int(_age / 0.055) % 8)
		if t >= 1.0:
			_land()
		return
	_glint_left -= delta
	if _glint_left <= 0.0:
		_glint_left = 1.7 + randf() * 0.6
		var glint := tint().lightened(0.4) * 1.4
		Fx.card(self, global_position + Vector3(randf_range(-0.25, 0.25), 0.18, randf_range(-0.1, 0.1)), "star", randi() % 8, 0.32,
			Color(glint, 0.9), 0.45, {"from": 0.1, "grow": 1.0, "expand": 0.35, "spin": 2.0})
	if _label != null:
		_label.visible = tier.beam > 0.0 or _player_distance() < LABEL_RANGE
	if _taken:
		return
	for node in get_tree().get_nodes_in_group("player"):
		var player := node as Player
		if player == null or player.dead:
			continue
		var offset := player.global_position - global_position
		if Vector2(offset.x, offset.z).length() < PICK_RADIUS and absf(offset.y) < 1.2:
			_take(player)
			return


func _land() -> void:
	_landed = true
	add_to_group("loot")
	global_position = _to
	_sprite.set_direction(READABLE[randi() % READABLE.size()])
	Sfx.play_at("loot_drop", global_position)
	Fx.dust(get_parent() as Node3D, global_position, 4)
	_make_label()
	if not item.element.is_empty():
		_make_aura()
	if tier.beam > 0.0:
		_make_beam()
		Sfx.play_at("loot_rare", global_position)


func _make_label() -> void:
	_label = Label3D.new()
	_label.text = item.name
	_label.font = Fx.font()
	_label.font_size = 38
	_label.outline_size = 10
	_label.outline_modulate = Color(0.03, 0.02, 0.05, 0.9)
	_label.modulate = tint().lightened(0.2)
	_label.pixel_size = 0.0055
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.render_priority = 10
	_label.outline_render_priority = 9
	_label.position = Vector3.UP * LABEL_HEIGHT
	add_child(_label)


func _make_beam() -> void:
	var beam := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = BEAM_SIZE
	quad.center_offset = Vector3(0.0, BEAM_SIZE.y * 0.5, 0.0)
	beam.mesh = quad
	var beam_material := ShaderMaterial.new()
	beam_material.shader = BEAM
	beam_material.set_shader_parameter("tint", tint())
	beam_material.set_shader_parameter("rise", 0.0)
	beam_material.set_shader_parameter("strength", BEAM_STRENGTH * tier.beam)
	beam.material_override = beam_material
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	var glow := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * GLOW_SIZE
	glow.mesh = plane
	var glow_material := ShaderMaterial.new()
	glow_material.shader = GLOW
	glow_material.set_shader_parameter("tint", tint())
	glow_material.set_shader_parameter("strength", GLOW_STRENGTH * tier.beam)
	glow.material_override = glow_material
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.position = Vector3.UP * 0.04
	add_child(glow)
	var light := OmniLight3D.new()
	light.light_color = tint()
	light.light_energy = LIGHT_ENERGY * tier.beam
	light.omni_range = LIGHT_RANGE
	light.shadow_enabled = false
	light.position = Vector3.UP * 0.7
	add_child(light)
	var glow_tint := tint() * 2.2
	Fx.burst(self, global_position + Vector3.UP * 0.1, {"one_shot": false, "amount": int(MOTES * tier.beam), "lifetime": MOTE_LIFETIME,
		"direction": Vector3.UP, "spread": 3.0, "speed_min": 3.5, "speed_max": 8.0, "gravity": 0.0, "damping": 0.0, "ring": MOTE_RING,
		"size": MOTE_SIZE, "scale_min": 0.5, "scale_max": 1.3,
		"ramp": [Color(glow_tint, 0.0), Color(glow_tint, 1.0), Color(glow_tint * 0.7, 0.6), Color(glow_tint * 0.4, 0.0)]})
	var tween := beam.create_tween()
	tween.tween_method(func(v: float) -> void: beam_material.set_shader_parameter("rise", v), 0.0, 1.0, BEAM_GROW) \
		.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


func _make_aura() -> void:
	var color := Fx.color_for(item.element)
	var sheet := String(ELEMENT_CARDS.get(item.element, "star"))
	var cells := int(Fx.SHEETS[sheet][0]) * int(Fx.SHEETS[sheet][1])
	Fx.burst(self, global_position + Vector3.UP * 0.08, {"one_shot": false, "amount": AURA_AMOUNT, "lifetime": AURA_LIFETIME,
		"speed_min": 0.2, "speed_max": 0.8, "gravity": -1.4, "spread": 22.0, "damping": 0.6, "box": AURA_BOX,
		"sheet": sheet, "frames": [0, cells - 1], "size": AURA_SIZE, "shrink": true,
		"ramp": AURA_RAMPS.get(item.element, [Color(color, 0.0), Color(color, 0.95), Color(color * 0.6, 0.55), Color(color * 0.3, 0.0)])})


func _player_distance() -> float:
	var nearest := INF
	for node in get_tree().get_nodes_in_group("player"):
		nearest = minf(nearest, (node as Node3D).global_position.distance_to(global_position))
	return nearest


func _take(player: Player) -> void:
	_taken = true
	var equipped := player.pick_up(item)
	Sfx.play_ui("equip" if equipped else "coins")
	Fx.card(player, player.global_position + Vector3.UP * 0.9, "star", 0, 0.9, Color(tint().lightened(0.3) * 1.5, 0.9), 0.35, {"from": 0.2, "grow": 1.0})
	picked.emit(item, equipped)
	queue_free()
