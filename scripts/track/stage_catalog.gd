class_name StageCatalog
extends RefCounted
## Liste der wählbaren Etappen (ADR 0012). Neue Etappe: Abschnittsliste in `generate_stage.py`,
## Szene `scenes/stages/<id>.tscn` (StageBuilder + Mittellinie) und hier eintragen.
## Titel muss mit `stage_title` der Szene übereinstimmen (Schlüssel für Bestzeiten/Geister).

const STAGES := [
	{"id": "wald_01", "scene": "res://scenes/stages/wald_01.tscn", "curve": "res://data/stages/wald_01_kurve.tres",
		"title": "Herbstwald – Etappe 1", "environment": "Wald/Herbst",
		"description": "Schotter durch Tannen und Herbstlaub, enge Kehren und drei Kuppen.",
		"menu_colors": [Color(0.16, 0.20, 0.30), Color(0.55, 0.36, 0.26), Color(0.80, 0.46, 0.18)]},
	{"id": "wueste_01", "scene": "res://scenes/stages/wueste_01.tscn", "curve": "res://data/stages/wueste_01_kurve.tres",
		"title": "Wüstenpiste – Etappe 1", "environment": "Wüste/Schotter",
		"description": "Schnelle Schotterpiste mit langen Geraden und fünf Sprungkuppen – neben der Piste bremst tiefer Sand.",
		"menu_colors": [Color(0.18, 0.36, 0.62), Color(0.78, 0.58, 0.40), Color(0.86, 0.56, 0.26)]},
	{"id": "schnee_01", "scene": "res://scenes/stages/schnee_01.tscn", "curve": "res://data/stages/schnee_01_kurve.tres",
		"title": "Schnee – Etappe 1", "environment": "Schnee",
		"description": "Verschneiter Bergwald mit zwei Haarnadeln – wenig Halt, und neben der Piste bremst Tiefschnee.",
		"menu_colors": [Color(0.20, 0.32, 0.55), Color(0.62, 0.70, 0.82), Color(0.88, 0.92, 0.98)]},
	{"id": "tal_01", "scene": "res://scenes/stages/tal_01.tscn", "curve": "res://data/stages/tal_01_kurve.tres",
		"title": "Tal – Etappe 1", "environment": "Tal",
		"description": "Fließende Kurvenfolgen über Schotter zwischen Wiesen, Laubbäumen und Weidezäunen.",
		"menu_colors": [Color(0.18, 0.38, 0.62), Color(0.40, 0.58, 0.36), Color(0.56, 0.70, 0.30)]},
]

static var _lengths := {}


static func all() -> Array:
	return STAGES


static func by_id(id: String) -> Dictionary:
	for s in STAGES:
		if s.id == id:
			return s
	return {}


static func index_of(id: String) -> int:
	for i in STAGES.size():
		if STAGES[i].id == id:
			return i
	return -1


static func default_id() -> String:
	return STAGES[0].id


## Streckenlänge (m) aus der Mittellinie, ohne die Szene zu bauen.
static func length_of(id: String) -> float:
	if not _lengths.has(id):
		var s := by_id(id)
		var c: Curve3D = load(s.curve) if not s.is_empty() else null
		_lengths[id] = c.get_baked_length() if c else 0.0
	return _lengths[id]


## Gespeicherte Bestzeit (s) für Etappe + Fahrzeug aus `bestzeiten.cfg` (0 = keine).
static func best_time(id: String, stats: CarStats, best_path := "user://bestzeiten.cfg") -> float:
	var s := by_id(id)
	if s.is_empty() or stats == null:
		return 0.0
	var cfg := ConfigFile.new()
	if cfg.load(best_path) != OK:
		return 0.0
	return float(cfg.get_value("%s|%s" % [s.title, stats.display_name], "zeit", 0.0))
