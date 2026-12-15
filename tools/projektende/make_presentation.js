// Erzeugt die Abschlusspräsentation als OpenDocument-Präsentation mit eingebettetem Video:
//   docs/projektende/snake-garden-praesentation.odp  (+ Kontroll-PDF snake-garden-praesentation.pdf)
// Aufruf (im Ordner spiel/): node tools/projektende/make_presentation.js
// Voraussetzungen: docs/projektende/snake-garden-gameplay.mp4 (make_video.sh),
//   docs/projektende/snake-garden-klassendiagramm.svg (class_diagram.js), ffmpeg + LibreOffice (portabel).
// Die .odp wird direkt als ZIP geschrieben (eigener kleiner ZIP-Schreiber), weil flaches ODF (.fodp)
// kein Video einbetten kann. Standbilder werden bei jedem Lauf aus dem Gameplay-Video gezogen.
"use strict";
const fs = require("fs");
const path = require("path");
const zlib = require("zlib");
const { execFileSync } = require("child_process");

const ROOT = path.resolve(__dirname, "..", "..");
const TOOLS = path.resolve(ROOT, "..");
const OUT_DIR = path.join(ROOT, "docs", "projektende");
const BUILD = path.join(ROOT, "build", "projektende", "praesentation");
const VIDEO = path.join(OUT_DIR, "snake-garden-gameplay.mp4");
const DIAGRAM = path.join(OUT_DIR, "snake-garden-klassendiagramm.svg");
const ODP = path.join(OUT_DIR, "snake-garden-praesentation.odp");
const FFMPEG = process.env.FFMPEG || path.join(TOOLS, "ffmpeg", "bin", "ffmpeg.exe");
const SOFFICE = process.env.SOFFICE || path.join(TOOLS, "libreoffice", "program", "soffice.com");
const PROFILE = "file:///" + path.join(TOOLS, "libreoffice-profile").replace(/\\/g, "/");

const VERSION = (fs.readFileSync(path.join(ROOT, "project.godot"), "utf8").match(/config\/version="([^"]+)"/) || [])[1] || "?";
const TODAY = new Date().toISOString().slice(0, 10);
const DATE_DE = TODAY.split("-").reverse().join(".");

// ---------------------------------------------------------------------------------------------
// 1. Bildmaterial: Standbilder aus dem Video, Klassendiagramm (SVG + PNG-Ersatzbild)

const FRAMES = {
	titel: 2.5, setup: 7, klassisch: 18, anleitung: 31, neon: 40, nacht: 55, mauer: 72,
};

function prepareMedia() {
	fs.mkdirSync(BUILD, { recursive: true });
	for (const [name, t] of Object.entries(FRAMES)) {
		execFileSync(FFMPEG, ["-v", "error", "-y", "-ss", String(t), "-i", VIDEO, "-frames:v", "1", path.join(BUILD, `${name}.png`)]);
	}
	// PNG-Ersatzbild für Programme ohne SVG-Unterstützung
	execFileSync(SOFFICE, [`-env:UserInstallation=${PROFILE}`, "--headless", "--convert-to", "png", "--outdir", BUILD, DIAGRAM], { stdio: "ignore" });
}

// ---------------------------------------------------------------------------------------------
// 2. Bausteine (Maße in cm; Folie 28 × 15,75 cm = 16:9)

