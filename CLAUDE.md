# CLAUDE.md – Rallye Spiel (Arbeitstitel, Godot 4.8)

> Einstiegspunkt für jede neue Claude-Code-Sitzung.
> Stand: 2026-12-15 – **Projektphase: Projektabschluss (Transkript, Video, Präsentation) nach fahrbarem Grundgerüst + Menüs, Tastenbelegung, Fahrzeugauswahl, Bestzeit-Geist, Pace Notes, Staub + Ton, Etappenwahl, Handy-Beifahrer** (4 Etappen: Wald, Wüste, Schnee, Tal; 2 Autos, Zeitnahme).
> Arbeitstitel: **Rallye Spiel** (`project.godot` → `config/name`). Konzept: ADR 0003.

## 1. Projektziel
Offline-Rally-Rennspiel in stilisiertem Low-Poly-3D, *inspiriert* von Hardpack Rally – mit **eigenen**
Fahrzeugen, Liveries, Namen, Strecken und Assets (keine Übernahme fremder Grafiken, Logos, Namen).
Plattform: Windows (Desktop). Fahren per **Tastatur**, Maus für Menüs und Umsehen im Cockpit. Nur Deutsch.

**Priorität 1 – Kern (v1.0, ADR 0003):** Einzeletappe auf Zeit mit lokalem Bestzeit-Geist; Punkt-zu-Punkt;
keine KI-Gegner; arcade-orientiertes Fahrverhalten (Driften/Rutschen je Untergrund, Kuppen), Automatik +
Handbremse, kein (höchstens optischer) Schaden; 3–4 Umgebungen (Wald/Herbst, Wüste/Schotter, Schnee, Tal)
mit je 1–2 Etappen à 1,5–3 min; 3–4 Autos mit je 2–3 Lackierungen; Kamera `C` (Verfolger ↔ Cockpit);
offenes Gelände mit Zäunen/Bäumen, Reset `R` (+3 s); Pace Notes nur als HUD-Symbole/Text (ohne Stimme).

**Priorität 2 – ganz zum Schluss (nach Fahren, Strecken, Zeitrennen):** lokaler Handy-Co-Driver
(Browser im selben lokalen Netzwerk: Live-Karte, Pace Notes). Kein Online-Dienst.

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

### Arbeitsweise mit Worktrees (Sitzung 2)
Läuft eine Claude-Sitzung in einem Git-Worktree (`.claude/worktrees/<name>/`), blockiert ein Hook Datei-Edits
im Hauptordner. Dann: im Worktree schreiben → committen → im Hauptordner `git merge --ff-only <branch>`;
vom Editor erzeugte Dateien (`*.import`, `*.uid`, `project.godot`) vorher in den Worktree übernehmen.
Importierte GLBs gibt es nur im Hauptordner (dort ist der Editor offen) → Tests dort ausführen.

