# ADR 0004: Arcade-Fahrphysik mit Raycast-Rädern

- **Status:** Angenommen
- **Datum:** 2026-12-14

## Kontext
Das Fahrgefühl ist der Kern des Spiels: Driften/Rutschen je Untergrund, Handbremse, Sprünge über
Kuppen, gut beherrschbar mit Tastatur (digitale Eingaben 0/1). Godot bietet `VehicleBody3D`, dessen
Reifenmodell aber schwer auf kontrollierbares Driften abzustimmen ist und kaum Untergrund-Unterschiede
kennt.

## Entscheidung
Eigenes Fahrzeug auf Basis **`RigidBody3D` + vier Raycast-Räder** (`scripts/vehicle/car.gd`):
- Je Rad ein Strahl nach unten → **Feder/Dämpfer**-Kraft am Radaufhängungspunkt.
- **Seitenführung**: Kraft gegen die seitliche Gleitgeschwindigkeit des Rades, begrenzt durch
  Reibwert × Radlast (Reibkreis). Überschreitet die Forderung die Grenze, rutscht das Rad → Drift.
- **Untergrund** kommt aus der Kollisionsfläche (Metadatum `surface`: Asphalt, Schotter, Gras, Sand,
  Schnee …) und skaliert Grip, Rollwiderstand und später Staub/Sound.
- **Handbremse** senkt den Hinterachs-Grip stark → kontrolliertes Ausbrechen.
- **Automatik**: Antriebskraft fällt zur Höchstgeschwindigkeit hin ab; „Gänge“ nur für HUD/Sound.
  Bremse bei Stillstand = Rückwärtsgang.
- **Arcade-Hilfen**: geschwindigkeitsabhängiger Lenkeinschlag, Lenk-Glättung für Tastatur,
  Abtrieb, tiefer Schwerpunkt, leichte Lagestabilisierung in der Luft.
- Fahrzeugwerte als `Resource` (`CarStats`), damit sich Fahrzeuge nur in Daten unterscheiden.

## Alternativen
- `VehicleBody3D`: schnell eingerichtet, aber Drift-Tuning und Untergrundwechsel schwierig – verworfen.
- Kinematisches Auto (`CharacterBody3D`): sehr kontrollierbar, aber Sprünge/Kollisionen wirken unnatürlich.

## Konsequenzen
- Volle Kontrolle über das Fahrgefühl; alle Parameter in einer Datei abstimmbar.
- Mehr eigener Code (Federung, Reifen), dafür gut testbar (Headless-Test „fährt los, fällt nicht durch“).
- Physik-Takt 120 Hz nötig (ADR 0002), damit steife Federn stabil bleiben.
