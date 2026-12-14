# Sitzungsprotokoll – Rally-Projekt

Format je Eintrag (für die spätere `.odt`-Erzeugung maschinell auswertbar):
- `> **USER:**` – Eingaben des Users (zitiert/zusammengefasst)
- `` `CMD:` `` – ausgeführte Kommandos und MCP-Aufrufe
- `**CLAUDE:**` – Überlegungen, Entscheidungen, Aktionen

---

## Sitzung 1 – 2026-12-14 – Setup & Konzeptklärung

### 1.1 Auftrag
> **USER:** Neues Godot-4.8-Projekt: Offline-Rally-Rennspiel, inspiriert von Hardpack Rally
> (Low-Poly-3D mit Konturen, Umgebungen Wald/Herbst, Wüste/Schotter, Schnee, Tal; mehrere Fahrzeuge
> mit Liveries; Staub-/Untergrund-Effekte). Kern: offline, Arcade-Fahrverhalten mit Driften, Sprüngen,
> Zeitnahme; Kamera 3rd-Person ↔ First-Person per Taste; nur Maus + Tastatur; mehrere Etappen,
> Zeitrennen, lokaler Geist. Nicht: Streckeneditor, Split-Screen, Online, Replay/Freie Kamera.
> Priorität 2: lokaler Phone-Co-Driver im WLAN (Karte, Pace Notes). Assets per Claude + Blender-Skript.
> Jetzt nur Setup: Ordner `rally\`, Git (Remote `gdt_t2_rally_game`, Identität `Max` + noreply aus
> `spiel\`), Godot-Projekt + MCP-Addon + `.mcp.json`, `CLAUDE.md`, `docs/adr/`, dieses Protokoll,
> Blender-5.3-Headless-Check. **Stopp vor dem Spielcode**, Rückfragen stellen.

### 1.2 Bestandsaufnahme
`CMD:` `ls D:\Claude\THG\claude-projekt` und `ls spiel`
`CMD:` Lesen von `spiel\.mcp.json`, `.gitignore`, `.gitattributes`, `project.godot`, `CLAUDE.md`, ADR-Vorlage
`CMD:` `git config --local --list` (in `spiel\`) → `user.name=Max`, `user.email=363191266+triebma24-alt@users.noreply.github.com`

**CLAUDE:** Der Projektordner existiert bereits als `Rally\` (großes R, Arbeitsordner dieser Sitzung)
mit dem Unterordner `Bilder Anfang\` (8 `.avif`-Referenzbilder). Unter Windows ist `Rally` = `rally`;
der Ordner wird nicht umbenannt, weil die laufende Sitzung darin arbeitet. Die Referenzbilder sind
Werbe-Screenshots des Vorbilds (fremdes Urheberrecht) → per `.gitignore` aus dem Repo ausgeschlossen,
nur lokale Orientierung (zur Ansicht per ffmpeg nach JPG im Scratchpad konvertiert).

### 1.3 Blender-Prüfung
`CMD:` `"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --version` → **Blender 5.3.1** (Build 2026-12-08)
`CMD:` `blender.exe -b --factory-startup --python bl_test.py -- test_cube.glb` → `GLB_OK`, 1,9 KB, ~4 s
`CMD:` `Get-Process` → zusätzlich läuft eine Blender-GUI mit MCP-Add-on (`blender-mcp`)

**CLAUDE:** Headless-Betrieb und glTF-Export funktionieren. Pipeline: Python-Skripte in `tools/blender/`
erzeugen Modelle → `.glb` in `assets/models/` → Godot importiert automatisch. Testskript als
`tools/blender/smoke_test.py` abgelegt.

### 1.4 Git
`CMD:` `git init -b main`, `git config core.autocrlf false`, `core.filemode false`
`CMD:` `git config user.name "Max"`, `git config user.email "363191266+triebma24-alt@users.noreply.github.com"` (nur lokal)
`CMD:` `git remote add origin https://github.com/triebma24-alt/gdt_t2_rally_game.git`
`CMD:` `git ls-remote origin` / `git fetch origin` → Repo **nicht leer**: Commit `b41172d` „Initial commit“ mit `README.md`
`CMD:` `git checkout -B main origin/main`

**CLAUDE:** Das GitHub-Repo wurde mit einer README angelegt. Statt zu überschreiben (Force-Push) baut die
lokale `main` auf diesem Commit auf → normaler Push möglich. `credential.helper=manager` ist im portablen
Git gesetzt; `ls-remote` lief ohne Anmeldung (öffentliches Repo), der Push braucht ggf. die Browser-Anmeldung.

