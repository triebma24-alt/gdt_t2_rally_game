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

---

## Sitzung 2b – 2026-12-14 – Bedienungshilfe, Einstellungen & Tastenbelegung

### 2b.1 Auftrag
> **USER:** Erster eigener Fahrtest fühlte sich sehr gut an. Nächster Schritt Bedienbarkeit:
> (1) kompakte, halbtransparente Seitenleiste mit allen wichtigen Tasten im HUD (Gas/Bremse/Rückwärts,
> Lenken, Handbremse, Kamera, Zurücksetzen +3 s, Pause, Hinweis Maus-Umsehen), Tasten dynamisch aus der
> Belegung, ein-/ausblendbar per Taste (`H`/`F1`) und Schalter (Standard an); (2) Einstellungsmenü aus
> Haupt- und Pausenmenü, alle Fahr-/Kameratasten per Tastendruck neu belegen, Konfliktschutz, „Standard
> wiederherstellen“, dauerhaft in `user://settings.cfg`; (3) Headless-Tests, Screenshot-Prüfung bei
> 1920×1080, Doku – danach Rückmeldung vor den nächsten Features.

### 2b.2 Umsetzung
**CLAUDE:** Entscheidungen in **ADR 0007** festgehalten.
- `InputSetup` neu: Standardbelegung mit zwei Plätzen je Aktion, neue Aktion `hilfe` (H/F1), `pause` fest
  auf Esc; Anzeigenamen über das aktuelle Tastaturlayout, deutsche Namen (Leertaste, Strg, Pfeile …).
- `Settings` (statische Klasse): Laden/Speichern `user://settings.cfg`, `assign_key` mit **Tausch** bei
  Konflikten (Meldung im Menü), Schutz für Esc und die einzige Taste einer Aktion, Bereinigung kaputter
  Dateien, `reset_defaults`.
- `SettingsMenu`: Raster Aktion | Taste 1 | Taste 2, Klick → „… Taste drücken“, Rechtsklick leert,
  Esc bricht ab, Schalter „Bedienungshilfe anzeigen“, „Standard wiederherstellen“, „Zurück“.
- `Hud`: Seitenleiste „Steuerung“ rechts mittig (zwischen Fortschrittsbalken und Tacho), Tasten live aus
  der InputMap; ausgeblendet bleibt ein dezenter Hinweis „H / F1: Bedienungshilfe“. Pausenmenü um
  „Einstellungen“ ergänzt, „Beenden“ → „Hauptmenü“. Die alte Hinweiszeile unten links entfällt.
- `MainMenu` als neue Startszene (`scenes/main_menu.tscn`), gemeinsamer Look über `UiStyle`.
- Zielmeldung nennt die Tasten ebenfalls dynamisch.

### 2b.3 Prüfung
`CMD:` `lsp_project_diagnostics` → 16 Skripte, 0 Fehler
`CMD:` `run_tests.tscn` → zunächst 1 Fehler („Pause fest auf Esc“: feste Aktionen wurden auf zwei Plätze
aufgefüllt) → behoben → **TESTS: OK**, später 70 Prüfungen (Laden ohne Datei, Ändern, Tausch,
Esc-Schutz, Leeren, Speichern/Laden, Bereinigung, Standard; Seitenleiste zeigt Umbelegung,
Hilfe-Taste blendet aus und speichert; Menü belegt per Tastendruck um; Fahrtests beider Autos).
Tests nutzen `user://test_settings.cfg`, die echte Datei bleibt unberührt.
`CMD:` `game_start` + Fenster auf 1920×1080 + `runtime_screenshot`: Hauptmenü, Einstellungsmenü,
Rennen mit Seitenleiste, Pausenmenü, Umbelegung live.

**CLAUDE:** Gefundene und behobene Punkte aus der Sichtprüfung:
- Ein simulierter Tastendruck **ohne Tastencode** wurde als „keine Taste“ übernommen (Kamera ohne Taste) →
  solche Ereignisse werden ignoriert, `assign_key` lehnt `KEY_NONE` ab, Aktionen ohne Taste in der Datei
  fallen auf Standard zurück (je ein neuer Test). Spieler-Einstellungen danach auf Standard zurückgesetzt.
- Im Tacho überlappten „Gang 2“ und „Schotter“ → Untergrund rechtsbündig.
- Der eingeschaltete Schalter färbte die ganze Zeile orange → eigener Stil für `CheckButton`.
- Seitenleiste etwas größer gesetzt (19/20 px) für bessere Lesbarkeit bei 1920×1080.

### 2b.4 Stand
Bedienbarkeit fertig. Vorschläge für danach: Auto-/Lackierungswahl, Bestzeit-Geist, Pace Notes im HUD,
Staub + Motorsound, weitere Etappen.

---

## Sitzung 2c – 2026-12-14 – Fahrzeug- und Lackierungsauswahl

### 2c.1 Auftrag
> **USER:** Seitenleiste, Menüs und Tests passen. (1) Die vier Commits nach `origin/main` pushen.
> (2) Fahrzeug- und Lackierungsauswahl vor dem Start: beide Autos (erweiterbar) mit kurzer Übersicht
> der Fahreigenschaften, Lackierungen mit direkter Vorschau, Übernahme ins Rennen (nicht mehr fest in
> `race.tscn`), Auswahl lokal speichern und mit eigener Test-Einstellungsdatei abdecken, Screenshot-
> Prüfung 1920×1080, Doku.

