## Touches par défaut, déclarées en code pour rester lisibles et rebindables.
## Les touches sont physiques : ZQSD sur AZERTY, WASD sur QWERTY.
## Tout se joue aussi au clavier seul : J frappe (maintenu, charge), K esquive,
## L arme l'Élan, U I O P lancent les compétences. Espace est gardé pour le saut.
class_name InputSetup
extends RefCounted

const BINDINGS := {
	"move_up": {"keys": [KEY_W, KEY_UP], "axis": [JOY_AXIS_LEFT_Y, -1.0], "buttons": [JOY_BUTTON_DPAD_UP]},
	"move_down": {"keys": [KEY_S, KEY_DOWN], "axis": [JOY_AXIS_LEFT_Y, 1.0], "buttons": [JOY_BUTTON_DPAD_DOWN]},
	"move_left": {"keys": [KEY_A, KEY_LEFT], "axis": [JOY_AXIS_LEFT_X, -1.0], "buttons": [JOY_BUTTON_DPAD_LEFT]},
	"move_right": {"keys": [KEY_D, KEY_RIGHT], "axis": [JOY_AXIS_LEFT_X, 1.0], "buttons": [JOY_BUTTON_DPAD_RIGHT]},
	# Appui bref : enchaînement ; appui long : le coup chargé de la classe.
	"attack": {"keys": [KEY_J], "mouse": [MOUSE_BUTTON_LEFT], "buttons": [JOY_BUTTON_X]},
	"skill_1": {"keys": [KEY_1, KEY_U], "buttons": [JOY_BUTTON_LEFT_SHOULDER]},
	"skill_2": {"keys": [KEY_2, KEY_I], "buttons": [JOY_BUTTON_RIGHT_SHOULDER]},
	"skill_3": {"keys": [KEY_3, KEY_O], "axis": [JOY_AXIS_TRIGGER_LEFT, 1.0]},
	"skill_4": {"keys": [KEY_4, KEY_P], "buttons": [JOY_BUTTON_Y]},
	"boost": {"keys": [KEY_R, KEY_L], "axis": [JOY_AXIS_TRIGGER_RIGHT, 1.0]},
	# Le geste de mobilité de la classe : roulade, clignement, bond, garde.
	"dodge": {"keys": [KEY_K], "mouse": [MOUSE_BUTTON_RIGHT], "buttons": [JOY_BUTTON_B]},
	"sprint": {"keys": [KEY_SHIFT], "buttons": [JOY_BUTTON_LEFT_STICK]},
	"interact": {"keys": [KEY_E, KEY_ENTER], "buttons": [JOY_BUTTON_A]},
	"menu": {"keys": [KEY_ESCAPE, KEY_TAB], "buttons": [JOY_BUTTON_START]},
}


static func install() -> void:
	for action: String in BINDINGS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.25)
		var spec: Dictionary = BINDINGS[action]
		for key: int in spec.get("keys", []):
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
		for button: int in spec.get("mouse", []):
			var event := InputEventMouseButton.new()
			event.button_index = button
			InputMap.action_add_event(action, event)
		for button: int in spec.get("buttons", []):
			var event := InputEventJoypadButton.new()
			event.button_index = button
			InputMap.action_add_event(action, event)
		if spec.has("axis"):
			var event := InputEventJoypadMotion.new()
			event.axis = spec["axis"][0]
			event.axis_value = spec["axis"][1]
			InputMap.action_add_event(action, event)
