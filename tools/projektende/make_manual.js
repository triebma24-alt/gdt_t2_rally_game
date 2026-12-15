// Spielanleitung zum Herunterladen: docs/SPIELANLEITUNG.md → flaches ODF (.fodt, Bilder eingebettet)
// → docs/download/Rallye-Spiel-Spielanleitung.odt + .pdf
// Aufruf: node tools/projektende/make_manual.js   (Node + LibreOffice portabel, siehe CLAUDE.md)
// Unterstützt das Markdown der Anleitung: # / ## Überschriften, Absätze, - und 1. Listen, Tabellen,
// > Tipp-Kästen, ![Bild](pfad) auf eigener Zeile, **fett**, `code`.
"use strict";
const fs = require("fs");
const path = require("path");
const { spawnSync } = require("child_process");

const ROOT = path.resolve(__dirname, "..", "..");
const SRC = path.join(ROOT, "docs", "SPIELANLEITUNG.md");
const BUILD = path.join(ROOT, "build", "anleitung");
const OUT_DIR = path.join(ROOT, "docs", "download");
const NAME = "Rallye-Spiel-Spielanleitung";
const TOOLS = process.env.TOOLS || "D:/Claude/THG/claude-projekt";
const SOFFICE = process.env.SOFFICE || path.join(TOOLS, "libreoffice", "program", "soffice.com");
const PROFILE = "file:///" + path.join(TOOLS, "libreoffice-profile").replace(/\\/g, "/");
const TEXT_W = 17.0; // nutzbare Breite in cm
const COL = { ink: "#22262b", muted: "#5d6670", accent: "#e8892b", dark: "#8a3f0c", pale: "#fff4e8", line: "#f0d3b0", head: "#22262b" };