### 2c.2 Push
`CMD:` `git push origin main` → `ab34d38..8952016 main -> main` (ohne Anmeldung)

### 2c.3 Umsetzung
**CLAUDE:** Entscheidungen in **ADR 0008**.
- `CarStats` um `id`, `description`, Bewertungen (Tempo/Beschleunigung/Handling/Drift 1–5) und
  `drive_name()` ergänzt; Werte für „Kompakt 1.6“ (3/3/5/4) und „Allrad Turbo“ (5/5/3/3).
- `CarCatalog` als erweiterbare Fahrzeugliste; `Car.build_model()` für Rennen und Vorschau.
- `Settings`: Abschnitt `[auswahl]` (auto, lackierung), `select_car()`, `selected_stats()`, Prüfung
  ungültiger Werte; „Standard wiederherstellen“ (Steuerung) behält die Fahrzeugwahl.
- `CarSelectMenu`: drehende 3D-Vorschau (eigene Welt), ◀/▶-Wechsel, Antrieb · Höchstgeschwindigkeit ·
  Gewicht, Beschreibung, Bewertungsbalken, Lackierungsfelder; „Zurück“ / „Etappe starten“.
- Hauptmenü: „Etappe starten“ öffnet die Auswahl; Untertitel zeigt die aktuelle Wahl.
- `race.tscn` enthält kein Auto mehr – `Race` nutzt die gespeicherte Auswahl.

### 2c.4 Prüfung
`CMD:` `lsp_project_diagnostics` → 18 Skripte, 0 Fehler
`CMD:` `run_tests.tscn` → **TESTS: OK, 91 Prüfungen** (neu u. a.: Standardwahl ohne Datei, Katalog-
Vollständigkeit, Speichern/Laden, Begrenzung, unbekanntes Auto, kaputte Datei, Rennen übernimmt Auto +
Lackfarbe, Menü zeigt/speichert Auswahl, Vorschau-Farbe, Start-Button).

**CLAUDE:** Der Headless-Modus meldete bei jedem Tastennamen „Not supported by this display server“
(Tastaturlayout-Abfrage, schon seit 2b) → im Headless-Modus übersprungen, Log jetzt sauber.
`CMD:` Screenshots 1920×1080 (Auswahl Kompakt/Turbo, Rennen mit Turbo „Weiß-Rot“).
Gefunden und behoben: Bei der gewählten Lackierung überdeckte der weiße Auswahlrahmen den
Akzentstreifen (bei „Weiß-Rot“ unkenntlich) → Rahmen und Farbfeld getrennt, Auswahl orange markiert,
Text „Gewählt: …“; Vorschau-Kamera näher gesetzt (erster Versuch zu nah → Mittelwert).
Die Auswahl überdauerte den Spielneustart; die Test-Auswahl wurde danach in der echten
`settings.cfg` wieder auf „Kompakt 1.6 / Feuerrot“ gesetzt.
Beim Doku-Update brach das Ersetzungsskript an einer abweichenden `CLAUDE.md`-Zeile ab (nur ADR 0008
committet) → Zeile geprüft, Rest nachgezogen.

### 2c.5 Stand
Fahrzeugauswahl fertig. Nächste Kandidaten: Bestzeit-Geist, Pace Notes im HUD, Staub + Motorsound,
weitere Etappen, drittes Auto (Geländewagen).

---

## Sitzung 2d – 2026-12-14 – Bestzeit-Geist

### 2d.1 Auftrag
> **USER:** (1) Die sechs Commits nach `origin/main` pushen. (2) Bestzeit-Geist: Position/Ausrichtung
> während eines gültigen Laufs aufzeichnen, mit der Bestzeit je Etappe und Fahrzeug speichern; bei
> vorhandener Bestzeit halbtransparentes Geisterfahrzeug ohne Kollision abspielen; Schalter (Standard an);
> Headless-Tests für Aufzeichnen, Speichern/Laden, Abspielen; Screenshot im Rennen; Doku.

### 2d.2 Push
`CMD:` `git push origin main` → `8952016..f7409c0 main -> main` (ohne Anmeldung)

### 2d.3 Umsetzung
**CLAUDE:** Entscheidungen in **ADR 0009**.
- `GhostData`: 10 Hz, 7 Floats je Probe (Position + Quaternion), Interpolation (lerp/slerp), Binärdatei
  mit Kennung + Version; beschädigte, fremde, veraltete oder unvollständige Dateien → kein Geist.
- `Race`: zeichnet jeden Lauf auf; bei neuer Bestzeit `user://geister/Herbstwald_Etappe_1__<auto>.geist`;
  lädt den Geist nur, wenn seine Zeit zur gespeicherten Bestzeit passt; spielt ihn zur Fahrzeit ab.
  Pfade für Tests umleitbar (`best_path`, `ghost_dir`).
- `GhostCar`: gleiches Modell mit einem unbeleuchteten, halbtransparenten blauen Material, kein
  Physik-Körper, schwebendes Schild „Bestzeit …“, nahe Spieler/Kamera stärker ausgeblendet.
- Schalter „Bestzeit-Geist“ in `settings.cfg` (`[geist] anzeigen`, Standard an) im Einstellungsmenü und in
  der Fahrzeugauswahl; Schalter zeigen ihren Zustand jetzt als Text („…: An“ orange / „…: Aus“).
- Autopilot: `geist=<pfad>` speichert die Fahrt als Geist (für Sichtprüfungen).

