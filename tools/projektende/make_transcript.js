// Sitzungstranskript fürs Projektende: docs/SESSION_LOG.md → flaches ODF (.fodt) → .odt + Kontroll-PDF.
// Jede Kategorie bekommt ihre eigene Schrift:
//   User-Eingaben  (> **USER:**)   → Liberation Serif, kursiv, blau, hellblau hinterlegt
//   Befehle/MCP    (`CMD:`)        → Liberation Mono, grau hinterlegt
//   Claude         (**CLAUDE:**)   → Liberation Sans, grüner Randstrich
//
// Aufruf aus dem Projektordner:  node tools/projektende/make_transcript.js
// Ohne Abhängigkeiten (nur Node.js); LibreOffice wandelt headless um (portables Profil, siehe CLAUDE.md).
"use strict";
const fs = require("fs");
const path = require("path");
const { spawnSync, execFileSync } = require("child_process");

const ROOT = path.resolve(__dirname, "..", "..");
const SRC = path.join(ROOT, "docs", "SESSION_LOG.md");
const BUILD = path.join(ROOT, "build", "projektende");
const OUT_DIR = path.join(ROOT, "docs", "projektende");
const NAME = "rallye-spiel-transkript";
const GIT = process.env.GIT || "D:/Claude/THG/claude-projekt/git/cmd/git.exe";
const SOFFICE = process.env.SOFFICE || "D:/Claude/THG/claude-projekt/libreoffice/program/soffice.com";
const PROFILE = "file:///D:/Claude/THG/claude-projekt/libreoffice-profile";

// ---------------------------------------------------------------------------------------------
// 1. Markdown in Blöcke zerlegen

/** @typedef {{kind: string, lines: string[], level?: number, id?: string}} Block */

