# ADR 0002: Renderer und Physik-Basis

- **Status:** Angenommen
- **Datum:** 2026-12-14 (vorgeschlagen), bestätigt 2026-12-14 nach Konzeptklärung

## Kontext
Stilisiertes 3D mit Toon-Shading und Konturen, dynamischen Schatten, Partikeln (Staub, Schnee) und
weiten Sichtweiten. Zielplattform ist Windows-Desktop, Steuerung Maus + Tastatur, offline. Fahrzeuge
benötigen eine stabile, schnelle Physik mit Sprüngen. Der User hat die Wahl Claude überlassen
(„nach Aufwand und Stabilität“).

## Entscheidung
- Renderer **Forward+** (volle Schatten-, Partikel-, Nebel-, Post-Processing- und Shader-Möglichkeiten;
  Toon-Shading über `diffuse_mode = Toon` + Kontur per Inverted-Hull-`next_pass`).
- Physik-Engine **Jolt** (in Godot 4.8 integriert), Physik-Takt **120 Hz** für stabiles Fahrverhalten
  der Raycast-Federung (siehe ADR 0004).
- Basisauflösung 1920×1080, Stretch `canvas_items`/`expand` (UI skaliert, 3D nutzt volle Auflösung).

## Alternativen
- GL Compatibility: läuft auch im Web/auf schwacher Hardware, aber eingeschränkte Effekte
  (Schatten-/Nebel-Qualität, keine volumetrischen Effekte) – Web ist kein Ziel.
- Mobile-Renderer: kein Mobile-Ziel.
- GodotPhysics3D: weniger stabil bei schnellen Körpern und großen Trimesh-Kollisionen (Gelände).

## Konsequenzen
- Benötigt eine Vulkan- bzw. D3D12-fähige Grafikkarte (bei Windows-PCs der letzten Jahre Standard).
- Kein Web-Export ohne Renderer-Wechsel.
- 120 Hz Physik kostet etwas CPU, ist bei einem einzigen Spielerfahrzeug aber unkritisch.
