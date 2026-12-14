# ADR 0002: Renderer und Physik-Basis

- **Status:** Vorgeschlagen (Bestätigung nach Konzeptklärung)
- **Datum:** 2026-12-14

## Kontext
Stilisiertes 3D mit Konturen, dynamischen Schatten, Partikeln (Staub, Schnee) und weiten Sichtweiten.
Zielplattform ist ausschließlich Windows-Desktop, Steuerung Maus + Tastatur, offline. Fahrzeuge
benötigen eine stabile, schnelle Physik mit Sprüngen.

## Entscheidung
- Renderer **Forward+** (volle Schatten-, Partikel-, Post-Processing- und Shader-Möglichkeiten).
- Physik-Engine **Jolt** (in Godot 4.8 integriert), Physik-Takt **120 Hz** für stabiles Fahrverhalten.
- Basisauflösung 1920×1080, Stretch `canvas_items`/`expand` (UI skaliert, 3D nutzt volle Auflösung).

## Alternativen
- GL Compatibility: läuft auch im Web/auf schwacher Hardware, aber eingeschränkte Effekte – Web ist kein Ziel.
- Mobile-Renderer: kein Mobile-Ziel.
- GodotPhysics3D: weniger stabil bei schnellen Körpern/Raycast-Fahrzeugen.

## Konsequenzen
- Benötigt eine Vulkan- bzw. D3D12-fähige Grafikkarte.
- Kein Web-Export ohne Renderer-Wechsel.
