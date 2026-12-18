## Chasseur : la Concentration, le tir bandé et le saut arrière.
## Signature : bander l'arc (clic droit maintenu) ; lâcher pendant le
## scintillement donne un tir parfait.
## Cachées : Tir lointain, Embuscade, Point faible, et la flèche aérienne.
class_name HunterKit
extends ClassKit

const DRAW_TIME := 0.7
## En deçà, l'appui est un tir vif : ni jauge, ni bruit de corde.
const QUICK_TIME := 0.2
const PERFECT_WINDOW := 0.2
const LEAP_DISTANCE := 3.5
const LEAP_TIME := 0.36
const LEAP_COOLDOWN := 0.6
const FAR_SHOT := 8.0
const FAR_POWER := 1.25
const AMBUSH_POWER := 2.0
const AERIAL_POWER := 1.3
const GAUGE_COLOR := Color(1.4, 1.35, 1.2)
const PERFECT_COLOR := Color(2.4, 1.9, 0.6)
const LATE_COLOR := Color(1.8, 0.5, 0.4)

var drawing: bool = false
var draw: float = 0.0
var airborne: bool = false
var _gauge: MeshInstance3D
var _gauge_material: ShaderMaterial
var _signalled: bool = false


func ranged() -> bool:
	return true


func holding() -> bool:
	return drawing


func charges() -> bool:
	return true


func charge_on_press() -> bool:
	return true


func move_factor() -> float:
	return 0.4


func detach() -> void:
	_drop_gauge()


# --- Tir bandé ---------------------------------------------------------------

func heavy_input(pressed: bool, _held: bool, released: bool) -> void:
	if pressed and not (not drawing and player.can_act()):
		# Héros occupé (tir en cours) : l'appui reste en file comme un tir vif.
		player.queue_action("attack")
		return
	if released and drawing and draw < QUICK_TIME:
		# Appui bref : tir vif de l'enchaînement, pas une flèche à demi bandée.
		release_all()
		player.queue_action("attack")
		return
	if pressed and not drawing and player.can_act():
		player.runner.cancel()
		drawing = true
		draw = 0.0
		_signalled = false
		player.sprite.hold(player.anim_for("shoot"), 1)
	elif released and drawing:
		_loose()


func release_all() -> void:
	if drawing:
		drawing = false
		_drop_gauge()
		player.sprite.position.x = 0.0


func tick(delta: float) -> void:
	super(delta)
	if not drawing:
		return
	draw += delta
	player.sprite.hold(player.anim_for("shoot"), 1)
	if _gauge == null:
		if draw < QUICK_TIME:
			return
		_make_gauge()
		Sfx.play_at("draw", player.global_position, -3.0)
	var progress := clampf(draw / DRAW_TIME, 0.0, 1.0)
	var perfect := draw >= DRAW_TIME and draw <= DRAW_TIME + PERFECT_WINDOW
	var late := draw > DRAW_TIME + PERFECT_WINDOW
	_gauge.global_position = player.global_position + Vector3.UP * 0.06
	_gauge.scale = Vector3.ONE * lerpf(1.5, 0.55, progress)
	var color := PERFECT_COLOR if perfect else (LATE_COLOR if late else GAUGE_COLOR)
	_gauge_material.set_shader_parameter("color", color.clamp())
	_gauge_material.set_shader_parameter("intensity", maxf(color.r, color.b) * (1.6 if perfect else 1.0))
	if perfect and not _signalled:
		_signalled = true
		var bow := player.global_position + Vector3.UP * 0.8 + player.aim_direction() * 0.35
		Fx.star(world(), bow, PERFECT_COLOR, 1.1, 0.2)
		Fx.light(world(), bow, Color(1.0, 0.85, 0.5), 2.5, 3.0, 0.2)
		Sfx.play_at("perfect", player.global_position, -2.0)
	player.sprite.position.x = randf_range(-0.015, 0.015) if late else 0.0
	player.sprite.set_emission(0.35 if perfect else 0.0)


