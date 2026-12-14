# ADR 0006: Look, Asset- und Audio-Pipeline

- **Status:** Angenommen
- **Datum:** 2026-12-14

## Kontext
Stilisierter Low-Poly-Look mit Konturen, eigene Fahrzeuge/Lackierungen und Deko ohne fremde Assets.
Blender 5.3 steht headless zur Verfügung.

## Entscheidung
- **Modelle** (Autos, Bäume, Zäune, Felsen …) entstehen per Python-Skript in `tools/blender/`
  (Quelle der Wahrheit) und werden als `.glb` nach `assets/models/` exportiert.
- **Materialnamen als Schnittstelle:** Autos nutzen `Lack`, `Akzent`, `Glas`, `Reifen`, `Felge`,
  `Licht`, `Ruecklicht`, `Schwarz`. Lackierungen tauschen in Godot nur die Farben von `Lack`/`Akzent`.
  Räder sind eigene Objekte `Rad_VL`, `Rad_VR`, `Rad_HL`, `Rad_HR` (Ursprung = Radmitte).
- **Toon-Look:** beim Laden werden Materialien auf `diffuse_mode = Toon` umgestellt; Autos und Deko
  erhalten eine Kontur (Inverted Hull: `next_pass` mit `grow`, Front-Culling, unbeleuchtet schwarz).
  Feste Tageszeit je Etappe (Sonne, Himmel, Nebel in `WorldEnvironment`).
- **Audio:** Motor- und Effektsounds synthetisch erzeugt (z. B. `AudioStreamGenerator`) oder CC0-Sounds
  nur nach Freigabe durch den User (Titel, Quelle, Größe).

## Alternativen
- Post-Processing-Kantenerkennung (Tiefen/Normalen): einheitlicher, aber teurer und mit Artefakten
  bei Gelände/Nebel – ggf. später ergänzend.
- Handmodellierte `.blend`-Dateien: nicht reproduzierbar/diffbar – nur wenn Skripte nicht reichen.

## Konsequenzen
- Assets sind versioniert, reproduzierbar und lassen sich parametrisch variieren (Fahrzeugtypen).
- Godot importiert `.glb` automatisch im geöffneten Editor; aus der Claude-App erfolgt kein Import-Lauf.
