# ADR 0012: Etappenkatalog, Etappenwahl und zweite Umgebung (Wüste)

- **Status:** Angenommen
- **Datum:** 2026-12-14

## Kontext
v1.0 (ADR 0003) verlangt 3–4 Umgebungen mit je 1–2 Etappen. Bisher war „Herbstwald – Etappe 1“ fest
in `race.tscn` eingetragen; das Hauptmenü kannte keine Auswahl.

## Entscheidung
- **`StageCatalog`** (`scripts/track/stage_catalog.gd`): feste Liste wie `CarCatalog` (ADR 0008) mit
  `id`, Szene, Mittellinie, Titel (= `stage_title`, Schlüssel für Bestzeiten/Geister), Umgebung,
  Beschreibung und Menü-Hintergrundfarben. Hilfsfunktionen `length_of` (aus der Kurve, ohne Aufbau) und
  `best_time` (aus `bestzeiten.cfg`).
- **Auswahl** in `settings.cfg` `[auswahl] etappe`; unbekannte id → erste Etappe; „Standard
  wiederherstellen“ lässt sie unverändert. `race.tscn` trägt keine Etappe mehr fest ein: `Race` lädt die
  gewählte, Tests/Autopilot setzen `stage_scene` direkt (`autopilot.tscn -- etappe=<id>`).
- **Hauptmenü:** Etappenwahl-Leiste ◀ Titel ▶ (zyklisch) mit Umgebung, Länge, Nummer, Bestzeit des
  gewählten Autos und Kurzbeschreibung; der Hintergrundverlauf wechselt mit der Umgebung.
- **Wüstenpiste – Etappe 1** (`wueste_01`, 2,2 km): Schotterpiste, Gelände Sand (bremst, staubt stark),
  längere Geraden, fünf Sprungkuppen (2,0–3,0 m auf 15–17 m – flacher wird das 5-m-Geländeraster
  nicht sauber), helleres, wärmeres Licht. Deko per Blender-Skript (`make_props.py`, eigener
  Zufallsstrom, damit die Wald-Objekte gleich bleiben): `kaktus`, `busch_trocken`, `fels_rot`.
- **`StageBuilder`** neu: `shrub_models`/`shrub_count` (Bodendecker **ohne Kollision**, man fährt
  durch) und `rock_radius`. **Randschürze** an der Fahrbahn (1,3 m nach unten): Das Geländeraster liegt
  an Kuppen bis ~0,7 m unter der Fahrbahn; ohne Schürze sähe die Fahrbahn dort von der Seite schwebend aus.

## Alternativen
- Etappen per Ordner-Scan: im Export unzuverlässig (Ressourcen werden umbenannt) → feste Liste.
- Feineres Geländeraster (2,5 m): 4× Dreiecke/Kollision für die ganze Etappe → Schürze ist billiger.

## Konsequenzen
- Neue Etappe = Eintrag in `generate_stage.py` + Szene + Katalogzeile; Aufbau-, Pace-Notes- und
  Autopilot-Prüfungen laufen je Etappe (Tests iterieren den Katalog bzw. nehmen `etappe=`).
- Aufbau-Tests prüfen Mindestzahlen relativ zur Etappe (Wüste bewusst spärlicher bewachsen).