### 2d.4 Prüfung
`CMD:` `lsp_project_diagnostics` → 20 Skripte, 0 Fehler
`CMD:` `run_tests.tscn` → **TESTS: OK, 124 Prüfungen**, Log ohne `ERROR` (neu: 33 Geist-Prüfungen –
Abtastung, Interpolation von Position/Ausrichtung, Speichern/Laden, kaputte/veraltete/fehlende Dateien,
Lauf → Geist zur Bestzeit, nächster Versuch zeigt Geist synchron, keine Kollision, halbtransparent,
langsamer Lauf behält alten Geist, Schalter aus, getrennt je Fahrzeug, Schalter in beiden Menüs).
`CMD:` Autopilot Kompakt mit `geist=` (1:31.91, 920 Proben) und Turbo (1:24.02) im Ziel.

**CLAUDE:** Gefundene Probleme:
- Test „beschädigte Datei“: `get_var` meldete einen Engine-Fehler → Dateikennung „RGST“ vorangestellt.
- Erwartete Fahrstrecke im Test zu hoch angesetzt (Auto beschleunigt in 2 s nur ~8 m) → Erwartung angepasst.
- Headless „material is null“ beim Geist → Toon-Oberflächenmaterialien des Modells entfernt, nur ein Material.
- Live konnte `execute_code` keine Klassen laden → `Race.use_ghost_file()` ergänzt.

`CMD:` Screenshots 1920×1080 im Rennen mit Autopilot-Geist: Geist fährt blau-halbtransparent voraus,
Schild „Bestzeit 01:31.91“ lesbar; am Start überlagern sich Geist und Spieler ohne Kollision.
Korrigiert: Geist zu blass und Schild zu klein → kräftigeres Blau, Schild in fester Bildschirmgröße;
Geist zwischen Kamera und Spieler füllte groß das Bild → nahe der Kamera ausgeblendet. Einstellungsmenü
und Fahrzeugauswahl mit Schalter geprüft. Prüfdatei `autopilot_kompakt.geist` danach gelöscht.
Hinweis: Die vorhandene Bestzeit (2:04.43, Kompakt) stammt aus der Zeit vor dem Geist – ihr Geist entsteht
mit der nächsten neuen Bestzeit.

### 2d.5 Stand
Bestzeit-Geist fertig. Nächste Kandidaten: Pace Notes im HUD, Staub + Motorsound, weitere Etappen,
drittes Auto.

---

## Sitzung 2e – 2026-12-14 – Pace Notes im HUD

### 2e.1 Auftrag
> **USER:** (1) Die neun Commits nach `origin/main` pushen. (2) Nächster Baustein: Pace Notes im HUD
> (Symbole/Text für Kurven, Kuppen, Senken aus der Path3D-Strecke) – oder alternativ Partikel + Motorsound.
> Schlicht, gut lesbar, ohne Sprachausgabe; Headless-Tests, Screenshot 1920×1080, Doku.

### 2e.2 Push
`CMD:` `git push origin main` → `f7409c0..8902be2 main -> main` (ohne Anmeldung)

### 2e.3 Umsetzung
**CLAUDE:** Pace Notes gewählt (Kern laut ADR 0003, nutzt die vorhandene Mittellinie). Entscheidungen in **ADR 0010**.
- `PaceNotes`: Krümmung alle 2 m, geglättet; Kurven mit Richtung, Stufe 6…1/Haarnadel, „lang“;
  Kuppen/Senken aus der Höhen-Krümmung, Flanken-Gegenstücke unterdrückt; `upcoming()` für die Anzeige.
- `PaceIcon`: gezeichnete Symbole (Pfeil mit stufenabhängiger Biegung, Buckel, Mulde), enge Kurven orange.
- HUD-Panel oben mittig: Symbol + „Rechts 4“ + „in 90 m“/„jetzt“, rechts klein „danach“ mit der
  Folgenote; ab 260 m vor der Note sichtbar.
- Schalter „Pace Notes (Kurven, Kuppen) im Rennen“ im Einstellungsmenü (`[hud] pacenotes`, Standard an).

### 2e.4 Prüfung
`CMD:` `run_tests.tscn` → **TESTS: OK, 161 Prüfungen**, Log ohne `ERROR` (neu 37: Gerade/flacher Knick
ohne Note, Stufen für R40/R12/R120/R70, Haarnadel, „lang“, Kurveneingang + Winkel, Kuppe/Senke an
der richtigen Stelle ohne Flanken-Notes, sanfte Welle ohne Note, `upcoming`, echte Etappe, HUD-Text/
Entfernung/Folgenote/Ausblenden, Schalter + Speicherung + Standard).

**CLAUDE:** Gefundene Probleme:
- Auf `wald_01` zuerst keine einzige Kuppe: Die Mittellinie hat nur alle ~24 m einen Stützpunkt, die
  definierten Kuppen sind im fahrbaren Verlauf ~5× flacher (0,007/m statt 0,035/m) → Schwelle physikalisch
  begründet auf 0,005/m gesenkt (≈ 4,5 m/s² bei 108 km/h). Ergebnis: Kuppe bei 556 m, Senke bei 1308 m
  (die definierte Kuppe bei 1330 m ist durch die grobe Stützung zur Mulde geworden – Generator-Thema).
- Fast jede Kurve hieß „lang“ (Länge inkl. Glättung gemessen) → „lang“ erst ab 110 m oder 110°.
- Testkurven ohne Höhen-Normalen erzeugten Engine-Warnungen → `up_vector_enabled = false`.

