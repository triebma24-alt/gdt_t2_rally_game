// Diagramme für die Abschlusspräsentation (SVG, ohne Abhängigkeiten):
//   docs/projektende/diagramme/{klassen,szenenbaum,workflow,beifahrer,werkzeugkette}.svg
// Aufruf: node tools/projektende/diagrams.js
// Inhalt von Hand gepflegt – Quelle: scripts/ (class_name/extends), race.gd/_ready, ADRs 0002–0014.
"use strict";
const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");

const ROOT = path.resolve(__dirname, "..", "..");
const OUT = path.join(ROOT, "docs", "projektende", "diagramme");
const GIT = process.env.GIT || "D:/Claude/THG/claude-projekt/git/cmd/git.exe";
const COMMITS = (() => { try { return execFileSync(GIT, ["-C", ROOT, "rev-list", "--count", "HEAD"], { encoding: "utf8" }).trim(); } catch { return "?"; } })();

const C = {
	ink: "#22262b", muted: "#5d6670", accent: "#e8892b",
	core: ["#f1f3f5", "#7b8794"], car: ["#fff2e3", "#e8892b"], stage: ["#eaf5e3", "#4a8a2c"],
	race: ["#e8f0fb", "#3b6fd6"], ui: ["#f6ecfb", "#8a4fc2"], cd: ["#e3f6f4", "#1f9488"],
	audio: ["#fdeaea", "#c8483c"], user: ["#eef3fb", "#3b6fd6"], claude: ["#fff2e3", "#e8892b"], tool: ["#f1f3f5", "#7b8794"],
};
const MONO = 15, LINE = 20, CHAR = MONO * 0.6;
const esc = (s) => String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");

/** Klassen-/Knotenbox: Stereotyp, Name, Zeilen (Mono). Höhe aus dem Inhalt. */
function box(x, y, w, { st, name, lines = [], ops = [], col = C.core, nameSize = 19, mono = true }) {
	const head = st ? 48 : 34;
	const secH = (l) => (l.length ? l.length * LINE + 10 : 0);
	const h = head + secH(lines) + secH(ops);
	const [fill, stroke] = col;
	let s = `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="7" fill="${fill}" stroke="${stroke}" stroke-width="2"/>`;
	s += `<rect x="${x}" y="${y}" width="${w}" height="${head}" rx="7" fill="${stroke}" fill-opacity="0.16"/>`;
	if (st) s += `<text x="${x + w / 2}" y="${y + 18}" class="st">«${esc(st)}»</text>`;
	s += `<text x="${x + w / 2}" y="${y + head - 11}" class="name" style="font-size:${nameSize}px">${esc(name)}</text>`;
	let cy = y + head;
	for (const sec of [lines, ops]) {
		if (!sec.length) continue;
		s += `<line x1="${x}" y1="${cy}" x2="${x + w}" y2="${cy}" stroke="${stroke}" stroke-width="1.2"/>`;
		sec.forEach((l, i) => {
			const cls = l.startsWith("«signal»") ? "sig" : mono ? "mem" : "txt";
			s += `<text x="${x + 10}" y="${cy + 19 + i * LINE}" class="${cls}">${esc(l)}</text>`;
			if (mono && l.length * CHAR + 20 > w) console.warn(`Warnung: zu breit in ${name}: ${l}`);
		});
		cy += sec.length * LINE + 10;
	}
	return { svg: s, x, y, w, h, cx: x + w / 2, cy: y + h / 2, r: x + w, b: y + h };
}

/** Rahmen für eine Gruppe (Ordner/Paket). */
function frame(x, y, w, h, label, stroke) {
	return `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="12" fill="${stroke}" fill-opacity="0.04" stroke="${stroke}" stroke-width="1.6" stroke-dasharray="8 5"/>`
		+ `<text x="${x + 14}" y="${y + 23}" class="pkg" fill="${stroke}">${esc(label)}</text>`;
}