const SW = 28, SH = 15.75;
const esc = (s) => String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
/** Mini-Markdown: `code`, **fett** */
const md = (s) => esc(s)
	.replace(/`([^`]+)`/g, '<text:span text:style-name="TCode">$1</text:span>')
	.replace(/\*\*([^*]+)\*\*/g, '<text:span text:style-name="TBold">$1</text:span>');
const cm = (v) => `${Math.round(v * 1000) / 1000}cm`;
const geo = (x, y, w, h) => `svg:x="${cm(x)}" svg:y="${cm(y)}" svg:width="${cm(w)}" svg:height="${cm(h)}"`;

const P = (style, s) => `<text:p text:style-name="${style}">${md(s)}</text:p>`;
const bullets = (items, style = "PBullet") =>
	`<text:list text:style-name="L1">${items.map((i) => `<text:list-item><text:p text:style-name="${style}">${md(i)}</text:p></text:list-item>`).join("")}</text:list>`;

let shapeNo = 0;
/** Textrahmen; gs = Grafikstil (Rahmen/Füllung/Innenabstand). */
function box(x, y, w, h, content, gs = "grText", extra = "") {
	return `<draw:frame draw:name="Text ${++shapeNo}" draw:style-name="${gs}" ${geo(x, y, w, h)} ${extra}><draw:text-box>${content}</draw:text-box></draw:frame>`;
}
/** Bild mit Alternativtext; fallback = PNG für SVG-Bilder. */
function image(x, y, w, h, file, alt, { fallback, gs = "grImage" } = {}) {
	const img = (f) => `<draw:image xlink:href="Pictures/${f}" xlink:type="simple" xlink:show="embed" xlink:actuate="onLoad" draw:mime-type="${f.endsWith(".svg") ? "image/svg+xml" : "image/png"}"><text:p/></draw:image>`;
	return `<draw:frame draw:name="${esc(alt)}" draw:style-name="${gs}" ${geo(x, y, w, h)}>${img(file)}${fallback ? img(fallback) : ""}<svg:title>${esc(alt)}</svg:title><svg:desc>${esc(alt)}</svg:desc></draw:frame>`;
}
/** Eingebettetes Video (Media/…) mit Vorschaubild. */
function video(x, y, w, h, file, poster, alt) {
	return `<draw:frame draw:name="${esc(alt)}" draw:style-name="grImage" ${geo(x, y, w, h)}>`
		+ `<draw:plugin xlink:href="Media/${file}" xlink:type="simple" xlink:show="embed" xlink:actuate="onLoad" draw:mime-type="application/vnd.sun.star.media">`
		+ `<draw:param draw:name="Loop" draw:value="false"/><draw:param draw:name="Mute" draw:value="false"/>`
		+ `<draw:param draw:name="VolumeDB" draw:value="0"/><draw:param draw:name="Zoom" draw:value="fit"/></draw:plugin>`
		+ `<draw:image xlink:href="Pictures/${poster}" xlink:type="simple" xlink:show="embed" xlink:actuate="onLoad" draw:mime-type="image/png"><text:p/></draw:image>`
		+ `<svg:title>${esc(alt)}</svg:title><svg:desc>${esc(alt)}</svg:desc></draw:frame>`;
}
const rect = (x, y, w, h, gs) => `<draw:rect draw:style-name="${gs}" ${geo(x, y, w, h)}><text:p/></draw:rect>`;

/** Folienkopf: Titel (als Titel-Platzhalter, damit er im PDF-Inhaltsverzeichnis erscheint) + Akzentstrich. */
function head(title, sub) {
	let s = `<draw:frame presentation:class="title" presentation:user-transformed="true" draw:style-name="grText" draw:text-style-name="PTitle" ${geo(1.2, 0.55, 25.6, 1.25)}><draw:text-box>${P("PTitle", title)}</draw:text-box></draw:frame>`;
	s += rect(1.2, 1.86, 2.4, 0.11, "grAccent");
	if (sub) s += box(4.0, 1.68, 22.8, 0.5, P("PSub", sub));
	return s;
}

/** Karte mit Überschrift und Aufzählung/Absätzen. */
function card(x, y, w, h, title, body, gs = "grCard") {
	const content = (title ? P("PCardTitle", title) : "") + (Array.isArray(body) ? bullets(body, "PCardBullet") : P("PCardBody", body));
	return box(x, y, w, h, content, gs);
}

/** Kennzahl-Kachel. */
const stat = (x, y, w, h, big, label) => box(x, y, w, h, P("PStat", big) + P("PStatLabel", label), "grStat");

// ---------------------------------------------------------------------------------------------
// 3. Folien

const slides = [];
const slide = (name, body, master = "Inhalt") => slides.push({ name, body, master });

// 1 – Titel
slide("Titel", [
	image(0, 0, SW, SH, "titel.png", "Titelbild von Snake Garden: Logo, blaue Schlange und Items auf grünem Schachbrett", { gs: "grPlain" }),
	rect(0, 11.35, SW, 4.4, "grBand"),
	box(1.4, 11.65, 25.2, 1.2, P("PCoverTitle", `Projektabschluss · Version ${VERSION}`)),
	box(1.4, 12.85, 25.2, 0.9, P("PCoverSub", "Ein Arcade-Snake in Godot 4.8 – entwickelt im Dialog mit Claude Code")),
	box(1.4, 13.95, 25.2, 0.8, P("PCoverMeta", `Stand ${DATE_DE} · github.com/triebma24-alt/clde_hme`)),
].join(""), "Titel");

// 2 – Projektziel
slide("Projektziel", [
	head("Projektziel und Rahmen"),
	box(1.2, 2.6, 15.2, 11.6, bullets([
		"Moderner, polierter Snake-Klon – **inspiriert** von Google Snake Arcade, aber mit eigenen Grafiken, Klängen und Namen",
		"Engine **Godot 4.8** (GDScript), Renderer „Compatibility“ für alle Plattformen",
		"Steuerung: Tastatur, Maus-Klick, Touch-Swipe, Steuerkreuz am Bildschirm, Gamepad",
		"Entwickelt im Dialog mit **Claude Code**; Zugriff auf Editor und laufendes Spiel über das Godot-MCP-Toolkit",
		"Dokumentation: `CLAUDE.md`, 7 Architekturentscheidungen (ADRs), fortlaufendes Sitzungsprotokoll",
	])),
	card(17.2, 2.7, 4.6, 2.7, "Web", "HTML5, Single-Thread-Export – läuft auf einfachen Hostern", "grCardGreen"),
	card(22.2, 2.7, 4.6, 2.7, "Windows", "x86_64, eine EXE-Datei", "grCardGreen"),
	card(17.2, 5.75, 4.6, 2.7, "Linux", "x86_64, eine ausführbare Datei", "grCardGreen"),
	card(22.2, 5.75, 4.6, 2.7, "Android", "Querformat, APK (arm64 + armv7)", "grCardGreen"),
	box(17.2, 8.8, 9.6, 3.2, P("PNote", "Zielplattformen in der Reihenfolge aus ADR 0007: zuerst Web, Windows und Linux, danach Android.")),
].join(""));

// 3 – Spielumfang
slide("Spielumfang", [
	head(`Spielumfang v${VERSION}`),
	stat(1.2, 2.7, 3.9, 2.85, "5", "Modi, frei kombinierbar"),
	stat(5.35, 2.7, 3.9, 2.85, "8", "Items, einzeln schaltbar"),
	stat(9.5, 2.7, 3.9, 2.85, "3 × 3", "Tempi × Spielfelder"),
	stat(1.2, 5.8, 3.9, 2.85, "3", "Farbschemata"),
	stat(5.35, 5.8, 3.9, 2.85, "4", "Musikstücke (3 CC0)"),
	stat(9.5, 5.8, 3.9, 2.85, "2", "Sprachen: DE, EN"),
	box(1.2, 9.05, 12.2, 5.2, bullets([
		"Highscores getrennt nach Modus-Kombination × Tempo",
		"Tastenbelegung, Lautstärken, Musikstück und Farbschema einstellbar",
		"Flüssige, interpolierte Schlange; Augen folgen dem nächsten Item",
	], "PBulletSmall")),
	image(14.2, 2.7, 12.6, 7.09, "setup.png", "Setup-Menü: Modi, Items, Tempo und Spielfeld auswählen"),
	box(14.2, 9.95, 12.6, 0.7, P("PCaption", "Setup: Modi, Items, Tempo und Spielfeld frei wählen")),
].join(""));

// 4 – Spielszenen
const shots = [
	["klassisch.png", "Klassisch · Garten · Normal", "Spielszene Klassisch im Farbschema Garten"],
	["neon.png", "Portal + Labyrinth „Gänge“ · Neon · Schnell", "Spielszene Portal und Labyrinth im Farbschema Neon"],
	["nacht.png", "Zeitangriff · Nacht · Normal", "Spielszene Zeitangriff im Farbschema Nacht mit Countdown"],
	["mauer.png", "Turbo + Wachsende Mauer · Garten · Schnell", "Spielszene Turbo und Wachsende Mauer mit Steinen"],
];
slide("Spielszenen", [
	head("Spielszenen", "Standbilder aus dem Gameplay-Video"),
	...shots.map(([f, cap, alt], i) => {
		const x = i % 2 ? 14.35 : 4.45, y = i < 2 ? 2.55 : 8.4;
		return image(x, y, 9.2, 5.175, f, alt) + box(x, y + 5.2, 9.2, 0.55, P("PCaption", cap));
	}),
].join(""));

// 5 – Items
const tableRow = (y, cells, header, alt) => cells.map(([x, w, t, mono], i) => box(x, y, w, 1.0,
	`<text:p text:style-name="${header ? "PTh" : mono ? "PTdMono" : "PTd"}">${md(t)}</text:p>`,
	header ? "grTh" : alt ? "grTdAlt" : "grTd")).join("");
const items = [
	["Apfel", "+1 Länge, +1 Punkt – immer aktiv"], ["Goldfrucht", "nur 5 s sichtbar, +5 Punkte"],
	["Chili", "5 s schneller, doppelte Punkte"], ["Eiswürfel", "5 s langsamer"],
	["Schere", "Schlange −3 Glieder (mindestens 3)"], ["Magnet", "8 s: Äpfel in der Nähe kommen zum Kopf"],
	["Geist", "5 s durch den eigenen Körper fahren"], ["Bombe", "Falle: −2 Länge, −3 Punkte, kein Game Over"],
];
slide("Items", [
	head("Items und Anleitung", "nach ADR 0004 – jedes Item einzeln an- und abschaltbar"),
	tableRow(2.7, [[1.2, 3.3, "Item"], [4.55, 8.25, "Wirkung"]], true),
	...items.map(([n, e], i) => box(1.2, 3.75 + i * 1.3, 3.3, 1.25, P("PTdBold", n), i % 2 ? "grTdAlt" : "grTd")
		+ box(4.55, 3.75 + i * 1.3, 8.25, 1.25, P("PTd", e), i % 2 ? "grTdAlt" : "grTd")),
	image(13.6, 2.7, 13.2, 7.43, "anleitung.png", "Anleitung im Spiel mit allen Items, Modi und der Steuerung"),
	box(13.6, 10.25, 13.2, 0.7, P("PCaption", "Die Anleitung im Spiel (Hauptmenü → Anleitung)")),
].join(""));

// 6 – Klassendiagramm
const dW = 23.4, dH = dW * 931 / 1800;
slide("Klassendiagramm", [
	head("Architektur – Klassendiagramm"),
	image((SW - dW) / 2, 2.35, dW, dH, "snake-garden-klassendiagramm.svg",
		"Klassendiagramm: Autoloads oben, Game besitzt SnakeLogic, Views und Hud; SnakeLogic nutzt GameConfig, ItemDefs und MazeLibrary; Views lesen den Zustand",
		{ fallback: "snake-garden-klassendiagramm.png", gs: "grPlain" }),
].join(""));

// 7 – ADR 0003
const flow = ["Eingabe", "InputRouter", "Game (Tick)", "SnakeLogic.step()", "Ereignisse", "Views · HUD"];
slide("ADR 0003", [
	head("ADR 0003 – Logik getrennt von der Darstellung"),
	...flow.map((t, i) => box(1.2 + i * 4.3, 2.55, 3.85, 0.95, P("PPill", t), i === 3 ? "grPillStrong" : "grPill")),
	...flow.slice(1).map((_, i) => box(1.2 + i * 4.3 + 3.85, 2.55, 0.45, 0.95, P("PArrow", "›"))),
	card(1.2, 4.05, 13.0, 10.1, "Entscheidung", [
		"`SnakeLogic` ist ein reines `RefCounted`: Raster, Schlange, Items, Effekte, Punkte und Zufall mit Seed",
		"`step()` rückt genau einen Tick vor und liefert Ereignisse (gegessen, gestorben, Item erschienen …)",
		"`Game` sammelt Zeit und gibt den Views vorherigen und aktuellen Zustand plus Faktor `alpha` – die Bewegung wird interpoliert",
		"Views zeichnen nur; Modi sind Regel-Flags in `GameConfig`, keine Unterklassen",
	]),
	card(14.7, 4.05, 12.1, 4.6, "Verworfen", [
		"Physik-Schlange mit Kollisionsflächen: nicht deterministisch, schwer testbar",
		"Modi als Vererbung: Kombinationen erzeugen eine Klassenexplosion",
	], "grCardGrey"),
	card(14.7, 9.0, 12.1, 5.15, "Konsequenzen", [
		"Logik ohne Szene testbar (67 automatische Tests)",
		"Gleicher Seed + gleiche Eingaben = gleiches Spiel – Grundlage für Demo-Aufnahmen und späteren Online-Modus",
	], "grCardGreen"),
].join(""));

// 8 – ADR 0004 Modi
const modes = [
	["portal", "Portal", "Kein tödlicher Rand: raus am Rand, rein auf der Gegenseite"],
	["maze", "Labyrinth", "Hindernisse, 4 Karten: Säulen, Gänge, Kammern, Rahmen"],
	["turbo", "Turbo", "Mit jedem Apfel wird die Schlange schneller"],
	["time_attack", "Zeitangriff", "So viele Punkte wie möglich in 60 Sekunden"],
	["growing_wall", "Wachsende Mauer", "Jeder Apfel lässt einen Stein erscheinen"],
];
slide("ADR 0004", [
	head("ADR 0004 – Modi als kombinierbare Flags"),
	tableRow(2.7, [[1.2, 4.0, "Flag"], [5.25, 3.9, "Modus"], [9.2, 9.0, "Regel"]], true),
	...modes.map(([f, n, r], i) => tableRow(3.75 + i * 1.05, [[1.2, 4.0, f, true], [5.25, 3.9, n], [9.2, 9.0, r]], false, i % 2)),
	card(18.8, 2.7, 8.0, 5.9, "Kombinierbar", [
		"Keiner gewählt = **Klassisch**",
		"Alle 32 Kombinationen spielbar, z. B. Portal + Labyrinth + Turbo",
	], "grCardGreen"),
	card(18.8, 8.95, 8.0, 5.2, "Highscores (ADR 0005)", [
		"Schlüssel = Modi | Tempo, z. B. `portal+turbo|fast`",
		"Top 10 je Tabelle in `user://highscores.json`",
	]),
	box(1.2, 9.2, 17.0, 4.9, bullets([
		"Modi sind nur Flags in `GameConfig` – `SnakeLogic` fragt sie mit `has_mode()` ab",
		"Tempo: Gemütlich, Normal, Schnell · Spielfelder: 13×11, 17×15, 23×19",
	], "PBulletSmall")),
].join(""));

