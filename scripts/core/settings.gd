class_name Settings
extends RefCounted
## Dauerhafte lokale Einstellungen (ADR 0007) in `user://settings.cfg`:
## Tastenbelegung je Aktion (zwei Plätze, physische Keycodes) und Sichtbarkeit der Bedienungshilfe.

const DEFAULT_PATH := "user://settings.cfg"

## Speicherort (Tests setzen einen eigenen Pfad).
static var path := DEFAULT_PATH
## Bedienungshilfe (Seitenleiste) im Rennen anzeigen.
static var show_help := true

static var _loaded := false


## Beim ersten Aufruf laden und anwenden (InputSetup.ensure ruft das auf).
static func load_once() -> void:
	if not _loaded:
		load_settings()


## Lädt die Datei und wendet sie an. Fehlt sie, gelten die Standardwerte.
static func load_settings() -> void:
	_loaded = true
	show_help = true
	InputSetup.apply_defaults()
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	show_help = bool(cfg.get_value("hud", "seitenleiste", true))
	for action in InputSetup.DEFAULTS:
		var keys = cfg.get_value("tasten", action, null)
		if keys is Array and keys.size() == InputSetup.SLOTS and keys.any(func(k): return k is int and k != KEY_NONE):
			InputSetup.set_keys(action, keys)
	_resolve_duplicates()


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("hud", "seitenleiste", show_help)
	for action in InputSetup.DEFAULTS:
		cfg.set_value("tasten", action, InputSetup.get_keys(action))
	var err := cfg.save(path)
	if err != OK:
		push_warning("Einstellungen konnten nicht gespeichert werden: %s" % error_string(err))


## Standardbelegung + eingeblendete Hilfe wiederherstellen (und speichern).
static func reset_defaults() -> void:
	InputSetup.apply_defaults()
	show_help = true
	save_settings()


## Aktion, die `key` bereits nutzt (außer `except_action`/`except_slot`), sonst "".
static func find_conflict(key: int, except_action := "", except_slot := -1) -> String:
	if key == KEY_NONE:
		return ""
	for action in InputSetup.FIXED:
		if key in InputSetup.FIXED[action]:
			return action
	for action in InputSetup.DEFAULTS:
		var keys := InputSetup.get_keys(action)
		for slot in keys.size():
			if keys[slot] == key and not (action == except_action and slot == except_slot):
				return action
	return ""


## Belegt einen Platz neu. Ist die Taste schon vergeben, werden die Belegungen getauscht
## (die andere Aktion erhält die bisherige Taste dieses Platzes). Fest belegte Tasten (Esc)
## werden abgelehnt. Rückgabe: {ok: bool, message: String} für die Anzeige im Menü.
static func assign_key(action: String, slot: int, key: int) -> Dictionary:
	if key == KEY_NONE or not action in InputSetup.DEFAULTS or slot < 0 or slot >= InputSetup.SLOTS:
		return {"ok": false, "message": "Ungültige Taste."}
	var fixed := ""
	for a in InputSetup.FIXED:
		if key in InputSetup.FIXED[a]:
			fixed = a
	if fixed != "":
		return {"ok": false, "message": "%s ist fest für „Pause“ reserviert." % InputSetup.key_name(key)}
	var keys := InputSetup.get_keys(action)
	var old: int = keys[slot]
	var msg := "%s: %s" % [InputSetup.display_name(action), InputSetup.key_name(key)]
	var other := find_conflict(key, action, slot)
	if other == action:
		# Gleiche Aktion, anderer Platz -> Plätze tauschen
		var other_slot := keys.find(key)
		keys[other_slot] = old
	elif other != "":
		var okeys := InputSetup.get_keys(other)
		okeys[okeys.find(key)] = old
		if okeys.count(KEY_NONE) == okeys.size():
			return {"ok": false, "message": "%s ist die einzige Taste für „%s“ – dort zuerst eine andere Taste belegen." % [
				InputSetup.key_name(key), InputSetup.display_name(other)]}
		InputSetup.set_keys(other, okeys)
		msg = "%s war „%s“ zugewiesen – getauscht (%s erhält %s)." % [
			InputSetup.key_name(key), InputSetup.display_name(other),
			InputSetup.display_name(other), InputSetup.key_name(old)]
	keys[slot] = key
	InputSetup.set_keys(action, keys)
	return {"ok": true, "message": msg}


## Platz leeren (mindestens eine Taste je Aktion bleibt erhalten).
static func clear_key(action: String, slot: int) -> Dictionary:
	var keys := InputSetup.get_keys(action)
	var remaining := 0
	for k in keys:
		if k != KEY_NONE:
			remaining += 1
	if keys[slot] == KEY_NONE:
		return {"ok": true, "message": ""}
	if remaining <= 1:
		return {"ok": false, "message": "„%s“ braucht mindestens eine Taste." % InputSetup.display_name(action)}
	keys[slot] = KEY_NONE
	InputSetup.set_keys(action, keys)
	return {"ok": true, "message": "%s: Platz %d geleert." % [InputSetup.display_name(action), slot + 1]}


## Falls eine (z. B. von Hand bearbeitete) Datei doppelte Tasten enthält: spätere Vorkommen leeren.
static func _resolve_duplicates() -> void:
	var seen := {}
	for key in InputSetup.FIXED["pause"]:
		seen[key] = true
	for action in InputSetup.DEFAULTS:
		var keys := InputSetup.get_keys(action)
		var changed := false
		for slot in keys.size():
			var k: int = keys[slot]
			if k == KEY_NONE:
				continue
			if seen.has(k):
				keys[slot] = KEY_NONE
				changed = true
			else:
				seen[k] = true
		if changed:
			if keys.count(KEY_NONE) == keys.size():
				keys = InputSetup.DEFAULTS[action].duplicate()
			InputSetup.set_keys(action, keys)
