class_name LootFeed
extends Control

const ENTRY := Vector2(540, 88)
const ICON := 70.0
const GAP := 8.0
const STAY := 4.5
const SLIDE := 0.28
const LEAVE := 0.6
const SHIFT := 60.0
const MAX_ENTRIES := 4

var _entries: Array[Control] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(ENTRY.x, (ENTRY.y + GAP) * MAX_ENTRIES)


func push(item: Item, tier: LootTable.Tier, equipped: bool) -> void:
	var tint := Color.html(tier.color)
	var entry := Control.new()
	entry.size = ENTRY
	entry.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var band := UiBand.new(UiBand.Fade.LEFT, Color(0, 0, 0, 0.74), 0.5)
	band.size = ENTRY
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	entry.add_child(band)
	var edge := ColorRect.new()
	edge.color = tint
	edge.position = Vector2(ENTRY.x - 4.0, 6.0)
	edge.size = Vector2(4.0, ENTRY.y - 12.0)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	entry.add_child(edge)
	var icon := LootIcon.new(item, tier, ICON)
	icon.position = Vector2(ENTRY.x - ICON - 20.0, (ENTRY.y - ICON) * 0.5)
	entry.add_child(icon)
	var text_width := ENTRY.x - ICON - 44.0
	var name := UiTheme.label(item.name, 27, tint.lightened(0.15))
	name.position = Vector2(0, 10)
	name.size = Vector2(text_width, 36)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	entry.add_child(name)
	var state := "Équipée" if equipped else "Ajoutée au sac"
	var detail := UiTheme.label("%s  ·  Niv. %d  ·  %s" % [tier.name, item.level, state], 19, UiTheme.MUTED)
	detail.position = Vector2(0, 48)
	detail.size = Vector2(text_width, 28)
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	entry.add_child(detail)
	add_child(entry)
	_entries.push_front(entry)
	while _entries.size() > MAX_ENTRIES:
		_entries.pop_back().queue_free()
	_restack()
	entry.modulate.a = 0.0
	entry.position.x = SHIFT
	var tween := entry.create_tween()
	tween.tween_property(entry, "modulate:a", 1.0, SLIDE)
	tween.parallel().tween_property(entry, "position:x", 0.0, SLIDE).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_interval(STAY)
	tween.tween_property(entry, "modulate:a", 0.0, LEAVE)
	tween.tween_callback(func() -> void:
		_entries.erase(entry)
		entry.queue_free()
		_restack()
	)


func _restack() -> void:
	for i in _entries.size():
		var target := i * (ENTRY.y + GAP)
		if _entries[i].position.y != target:
			_entries[i].create_tween().tween_property(_entries[i], "position:y", target, 0.2)
