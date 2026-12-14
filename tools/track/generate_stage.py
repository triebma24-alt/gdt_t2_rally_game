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
}

STEP = 2.0          # Abtastung der Rohlinie in Metern
CONTROL_EVERY = 12  # jeder n-te Abtastpunkt wird Kontrollpunkt (=> ~24 m)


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
    pts2 = polyline(cfg["segments"])
    hs = heights(len(pts2), cfg["seed"], cfg["height_amp"], cfg["crests"])
    pts = [(p[0], h, p[1]) for p, h in zip(pts2, hs)]
    clash = check_self_intersection(pts2)
    if clash:
        print("WARNUNG: Strecke kommt sich zu nahe: %.1f m bei %.0f m / %.0f m" % clash)

    ctrl = pts[::CONTROL_EVERY]
    if ctrl[-1] != pts[-1]:
        ctrl.append(pts[-1])
    data = []
    for i, p in enumerate(ctrl):
        a = ctrl[max(i - 1, 0)]
        b = ctrl[min(i + 1, len(ctrl) - 1)]
        t = [(b[k] - a[k]) / 6.0 for k in range(3)]
        if i == 0 or i == len(ctrl) - 1:
            t = [v * 2.0 for v in t]
        data += [-t[0], -t[1], -t[2], t[0], t[1], t[2], p[0], p[1], p[2]]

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
