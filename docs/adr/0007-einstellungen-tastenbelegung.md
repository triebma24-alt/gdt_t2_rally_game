# ADR 0007: Einstellungen und frei belegbare Tasten

- **Status:** Angenommen
- **Datum:** 2026-12-14

## Kontext
Gefahren wird per Tastatur. Spieler sollen alle Fahr- und Kameratasten selbst belegen können, im
Rennen eine Tastenübersicht sehen (die Umbelegungen sofort zeigt) und diese ausblenden können.
Die Einstellungen müssen einen Neustart überdauern und aus Haupt- und Pausenmenü erreichbar sein.
Der Editor hält `project.godot` geöffnet; eine Eingabezuordnung dort wäre nur umständlich zu ändern.

## Entscheidung
- **Aktionen zur Laufzeit** (`InputSetup`): Standardbelegung im Code (je Aktion zwei Plätze, physische
  Keycodes → gleiche Tastenposition auf jedem Layout), Anzeige-Namen über das aktuelle Tastaturlayout
  (`keyboard_get_keycode_from_physical`) mit deutschen Namen für Sondertasten.
- **Speicherung** (`Settings`, statische Klasse ohne Autoload): `user://settings.cfg` (ConfigFile),
  Abschnitte `[tasten]` (Aktion = [Taste1, Taste2]) und `[hud]` (`seitenleiste`). Jede Änderung im
  Menü wird sofort gespeichert. Ungültige/leere/doppelte Einträge werden beim Laden bereinigt.
- **Konflikte:** Wird eine schon vergebene Taste gewählt, werden die Belegungen **getauscht** und das
  Menü meldet den Tausch. Abgelehnt werden: `Esc` (fest für Pause, damit man nie ausgesperrt ist),
  das Wegnehmen der einzigen Taste einer Aktion, Ereignisse ohne Tastencode.
- **Bedienungshilfe:** Seitenleiste im HUD rechts mittig (zwischen Fortschrittsbalken und Tacho),
  Tasten live aus der InputMap; ein-/ausblendbar per `H`/`F1` und Schalter im Menü (Standard: an).
- **Menüs:** neues Hauptmenü als Startszene; ein gemeinsames `SettingsMenu` für Haupt- und Pausenmenü;
  gemeinsamer Look über `UiStyle`.

## Alternativen
- Eingabezuordnung in `project.godot`: Standard-Weg in Godot, aber Laufzeit-Umbelegung muss ohnehin
  per Code geschehen, und Schreiben gegen den offenen Editor ist fehleranfällig.
- Doppelbelegung ablehnen statt tauschen: sicherer, aber umständlich (erst die andere Aktion ändern).
- Autoload `Einstellungen`: würde `project.godot` ändern; statische Klasse reicht.

## Konsequenzen
- Tests setzen `Settings.path` auf eine eigene Datei und berühren die Spieler-Einstellungen nie.
- Weitere Einstellungen (Lautstärke, Grafik) kommen als neue Abschnitte in dieselbe Datei.
