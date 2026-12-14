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

## Nachtrag 2026-12-14: Auflösung der Mittellinie
**Problem:** Der Generator setzte nur jeden 12. Abtastpunkt (≈ 24 m) als Kontrollpunkt. Geplante Kuppen
(Breite 12–16 m) waren in der fertigen Kurve nur noch zu 21 %, 8 % und 6 % ausgeprägt; die Kuppe bei
1330 m kippte im Verlauf sogar in eine Mulde. Zusätzlich lagen die Rohpunkte in Kurven nicht exakt 2 m
auseinander, die Höhen wurden aber nach „Index × 2 m“ vergeben (Kuppen verrutschten um einige Meter).

**Entscheidung:**
- Rohlinie wird auf exakt gleichmäßigen waagerechten Abstand (2 m) umgetastet, Höhen hängen an der echten
  waagerechten Distanz.
- Kontrollpunkte alle **4 m** (`CONTROL_EVERY = 2`, wald_01: 550 statt 92 Punkte, Catmull-Rom-Tangenten).
- **Treueprüfung** im Generator: fertige Bezier-Kurve wird gegen die Rohlinie verglichen (Lage, Höhe,
  Ausprägung jeder Kuppe); unter 90 % gibt es eine Warnung. wald_01: Lage ≤ 0,05 m, Höhe ≤ 0,02 m,
  Kuppen 100 / 99 / 97 %. (6 m wären 95 / 96 / 93 %, 24 m 21 / 8 / 6 %.)
- Kuppen-Positionen in der Definition sind **waagerechte** Distanzen; die Curve3D-Offsets (3D-Bogenlänge,
  wald_01 2194 m statt 2180 m) liegen daher einige Meter dahinter (562 / 1334 / 2056 m).

**Folgen:** Deko, Zäune und Tore richten sich weiter nach Abtastung und Geländehöhe; ein neuer Test prüft
das nach jeder Neuerzeugung (Gelände unter der Fahrbahn, Querneigung, Tore auf der Mittellinie, Zäune am
Kurvenrand, Abstand von Bäumen/Felsen). Dabei fiel auf, dass Bäume über das 5-m-Raster bis ~3,5 m zu nah
an die Straße kommen konnten → nahe der Fahrbahn wird jetzt exakt zur Mittellinie gemessen.
Alte Bestzeiten gelten weiter, beziehen sich aber auf die leicht andere frühere Linie.