const esc = (s) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
const inline = (s) => esc(s)
	.replace(/\*\*(.+?)\*\*/g, '<text:span text:style-name="B">$1</text:span>')
	.replace(/`([^`]+)`/g, '<text:span text:style-name="C">$1</text:span>');

/** PNG-Größe aus dem Dateikopf. */
function pngSize(file) {
	const b = fs.readFileSync(file);
	return [b.readUInt32BE(16), b.readUInt32BE(20)];
}

let imgNo = 0;
function image(rel, alt) {
	const file = path.resolve(path.dirname(SRC), rel);
	const [w, h] = pngSize(file);
	const phone = h > w; // Handy-Screenshot hochkant → schmal
	const dw = phone ? 6.0 : TEXT_W, dh = (dw * h) / w;
	const data = fs.readFileSync(file).toString("base64");
	return `<text:p text:style-name="Img"><draw:frame draw:name="Bild${++imgNo}" draw:style-name="fr" text:anchor-type="as-char" svg:width="${dw}cm" svg:height="${dh.toFixed(3)}cm">`
		+ `<draw:image><office:binary-data>${data}</office:binary-data></draw:image><svg:title>${esc(alt)}</svg:title></draw:frame></text:p>`
		+ `<text:p text:style-name="Cap">${esc(alt)}</text:p>`;
}

function table(rows) {
	const cells = rows.map((r) => r.replace(/^\||\|$/g, "").split("|").map((c) => c.trim()));
	const head = cells[0], body = cells.slice(2);
	const n = head.length;
	const widths = n === 3 && head[0] === "Aktion" ? [9, 4, 4] : n === 3 ? [5.2, 2.2, 9.6] : [5.5, 11.5];
	let x = `<table:table table:style-name="T">` + widths.map((w, i) => `<table:table-column table:style-name="TC${String(w).replace(".", "_")}"/>`).join("");
	const row = (r, th, alt) => `<table:table-row>${r.map((c) => `<table:table-cell table:style-name="${th ? "TH" : alt ? "TDa" : "TD"}" office:value-type="string"><text:p text:style-name="${th ? "THp" : "TDp"}">${inline(c)}</text:p></table:table-cell>`).join("")}</table:table-row>`;
	x += row(head, true) + body.map((r, i) => row(r, false, i % 2)).join("") + `</table:table>`;
	return { x, widths };
}

function body(md) {
	const lines = md.replace(/\r/g, "").split("\n");
	let out = "", i = 0, title = "";
	const colStyles = new Set();
	while (i < lines.length) {
		const l = lines[i];
		let m;
		if (/^\s*$/.test(l)) { i++; continue; }
		if ((m = /^# (.*)/.exec(l))) { title = m[1]; i++; continue; }
		if ((m = /^## (.*)/.exec(l))) { out += `<text:h text:style-name="H1" text:outline-level="1">${inline(m[1])}</text:h>`; i++; continue; }
		if ((m = /^### (.*)/.exec(l))) { out += `<text:h text:style-name="H2" text:outline-level="2">${inline(m[1])}</text:h>`; i++; continue; }
		if ((m = /^!\[(.*?)\]\((.*?)\)/.exec(l))) { out += image(m[2], m[1]); i++; continue; }
		if (l.startsWith("|")) {
			const rows = [];
			while (i < lines.length && lines[i].startsWith("|")) rows.push(lines[i++]);
			const t = table(rows);
			t.widths.forEach((w) => colStyles.add(`<style:style style:name="TC${String(w).replace(".", "_")}" style:family="table-column"><style:table-column-properties style:column-width="${w}cm" style:rel-column-width="${Math.round(w * 1000)}*"/></style:style>`));
			out += t.x;
			continue;
		}
		if (l.startsWith(">")) {
			let t = "";
			while (i < lines.length && lines[i].startsWith(">")) t += " " + lines[i++].replace(/^>\s?/, "");
			out += `<text:p text:style-name="Tip">${inline(t.trim())}</text:p>`;
			continue;
		}
		if ((m = /^(\s*)(-|\d+\.)\s+(.*)/.exec(l))) {
			const ordered = /\d/.test(m[2]);
			let n = 0;
			while (i < lines.length && (m = /^(\s*)(-|\d+\.)\s+(.*)/.exec(lines[i]))) {
				let t = m[3];
				i++;
				while (i < lines.length && /^\s{2,}\S/.test(lines[i]) && !/^\s*(-|\d+\.)\s/.test(lines[i])) t += " " + lines[i++].trim();
				n++;
				const mark = ordered ? `<text:span text:style-name="Num">${n}.</text:span><text:tab/>` : `<text:span text:style-name="Dot">●</text:span><text:tab/>`;
				out += `<text:p text:style-name="Li">${mark}${inline(t)}</text:p>`;
			}
			continue;
		}
		let t = l.trim();
		i++;
		while (i < lines.length && lines[i].trim() && !/^(#|!\[|\||>|\s*(-|\d+\.)\s)/.test(lines[i])) t += " " + lines[i++].trim();
		out += `<text:p text:style-name="P">${inline(t)}</text:p>`;
	}
	return { out, title, colStyles: [...colStyles].join("\n") };
}

function pstyle(name, o) {
	const pp = [`fo:margin-top="${o.mt || "0cm"}"`, `fo:margin-bottom="${o.mb || "0.18cm"}"`, `fo:line-height="${o.lh || "130%"}"`,
		o.ml ? `fo:margin-left="${o.ml}"` : "", o.indent ? `fo:text-indent="${o.indent}"` : "", o.align ? `fo:text-align="${o.align}"` : "",
		o.bg ? `fo:background-color="${o.bg}"` : "", o.border || "", o.pad ? `fo:padding="${o.pad}"` : "", o.keep ? `fo:keep-with-next="always"` : "", o.extra || ""].filter(Boolean).join(" ");
	const tp = [`style:font-name="${o.font || "Liberation Sans"}"`, `fo:font-size="${o.size || "10.5pt"}"`, `fo:color="${o.color || COL.ink}"`,
		o.bold ? `fo:font-weight="bold"` : "", o.italic ? `fo:font-style="italic"` : ""].filter(Boolean).join(" ");
	const tabs = o.tab ? `<style:tab-stops><style:tab-stop style:position="${o.tab}"/></style:tab-stops>` : "";
	return `<style:style style:name="${name}" style:family="paragraph"><style:paragraph-properties ${pp}>${tabs}</style:paragraph-properties><style:text-properties ${tp}/></style:style>`;
}

function document(md) {
	const { out, title, colStyles } = body(md);
	const cover = fs.readFileSync(path.join(ROOT, "docs", "readme", "banner.png")).toString("base64");
	const [cw, ch] = pngSize(path.join(ROOT, "docs", "readme", "banner.png"));
	const today = new Date().toISOString().slice(0, 10).split("-").reverse().join(".");
	const cell = (name, bg, extra = "") => `<style:style style:name="${name}" style:family="table-cell"><style:table-cell-properties fo:background-color="${bg}" fo:padding="0.14cm" fo:border-bottom="0.03cm solid ${COL.line}" fo:border-top="none" fo:border-left="none" fo:border-right="none" ${extra}/></style:style>`;
	return `<?xml version="1.0" encoding="UTF-8"?>