function parse(md) {
	/** @type {Block[]} */
	const blocks = [];
	let cur = null;
	const flush = () => {
		if (cur) blocks.push(cur);
		cur = null;
	};
	let sec = 0;
	for (const raw of md.replace(/\r/g, "").split("\n")) {
		const line = raw.replace(/\s+$/, "");
		let m;
		if ((m = /^(#{1,3})\s+(.*)$/.exec(line))) {
			flush();
			blocks.push({ kind: "h", level: m[1].length, lines: [m[2]], id: `abschnitt-${++sec}` });
		} else if (line === "---") {
			flush();
		} else if (line === "") {
			flush();
		} else if (/^>\s*\*\*USER:\*\*/.test(line)) {
			flush();
			cur = { kind: "user", lines: [line.replace(/^>\s*\*\*USER:\*\*\s*/, "")] };
		} else if (/^`CMD:`/.test(line)) {
			flush();
			cur = { kind: "cmd", lines: [line.replace(/^`CMD:`\s*/, "")] };
		} else if (/^\*\*CLAUDE:\*\*/.test(line)) {
			flush();
			cur = { kind: "claude", lines: [line.replace(/^\*\*CLAUDE:\*\*\s*/, "")] };
		} else if (cur) {
			cur.lines.push(cur.kind === "user" ? line.replace(/^>\s?/, "") : line);
		} else {
			cur = { kind: "text", lines: [line] };
		}
	}
	flush();
	return blocks;
}

/** Hart umbrochene Zeilen zu Absätzen/Listenpunkten zusammenfassen. */
function paragraphs(lines) {
	const out = []; // {list: bool, text: string}
	for (const l of lines) {
		const item = /^\s*-\s+(.*)$/.exec(l);
		if (item) out.push({ list: true, text: item[1] });
		else if (out.length && l.trim() !== "") out[out.length - 1].text += " " + l.trim();
		else if (l.trim() !== "") out.push({ list: false, text: l.trim() });
	}
	return out;
}

// ---------------------------------------------------------------------------------------------
// 2. Inline-Markup → ODF

const esc = (s) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");

/** `code`, ``code``, **fett** → Spans. In Befehlsblöcken (schon Festbreite) nur Code hervorheben. */
function inline(text, inCmd) {
	const re = /``\s?(.+?)\s?``|`([^`]+)`|\*\*(.+?)\*\*/g;
	let out = "";
	let last = 0;
	let m;
	while ((m = re.exec(text))) {
		out += esc(text.slice(last, m.index));
		const code = m[1] ?? m[2];
		if (code !== undefined) out += `<text:span text:style-name="${inCmd ? "CmdCode" : "Code"}">${esc(code)}</text:span>`;
		else out += `<text:span text:style-name="Bold">${inline(m[3], inCmd)}</text:span>`;
		last = re.lastIndex;
	}
	return out + esc(text.slice(last));
}

// ---------------------------------------------------------------------------------------------
// 3. Dokument aufbauen

const LABEL = { user: "User", cmd: "Befehl / MCP", claude: "Claude" };

function body(blocks) {
	let x = "";
	const heads = blocks.filter((b) => b.kind === "h" && b.level >= 2);
	// Inhaltsverzeichnis (Sitzungen + Abschnitte, als interne Links)
	x += `<text:p text:style-name="TocTitle">Inhalt</text:p>\n`;
	for (const h of heads) {
		const style = h.level === 2 ? "Toc1" : "Toc2";
		x += `<text:p text:style-name="${style}"><text:a xlink:type="simple" xlink:href="#${h.id}">${inline(h.lines[0], false)}</text:a></text:p>\n`;
	}
	x += `<text:p text:style-name="Toc1"><text:a xlink:type="simple" xlink:href="#anhang">Anhang – Projektverlauf (ADRs, Commits)</text:a></text:p>\n`;
	x += `<text:p text:style-name="PageBreak"/>\n`;

	let firstH1 = true;
	let started = false; // Vorspann vor der ersten Sitzung (Formatbeschreibung) entfällt – das Deckblatt hat die Legende
	let group = null; // aufeinanderfolgende Blöcke gleicher Art → eine Tabelle (ein durchgehender Kasten)
	const closeGroup = () => {
		if (group) x += `</table:table>\n`;
		group = null;
	};
	for (const b of blocks) {
		if (b.kind === "h" && b.level === 2) started = true;
		if (!started) continue;
		if (b.kind !== group) closeGroup();
		if (b.kind === "h") {
			if (b.level === 1 && firstH1) {
				firstH1 = false;
				continue; // Titel steht schon auf dem Deckblatt
			}
			const st = b.level === 2 ? "H1" : "H2";
			x += `<text:h text:style-name="${st}" text:outline-level="${b.level - 1}"><text:bookmark text:name="${b.id}"/>${inline(b.lines[0], false)}</text:h>\n`;
			continue;
		}
		const paras = paragraphs(b.lines);
		if (b.kind === "text") {
			for (const p of paras) x += `<text:p text:style-name="${p.list ? "TextList" : "Text"}">${p.list ? "• " : ""}${inline(p.text, false)}</text:p>\n`;
			continue;
		}
		if (group === null) {
			group = b.kind;
			x += tableOpen(b.kind);
		}
		x += row(b.kind, paras.map((p) => ({ list: p.list, xml: inline(p.text, b.kind === "cmd") })));
	}
	closeGroup();
	return x;
}

const BASE = { user: "User", cmd: "Cmd", claude: "Claude" };

/** Kasten = Tabelle mit zwei Spalten (Etikett | Inhalt), damit alle Zeilen bündig umbrechen. */
function tableOpen(kind) {
	return `<table:table table:style-name="Tbl"><table:table-column table:style-name="ColL"/><table:table-column table:style-name="ColR"/>\n`;
}

function row(kind, paras) {
	const base = BASE[kind];
	const content = paras.map((p) => `<text:p text:style-name="${p.list ? base + "List" : base}">${p.list ? "• " : ""}${p.xml}</text:p>`).join("");
	return `<table:table-row><table:table-cell table:style-name="${base}CellL" office:value-type="string"><text:p text:style-name="LabelP"><text:span text:style-name="${base}Label">${LABEL[kind]}</text:span></text:p></table:table-cell><table:table-cell table:style-name="${base}CellR" office:value-type="string">${content}</table:table-cell></table:table-row>\n`;
}

function legend() {
	return tableOpen("user") + row("user", [{ xml: "Eingaben und Entscheidungen des Users (Liberation Serif, kursiv)" }]) + "</table:table>\n"
		+ tableOpen("cmd") + row("cmd", [{ xml: "ausgeführte Kommandos und Godot-MCP-Aufrufe (Liberation Mono)" }]) + "</table:table>\n"
		+ tableOpen("claude") + row("claude", [{ xml: "Überlegungen, Befunde und Entscheidungen von Claude (Liberation Sans)" }]) + "</table:table>\n";
}

/** Tabellen-, Spalten- und Zellenformate (automatische Stile). */
function tableStyles() {
	const cell = (name, bg, borderLeft) => `<style:style style:name="${name}" style:family="table-cell"><style:table-cell-properties fo:padding-left="0.2cm" fo:padding-right="0.2cm" fo:padding-top="0.08cm" fo:padding-bottom="0.08cm" fo:background-color="${bg}" fo:border-top="none" fo:border-bottom="none" fo:border-right="none" fo:border-left="${borderLeft}"/></style:style>`;
	const kinds = { User: ["#eef3fb", "#3b6fd6"], Cmd: ["#f0f0f0", "#9a9a9a"], Claude: ["#ffffff", "#4a7c2c"] };
	return [
		`<style:style style:name="Tbl" style:family="table"><style:table-properties style:width="16.8cm" table:align="left" fo:margin-top="0.2cm" fo:margin-bottom="0cm"/></style:style>`,
		`<style:style style:name="ColL" style:family="table-column"><style:table-column-properties style:column-width="3.1cm"/></style:style>`,
		`<style:style style:name="ColR" style:family="table-column"><style:table-column-properties style:column-width="13.7cm"/></style:style>`,
		...Object.entries(kinds).flatMap(([k, [bg, line]]) => [cell(k + "CellL", bg, `0.11cm solid ${line}`), cell(k + "CellR", bg, "none")]),
	].join("\n");
}

function titlePage(stats) {
	const today = new Date().toISOString().slice(0, 10);
	return `
<text:p text:style-name="CoverSpace"/>
<text:p text:style-name="CoverTitle">Rallye Spiel</text:p>
<text:p text:style-name="CoverSub">Sitzungstranskript der Entwicklung mit Claude Code</text:p>
<text:p text:style-name="CoverMeta">Offline-Rallye in Low-Poly-3D · Godot 4.8 · Stand ${today}</text:p>
<text:p text:style-name="CoverMeta">${stats.sessions} Sitzungen · ${stats.sections} Abschnitte · ${stats.user} User-Eingaben · ${stats.cmd} Befehle/MCP-Aufrufe · ${stats.claude} Claude-Einträge</text:p>
<text:p text:style-name="CoverSpaceSmall"/>
<text:p text:style-name="LegendTitle">Legende – jede Kategorie hat ihre eigene Schrift</text:p>
${legend()}
<text:p text:style-name="CoverSpaceSmall"/>
<text:p text:style-name="CoverNote">Quelle: docs/SESSION_LOG.md, docs/adr/ und der Git-Verlauf im Repository github.com/triebma24-alt/gdt_t2_rally_game. Erzeugt mit tools/projektende/make_transcript.js.</text:p>
<text:p text:style-name="PageBreak"/>
`;
}

function para(name, { font, size = "10.5pt", style, weight, color = "#1e1e1e", bg, border, ml = "0cm", mt = "0cm", mb = "0.12cm", pad = "0cm", keep, tab, align, extra = "" }) {
	const pp = [
		`fo:margin-left="${ml}"`, `fo:margin-top="${mt}"`, `fo:margin-bottom="${mb}"`, `fo:line-height="125%"`,
		bg ? `fo:background-color="${bg}"` : "",
		border ? `fo:border-left="${border}"` : "",
		`fo:padding-left="${pad}"`, `fo:padding-right="${pad === "0cm" ? "0cm" : "0.15cm"}"`,
		`fo:padding-top="${pad === "0cm" ? "0cm" : "0.06cm"}"`, `fo:padding-bottom="${pad === "0cm" ? "0cm" : "0.06cm"}"`,
		keep ? `fo:keep-with-next="always"` : "",
		align ? `fo:text-align="${align}"` : "",
		extra,
	].filter(Boolean).join(" ");
	const tp = [
		font ? `style:font-name="${font}"` : "", `fo:font-size="${size}"`, `fo:color="${color}"`,
		style ? `fo:font-style="${style}"` : "", weight ? `fo:font-weight="${weight}"` : "",
	].filter(Boolean).join(" ");
	const tabs = tab ? `<style:tab-stops><style:tab-stop style:position="${tab}"/></style:tab-stops>` : "";
	return `<style:style style:name="${name}" style:family="paragraph" style:parent-style-name="Standard"><style:paragraph-properties ${pp}>${tabs}</style:paragraph-properties><style:text-properties ${tp}/></style:style>`;
}

function categoryStyles(base, o) {
	// Kasten (Hintergrund, Randstrich, Innenabstand) kommt von der Tabellenzelle; hier nur die Schrift.
	const font = { font: o.font, size: o.size, style: o.style, color: o.color, mt: "0cm", mb: "0.04cm" };
	return [
		para(base, font),
		para(base + "List", { ...font, ml: "0.4cm", extra: 'fo:text-indent="-0.35cm"' }),
	].join("\n");
}

function document(blocks) {
	const stats = {
		sessions: blocks.filter((b) => b.kind === "h" && b.level === 2).length,
		sections: blocks.filter((b) => b.kind === "h" && b.level === 3).length,
		user: blocks.filter((b) => b.kind === "user").length,
		cmd: blocks.filter((b) => b.kind === "cmd").length,
		claude: blocks.filter((b) => b.kind === "claude").length,
	};
	const USER = { font: "Liberation Serif", style: "italic", size: "11pt", color: "#1d4690", bg: "#eef3fb", border: "0.11cm solid #3b6fd6", pad: "0.2cm" };
	const CMD = { font: "Liberation Mono", size: "8.8pt", color: "#2b2b2b", bg: "#f0f0f0", border: "0.11cm solid #9a9a9a", pad: "0.2cm" };
	const CLAUDE = { font: "Liberation Sans", size: "10.3pt", color: "#1e1e1e", border: "0.11cm solid #4a7c2c", pad: "0.2cm" };
	const styles = [
		para("Text", { font: "Liberation Sans", mb: "0.12cm" }),
		para("TextList", { font: "Liberation Sans", ml: "0.6cm", mb: "0.05cm", extra: 'fo:text-indent="-0.35cm"' }),
		categoryStyles("User", USER),
		categoryStyles("Cmd", CMD),
		categoryStyles("Claude", CLAUDE),
		para("H1", { font: "Liberation Sans", size: "17pt", weight: "bold", color: "#8a3f0c", mt: "0.2cm", mb: "0.25cm", keep: true, extra: 'fo:border-bottom="0.06cm solid #e8892b"' }),
		para("H2", { font: "Liberation Sans", size: "12.5pt", weight: "bold", color: "#a24d12", mt: "0.45cm", mb: "0.05cm", keep: true }),
		para("TocTitle", { font: "Liberation Sans", size: "17pt", weight: "bold", color: "#8a3f0c", mb: "0.3cm" }),
		para("Toc1", { font: "Liberation Sans", size: "11pt", weight: "bold", color: "#8a3f0c", mt: "0.2cm", mb: "0.05cm" }),
		para("Toc2", { font: "Liberation Sans", size: "10pt", ml: "0.6cm", mb: "0.02cm" }),
		para("CoverSpace", { mt: "4.5cm" }),
		para("CoverSpaceSmall", { mt: "1.2cm" }),
		para("CoverTitle", { font: "Liberation Sans", size: "40pt", weight: "bold", color: "#8a3f0c", align: "center", mb: "0.2cm" }),
		para("CoverSub", { font: "Liberation Serif", size: "17pt", style: "italic", color: "#a24d12", align: "center", mb: "0.6cm" }),
		para("CoverMeta", { font: "Liberation Sans", size: "10.5pt", color: "#555555", align: "center", mb: "0.1cm" }),
		para("CoverNote", { font: "Liberation Sans", size: "9pt", color: "#777777", align: "center" }),
		para("LegendTitle", { font: "Liberation Sans", size: "12pt", weight: "bold", color: "#8a3f0c", mb: "0.1cm" }),
		para("Footer", { font: "Liberation Sans", size: "8.5pt", color: "#777777", align: "center" }),
		para("LabelP", { font: "Liberation Sans", size: "8pt", mt: "0.07cm", mb: "0cm" }),
		`<style:style style:name="PageBreak" style:family="paragraph"><style:paragraph-properties fo:break-after="page"/></style:style>`,
		`<style:style style:name="Code" style:family="text"><style:text-properties style:font-name="Liberation Mono" fo:font-size="90%" fo:background-color="#e8ece4" fo:hyphenate="false"/></style:style>`,
		`<style:style style:name="CmdCode" style:family="text"><style:text-properties fo:color="#0d3c73" fo:hyphenate="false"/></style:style>`,
		`<style:style style:name="Bold" style:family="text"><style:text-properties fo:font-weight="bold"/></style:style>`,
		...["User", "Cmd", "Claude"].map((k, i) => `<style:style style:name="${k}Label" style:family="text"><style:text-properties style:font-name="Liberation Sans" fo:font-size="8pt" fo:font-style="normal" fo:font-weight="bold" fo:letter-spacing="0.03cm" fo:color="${["#3b6fd6", "#6d6d6d", "#4a7c2c"][i]}" style:text-transform="uppercase"/></style:style>`),
	].join("\n");

	return `<?xml version="1.0" encoding="UTF-8"?>
<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0"
 xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0"
 xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0"
 xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0"
 xmlns:svg="urn:oasis:names:tc:opendocument:xmlns:svg-compatible:1.0"
 xmlns:xlink="http://www.w3.org/1999/xlink"
 xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0"
 xmlns:dc="http://purl.org/dc/elements/1.1/"
 xmlns:meta="urn:oasis:names:tc:opendocument:xmlns:meta:1.0"
 office:version="1.3" office:mimetype="application/vnd.oasis.opendocument.text">
<office:meta>
 <dc:title>Rallye Spiel – Sitzungstranskript</dc:title>
 <dc:subject>Entwicklung des Rallye Spiels (Godot 4.8) mit Claude Code</dc:subject>
 <meta:initial-creator>Max mit Claude Code</meta:initial-creator>
 <dc:language>de-DE</dc:language>
</office:meta>
<office:font-face-decls>
 <style:font-face style:name="Liberation Serif" svg:font-family="'Liberation Serif'" style:font-family-generic="roman"/>
 <style:font-face style:name="Liberation Sans" svg:font-family="'Liberation Sans'" style:font-family-generic="swiss"/>
 <style:font-face style:name="Liberation Mono" svg:font-family="'Liberation Mono'" style:font-family-generic="modern" style:font-pitch="fixed"/>
</office:font-face-decls>
<office:styles>
 <style:default-style style:family="paragraph"><style:paragraph-properties fo:hyphenation-ladder-count="no-limit"/><style:text-properties style:font-name="Liberation Sans" fo:font-size="10.5pt" fo:language="de" fo:country="DE" fo:hyphenate="true"/></style:default-style>
 <style:style style:name="Standard" style:family="paragraph"/>
 ${styles}
</office:styles>
<office:automatic-styles>
 ${tableStyles()}
 <style:page-layout style:name="pm1">
  <style:page-layout-properties fo:page-width="21cm" fo:page-height="29.7cm" fo:margin-top="1.8cm" fo:margin-bottom="1.4cm" fo:margin-left="2.2cm" fo:margin-right="2cm"/>
  <style:footer-style><style:header-footer-properties fo:min-height="0.6cm" fo:margin-top="0.4cm"/></style:footer-style>
 </style:page-layout>
</office:automatic-styles>
<office:master-styles>
 <style:master-page style:name="Standard" style:page-layout-name="pm1">
  <style:footer><text:p text:style-name="Footer">Rallye Spiel – Sitzungstranskript · Seite <text:page-number text:select-page="current"/> von <text:page-count/></text:p></style:footer>
 </style:master-page>
</office:master-styles>
<office:body><office:text>
${titlePage(stats)}
${body(blocks)}
${appendix()}
</office:text></office:body>
</office:document>
`;
}

