"""Erzeugt die Mittellinie einer Etappe als Godot-Curve3D-Ressource (.tres) – ADR 0005.

Aufruf:  python tools/track/generate_stage.py <etappe>     (z. B. wald_01)
Ausgabe: data/stages/<etappe>_kurve.tres  (wird vom Path3D der Etappenszene referenziert)

Eine Etappe wird wie ein Rallye-Aufschrieb als Abschnittsliste beschrieben:
  ("G", länge)                 Gerade
  ("L"|"R", winkel_grad, radius) Links-/Rechtskurve
Höhen: sanfte Wellen (Summe von Sinus) + gezielte Kuppen ("K", distanz, höhe, breite).
Danach ist der Path3D im Godot-Editor frei editierbar; dieses Skript dient nur dem Erstentwurf.
"""
import math
import os
import random
import sys

STAGES = {
    "wald_01": dict(
        seed=11,
        height_amp=7.0,
        segments=[
            ("G", 120), ("R", 60, 80), ("G", 90), ("L", 90, 45), ("G", 150), ("R", 30, 150),
            ("L", 40, 120), ("G", 100), ("R", 120, 35), ("G", 80), ("L", 70, 60), ("R", 50, 90),
            ("G", 200), ("L", 25, 250), ("R", 80, 50), ("G", 120), ("L", 60, 70), ("R", 40, 110),
            ("G", 150), ("R", 90, 40), ("L", 45, 90), ("G", 180),
        ],
        crests=[(560, 2.2, 14.0), (1330, 2.8, 16.0), (2050, 1.8, 12.0)],
    ),
    # Wüste/Schotter: schneller, lange Geraden mit Sprungkuppen, wenige enge Kehren
    "wueste_01": dict(
        seed=29,
        height_amp=9.0,
        segments=[
            ("G", 160), ("R", 40, 140), ("G", 220), ("L", 75, 55), ("G", 140), ("R", 110, 38),
            ("G", 180), ("L", 35, 170), ("G", 240), ("R", 60, 75), ("L", 50, 95), ("G", 200),
            ("R", 95, 40), ("G", 150), ("L", 45, 120), ("G", 230),
        ],
        crests=[(400, 2.6, 16.0), (760, 2.8, 16.0), (1180, 2.2, 16.0), (1700, 3.0, 17.0), (2120, 2.0, 15.0)],
    ),
    # Schnee: technisch, mittlere Radien, zwei Haarnadeln, sanfte Kuppen (wenig Grip -> nicht zu schnell)
    "schnee_01": dict(
        seed=37,
        height_amp=8.0,
        segments=[
            ("G", 130), ("L", 55, 70), ("G", 110), ("R", 80, 50), ("L", 45, 85), ("G", 160),
            ("R", 150, 22), ("G", 120), ("L", 60, 65), ("R", 35, 140), ("G", 180), ("L", 90, 45),
            ("G", 100), ("R", 55, 80), ("G", 140), ("L", 140, 24), ("G", 130), ("R", 40, 110),
            ("G", 160),
        ],
        crests=[(470, 1.8, 16.0), (1050, 2.2, 16.0), (1720, 2.0, 16.0)],
    ),
    # Tal: fließende Kurvenfolgen mit großen Radien zwischen Wiesen, eine Kehre, zwei Kuppen
    "tal_01": dict(
        seed=47,
        height_amp=6.0,
        segments=[
            ("G", 140), ("R", 45, 120), ("L", 50, 110), ("R", 40, 130), ("G", 160), ("L", 70, 85),
            ("R", 60, 95), ("G", 120), ("L", 30, 200), ("G", 140), ("R", 120, 32), ("G", 110),
            ("L", 55, 100), ("R", 50, 110), ("L", 45, 120), ("G", 150), ("R", 70, 75), ("G", 170),
        ],
        crests=[(620, 2.4, 16.0), (1480, 2.6, 16.0)],
    ),
}

STEP = 2.0          # Abtastung der Rohlinie in Metern (waagerechter Abstand, exakt gleichmäßig)
CONTROL_EVERY = 2   # jeder n-te Abtastpunkt wird Kontrollpunkt (=> 4 m; bei 24 m flachten Kuppen auf ~10–20 % ab)
MIN_CREST_FIDELITY = 0.9  # Kuppen müssen in der fertigen Kurve mind. so stark ausgeprägt sein wie geplant