### 1.5 Godot-Projekt & MCP
`CMD:` `cp -r spiel/addons/godot_mcp_toolkit addons/`, `cp spiel/.mcp.json .`
`CMD:` `project.godot`, `.gitignore`, `.gitattributes` (LF, Binärtypen inkl. `.glb`/`.blend`) angelegt

**CLAUDE:** Leeres Projekt ohne Hauptszene, MCP-Plugin aktiviert, Autoload `MCPRuntimeServer`.
Vorläufige Technikbasis (ADR 0002, Vorgeschlagen): Forward+, Jolt-Physik mit 120 Hz, 1920×1080.
Kein Import-Lauf aus der Claude-App (Registry-Problem aus dem Vorgängerprojekt) – das erste Öffnen im
Editor übernimmt den Import.

### 1.6 Dokumentation
**CLAUDE:** Angelegt: `CLAUDE.md` (Ziel, Pfade inkl. Blender 5.3, Godot-Startregeln, Pipeline, Roadmap),
`docs/adr/0000-vorlage.md`, `0001-adrs-verwenden.md`, `0002-renderer-physik-basis.md`, dieses Protokoll,
`README.md` erweitert.

### 1.7 Rückfragen an den User
Siehe Chat-Antwort Sitzung 1 – beantwortet in Sitzung 2 (Abschnitt 2.1).

---

## Sitzung 2 – 2026-12-14 – Konzept-ADRs & fahrbares Grundgerüst

### 2.1 Auftrag und Antworten auf die Rückfragen
> **USER:** Projekt im Godot-Editor importiert. MCP auf Port 6550 prüfen, Setup-Commit `6043092` nach
> `origin/main` pushen. Antworten: Name bleibt „Rallye Spiel“ (Arbeitstitel); Modus nur Einzeletappe auf
> Zeit mit Bestzeit-Geist; 3–4 Umgebungen mit je 1–2 Etappen (1,5–3 min), Start mit 1–2 Etappen;
> Punkt-zu-Punkt; keine KI-Autos; offenes Gelände mit Zäunen/Bäumen + Reset-Taste mit kleiner Strafe;
> 3–4 Autos mit 2–3 Lackierungen (Prototyp 1–2); Automatik + Handbremse; kein/nur optischer Schaden;
> Maus für Menüs + Umsehen im Cockpit, Fahren per Tastatur; Kameras Verfolger/Cockpit per `C`;
> Strecken aus `Path3D`-Kurvendaten, Blender 5.3 für Autos/Deko (`.glb`); Toon-Shading mit Konturen,
> feste Tageszeit; Sounds synthetisch (CC0 nur nach Freigabe); Pace Notes zunächst nur visuell; nur
> Deutsch; Windows; Renderer/Technik entscheidet Claude. Replay-Kamera entfällt; Handy-Co-Driver ganz
> zum Schluss. Danach ADRs, `CLAUDE.md`, Protokoll aktualisieren und das fahrbare Grundgerüst bauen.

### 2.2 MCP und Push
`CMD:` `project_get_settings(prefix="application")` → Editor-Plugin antwortet (Port 6550)
`CMD:` `git push origin main` → `b41172d..6043092 main -> main` (ohne Browser-Anmeldung)

**CLAUDE:** Die Sitzung lief – anders als gedacht – in einem Git-Worktree
(`.claude/worktrees/jolly-pascal-76c612`); ein Hook verhindert Datei-Edits im Hauptordner, in dem der
Editor geöffnet ist. Mit dem User vereinbart: im Worktree schreiben, committen, im Hauptordner per
`git merge --ff-only` übernehmen. `.gitignore` ergänzt um `/.claude/worktrees/` und
`/.claude/settings.local.json`.

### 2.3 Entscheidungen (ADRs)
**CLAUDE:** ADR 0002 (Forward+, Jolt, 120 Hz, 1920×1080) **angenommen** – Forward+ wegen Schatten, Nebel
und Toon-Shading, Compatibility bringt für ein Windows-Ziel keinen Vorteil. Neu:
- **ADR 0003** Spielkonzept/Umfang v1.0 (alle Antworten aus 2.1),
- **ADR 0004** Arcade-Fahrphysik mit Raycast-Rädern statt `VehicleBody3D` (kontrollierbares Driften,
  Untergrund-Grip, Handbremse),