## 3. Architektur (ADRs 0002–0014)
| Bereich | Umsetzung |
|---|---|
| Technik | Forward+, Jolt, 120 Hz Physik, 1920×1080 `canvas_items`/`expand` (ADR 0002) |
| Fahrzeug | `scripts/vehicle/car.gd` (`Car`, RigidBody3D + 4 Raycast-Räder, Reibkreis, Untergrund-Grip, Handbremse, Automatik; `Car.build_model()` für Rennen + Vorschau), Daten `CarStats`/`CarLivery` in `data/cars/*.tres` (ADR 0004) |
| Fahrzeugkatalog | `scripts/vehicle/car_catalog.gd` (`CarCatalog`): feste Liste; neues Auto = `.tres` mit eindeutiger `id`, Beschreibung, Bewertungen 1–5 + Eintrag in `PATHS` (ADR 0008) |
| Untergrund | `scripts/core/surfaces.gd` – Kollisionskörper tragen Metadatum `surface` (asphalt, schotter, erde, gras, sand, schnee, tiefschnee) |
| Etappe | Szene `scenes/stages/<name>.tscn` = `StageBuilder` + `Path3D` „Mittellinie“ (Curve3D in `data/stages/*_kurve.tres`) + Umgebung/Sonne. Builder erzeugt Fahrbahn, Gelände (Kacheln, Trimesh), Tore (Start/CP/Ziel), Zäune, Bäume, Felsen, Bodendecker ohne Kollision, Fahrbahn-Randschürze (ADR 0005, 0012) |
| Etappenkatalog | `scripts/track/stage_catalog.gd` (`StageCatalog`): feste Liste (id, Szene, Mittellinie, Titel = `stage_title`, Umgebung, Beschreibung, Menüfarben); Etappen `wald_01` (Herbstwald), `wueste_01` (Wüstenpiste), `schnee_01` (Schnee), `tal_01` (Tal); Auswahl `[auswahl] etappe` (ADR 0012, 0013) |
| Streckenentwurf | `python tools/track/generate_stage.py <etappe>` (Abschnittsliste → Curve3D, Stützpunkte alle 4 m, Treueprüfung „TREUE: …“ mit Warnung bei abgeflachten Kuppen), danach im Editor editierbar (ADR 0005 Nachtrag) |
| Menüs | Startszene `scenes/main_menu.tscn` (`MainMenu`: Etappenwahl ◀/▶ mit Länge/Bestzeit, Etappe starten → `CarSelectMenu` (3D-Vorschau, Eigenschaften, Lackierungen) → Rennen; Einstellungen; Beenden); `scripts/ui/settings_menu.gd` (`SettingsMenu`) für Haupt- **und** Pausenmenü; Look über `scripts/ui/ui_style.gd` |
| Rennen | `scenes/race.tscn` (`Race`): Countdown, Zeit, Zwischenzeiten, Reset +3 s, Bestzeit in `user://bestzeiten.cfg`, Pause → Einstellungen/Hauptmenü |
| Bestzeit-Geist | `scripts/race/ghost_data.gd` (`GhostData`: 10 Hz Position + Quaternion, Interpolation, Datei `user://geister/<Etappe>__<auto>.geist`), `ghost_car.gd` (`GhostCar`: halbtransparent, ohne Kollision); Schalter `[geist] anzeigen` (ADR 0009) |
| Pace Notes | `scripts/race/pace_notes.gd` (`PaceNotes`: Kurven Stufe 6…1/Haarnadel, „lang“, Kuppe/Senke aus der Mittellinie), Symbole `scripts/ui/pace_icon.gd` (`PaceIcon`), HUD-Panel oben mittig; Schalter `[hud] pacenotes` (ADR 0010) |
| Partikel | `scripts/vehicle/car_effects.gd` (`CarEffects`): Staub je Rad nach Untergrund (`Surfaces` „dust“), Landestaub, Ausblenden nahe der Kamera; `Car.wheel_states()`, Signale `landed`/`impact` (ADR 0011) |
| Ton | `scripts/audio/`: `EngineSynth` (Motor), `TireSynth` (Reifen), `Sfx` (Effekte), `CarAudio` (Knoten), `AudioSetup` (Busse Motor/Effekte) – alles synthetisch (ADR 0011) |
| Kamera | `scripts/camera/camera_rig.gd` (`CameraRig`): Verfolger / Cockpit (Kabine ausgeblendet, Maus = Umsehen) |
| HUD | `scripts/ui/hud.gd` (`Hud`): Zeit, Bestzeit, Strafzeit, Fortschritt, Tacho/Gang/Untergrund, Meldungen, **Bedienungshilfe** (Seitenleiste rechts, Tasten live, `H`/`F1`), Pausenmenü |
| Handy-Beifahrer | `scripts/codriver/`: `CoDriverServer` (HTTP auf `TCPServer`, nur private Adressen + Sitzungs-Token, `/`, `/api/etappe`, `/api/status`, `POST /api/signal`), `CoDriverPage` (mobile Seite), `QrCode` (QR per Code); Anzeige `scripts/ui/codriver_panel.gd` im Hauptmenü + Pausenmenü; Schalter `[beifahrer] aktiv`, Standard aus (ADR 0014) |
| Eingabe | `scripts/core/input_setup.gd` – Aktionen zur Laufzeit (gas, bremse, links, rechts, handbremse, kamera, zuruecksetzen, hilfe, neustart; `pause` = Esc fest), je zwei Tasten-Plätze, Anzeige-Namen |
| Einstellungen | `scripts/core/settings.gd` (`Settings`, statisch): `user://settings.cfg` – Tastenbelegung, Seitenleiste, Fahrzeug-/Lackierungswahl `[auswahl]`, Geist `[geist]`, Pace Notes, Lautstärken `[audio]`, Beifahrer `[beifahrer]`; Tausch bei Konflikten; Menü zweispaltig (ADR 0007–0014) |
| Look | `scripts/core/toon.gd` – Toon-Diffuse + Inverted-Hull-Kontur; Blender-Materialnamen als Schnittstelle (ADR 0006) |

