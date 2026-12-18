class_name ChargeAura
extends Node3D

const REACH := Vector2(3.0, 13.0)
const ENERGY := Vector2(0.9, 2.6)
const MOTES := 36
const MOTE_RADIUS := 1.25
const MOTE_PULL := -3.6
const MOTE_TRAIL := 0.14
const LIGHT_ENERGY := Vector2(0.3, 1.1)
const LIGHT_RANGE := 3.2
const PULSE_TIME := 0.22
const FADE_TIME := 0.18
const CORE_MIX := 0.3
const CHEST := 0.75
const LIGHT_HEIGHT := 0.25

var actor: Actor
var serial: int = 0
var _strength: float = 0.0
var _boost: float = 0.0
var _hue := Color.WHITE
var _core := Color.WHITE
var _motes: GPUParticles3D
var _light: OmniLight3D
var _stopping: bool = false


static func on(target: Actor) -> ChargeAura:
	for child in target.get_children():
		var existing := child as ChargeAura
		if existing != null and not existing._stopping:
			return existing
	var aura := ChargeAura.new()
	aura.actor = target
	target.add_child(aura)
	return aura


static func end(target: Actor) -> void:
	for child in target.get_children():
		var existing := child as ChargeAura
		if existing != null:
			existing.stop()


static func flash(target: Actor, color: Color, duration: float) -> void:
	var aura := on(target)
	aura.show_level(color, 0.35)
	var ticket := aura.serial
	aura.get_tree().create_timer(duration).timeout.connect(func() -> void:
		if is_instance_valid(aura) and aura.serial == ticket:
			aura.stop())


func show_level(color: Color, strength: float) -> void:
	serial += 1
	var peak := maxf(color.r, maxf(color.g, color.b))
	_hue = Color(color.r / peak, color.g / peak, color.b / peak)
	_core = _hue.lerp(Color.WHITE, CORE_MIX)
	_strength = clampf(strength, 0.0, 1.0)
	if _motes == null:
		_make()
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(color, 0.0), Color(color * 0.8, 0.7), Color(color, 1.0)])
	ramp.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	((_motes.process_material as ParticleProcessMaterial).color_ramp as GradientTexture1D).gradient = ramp
	_motes.amount_ratio = lerpf(0.25, 1.0, _strength)
	_light.light_color = _hue
	_apply()


func pulse() -> void:
	_boost = 1.0
	var at := focus()
	Fx.burst(_world(), at, {"amount": 14, "lifetime": 0.32, "speed_min": 3.0, "speed_max": 6.5, "gravity": 2.0, "damping": 5.0,
		"size": 0.035, "trail": 0.08, "ramp": [Color(_core * 2.4, 1.0), Color(_hue * 2.0, 0.8), Color(_hue, 0.0)]})


func stop() -> void:
	if _stopping:
		return
	_stopping = true
	actor.sprite.set_aura(_hue, _core, 0.0, 0.0)
	if _motes != null:
		_motes.emitting = false
	var tween := create_tween()
	if _light != null:
		tween.tween_property(_light, "light_energy", 0.0, FADE_TIME)
	tween.tween_interval(MOTE_TRAIL + 0.4)
	tween.tween_callback(queue_free)


func focus() -> Vector3:
	var box := actor.sprite.weapon_box()
	if box.size.x > 0.0:
		return actor.sprite.to_world(box.get_center())
	return actor.global_position + Vector3.UP * CHEST


func _make() -> void:
	_motes = Fx.burst(_world(), focus(), {"one_shot": false, "amount": MOTES, "lifetime": absf(MOTE_RADIUS / MOTE_PULL),
		"sphere": MOTE_RADIUS, "speed_min": 0.0, "speed_max": 0.0, "radial": MOTE_PULL, "gravity": 0.0, "damping": 0.0,
		"size": 0.04, "trail": MOTE_TRAIL, "ramp": [Color(1, 1, 1, 0), Color(1, 1, 1, 1)]})
	_light = OmniLight3D.new()
	_light.omni_range = LIGHT_RANGE
	_light.shadow_enabled = false
	add_child(_light)
	tree_exiting.connect(func() -> void:
		if is_instance_valid(_motes):
			_motes.queue_free())


func _process(delta: float) -> void:
	if _stopping:
		return
	_boost = maxf(_boost - delta / PULSE_TIME, 0.0)
	_apply()
	_motes.global_position = focus()
	_light.global_position = actor.global_position + Vector3.UP * LIGHT_HEIGHT


func _apply() -> void:
	var energy := lerpf(ENERGY.x, ENERGY.y, _strength) * (1.0 + _boost * 1.5)
	actor.sprite.set_aura(_hue, _core, energy, lerpf(REACH.x, REACH.y, _strength) + _boost * 3.0)
	_light.light_energy = lerpf(LIGHT_ENERGY.x, LIGHT_ENERGY.y, _strength) * (1.0 + _boost)


func _world() -> Node3D:
	return actor.get_parent() as Node3D
