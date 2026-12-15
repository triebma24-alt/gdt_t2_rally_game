// Erzeugt das Klassendiagramm (UML-Stil) als SVG: docs/projektende/snake-garden-klassendiagramm.svg
// Aufruf (im Ordner spiel/): node tools/projektende/class_diagram.js
// Inhalt von Hand gepflegt – bei Architekturänderungen hier anpassen (Quelle: scripts/, ADR 0003).
"use strict";
const fs = require("fs");
const path = require("path");

const ROOT = path.resolve(__dirname, "..", "..");
const OUT = path.join(ROOT, "docs", "projektende", "snake-garden-klassendiagramm.svg");

const W = 1800;
const MONO = 14, LINE = 19, CHAR = MONO * 0.6;
const C = {
	ink: "#1e2a18", muted: "#5b6b52", green: "#2f5a1c", line: "#4a7c2c",
	auto: "#eef3fb", autoLine: "#3b6fd6", logic: "#f1f8e6", view: "#fff7e6", viewLine: "#c98a1a",
	util: "#f3f3f3", utilLine: "#8a8a8a",
};

const esc = (s) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");

/** Klassenbox: Kopf (Stereotyp + Name), Attribute, Methoden. Höhe ergibt sich aus dem Inhalt. */
function box(id, x, y, w, { st, name, attrs = [], ops = [], fill, stroke }) {
	const head = st ? 50 : 34;
	const hA = attrs.length ? attrs.length * LINE + 10 : 0;
	const hO = ops.length ? ops.length * LINE + 10 : 0;
	const h = head + hA + hO;
	let s = `<g id="${id}">`;
	s += `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="6" fill="${fill}" stroke="${stroke}" stroke-width="2"/>`;
	s += `<rect x="${x}" y="${y}" width="${w}" height="${head}" rx="6" fill="${stroke}" fill-opacity="0.14"/>`;
	if (st) s += `<text x="${x + w / 2}" y="${y + 18}" class="st">«${esc(st)}»</text>`;
	s += `<text x="${x + w / 2}" y="${y + head - 11}" class="name">${esc(name)}</text>`;
	let cy = y + head;
	const section = (lines) => {
		s += `<line x1="${x}" y1="${cy}" x2="${x + w}" y2="${cy}" stroke="${stroke}" stroke-width="1.2"/>`;
		lines.forEach((l, i) => {
			const cls = l.startsWith("«signal»") ? "sig" : "mem";
			s += `<text x="${x + 10}" y="${cy + 19 + i * LINE}" class="${cls}">${esc(l)}</text>`;
		});
		cy += lines.length * LINE + 10;
	};
	if (attrs.length) section(attrs);
	if (ops.length) section(ops);
	s += `</g>`;
	for (const l of [...attrs, ...ops]) {
		if (l.length * CHAR + 20 > w) console.warn(`Warnung: Zeile zu breit in ${name}: ${l}`);
	}
	return { svg: s, x, y, w, h, cx: x + w / 2, cy: y + h / 2, r: x + w, b: y + h };
}

/** Rahmen für eine Gruppe (Paket). */
function frame(x, y, w, h, label, stroke) {
	return `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="10" fill="none" stroke="${stroke}" stroke-width="1.6" stroke-dasharray="7 5"/>`
		+ `<text x="${x + 14}" y="${y + 22}" class="pkg" fill="${stroke}">${esc(label)}</text>`;
}

/** Verbindung als Polylinie; kind: comp (Komposition ◆), assoc (→), dep (gestrichelt ⇢), signal (gestrichelt, blau). */
function link(points, kind, label, labelAt) {
	const d = points.map((p, i) => `${i ? "L" : "M"}${p[0]},${p[1]}`).join(" ");
	const dashed = kind === "dep" || kind === "signal";
	const col = kind === "signal" ? C.autoLine : C.ink;
	let s = `<path d="${d}" fill="none" stroke="${col}" stroke-width="1.8"${dashed ? ' stroke-dasharray="8 5"' : ""}`;
	s += kind === "comp" ? ` marker-start="url(#diamond)" marker-end="url(#open)"/>` : ` marker-end="url(#${kind === "signal" ? "openBlue" : "open"})"/>`;
	if (label) {
		const [lx, ly, anchor = "middle"] = labelAt;
		s += `<text x="${lx}" y="${ly}" class="lbl" text-anchor="${anchor}" fill="${col}">${esc(label)}</text>`;
	}
	return s;
}

// ---------------------------------------------------------------------------------------------
// Boxen