// 9 – weitere ADRs
slide("Weitere ADRs", [
	head("Weitere Architekturentscheidungen"),
	card(1.2, 2.7, 12.6, 5.5, "ADR 0002 – Renderer und Web", [
		"Renderer „Compatibility“ (OpenGL ES 3 / WebGL 2) für alle Plattformen",
		"Web-Export ohne Threads: keine Spezial-Header nötig, läuft z. B. auf GitHub Pages",
	]),
	card(14.2, 2.7, 12.6, 5.5, "ADR 0005 – Speichern", [
		"`SaveManager`: `user://settings.cfg` und `user://highscores.json`",
		"Im Web landet `user://` automatisch in der IndexedDB des Browsers",
	]),
	card(1.2, 8.6, 12.6, 5.55, "ADR 0006 – Sprache, Grafik, Klang", [
		"DE/EN zur Laufzeit aus einer Schlüsseltabelle (`strings.gd`)",
		"Alle Grafiken per Code gezeichnet, Klangeffekte synthetisiert, Musik CC0",
	]),
	card(14.2, 8.6, 12.6, 5.55, "ADR 0007 – Plattformen und Video", [
		"Erst Web, Windows, Linux – dann Android (Touch, Steuerkreuz)",
		"Gameplay-Video mit Godots Movie Maker, Schnitt mit ffmpeg",
	]),
].join(""));

