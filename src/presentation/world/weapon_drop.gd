## Arme lâchée par un ennemi vaincu : elle jaillit en tournoyant, retombe en sonnant sur le
## sol, scintille, et le héros l'empoigne en passant dessus (elle se voit aussitôt dans ses
## gestes : la planche de l'arme remplace l'ancienne).
class_name WeaponDrop
extends Node3D

signal picked(weapon_id: String)

const PICK_RADIUS := 0.85
const FLIGHT := 0.55
const HOP := 1.1
## Directions de la planche "loot" où l'arme se lit (en 2 et 6 elle est vue dans l'axe).
const READABLE := [0, 1, 3, 4, 5, 7]

var weapon_id: String
var _sprite: PixelSprite
var _from: Vector3
var _to: Vector3
var _age: float = 0.0
var _landed: bool = false
var _glint_left: float = 0.6
var _taken: bool = false


static func spawn(parent: Node3D, from: Vector3, to: Vector3, id: String, camera_pitch: float) -> WeaponDrop:
	var drop := WeaponDrop.new()
	drop.weapon_id = id
	drop.name = "Arme_%s" % id
	parent.add_child(drop)
	drop._from = from
	drop._to = to
	drop.global_position = from
	var path := "loot/%s" % id
	drop._sprite = PixelSprite.new()
	drop.add_child(drop._sprite)
	drop._sprite.setup(SpriteLibrary.sheet(path), SpriteLibrary.layout(path), HeroLook.weapon_palette(id), camera_pitch)
	drop._sprite.play("ground")
	return drop


func _physics_process(delta: float) -> void:
	_age += delta
	if not _landed:
		var t := clampf(_age / FLIGHT, 0.0, 1.0)
		var at := _from.lerp(_to, t)
		at.y += sin(t * PI) * HOP
		global_position = at
		# L'arme tournoie en l'air : une direction de planche après l'autre.
		_sprite.set_direction(int(_age / 0.055) % 8)
		if t >= 1.0:
			_land()
		return
	_glint_left -= delta
	if _glint_left <= 0.0:
		_glint_left = 1.7 + randf() * 0.6
		Fx.card(self, global_position + Vector3(randf_range(-0.25, 0.25), 0.18, randf_range(-0.1, 0.1)), "star", randi() % 8, 0.32,
			Color(1.4, 1.3, 1.0, 0.9), 0.45, {"from": 0.1, "grow": 1.0, "expand": 0.35, "spin": 2.0})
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


func _take(player: Player) -> void:
	_taken = true
	if player.pick_up_weapon(weapon_id):
		Sfx.play_ui("equip")
		Fx.card(player, player.global_position + Vector3.UP * 0.9, "star", 0, 0.9, Color(1.5, 1.35, 0.95, 0.9), 0.35, {"from": 0.2, "grow": 1.0})
	picked.emit(weapon_id)
	queue_free()
