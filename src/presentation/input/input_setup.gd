class_name InputSetup
extends RefCounted

const SOURCE := "res://content/controls.json"
const MOUSE := {"Left": MOUSE_BUTTON_LEFT, "Right": MOUSE_BUTTON_RIGHT, "Middle": MOUSE_BUTTON_MIDDLE}
const MOUSE_GLYPHS := {"Left": "mouse_left", "Right": "mouse_right"}
const PAD_BUTTONS := {
	"A": JOY_BUTTON_A, "B": JOY_BUTTON_B, "X": JOY_BUTTON_X, "Y": JOY_BUTTON_Y,
	"LB": JOY_BUTTON_LEFT_SHOULDER, "RB": JOY_BUTTON_RIGHT_SHOULDER,
	"LS": JOY_BUTTON_LEFT_STICK, "RS": JOY_BUTTON_RIGHT_STICK,
	"Start": JOY_BUTTON_START, "Back": JOY_BUTTON_BACK,
	"DpadUp": JOY_BUTTON_DPAD_UP, "DpadDown": JOY_BUTTON_DPAD_DOWN,
	"DpadLeft": JOY_BUTTON_DPAD_LEFT, "DpadRight": JOY_BUTTON_DPAD_RIGHT,
}
const PAD_AXES := {
	"LT": [JOY_AXIS_TRIGGER_LEFT, 1.0], "RT": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
	"LeftStickUp": [JOY_AXIS_LEFT_Y, -1.0], "LeftStickDown": [JOY_AXIS_LEFT_Y, 1.0],
	"LeftStickLeft": [JOY_AXIS_LEFT_X, -1.0], "LeftStickRight": [JOY_AXIS_LEFT_X, 1.0],
}

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	return _data


static func actions() -> Dictionary:
	return data()["actions"]


static func hotbar() -> Array[String]:
	var slots: Array[String] = []
	slots.assign(data()["hotbar"])
	return slots


static func dock() -> Array:
	return data().get("dock", [])


static func help() -> Array:
	return data().get("help", [])


static func display(key: String) -> String:
	return String(data().get("names", {}).get(key, key))


static func bindings(action: String) -> Dictionary:
	var spec: Dictionary = actions().get(action, {})
	var keyboard: Array[String] = []
	for button: String in spec.get("mouse", []):
		keyboard.append(String(MOUSE_GLYPHS.get(button, button)))
	for key: String in spec.get("keys", []):
		keyboard.append(key)
	var pad: Array[String] = []
	pad.assign(spec.get("pad", []))
	return {"keyboard": keyboard, "pad": pad}


static func labels(action: String) -> Dictionary:
	var spec: Dictionary = actions().get(action, {})
	var keys: Array = spec.get("keys", [])
	var mouse: Array = spec.get("mouse", [])
	var pad: Array = spec.get("pad", [])
	var keyboard := String(MOUSE_GLYPHS.get(mouse[0], mouse[0])) if not mouse.is_empty() else (String(keys[0]) if not keys.is_empty() else "")
	return {
		"keyboard": keyboard,
		"keys": String(keys[-1]) if not keys.is_empty() else keyboard,
		"pad": String(pad[0]) if not pad.is_empty() else "",
	}


static func install() -> void:
	var deadzone := float(data().get("deadzone", 0.25))
	var table := actions()
	for action: String in table:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, deadzone)
		var spec: Dictionary = table[action]
		for name: String in spec.get("keys", []):
			var event := InputEventKey.new()
			event.physical_keycode = OS.find_keycode_from_string(name)
			InputMap.action_add_event(action, event)
		for name: String in spec.get("mouse", []):
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE[name]
			InputMap.action_add_event(action, event)
		for name: String in spec.get("pad", []):
			InputMap.action_add_event(action, _pad_event(name))


static func _pad_event(name: String) -> InputEvent:
	if PAD_AXES.has(name):
		var motion := InputEventJoypadMotion.new()
		motion.axis = PAD_AXES[name][0]
		motion.axis_value = PAD_AXES[name][1]
		return motion
	var button := InputEventJoypadButton.new()
	button.button_index = PAD_BUTTONS[name]
	return button