/** Linie; kind: comp (◆ besitzt), assoc (→), dep (⇢ nutzt), signal (⇢ blau), flow (dick, Akzent). */
function link(points, kind, label, at) {
	const d = points.map((p, i) => `${i ? "L" : "M"}${p[0]},${p[1]}`).join(" ");
	const dashed = kind === "dep" || kind === "signal";
	const col = kind === "signal" ? C.race[1] : kind === "flow" ? C.accent : kind === "net" ? C.cd[1] : C.ink;
	const wdt = kind === "flow" || kind === "net" ? 3.2 : 1.8;
	const mk = kind === "signal" ? "openBlue" : kind === "flow" ? "fillAcc" : kind === "net" ? "fillCd" : "open";
	let s = `<path d="${d}" fill="none" stroke="${col}" stroke-width="${wdt}"${dashed ? ' stroke-dasharray="8 5"' : ""}`;
	s += kind === "comp" ? ` marker-start="url(#diamond)" marker-end="url(#open)"/>` : ` marker-end="url(#${mk})"/>`;
	if (kind === "net2") s = s.replace('marker-end', 'marker-start="url(#fillCdS)" marker-end');
	if (label) {
		const [lx, ly, anchor = "middle"] = at;
		s += `<text x="${lx}" y="${ly}" class="lbl" text-anchor="${anchor}" fill="${col}">${esc(label)}</text>`;
	}
	return s;
}

function text(x, y, s, cls = "note", anchor = "start") {
	return `<text x="${x}" y="${y}" class="${cls}" text-anchor="${anchor}">${esc(s)}</text>`;
}

function svgDoc(title, W, H, body) {
	return `<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}" font-family="'Liberation Sans', Arial, sans-serif">
<title>${esc(title)}</title>
<defs>
 <marker id="open" viewBox="0 0 12 12" refX="11" refY="6" markerWidth="12" markerHeight="12" orient="auto"><path d="M1,1 L11,6 L1,11" fill="none" stroke="${C.ink}" stroke-width="1.6"/></marker>
 <marker id="openBlue" viewBox="0 0 12 12" refX="11" refY="6" markerWidth="12" markerHeight="12" orient="auto"><path d="M1,1 L11,6 L1,11" fill="none" stroke="${C.race[1]}" stroke-width="1.6"/></marker>
 <marker id="fillAcc" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="5" markerHeight="5" orient="auto"><path d="M0,0 L10,5 L0,10 Z" fill="${C.accent}"/></marker>
 <marker id="fillCd" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="5" markerHeight="5" orient="auto"><path d="M0,0 L10,5 L0,10 Z" fill="${C.cd[1]}"/></marker>
 <marker id="diamond" viewBox="0 0 20 12" refX="1" refY="6" markerWidth="20" markerHeight="12" orient="auto"><path d="M1,6 L10,1 L19,6 L10,11 Z" fill="${C.ink}"/></marker>
 <style>
  .st { font-size: 13px; font-style: italic; fill: ${C.muted}; text-anchor: middle; }
  .name { font-weight: bold; fill: ${C.ink}; text-anchor: middle; }
  .mem { font-family: 'Liberation Mono', Consolas, monospace; font-size: ${MONO}px; fill: ${C.ink}; }
  .txt { font-size: 16px; fill: ${C.ink}; }
  .sig { font-family: 'Liberation Mono', Consolas, monospace; font-size: ${MONO}px; fill: ${C.race[1]}; }
  .pkg { font-size: 16px; font-weight: bold; }
  .lbl { font-size: 15px; font-style: italic; }
  .note { font-size: 15px; fill: ${C.muted}; }
  .big { font-size: 22px; font-weight: bold; fill: ${C.ink}; }
 </style>
</defs>
<rect width="${W}" height="${H}" fill="#ffffff"/>
${body}
</svg>
`;
}

const docs = {};

