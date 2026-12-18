class_name LootIcon
extends Control

const DIRECTION := 1
const PADDING := 0.1
const BADGE := 0.34

static var _crops: Dictionary[String, Rect2] = {}
static var _halo: GradientTexture2D

var _tint: Color


func _init(item: Item, tier: LootTable.Tier, side: float = 72.0) -> void:
	size = Vector2.ONE * side
	custom_minimum_size = size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint = Color.html(tier.color)
	var path := "loot/%s" % item.base
	var preview := SpritePreview.new()
	preview.anim = "ground"
	preview.direction = DIRECTION
	preview.crop = crop_for(path)
	preview.position = Vector2.ONE * side * PADDING
	preview.size = size - Vector2.ONE * side * PADDING * 2.0
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(preview)
	preview.show_sprite(path, HeroLook.weapon_palette(item.base))
	if not item.element.is_empty():
		var badge := UiTheme.icon(UiTheme.glyph(item.element), side * BADGE, Fx.color_for(item.element).clamp())
		badge.position = size - Vector2.ONE * side * (BADGE + 0.04)
		add_child(badge)


func _draw() -> void:
	if _halo == null:
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 1))
		fade.set_color(1, Color(1, 1, 1, 0))
		_halo = GradientTexture2D.new()
		_halo.gradient = fade
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(0.5, 0.5)
		_halo.fill_to = Vector2(1.0, 0.5)
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, Color(0.03, 0.03, 0.05, 0.88))
	draw_texture_rect(_halo, rect.grow(-2.0), false, Color(_tint, 0.42))
	draw_rect(rect, Color(_tint, 0.95), false, 2.0)
	draw_rect(rect.grow(-4.0), Color(1, 1, 1, 0.08), false, 1.0)


static func crop_for(path: String) -> Rect2:
	if _crops.has(path):
		return _crops[path]
	var layout := SpriteLibrary.layout(path)
	var frame := Vector2i(int(layout["frame"][0]), int(layout["frame"][1]))
	var info: Dictionary = layout["anims"]["ground"]
	var image := SpriteLibrary.sheet(path).get_image()
	if image.is_compressed():
		image.decompress()
	var region := image.get_region(Rect2i(Vector2i(0, (int(info["row"]) + DIRECTION) * frame.y), frame))
	var used := Rect2(region.get_used_rect())
	var side := maxf(used.size.x, used.size.y) * (1.0 + PADDING)
	var square := Rect2(used.get_center() - Vector2.ONE * side * 0.5, Vector2.ONE * side)
	var density := float(layout.get("pixels_per_meter", PixelSprite.PIXELS_PER_METER)) / PixelSprite.PIXELS_PER_METER
	_crops[path] = Rect2(square.position / density, square.size / density)
	return _crops[path]
