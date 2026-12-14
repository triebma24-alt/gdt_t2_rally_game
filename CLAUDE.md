# CLAUDE.md – Rally-Projekt (Arbeitstitel, Godot 4.8)

> Einstiegspunkt für jede neue Claude-Code-Sitzung.
> Stand: 2026-12-14 – **Projektphase: Setup abgeschlossen, Konzeptklärung läuft – noch kein Spielcode.**
> Arbeitstitel: **Rally** (finaler Name offen, änderbar in `project.godot` → `config/name`).

## 1. Projektziel
Offline-Rally-Rennspiel in stilisiertem Low-Poly-3D, *inspiriert* von Hardpack Rally – mit **eigenen**
Fahrzeugen, Liveries, Namen, Strecken und Assets (keine Übernahme fremder Grafiken, Logos, Namen).
Plattform: Windows (Desktop), Steuerung ausschließlich **Maus + Tastatur**.

**Priorität 1 – Kern:** arcade-orientiertes Fahrverhalten (Driften/Rutschen je Untergrund, Sprünge/Kuppen),
Zeitnahme, mehrere Etappen in wechselnden Umgebungen (Wald/Herbst, Wüste/Schotter, Schnee, Tal),
mehrere Fahrzeuge mit Liveries, Staub-/Untergrund-Effekte, Kamera per Taste umschaltbar
(3rd-Person-Verfolger ↔ First-Person Cockpit/Motorhaube), Zeitrennen mit lokalem Geist/Bestzeit.

**Priorität 2 – erst nach fahrbarem Kern + Strecken:** lokaler Phone-Co-Driver (Browser im selben WLAN:
Live-Karte, Pace Notes, Ansagen auslösen). Kein Online-Dienst.

**Bewusst NICHT:** Streckeneditor (Stage Studio), Split-Screen, Online-Multiplayer, Online-Bestenlisten,
Replay-/Freie-Kamera.

## 2. Setup (Windows)
| Komponente | Pfad |
|---|---|
| Projekt | `D:\Claude\THG\claude-projekt\Rally\` (Ordnername mit großem „R“; Windows unterscheidet nicht) |
| Godot 4.8 stable | `D:\Claude\THG\claude-projekt\godot\Godot_v4.8-stable_win64.exe` (+ `_console.exe`) |
| Git (portabel) | `D:\Claude\THG\claude-projekt\git\cmd\git.exe` |
| Node.js (portabel, für MCP) | `D:\Claude\THG\claude-projekt\nodejs\` |
| **Blender 5.3.1** | `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe` (headless geprüft 2026-12-14) |
| LibreOffice 26.2.7 | `D:\Claude\THG\claude-projekt\libreoffice\program\soffice.com` – Profil `…\libreoffice-profile\` |
| ffmpeg 9.1 | `D:\Claude\THG\claude-projekt\ffmpeg\bin\` |
| Vorgängerprojekt (Vorlage für Tools/Doku) | `D:\Claude\THG\claude-projekt\spiel\` (Snake Garden) |

Git: Identität **nur lokal im Repo** (`user.name=Max`, `363191266+triebma24-alt@users.noreply.github.com`),
`core.autocrlf=false` (Zeilenenden über `.gitattributes`, LF).
Remote: `origin = https://github.com/triebma24-alt/gdt_t2_rally_game.git` (Anmeldung über Git Credential Manager).

### Godot-MCP-Toolkit
- Addon `addons/godot_mcp_toolkit/` (v1.1.2, aus dem Vorgängerprojekt kopiert, nicht verändern),
  Server `@npgamedev/godot-mcp-server@1.1.2` über `.mcp.json` (Windows-Pfad zu `npx.cmd`).
- Claude Code **im Ordner `Rally\` starten**, sonst wird `.mcp.json` nicht geladen.
- Editor muss mit **geöffnetem Projekt** laufen (nicht nur Projektmanager), sonst `CONNECT_FAILED`.
- Editor-Plugin Ports 6550–6560, Autoload `MCPRuntimeServer` Ports 6570–6585 (nur Entwicklung).

### Godot-Startregeln (wichtig!)
- **Godot aus der Claude-App nur mit `GODOT_MCP_RUNTIME=0` starten**, z. B.
  `GODOT_MCP_RUNTIME=0 Godot_v4.8-stable_win64_console.exe --headless --path . res://tests/run_tests.tscn`.
