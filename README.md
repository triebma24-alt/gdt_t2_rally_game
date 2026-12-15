<div align="center">

<img src="docs/readme/banner.png" alt="Rallye Spiel – Offline-Rallye in Low-Poly-3D" width="100%">

**Rallye Spiel – allein gegen die Uhr, gegen den eigenen Geist und über Schotter, Sand und Schnee.**<br>
Offline-Rallye in stilisiertem Low-Poly-3D, gebaut mit Godot 4.8 und entwickelt im Dialog mit Claude Code.

[![Godot](https://img.shields.io/badge/Godot-4.8-478cbf?style=for-the-badge&logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Tests](https://img.shields.io/badge/Tests-353%20bestanden-3c7a2c?style=for-the-badge)](tests/run_tests.gd)
[![Anleitung](https://img.shields.io/badge/Spielanleitung-PDF-e8892b?style=for-the-badge)](docs/download/Rallye-Spiel-Spielanleitung.pdf)<br>
[![Windows](https://img.shields.io/badge/Windows-Desktop-0078d4?style=flat-square)](#-spielen)
[![Physik](https://img.shields.io/badge/Physik-Jolt%20·%20120%20Hz-8a3f0c?style=flat-square)](docs/adr/0002-renderer-physik-basis.md)
[![Assets](https://img.shields.io/badge/Assets-Blender--Skripte-f5792a?style=flat-square&logo=blender&logoColor=white)](tools/blender/)
[![Ton](https://img.shields.io/badge/Ton-synthetisch-5d6670?style=flat-square)](scripts/audio/)
[![Sprache](https://img.shields.io/badge/Sprache-Deutsch-22262b?style=flat-square)](#)

[Spielumfang](#-spielumfang) · [Steuerung](#-steuerung) · [Spielen](#-spielen) · [Anleitung](#-spielanleitung-zum-herunterladen) ·
[Architektur](#-architektur) · [Entwicklung](#-entwicklung) · [Dokumentation](#-dokumentation)

<img src="docs/readme/gameplay.gif" alt="Gameplay: Drift im Herbstwald, Cockpit in der Wüste, Schnee, Bestzeit-Geist im Tal" width="640">

<sub>Ganzes Gameplay-Video (86 s, mit Ton): <a href="docs/projektende/rallye-spiel-gameplay.mp4">rallye-spiel-gameplay.mp4</a></sub>

</div>

---

## 🏁 Spielumfang

<table>
<tr>
<td width="50%" valign="top">

### 4 Etappen

| Etappe | Länge | Charakter |
|---|---|---|
| 🍂 **Herbstwald** | 2,2 km | enge Kehren, drei Kuppen |
| 🌵 **Wüstenpiste** | 2,2 km | lange Geraden, fünf Sprünge |
| ❄️ **Schnee** | 1,9 km | wenig Halt, zwei Haarnadeln |
| 🌄 **Tal** | 2,0 km | fließende Kurvenfolgen |

Punkt-zu-Punkt mit Start, Checkpoints, Ziel und Zwischenzeiten.

</td>
<td width="50%" valign="top">

### 2 Autos · 5 Lackierungen

| Auto | Antrieb | Charakter |
|---|---|---|
| **Kompakt 1.6** | Front | wendig, verzeiht Fehler |
| **Allrad Turbo** | Allrad | schnellstes Auto, schwer |

Fahrzeugwahl mit drehender 3D-Vorschau, Bewertungen und Lackierungen.

</td>
</tr>
<tr>
<td valign="top">

### Fahrgefühl

- Arcade-Fahrphysik mit 4 Raycast-Rädern und Reibkreis
- **7 Untergründe** mit eigenem Grip und Staub
- Handbremse zum Driften, Automatik, Kuppen mit Sprüngen
- Kamera **Verfolger ↔ Cockpit** (Maus = Umsehen)

</td>
<td valign="top">

### Rund ums Rennen

- **Bestzeit-Geist** je Etappe und Auto
- **Pace Notes** (Stufe 6…1, Haarnadel, Kuppe) im HUD
- **Synthetischer Ton**: Motor, Reifen, Effekte
- **Handy-Beifahrer** im lokalen WLAN per QR-Code

</td>
</tr>
</table>

| | |
|:---:|:---:|
| <img src="docs/screenshots/menue_fahrzeug.png" alt="Fahrzeugwahl mit 3D-Vorschau" width="420"><br><sub>Fahrzeugwahl mit 3D-Vorschau</sub> | <img src="docs/screenshots/wueste_kuppe.png" alt="Sprungkuppe auf der Wüstenpiste" width="420"><br><sub>Sprungkuppe auf der Wüstenpiste</sub> |
| <img src="docs/screenshots/schnee.png" alt="Haarnadel-Ansage auf der Schnee-Etappe" width="420"><br><sub>Schnee mit Haarnadel-Ansage</sub> | <img src="docs/screenshots/tal_geist.png" alt="Kompakt hinter dem Bestzeit-Geist im Tal" width="420"><br><sub>Bestzeit-Geist im Tal</sub> |

## 🎮 Steuerung

| Taste | Aktion | | Taste | Aktion |
|:---:|---|---|:---:|---|
| <kbd>W</kbd> / <kbd>↑</kbd> | Gas | | <kbd>C</kbd> | Kamera Verfolger ↔ Cockpit |
| <kbd>S</kbd> / <kbd>↓</kbd> | Bremse / Rückwärts | | <kbd>R</kbd> | zurück auf die Strecke (+3 s) |
| <kbd>A</kbd> <kbd>D</kbd> / <kbd>←</kbd> <kbd>→</kbd> | Lenken | | <kbd>H</kbd> / <kbd>F1</kbd> | Bedienungshilfe ein/aus |
| <kbd>Leertaste</kbd> | Handbremse | | <kbd>Enter</kbd> | Neustart im Ziel |
| Maus | Umsehen im Cockpit | | <kbd>Esc</kbd> | Pause / Menü |

Alle Tasten außer <kbd>Esc</kbd> lassen sich im Einstellungsmenü umbelegen (zwei Plätze je Aktion).

## ▶️ Spielen

1. Repository herunterladen: **Code → Download ZIP** (oder `git clone https://github.com/triebma24-alt/gdt_t2_rally_game.git`).
2. [Godot 4.8](https://godotengine.org/download) (Standard-Version, Windows) laden und entpacken.
3. In Godot **Importieren** → `project.godot` wählen. Der erste Import dauert etwa eine Minute.
4. **F5** drücken – das Hauptmenü startet.

## 📖 Spielanleitung zum Herunterladen

<table>
<tr>
<td width="200" align="center">
<a href="docs/download/Rallye-Spiel-Spielanleitung.pdf"><img src="docs/screenshots/wald_drift.png" alt="Titelbild der Spielanleitung" width="180"></a>
</td>
<td valign="top">

**Rallye Spiel – Spielanleitung** (8 Seiten, mit Bildern)

Start, Menüs, Steuerung, Rennablauf, Pace Notes lesen, Etappen und Autos, Fahrtipps,
Einstellungen, Handy-Beifahrer und Hilfe bei Problemen.

⬇️ [**PDF herunterladen**](docs/download/Rallye-Spiel-Spielanleitung.pdf) (0,9 MB) ·
[ODT für LibreOffice/Word](docs/download/Rallye-Spiel-Spielanleitung.odt) ·
[online lesen](docs/SPIELANLEITUNG.md)

</td>
</tr>
</table>

## 🧩 Architektur

Ein Rennen ist eine Szene `race.tscn`. Sie lädt die Etappe aus dem `StageCatalog`, baut das Auto aus
`CarStats`/`CarLivery` und verbindet HUD, Kamera, Geist, Pace Notes und Ton über Signale. Die Etappen
selbst bestehen nur aus einer Mittellinie (`Curve3D`). Fahrbahn, Gelände, Tore, Zäune und Bäume
erzeugt der `StageBuilder` daraus.

<div align="center">
  <img src="docs/projektende/diagramme/klassen.svg" alt="Klassendiagramm: Race, Car, StageBuilder, Kataloge, HUD, Geist, Pace Notes, Beifahrer" width="100%">
</div>

| Bereich | Umsetzung |
|---|---|
| Fahrzeug | `Car` (RigidBody3D + 4 Raycast-Räder, Reibkreis, Untergrund-Grip), Daten als `.tres` |
| Etappen | `StageBuilder` + `generate_stage.py` (Abschnittsliste → Curve3D mit Kuppen) |
| Look | Toon-Shading mit Inverted-Hull-Kontur; alle Modelle per Python-Skript aus Blender |
| Ton | `EngineSynth`, `TireSynth`, `Sfx` – Klänge in Echtzeit berechnet, keine Audiodateien |
| Beifahrer | eigener HTTP-Server auf `TCPServer`, QR-Code in GDScript, nur private Adressen + Token |

Jede größere Entscheidung ist als ADR festgehalten: [`docs/adr/`](docs/adr/) (0002–0014).

## 🛠️ Entwicklung

Das Projekt entstand Schritt für Schritt im Dialog mit **Claude Code**: Konzept klären → ADR →
umsetzen → testen → Sichtprüfung → protokollieren → committen.

<details>
<summary><b>Tests und Autopilot</b></summary>

```powershell
$env:GODOT_MCP_RUNTIME = "0"
..\godot\Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 120 --path . res://tests/run_tests.tscn
```

353 Prüfungen: Tastenbelegung, Menüs, Fahrzeugauswahl, Geist, Pace Notes, Etappenaufbau, Ton, QR-Code,
Beifahrer-Server. Ein Autopilot fährt jede Etappe mit beiden Autos ins Ziel:

```powershell
..\godot\Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 120 --path . res://tests/autopilot.tscn -- auto=turbo etappe=schnee_01
```

</details>

<details>
<summary><b>Assets und Strecken erzeugen</b></summary>

- Autos und Deko: `blender -b --factory-startup --python tools/blender/make_car.py -- <ausgabe.glb>`
- Etappen: `python tools/track/generate_stage.py <etappe>`
- Abschlussunterlagen (Video, Diagramme, Transkript, Präsentation, Anleitung): `tools/projektende/`

</details>

## 📚 Dokumentation

| Dokument | Inhalt |
|---|---|
| [Spielanleitung](docs/download/Rallye-Spiel-Spielanleitung.pdf) | für Spielerinnen und Spieler (PDF/ODT/Markdown) |
| [Präsentation](docs/projektende/rallye-spiel-praesentation.pdf) | 19 Folien zu Programmierung, Architektur und Zusammenarbeit mit Claude |
| [Sitzungstranskript](docs/projektende/rallye-spiel-transkript.pdf) | der gesamte Entwicklungsverlauf |
| [Gameplay-Video](docs/projektende/rallye-spiel-gameplay.mp4) | 86 s Zusammenschnitt |
| [ADRs](docs/adr/) · [Sitzungsprotokoll](docs/SESSION_LOG.md) · [CLAUDE.md](CLAUDE.md) | Entscheidungen und Arbeitsweise |

## 🗺️ Ausblick

- je eine zweite Etappe pro Umgebung
- drittes und viertes Auto (schwerer Geländewagen)
- Windows-Export als fertige `.exe`

---

<div align="center">
<sub>Inspiriert von klassischen Arcade-Rallyes – alle Fahrzeuge, Strecken, Modelle und Klänge sind eigene Arbeit.<br>
Entwickelt von Max mit <a href="https://claude.com/claude-code">Claude Code</a>.</sub>
</div>