// ---------------------------------------------------------------------------------------------
// 1. Klassendiagramm (Objektorientierung: Vererbung von Godot-Typen, Komposition, statische Helfer)
{
	const W = 1900, p = [], l = [];
	// Zeile 1: Rennen (Mitte) + Fahrzeug (links) + Etappe (rechts)
	const race = box(700, 90, 420, { st: "Node3D", name: "Race", col: C.race,
		lines: ["state: COUNTDOWN|RUNNING|FINISHED", "race_time, penalty, next_gate", "pace_notes: Array[PaceNotes.Note]", "best_ghost: GhostData"],
		ops: ["reset_car()  restart()", "codriver_hint(text)", "_on_gate_entered(i, body)"] });
	const car = box(40, 90, 380, { st: "RigidBody3D", name: "Car", col: C.car,
		lines: ["stats: CarStats", "4 Raycast-Räder, Reibkreis", "throttle/brake/steer_input", "«signal» landed / impact"],
		ops: ["wheel_states()", "place_at(xf)", "static build_model(stats, livery)"] });
	const stats = box(40, car.b + 40, 380, { st: "Resource", name: "CarStats", col: C.car,
		lines: ["id, display_name, Bewertungen 1–5", "Motor, Getriebe, Grip, Antrieb", "liveries: Array[CarLivery]"] });
	const cat = box(40, stats.b + 30, 380, { st: "statisch", name: "CarCatalog", col: C.core, lines: ["PATHS (data/cars/*.tres)"], ops: ["all(), by_id(id)"] });
	const stage = box(1400, 90, 460, { st: "Node3D", name: "StageBuilder", col: C.stage,
		lines: ["curve: Curve3D (Path3D „Mittellinie“)", "road_surface, gate_offsets", "Gelände, Fahrbahn, Tore, Zäune,", "Bäume, Felsen, Deko (MultiMesh)"],
		ops: ["transform_at(offset)", "closest_offset(pos)", "«signal» gate_entered(i, body)"] });
	const scat = box(1400, stage.b + 40, 460, { st: "statisch", name: "StageCatalog", col: C.core, lines: ["wald_01, wueste_01, schnee_01, tal_01"], ops: ["all(), by_id(id)"] });
	const pn = box(1400, scat.b + 30, 460, { st: "RefCounted", name: "PaceNotes", col: C.stage,
		lines: ["Note: art, stufe 1–6, lang, offset"], ops: ["static generate(curve, von, bis)", "static upcoming(notes, offset, n)"] });
	// Zeile 2 unter Race: Komponenten
	const y2 = race.b + 110;
	const RW = 218, RG = 12, R = (i) => 450 + i * (RW + RG);
	const cam = box(R(0), y2, RW, { st: "Camera3D", name: "CameraRig", col: C.race, lines: ["mode: CHASE|COCKPIT"], ops: ["toggle_mode()", "snap()"] });
	const ghost = box(R(1), y2, RW, { st: "Node3D", name: "GhostCar", col: C.race, lines: ["data: GhostData"], ops: ["set_time(t)"] });
	const fx = box(R(2), y2, RW, { st: "Node3D", name: "CarEffects", col: C.car, lines: ["Staub/Untergrund"], ops: ["setup(car)"] });
	const au = box(R(3), y2, RW, { st: "Node", name: "CarAudio", col: C.audio, lines: ["EngineSynth", "TireSynth, Sfx"], ops: ["play(name, vol)"] });
	const hud = box(450, Math.max(cam.b, ghost.b) + 40, 300, { st: "CanvasLayer", name: "Hud", col: C.ui,
		lines: ["Zeit, Tacho, Pace-Panel", "Bedienungshilfe, Pause"], ops: ["show_message(t, sub, s)", "set_pace_notes(n, off)"] });
	const gd = box(780, hud.y, 300, { st: "RefCounted", name: "GhostData", col: C.race, lines: ["10 Hz Position + Quaternion"], ops: ["record(), sample(t)", "save() / load_file()"] });
	// UI-Zeile
	const y3 = Math.max(hud.b, gd.b) + 90;
	const mm = box(40, y3, 300, { st: "Control", name: "MainMenu", col: C.ui, lines: ["Etappenwahl ◀ ▶"], ops: ["select_stage(i)"] });
	const cs = box(360, y3, 300, { st: "Control", name: "CarSelectMenu", col: C.ui, lines: ["3D-Vorschau (SubViewport)"], ops: ["select_car(i)", "select_livery(i)"] });
	const sm = box(680, y3, 300, { st: "Control", name: "SettingsMenu", col: C.ui, lines: ["Tasten, Schalter, Lautstärke"], ops: ["_refresh()"] });
	const cp = box(1000, y3, 300, { st: "PanelContainer", name: "CoDriverPanel", col: C.ui, lines: ["QR-Code + Adresse"], ops: ["follow: CanvasItem"] });
	const srv = box(1400, y3, 460, { st: "Node", name: "CoDriverServer", col: C.cd,
		lines: ["static current, TCPServer, token", "nur private Adressen (sonst 403)"],
		ops: ["static sync(tree), attach(race)", "stage_json(), status_data()", "send_signal(i)"] });
	const qr = box(1400, srv.b + 30, 220, { st: "RefCounted", name: "QrCode", col: C.cd, ops: ["encode(text)", "to_image()"] });
	const page = box(1640, srv.b + 30, 220, { st: "statisch", name: "CoDriverPage", col: C.cd, lines: ["HTML (Handy)"] });
	// Kern (statisch) unten
	const y4 = Math.max(cs.b, qr.b, page.b, cp.b) + 80;
	const core = [["Settings", "user://settings.cfg"], ["InputSetup", "Aktionen, 2 Tasten"], ["Surfaces", "Grip, Rollwid., Staub"], ["Toon", "Shader + Kontur"], ["UiStyle", "Farben, Knöpfe"], ["AudioSetup", "Busse"]];
	const cw = 282, cg = 22;
	const coreBoxes = core.map(([n, d], i) => box(40 + i * (cw + cg), y4, cw, { st: "statisch", name: n, col: C.core, lines: [d] }));
	p.push(frame(24, y4 - 40, core.length * (cw + cg) - cg + 32, coreBoxes[0].h + 56, "Kern – statische Hilfsklassen (scripts/core, ui_style, audio_setup)", C.core[1]));
	p.push(frame(24, 50, 412, cat.b - 50 + 16, "scripts/vehicle", C.car[1]));
	p.push(frame(1384, 50, 492, pn.b - 50 + 16, "scripts/track + race/pace_notes", C.stage[1]));
	p.push(frame(24, y3 - 40, 1292, Math.max(cs.b, mm.b) - y3 + 56, "scripts/ui – Menüs (Control)", C.ui[1]));
	p.push(frame(1384, y3 - 40, 492, Math.max(qr.b, page.b) - y3 + 56, "scripts/codriver (ADR 0014)", C.cd[1]));
	for (const b of [race, car, stats, cat, stage, scat, pn, cam, ghost, gd, fx, au, hud, mm, cs, sm, cp, srv, qr, page, ...coreBoxes]) p.push(b.svg);
	// Beziehungen
	const jy = race.b + 60;
	l.push(link([[race.x, race.y + 70], [car.r, race.y + 70]], "comp", "1 Auto", [(race.x + car.r) / 2, race.y + 62]));
	l.push(link([[race.r, race.y + 70], [stage.x, race.y + 70]], "comp", "1 Etappe (instanziert)", [(race.r + stage.x) / 2, race.y + 62]));
	l.push(link([[car.cx, car.b], [car.cx, stats.y]], "assoc", "stats", [car.cx + 8, car.b + 26, "start"]));
	// Bus: Race besitzt Kamera, Geist, Effekte, Ton, HUD (eine Raute am Besitzer)
	l.push(`<path d="M${race.cx},${race.b + 1} L${race.cx},${jy} M${hud.x - 22},${jy} L${au.cx},${jy}" fill="none" stroke="${C.ink}" stroke-width="1.8" marker-start="url(#diamond)"/>`);
	for (const b of [cam, ghost, fx, au]) l.push(link([[b.cx, jy], [b.cx, b.y]], "assoc", "", null));
	l.push(link([[hud.x - 22, jy], [hud.x - 22, hud.cy], [hud.x, hud.cy]], "assoc", "", null));
	l.push(text(race.cx + 10, race.b + 30, "besitzt (erzeugt in _ready)", "lbl"));
	l.push(link([[ghost.cx, ghost.b], [ghost.cx, gd.y]], "assoc", "", null));
	// Race nutzt PaceNotes; Server liest Race
	const gx = au.r + 14, sx = au.r + 28;
	l.push(link([[race.r, race.b - 40], [gx, race.b - 40], [gx, pn.y + 26], [pn.x, pn.y + 26]], "dep", "generate()", [race.r + 12, race.b - 48, "start"]));
	l.push(link([[stage.cx, stage.b], [stage.cx, scat.y]], "dep", "", null));
	l.push(link([[srv.x, srv.y + 26], [sx, srv.y + 26], [sx, race.b + 22], [race.r - 24, race.b + 22], [race.r - 24, race.b]], "signal", "Status lesen · Signal", [race.r - 14, race.b + 16, "start"]));
	l.push(link([[cp.r, cp.cy], [srv.x, cp.cy]], "dep", "url(), QR", [(cp.r + srv.x) / 2, cp.cy - 8]));
	l.push(link([[mm.r, mm.cy + 10], [cs.x, mm.cy + 10]], "dep", "", null));
	l.push(link([[hud.cx, hud.b], [hud.cx, sm.y - 50], [sm.cx, sm.y - 50], [sm.cx, sm.y]], "comp", "Pause → Einstellungen", [sm.cx + 8, sm.y - 58, "start"]));
	l.push(text(40, 34, "Rallye Spiel – Klassendiagramm (31 Klassen in scripts/, Auswahl)", "big"));
	l.push(text(W - 40, 34, "◆ besitzt   → verweist   ⇢ nutzt   ⇢ blau: Daten/Signal", "note", "end"));
	const H = coreBoxes[0].b + 34;
	docs.klassen = svgDoc("Rallye Spiel – Klassendiagramm", W, H, p.join("\n") + l.join("\n"));
}