def polyline(segments):
    x = z = 0.0
    heading = 0.0  # 0 = Richtung -Z (Godot vorwärts); positiv = nach rechts
    pts = [(x, z)]
    for seg in segments:
        if seg[0] == "G":
            n = max(1, int(seg[1] / STEP))
            for _ in range(n):
                x += math.sin(heading) * STEP
                z -= math.cos(heading) * STEP
                pts.append((x, z))
        else:
            sign = 1.0 if seg[0] == "R" else -1.0
            angle = math.radians(seg[1])
            radius = seg[2]
            n = max(1, int(angle * radius / STEP))
            dphi = angle / n * sign
            ds = angle * radius / n
            for _ in range(n):
                heading += dphi / 2
                x += math.sin(heading) * ds
                z -= math.cos(heading) * ds
                heading += dphi / 2
                pts.append((x, z))
    return pts


def resample(pts, step=STEP):
    """Polylinie auf exakt gleichen waagerechten Abstand bringen (Kurvenabschnitte haben sonst
    leicht längere Schritte -> Höhen und Kuppen würden entlang der Strecke verrutschen)."""
    d = [0.0]
    for a, b in zip(pts, pts[1:]):
        d.append(d[-1] + math.hypot(b[0] - a[0], b[1] - a[1]))
    out = []
    i = 0
    x = 0.0
    while x <= d[-1] + 1e-6:
        while i < len(d) - 2 and d[i + 1] < x:
            i += 1
        f = (x - d[i]) / max(d[i + 1] - d[i], 1e-9)
        f = min(max(f, 0.0), 1.0)
        out.append((pts[i][0] + (pts[i + 1][0] - pts[i][0]) * f, pts[i][1] + (pts[i + 1][1] - pts[i][1]) * f))
        x += step
    return out


def bezier_points(ctrl, tangents, per_segment=24):
    """Fertige Curve3D (Catmull-Rom als Bezier) dicht auswerten – für die Treueprüfung."""
    out = []
    for i in range(len(ctrl) - 1):
        p0, p3 = ctrl[i], ctrl[i + 1]
        p1 = [p0[k] + tangents[i][k] for k in range(3)]
        p2 = [p3[k] - tangents[i + 1][k] for k in range(3)]
        for j in range(per_segment):
            t = j / per_segment
            u = 1 - t
            out.append([u * u * u * p0[k] + 3 * u * u * t * p1[k] + 3 * u * t * t * p2[k] + t * t * t * p3[k] for k in range(3)])
    out.append(list(ctrl[-1]))
    return out


def fidelity(raw, curve_pts, crests):
    """Vergleicht die fertige Kurve mit der Rohlinie über die waagerechte Strecke:
    max. Lage-/Höhenabweichung und Ausprägung jeder Kuppe (Höhen-Krümmung Kurve / Plan)."""
    xz = resample([(p[0], p[2]) for p in curve_pts])
    # Höhen der Kurve auf dieselbe waagerechte Teilung bringen
    d = [0.0]
    for a, b in zip(curve_pts, curve_pts[1:]):
        d.append(d[-1] + math.hypot(b[0] - a[0], b[2] - a[2]))
    ys = []
    j = 0
    for i in range(len(xz)):
        x = i * STEP
        while j < len(d) - 2 and d[j + 1] < x:
            j += 1
        f = min(max((x - d[j]) / max(d[j + 1] - d[j], 1e-9), 0.0), 1.0)
        ys.append(curve_pts[j][1] + (curve_pts[j + 1][1] - curve_pts[j][1]) * f)
    n = min(len(xz), len(raw))
    lat = max(math.hypot(xz[i][0] - raw[i][0], xz[i][1] - raw[i][2]) for i in range(n))
    hgt = max(abs(ys[i] - raw[i][1]) for i in range(n))
    w = 4

    def vc(h, i):
        return (h[i + w] - 2 * h[i] + h[i - w]) / ((w * STEP) ** 2)

    rh = [p[1] for p in raw]
    ratios = []
    for cd, ch, cw in crests:
        i = int(round(cd / STEP))
        plan = vc(rh, i)
        got = min(vc(ys, k) for k in range(i - 3, i + 4)) if ch > 0 else max(vc(ys, k) for k in range(i - 3, i + 4))
        ratios.append(got / plan)
    return lat, hgt, ratios