func _loose() -> void:
	drawing = false
	_drop_gauge()
	player.sprite.position.x = 0.0
	player.sprite.set_emission(0.0)
	var spec: AttackSpec
	if draw < DRAW_TIME:
		var progress := draw / DRAW_TIME
		spec = player.heavy.empowered(lerpf(0.4, 0.9, progress), 0, {"projectile": "arrow", "speed": lerpf(18.0, 28.0, progress), "shake": 0.1})
	elif draw <= DRAW_TIME + PERFECT_WINDOW:
		spec = player.heavy.empowered(1.25, 1, {"pierce": true, "projectile": "arrow_big", "trail": "#fff6cf", "shake": 0.4, "perfect": true})
		spec.always_crit = true
		player.gain("perfect")
		tag(player, "PARFAIT", Fx.CRIT, 1.9)
	else:
		spec = player.heavy.empowered(0.8, 0, {"projectile": "arrow_big"})
	player.perform("heavy", spec, player.spend_boost())


func _make_gauge() -> void:
	_drop_gauge()
	_gauge = MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE * 2.0
	_gauge.mesh = mesh
	_gauge_material = ShaderMaterial.new()
	_gauge_material.shader = Fx.RING_SHADER
	_gauge_material.set_shader_parameter("color", GAUGE_COLOR.clamp())
	_gauge_material.set_shader_parameter("intensity", 1.4)
	_gauge_material.set_shader_parameter("thickness", 0.16)
	_gauge.material_override = _gauge_material
	_gauge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world().add_child(_gauge)
	_gauge.global_position = player.global_position + Vector3.UP * 0.06


func _drop_gauge() -> void:
	if is_instance_valid(_gauge):
		_gauge.queue_free()
	_gauge = null


# --- Saut arrière ------------------------------------------------------------

func mobility_input(pressed: bool, _held: bool, _released: bool) -> void:
	if not pressed or mobility_cooldown > 0.0 or player.dashing():
		return
	if player.runner.phase == AttackRunner.Phase.WINDUP:
		return
	release_all()
	var aim := player.aim_direction()
	player.face(aim)
	player.dash(-aim, LEAP_DISTANCE / LEAP_TIME * 1.35, LEAP_TIME,
		{"invulnerable": 0.18, "hop": 0.55, "actions": true, "keep_facing": true, "anim": "dash"})
	airborne = true
	start_mobility_cooldown(LEAP_TIME + LEAP_COOLDOWN)
	Fx.dust(world(), player.global_position, 6)
	Sfx.play_at("dodge", player.global_position)


func dash_ended() -> void:
	airborne = false
	Fx.dust(world(), player.global_position, 5)


# --- Mécaniques cachées ------------------------------------------------------

func transform(_action: String, spec: AttackSpec) -> AttackSpec:
	if airborne and spec.presentation.has("projectile"):
		return spec.empowered(AERIAL_POWER, 0, {"aerial": true})
	return spec


func outgoing(target: Actor, spec: AttackSpec, mods: HitModifiers) -> Array[String]:
	var tags: Array[String] = []
	if target == player:
		return tags
	if spec.presentation.get("aerial", false):
		tags.append("AÉRIEN")
	var flat := target.global_position - player.global_position
	flat.y = 0.0
	if flat.length() > FAR_SHOT:
		mods.power *= FAR_POWER
		tags.append("TIR LOINTAIN")
	var enemy := target as Enemy
	if enemy == null:
		return tags
	if not enemy.engaged:
		mods.force_crit = true
		mods.power *= AMBUSH_POWER
		tags.append("EMBUSCADE")
	if enemy.winding_up() and enemy.is_behind(player.global_position):
		mods.extra_shield_hits += 1
		tags.append("POINT FAIBLE")
	return tags


func indicators() -> Dictionary:
	if not drawing:
		return {"draw": 0.0}
	var phase := 0 if draw < DRAW_TIME else (1 if draw <= DRAW_TIME + PERFECT_WINDOW else 2)
	return {"draw": clampf(draw / DRAW_TIME, 0.0, 1.0), "phase": phase}