const parts = [];
const AY = 52; // Autoload-Zeile
const aw = 278, ag = 12, ax0 = 34;
const A = (i) => ax0 + i * (aw + ag);
const auto = { fill: C.auto, stroke: C.autoLine, st: "Autoload" };
const gs = box("GameSettings", A(0), AY, aw, { ...auto, name: "GameSettings", attrs: ["«signal» changed(key)", "color_scheme, music_track", "bindings, last_config"], ops: ["set_value(key, value)"] });
const sm = box("SaveManager", A(1), AY, aw, { ...auto, name: "SaveManager", attrs: ["highscores: Dictionary"], ops: ["submit(key, entry): int", "best(key): int"] });
const am = box("AudioManager", A(2), AY, aw, { ...auto, name: "AudioManager", attrs: ["MUSIC_FILES (3 × CC0)"], ops: ["play(sound, pitch)", "play_music() / stop_music()"] });
const ir = box("InputRouter", A(3), AY, aw, { ...auto, name: "InputRouter", attrs: ["«signal» direction_requested", "«signal» pause_requested"], ops: ["apply_bindings()"] });
const lo = box("Loc", A(4), AY, aw, { ...auto, name: "Loc", attrs: ["LANGUAGES = [de, en]"], ops: ["set_language(lang)"] });
const sr = box("SceneRouter", A(5), AY, aw, { ...auto, name: "SceneRouter", attrs: ["TITLE, SETUP, GAME …"], ops: ["goto(path)", "apply_theme()"] });
const autoBottom = Math.max(gs.b, sm.b, am.b, ir.b, lo.b, sr.b);
parts.push(frame(20, 16, W - 40, autoBottom - 16 + 14, "Autoloads (global, scripts/autoload/)", C.autoLine));
parts.push(gs.svg, sm.svg, am.svg, ir.svg, lo.svg, sr.svg);

const MY = autoBottom + 110; // Logik-Zeile
const game = box("Game", 40, MY, 330, { st: "Node2D", name: "Game", fill: "#ffffff", stroke: C.green,
	attrs: ["state: State", "cfg: GameConfig", "logic: SnakeLogic", "_acc, _interval: float"],
	ops: ["_process(delta)  ⟵ Tick-Takt", "_on_direction(dir)", "_handle_events(events)"] });
const logic = box("SnakeLogic", 500, MY, 400, { st: "RefCounted", name: "SnakeLogic", fill: C.logic, stroke: C.line,
	attrs: ["rng: RandomNumberGenerator", "body, prev_body: Array[Vector2i]", "dir, dir_queue", "walls, stones, items, effects", "score, interval, alive"],
	ops: ["setup(cfg)", "queue_direction(d): bool", "step(): Array[Dictionary]", "current_interval(): float"] });
const cfg = box("GameConfig", 1010, MY, 350, { st: "RefCounted", name: "GameConfig", fill: C.logic, stroke: C.line,
	attrs: ["MODES, SPEEDS, GRIDS", "modes: Array[String]", "maze_index, speed, grid", "items, rng_seed"],
	ops: ["has_mode(mode): bool", "highscore_key(): String", "to_dict(): Dictionary"] });
const defs = box("ItemDefs", 1440, MY, 326, { st: "statisch", name: "ItemDefs", fill: C.util, stroke: C.utilLine,
	attrs: ["APPLE … BOMB (8 Arten)", "DATA, MAX_SPECIALS"], ops: ["lifetime(type): float", "effect_duration(type)"] });
const maze = box("MazeLibrary", 1440, defs.b + 26, 326, { st: "statisch", name: "MazeLibrary", fill: C.util, stroke: C.utilLine,
	attrs: ["NAMES (4 Karten)"], ops: ["build(index, size): Dictionary"] });
parts.push(game.svg, logic.svg, cfg.svg, defs.svg, maze.svg);

const VY = Math.max(game.b, logic.b, cfg.b, maze.b) + 100; // Darstellungs-Zeile
const view = { fill: C.view, stroke: C.viewLine, st: "Node2D" };
const vw = 236, vg = 14, vx0 = 56;
const V = (i) => vx0 + i * (vw + vg);
const bv = box("BoardView", V(0), VY, vw, { ...view, name: "BoardView", attrs: ["logic, cell, scheme"], ops: ["_draw()"] });
const iv = box("ItemView", V(1), VY, vw, { ...view, name: "ItemView", attrs: ["logic, alpha"], ops: ["_draw()"] });
const sv = box("SnakeView", V(2), VY, vw, { ...view, name: "SnakeView", attrs: ["logic, alpha"], ops: ["head_pixel()", "_draw()"] });
const fx = box("FxView", V(3), VY, vw, { ...view, name: "FxView", ops: ["burst(pos, color)", "float_text(pos, text)"] });
const hud = box("Hud", V(4) + 18, VY, 290, { st: "CanvasLayer", name: "Hud", fill: C.view, stroke: C.viewLine,
	attrs: ["«signal» restart/menu_pressed"], ops: ["update_state(logic, delta)", "show_game_over(…)"] });
const cs = box("ColorSchemes", 1410, VY, 356, { st: "statisch", name: "ColorSchemes", fill: C.util, stroke: C.utilLine,
	attrs: ["ORDER = garden, neon, night"], ops: ["get_scheme(id): Dictionary"] });
const ip = box("ItemPainter", 1410, cs.b + 22, 356, { st: "statisch", name: "ItemPainter", fill: C.util, stroke: C.utilLine,
	ops: ["draw_item(canvas, type, …)"] });
