class_name InputSetup
extends RefCounted
## Tastenbelegung (ADR 0003/0007): Standardbelegung, Anzeige-Namen und Anwenden auf die InputMap.
## Die Aktionen werden zur Laufzeit angelegt (nicht in project.godot) – so gibt es keinen Konflikt mit
## dem geöffneten Editor, und gespeicherte Belegungen aus `Settings` lassen sich einfach anwenden.

## Belegbare Aktionen in Menü-Reihenfolge: [Aktion, Anzeigename]. Je Aktion zwei Tasten-Plätze.
const REBINDABLE := [
	["gas", "Gas"],
	["bremse", "Bremse / Rückwärts"],
	["links", "Lenken links"],
	["rechts", "Lenken rechts"],
	["handbremse", "Handbremse"],
	["kamera", "Kamera wechseln"],
	["zuruecksetzen", "Zurücksetzen (+3 s)"],
	["hilfe", "Bedienungshilfe ein/aus"],
	["neustart", "Neustart (im Ziel)"],
]
const SLOTS := 2

## Standardbelegung (physische Tasten, d. h. unabhängig vom Tastaturlayout an derselben Stelle).
const DEFAULTS := {
	"gas": [KEY_W, KEY_UP],
	"bremse": [KEY_S, KEY_DOWN],
	"links": [KEY_A, KEY_LEFT],
	"rechts": [KEY_D, KEY_RIGHT],
	"handbremse": [KEY_SPACE, KEY_NONE],
	"kamera": [KEY_C, KEY_NONE],
	"zuruecksetzen": [KEY_R, KEY_NONE],
	"hilfe": [KEY_H, KEY_F1],
	"neustart": [KEY_ENTER, KEY_KP_ENTER],
}
## Fest belegt (nicht umbelegbar, damit man nie aus dem Menü ausgesperrt wird).
const FIXED := {
	"pause": [KEY_ESCAPE],
}

const _NAMES := {
	KEY_SPACE: "Leertaste", KEY_ESCAPE: "Esc", KEY_ENTER: "Enter", KEY_KP_ENTER: "Num-Enter",
	KEY_UP: "↑", KEY_DOWN: "↓", KEY_LEFT: "←", KEY_RIGHT: "→", KEY_SHIFT: "Umschalt",
	KEY_CTRL: "Strg", KEY_ALT: "Alt", KEY_TAB: "Tab", KEY_BACKSPACE: "Rücktaste",
	KEY_CAPSLOCK: "Feststell", KEY_DELETE: "Entf", KEY_INSERT: "Einfg", KEY_HOME: "Pos1",
	KEY_END: "Ende", KEY_PAGEUP: "Bild↑", KEY_PAGEDOWN: "Bild↓",
}


## Legt alle Aktionen an (Standardbelegung) und wendet danach die gespeicherten Einstellungen an.
static func ensure() -> void:
	for action in FIXED:
		_set_events(action, FIXED[action])
	for action in DEFAULTS:
		if not InputMap.has_action(action):
			_set_events(action, DEFAULTS[action])
	Settings.load_once()


static func apply_defaults() -> void:
	for action in DEFAULTS:
		_set_events(action, DEFAULTS[action])


## Tasten (physische Keycodes) einer Aktion; Länge = SLOTS, leere Plätze = KEY_NONE.
static func get_keys(action: String) -> Array:
	var out: Array = []
	if InputMap.has_action(action):
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey:
				out.append((ev as InputEventKey).physical_keycode)
	if not action in DEFAULTS:
		return out
	while out.size() < SLOTS:
		out.append(KEY_NONE)
	return out.slice(0, SLOTS)


static func set_keys(action: String, keys: Array) -> void:
	_set_events(action, keys)


static func _set_events(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	InputMap.action_erase_events(action)
	for key in keys:
		if key == KEY_NONE:
			continue
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		InputMap.action_add_event(action, ev)


## Anzeigename einer physischen Taste im aktuellen Tastaturlayout (z. B. deutsches Z/Y).
static func key_name(physical: int) -> String:
	if physical == KEY_NONE:
		return "–"
	if _NAMES.has(physical):
		return _NAMES[physical]
	var logical := physical
	if DisplayServer.get_name() != "headless":  # Headless kennt kein Tastaturlayout
		logical = DisplayServer.keyboard_get_keycode_from_physical(physical)
	if _NAMES.has(logical):
		return _NAMES[logical]
	var s := OS.get_keycode_string(logical if logical != KEY_NONE else physical)
	return s if not s.is_empty() else "?"


## Belegte Tasten einer Aktion als Text, z. B. "W / ↑".
static func keys_text(action: String) -> String:
	var parts: PackedStringArray = []
	for k in get_keys(action):
		if k != KEY_NONE:
			parts.append(key_name(k))
	return " / ".join(parts) if not parts.is_empty() else "–"


static func display_name(action: String) -> String:
	for entry in REBINDABLE:
		if entry[0] == action:
			return entry[1]
	return action