// ---------------------------------------------------------------------------------------------
// 2. Szenenbaum zur Laufzeit (Rennen)
{
	const W = 1800, p = [];
	const NW = 330, IND = 60, GAP = 12;
	const node = (x, y, name, type, col, w = NW) => box(x, y, w, { st: type, name, col, nameSize: 18 });
	const line = (pts) => `<path d="${pts.map((q, i) => `${i ? "L" : "M"}${q[0]},${q[1]}`).join(" ")}" fill="none" stroke="${C.muted}" stroke-width="1.8"/>`;
	/** Eingerückte Liste (Explorer-Stil): Kinder unter dem Eltern-Knoten, Linie von dessen linker Kante. */
	function tree(parent, x, y, items) {
		let yy = y, last = null;
		for (const it of items) {
			const b = node(x, yy, it.n, it.t, it.c);
			p.push(b.svg);
			p.push(line([[parent.x + 24, b.cy], [b.x, b.cy]]));
			last = b;
			yy = b.b + GAP;
			if (it.k) yy = tree(b, x + IND, yy, it.k) ;
		}
		p.push(line([[parent.x + 24, parent.b], [parent.x + 24, last.cy]]));
		return yy;
	}
	const root = node(40, 70, "root (Window)", "Viewport", C.core, 280);
	const bf = node(400, 70, "Beifahrer", "CoDriverServer · optional, ADR 0014", C.cd, 380);
	p.push(root.svg, bf.svg, line([[root.r, root.cy], [bf.x, bf.cy]]));
	const rn = node(100, 160, "Rennen", "Race · scenes/race.tscn", C.race, 300);
	p.push(rn.svg, line([[root.x + 24, root.b], [root.x + 24, rn.cy], [rn.x, rn.cy]]));
	const left = tree(rn, 170, rn.b + 20, [
		{ n: "Etappe (wald_01 …)", t: "StageBuilder · scenes/stages/*.tscn", c: C.stage, k: [
			{ n: "Mittellinie", t: "Path3D · Curve3D (.tres)", c: C.stage },
			{ n: "Gelaende", t: "Kacheln · Trimesh-Kollision", c: C.stage },
			{ n: "Fahrbahn + Kollision", t: "Mesh · Metadatum surface", c: C.stage },
			{ n: "Tor_0 … Tor_n", t: "Area3D · Start / CP / Ziel", c: C.stage },
			{ n: "Zaeune, Baeume, Felsen", t: "StaticBody3D", c: C.stage },
			{ n: "Deko", t: "MultiMesh · ohne Kollision", c: C.stage },
			{ n: "Umgebung, Sonne", t: "WorldEnvironment · Licht", c: C.stage },
		] },
	]);
	// rechte Spalte: übrige Kinder von „Rennen“ – Linie oben herum
	const RX = 900;
	const items = [
		{ n: "Auto", t: "Car · RigidBody3D", c: C.car, k: [
			{ n: "Modell", t: "GLB aus Blender · Toon-Material", c: C.car },
			{ n: "4 Räder", t: "Raycast + Federung, Reibkreis", c: C.car },
		] },
		{ n: "CarEffects", t: "Node3D · Staub-Partikel", c: C.car },
		{ n: "CarAudio", t: "Node · EngineSynth, TireSynth, Sfx", c: C.audio },
		{ n: "Kamera", t: "CameraRig · Camera3D", c: C.race },
		{ n: "Hud", t: "CanvasLayer", c: C.ui, k: [
			{ n: "Zeit / Tacho / Fortschritt", t: "Panel · Label", c: C.ui },
			{ n: "Pace-Panel", t: "PaceIcon × 2", c: C.ui },
			{ n: "Bedienungshilfe", t: "PanelContainer", c: C.ui },
			{ n: "Pausenmenü", t: "SettingsMenu · CoDriverPanel", c: C.ui },
		] },
		{ n: "GhostCar", t: "Node3D · optional", c: C.race },
	];
	const spine = { x: RX - 60, b: rn.b + 20 };
	p.push(line([[rn.r, rn.cy], [spine.x + 24, rn.cy], [spine.x + 24, spine.b]]));
	const right = tree({ x: spine.x, b: spine.b }, RX, rn.b + 20, items);
	p.push(text(40, 38, "Szenenbaum zur Laufzeit – Rennen (Knoten entstehen in Race._ready())", "big"));
	p.push(text(1340, 110, "Hauptmenü: Hauptmenue (MainMenu)", "note"));
	p.push(text(1340, 132, "→ CarSelectMenu, SettingsMenu, CoDriverPanel", "note"));
	p.push(text(1340, 154, "Wechsel per change_scene_to_file()", "note"));
	p.push(text(1340, 186, "„Beifahrer“ hängt direkt an root und", "note"));
	p.push(text(1340, 208, "überlebt so den Wechsel Menü ↔ Rennen.", "note"));
	const H = Math.max(left, right) + 20;
	docs.szenenbaum = svgDoc("Rallye Spiel – Szenenbaum", W, H, p.join("\n"));
}

