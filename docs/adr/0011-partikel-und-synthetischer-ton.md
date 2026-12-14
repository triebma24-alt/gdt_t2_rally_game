# ADR 0011: Untergrund-Partikel und synthetischer Ton

- **Status:** Angenommen
- **Datum:** 2026-12-14

## Kontext
ADR 0006 sieht synthetische Klänge vor (CC0-Dateien nur nach Freigabe). Fahrgefühl braucht hörbare
Drehzahl/Last, Rutschgeräusche und sichtbaren Staub je Untergrund – ohne dass Partikel die Sicht nehmen.

## Entscheidung
- **Fahrzeug-Ereignisse** (`Car`): `wheel_states()` (Aufstandspunkt, Untergrund, Rutschen, Bodenkontakt je Rad),
  Signal `landed(stärke)` nach ≥ 0,18 s Flug (Stärke aus Sinkgeschwindigkeit), Signal `impact(stärke, art)`
  bei Geschwindigkeitsverlust > 1,5 m/s an Körpern mit Metadatum `hindernis` (zaun, baum, fels).
- **Partikel** (`CarEffects`): je Rad ein `GPUParticles3D` in Weltkoordinaten, Farbe/Deckkraft aus
  `Surfaces.DATA[...]["dust"]` (Asphalt: kein Staub, Gras schwach, Schotter/Sand kräftig). Stärke =
  max(Rutschen·Tempo, durchdrehende Antriebsräder, leichte Fahne ab 6 m/s auf losem Grund). Weiche,
  per Verlauf erzeugte Wolke (keine Bilddatei), Deckkraft ≤ 0,5, **Ausblenden 2,5–6,5 m vor der Kamera**.
  Landungen: kurzer Staubring.
- **Ton** – alles per Code, Busse „Motor“ und „Effekte“ unter „Master“ (`AudioSetup`, zur Laufzeit angelegt):
  - `EngineSynth`: Zündfrequenz Vierzylinder (U/min/60·2), 6 Obertöne + halbe Ordnung + Ansaugrauschen;
    Last betont Obertöne und Lautstärke; Drehzahl ~60 ms, Last ~30 ms geglättet; weiches Begrenzen.
    Zieldrehzahl aus Gang/Drehzahl im Gang, Hochdrehen im Stand, freies Hochdrehen in der Luft,
    durchdrehende Räder; beim Hochschalten 0,14 s Gas weg.
  - `TireSynth`: Schotter/Erde/Sand knirschen, Gras/Schnee rascheln, Asphalt quietscht (≈ 880 Hz).
  - `Sfx`: Anprall hart/weich, Landung, Reset, Countdown, LOS, Ziel, neue Bestzeit (AudioStreamWAV, 16 bit).
  - Wiedergabe über `AudioStreamGenerator` (22 050 Hz, 0,15 s Puffer), Knoten `CarAudio`.
- **Lautstärken** Gesamt/Motor/Effekte (0–100 %, Standard 80 %) in `settings.cfg` `[audio]`; 0 % = stumm.
  Das Einstellungsmenü wird **zweispaltig** (links Steuerung, rechts Anzeige + Ton), weil es einspaltig
  die Bildschirmhöhe ausgereizt hatte.

## Alternativen
- CC0-Motoraufnahmen mit Tonhöhenverschiebung: realistischer, aber Download/Lizenzprüfung nötig und
  klingt bei großer Verschiebung künstlich → später möglich (nur nach Freigabe, ADR 0006).
- `CPUParticles3D`: deterministischer, aber ohne `amount_ratio`; GPU-Partikel sind günstiger.

## Konsequenzen
- Headless (Dummy-Audio/-Renderer) wird der Klang nicht gehört: Tests prüfen die Synthese rechnerisch
  (Goertzel-Tonhöhe, Lautheit, Glättung, Begrenzung) und die Ereigniskette im Rennen.
- Neue Untergründe brauchen einen `dust`-Eintrag in `Surfaces` und ggf. eine Zuordnung in `TireSynth.kind_for`.
