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
Siehe Chat-Antwort Sitzung 1 – Antworten werden hier nachgetragen.