// ---------------------------------------------------------------------------------------------
// 3. Arbeitsweise mit Claude Code (Kreislauf je Baustein)
{
	const W = 1800, H = 680, p = [];
	const step = (x, y, name, lines, col, w = 330) => box(x, y, w, { name, lines, col, nameSize: 20, mono: false });
	const s1 = step(60, 110, "1  Auftrag des Users", ["Ziel + Rahmen im Chat", "z. B. „Handy-Beifahrer, nur LAN“"], C.user);
	const s2 = step(500, 110, "2  Konzept + ADR", ["Rückfragen bei echten Entscheidungen", "ADR in docs/adr/ (Kontext, Alternativen)"], C.claude);
	const s3 = step(940, 110, "3  Code im Worktree", ["GDScript, Python, Blender-Skripte", "kleine, getrennte Commits"], C.claude);
	const s4 = step(1380, 110, "4  Headless-Tests", ["run_tests.tscn (353 Prüfungen)", "Autopilot fährt jede Etappe"], C.claude, 360);
	const s5 = step(1380, 420, "5  Sichtprüfung", ["Godot-MCP: Spiel starten, Screenshots", "Browser-Pane (Handy-Ansicht)"], C.claude, 360);
	const s6 = step(940, 420, "6  Fehler beheben", ["Ursache finden, Test ergänzen", "erneut prüfen"], C.claude);
	const s7 = step(500, 420, "7  Doku", ["SESSION_LOG.md, CLAUDE.md", "ADR-Nachträge"], C.claude);
	const s8 = step(60, 420, "8  Commit → Push", ["merge --ff-only nach main", "Push nur auf Wunsch des Users"], C.user);
	p.push(...[s1, s2, s3, s4, s5, s6, s7, s8].map((b) => b.svg));
	const mid = (a, b) => [[a.r, a.cy], [b.x, b.cy]];
	p.push(link(mid(s1, s2), "flow"), link(mid(s2, s3), "flow"), link(mid(s3, s4), "flow"));
	p.push(link([[s4.cx, s4.b], [s5.cx, s5.y]], "flow"));
	p.push(link([[s5.x, s5.cy], [s6.r, s6.cy]], "flow"), link([[s6.x, s6.cy], [s7.r, s7.cy]], "flow"), link([[s7.x, s7.cy], [s8.r, s8.cy]], "flow"));
	p.push(link([[s6.cx, s6.y], [s6.cx, s3.b]], "dep", "neuer Durchlauf", [s6.cx + 10, (s6.y + s3.b) / 2 + 5, "start"]));
	p.push(link([[s8.cx, s8.y], [s8.cx, s1.b]], "dep", "nächster Baustein", [s8.cx + 10, (s8.y + s1.b) / 2 + 5, "start"]));
	p.push(text(40, 48, "Arbeitsweise: ein Baustein pro Auftrag – vom Chat bis zum Push", "big"));
	const leg = [[C.user, "User entscheidet / gibt frei"], [C.claude, "Claude Code arbeitet (Tools, Tests, Doku)"]];
	leg.forEach(([c, t], i) => {
		p.push(`<rect x="${60 + i * 520}" y="${H - 130}" width="26" height="20" rx="4" fill="${c[0]}" stroke="${c[1]}" stroke-width="2"/>`);
		p.push(text(96 + i * 520, H - 114, t, "txt"));
	});
	p.push(text(60, H - 70, "Regeln aus CLAUDE.md: Godot nur mit GODOT_MCP_RUNTIME=0 · keine fremden Assets · Downloads/Commits/Pushes nur nach OK · jede Sitzung protokolliert", "note"));
	p.push(text(60, H - 44, `11 Sitzungsabschnitte · 14 ADRs · ${COMMITS} Commits in 2 Tagen (14.–15.12.2026)`, "note"));
	docs.workflow = svgDoc("Arbeitsweise mit Claude Code", W, H, p.join("\n"));
}