Etappe `wald_01`: Rechts 4 · Links 2 · Rechts 5 · Kuppe · Links 5 · Rechts 2 lang · Links 3 · Rechts 4 ·
Senke · Rechts 3 · Links 4 · Rechts 5 · Rechts 2 · Links 4 (12 von 13 definierten Kurven; L25°/R250 liegt
bewusst unter der Schwelle) – Stufen passen zu den Radien der Streckendefinition.

`CMD:` Screenshots 1920×1080: Start („Rechts 4 · in 90 m“, danach „Links 2“ orange), vor der Kuppe
(„Rechts 5 · jetzt“, danach „Kuppe“), Einstellungsmenü mit drei Schaltern (passt, nutzt die Höhe fast ganz).

### 2e.5 Stand
Pace Notes fertig. Nächste Kandidaten: Staub-/Untergrund-Partikel + synthetischer Motorsound, feinere
Stützpunkte im Streckengenerator (Kuppen), weitere Etappen, drittes Auto.

---

## Sitzung 2f – 2026-12-14 – Feinere Mittellinie im Streckengenerator

### 2f.1 Auftrag
> **USER:** (1) Die drei Commits nach `origin/main` pushen. (2) Streckengenerator überarbeiten: feinere
> Stützpunkte/Höhen-/Kurvenauflösung, Kuppen und Senken auf der Herbstwald-Etappe wie geplant (nicht
> abgeflacht oder gekippt), Deko/Zäune/Tore dürfen nicht aus dem Tritt geraten; Pace-Notes-Erkennung und
> Tests prüfen/anpassen; alle Headless- und Autopilot-Tests, Screenshots 1920×1080, Doku.

### 2f.2 Push
`CMD:` `git push origin main` → `8902be2..adde7fa main -> main` (ohne Anmeldung)

### 2f.3 Analyse
**CLAUDE:** Messung der fertigen Bezier-Kurve gegen die Rohlinie zeigte zwei Ursachen:
1. Kontrollpunkte nur alle 24 m → geplante Kuppen nur zu 21 / 8 / 6 % ausgeprägt.
2. Rohpunkte in Kurven nicht exakt 2 m auseinander, Höhen aber nach „Index × 2 m“ vergeben → Kuppen
   verrutschten entlang der Strecke (erste Messung war dadurch selbst verfälscht).

### 2f.4 Umsetzung
- `generate_stage.py`: gleichmäßiges Umtasten (2 m waagerecht), Kontrollpunkte alle 4 m (550 statt 92),
  eingebaute Treueprüfung (Lage/Höhe/Kuppen-Ausprägung, Warnung unter 90 %).
  `CMD:` `python tools/track/generate_stage.py wald_01` → `TREUE: Lage max 0.05 m, Höhe max 0.02 m,
  Kuppen-Ausprägung 100 %, 99 %, 97 %` (Vergleich 6 m: 95/96/93 %, 24 m: 21/8/6 %).
- Pace-Notes-Erkennung unverändert; Etappen-Test erwartet jetzt alle drei geplanten Kuppen (angesagt bei
  562 / 1334 / 2056 m), keine Zusatz-Kuppen, keine Flanken-Senken. Die frühere „Senke bei 1308 m“ ist weg.
- Neuer Test „Etappen-Aufbau“: Gelände unter der Fahrbahn, Querneigung, Tore auf der Mittellinie, Zäune
  am Kurvenrand auf dem Gelände, Bäume/Felsen mit Abstand zur Fahrbahn, Bäume auf dem Gelände.
  Befund: Bäume kamen über das 5-m-Geländeraster bis ~3,5 m zu nah an die Straße → `StageBuilder`
  misst nahe der Fahrbahn exakt zur Mittellinie (nächster Stamm jetzt 9,1 m von der Mitte).
- Hinweis: Im Headless-Modus liefert `MultiMesh.get_instance_transform` nur Nullen → Test prüft die
  Kollisionskörper (gleiche Stellen).

**CLAUDE (Fehler):** Ein Diagnose-Schritt lief ohne `cd` in den Worktree, schrieb `tests/run_tests.gd`
direkt im Hauptordner und committete dort (`b52a2e9`, nur DEBUG-Ausgaben). Behoben ohne Zurücksetzen:
Merge `-s ours` im Worktree (Stand ohne DEBUG gilt), danach wieder Fast-Forward. Künftig jeder Befehl mit
absolutem Worktree-Pfad.

### 2f.5 Prüfung
`CMD:` `run_tests.tscn` → **TESTS: OK, 171 Prüfungen**, Log ohne `ERROR`
`CMD:` Autopilot → Kompakt 1:34.33, Turbo 1:27.24, je 0 Resets (vorher 1:31.91 / 1:24.02 – Kuppen
bremsen, Strecke 6 m länger)
`CMD:` Screenshots 1920×1080: Anfahrt auf die Kuppe bei 562 m (Straße steigt, HUD „Rechts 5 · jetzt“,
danach „Kuppe“), am Scheitel (Straße fällt dahinter ab, Checkpoint-Tor steht sauber auf der Kuppe).

### 2f.6 Stand
Streckengenerator verfeinert. Nächster Baustein laut User: Staubpartikel und Motorsound.

---

## Sitzung 2g – 2026-12-14 – Staub-Partikel und synthetischer Ton