**Tests** (im Hauptordner, Godot-Konsole):
- `GODOT_MCP_RUNTIME=0 ..\godot\Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 120 --path . res://tests/run_tests.tscn` (353 Prüfungen inkl. Tastenbelegung, Seitenleiste, Menüs, Fahrzeugauswahl, Bestzeit-Geist, Pace Notes, Etappenkatalog/-wahl, Plan (Kuppen/Kurven/Untergrund/Bestzeit/Geist) und Aufbau je Etappe, Partikel + Ton, QR-Code, Beifahrer-Server)
- `… res://tests/autopilot.tscn -- auto=kompakt|turbo [etappe=wald_01|wueste_01|schnee_01|tal_01] [geist=user://x.geist] [beifahrer=<port>]` – Autopilot fährt die Etappe ins Ziel (Fahrbarkeit; Kurventempo nach Grip), optional als Geist gespeichert; mit `beifahrer=` (ohne `--fixed-fps`, Echtzeit) läuft der Beifahrer-Server auf 127.0.0.1 mit, Adresse im Log („BEIFAHRER http://…“).

## 4. Projektstruktur
```
Rally/
├── addons/godot_mcp_toolkit/   # MCP-Plugin (nicht verändern)
├── assets/models/{autos,deko}/ # GLBs aus Blender-Skripten (make_car.py, make_props.py)
├── data/{cars,stages}/         # Fahrzeugdaten (.tres), Etappen-Mittellinien (Curve3D)
├── scenes/race.tscn            # Hauptszene; scenes/stages/ = Etappen
├── scripts/{vehicle,track,race,camera,ui,core,audio,codriver}/
├── tests/                      # run_tests.tscn, autopilot.tscn
├── tools/blender/              # Blender-Python-Skripte (Asset-Erzeugung)
├── tools/track/                # Streckengenerator
├── tools/projektende/          # Video, Diagramme, Transkript, Präsentation (siehe unten)
├── docs/adr/                   # Architecture Decision Records
├── docs/SESSION_LOG.md         # fortlaufendes Sitzungsprotokoll
├── docs/screenshots/            # Standbilder (aus make_video.sh)
├── docs/projektende/           # Abschlussunterlagen
├── docs/download/              # Spielanleitung (PDF/ODT) zum Herunterladen; Quelle docs/SPIELANLEITUNG.md
├── docs/readme/                # Banner + GIF fürs README
├── Bilder Anfang/              # Referenzbilder des Vorbilds – NICHT im Repo (.gitignore)
└── CLAUDE.md
```

### Projektabschluss-Unterlagen neu erzeugen
Im Hauptordner (Git Bash), Reihenfolge:
1. `bash tools/projektende/make_media.sh` – Geist-Datei + Handy-Screenshots (Echtzeit, ~3 min)
2. `bash tools/projektende/make_video.sh [clip …|schnitt]` – Showcase-Clips (`tests/showcase.tscn`), Schnitt,
   Screenshots. Fenster 1280×720 (größer als der Bildschirm → HUD fehlt im Bild).
3. `node tools/projektende/diagrams.js` · `node tools/projektende/make_transcript.js` ·
   `node tools/projektende/make_presentation.js` (Node aus `..\nodejs\`)
   `node tools/projektende/make_manual.js` – Spielanleitung `docs/SPIELANLEITUNG.md` → `docs/download/*.odt/.pdf`
4. Sichtkontrolle: `..\libreoffice\program\python.exe -I tools/projektende/render_pages.py <pdf> build/x`

## 5. Arbeitsregeln für Claude
- Jede Sitzung `docs/SESSION_LOG.md` fortführen: `> **USER:**` / `` `CMD:` `` / `**CLAUDE:**` sauber getrennt.
- Größere Entscheidungen als ADR in `docs/adr/NNNN-titel.md` (Vorlage `0000-vorlage.md`).
- Keine fremden Assets/Logos/Namen übernehmen; Downloads nur nach OK des Users.
- Commits und Pushes nur auf Wunsch des Users.

## 6. Roadmap
1. **Setup** ✔ (2026-12-14)
2. **Konzeptklärung → ADRs 0002–0006** ✔ (0007 Einstellungen folgte) (2026-12-14)
3. **Fahrbarer Prototyp** ✔: 2 Autos (Kompakt FWD, Allrad Turbo), Fahrphysik, Kameras (2026-12-14)
4. **Erste Etappe** „Herbstwald – Etappe 1“ (2,2 km) mit Zeitnahme, Start/Ziel, 3 Checkpoints ✔ (2026-12-14)
5. **Bedienbarkeit** ✔: Hauptmenü, Einstellungsmenü mit Tasten-Umbelegung, HUD-Bedienungshilfe (2026-12-14)
6. **Fahrzeug-/Lackierungsauswahl** ✔ mit 3D-Vorschau, gespeichert (2026-12-14)
   **Bestzeit-Geist** ✔ (Aufzeichnung, Speicherung je Etappe/Auto, Wiedergabe, Schalter) (2026-12-14)
   **Pace Notes im HUD** ✔ (automatisch aus der Mittellinie, Symbole + Text, Schalter) (2026-12-14)
   **Streckengenerator verfeinert** ✔ (Kuppen wie geplant, Aufbau-Test) (2026-12-14)
   **Staub + synthetischer Ton** ✔ (Untergrund-Partikel, Motor, Reifen, Effekte, Lautstärken) (2026-12-14)
7. **Etappenkatalog + Etappenwahl im Hauptmenü** ✔, **Wüstenpiste – Etappe 1** ✔ (Kaktus, Busch, roter Fels) (2026-12-14)
   **Schnee – Etappe 1** ✔ (Tiefschnee, verschneite Deko) und **Tal – Etappe 1** ✔ (Wiesen, Laubbäume) (2026-12-15)
   *Als Nächstes:* je eine zweite Etappe, drittes/viertes Auto
8. Polishing, Windows-Export
9. *(Priorität 2)* **Handy-Beifahrer im lokalen Netzwerk** ✔ (Karte, Pace Notes, Signal, QR-Code) (2026-12-15)
10. **Projektabschluss** ✔ (2026-12-15): `docs/projektende/` – Transkript (.odt + PDF), Gameplay-Video (.mp4),
    Präsentation (.odp mit Video + PDF), Diagramme; Screenshots in `docs/screenshots/`

## 7. Offene Punkte
- Feintuning der Fahrphysik nach erstem Probefahren durch den User (Werte in `data/cars/*.tres`).
- Drittes/viertes Auto (schwerer Geländewagen), je eine zweite Etappe pro Umgebung.
- Kontur ggf. ergänzend per Post-Processing (ADR 0006), wenn Inverted Hull bei Deko nicht reicht.