- **ADR 0005** Etappen aus `Path3D` erzeugen (Fahrbahn, Gelände, Tore, Deko; Basis für Pace Notes/Karte),
- **ADR 0006** Look (Toon + Inverted-Hull-Kontur), Blender-Skript-Pipeline mit Materialnamen als
  Schnittstelle, synthetisches Audio.

### 2.4 Blender-Assets
`CMD:` `blender.exe -b --factory-startup --python tools/blender/make_car.py -- kompakt|turbo assets/models/autos/<v>.glb` → `CAR_OK` (je ~38 KB)
`CMD:` `blender.exe -b --factory-startup --python tools/blender/make_props.py -- assets/models/deko` → Tanne, Herbstbaum, Zaun, Fels
`CMD:` Workbench-Vorschaurender im Scratchpad zur Sichtprüfung

**CLAUDE:** Autos aus extrudiertem Seitenprofil + Kabine (Glas) + Anbauteile; Varianten „Kompakt“
(kurz, Frontantrieb) und „Turbo“ (länger, Lufthutze, Heckflügel, Allrad). Räder als eigene Objekte
`Rad_VL/VR/HL/HR`, damit Godot sie drehen/lenken kann.

### 2.5 Strecke
`CMD:` `python tools/track/generate_stage.py wald_01` → `data/stages/wald_01_kurve.tres`, 2180 m, 92 Kontrollpunkte

**CLAUDE:** Die erste Etappe ist als Rallye-Aufschrieb beschrieben (Geraden/Kurven mit Radius, drei Kuppen).
Erste Version begann mit 12 % Gefälle → Start auf Höhe 0 gesetzt und die ersten 120 m sanft eingeblendet.
`StageBuilder` erzeugt daraus in ~0,6 s Fahrbahn mit Bankett, Gelände (5-m-Raster, 32er-Kacheln,
zur Straße hin geglättet), Start/3 Checkpoints/Ziel, Zäune an Kurven mit Radius < 75 m, ~4500 Bäume
(MultiMesh, Stamm-Kollision bis 40 m Abstand) und 120 Felsen.

### 2.6 Spielcode
**CLAUDE:** `Car` (Raycast-Federung, Reibkreis, Untergrund-Grip, Handbremse senkt Hinterachs-Grip auf 32 %,
Automatik mit Rückwärtsgang, Aufrichthilfe in der Luft), `CameraRig` (Verfolger mit Kollisionsschutz,
Cockpit mit Maus-Umsehen, `C`), `Hud`, `Race` (Countdown, Zeit, Zwischenzeiten mit Delta zur Bestzeit,
Reset `R` +3 s ohne Tore zu überspringen, Bestzeit in `user://bestzeiten.cfg`, Pausenmenü `Esc`).
Tastenbelegung wird zur Laufzeit angelegt, damit `project.godot` nicht gegen den offenen Editor
geschrieben werden muss.

### 2.7 Prüfung
`CMD:` `lsp_project_diagnostics` → 11 Skripte, 0 Fehler
`CMD:` `GODOT_MCP_RUNTIME=0 Godot_console --headless --fixed-fps 120 --path . res://tests/run_tests.tscn` → **TESTS: OK** (32 Prüfungen, beide Autos)
`CMD:` `project_set_setting` → `run/main_scene = res://scenes/race.tscn`, `config/name = "Rallye Spiel"`
`CMD:` `game_start` + `input_simulate` + `runtime_screenshot` (Verfolger- und Cockpitkamera)

**CLAUDE:** Beim ersten Anspielen waren Tacho, Countdown und Fortschrittsbalken unsichtbar (Positionen
an Ankern absolut gesetzt → außerhalb des Bildes) und das Bild überbelichtet → Hilfsfunktion `_anchor()`
im HUD, Belichtung/Umgebungslicht reduziert, Glow aus, Farben satter. Danach korrekt.
`CMD:` `… res://tests/autopilot.tscn -- auto=kompakt|turbo` → beide **im Ziel ohne Reset**:
Kompakt 1:31,91 (Vmax 102 km/h), Turbo 1:24,02 (Vmax 114 km/h).

### 2.8 Stand / Nächste Schritte
Fahrbares Grundgerüst steht. Nächste Schritte: Probefahrt + Tuning mit dem User, Bestzeit-Geist,
HUD-Pace-Notes, Staub und Motorsound, Auto-/Lackierungsauswahl.