<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0"
 xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0"
 xmlns:svg="urn:oasis:names:tc:opendocument:xmlns:svg-compatible:1.0" xmlns:draw="urn:oasis:names:tc:opendocument:xmlns:drawing:1.0"
 xmlns:xlink="http://www.w3.org/1999/xlink" xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0"
 xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:meta="urn:oasis:names:tc:opendocument:xmlns:meta:1.0"
 office:version="1.3" office:mimetype="application/vnd.oasis.opendocument.text">
<office:meta><dc:title>${esc(title)}</dc:title><dc:language>de-DE</dc:language><meta:initial-creator>Max mit Claude Code</meta:initial-creator></office:meta>
<office:font-face-decls>
 <style:font-face style:name="Liberation Sans" svg:font-family="'Liberation Sans'" style:font-family-generic="swiss"/>
 <style:font-face style:name="Liberation Mono" svg:font-family="'Liberation Mono'" style:font-family-generic="modern" style:font-pitch="fixed"/>
</office:font-face-decls>
<office:styles>
 <style:default-style style:family="paragraph"><style:text-properties style:font-name="Liberation Sans" fo:font-size="10.5pt" fo:language="de" fo:country="DE" fo:hyphenate="true"/></style:default-style>
 <style:style style:name="Standard" style:family="paragraph"/>
 ${pstyle("P", {})}
 ${pstyle("Li", { ml: "0.6cm", indent: "-0.5cm", tab: "0cm", mb: "0.1cm" })}
 ${pstyle("H1", { size: "17pt", bold: true, color: COL.dark, mt: "0.5cm", mb: "0.22cm", keep: true, border: `fo:border-bottom="0.06cm solid ${COL.accent}"`, extra: 'fo:padding-bottom="0.08cm"' })}
 ${pstyle("H2", { size: "13pt", bold: true, color: COL.dark, mt: "0.3cm", mb: "0.12cm", keep: true })}
 ${pstyle("Tip", { bg: COL.pale, border: `fo:border-left="0.12cm solid ${COL.accent}"`, pad: "0.2cm", mt: "0.15cm", mb: "0.25cm", italic: true })}
 ${pstyle("Img", { align: "center", mt: "0.2cm", mb: "0.05cm", keep: true })}
 ${pstyle("Cap", { align: "center", size: "9pt", italic: true, color: COL.muted, mb: "0.3cm" })}
 ${pstyle("THp", { size: "10pt", bold: true, color: "#ffffff", mb: "0cm", lh: "120%" })}
 ${pstyle("TDp", { size: "10pt", mb: "0cm", lh: "120%" })}
 ${pstyle("CoverT", { size: "34pt", bold: true, color: COL.head, mt: "0.6cm", mb: "0.1cm" })}
 ${pstyle("CoverS", { size: "15pt", color: COL.dark, mb: "0.6cm" })}
 ${pstyle("CoverM", { size: "10pt", color: COL.muted, mb: "0.1cm" })}
 ${pstyle("Foot", { size: "8.5pt", color: COL.muted, align: "center", mb: "0cm" })}
 <style:style style:name="B" style:family="text"><style:text-properties fo:font-weight="bold"/></style:style>
 <style:style style:name="C" style:family="text"><style:text-properties style:font-name="Liberation Mono" fo:font-size="92%" fo:color="${COL.dark}" fo:background-color="${COL.pale}" fo:hyphenate="false"/></style:style>
 <style:style style:name="Dot" style:family="text"><style:text-properties fo:color="${COL.accent}" fo:font-size="70%"/></style:style>
 <style:style style:name="Num" style:family="text"><style:text-properties fo:color="${COL.accent}" fo:font-weight="bold"/></style:style>
