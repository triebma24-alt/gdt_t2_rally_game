# ADR 0008: Fahrzeug- und Lackierungsauswahl

- **Status:** Angenommen
- **Datum:** 2026-12-14

## Kontext
Bisher war der Kompaktwagen fest in `scenes/race.tscn` eingetragen. Spieler sollen vor dem Start
Fahrzeug und Lackierung wählen, die Unterschiede der Autos erkennen und ihre Wahl beim nächsten Start
wiederfinden. Weitere Autos (Geländewagen …) sollen ohne Menü-Umbau hinzukommen können.

## Entscheidung
- **Katalog** `CarCatalog`: feste Liste der `CarStats`-Pfade (kein Ordner-Scan, da Ressourcen im Export
  umbenannt werden). `CarStats` erhält `id` (Speicher-Kennung), `description` und Bewertungen 1–5
  (Tempo, Beschleunigung, Handling, Drift); Antrieb/Höchstgeschwindigkeit/Gewicht kommen aus den
  Physikwerten. Neues Auto = neue `.tres` + Eintrag im Katalog.
- **Speicherung** in derselben Datei wie die Steuerung (`user://settings.cfg`, Abschnitt `[auswahl]`:
  `auto`, `lackierung`), gespeichert bei jeder Änderung. Ungültige Werte → erstes Auto bzw. gültiger
  Lackierungsindex. „Standard wiederherstellen“ im Steuerungsmenü lässt die Fahrzeugwahl unberührt.
- **Menü** `CarSelectMenu` zwischen Hauptmenü und Rennen („Etappe starten“ → Auswahl → „Etappe
  starten“): links drehende 3D-Vorschau in eigenem `SubViewport`, rechts Daten + Lackierungsfelder
  (Lack oben, Akzent als Streifen, Auswahl als orangefarbener Rahmen).
- **Rennen** nimmt ohne explizit gesetztes `car_stats` die gespeicherte Auswahl; `Car.build_model()`
  baut Modell + Toon + Lackierung für Rennen und Vorschau gleichermaßen.
- Bestzeiten bleiben je Etappe **und** Auto getrennt.

## Alternativen
- Eigener Speicherstand für die Auswahl: zusätzliche Datei ohne Mehrwert.
- Bewertungen automatisch aus Physikwerten berechnen: genauer, aber für Spieler schwer lesbar und
  bei Feintuning sprunghaft – Bewertungen bleiben bewusst Gestaltungsdaten.

## Konsequenzen
- `race.tscn` enthält kein Auto mehr; Tests setzen `car_stats` direkt oder nutzen die Test-Einstellungsdatei.
- Die 3D-Vorschau braucht eine eigene Welt (`own_world_3d`), damit sie unabhängig vom Rennen läuft.
