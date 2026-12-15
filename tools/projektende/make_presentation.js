// Erzeugt die Abschlusspräsentation als OpenDocument-Präsentation mit eingebettetem Video:
//   docs/projektende/rallye-spiel-praesentation.odp  (+ Kontroll-PDF rallye-spiel-praesentation.pdf)
// Aufruf (im Projektordner): node tools/projektende/make_presentation.js
// Voraussetzungen: docs/projektende/rallye-spiel-gameplay.mp4 + docs/screenshots/*.png (make_video.sh),
//   docs/projektende/diagramme/*.svg (diagrams.js), ffmpeg + LibreOffice (portabel).
// Die .odp wird direkt als ZIP geschrieben (eigener kleiner ZIP-Schreiber), weil flaches ODF (.fodp)
// kein Video einbetten kann. Diagramme liegen als SVG mit PNG-Ersatzbild bei.
"use strict";
const fs = require("fs");
const path = require("path");
const zlib = require("zlib");
const { execFileSync } = require("child_process");

const ROOT = path.resolve(__dirname, "..", "..");
const TOOLS = path.resolve(ROOT, "..");
const OUT_DIR = path.join(ROOT, "docs", "projektende");
const BUILD = path.join(ROOT, "build", "projektende", "praesentation");
const VIDEO = path.join(OUT_DIR, "rallye-spiel-gameplay.mp4");
const DIA_DIR = path.join(OUT_DIR, "diagramme");
const ODP = path.join(OUT_DIR, "rallye-spiel-praesentation.odp");
const FFMPEG = process.env.FFMPEG || path.join(TOOLS, "ffmpeg", "bin", "ffmpeg.exe");
const SOFFICE = process.env.SOFFICE || path.join(TOOLS, "libreoffice", "program", "soffice.com");
const PROFILE = "file:///" + path.join(TOOLS, "libreoffice-profile").replace(/\\/g, "/");

const TODAY = new Date().toISOString().slice(0, 10);
const DATE_DE = TODAY.split("-").reverse().join(".");

// ---------------------------------------------------------------------------------------------
// 1. Bildmaterial: Screenshots (docs/screenshots, aus make_video.sh), Diagramme (SVG + PNG-Ersatz), Video-Standbild

const SHOTS = path.join(ROOT, "docs", "screenshots");
const DIAS = ["klassen", "szenenbaum", "workflow", "beifahrer", "werkzeugkette"];
const DIA_SIZE = {};
const GIT = process.env.GIT || "D:/Claude/THG/claude-projekt/git/cmd/git.exe";
const COMMITS = (() => { try { return execFileSync(GIT, ["-C", ROOT, "rev-list", "--count", "HEAD"], { encoding: "utf8" }).trim(); } catch { return "?"; } })();
const TESTS = "353";
const VIDEO_S = (() => {
	try {
		const out = execFileSync(FFMPEG.replace(/ffmpeg(\.exe)?$/, "ffprobe$1"), ["-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", VIDEO], { encoding: "utf8" });
		return Math.round(parseFloat(out));
	} catch { return "?"; }
})();

