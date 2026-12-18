class_name Cursors
extends RefCounted

const FOLDER := "res://assets/ui/cursors/"

static var _spots: Dictionary = {}
static var _current: String = ""


static func use(id: String) -> void:
	if id == _current or DisplayServer.get_name() == "headless":
		return
	if _spots.is_empty():
		_spots = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "cursors.json"))
	var texture: Texture2D = load(FOLDER + id + ".png")
	var spot: Array = _spots[id]["hotspot"]
	var hotspot := Vector2(spot[0], spot[1])
	for shape in [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND]:
		Input.set_custom_mouse_cursor(texture, shape, hotspot)
	_current = id