- **Keine** Editor-/Import-/Export-Läufe aus der Claude-App (`--editor`, `--import`, `--export-*`).
  Grund: Aus der Desktop-App gestartete Prozesse sehen unter `%APPDATA%` eine app-eigene Dateikopie; ein Lauf
  mit aktivem MCP-Addon schreibt dort eine eigene `%APPDATA%\godot-mcp-toolkit\projects.json`, die die echte
  Registry verdeckt → `AUTH_FAILED: no registry entry`. Import/Export: im Editor oder im Terminal-Panel.
- Tests als Szene starten (nicht `--script`), damit Autoloads vorhanden sind.

### Blender-Pipeline
- Assets entstehen **per Python-Skript** in `tools/blender/` (Quelle der Wahrheit), Export als `.glb` nach
  `assets/models/…`. Aufruf headless:
  `"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" -b --factory-startup --python tools/blender/<skript>.py -- <ausgabe.glb>`
- Smoke-Test: `tools/blender/smoke_test.py` (Würfel mit Material → GLB, ~4 s).
- Zusätzlich läuft ggf. eine Blender-GUI mit MCP-Add-on (Tools `mcp__Blender__*`) – für Sichtprüfung/Screenshots.
- `.blend`-Dateien nur committen, wenn sie nicht aus Skripten reproduzierbar sind.

## 3. Architektur
*Noch offen – wird nach Klärung der Rückfragen in ADRs festgelegt.* Vorläufig (ADR 0002, Vorgeschlagen):
Forward+-Renderer, Jolt-Physik mit 120 Hz Physik-Takt, 1920×1080 Basisauflösung.

## 4. Projektstruktur (Startgerüst)
```
Rally/
├── addons/godot_mcp_toolkit/   # MCP-Plugin (nicht verändern)
├── assets/{models,textures}/   # aus Blender-Skripten erzeugt
├── scenes/  scripts/  tests/   # noch leer
├── tools/blender/              # Blender-Python-Skripte (Asset-Erzeugung)
├── docs/adr/                   # Architecture Decision Records
├── docs/SESSION_LOG.md         # fortlaufendes Sitzungsprotokoll
├── docs/screenshots/
├── Bilder Anfang/              # Referenzbilder des Vorbilds – NICHT im Repo (.gitignore)
└── CLAUDE.md
```

## 5. Arbeitsregeln für Claude
- Jede Sitzung `docs/SESSION_LOG.md` fortführen: `> **USER:**` / `` `CMD:` `` / `**CLAUDE:**` sauber getrennt.
- Größere Entscheidungen als ADR in `docs/adr/NNNN-titel.md` (Vorlage `0000-vorlage.md`).
- Keine fremden Assets/Logos/Namen übernehmen; Downloads nur nach OK des Users.
- Commits und Pushes nur auf Wunsch des Users.

## 6. Roadmap (vorläufig)
1. **Setup** ✔ (2026-12-14)
2. Konzeptklärung (Rückfragen) → ADRs
3. Fahrbarer Prototyp: ein Auto (Platzhalter), Testgelände, Fahrphysik, Kameras
4. Erste Etappe mit Zeitnahme, Start/Ziel, Checkpoints
5. Blender-Assets: Fahrzeuge + Liveries, Umgebungs-Props, Toon-/Outline-Look
6. Weitere Umgebungen/Etappen, Untergründe, Partikel, Audio
7. Menüs, Einstellungen, Bestzeiten + Geist
8. Polishing, Windows-Export
9. *(Priorität 2)* Phone-Co-Driver im lokalen WLAN
10. Projektende: `.odt`-Transkript + `.odp`-Präsentation (Klassendiagramme, ADRs, Screenshots, Video)

## 7. Offene Punkte
- Rückfragen zum Spielkonzept (siehe `docs/SESSION_LOG.md`, Sitzung 1).
- Push des Initial-Commits (Browser-Anmeldung über Git Credential Manager möglich).