// ---------------------------------------------------------------------------------------------
// 4. Handy-Beifahrer (ADR 0014)
{
	const W = 1800, H = 760, p = [];
	const phone = `<rect x="60" y="150" width="300" height="520" rx="36" fill="#1b1e24" stroke="${C.ink}" stroke-width="3"/>`
		+ `<rect x="78" y="196" width="264" height="420" rx="8" fill="#262a33"/>`
		+ `<path d="M120,560 C150,470 120,420 180,380 S260,300 300,250" fill="none" stroke="#5a5f6a" stroke-width="7"/>`
		+ `<path d="M120,560 C150,470 120,420 180,380" fill="none" stroke="${C.accent}" stroke-width="7"/>`
		+ `<circle cx="180" cy="380" r="9" fill="#e03b2e"/>`
		+ `<text x="210" y="178" class="txt" text-anchor="middle" fill="#ffffff" style="fill:#fff">Handy-Browser</text>`
		+ `<text x="210" y="600" class="txt" text-anchor="middle" style="fill:#fff">Rechts 3 · 60 m</text>`;
	p.push(phone);
	const srv = box(720, 150, 470, { st: "Node · TCPServer", name: "CoDriverServer", col: C.cd, nameSize: 21,
		lines: ["GET  /             → Seite (CoDriverPage)", "GET  /api/etappe   → Karte, Tore, Notes", "GET  /api/status   → Position, Tempo, Notes", "POST /api/signal   → Hinweis im Spiel"],
		ops: ["Token (16 Hex) · nur private IPs", "≤ 4 KB · 3 s · 16 Verbindungen", "Sperrzeit 0,6 s (429)"] });
	const race = box(1340, 150, 400, { st: "Node3D", name: "Race", col: C.race, nameSize: 21, lines: ["Auto-Position, Zeit, Zustand", "pace_notes, Etappe"], ops: ["codriver_hint(text)"] });
	const hud = box(1340, race.b + 40, 400, { name: "Hud + Sfx", col: C.ui, lines: ["Meldung „Beifahrer“", "Doppelton „hinweis“"] });
	const qr = box(720, srv.b + 50, 470, { st: "Hauptmenü / Pause", name: "CoDriverPanel + QrCode", col: C.ui, nameSize: 20, lines: ["http://192.168.x.y:8765/?t=<token>", "QR: Byte-Modus, Stufe M, Version 1–6"] });
	p.push(srv.svg, race.svg, hud.svg, qr.svg);
	p.push(link([[360, 250], [srv.x, 250]], "net", "HTTP-Polling ~7×/s (WLAN)", [540, 238]));
	p.push(link([[srv.x, 290], [360, 290]], "net", "JSON", [540, 314]));
	p.push(link([[360, 560], [600, 560], [600, 340], [srv.x, 340]], "net", "Note antippen → POST", [470, 586]));
	p.push(link([[srv.r, race.y + 60], [race.x, race.y + 60]], "signal", "status_data()", [(srv.r + race.x) / 2, race.y + 50]));
	p.push(link([[srv.r, race.y + 120], [race.x, race.y + 120]], "assoc", "send_signal()", [(srv.r + race.x) / 2, race.y + 144]));
	p.push(link([[race.cx, race.b], [race.cx, hud.y]], "assoc", "", null));
	p.push(link([[qr.x, qr.cy], [380, qr.cy], [380, 640], [360, 640]], "dep", "scannen", [390, qr.cy - 10, "start"]));
	p.push(link([[srv.cx, srv.b], [srv.cx, qr.y]], "dep", "url()", [srv.cx + 10, srv.b + 30, "start"]));
	p.push(text(40, 48, "Handy-Beifahrer: Spiel = Webserver im lokalen Netz, Handy = Browser (ADR 0014)", "big"));
	p.push(text(40, 82, "Standard aus · ein Knoten an root (überlebt Menü ↔ Rennen) · beim Ausschalten/Beenden Port + Verbindungen geschlossen · kein Internet nötig", "note"));
	docs.beifahrer = svgDoc("Handy-Beifahrer – Architektur", W, H, p.join("\n"));
}

