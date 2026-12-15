class_name Settings
extends RefCounted
## Dauerhafte lokale Einstellungen (ADR 0007/0008) in `user://settings.cfg`:
## Tastenbelegung je Aktion (zwei Plätze, physische Keycodes), Sichtbarkeit der Bedienungshilfe
## und die zuletzt gewählte Fahrzeug-/Lackierungsauswahl.

const DEFAULT_PATH := "user://settings.cfg"

## Speicherort (Tests setzen einen eigenen Pfad).
static var path := DEFAULT_PATH
## Bedienungshilfe (Seitenleiste) im Rennen anzeigen.
static var show_help := true
## Lautstärken 0..1 (ADR 0011): gesamt, Motor, Effekte (Reifen, Anprall, Signale).
const DEFAULT_VOLUME := 0.8
static var volume_master := DEFAULT_VOLUME
static var volume_engine := DEFAULT_VOLUME
static var volume_effects := DEFAULT_VOLUME
## Zuletzt gewähltes Fahrzeug (CarStats.id) und Lackierung (Index in CarStats.liveries).
static var selected_car := ""
## Zuletzt gewählte Etappe (StageCatalog-id, ADR 0012).
static var selected_stage := ""
## Bestzeit-Geist im Rennen anzeigen (ADR 0009).
static var ghost_enabled := true
## Pace Notes im HUD anzeigen (ADR 0010).
static var show_pace_notes := true
## Handy-Beifahrer im lokalen Netz (ADR 0014) – standardmäßig aus.
static var codriver_enabled := false
static var selected_livery := 0

static var _loaded := false


## Beim ersten Aufruf laden und anwenden (InputSetup.ensure ruft das auf).
static func load_once() -> void:
	if not _loaded:
		load_settings()


## Lädt die Datei und wendet sie an. Fehlt sie, gelten die Standardwerte.
static func load_settings() -> void:
	_loaded = true
	show_help = true
	ghost_enabled = true
	show_pace_notes = true
	codriver_enabled = false
	_reset_volumes()
	selected_car = ""
	selected_livery = 0
	selected_stage = ""
	InputSetup.apply_defaults()
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		_validate_selection()
		AudioSetup.apply()
		return
	volume_master = _volume(cfg.get_value("audio", "gesamt", DEFAULT_VOLUME))
	volume_engine = _volume(cfg.get_value("audio", "motor", DEFAULT_VOLUME))
	volume_effects = _volume(cfg.get_value("audio", "effekte", DEFAULT_VOLUME))
	AudioSetup.apply()
	show_help = bool(cfg.get_value("hud", "seitenleiste", true))
	ghost_enabled = bool(cfg.get_value("geist", "anzeigen", true))
	show_pace_notes = bool(cfg.get_value("hud", "pacenotes", true))
	codriver_enabled = cfg.get_value("beifahrer", "aktiv", false) == true
	selected_car = str(cfg.get_value("auswahl", "auto", ""))
	var liv = cfg.get_value("auswahl", "lackierung", 0)
	selected_livery = liv if liv is int else 0
	selected_stage = str(cfg.get_value("auswahl", "etappe", ""))
	_validate_selection()
	for action in InputSetup.DEFAULTS:
		var keys = cfg.get_value("tasten", action, null)
		if keys is Array and keys.size() == InputSetup.SLOTS and keys.any(func(k): return k is int and k != KEY_NONE):
			InputSetup.set_keys(action, keys)
	_resolve_duplicates()


static func _volume(v: Variant) -> float:
	return clampf(float(v), 0.0, 1.0) if (v is float or v is int) else DEFAULT_VOLUME


static func _reset_volumes() -> void:
	volume_master = DEFAULT_VOLUME
	volume_engine = DEFAULT_VOLUME
	volume_effects = DEFAULT_VOLUME


## Lautstärke setzen („gesamt“, „motor“, „effekte“), sofort anwenden und speichern.
static func set_volume(kind: String, v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	match kind:
		"gesamt":
			volume_master = v
		"motor":
			volume_engine = v
		"effekte":
			volume_effects = v
	AudioSetup.apply()
	save_settings()


static func get_volume(kind: String) -> float:
	match kind:
		"gesamt":
			return volume_master
		"motor":
			return volume_engine
		"effekte":
			return volume_effects
	return 0.0


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "gesamt", volume_master)
	cfg.set_value("audio", "motor", volume_engine)
	cfg.set_value("audio", "effekte", volume_effects)
	cfg.set_value("hud", "seitenleiste", show_help)
	cfg.set_value("hud", "pacenotes", show_pace_notes)
	cfg.set_value("beifahrer", "aktiv", codriver_enabled)
	cfg.set_value("geist", "anzeigen", ghost_enabled)
	cfg.set_value("auswahl", "auto", selected_car)
	cfg.set_value("auswahl", "lackierung", selected_livery)
	cfg.set_value("auswahl", "etappe", selected_stage)
	for action in InputSetup.DEFAULTS:
		cfg.set_value("tasten", action, InputSetup.get_keys(action))
	var err := cfg.save(path)
	if err != OK:
		push_warning("Einstellungen konnten nicht gespeichert werden: %s" % error_string(err))


## Fahrzeug + Lackierung wählen (ungültige Werte werden korrigiert) und speichern.
static func select_car(car_id: String, livery: int) -> void:
	selected_car = car_id
	selected_livery = livery
	_validate_selection()
	save_settings()


## Gewähltes Fahrzeug (nie null, solange der Katalog Autos enthält).
static func selected_stats() -> CarStats:
	_validate_selection()
	return CarCatalog.by_id(selected_car)


## Unbekanntes Auto -> erstes Auto des Katalogs; Lackierung in den gültigen Bereich.
## Etappe wählen (unbekannte id -> erste Etappe) und speichern.
static func select_stage(stage_id: String) -> void:
	selected_stage = stage_id
	_validate_selection()
	save_settings()


static func selected_stage_info() -> Dictionary:
	load_once()
	_validate_selection()
	return StageCatalog.by_id(selected_stage)


static func _validate_selection() -> void:
	if StageCatalog.index_of(selected_stage) < 0:
		selected_stage = StageCatalog.default_id()
	var stats := CarCatalog.by_id(selected_car)
	if stats == null:
		selected_car = CarCatalog.default_id()
		stats = CarCatalog.by_id(selected_car)
		selected_livery = 0
	var n := stats.liveries.size()
	selected_livery = clampi(selected_livery, 0, maxi(n - 1, 0))


## Standardbelegung + eingeblendete Hilfe wiederherstellen (und speichern).
## Die Fahrzeugauswahl bleibt erhalten (gehört nicht zur Steuerung).
static func reset_defaults() -> void:
	InputSetup.apply_defaults()
	_reset_volumes()
	AudioSetup.apply()
	show_help = true
	ghost_enabled = true
	show_pace_notes = true
	codriver_enabled = false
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