def heights(n, seed, amp, crests):
    rng = random.Random(seed)
    waves = [(rng.uniform(250, 600), rng.uniform(0, math.tau), rng.uniform(0.5, 1.0)) for _ in range(3)]
    out = []
    for i in range(n):
        d = i * STEP
        h = sum(a * math.sin(d / wl * math.tau + ph) for wl, ph, a in waves) / 2.2 * amp
        for cd, ch, cw in crests:
            h += ch * math.exp(-((d - cd) / cw) ** 2 * 2.0)
        out.append(h)
    # Start auf Höhe 0 und die ersten ~80 m sanft einblenden (flacher Startbereich)
    base = out[0]
    for i in range(n):
        t = min(1.0, i / 60.0)
        out[i] = (out[i] - base) * t * t * (3 - 2 * t)
    return out


def check_self_intersection(pts, min_dist=35.0):
    worst = None
    for i in range(0, len(pts), 5):
        for j in range(i + 60, len(pts), 5):
            dx = pts[i][0] - pts[j][0]
            dz = pts[i][1] - pts[j][1]
            d = math.hypot(dx, dz)
            if d < min_dist and (worst is None or d < worst[0]):
                worst = (d, i * STEP, j * STEP)
    return worst


def main():
    name = sys.argv[1]
    cfg = STAGES[name]
    pts2 = resample(polyline(cfg["segments"]))
    hs = heights(len(pts2), cfg["seed"], cfg["height_amp"], cfg["crests"])
    pts = [(p[0], h, p[1]) for p, h in zip(pts2, hs)]
    clash = check_self_intersection(pts2)
    if clash:
        print("WARNUNG: Strecke kommt sich zu nahe: %.1f m bei %.0f m / %.0f m" % clash)

    ctrl = pts[::CONTROL_EVERY]
    if ctrl[-1] != pts[-1]:
        ctrl.append(pts[-1])
    data = []
    tangents = []
    for i, p in enumerate(ctrl):
        a = ctrl[max(i - 1, 0)]
        b = ctrl[min(i + 1, len(ctrl) - 1)]
        t = [(b[k] - a[k]) / 6.0 for k in range(3)]
        if i == 0 or i == len(ctrl) - 1:
            t = [v * 2.0 for v in t]
        tangents.append(t)
        data += [-t[0], -t[1], -t[2], t[0], t[1], t[2], p[0], p[1], p[2]]

    lat, hgt, ratios = fidelity(pts, bezier_points(ctrl, tangents), cfg["crests"])
    print("TREUE: Lage max %.2f m, Höhe max %.2f m, Kuppen-Ausprägung %s"
          % (lat, hgt, ", ".join("%.0f %%" % (r * 100) for r in ratios)))
    bad = [cfg["crests"][i][0] for i, r in enumerate(ratios) if r < MIN_CREST_FIDELITY]
    if bad:
        print("WARNUNG: Kuppen bei %s m sind in der Kurve abgeflacht oder gekippt" % bad)

    length = (len(pts) - 1) * STEP
    os.makedirs("data/stages", exist_ok=True)
    path = "data/stages/%s_kurve.tres" % name
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write('[gd_resource type="Curve3D" format=3]\n\n[resource]\n')
        f.write("bake_interval = 1.0\n")
        f.write('_data = {\n"points": PackedVector3Array(%s),\n"tilts": PackedFloat32Array(%s)\n}\n'
                % (", ".join("%.3f" % v for v in data), ", ".join("0" for _ in ctrl)))
        f.write("point_count = %d\n" % len(ctrl))
    xs = [p[0] for p in pts]
    zs = [p[2] for p in pts]
    print("STAGE_OK %s: %.0f m, %d Kontrollpunkte, X %.0f..%.0f, Z %.0f..%.0f, H %.1f..%.1f"
          % (path, length, len(ctrl), min(xs), max(xs), min(zs), max(zs), min(hs), max(hs)))


main()