// ---------------------------------------------------------------------------------------------
// 5. Werkzeugkette (alles per Code erzeugt)
{
	const W = 1800, H = 640, p = [];
	const b = (x, y, name, lines, col, w = 320) => box(x, y, w, { name, lines, col, nameSize: 19, mono: false });
	const bl = b(40, 110, "Blender 5.3 (headless)", ["tools/blender/make_car.py", "tools/blender/make_props.py"], C.car);
	const py = b(40, 300, "Python", ["tools/track/generate_stage.py", "Abschnitte → Curve3D, Treueprüfung"], C.stage);
	const tr = b(40, 470, "Godot-Tests", ["run_tests.tscn · autopilot.tscn", "showcase.tscn (Video)"], C.race);
	const glb = b(480, 110, "assets/models/*.glb", ["Autos, Bäume, Felsen, Kakteen …", "Materialnamen = Toon-Schnittstelle"], C.tool);
	const crv = b(480, 300, "data/stages/*_kurve.tres", ["Mittellinie, Stützpunkte alle 4 m"], C.tool);
	const gd = b(920, 230, "Godot 4.8 (Jolt, Forward+)", ["StageBuilder baut die Etappe", "Toon-Shader, synthetischer Ton", "GDScript · 31 Klassen"], C.race, 360);
	const ff = b(1420, 110, "ffmpeg + Movie Maker", ["Gameplay-Video (MP4)"], C.tool, 340);
	const lo = b(1420, 280, "LibreOffice + Node.js", ["Transkript (.odt), Präsentation (.odp)", "Kontroll-PDFs"], C.tool, 340);
	const mcp = b(1420, 450, "Godot-MCP + Browser", ["Sichtprüfung, Screenshots", "Handy-Ansicht (Edge headless)"], C.tool, 340);
	p.push(...[bl, py, tr, glb, crv, gd, ff, lo, mcp].map((x) => x.svg));
	p.push(link([[bl.r, bl.cy], [glb.x, glb.cy]], "flow"), link([[py.r, py.cy], [crv.x, crv.cy]], "flow"));
	p.push(link([[glb.r, glb.cy], [880, glb.cy], [880, gd.y + 30], [gd.x, gd.y + 30]], "flow"));
	p.push(link([[crv.r, gd.b - 16], [gd.x, gd.b - 16]], "flow"));
	p.push(link([[tr.r, tr.cy], [gd.cx, tr.cy], [gd.cx, gd.b]], "dep", "prüfen", [700, tr.cy - 10]));
	p.push(link([[gd.r, gd.y + 24], [1360, gd.y + 24], [1360, ff.cy], [ff.x, ff.cy]], "flow"));
	p.push(link([[gd.r, gd.cy], [1385, gd.cy], [1385, lo.cy], [lo.x, lo.cy]], "flow"));
	p.push(link([[gd.r, gd.b - 20], [1360, gd.b - 20], [1360, mcp.cy], [mcp.x, mcp.cy]], "flow"));
	p.push(text(40, 48, "Werkzeugkette: Assets, Strecken, Tests und Abschlussunterlagen entstehen per Skript", "big"));
	p.push(text(40, 78, "Quelle der Wahrheit = Skripte im Repo · keine fremden Assets · alles lokal und portabel (D:\\Claude\\THG\\claude-projekt\\…)", "note"));
	docs.werkzeugkette = svgDoc("Werkzeugkette", W, H, p.join("\n"));
}

fs.mkdirSync(OUT, { recursive: true });
for (const [name, svg] of Object.entries(docs)) {
	const f = path.join(OUT, `${name}.svg`);
	fs.writeFileSync(f, svg, "utf8");
	const m = /width="(\d+)" height="(\d+)"/.exec(svg);
	console.log(`${path.relative(ROOT, f)}  ${m[1]}×${m[2]}`);
}
