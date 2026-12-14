class_name InputSetup
extends RefCounted
## Tastenbelegung (ADR 0003). Wird zur Laufzeit angelegt, falls in project.godot nicht vorhanden –
## so funktionieren auch Headless-Tests und es gibt keinen Konflikt mit dem geöffneten Editor.

const ACTIONS := {
	"gas": [KEY_W, KEY_UP],
	"bremse": [KEY_S, KEY_DOWN],
	"links": [KEY_A, KEY_LEFT],
	"rechts": [KEY_D, KEY_RIGHT],
	"handbremse": [KEY_SPACE],
	"kamera": [KEY_C],
	"zuruecksetzen": [KEY_R],
	"neustart": [KEY_ENTER, KEY_KP_ENTER],
	"pause": [KEY_ESCAPE],
}


static func ensure() -> void:
	for action in ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.2)
		for key in ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
