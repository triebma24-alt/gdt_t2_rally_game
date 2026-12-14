# ADR 0009: Bestzeit-Geist

- **Status:** Angenommen
- **Datum:** 2026-12-14

## Kontext
Der v1.0-Modus „Einzeletappe auf Zeit“ (ADR 0003) lebt vom Vergleich mit der eigenen Bestzeit.
Zwischenzeiten zeigen den Abstand nur an Checkpoints; ein mitfahrender Geist macht ihn auf der
ganzen Strecke sichtbar. Keine KI-Gegner, keine Online-Funktionen.

## Entscheidung
- **Aufzeichnung** (`GhostData`): während des Laufs mit fester Abtastrate **10 Hz** Position + Ausrichtung
  (Quaternion) = 7 Floats je Probe; Zeitbasis ist die reine Fahrzeit (ohne Strafsekunden – nach einem
  Reset springt der Geist einfach mit). Etwa 25 KB für eine 1,5-min-Etappe.
- **Wiedergabe**: lineare Interpolation der Position, `slerp` der Ausrichtung, synchron zur Fahrzeit des
  aktuellen Versuchs.
- **Speicherung** nur bei **neuer Bestzeit**, je Etappe **und** Auto: `user://geister/<Etappe>__<auto-id>.geist`
  (Binärdatei: Kennung „RGST“ + `store_var`-Dictionary mit Version, Intervall, Zeit, Auto, Lackierung,
  `PackedFloat32Array`). Ein Geist wird nur abgespielt, wenn seine Zeit zur Bestzeit in
  `bestzeiten.cfg` passt; beschädigte/veraltete Dateien werden still ignoriert.
- **Darstellung** (`GhostCar`): dasselbe Modell (`Car.build_model`) mit einem einzigen unbeleuchteten,
  halbtransparenten blauen Material (ohne Kontur/Schatten), schwebendes Schild „Bestzeit mm:ss.hh“;
  nahe Spieler oder Kamera stärker ausgeblendet. **Kein Physik-Körper** → keine Kollision.
- **Schalter** „Bestzeit-Geist“ (Standard an) in `settings.cfg` `[geist] anzeigen`, erreichbar im
  Einstellungsmenü (Haupt- und Pausenmenü) und direkt in der Fahrzeugauswahl.

## Alternativen
- Aufzeichnung jedes Physik-Schritts (120 Hz): 12× größer, optisch kein Gewinn.
- Speichern in `bestzeiten.cfg` (Text): Proben-Arrays als Text wären groß und langsam zu laden.
- Geist als zweiter `Car` ohne Kollisionsmaske: würde eigene Physik rechnen und abweichen.

## Konsequenzen
- Bestzeiten aus der Zeit vor dem Geist haben keine Geist-Datei; der Geist entsteht mit der nächsten
  neuen Bestzeit.
- Der Autopilot kann mit `geist=<pfad>` eine Fahrt als Geist speichern; `Race.use_ghost_file()` spielt
  beliebige Geist-Dateien für Sichtprüfungen ab.