const viewsBottom = Math.max(bv.b, iv.b, sv.b, fx.b);
parts.push(frame(36, VY - 38, V(3) + vw - 36 + 20, viewsBottom - VY + 52, "Darstellung – zeichnet nur, ändert keinen Zustand", C.viewLine));
parts.push(bv.svg, iv.svg, sv.svg, fx.svg, hud.svg, cs.svg, ip.svg);

// ---------------------------------------------------------------------------------------------
// Beziehungen

const links = [];
// Game besitzt Logik, Views und HUD
links.push(link([[game.r, game.y + 70], [logic.x, game.y + 70]], "comp", "1 logic", [(game.r + logic.x) / 2, game.y + 62]));
links.push(link([[game.x + 110, game.b], [game.x + 110, VY - 38]], "comp", "erzeugt 4 Views", [game.x + 122, (game.b + VY - 38) / 2 + 5, "start"]));
const hudY = logic.b + 58;
links.push(link([[game.x + 250, game.b], [game.x + 250, hudY], [hud.cx, hudY], [hud.cx, hud.y]], "comp", "1 hud", [hud.cx + 10, hudY - 8, "start"]));
// Logik ↔ Konfiguration und statische Daten
links.push(link([[logic.r, logic.y + 70], [cfg.x, logic.y + 70]], "assoc", "cfg", [(logic.r + cfg.x) / 2, logic.y + 62]));
links.push(link([[cfg.r, defs.y + 40], [defs.x, defs.y + 40]], "dep", "", null));
links.push(link([[logic.r - 60, logic.b], [logic.r - 60, logic.b + 26], [maze.x - 30, logic.b + 26], [maze.x - 30, maze.cy], [maze.x, maze.cy]], "dep", "Hindernisse, Item-Daten", [logic.r - 40, logic.b + 20, "start"]));
// Views lesen den Zustand (prev/cur + alpha)
links.push(link([[logic.cx, VY - 38], [logic.cx, logic.b]], "dep", "lesen Zustand (prev/cur + alpha)", [logic.cx - 10, VY - 48, "end"]));
const helpX = cs.x - 14;
parts.push(frame(helpX, cs.y - 38, cs.w + 28, ip.b - cs.y + 52, "Hilfsklassen (statisch)", C.utilLine));
const viewsFrameB = viewsBottom + 14, helpY = viewsFrameB + 30;
links.push(link([[fx.cx, viewsFrameB], [fx.cx, helpY], [helpX, helpY]], "dep", "Farben, Item-Grafik", [fx.cx + 12, helpY - 8, "start"]));
// Signale und Dienste der Autoloads
links.push(link([[ir.cx, ir.b], [ir.cx, autoBottom + 72], [game.cx + 60, autoBottom + 72], [game.cx + 60, game.y]], "signal", "direction_requested / pause_requested", [game.cx + 72, autoBottom + 64, "start"]));
links.push(link([[game.cx - 60, game.y], [game.cx - 60, autoBottom + 42], [sm.cx, autoBottom + 42], [sm.cx, sm.b]], "dep", "Highscores, Sounds, Szenenwechsel", [sm.cx + 12, autoBottom + 36, "start"]));

// ---------------------------------------------------------------------------------------------

const bottom = Math.max(viewsBottom + 60, ip.b + 14);
const H = Math.ceil(bottom + 20);
const svg = `<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}" font-family="'Liberation Sans', Arial, sans-serif">
<title>Snake Garden – Klassendiagramm (v1.0)</title>
<defs>
 <marker id="open" viewBox="0 0 12 12" refX="11" refY="6" markerWidth="12" markerHeight="12" orient="auto"><path d="M1,1 L11,6 L1,11" fill="none" stroke="${C.ink}" stroke-width="1.6"/></marker>
 <marker id="openBlue" viewBox="0 0 12 12" refX="11" refY="6" markerWidth="12" markerHeight="12" orient="auto"><path d="M1,1 L11,6 L1,11" fill="none" stroke="${C.autoLine}" stroke-width="1.6"/></marker>
 <marker id="diamond" viewBox="0 0 20 12" refX="1" refY="6" markerWidth="20" markerHeight="12" orient="auto"><path d="M1,6 L10,1 L19,6 L10,11 Z" fill="${C.ink}"/></marker>
 <style>
  .st { font-size: 13px; font-style: italic; fill: ${C.muted}; text-anchor: middle; }
  .name { font-size: 19px; font-weight: bold; fill: ${C.ink}; text-anchor: middle; }
  .mem { font-family: 'Liberation Mono', Consolas, monospace; font-size: ${MONO}px; fill: ${C.ink}; }
  .sig { font-family: 'Liberation Mono', Consolas, monospace; font-size: ${MONO}px; fill: ${C.autoLine}; }
  .pkg { font-size: 15px; font-weight: bold; }
  .lbl { font-size: 14px; font-style: italic; }
 </style>
</defs>
<rect width="${W}" height="${H}" fill="#ffffff"/>
${parts.join("\n")}
${links.join("\n")}
</svg>
`;


fs.mkdirSync(path.dirname(OUT), { recursive: true });
fs.writeFileSync(OUT, svg, "utf8");
console.log(`${path.relative(ROOT, OUT)}  (${W}×${H}, Inhalt bis y=${bottom})`);