// 10 – Qualitätssicherung
slide("Qualitätssicherung", [
	head("Qualitätssicherung"),
	stat(1.2, 2.7, 5.6, 3.3, "67", "Logik-Tests, headless in ~5 s – alle bestanden"),
	card(7.3, 2.7, 9.5, 5.4, "Automatisch", [
		"Testszene prüft Regeln, Modi, Items und kompiliert alle Skripte",
		"Autopilot-Demo mit festem Seed: Screenshots und Video reproduzierbar",
	]),
	card(17.3, 2.7, 9.5, 5.4, "Im laufenden Spiel (MCP)", [
		"Spiel aus Claude starten, Screenshot ziehen, Fehlerlog lesen",
		"Einstellungen live umschalten, z. B. alle 4 Musikstücke",
	]),
	card(1.2, 8.5, 12.6, 5.65, "Sichtprüfungen", [
		"Kontaktabzüge der Video-Szenen, gerenderte Seiten von Transkript und Präsentation",
		"Launcher-Icon: Schutzzone für adaptive Android-Icons vermessen",
	]),
	card(14.2, 8.5, 12.6, 5.65, "Exporte", [
		"Web im Browser gespielt, Windows-Build gestartet",
		"APK: Signatur (v2/v3) mit `apksigner`, Manifest mit `aapt2` geprüft",
	]),
].join(""));

