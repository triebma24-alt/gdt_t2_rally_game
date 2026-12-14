# ADR 0005: Etappen aus Kurvendaten (`Path3D`) erzeugen

- **Status:** Angenommen
- **Datum:** 2026-12-14

## Kontext
Etappen sollen 1,5–3 Minuten lang sein (ca. 2–4 km), mit Kuppen, offenem Gelände, Zäunen und Bäumen.
Aus denselben Daten sollen später die HUD-Pace-Notes, eine Karte und der Handy-Co-Driver entstehen.
Strecken in Blender zu modellieren würde diese Ableitungen erschweren.

## Entscheidung
- Jede Etappe ist eine Szene `scenes/stages/<name>.tscn` mit einem **`Path3D`** (Mittellinie inkl.
  Höhen) und dem Skript `stage_builder.gd`, das beim Laden erzeugt:
  - **Fahrbahn-Mesh** (Band entlang der Kurve, Breite einstellbar, mit Bankett) + Trimesh-Kollision,
  - **Gelände** aus einer Rauschfunktion, das zur Fahrbahn hin auf deren Höhe geglättet wird
    (in Kacheln für Sichtbarkeit/Kollision),
  - **Start, Ziel und Checkpoints** (Abstände entlang der Kurvenlänge),
  - **Bäume, Zäune** (Zäune an Kurvenaußenseiten), mit Kollision in Straßennähe.
- Die erste Kurvenform erzeugt ein Generator-Skript (`tools/track/generate_stage.py`) aus einer
  Liste von Abschnitten (Gerade/Kurve mit Radius) – im Editor ist der `Path3D` danach frei editierbar.
- Untergrund je Etappe (Fahrbahn/Gelände) als Export-Parameter → Metadatum `surface` (ADR 0004).
- Pace Notes werden später aus der Krümmung der Kurve berechnet (Richtung + Schärfegrad 1–6).

## Alternativen
- Strecken komplett in Blender: schöne Handarbeit, aber keine Datengrundlage für Pace Notes/Karte.
- Godot-`CSGPolygon3D` entlang Pfad: einfach, aber kein Gelände/Zaun/Baum-Aufbau und langsame Kollision.

## Konsequenzen
- Neue Etappen = neue Kurve + Umgebungs-Parameter; Look kommt aus Blender-Deko-Objekten.
- Gelände entsteht zur Ladezeit (Bruchteile einer Sekunde bis ~2 s); bei Bedarf später vorberechnen.
- Die Etappe ist reproduzierbar (fester Zufalls-Seed je Etappe).