### 2g.1 Auftrag
> **USER:** (1) Die sieben Commits nach `origin/main` pushen. (2) Staub-/Untergrund-Partikel an den Rädern
> (Driften, Rutschen, dezent bei Landungen, ohne Sicht zu blockieren) und synthetischer Motorsound
> (Drehzahl, Gas/Last, Gangwechsel, Tempo) plus Effekte (Reifen/Drift, Zaun-/Felskontakt, Reset/Ziel),
> Lautstärke-Option; Headless-Tests, Prüfung im Spiel/Screenshot/Log, Doku.

### 2g.2 Push
`CMD:` `git push origin main` → `adde7fa..3ed2d93 main -> main` (ohne Anmeldung)

### 2g.3 Umsetzung
**CLAUDE:** Entscheidungen in **ADR 0011**.
- `Car`: `wheel_states()`, Signale `landed` (nach ≥ 0,18 s Flug) und `impact` (Hindernis-Metadatum an
  Zäunen, Baumstämmen, Felsen im `StageBuilder`); Handbremse zählt als Schleifen der Hinterräder.
- `CarEffects`: GPU-Partikel je Rad, Farbe/Deckkraft je Untergrund (Asphalt keiner), Staubring bei
  Landungen, weiche Wolke aus Verlauf, Ausblenden nahe der Kamera.
- `EngineSynth`, `TireSynth`, `Sfx`, `CarAudio`, `AudioSetup`: Motor (Zündfrequenz + Obertöne, Last,
  Glättung, Schaltpause), Reifen (Knirschen/Rascheln/Quietschen), Effekte (Anprall, Landung, Reset,
  Countdown 3·kurz + LOS, Ziel, Bestzeit-Fanfare); Busse Motor/Effekte.
- Einstellungen: Gesamt/Motor/Effekte 0–100 % (`[audio]`, Standard 80 %); Menü **zweispaltig**
  (links Steuerung, rechts Anzeige + Ton), weil einspaltig die Höhe ausgereizt war.

### 2g.4 Prüfung
`CMD:` `lsp_project_diagnostics` → 28 Skripte, 0 Fehler
`CMD:` `run_tests.tscn` → **TESTS: OK, 216 Prüfungen**, Log ohne `ERROR` (neu 45: Effektklänge ohne
Übersteuerung, Motor-Tonhöhe per Goertzel bei 1500/6000 U/min, Last lauter, Drehzahl geglättet, keine
Knackser, Reifen still/knirschend/quietschend, Staub-Formel je Untergrund/Tempo/Luft, im Rennen:
Countdown-Töne, Leerlauf/Gas, Schaltpause, Drift → Staub in Untergrundfarbe + Reifengeräusch, Kamera-
Ausblendung, Reset-Ton, kein Staub im Stand, Sprung aus 3 m → Landung + Staub + Ton, Fahrt gegen
Hindernis-Wand → Anprall + Ton, Ziel-Fanfare, Lautstärken/Busse/Speichern/Fehlwerte/Standard, Regler im
Menü, Menü passt auf 1920×1080).
`CMD:` Autopilot → Kompakt 1:34.33, Turbo 1:27.23, 0 Resets (unverändert).

**CLAUDE:** Gefunden und behoben: Generator-Player starteten vor dem Einhängen in den Szenenbaum
(„Playback can only happen when a node is inside the scene tree“) → `autoplay`.

`CMD:` Im laufenden Spiel (1920×1080): ungelenkte Fahrt in die erste Kurve → Baum, erkannt als
`aufprall_hart`, Motor ~4000 U/min, Reifen-/Staub-Emitter aktiv; gezielter Handbremsen-Drift auf Schotter
→ bräunliche Staubwolken hinter den Rädern, Sicht frei; Pausen-Einstellungen zweispaltig mit drei
Lautstärke-Reglern. Laufzeit-Log ohne Fehler/Warnungen. (Hinweis zum Testen: Ein Auto ohne
Spielersteuerung behält nach dem Countdown `brake_input = 1` – für Skripttests vorher zurücksetzen.)
Gehört werden konnte der Klang hier nicht – bitte beim Probefahren auf Lautstärke/Charakter achten.

### 2g.5 Stand
Staub und Ton fertig. Nächste Kandidaten: weitere Etappen/Umgebungen, drittes Auto, Feintuning der
Klänge nach Probehören.

---

## Sitzung 2h – 2026-12-14 – Etappenwahl und Wüstenpiste

### 2h.1 Auftrag
> **USER:** (1) Die vier Commits nach `origin/main` pushen. (2) Nächsten Baustein für den Rally-Kern bauen
> (z. B. weitere Etappen/Umgebungen oder Fahrzeuge) mit Headless-/Autopilot-Tests, Prüfung im Spiel
> (Screenshot 1920×1080, Log) und Doku.

### 2h.2 Push
`CMD:` `git push origin main` → `3ed2d93..541fb33 main -> main` (ohne Anmeldung)

### 2h.3 Umsetzung
**CLAUDE:** Gewählt: zweite Umgebung **Wüste/Schotter** plus Etappenwahl (ohne Auswahl wäre eine zweite
Etappe nicht spielbar). Entscheidungen in **ADR 0012**.
`CMD:` `blender -b --factory-startup --python tools/blender/make_props.py -- assets/models/deko kaktus busch_trocken fels_rot`
→ drei neue GLBs (Wald-Objekte unverändert; Skript nimmt jetzt optional Objektnamen).
`CMD:` `python tools/track/generate_stage.py wueste_01` → 2188 m, Treue 100 % an allen fünf Kuppen.
- `StageCatalog`, `Settings.select_stage`, `Race` lädt die gewählte Etappe, Hauptmenü ◀/▶ mit Umgebung,
  Länge, Bestzeit, Beschreibung und passendem Hintergrund.