// 11 – Export-Status
const exp = [
	["Web (HTML5)", "`index.wasm` 31 MB + `index.pck` 3 MB", "✔ im Browser geladen, Eingabe → Hauptmenü, keine Konsolenfehler", "ok"],
	["Windows", "`SnakeGarden.exe` – 103 MB", "✔ gestartet, Titelbild aufgenommen, Exit-Code 0", "ok"],
	["Linux", "`SnakeGarden.x86_64` – 75 MB", "⚠ erzeugt, ungetestet – kein Linux-Rechner", "warn"],
	["Android", "`SnakeGarden.apk` – 56 MB (Debug)", "⚠ v1.0.0, Signatur v2/v3 geprüft – Gerätetest steht aus", "warn"],
];
slide("Export-Status", [
	head("Export-Status"),
	tableRow(2.7, [[1.2, 3.9, "Plattform"], [5.15, 10.0, "Artefakt"], [15.2, 11.6, "Status"]], true),
	...exp.map(([p, a, s, k], i) => [[1.2, 3.9, p, "grTd", "PTdBold"], [5.15, 10.0, a, "grTd", "PTd"], [15.2, 11.6, s, k === "ok" ? "grOk" : "grWarn", "PTd"]]
		.map(([x, w, t, gs, ps]) => box(x, 3.75 + i * 1.2, w, 1.15, `<text:p text:style-name="${ps}">${md(t)}</text:p>`, gs)).join("")),
	card(1.2, 8.85, 25.6, 2.6, "Stand", `Alle vier Builds am ${DATE_DE} mit \`tools/build/export_all.ps1\` aus Version 1.0.0 neu erzeugt (Web, Windows, Linux als Release, Android als signierter Debug-Build).`, "grCardGreen"),
	box(1.2, 11.8, 25.6, 2.3, bullets([
		"Android-Paket `io.github.triebma24alt.snakegarden`, Querformat, minSdk 24 / targetSdk 36, ohne Berechtigungen",
		"Play Store später: Release-Keystore (nie im Repo) und AAB über Gradle + NDK",
	], "PBulletSmall")),
].join(""));

// 12 – Werkzeugkette
const tools = [
	["Godot 4.8", "Engine, Editor, Exporte, Movie Maker"],
	["Godot-MCP-Toolkit 1.1.2", "Claude ↔ Editor und laufendes Spiel"],
	["Git + GitHub", "Versionierung, Repo clde_hme"],
	["Node.js", "MCP-Server, Web-Testserver, Dokument-Generatoren"],
	["JDK 17 + Android-SDK 36", "APK-Export und Prüfung"],
	["LibreOffice 26.2", "Transkript (.odt), Präsentation (.odp), PDF"],
	["ffmpeg 9.1", "Videoschnitt und Standbilder"],
	["Claude Code", "Planung, Code, Tests, Dokumentation"],
];
slide("Werkzeugkette", [
	head("Werkzeugkette", "portabel unter D:\\Claude\\THG\\claude-projekt\\ – keine Installation in Windows nötig"),
	...tools.map(([t, d], i) => card(1.2 + (i % 4) * 6.45, 2.8 + Math.floor(i / 4) * 4.0, 6.0, 3.55, t, d, i === 7 ? "grCardGreen" : "grCard")),
	box(1.2, 11.0, 25.6, 3.1, bullets([
		"Alle Downloads nur nach Freigabe, mit Prüfsumme (SHA-256 bzw. SHA-1) kontrolliert",
		"Wiederholbar: `make_video.sh`, `make_transcript.js`, `make_presentation.js`, `export_all.ps1`",
	], "PBulletSmall")),
].join(""));

// 13 – Video
const vW = 19.6, vH = vW * 9 / 16;
slide("Gameplay-Video", [
	head("Gameplay-Video"),
	video((SW - vW) / 2, 2.4, vW, vH, "snake-garden-gameplay.mp4", "titel.png", "Gameplay-Video von Snake Garden, 78 Sekunden, mit Musik"),
	box(1.2, 2.4 + vH + 0.2, 25.6, 0.7, P("PCaption", "78 s · 1280×720 · H.264/AAC – Titel, Setup, Klassisch, Anleitung, Portal + Labyrinth, Zeitangriff, Turbo + Mauer")),
].join(""));

// 14 – Fazit
slide("Fazit", [
	head("Fazit und Ausblick"),
	card(1.2, 2.7, 12.6, 11.45, `Erreicht (v${VERSION})`, [
		"Vollständiges Einzelspieler-Snake: 5 Modi, 8 Items, 3 Tempi, 3 Spielfelder",
		"Menüs, Einstellungen, Highscores, DE/EN, Musik und Klangeffekte",
		"Exporte für Web, Windows, Linux und Android",
		"Saubere Trennung von Logik und Darstellung, 67 Tests",
		"Lückenlos dokumentiert: ADRs, Sitzungstranskript, Video",
	], "grCardGreen"),
	card(14.2, 2.7, 12.6, 11.45, "Ausblick", [
		"Android auf einem echten Gerät testen, danach Play-Store-Release",
		"Linux-Build auf einem Linux-Rechner prüfen",
		"v1.x: lokaler 2-Spieler-Modus (abwechselnd und gleichzeitig)",
		"v2.x: Online-Multiplayer über den eigenen Server – die deterministische Logik muss nur Eingaben austauschen",
	]),
].join(""));

// ---------------------------------------------------------------------------------------------
// 4. Stile

const NS = `xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0"
 xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0"
 xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0"
 xmlns:draw="urn:oasis:names:tc:opendocument:xmlns:drawing:1.0"
 xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0"
 xmlns:xlink="http://www.w3.org/1999/xlink"
 xmlns:dc="http://purl.org/dc/elements/1.1/"
 xmlns:meta="urn:oasis:names:tc:opendocument:xmlns:meta:1.0"
 xmlns:svg="urn:oasis:names:tc:opendocument:xmlns:svg-compatible:1.0"
 xmlns:presentation="urn:oasis:names:tc:opendocument:xmlns:presentation:1.0"
 office:version="1.3"`;

const FONTS = `<office:font-face-decls>
 <style:font-face style:name="Liberation Sans" svg:font-family="'Liberation Sans'" style:font-family-generic="swiss"/>
 <style:font-face style:name="Liberation Serif" svg:font-family="'Liberation Serif'" style:font-family-generic="roman"/>
 <style:font-face style:name="Liberation Mono" svg:font-family="'Liberation Mono'" style:font-family-generic="modern" style:font-pitch="fixed"/>
</office:font-face-decls>`;