/** Anhang „Projektverlauf“: alle ADRs (Titel + Status) und alle Commits (Datum, Kurz-Hash, Betreff). */
function appendix() {
	let x = `<text:p text:style-name="PageBreak"/>\n<text:h text:style-name="H1" text:outline-level="1"><text:bookmark text:name="anhang"/>Anhang – Projektverlauf</text:h>\n`;
	x += `<text:h text:style-name="H2" text:outline-level="2">A.1 Architekturentscheidungen (docs/adr/)</text:h>\n`;
	const adrDir = path.join(ROOT, "docs", "adr");
	const adrs = fs.readdirSync(adrDir).filter((f) => /^\d{4}-.*\.md$/.test(f) && !f.startsWith("0000"));
	x += tableOpen("claude");
	for (const f of adrs) {
		const md = fs.readFileSync(path.join(adrDir, f), "utf8");
		const title = (/^#\s+(.*)$/m.exec(md) || [, f])[1].replace(/`/g, "");
		const status = ((/\*\*Status:\*\*\s*(.*)$/m.exec(md) || [, ""])[1]).trim();
		const date = ((/\*\*Datum:\*\*\s*(.*)$/m.exec(md) || [, ""])[1]).trim();
		x += row("claude", [{ xml: `<text:span text:style-name="Bold">${esc(title)}</text:span>` + (status || date ? ` – ${esc([status, date].filter(Boolean).join(", "))}` : "") }]);
	}
	x += `</table:table>\n`;
	let log = [];
	try {
		log = execFileSync(GIT, ["-C", ROOT, "log", "--reverse", "--date=short", "--format=%ad %h %s"], { encoding: "utf8" }).trim().split("\n");
	} catch (e) {
		log = ["(Git-Verlauf nicht verfügbar)"];
	}
	x += `<text:h text:style-name="H2" text:outline-level="2">A.2 Commit-Verlauf (${log.length} Commits, älteste zuerst)</text:h>\n`;
	x += tableOpen("cmd") + row("cmd", log.map((l) => ({ xml: esc(l) }))) + `</table:table>\n`;
	return x;
}

// ---------------------------------------------------------------------------------------------
// 4. Schreiben und umwandeln

function convert(src, format) {
	const r = spawnSync(SOFFICE, [`-env:UserInstallation=${PROFILE}`, "--headless", "--convert-to", format, "--outdir", OUT_DIR, src], { encoding: "utf8" });
	if (r.status !== 0) throw new Error(`LibreOffice (${format}) fehlgeschlagen: ${r.stderr || r.stdout}`);
}

const blocks = parse(fs.readFileSync(SRC, "utf8"));
fs.mkdirSync(BUILD, { recursive: true });
fs.mkdirSync(OUT_DIR, { recursive: true });
const fodt = path.join(BUILD, NAME + ".fodt");
fs.writeFileSync(fodt, document(blocks), "utf8");
convert(fodt, "odt");
convert(path.join(OUT_DIR, NAME + ".odt"), "pdf");
const counts = blocks.reduce((a, b) => ((a[b.kind] = (a[b.kind] || 0) + 1), a), {});
console.log("Blöcke:", JSON.stringify(counts));
for (const ext of ["odt", "pdf"]) {
	const f = path.join(OUT_DIR, `${NAME}.${ext}`);
	console.log(`${path.relative(ROOT, f)}  ${(fs.statSync(f).size / 1024).toFixed(0)} KB`);
}