- `StageBuilder`: Bodendecker ohne Kollision, `rock_radius`, Randschürze.

### 2h.4 Prüfung
`CMD:` `run_tests.tscn` → erst 3 Fehler im Wüsten-Aufbau:
- Zäune/Bäume unter festen Mindestzahlen des Waldes → Mindestzahlen relativ zur Etappe.
- Gelände bis 0,79 m unter der Fahrbahn an der Kuppe bei 1180 m (5-m-Raster bildet spitze Kuppe nicht
  ab) → Kuppen etwas runder (0,68 m), Fahrbahn bekommt eine Randschürze, Test unterscheidet jetzt
  „Gelände ragt durch“ (Fehler) und „liegt darunter“ (≤ 1 m, Schürze deckt).
→ **TESTS: OK, 252 Prüfungen**, Log ohne `ERROR` (neu: Katalog/Szenen/Titel/Längen, Auswahl speichern/
laden/Fehlwert/Standard, Rennen lädt Auswahl, Wüsten-Untergründe, alle fünf Sprungkuppen + 8 Kurven
angesagt, Bestzeit je Etappe getrennt, Hauptmenü ◀/▶ zyklisch + Hintergrund, Aufbau für beide Etappen,
Bodendecker ohne Kollision, Hindernis-Markierung).
`CMD:` Autopilot: Wüste Kompakt 1:39.14 / Turbo 1:28.98, Wald Kompakt 1:34.33 / Turbo 1:27.51, je 0 Resets.
`CMD:` Im Spiel (1920×1080): Hauptmenü mit Etappenwahl, Wechsel zur Wüste (Hintergrund blau/sand);
Rennen in der Wüste mit Kakteen, roten Felsen, Büschen, Sandstaub; Zaunanprall und Landung nach der
Kuppe erkannt (Töne `aufprall_hart`, `landung`). Laufzeit-Log ohne Fehler/Warnungen.
Hinweis: Die Prüfung im Spiel hat die Etappenwahl in der echten `settings.cfg` auf die Wüste gesetzt.

### 2h.5 Stand
Zwei Umgebungen spielbar und wählbar. Nächste Kandidaten: Schnee, Tal, zweite Etappen, drittes Auto.

---

## Sitzung 2i – 2026-12-15 – Schnee und Tal

### 2i.1 Auftrag
> **USER:** Nacheinander (1) „Schnee – Etappe 1“ (`schnee_01`, ~2 km, Schnee-Untergrund mit Grip/Partikeln/
> Reifengeräusch, Winterlicht, verschneite Deko per Blender, kollisionsfreie Bodendecker, Schürze,
> Lageprüfung, eigene Bestzeit/Geist, Pace Notes) und (2) „Tal – Etappe 1“ (`tal_01`, fließende Kurven,
> Wiesen/Schotter, Bäume/Felsen/Zäune, Bodendecker). Tests + Autopilot für neue und bestehende
> Etappen, Prüfung im Spiel, Doku; melden, ob Commits zum Pushen bereitliegen.

### 2i.2 Umsetzung
**CLAUDE:** Entscheidungen in **ADR 0013**.
`CMD:` `blender -b --factory-startup --python tools/blender/make_props.py -- assets/models/deko tanne_schnee fels_schnee zaun_schnee schneehaufen baum_laub busch_gruen`
`CMD:` `python tools/track/generate_stage.py schnee_01` → 1926 m, Kuppen 99/99/100 %
`CMD:` `python tools/track/generate_stage.py tal_01` → 2022 m, Kuppen 100/100 %
- Neuer Untergrund `tiefschnee` neben der Schneepiste; Reifengeräusch „weich“.
- Szenen `schnee_01.tscn`/`tal_01.tscn`, Katalogeinträge mit Menüfarben.
- Tests: `STAGE_PLAN` je Etappe (Kuppen, Kurven, Untergründe, Startuntergrund, eigene Bestzeit und
  Geist-Datei); Aufbau-Prüfung für alle Katalog-Etappen; Menü-Durchlauf über alle Etappen.

### 2i.3 Prüfung
`CMD:` `run_tests.tscn` → erst 1 Fehler: Tal nur 20 Zaunfelder (fast nur weite Kurven) →
`fence_radius = 110` für Weidezäune → **TESTS: OK, 307 Prüfungen**, Log ohne `ERROR`.
`CMD:` Autopilot: Schnee/Turbo zunächst 2 Resets – der Autopilot fuhr Kurven auf Schnee so schnell wie
auf Schotter → Kurventempo ∝ √Grip der Piste (Schotter unverändert). Danach alle 8 Läufe ohne Reset:
Schnee 1:39.52 / 1:29.69, Tal 1:37.63 / 1:21.19, Wald 1:34.33 / 1:27.51, Wüste 1:39.14 / 1:28.98
(Kompakt / Turbo; Wald und Wüste identisch zu vorher).
`CMD:` Im Spiel (1920×1080): Menü „Etappe 3 von 4“ mit Winter-Hintergrund; Schnee: verschneite
Tannen, Schneehaufen, weißer Schneestaub beim Drift, Untergrund „Schnee“; Tal: Wiesen, Laubbäume,
Büsche, Felsen, Rutschen in die Wiese („Gras“). Laufzeit-Logs ohne Fehler/Warnungen.
Hinweis: Die Prüfung im Spiel hat die Etappenwahl in der echten `settings.cfg` auf das Tal gesetzt.