const COL = { ink: "#1e2a18", muted: "#5b6b52", green: "#2f5a1c", mid: "#4a7c2c", lime: "#aad75a", pale: "#eef6e3", line: "#cfe3b5" };

function gstyle(name, { fill, stroke, strokeW = "0.03cm", pad = "0cm", va = "top", radius, shadow, opacity } = {}) {
	const p = [
		fill ? `draw:fill="solid" draw:fill-color="${fill}"` : `draw:fill="none"`,
		stroke ? `draw:stroke="solid" svg:stroke-color="${stroke}" svg:stroke-width="${strokeW}"` : `draw:stroke="none"`,
		`fo:padding-top="${pad}" fo:padding-bottom="${pad}" fo:padding-left="${pad}" fo:padding-right="${pad}"`,
		`draw:textarea-vertical-align="${va}" draw:auto-grow-height="false" draw:auto-grow-width="false" fo:wrap-option="wrap"`,
		shadow ? `draw:shadow="visible" draw:shadow-offset-x="0.08cm" draw:shadow-offset-y="0.1cm" draw:shadow-color="#1e2a18" draw:shadow-opacity="22%"` : "",
		opacity ? `draw:opacity="${opacity}"` : "",
	].filter(Boolean).join(" ");
	return `<style:style style:name="${name}" style:family="graphic"><style:graphic-properties ${p}/></style:style>`;
}

function pstyle(name, { size = "15pt", color = COL.ink, bold, italic, font = "Liberation Sans", align = "start", mt = "0cm", mb = "0cm", lh = "115%", ml, indent, tab } = {}) {
	const pp = [`fo:text-align="${align}"`, `fo:margin-top="${mt}"`, `fo:margin-bottom="${mb}"`, `fo:line-height="${lh}"`,
		ml ? `fo:margin-left="${ml}"` : "", indent ? `fo:text-indent="${indent}"` : ""].filter(Boolean).join(" ");
	const tp = [`style:font-name="${font}"`, `fo:font-size="${size}"`, `fo:color="${color}"`,
		bold ? `fo:font-weight="bold"` : "", italic ? `fo:font-style="italic"` : "", `fo:language="de" fo:country="DE"`].filter(Boolean).join(" ");
	const tabs = tab ? `<style:tab-stops><style:tab-stop style:position="${tab}"/></style:tab-stops>` : "";
	return `<style:style style:name="${name}" style:family="paragraph"><style:paragraph-properties ${pp}>${tabs}</style:paragraph-properties><style:text-properties ${tp}/></style:style>`;
}

const contentStyles = [
	`<style:style style:name="dp1" style:family="drawing-page"><style:drawing-page-properties presentation:background-visible="true" presentation:background-objects-visible="true" presentation:display-footer="false" presentation:display-page-number="false" presentation:display-date-time="false"/></style:style>`,
	gstyle("grText"),
	gstyle("grPlain"),
	gstyle("grImage", { shadow: true }),
	gstyle("grAccent", { fill: COL.lime }),
	gstyle("grBand", { fill: "#1f3a12" }),
	gstyle("grCard", { fill: "#ffffff", stroke: COL.line, pad: "0.35cm", shadow: true }),
	gstyle("grCardGreen", { fill: COL.pale, stroke: COL.lime, pad: "0.35cm" }),
	gstyle("grCardGrey", { fill: "#f3f3f1", stroke: "#d8d8d2", pad: "0.35cm" }),
	gstyle("grStat", { fill: COL.green, pad: "0.3cm", va: "middle" }),
	gstyle("grPill", { fill: COL.pale, stroke: COL.line, pad: "0.1cm", va: "middle" }),
	gstyle("grPillStrong", { fill: COL.green, pad: "0.1cm", va: "middle" }),
	gstyle("grTh", { fill: COL.green, pad: "0.25cm", va: "middle" }),
	gstyle("grTd", { fill: "#ffffff", stroke: COL.line, pad: "0.25cm", va: "middle" }),
	gstyle("grTdAlt", { fill: "#f6faef", stroke: COL.line, pad: "0.25cm", va: "middle" }),
	gstyle("grOk", { fill: "#e3f3d4", stroke: "#8cc35a", pad: "0.25cm", va: "middle" }),
	gstyle("grWarn", { fill: "#fff1d6", stroke: "#e0a83c", pad: "0.25cm", va: "middle" }),
	pstyle("PTitle", { size: "26pt", bold: true, color: COL.green }),
	pstyle("PSub", { size: "12pt", color: COL.muted, italic: true }),
	pstyle("PBullet", { size: "16pt", mb: "0.32cm" }),
	pstyle("PBulletSmall", { size: "13pt", mb: "0.18cm", color: "#33402b" }),
	pstyle("PCardTitle", { size: "14pt", bold: true, color: COL.green, mb: "0.18cm" }),
	pstyle("PCardBody", { size: "12.5pt" }),
	pstyle("PCardBullet", { size: "13pt", mb: "0.16cm" }),
	pstyle("PNote", { size: "12pt", color: COL.muted, italic: true }),
	pstyle("PCaption", { size: "11pt", color: COL.muted, italic: true, align: "center" }),
	pstyle("PStat", { size: "34pt", bold: true, color: "#ffffff", align: "center", lh: "100%" }),
	pstyle("PStatLabel", { size: "12pt", color: "#e6f3d4", align: "center", mt: "0.1cm" }),
		pstyle("PPill", { size: "12pt", align: "center", color: COL.green, bold: true }),
	pstyle("PArrow", { size: "20pt", align: "center", color: COL.mid, bold: true }),
	pstyle("PTh", { size: "13pt", bold: true, color: "#ffffff" }),
	pstyle("PTd", { size: "12.5pt" }),
	pstyle("PTdBold", { size: "13pt", bold: true, color: COL.green }),
	pstyle("PTdMono", { size: "12pt", font: "Liberation Mono", color: "#0d3c73" }),
	pstyle("PCoverTitle", { size: "30pt", bold: true, color: "#ffffff" }),
	pstyle("PCoverSub", { size: "16pt", color: "#ffffff" }),
	pstyle("PCoverMeta", { size: "12pt", color: "#cfe8b3" }),
	`<style:style style:name="TBold" style:family="text"><style:text-properties fo:font-weight="bold"/></style:style>`,
	`<style:style style:name="TCode" style:family="text"><style:text-properties style:font-name="Liberation Mono" fo:font-size="88%" fo:color="#0d3c73" fo:hyphenate="false"/></style:style>`,
	`<text:list-style style:name="L1"><text:list-level-style-bullet text:level="1" text:bullet-char="●"><style:list-level-properties text:space-before="0cm" text:min-label-width="0.65cm"/><style:text-properties fo:font-family="'Liberation Sans'" fo:color="${COL.mid}" fo:font-size="62%"/></text:list-level-style-bullet></text:list-style>`,
	// grPillStrong/grStat brauchen hellen Text; PPill ist dunkelgrün → eigener Absatzstil per Überschreibung unten
].join("\n");

