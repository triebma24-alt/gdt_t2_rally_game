class_name CoDriverPage
extends RefCounted
## Mobile Web-Oberfläche des Handy-Beifahrers (ADR 0014): eine Seite ohne externe Dateien/Schriften.
## Holt /api/etappe einmal (Karte, Notes), dann /api/status ~7×/s; Antippen einer Note -> /api/signal.

const HTML := r"""<!DOCTYPE html>
<html lang="de">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta name="theme-color" content="#16181d">
<title>Rallye Spiel – Beifahrer</title>
<style>
  :root { --bg:#16181d; --panel:#23262e; --text:#f2f0ea; --dim:#a9a69e; --acc:#eb8524; --warn:#ff5a43; --ok:#5ccf6a; }
  * { box-sizing:border-box; -webkit-tap-highlight-color:transparent; }
  html,body { margin:0; height:100%; background:var(--bg); color:var(--text);
    font-family:system-ui,-apple-system,"Segoe UI",Roboto,sans-serif; }
  body { display:flex; flex-direction:column; padding:env(safe-area-inset-top) 10px 10px; }
  header { display:flex; align-items:center; gap:10px; padding:10px 2px 6px; }
  #dot { width:12px; height:12px; border-radius:50%; background:#666; flex:none; }
  #dot.ok { background:var(--ok); } #dot.bad { background:var(--warn); }
  #titel { font-weight:700; font-size:17px; flex:1; white-space:nowrap; overflow:hidden; text-overflow:ellipsis; }
  #zeit { font-variant-numeric:tabular-nums; font-size:20px; font-weight:700; }
  #mapwrap { position:relative; flex:1 1 46%; min-height:200px; background:var(--panel); border-radius:14px; overflow:hidden; }
  canvas { width:100%; height:100%; display:block; }
  #info { position:absolute; left:10px; bottom:8px; font-size:14px; color:var(--dim); font-variant-numeric:tabular-nums; }
  #mode { position:absolute; right:8px; top:8px; background:#0008; color:var(--text); border:1px solid #fff3;
    border-radius:10px; padding:7px 11px; font-size:14px; }
  #bar { height:5px; background:#0005; position:absolute; left:0; right:0; top:0; }
  #bar i { display:block; height:100%; width:0; background:var(--acc); }
  #notes { display:flex; flex-direction:column; gap:8px; margin-top:10px; }
  .note { display:flex; align-items:center; gap:14px; background:var(--panel); border-radius:14px; padding:10px 14px;
    border:2px solid transparent; transition:border-color .15s, transform .1s; user-select:none; }
  .note:active { transform:scale(.98); }
  .note.sent { border-color:var(--acc); }
  .note svg { flex:none; }
  .note .t { flex:1; font-size:20px; font-weight:650; }
  .note .d { font-size:18px; color:var(--dim); font-variant-numeric:tabular-nums; }
  .note.first { padding:14px; }
  .note.first .t { font-size:30px; } .note.first .d { font-size:24px; color:var(--text); }
  .note.warn .t { color:var(--warn); }
  #hint { text-align:center; color:var(--dim); font-size:13px; margin-top:8px; }
  #overlay { position:fixed; inset:0; display:flex; align-items:center; justify-content:center; text-align:center;
    background:#16181df0; font-size:20px; padding:30px; line-height:1.4; white-space:pre-line; }
  #overlay[hidden] { display:none; }
</style>
</head>
<body>
<header><span id="dot"></span><span id="titel">Beifahrer</span><span id="zeit">–</span></header>
<div id="mapwrap"><div id="bar"><i></i></div><canvas id="map"></canvas>
  <button id="mode" type="button">Karte: Norden</button><div id="info"></div></div>
<div id="notes"></div>
<div id="hint">Note antippen = Hinweis im Spiel</div>
<div id="overlay">Verbinde …</div>
<script>
"use strict";
const token = new URLSearchParams(location.search).get("t") || "";
const $ = (id) => document.getElementById(id);
let stage = null, status = null, headingUp = false, failures = 0, stageKey = "";

function show(msg) { $("overlay").textContent = msg; $("overlay").hidden = !msg; }
function fmt(t) { const m = Math.floor(t / 60), s = t - m * 60; return String(m).padStart(2, "0") + ":" + s.toFixed(2).padStart(5, "0"); }

async function api(path, opts) {
  const r = await fetch(path + (path.includes("?") ? "&" : "?") + "t=" + encodeURIComponent(token), Object.assign({cache: "no-store"}, opts || {}));
  if (r.status === 403) throw new Error("token");
  return r;
}

async function loadStage() {
  const r = await api("/api/etappe");
  stage = await r.json();
  stageKey = stage.rennen ? stage.titel : "";
  $("titel").textContent = stage.rennen ? stage.titel : "Beifahrer";
}

async function tick() {
  try {
    const r = await api("/api/status");
    status = await r.json();
    failures = 0;
    $("dot").className = "ok";
    if (!status.rennen) { stage = null; show("Warte auf eine Etappe …\nIm Spiel eine Etappe starten."); }
    else {
      if (!stage || !stage.rennen || status.etappe !== stageKey) await loadStage();
      show("");
      render();
    }
  } catch (e) {
    failures++;
    $("dot").className = "bad";
    if (e.message === "token") { show("Kein Zugang – bitte den QR-Code im Spiel neu scannen."); setTimeout(tick, 3000); return; }
    if (failures > 3) show("Verbindung zum Spiel verloren …\nIst der Handy-Beifahrer im Spiel noch eingeschaltet?");
  }
  setTimeout(tick, 140);
}

function noteIcon(n, size) {
  const s = size, c = n.warnung ? "#ff5a43" : "#f2f0ea";
  let path;
  if (n.art === "kuppe") path = `<path d="M${s*.12} ${s*.72} Q${s*.5} ${s*.05} ${s*.88} ${s*.72}" fill="none" stroke="${c}" stroke-width="${s*.09}" stroke-linecap="round"/>`;
  else if (n.art === "senke") path = `<path d="M${s*.12} ${s*.3} Q${s*.5} ${s*.97} ${s*.88} ${s*.3}" fill="none" stroke="${c}" stroke-width="${s*.09}" stroke-linecap="round"/>`;
  else {
    const dir = n.art === "links" ? -1 : 1, bend = (7 - Math.min(n.stufe, 6)) / 7;
    const ex = s * .5 + dir * s * (.12 + .3 * bend), ey = s * (.45 - .3 * bend * (n.stufe === 0 ? -0.6 : 1));
    const hx = ex + dir * s * .02;
    path = `<path d="M${s*.5} ${s*.92} L${s*.5} ${s*.55} Q${s*.5} ${s*.25} ${ex} ${ey}" fill="none" stroke="${c}" stroke-width="${s*.09}" stroke-linecap="round"/>` +
      `<circle cx="${hx}" cy="${ey}" r="${s*.08}" fill="${c}"/>` +
      `<text x="${s*.5 - dir*s*.28}" y="${s*.9}" font-size="${s*.34}" font-weight="700" fill="${c}" text-anchor="middle">${n.stufe === 0 ? "H" : n.stufe}</text>`;
  }
  return `<svg width="${s}" height="${s}" viewBox="0 0 ${s} ${s}">${path}</svg>`;
}

function renderNotes() {
  const box = $("notes");
  const next = (status.naechste || []).map((x) => Object.assign({}, stage.notes[x.i], {dist: x.dist}));
  const key = next.map((n) => n.i + ":" + Math.round(n.dist / 10)).join(",");
  if (box.dataset.key === key) return;
  box.dataset.key = key;
  box.innerHTML = "";
  if (status.zustand === "ziel") { box.innerHTML = '<div class="note first"><span class="t">Im Ziel – ' + fmt(status.zeit) + '</span></div>'; return; }
  next.forEach((n, k) => {
    const el = document.createElement("div");
    el.className = "note" + (k === 0 ? " first" : "") + (n.warnung ? " warn" : "");
    const d = n.dist <= 5 ? "jetzt" : Math.round(n.dist / 10) * 10 + " m";
    el.innerHTML = noteIcon(n, k === 0 ? 64 : 42) + `<span class="t">${n.text}</span><span class="d">${d}</span>`;
    el.addEventListener("click", () => signal(n.i, el));
    box.appendChild(el);
  });
}

async function signal(i, el) {
  el.classList.add("sent");
  setTimeout(() => el.classList.remove("sent"), 600);
  try { await api("/api/signal?n=" + i, {method: "POST"}); if (navigator.vibrate) navigator.vibrate(40); } catch (e) {}
}

function render() {
  $("zeit").textContent = status.zustand === "countdown" ? "Start" : fmt(status.zeit);
  $("bar").firstChild.style.width = (status.fortschritt * 100).toFixed(1) + "%";
  $("info").textContent = status.tempo + " km/h · Gang " + status.gang + " · " + status.untergrund + (status.pause ? " · Pause" : "");
  renderNotes();
  drawMap();
}

function drawMap() {
  const cv = $("map"), dpr = window.devicePixelRatio || 1;
  const w = cv.clientWidth, h = cv.clientHeight;
  if (cv.width !== Math.round(w * dpr) || cv.height !== Math.round(h * dpr)) { cv.width = Math.round(w * dpr); cv.height = Math.round(h * dpr); }
  const g = cv.getContext("2d");
  g.setTransform(dpr, 0, 0, dpr, 0, 0);
  g.clearRect(0, 0, w, h);
  const P = stage.punkte;
  let minx = Infinity, maxx = -Infinity, minz = Infinity, maxz = -Infinity;
  for (const p of P) { minx = Math.min(minx, p[0]); maxx = Math.max(maxx, p[0]); minz = Math.min(minz, p[1]); maxz = Math.max(maxz, p[1]); }
  const pad = 26;
  g.save();
  let scale;
  if (headingUp) {
    scale = Math.min(w, h) / 320;
    g.translate(w / 2, h * 0.68);
    g.rotate(-status.richtung);
    g.scale(scale, scale);
    g.translate(-status.x, -status.z);
  } else {
    scale = Math.min((w - pad * 2) / (maxx - minx), (h - pad * 2) / (maxz - minz));
    g.translate((w - (maxx - minx) * scale) / 2, (h - (maxz - minz) * scale) / 2);
    g.scale(scale, scale);
    g.translate(-minx, -minz);
  }
  const lw = (px) => px / scale;
  g.lineJoin = "round"; g.lineCap = "round";
  g.strokeStyle = "#5b5f69"; g.lineWidth = lw(7);
  g.beginPath(); P.forEach((p, k) => k ? g.lineTo(p[0], p[1]) : g.moveTo(p[0], p[1])); g.stroke();
  const driven = Math.min(P.length, Math.floor(status.offset / 8) + 1);
  g.strokeStyle = "#eb8524"; g.lineWidth = lw(4);
  g.beginPath(); for (let k = 0; k < driven; k++) { k ? g.lineTo(P[k][0], P[k][1]) : g.moveTo(P[k][0], P[k][1]); } g.lineTo(status.x, status.z); g.stroke();
  stage.tore.forEach((t, k) => {
    g.fillStyle = k === 0 ? "#3fbf5a" : (k === stage.tore.length - 1 ? "#e0342a" : "#f2c21a");
    const r = lw(k === 0 || k === stage.tore.length - 1 ? 7 : 5);
    g.fillRect(t.x - r, t.z - r, r * 2, r * 2);
  });
  const nextIds = new Set((status.naechste || []).map((x) => x.i));
  for (const n of stage.notes) {
    if (!nextIds.has(n.i)) continue;
    g.fillStyle = n.warnung ? "#ff5a43" : "#f2f0ea";
    g.beginPath(); g.arc(n.x, n.z, lw(5), 0, Math.PI * 2); g.fill();
  }
  g.translate(status.x, status.z);
  g.rotate(status.richtung);
  const s = lw(11);
  g.fillStyle = "#ffffff"; g.strokeStyle = "#e0342a"; g.lineWidth = lw(3);
  g.beginPath(); g.moveTo(0, -s); g.lineTo(s * .7, s * .8); g.lineTo(0, s * .45); g.lineTo(-s * .7, s * .8); g.closePath(); g.fill(); g.stroke();
  g.restore();
}

$("mode").addEventListener("click", () => { headingUp = !headingUp; $("mode").textContent = headingUp ? "Karte: Fahrtrichtung" : "Karte: Norden"; if (stage && status) drawMap(); });
window.addEventListener("resize", () => { if (stage && status && status.rennen) drawMap(); });
if (!token) show("Bitte den QR-Code im Spiel scannen (Adresse mit Zugangscode).");
else tick();
</script>
</body>
</html>
"""