### 2i.4 Stand
Alle vier Umgebungen mit je einer Etappe. Nächste Kandidaten: zweite Etappen, drittes Auto.

---

## Sitzung 2j – 2026-12-15 – Handy-Beifahrer im lokalen Netzwerk

### 2j.1 Auftrag
> **USER:** (1) Die fünf Commits nach `origin/main` pushen. (2) Lokalen Phone Co-Driver bauen: optional
> einschaltbar, schlanker Server im lokalen Netz, Adresse + QR-Code im Spiel; mobile Seite mit Live-Karte,
> Autoposition und nächsten Pace Notes, Antippen = Hinweis im Spiel; nur lokal, sauber beendet, Solo
> unverändert. Headless-Tests, Screenshot der Handy-Ansicht, Log, Doku.

### 2j.2 Push
`CMD:` `git push origin main` → `bfe7f95..20e27a3 main -> main` (ohne Anmeldung)

### 2j.3 Umsetzung
**CLAUDE:** Entscheidungen in **ADR 0014**. Neu: `QrCode`, `CoDriverServer`, `CoDriverPage`,
`CoDriverPanel`; Einstellung `[beifahrer] aktiv` (Standard aus), Schalter im Einstellungsmenü,
QR-Anzeige im Hauptmenü und Pausenmenü, `Race.codriver_hint` + Ton „hinweis“, Autopilot `beifahrer=`,
`MainMenu.codriver_preview_local` (Sichtprüfung nur auf 127.0.0.1, ohne Firewall-Abfrage).

### 2j.4 Prüfung
`CMD:` `run_tests.tscn` →
- 1. Lauf: 1 Fehler + ERROR-Zeilen: (a) zu lange Anfrage kam ohne 413 an – der Server schloss mit
  ungelesenen Bytes (TCP-RST verwirft die Antwort) → Anfrage vollständig abholen, nur begrenzt puffern;
  (b) Test-Client las nach dem Trennen weiter → nur lesen, solange verbunden.
- Sichtprüfung im Spiel: QR-Anzeige lag über dem Einstellungsmenü bzw. ragte im Pausenmenü über den
  Bildrand → Anzeige folgt der Sichtbarkeit ihres Menüs, wächst nach links; zwei Tests ergänzt.
→ **TESTS: OK, 353 Prüfungen**, keine `ERROR`-Zeilen. Beim Beenden meldet Godot weiterhin einige nicht
freigegebene Audio-Streams aus dem Ton-Baustein (ADR 0011, Effekt-Cache) – unabhängig vom Beifahrer.
`CMD:` Autopilot alle 8 Läufe ohne Reset, Zeiten identisch zu 2i.
`CMD:` `autopilot.tscn -- auto=turbo etappe=schnee_01 beifahrer=18800` (Echtzeit) + eingebauter Browser
im Handyformat 375×812: Karte mit gefahrenem Teil, Toren, Autopfeil; nächste Notes mit Symbol und
Entfernung (z. B. „Rechts 3 jetzt“, „Haarnadel rechts 280 m“ rot), Umschalten auf Fahrtrichtung,
Antippen markiert die Note. Danach „Server beendet“.
`CMD:` Im Spiel (1920×1080): Hauptmenü mit QR-Code + Adresse unten rechts, Einstellungen mit Schalter
„Handy-Beifahrer (lokales WLAN)“, Pausenmenü mit QR-Code rechts. Laufzeit-Log ohne Fehler/Warnungen.
**CLAUDE:** Den QR-Code selbst mit einem Handy zu scannen und die Windows-Firewall-Freigabe im privaten
Netz zu bestätigen, bleibt dem User (Test bindet nur an 127.0.0.1).

### 2j.5 Stand
Alle Gameplay-Bausteine aus ADR 0003 umgesetzt (Priorität 1 + 2). Offen: zweite Etappen, drittes Auto,
Polishing, Windows-Export, Projektabschluss-Dokumente.

---

## Sitzung 2k – 2026-12-15 – Projektabschluss: Transkript, Video, Präsentation

### 2k.1 Auftrag
> **USER:** (1) Die acht Commits nach `origin/main` pushen. (2) Projektabschluss-Unterlagen mit den
> portablen Werkzeugen (LibreOffice, ffmpeg, Node.js), Schwerpunkt Programmierung und Zusammenarbeit mit
> Claude: Sitzungstranskript `.odt` (eigene Formatierung für User-Eingaben, Kommandos/MCP und Claude) mit
> Kontroll-PDF; Gameplay-Video `.mp4` (60–90 s) mit Umgebungen, Autos, Kamera `C`, Drift/Staub/Ton,
> Pace Notes, Geist und Handy-Beifahrer; Präsentation `.odp` mit wenig Text, Diagrammen
> (Programmierung, OOP, Szenenstruktur), ADR-Auszügen 0002–0014, Screenshots, eingebettetem Video und
> Kontroll-PDF. (3) Protokoll + `CLAUDE.md` aktualisieren, committen, pushen.

### 2k.2 Push
`CMD:` `git push origin main` → `20e27a3..c5dd9b2 main -> main` (ohne Anmeldung)

