# ADR 0010: Pace Notes im HUD

- **Status:** Angenommen
- **Datum:** 2026-12-14

## Kontext
ADR 0003 sieht Pace Notes nur als HUD-Symbole/Text vor (keine Sprachausgabe). Strecken entstehen aus
einer `Path3D`-Mittellinie (ADR 0005) und können sich ändern – handgepflegte Aufschriebe würden veralten.

## Entscheidung
- **Automatisch aus der Mittellinie** (`PaceNotes.generate(curve, von, bis)`), beim Rennstart berechnet:
  - Abtastung alle 2 m; Kurskrümmung (Richtungsänderung je Meter) über ±10 m geglättet.
  - **Kurve** = zusammenhängender Abschnitt mit Radius < 220 m und Gesamtwinkel ≥ 15°; Ansage am
    Kurveneingang. **Stufe** nach kleinstem Radius (Rallye-Konvention 6 = schnell … 1 = sehr eng):
    < 18 m Haarnadel (bei ≥ 140°), < 30 → 1, < 45 → 2, < 65 → 3, < 95 → 4, < 150 → 5, sonst 6.
    Zusatz **„lang“** ab 110 m Länge oder 110° Winkel.
  - **Kuppe/Senke** aus der zweiten Ableitung der Höhe (±8 m), Schwelle 0,005/m (≈ 4,5 m/s²
    Vertikalbeschleunigung bei 108 km/h); Ansage am Scheitel; die schwächere Gegen-Krümmung an den
    Flanken wird unterdrückt.
- **Anzeige** (`Hud` + `PaceIcon`): schlichtes Panel oben mittig – gezeichnetes Symbol (Pfeil, dessen
  Biegung mit der Stufe zunimmt; Buckel/Mulde), Text („Rechts 4“, „Haarnadel links“, „Kuppe“) und
  Entfernung („in 120 m“, „jetzt“), daneben klein die Note **danach**. Sichtbar ab 260 m vor der Note;
  eine Kurve bleibt bis zu ihrer Mitte stehen. Stufe ≤ 2 und Haarnadeln in Warnfarbe (orange).
- **Schalter** „Pace Notes“ (Standard an) in `settings.cfg` `[hud] pacenotes`, im Einstellungsmenü.

## Alternativen
- Handgeschriebene Notes je Etappe (Datei): genauer für Sonderfälle („nicht schneiden“), aber
  Pflegeaufwand bei jeder Streckenänderung. Später als optionale Ergänzung möglich.
- Symbole als Bilddateien: gezeichnete Symbole skalieren frei und brauchen keine Assets.

## Konsequenzen
- Die Notes zeigen die **fahrbare** Geometrie. Mit der ursprünglichen Mittellinie (Stützpunkt alle ~24 m)
  waren die geplanten Kuppen stark abgeflacht (eine sogar zur Senke gekippt); seit dem Nachtrag zu
  ADR 0005 (Stützpunkte alle 4 m) werden alle drei geplanten Kuppen von `wald_01` an ihrer Stelle
  angesagt, ohne Flanken-Senken. Die Erkennung selbst blieb unverändert.
- Schwellen sind Konstanten in `pace_notes.gd`; Tests prüfen sie an synthetischen Kurven und an `wald_01`.