</office:styles>
<office:automatic-styles>
 <style:style style:name="fr" style:family="graphic"><style:graphic-properties style:vertical-pos="top" style:vertical-rel="baseline" fo:border="none"/></style:style>
 <style:style style:name="T" style:family="table"><style:table-properties style:width="${TEXT_W}cm" table:align="left" fo:margin-top="0.15cm" fo:margin-bottom="0.3cm"/></style:style>
 ${colStyles}
 ${cell("TH", COL.head)}${cell("TD", "#ffffff")}${cell("TDa", "#fbf7f2")}
 <style:style style:name="Brk" style:family="paragraph" style:parent-style-name="P"><style:paragraph-properties fo:break-before="page"/></style:style>
 <style:page-layout style:name="pm"><style:page-layout-properties fo:page-width="21cm" fo:page-height="29.7cm" fo:margin-top="1.6cm" fo:margin-bottom="1.3cm" fo:margin-left="2cm" fo:margin-right="2cm"/>
  <style:footer-style><style:header-footer-properties fo:min-height="0.5cm" fo:margin-top="0.35cm"/></style:footer-style></style:page-layout>
</office:automatic-styles>
<office:master-styles><style:master-page style:name="Standard" style:page-layout-name="pm">
 <style:footer><text:p text:style-name="Foot">Rallye Spiel – Spielanleitung · Seite <text:page-number text:select-page="current"/> von <text:page-count/></text:p></style:footer>
</style:master-page></office:master-styles>
<office:body><office:text>
<text:p text:style-name="Img"><draw:frame draw:name="Titelbild" draw:style-name="fr" text:anchor-type="as-char" svg:width="${TEXT_W}cm" svg:height="${(TEXT_W * ch / cw).toFixed(3)}cm"><draw:image><office:binary-data>${cover}</office:binary-data></draw:image><svg:title>Rallye Spiel</svg:title></draw:frame></text:p>
<text:p text:style-name="CoverT">${esc(title.split("–")[1] ? title.split("–")[1].trim() : title)}</text:p>
<text:p text:style-name="CoverS">Rallye Spiel · Offline-Rallye in Low-Poly-3D</text:p>
<text:p text:style-name="CoverM">Stand ${today} · github.com/triebma24-alt/gdt_t2_rally_game</text:p>
${out}
</office:text></office:body></office:document>
`;
}

function convert(src, fmt) {
	const r = spawnSync(SOFFICE, [`-env:UserInstallation=${PROFILE}`, "--headless", "--convert-to", fmt, "--outdir", OUT_DIR, src], { encoding: "utf8" });
	if (r.status !== 0) throw new Error(`LibreOffice (${fmt}): ${r.stderr || r.stdout}`);
}

fs.mkdirSync(BUILD, { recursive: true });
fs.mkdirSync(OUT_DIR, { recursive: true });
const fodt = path.join(BUILD, `${NAME}.fodt`);
fs.writeFileSync(fodt, document(fs.readFileSync(SRC, "utf8")), "utf8");
convert(fodt, "odt");
convert(path.join(OUT_DIR, `${NAME}.odt`), "pdf");
for (const ext of ["odt", "pdf"]) {
	const f = path.join(OUT_DIR, `${NAME}.${ext}`);
	console.log(`${path.relative(ROOT, f)}  ${Math.round(fs.statSync(f).size / 1024)} KB`);
}