### 2k.3 Werkzeuge
**CLAUDE:** Die Generatoren aus dem Vorgängerprojekt (`spiel/tools/projektende/`) dienten als Vorlage
und wurden für das Rallye Spiel neu geschrieben. Alles ist per Skript reproduzierbar (`tools/projektende/`):
- `tests/showcase.tscn`: Clips mit einfachem Autopilot und gezielten Aktionen (Menü durchblättern,
  Cockpit-Wechsel, Handbremse an engen Kurven, Geist, Beifahrer-Signal, Zieleinfahrt). Nutzt eigene
  `user://showcase_*`-Dateien und ändert nie die echten Einstellungen.
- `make_media.sh`: Geist-Datei (Autopilot Turbo/Tal) und Handy-Screenshots. Dafür läuft der Autopilot in
  Echtzeit mit Beifahrer-Server auf 127.0.0.1 und Headless-Edge mit eigenem Profil.
- `make_video.sh`: Movie Maker (30 fps), Bauchbinden, Handy-Einblendung, Titel/Abspann, ffmpeg-Schnitt,
  Screenshots nach `docs/screenshots/`.
- `diagrams.js`: Klassendiagramm, Szenenbaum, Arbeitsweise, Beifahrer, Werkzeugkette (SVG).
- `make_transcript.js`: `SESSION_LOG.md` → `.odt` + PDF, mit Anhang „ADRs + Commit-Verlauf“.
- `make_presentation.js`: `.odp` mit 19 Folien, SVG-Diagrammen (mit PNG-Ersatz), Video und PDF.
- `render_pages.py`: Seiten/Folien als PNG zur Sichtkontrolle.

### 2k.4 Prüfung und Korrekturen
`CMD:` Kontaktabzüge von Video, Transkript-Seiten und Folien (ffmpeg `tile`, `render_pages.py`)
- Movie Maker mit 1920×1080-Fenster: Das Fenster passte nicht auf den Bildschirm, das Ansichtsfenster
  wurde 1920×1436 groß, Zeit und Tacho fehlten im Bild. Abhilfe: Fenster 1280×720, gerendert wird
  trotzdem in 1920×1080.
- ffmpeg-Filterpfade (`textfile=`) werden von Git Bash nicht umgewandelt: Schnitt im Aufnahmeordner.
- Headless-Edge rendert nicht schmaler als 500 px: Handy-Screenshots in 500×1000 (Faktor 2).
- Drift-Clip zeigte nur eine Gerade: Er startet jetzt automatisch 70 m vor der ersten engen Kurve,
  Handbremse am Kurveneingang. Der Ziel-Clip startet 120 m vor dem Ziel, der Geist-Clip ist länger, und
  die Handy-Einblendung zeigt dieselbe Etappe (Tal).
- Präsentation: Der Kartenschatten erzeugte im PDF doppelten Text, deshalb Karten ohne Schatten; zu
  volle Karten gekürzt; Code-Ausschnitte aus dem echten Code (`car_stats.gd`, `race.gd`,
  `generate_stage.py`).

### 2k.5 Ergebnis
- `docs/projektende/rallye-spiel-transkript.odt` + `.pdf`
- `docs/projektende/rallye-spiel-gameplay.mp4` (86 s, 1280×720, H.264/AAC)
- `docs/projektende/rallye-spiel-praesentation.odp` + `.pdf` (19 Folien, Video eingebettet)
- `docs/projektende/diagramme/*.svg`, `docs/screenshots/*.png`

**CLAUDE:** Noch vom User zu prüfen: die `.odp` in LibreOffice Impress (Video abspielen, Folien im
Vollbild), die `.odt` in Writer (Inhaltsverzeichnis-Links) und der Handy-Beifahrer im echten WLAN
(Firewall-Freigabe nur für private Netzwerke, QR-Code mit dem Handy scannen).

---

## Sitzung 2l – 2026-12-15 – README und Spielanleitung

> **USER:** Beim Repository noch ein README hinzufügen und verschönern, außerdem eine Anleitung, wie man
> das Spiel spielen kann (als Download).

`CMD:` ffmpeg: Banner `docs/readme/banner.png` (Drift-Standbild gespiegelt + Titel), `docs/readme/gameplay.gif`
(4 Szenen aus dem Gameplay-Video, 640 px, 12 fps)

**CLAUDE:** Die Anleitung steht als Markdown in `docs/SPIELANLEITUNG.md` (auf GitHub direkt lesbar) und wird
mit `node tools/projektende/make_manual.js` zur gestalteten Download-Version
`docs/download/Rallye-Spiel-Spielanleitung.odt` + `.pdf` (8 Seiten, Bilder eingebettet). Alle Angaben sind
am Code geprüft: Tastenbelegung (`InputSetup.DEFAULTS`), Pausenmenü, Pace-Note-Stufen, Autos und
Lackierungen, Etappenlängen (gemessen aus den Mittellinien: 2,20 / 2,19 / 1,93 / 2,03 km).
Das README ist neu gestaltet: Banner, Badges, GIF, Spielumfang, Steuerung mit Tasten, Startanleitung,
Download-Kasten für die Anleitung, Klassendiagramm, Entwicklung und Dokumentation.

`CMD:` Sichtkontrolle mit `render_pages.py` → Spaltenbreiten der Tabellen korrigiert (gleiche Stilnamen);
Linkprüfung README/Anleitung → ADR-Link korrigiert.
