# ADR 0003: Spielkonzept und Umfang v1.0

- **Status:** Angenommen
- **Datum:** 2026-12-14

## Kontext
Nach dem Setup (Sitzung 1) wurden die Rückfragen zum Spielkonzept vom User beantwortet (Sitzung 2).
Der Umfang muss für ein Einzelprojekt realistisch bleiben und dennoch ein vollständiges Spiel ergeben.

## Entscheidung
- **Name:** Arbeitstitel „Rallye Spiel“ (in `project.godot` → `config/name`).
- **Modus v1.0:** nur Einzeletappe auf Zeit mit lokalem **Bestzeit-Geist**. Keine KI-Gegner.
- **Umfang v1.0:** 3–4 Umgebungen (Wald/Herbst, Wüste/Schotter, Schnee, Tal) mit je 1–2 Etappen
  à ca. 1,5–3 Minuten; Start mit 1–2 testbaren Etappen.
- **Streckenform:** Punkt-zu-Punkt (Start → Ziel) mit Zwischenzeiten an Checkpoints.
- **Neben der Strecke:** offenes Gelände mit Zäunen und Bäumen; **Reset-Taste** (`R`) setzt das Auto
  auf die Strecke zurück, **+3 s Zeitstrafe**.
- **Fahrzeuge:** 3–4 spürbar unterschiedliche Autos (leichter Kompakter mit Frontantrieb,
  Allrad-Turbo, schwerer Geländewagen …) mit je 2–3 Lackierungen; Prototyp mit 2 Fahrzeugen.
- **Getriebe:** Automatik + Handbremse. **Schaden:** keiner (höchstens optisch: Staub/Dellen).
- **Steuerung:** Fahren per Tastatur (WASD/Pfeile, Leertaste = Handbremse); Maus für Menüs und
  Umsehen in der Cockpit-Ansicht.
- **Kameras:** 3rd-Person-Verfolger und First-Person-Cockpit/Motorhaube, umschaltbar mit `C`.
- **Pace Notes (P1):** nur als Symbole/Text im HUD, ohne Stimme.
- **Sprache:** nur Deutsch. **Plattform:** Windows.
- **Weggelassen:** Replay-Kamera (Zurückspulen/Pause/freie Kamera), Streckeneditor, Split-Screen, Online.
- **Priorität 2 (ganz zum Schluss):** lokaler Handy-Co-Driver im selben Netzwerk.

## Alternativen
- Meisterschaftsmodus mit Punktewertung: mehr Menü- und Speicherlogik ohne neues Fahrgefühl – später möglich.
- Rundkurse: untypisch für Rallye, außerdem erschwert der Geist-Vergleich nichts – verworfen.
- Mechanischer Schaden: erhöht Frust beim Tastaturfahren, hoher Aufwand – verworfen.

## Konsequenzen
- Das Spiel ist ohne KI-Fahrlogik umsetzbar; Fokus liegt auf Fahrgefühl, Strecken und Look.
- Der Geist erfordert eine kompakte Aufzeichnung (Position/Rotation mit fester Abtastrate) pro Etappe/Auto.
- Etappen müssen aus Kurvendaten erzeugt werden (ADR 0005), damit Karte/Pace Notes ableitbar sind.