function prepareMedia() {
	fs.mkdirSync(BUILD, { recursive: true });
	execFileSync(FFMPEG, ["-v", "error", "-y", "-ss", "2.0", "-i", VIDEO, "-frames:v", "1", path.join(BUILD, "video-poster.png")]);
	for (const d of DIAS) {
		const svg = path.join(DIA_DIR, `${d}.svg`);
		execFileSync(SOFFICE, [`-env:UserInstallation=${PROFILE}`, "--headless", "--convert-to", "png", "--outdir", BUILD, svg], { stdio: "ignore" });
		const m = /width="(\d+)" height="(\d+)"/.exec(fs.readFileSync(svg, "utf8"));
		DIA_SIZE[d] = [Number(m[1]), Number(m[2])];
	}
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
function box(x, y, w, h, content, gs = "grText", extra = "") {
	return `<draw:frame draw:name="Text ${++shapeNo}" draw:style-name="${gs}" ${geo(x, y, w, h)} ${extra}><draw:text-box>${content}</draw:text-box></draw:frame>`;
}
function image(x, y, w, h, file, alt, { fallback, gs = "grImage" } = {}) {
	const img = (f) => `<draw:image xlink:href="Pictures/${f}" xlink:type="simple" xlink:show="embed" xlink:actuate="onLoad" draw:mime-type="${f.endsWith(".svg") ? "image/svg+xml" : "image/png"}"><text:p/></draw:image>`;
	return `<draw:frame draw:name="${esc(alt)}" draw:style-name="${gs}" ${geo(x, y, w, h)}>${img(file)}${fallback ? img(fallback) : ""}<svg:title>${esc(alt)}</svg:title><svg:desc>${esc(alt)}</svg:desc></draw:frame>`;
}
/** Diagramm (SVG + PNG-Ersatz) in eine Fläche einpassen, zentriert. */
function diagram(name, x, y, maxW, maxH, alt) {
	const [w, h] = DIA_SIZE[name];
	const s = Math.min(maxW / w, maxH / h);
	const dw = w * s, dh = h * s;
	return image(x + (maxW - dw) / 2, y + (maxH - dh) / 2, dw, dh, `${name}.svg`, alt, { fallback: `${name}.png`, gs: "grPlain" });
}
function video(x, y, w, h, file, poster, alt) {
	return `<draw:frame draw:name="${esc(alt)}" draw:style-name="grImage" ${geo(x, y, w, h)}>`
		+ `<draw:plugin xlink:href="Media/${file}" xlink:type="simple" xlink:show="embed" xlink:actuate="onLoad" draw:mime-type="application/vnd.sun.star.media">`
		+ `<draw:param draw:name="Loop" draw:value="false"/><draw:param draw:name="Mute" draw:value="false"/>`
		+ `<draw:param draw:name="VolumeDB" draw:value="0"/><draw:param draw:name="Zoom" draw:value="fit"/></draw:plugin>`
		+ `<draw:image xlink:href="Pictures/${poster}" xlink:type="simple" xlink:show="embed" xlink:actuate="onLoad" draw:mime-type="image/png"><text:p/></draw:image>`
		+ `<svg:title>${esc(alt)}</svg:title><svg:desc>${esc(alt)}</svg:desc></draw:frame>`;
}
const rect = (x, y, w, h, gs) => `<draw:rect draw:style-name="${gs}" ${geo(x, y, w, h)}><text:p/></draw:rect>`;

function head(title, sub) {
	let s = `<draw:frame presentation:class="title" presentation:user-transformed="true" draw:style-name="grText" draw:text-style-name="PTitle" ${geo(1.2, 0.55, 25.6, 1.25)}><draw:text-box>${P("PTitle", title)}</draw:text-box></draw:frame>`;
	s += rect(1.2, 1.86, 2.4, 0.11, "grAccent");
	if (sub) s += box(4.0, 1.68, 22.8, 0.5, P("PSub", sub));
	return s;
}
function card(x, y, w, h, title, body, gs = "grCard") {
	const content = (title ? P("PCardTitle", title) : "") + (Array.isArray(body) ? bullets(body, "PCardBullet") : P("PCardBody", body));
	return box(x, y, w, h, content, gs);
}
const stat = (x, y, w, h, big, label) => box(x, y, w, h, P("PStat", big) + P("PStatLabel", label), "grStat");
/** Code-Ausschnitt (Festbreite, dunkel). */
const code = (x, y, w, h, lines) => box(x, y, w, h, lines.map((l) => `<text:p text:style-name="PCode">${esc(l).replace(/^( +|\t+)/, (m) => "<text:s text:c=\"" + m.replace(/\t/g, "    ").length + "\"/>")}</text:p>`).join(""), "grCode");
const shot = (x, y, w, f, alt, cap) => image(x, y, w, w * 9 / 16, f, alt) + (cap ? box(x, y + w * 9 / 16 + 0.08, w, 0.55, P("PCaption", cap)) : "");
const tableRow = (y, cells, header, alt, h = 0.95) => cells.map(([x, w, t, mono]) => box(x, y, w, h,
	`<text:p text:style-name="${header ? "PTh" : mono ? "PTdMono" : "PTd"}">${md(t)}</text:p>`,
	header ? "grTh" : alt ? "grTdAlt" : "grTd")).join("");

// ---------------------------------------------------------------------------------------------
// 3. Folien

const slides = [];
const slide = (name, body, master = "Inhalt") => slides.push({ name, body, master });

// 1 – Titel
slide("Titel", [
	image(0, 0, SW, SH, "wald_drift.png", "Allrad Turbo driftet auf der Herbstwald-Etappe, Staub hinter den Rädern, HUD mit Zeit, Pace Note und Tacho", { gs: "grPlain" }),
	rect(0, 11.1, SW, 4.65, "grBand"),
	box(1.4, 11.45, 25.2, 1.4, P("PCoverTitle", "Rallye Spiel – Projektabschluss")),
	box(1.4, 12.85, 25.2, 0.9, P("PCoverSub", "Offline-Rallye in Low-Poly-3D mit Godot 4.8 – programmiert im Dialog mit Claude Code")),
	box(1.4, 13.85, 25.2, 0.7, P("PCoverMeta", `Max · ${DATE_DE} · ${COMMITS} Commits · 14 ADRs · ${TESTS} automatische Prüfungen`)),
].join(""), "Titel");

// 2 – Projektziel und Umfang
slide("Projektziel", [
	head("Projektziel und Umfang", "ADR 0003 – Kern zuerst, Handy-Beifahrer ganz zum Schluss"),
	stat(1.2, 2.7, 3.9, 2.7, "4", "Etappen · 4 Umgebungen"),
	stat(5.35, 2.7, 3.9, 2.7, "2", "Autos · je 3 Lackierungen"),
	stat(9.5, 2.7, 3.9, 2.7, "31", "GDScript-Klassen"),
	stat(1.2, 5.65, 3.9, 2.7, TESTS, "Prüfungen headless"),
	stat(5.35, 5.65, 3.9, 2.7, "14", "ADRs (0001–0014)"),
	stat(9.5, 5.65, 3.9, 2.7, COMMITS, "Commits in 2 Tagen"),
	card(14.2, 2.7, 12.6, 5.65, "Priorität 1 – Kern", [
		"Einzeletappe auf Zeit, Punkt-zu-Punkt, Bestzeit-Geist",
		"Arcade-Fahrphysik: Driften je Untergrund, Kuppen, Handbremse",
		"Kamera `C`: Verfolger ↔ Cockpit · Reset `R` (+3 s) · Pace Notes",
	], "grCardAccent"),
	card(1.2, 8.75, 12.2, 5.4, "Priorität 2 – zum Schluss", [
		"Handy-Beifahrer im lokalen WLAN: Live-Karte, Pace Notes, Signal",
		"Kein Online-Dienst, standardmäßig aus",
	]),
	card(14.2, 8.75, 12.6, 5.4, "Bewusst nicht", [
		"Streckeneditor, Split-Screen, Online, Replay-Kamera",
		"Keine fremden Assets: Autos, Strecken, Ton – alles per Code erzeugt",
	], "grCardGrey"),
].join(""));

// 3 – Spielszenen
const scenes = [
	["menue_etappe.png", "Hauptmenü: Etappenwahl mit Länge und Bestzeit", "Hauptmenü mit Etappenwahl"],
	["menue_fahrzeug.png", "Fahrzeugwahl: 3D-Vorschau, Bewertung, Lackierung", "Fahrzeugwahl mit 3D-Vorschau"],
	["wueste_cockpit.png", "Wüstenpiste · Cockpit-Kamera", "Cockpit-Kamera auf der Wüstenpiste"],
	["schnee.png", "Schnee · Tiefschnee neben der Piste", "Allrad Turbo auf der Schnee-Etappe"],
	["tal_geist.png", "Tal · Bestzeit-Geist (blau, halbtransparent)", "Kompakt fährt hinter dem halbtransparenten Bestzeit-Geist"],
	["wald_start.png", "Herbstwald · HUD mit Pace Notes und Bedienungshilfe", "Start der Herbstwald-Etappe mit vollem HUD"],
];
slide("Spielszenen", [
	head("Spielszenen", "Standbilder aus den Showcase-Aufnahmen (1920 × 1080)"),
	...scenes.map(([f, cap, alt], i) => shot(1.2 + (i % 3) * 8.65, 2.55 + Math.floor(i / 3) * 6.0, 8.3, f, alt, cap)),
].join(""));

// 4 – Arbeitsweise mit Claude
slide("Arbeitsweise", [
	head("Zusammenarbeit mit Claude Code", "ein Baustein pro Auftrag – User entscheidet, Claude plant, programmiert, prüft und dokumentiert"),
	diagram("workflow", 1.2, 2.45, 17.4, 9.0, "Kreislauf: Auftrag, Konzept und ADR, Code im Worktree, Headless-Tests, Sichtprüfung, Fehler beheben, Doku, Commit und Push"),
	card(19.0, 2.6, 7.8, 5.6, "User", [
		"gibt Ziel und Rahmen vor",
		"entscheidet Rückfragen (Konzept, Steuerung, Etappen)",
		"gibt Commits, Pushes, Downloads frei",
	], "grCardBlue"),
	card(19.0, 8.5, 7.8, 5.65, "Claude Code", [
		"liest Code + Doku, schreibt ADR",
		"testet headless, sieht per MCP ins Spiel",
		"protokolliert jede Sitzung",
	], "grCardAccent"),
	box(1.2, 11.75, 17.4, 2.4, bullets([
		"`CLAUDE.md` = Gedächtnis zwischen Sitzungen: Pfade, Startregeln, Architektur, Roadmap",
		"`docs/SESSION_LOG.md`: USER / CMD / CLAUDE getrennt → Transkript (.odt)",
	], "PBulletSmall")),
].join(""));

// 5 – Werkzeugkette
slide("Werkzeugkette", [
	head("Werkzeugkette", "alles lokal und portabel – Quelle der Wahrheit sind Skripte im Repository"),
	diagram("werkzeugkette", 1.2, 2.4, 25.6, 8.9, "Blender- und Python-Skripte erzeugen Modelle und Mittellinien, Godot baut daraus das Spiel; ffmpeg, LibreOffice und MCP für Video, Dokumente und Sichtprüfung"),
	card(1.2, 11.55, 8.3, 2.6, "Blender 5.3 headless", "`make_car.py`, `make_props.py` → GLB, Materialnamen = Toon-Schnittstelle"),
	card(9.85, 11.55, 8.3, 2.6, "Godot-MCP-Toolkit", "Claude startet das Spiel, liest das Log, macht Screenshots"),
	card(18.5, 11.55, 8.3, 2.6, "Startregel (CLAUDE.md)", "Godot nur mit `GODOT_MCP_RUNTIME=0` – sonst verdeckt eine App-Kopie die MCP-Registry"),
].join(""));

// 6 – Klassendiagramm
slide("Klassendiagramm", [
	head("Architektur – Klassendiagramm"),
	diagram("klassen", 1.2, 2.3, 25.6, 12.3, "Klassendiagramm: Race besitzt Car, StageBuilder, Kamera, HUD, Geist, Effekte und Ton; Menüs, Handy-Beifahrer und statische Kernklassen"),
].join(""));

// 7 – Objektorientierung in Godot
slide("Objektorientierung", [
	head("Objektorientierung in Godot", "Vererbung von Engine-Typen, Komposition im Szenenbaum, Daten als Resource"),
	card(1.2, 2.6, 8.3, 5.5, "Vererbung", [
		"`Car extends RigidBody3D`",
		"`Hud extends CanvasLayer`",
		"`CarStats extends Resource`",
		"`class_name` macht Klassen global",
	]),
	card(9.85, 2.6, 8.3, 5.5, "Komposition", [
		"`Race` erzeugt Etappe, Auto, Kamera, HUD, Effekte, Ton",
		"keine tiefe Vererbung – Fahrzeuge unterscheiden sich nur in Daten",
	]),
	card(18.5, 2.6, 8.3, 5.5, "Signale + statisch", [
		"`gate_entered`, `landed`, `impact` entkoppeln",
		"Kataloge und `Settings` als statische Klassen",
	]),
	code(1.2, 8.45, 12.6, 5.7, [
		"class_name CarStats",
		"extends Resource",
		"## Autos unterscheiden sich nur über Werte + Modell",
		"@export var id := \"\"",
		"@export var display_name := \"Auto\"",
		"@export var liveries: Array[CarLivery] = []",
		"@export_range(1, 5) var rating_drift := 3",
		"@export var mass := 1100.0",
	]),
	code(14.2, 8.45, 12.6, 5.7, [
		"# race.gd – _ready(): Komposition",
		"stage = stage_scene.instantiate()",
		"add_child(stage)",
		"stage.gate_entered.connect(_on_gate_entered)",
		"car = Car.new()",
		"car.stats = car_stats",
		"add_child(car)",
		"camera = CameraRig.new(); camera.target = car",
	]),
].join(""));

// 8 – Szenenbaum
slide("Szenenbaum", [
	head("Szenenstruktur zur Laufzeit"),
	diagram("szenenbaum", 1.2, 2.3, 25.6, 12.3, "Szenenbaum: root mit Rennen und optionalem Beifahrer; Rennen mit Etappe, Auto, Effekten, Ton, Kamera, HUD und Geist"),
].join(""));

// 9 – ADR 0002 + 0004 Fahrphysik
slide("ADR 0004", [
	head("ADR 0002 + 0004 – Arcade-Fahrphysik", "Jolt mit 120 Hz, eigenes Fahrmodell statt VehicleBody3D"),
	card(1.2, 2.6, 12.6, 6.2, "Entscheidung", [
		"`RigidBody3D` + 4 Raycast-Räder mit Feder/Dämpfer",
		"Reibkreis je Rad: Längs- und Querkraft teilen sich den Grip",
		"Grip × Untergrund (Metadatum `surface` am Kollisionskörper)",
		"Automatik + Handbremse (Hinterachse rutscht → Drift)",
	], "grCardAccent"),
	card(1.2, 9.15, 12.6, 5.0, "Verworfen", [
		"`VehicleBody3D`: schwer auf Arcade-Driften abzustimmen",
		"Kinematisches Auto: keine glaubwürdigen Kuppen und Landungen",
	], "grCardGrey"),
	tableRow(2.6, [[14.2, 4.2, "Untergrund"], [18.45, 2.8, "Grip"], [21.3, 5.5, "Wirkung"]], true),
	...[["Asphalt", "1,25", "Start/Ziel-Bereich"], ["Schotter", "0,95", "Standard-Piste"], ["Erde / Gras", "< 0,9", "neben der Piste"], ["Sand", "niedrig", "bremst, staubt stark"], ["Schnee", "0,60", "Schnee-Etappe"], ["Tiefschnee", "0,50", "bremst stark (ADR 0013)"]]
		.map(([a, b, c], i) => tableRow(3.6 + i * 1.0, [[14.2, 4.2, a], [18.45, 2.8, b], [21.3, 5.5, c]], false, i % 2)),
	shot(14.2, 9.85, 7.4, "wald_drift.png", "Drift mit Staub auf Schotter", ""),
	box(21.9, 10.0, 4.9, 4.1, P("PNote", "Werte je Auto in `data/cars/*.tres` – Feintuning ohne Code")),
].join(""));

// 10 – ADR 0005 + 0012 + 0013 Etappen
slide("ADR 0005", [
	head("ADR 0005 · 0012 · 0013 – Etappen aus Kurvendaten", "Abschnittsliste → Curve3D → StageBuilder baut alles beim Laden"),
	...["Abschnitte (Python)", "Curve3D (.tres)", "StageBuilder", "Fahrbahn · Gelände · Tore · Deko"].map((t, i) => box(1.2 + i * 6.55, 2.55, 6.0, 0.95, P("PPill", t), i === 2 ? "grPillStrong" : "grPill")),
	...[0, 1, 2].map((i) => box(1.2 + i * 6.55 + 6.0, 2.55, 0.55, 0.95, P("PArrow", "›"))),
	code(1.2, 3.9, 12.6, 4.9, [
		"# tools/track/generate_stage.py (Auszug)",
		"(\"gerade\", 80),",
		"(\"kurve\", 60, +35),  # Radius, Winkel",
		"(\"kuppe\", 40, 3.5),  # Länge, Höhe",
		"→ Stützpunkte alle 4 m, Treueprüfung",
		"  „TREUE: Kuppe 3 abgeflacht …“",
	]),
	card(1.2, 9.15, 12.6, 5.0, "Katalog statt Szenen-Suche", [
		"`StageCatalog`: feste Liste (id, Szene, Umgebung, Farben)",
		"Neue Etappe = Kurvendatei + Szene + Katalogeintrag",
	]),
	tableRow(3.9, [[14.2, 3.9, "Etappe"], [18.15, 2.2, "Länge"], [20.4, 3.1, "Kompakt"], [23.55, 3.25, "Turbo"]], true),
	...[["Herbstwald", "2,2 km", "1:34.33", "1:27.51"], ["Wüstenpiste", "2,2 km", "1:39.14", "1:28.98"], ["Schnee", "1,9 km", "1:39.52", "1:29.69"], ["Tal", "2,0 km", "1:37.63", "1:21.19"]]
		.map((r, i) => tableRow(4.9 + i * 1.0, [[14.2, 3.9, r[0]], [18.15, 2.2, r[1]], [20.4, 3.1, r[2], true], [23.55, 3.25, r[3], true]], false, i % 2)),
	box(14.2, 9.0, 12.6, 0.6, P("PCaption", "Autopilot-Zeiten (headless, 0 Resets) – Fahrbarkeitstest jeder Etappe")),
	shot(14.2, 9.75, 7.4, "menue_etappe.png", "Etappenwahl im Hauptmenü", ""),
	box(21.9, 9.9, 4.9, 4.1, P("PNote", "Kurventempo des Autopiloten ∝ √(Grip) – findet zu enge Stellen")),
].join(""));

// 11 – ADR 0009 + 0010 Geist + Pace Notes
slide("ADR 0009", [
	head("ADR 0009 + 0010 – Bestzeit-Geist und Pace Notes"),
	card(1.2, 2.6, 12.6, 4.6, "Geist (`GhostData`, `GhostCar`)", [
		"10 Hz Position + Quaternion, interpoliert",
		"Datei je Etappe und Auto: `user://geister/…geist`",
		"halbtransparent, ohne Kollision, abschaltbar",
	], "grCardBlue"),
	card(1.2, 7.55, 12.6, 6.6, "Pace Notes (`PaceNotes`)", [
		"automatisch aus der Mittellinie: Krümmung → Stufe 6 … 1, Haarnadel",
		"„lang“ bei langen Bögen, Kuppe/Senke aus der Höhe",
		"HUD: nächste Note mit Symbol + Entfernung, danach-Vorschau",
		"gleiche Daten speisen den Handy-Beifahrer",
	], "grCardAccent"),
	shot(14.2, 2.6, 12.6, "tal_geist.png", "Kompakt hinter dem halbtransparenten Bestzeit-Geist auf der Tal-Etappe", "Tal: blauer Geist der Bestzeit (Allrad Turbo) fährt voraus"),
	box(14.2, 10.45, 12.6, 3.7, bullets([
		"Symbole per Code gezeichnet (`PaceIcon`)",
		"Stufe 1–2 und Haarnadel rot = Warnung",
	], "PBulletSmall")),
].join(""));

// 12 – ADR 0006 + 0011 Look und Ton
slide("ADR 0006", [
	head("ADR 0006 + 0011 – Look, Partikel und Ton", "keine fremden Assets: Modelle per Blender-Skript, Ton synthetisch"),
	shot(1.2, 2.6, 12.6, "schnee.png", "Allrad Turbo auf der Schnee-Etappe mit Toon-Look und Konturen", "Toon-Shader + Inverted-Hull-Kontur, Schneestaub"),
	card(14.2, 2.6, 6.1, 5.6, "Look", [
		"Toon-Diffuse (Stufen)",
		"Kontur: Inverted Hull",
		"Materialnamen aus Blender",
	], "grCardAccent"),
	card(20.7, 2.6, 6.1, 5.6, "Partikel", [
		"Staub je Rad nach Untergrund",
		"Landestaub nach Sprüngen",
	]),
	card(14.2, 8.55, 12.6, 5.6, "Ton – alles synthetisch", [
		"`EngineSynth`: Motor aus Drehzahl + Last",
		"`TireSynth`: Rutschen je Untergrund",
		"`Sfx`: Countdown, Ziel, Bestzeit, Beifahrer-Hinweis",
		"Busse Motor / Effekte, Lautstärken einstellbar",
	], "grCardRed"),
].join(""));

// 13 – ADR 0007 + 0008 Bedienung
slide("ADR 0007", [
	head("ADR 0007 + 0008 – Einstellungen, Tasten, Fahrzeugwahl"),
	shot(1.2, 2.6, 12.6, "menue_fahrzeug.png", "Fahrzeugwahl mit 3D-Vorschau, Bewertungsbalken und Lackierungen", "Fahrzeugwahl: 3D-Vorschau (SubViewport), Bewertungen 1–5"),
	card(14.2, 2.6, 12.6, 5.6, "Einstellungen (`Settings`, statisch)", [
		"`user://settings.cfg`: Tasten, Lautstärken, Auswahl, Schalter",
		"Tasten frei belegbar, je zwei Plätze, Tausch bei Konflikten",
		"gleiches Menü im Hauptmenü und in der Pause",
	]),
	card(14.2, 8.55, 12.6, 5.6, "Fahrzeugkatalog (`CarCatalog`)", [
		"neues Auto = `.tres` + Eintrag in `PATHS`",
		"`Car.build_model()` für Rennen und Vorschau",
		"Lackierungen über Materialfarben (`CarLivery`)",
	], "grCardAccent"),
].join(""));

// 14 – ADR 0014 Handy-Beifahrer
slide("ADR 0014", [
	head("ADR 0014 – Handy-Beifahrer im lokalen WLAN", "das Spiel ist ein kleiner Webserver, das Handy nur ein Browser"),
	diagram("beifahrer", 1.2, 2.35, 18.2, 7.7, "Architektur des Handy-Beifahrers: Handy-Browser fragt per HTTP den CoDriverServer, der Race-Daten liest und Signale ans HUD gibt"),
	image(20.0, 2.35, 4.0, 8.0, "handy-1.png", "Handy-Ansicht: Live-Karte der Tal-Etappe mit Autopfeil und nächsten Pace Notes"),
	image(24.3, 2.35, 2.5, 5.0, "handy-2.png", "Handy-Ansicht etwas später auf der Tal-Etappe"),
	card(1.2, 10.45, 8.3, 3.7, "Sicherheit", [
		"nur private Adressen (sonst 403)",
		"Token aus dem QR-Code",
		"≤ 4 KB, 3 s, Sperrzeit 0,6 s",
	], "grCardTeal"),
	card(9.85, 10.45, 8.3, 3.7, "Lebenszyklus", [
		"Standard aus, Schalter im Menü",
		"Knoten an root, PROCESS_MODE_ALWAYS",
		"Ausschalten / Beenden schließt Port",
	]),
	card(18.5, 10.45, 8.3, 3.7, "Selbst gebaut", [
		"HTTP auf `TCPServer`",
		"QR-Code: Reed-Solomon in GDScript",
		"Polling statt WebSocket",
	], "grCardAccent"),
].join(""));

// 15 – ADR-Übersicht
const adrs = [
	["0002", "Renderer + Physik", "Forward+, Jolt, 120 Hz, 1920×1080"], ["0003", "Spielkonzept v1.0", "Kern zuerst, Beifahrer als Priorität 2"],
	["0004", "Fahrphysik", "Raycast-Räder, Reibkreis, Untergrund-Grip"], ["0005", "Etappen aus Kurven", "Path3D + StageBuilder, Generator"],
	["0006", "Look + Assets", "Toon-Shader, Blender-Skripte"], ["0007", "Einstellungen", "Tasten frei belegbar, settings.cfg"],
	["0008", "Fahrzeugwahl", "Katalog, 3D-Vorschau, Lackierungen"], ["0009", "Bestzeit-Geist", "10 Hz, Datei je Etappe + Auto"],
	["0010", "Pace Notes", "aus der Mittellinie, HUD-Symbole"], ["0011", "Partikel + Ton", "Staub je Untergrund, Synthese"],
	["0012", "Etappenkatalog", "Etappenwahl, Wüste"], ["0013", "Schnee + Tal", "Tiefschnee, Laubbäume, Zäune"],
	["0014", "Handy-Beifahrer", "HTTP im LAN, Token, QR-Code"],
];
slide("ADR-Übersicht", [
	head("Architekturentscheidungen im Überblick", "Kontext · Entscheidung · Alternativen · Konsequenzen – je ein Markdown-Dokument in docs/adr/"),
	...adrs.map(([n, t, d], i) => {
		const col = i < 7 ? 0 : 1, r = i < 7 ? i : i - 7;
		const x = 1.2 + col * 13.0, y = 2.6 + r * 1.65;
		return box(x, y, 1.9, 1.45, P("PPillLight", n), "grPillStrong") + box(x + 2.05, y, 10.55, 1.45, P("PTdBold", t) + P("PTdSmall", d), r % 2 ? "grTdAlt" : "grTd");
	}),
	box(14.2, 12.6, 12.6, 1.5, P("PNote", "ADR 0001: Entscheidungen werden als ADR festgehalten – Nachträge statt Umschreiben.")),
].join(""));

// 16 – Qualitätssicherung
slide("Qualitätssicherung", [
	head("Qualitätssicherung", "jede Änderung: Tests headless → Autopilot → Sichtprüfung im Spiel"),
	stat(1.2, 2.7, 5.4, 3.2, TESTS, "Prüfungen in run_tests.tscn"),
	stat(1.2, 6.2, 5.4, 3.2, "8 / 8", "Autopilot-Läufe ohne Reset"),
	stat(1.2, 9.7, 5.4, 3.2, "0", "Fehler im Laufzeit-Log"),
	card(7.0, 2.7, 9.6, 5.9, "Was die Tests abdecken", [
		"Tastenbelegung, Menüs, Fahrzeug- und Etappenwahl",
		"Etappen-Aufbau: Kuppen, Kurven, Untergrund, Tore",
		"Geist, Pace Notes, Partikel, Ton",
		"QR-Code (Zurücklesen), Beifahrer-Server (HTTP)",
	], "grCardAccent"),
	card(17.0, 2.7, 9.8, 5.9, "Sichtprüfung", [
		"Godot-MCP: Spiel starten, Screenshot, Log",
		"Browser-Pane im Handyformat 375 × 812",
		"Kontaktabzüge von Video und Dokumenten",
	]),
	card(7.0, 9.0, 19.8, 5.15, "Von Tests gefundene Fehler (Beispiele)", [
		"Beifahrer: Server schloss mit ungelesenen Bytes → TCP-RST, 413-Antwort ging verloren",
		"Tal: zu wenige Zäune · Schnee: Turbo brauchte Resets → Autopilot nach Grip",
		"QR-Anzeige über dem Einstellungsmenü / über dem Bildrand → Sichtbarkeit + Wachstumsrichtung",
	], "grCardGrey"),
].join(""));

// 17 – Erfahrungen mit Claude
slide("Erfahrungen", [
	head("Erfahrungen aus der Zusammenarbeit"),
	card(1.2, 2.6, 12.6, 11.55, "Was gut funktioniert hat", [
		"Kleine Bausteine mit klarem Auftrag und Abnahme",
		"ADR vor dem Code – Rückfragen nur bei echten Entscheidungen",
		"Headless-Tests + Autopilot: Claude prüft selbst, bevor es meldet",
		"Sichtprüfung per MCP und Browser findet Layout-Fehler, die Tests nicht sehen",
		"Lückenloses Protokoll → Transkript und Präsentation per Skript",
	], "grCardAccent"),
	card(14.2, 2.6, 12.6, 11.55, "Stolpersteine – gelöst und festgehalten", [
		"App-eigene `%APPDATA%`-Kopie verdeckt die MCP-Registry → Startregel `GODOT_MCP_RUNTIME=0`",
		"Worktree + Hook: Editor-Dateien (`.uid`, `.import`) zurück in den Worktree holen",
		"Movie Maker: Fenster größer als der Bildschirm streckt das HUD → Fenster 1280 × 720",
		"Headless-Edge rendert nicht schmaler als 500 px",
	], "grCardGrey"),
].join(""));

// 18 – Video
const vW = 20.4, vH = vW * 9 / 16;
slide("Gameplay-Video", [
	head("Gameplay-Video"),
	video((SW - vW) / 2, 2.35, vW, vH, "rallye-spiel-gameplay.mp4", "video-poster.png", `Gameplay-Video vom Rallye Spiel, ${VIDEO_S} Sekunden, mit Motor- und Effektton`),
	box(1.2, 2.35 + vH + 0.15, 25.6, 0.7, P("PCaption", `${VIDEO_S} s · 1280 × 720 · H.264/AAC – Menüs, 4 Umgebungen, 2 Autos, Kamera C, Drift/Staub/Ton, Pace Notes, Geist, Handy-Beifahrer, Ziel`)),
].join(""));

// 19 – Fazit
slide("Fazit", [
	head("Fazit und Ausblick"),
	card(1.2, 2.7, 12.6, 11.45, "Erreicht", [
		"Fahrbares Rallye-Spiel mit 4 Etappen, 2 Autos, Bestzeit-Geist",
		"Pace Notes, Partikel, synthetischer Ton, Menüs, Tastenbelegung",
		"Priorität 2 umgesetzt: Handy-Beifahrer im lokalen WLAN",
		`${TESTS} Prüfungen, Autopilot je Etappe, 14 ADRs`,
		"Alles im Dialog mit Claude Code – nachvollziehbar protokolliert",
	], "grCardAccent"),
	card(14.2, 2.7, 12.6, 11.45, "Ausblick", [
		"Probefahren + Feintuning der Fahrphysik",
		"je eine zweite Etappe pro Umgebung",
		"drittes/viertes Auto (schwerer Geländewagen)",
		"Polishing und Windows-Export",
		"Handy-Beifahrer im echten WLAN testen",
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

const COL = { ink: "#22262b", muted: "#5d6670", green: "#8a3f0c", mid: "#e8892b", lime: "#e8892b", pale: "#fff4e8", line: "#f0d3b0" };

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
	gstyle("grBand", { fill: "#22262b", opacity: "88%" }),
	gstyle("grCard", { fill: "#ffffff", stroke: COL.line, pad: "0.35cm", shadow: true }),
	gstyle("grCardGreen", { fill: COL.pale, stroke: COL.lime, pad: "0.35cm" }),
	gstyle("grCardAccent", { fill: "#fff4e8", stroke: "#e8892b", pad: "0.35cm" }),
	gstyle("grCardBlue", { fill: "#eef3fb", stroke: "#3b6fd6", pad: "0.35cm" }),
	gstyle("grCardTeal", { fill: "#e6f6f4", stroke: "#1f9488", pad: "0.35cm" }),
	gstyle("grCardRed", { fill: "#fdeeec", stroke: "#c8483c", pad: "0.35cm" }),
	gstyle("grCode", { fill: "#22262b", pad: "0.35cm" }),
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
	pstyle("PStatLabel", { size: "12pt", color: "#ffe2c2", align: "center", mt: "0.1cm" }),
		pstyle("PPill", { size: "12pt", align: "center", color: COL.green, bold: true }),
	pstyle("PArrow", { size: "20pt", align: "center", color: COL.mid, bold: true }),
	pstyle("PTh", { size: "13pt", bold: true, color: "#ffffff" }),
	pstyle("PTd", { size: "12.5pt" }),
	pstyle("PTdBold", { size: "13pt", bold: true, color: COL.green }),
	pstyle("PTdMono", { size: "12pt", font: "Liberation Mono", color: "#0d3c73" }),
	pstyle("PTdSmall", { size: "11pt", color: COL.muted }),
	pstyle("PCode", { size: "11.5pt", font: "Liberation Mono", color: "#f3e6d4", lh: "118%" }),
	pstyle("PCoverTitle", { size: "30pt", bold: true, color: "#ffffff" }),
	pstyle("PCoverSub", { size: "16pt", color: "#ffffff" }),
	pstyle("PCoverMeta", { size: "12pt", color: "#ffc98f" }),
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
 <style:style style:name="Mdp1" style:family="drawing-page"><style:drawing-page-properties draw:background-size="full" draw:fill="solid" draw:fill-color="#fcfbf9"/></style:style>
 <style:style style:name="Mdp2" style:family="drawing-page"><style:drawing-page-properties draw:background-size="full" draw:fill="solid" draw:fill-color="#22262b"/></style:style>
 ${gstyle("Mgr1", { fill: COL.mid })}
 ${gstyle("Mgr2", { va: "middle" })}
 ${pstyle("MP1", { size: "9pt", color: "#7d8a74" })}
 ${pstyle("MP2", { size: "9pt", color: "#7d8a74", align: "end" })}
</office:automatic-styles>
<office:master-styles>
 <style:master-page style:name="Inhalt" style:page-layout-name="PM1" draw:style-name="Mdp1">
  <draw:rect draw:style-name="Mgr1" ${geo(0, 0, SW, 0.18)}><text:p/></draw:rect>
  <draw:frame draw:style-name="Mgr2" ${geo(1.2, 14.85, 18, 0.6)}><draw:text-box><text:p text:style-name="MP1">Rallye Spiel · Projektabschluss ${DATE_DE}</text:p></draw:text-box></draw:frame>
  <draw:frame draw:style-name="Mgr2" ${geo(22.8, 14.85, 4.0, 0.6)}><draw:text-box><text:p text:style-name="MP2"><text:page-number text:select-page="current">1</text:page-number> / ${slides.length}</text:p></draw:text-box></draw:frame>
 </style:master-page>
 <style:master-page style:name="Titel" style:page-layout-name="PM1" draw:style-name="Mdp2"/>
</office:master-styles>
</office:document-styles>`;

const meta = `<?xml version="1.0" encoding="UTF-8"?>
<office:document-meta ${NS}><office:meta>
 <dc:title>Rallye Spiel – Projektabschluss</dc:title>
 <dc:subject>Abschlusspräsentation Rallye Spiel (Godot 4.8, entwickelt mit Claude Code)</dc:subject>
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
const png = (dir, f) => ({ name: `Pictures/${f}`, data: fs.readFileSync(path.join(dir, f)), store: true, type: "image/png" });
const pictures = [
	...fs.readdirSync(SHOTS).filter((f) => f.endsWith(".png")).map((f) => png(SHOTS, f)),
	...DIAS.map((d) => png(BUILD, `${d}.png`)),
	...DIAS.map((d) => ({ name: `Pictures/${d}.svg`, data: fs.readFileSync(path.join(DIA_DIR, `${d}.svg`)), type: "image/svg+xml" })),
	png(BUILD, "video-poster.png"),
];
const media = [{ name: "Media/rallye-spiel-gameplay.mp4", data: fs.readFileSync(VIDEO), store: true, type: "video/mp4" }];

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