const content = `<?xml version="1.0" encoding="UTF-8"?>
<office:document-content ${NS}>
${FONTS}
<office:automatic-styles>
${contentStyles}
${pstyle("PPillLight", { size: "12pt", align: "center", color: "#ffffff", bold: true })}
</office:automatic-styles>
<office:body><office:presentation>
${slides.map((s, i) => `<draw:page draw:name="${esc(`${i + 1} ${s.name}`)}" draw:style-name="dp1" draw:master-page-name="${s.master}">${s.body.replace(/(draw:style-name="grPillStrong"[^>]*><draw:text-box><text:p text:style-name=")PPill/g, "$1PPillLight")}</draw:page>`).join("\n")}
</office:presentation></office:body>
</office:document-content>`;

const styles = `<?xml version="1.0" encoding="UTF-8"?>
<office:document-styles ${NS}>
${FONTS}
<office:styles>
 <style:default-style style:family="graphic"><style:graphic-properties draw:shadow="hidden"/><style:paragraph-properties fo:hyphenation-ladder-count="no-limit"/><style:text-properties style:font-name="Liberation Sans" fo:font-size="14pt" fo:language="de" fo:country="DE" fo:hyphenate="false"/></style:default-style>
</office:styles>
<office:automatic-styles>
 <style:page-layout style:name="PM1"><style:page-layout-properties fo:margin-top="0cm" fo:margin-bottom="0cm" fo:margin-left="0cm" fo:margin-right="0cm" fo:page-width="${SW}cm" fo:page-height="${SH}cm" style:print-orientation="landscape"/></style:page-layout>
 <style:style style:name="Mdp1" style:family="drawing-page"><style:drawing-page-properties draw:background-size="full" draw:fill="solid" draw:fill-color="#fbfdf7"/></style:style>
 <style:style style:name="Mdp2" style:family="drawing-page"><style:drawing-page-properties draw:background-size="full" draw:fill="solid" draw:fill-color="#1f3a12"/></style:style>
 ${gstyle("Mgr1", { fill: COL.mid })}
 ${gstyle("Mgr2", { va: "middle" })}
 ${pstyle("MP1", { size: "9pt", color: "#7d8a74" })}
 ${pstyle("MP2", { size: "9pt", color: "#7d8a74", align: "end" })}
</office:automatic-styles>
<office:master-styles>
 <style:master-page style:name="Inhalt" style:page-layout-name="PM1" draw:style-name="Mdp1">
  <draw:rect draw:style-name="Mgr1" ${geo(0, 0, SW, 0.18)}><text:p/></draw:rect>
  <draw:frame draw:style-name="Mgr2" ${geo(1.2, 14.85, 18, 0.6)}><draw:text-box><text:p text:style-name="MP1">Snake Garden · Projektabschluss v${esc(VERSION)}</text:p></draw:text-box></draw:frame>
  <draw:frame draw:style-name="Mgr2" ${geo(22.8, 14.85, 4.0, 0.6)}><draw:text-box><text:p text:style-name="MP2"><text:page-number text:select-page="current">1</text:page-number> / ${slides.length}</text:p></draw:text-box></draw:frame>
 </style:master-page>
 <style:master-page style:name="Titel" style:page-layout-name="PM1" draw:style-name="Mdp2"/>
</office:master-styles>
</office:document-styles>`;

const meta = `<?xml version="1.0" encoding="UTF-8"?>
<office:document-meta ${NS}><office:meta>
 <dc:title>Snake Garden – Projektabschluss</dc:title>
 <dc:subject>Abschlusspräsentation Snake Garden v${esc(VERSION)} (Godot 4.8, entwickelt mit Claude Code)</dc:subject>
 <meta:initial-creator>Max mit Claude Code</meta:initial-creator>
 <dc:language>de-DE</dc:language>
 <meta:creation-date>${TODAY}T00:00:00</meta:creation-date>
</office:meta></office:document-meta>`;

// ---------------------------------------------------------------------------------------------
// 5. ZIP schreiben (mimetype zuerst und unkomprimiert, wie ODF es verlangt)

const CRC_TABLE = Array.from({ length: 256 }, (_, n) => {
	let c = n;
	for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
	return c >>> 0;
});
function crc32(buf) {
	let c = 0xffffffff;
	for (let i = 0; i < buf.length; i++) c = CRC_TABLE[(c ^ buf[i]) & 0xff] ^ (c >>> 8);
	return (c ^ 0xffffffff) >>> 0;
}

function writeZip(file, entries) {
	const d = new Date();
	const dosTime = (d.getHours() << 11) | (d.getMinutes() << 5) | (d.getSeconds() >> 1);
	const dosDate = ((d.getFullYear() - 1980) << 9) | ((d.getMonth() + 1) << 5) | d.getDate();
	const locals = [], centrals = [];
	let offset = 0;
	for (const e of entries) {
		const name = Buffer.from(e.name, "utf8");
		const data = Buffer.isBuffer(e.data) ? e.data : Buffer.from(e.data, "utf8");
		const comp = e.store ? data : zlib.deflateRawSync(data, { level: 9 });
		const method = e.store ? 0 : 8, crc = crc32(data);
		const lh = Buffer.alloc(30);
		lh.writeUInt32LE(0x04034b50, 0); lh.writeUInt16LE(20, 4); lh.writeUInt16LE(0x0800, 6); lh.writeUInt16LE(method, 8);
		lh.writeUInt16LE(dosTime, 10); lh.writeUInt16LE(dosDate, 12); lh.writeUInt32LE(crc, 14);
		lh.writeUInt32LE(comp.length, 18); lh.writeUInt32LE(data.length, 22); lh.writeUInt16LE(name.length, 26); lh.writeUInt16LE(0, 28);
		locals.push(lh, name, comp);
		const ch = Buffer.alloc(46);
		ch.writeUInt32LE(0x02014b50, 0); ch.writeUInt16LE(20, 4); ch.writeUInt16LE(20, 6); ch.writeUInt16LE(0x0800, 8); ch.writeUInt16LE(method, 10);
		ch.writeUInt16LE(dosTime, 12); ch.writeUInt16LE(dosDate, 14); ch.writeUInt32LE(crc, 16);
		ch.writeUInt32LE(comp.length, 20); ch.writeUInt32LE(data.length, 24); ch.writeUInt16LE(name.length, 28);
		ch.writeUInt32LE(offset, 42);
		centrals.push(ch, name);
		offset += 30 + name.length + comp.length;
	}
	const cd = Buffer.concat(centrals);
	const end = Buffer.alloc(22);
	end.writeUInt32LE(0x06054b50, 0); end.writeUInt16LE(entries.length, 8); end.writeUInt16LE(entries.length, 10);
	end.writeUInt32LE(cd.length, 12); end.writeUInt32LE(offset, 16);
	fs.writeFileSync(file, Buffer.concat([...locals, cd, end]));
}

// ---------------------------------------------------------------------------------------------
// 6. Zusammenbauen

prepareMedia();
const pictures = [...Object.keys(FRAMES).map((n) => `${n}.png`), "snake-garden-klassendiagramm.png"]
	.map((f) => ({ name: `Pictures/${f}`, data: fs.readFileSync(path.join(BUILD, f)), store: true, type: "image/png" }));
pictures.push({ name: "Pictures/snake-garden-klassendiagramm.svg", data: fs.readFileSync(DIAGRAM), type: "image/svg+xml" });
const media = [{ name: "Media/snake-garden-gameplay.mp4", data: fs.readFileSync(VIDEO), store: true, type: "video/mp4" }];

// Nur tatsächlich verwendete Bilder einpacken
const used = (n) => content.includes(n.replace(/^Pictures\//, "Pictures/"));
const files = [...pictures.filter((p) => used(p.name)), ...media];
const manifest = `<?xml version="1.0" encoding="UTF-8"?>
<manifest:manifest xmlns:manifest="urn:oasis:names:tc:opendocument:xmlns:manifest:1.0" manifest:version="1.3">
 <manifest:file-entry manifest:full-path="/" manifest:version="1.3" manifest:media-type="application/vnd.oasis.opendocument.presentation"/>
 <manifest:file-entry manifest:full-path="content.xml" manifest:media-type="text/xml"/>
 <manifest:file-entry manifest:full-path="styles.xml" manifest:media-type="text/xml"/>
 <manifest:file-entry manifest:full-path="meta.xml" manifest:media-type="text/xml"/>
${files.map((f) => ` <manifest:file-entry manifest:full-path="${f.name}" manifest:media-type="${f.type}"/>`).join("\n")}
</manifest:manifest>`;

writeZip(ODP, [
	{ name: "mimetype", data: "application/vnd.oasis.opendocument.presentation", store: true },
	{ name: "content.xml", data: content },
	{ name: "styles.xml", data: styles },
	{ name: "meta.xml", data: meta },
	...files,
	{ name: "META-INF/manifest.xml", data: manifest },
]);
// Lesbare Kopie der XML-Teile zur Fehlersuche
fs.writeFileSync(path.join(BUILD, "content.xml"), content);
fs.writeFileSync(path.join(BUILD, "styles.xml"), styles);

execFileSync(SOFFICE, [`-env:UserInstallation=${PROFILE}`, "--headless", "--convert-to", "pdf", "--outdir", OUT_DIR, ODP], { stdio: "ignore" });
const kb = (f) => `${Math.round(fs.statSync(f).size / 1024)} KB`;
console.log(`Folien: ${slides.length}, Bilder: ${files.length - 1}, Video eingebettet`);
console.log(`${path.relative(ROOT, ODP)}  ${kb(ODP)}`);
const pdf = ODP.replace(/\.odp$/, ".pdf");
console.log(`${path.relative(ROOT, pdf)}  ${fs.existsSync(pdf) ? kb(pdf) : "FEHLT – Konvertierung fehlgeschlagen"}`);
