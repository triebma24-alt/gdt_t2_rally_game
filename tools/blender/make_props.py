"""Erzeugt Low-Poly-Deko-Objekte für die Etappen und exportiert je Objekt ein GLB.

Aufruf:
  blender.exe -b --factory-startup --python tools/blender/make_props.py -- <ausgabe_ordner> [name ...]

Erzeugt: baum_tanne.glb, baum_herbst.glb, zaun.glb, fels.glb (Wald/Herbst),
         kaktus.glb, busch_trocken.glb, fels_rot.glb (Wüste),
         tanne_schnee.glb, fels_schnee.glb, zaun_schnee.glb, schneehaufen.glb (Schnee),
         baum_laub.glb, busch_gruen.glb (Tal)
Mit Namen nach dem Ordner werden nur diese Objekte erzeugt (die übrigen GLBs bleiben unverändert).
Jedes GLB enthält genau ein Mesh-Objekt (Ursprung am Boden), damit Godot es per MultiMesh streuen kann.
"""
import math
import os
import random
import sys

import bmesh
import bpy


def material(name, color, rough=0.9):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    return mat


def cone(bm, r1, r2, depth, z, segments, mat_index, jitter=0.0, rng=None, x=0.0):
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=segments, radius1=r1, radius2=r2,
                                depth=depth)
    for v in res["verts"]:
        v.co.z += z + depth / 2
        v.co.x += x
        if jitter and rng:
            v.co.x += rng.uniform(-jitter, jitter)
            v.co.y += rng.uniform(-jitter, jitter)
    for f in {f for v in res["verts"] for f in v.link_faces}:
        f.material_index = mat_index


def ico(bm, radius, center, mat_index, rng, squash=1.0, jitter=0.15):
    res = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=radius)
    for v in res["verts"]:
        v.co.x = v.co.x * rng.uniform(1 - jitter, 1 + jitter) + center[0]
        v.co.y = v.co.y * rng.uniform(1 - jitter, 1 + jitter) + center[1]
        v.co.z = v.co.z * squash * rng.uniform(1 - jitter, 1 + jitter) + center[2]
    for f in {f for v in res["verts"] for f in v.link_faces}:
        f.material_index = mat_index


def box(bm, center, size, mat_index):
    res = bmesh.ops.create_cube(bm, size=1.0)
    for v in res["verts"]:
        v.co.x = center[0] + v.co.x * size[0]
        v.co.y = center[1] + v.co.y * size[1]
        v.co.z = center[2] + v.co.z * size[2]
    for f in {f for v in res["verts"] for f in v.link_faces}:
        f.material_index = mat_index


def export(name, bm, mats, out_dir):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for m in mats:
        mesh.materials.append(material(*m))
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    path = os.path.join(out_dir, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True)
    print("PROP_OK", path)


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    out_dir = args[0]
    only = set(args[1:])
    os.makedirs(out_dir, exist_ok=True)
    global export
    _export = export

    def export(name, bm, mats, out_dir):  # noqa: F811 – Filter auf gewünschte Namen
        if only and name not in only:
            bm.free()
            return
        _export(name, bm, mats, out_dir)

    rng = random.Random(7)

    # Tanne: Stamm + drei gestapelte Kegel, ca. 9 m hoch
    bm = bmesh.new()
    cone(bm, 0.28, 0.2, 2.0, 0.0, 6, 0)
    for i, (r, d, z) in enumerate(((2.6, 3.4, 1.4), (2.0, 3.0, 3.6), (1.3, 2.8, 5.8))):
        cone(bm, r, 0.05, d, z, 7, 1, jitter=0.15, rng=rng)
    export("baum_tanne", bm, [("Rinde", (0.30, 0.18, 0.10)), ("Nadeln", (0.10, 0.30, 0.16))], out_dir)

    # Herbstbaum: Stamm + Klumpen-Krone in Orange/Gelb, ca. 7 m hoch
    bm = bmesh.new()
    cone(bm, 0.3, 0.18, 3.2, 0.0, 6, 0)
    for c, r in (((0, 0, 4.4), 2.0), ((1.1, 0.4, 3.9), 1.4), ((-1.0, -0.5, 4.0), 1.5),
                 ((0.2, -0.9, 5.3), 1.3)):
        ico(bm, r, c, 1, rng, squash=0.85)
    export("baum_herbst", bm, [("Rinde", (0.30, 0.18, 0.10)), ("Laub", (0.85, 0.42, 0.10))], out_dir)

    # Zaunfeld: 4 m lang (entlang X), zwei Pfosten + zwei Latten
    bm = bmesh.new()
    for x in (-1.95, 1.95):
        box(bm, (x, 0, 0.6), (0.14, 0.14, 1.2), 0)
    for z in (0.45, 0.9):
        box(bm, (0, 0, z), (4.0, 0.06, 0.14), 1)
    export("zaun", bm, [("Pfosten", (0.35, 0.22, 0.12)), ("Latte", (0.78, 0.66, 0.48))], out_dir)

    # Fels: verbeulte Ikosphäre, ca. 1,6 m
    bm = bmesh.new()
    ico(bm, 0.9, (0, 0, 0.45), 0, rng, squash=0.7, jitter=0.25)
    export("fels", bm, [("Stein", (0.45, 0.43, 0.40))], out_dir)

    # --- Wüste (eigener Zufallsstrom, damit die Wald-Objekte unverändert bleiben)
    rng = random.Random(23)

    # Kaktus (Säulenkaktus): Stamm + zwei abgeknickte Arme aus Achtkant-Kegeln, ca. 4,5 m
    bm = bmesh.new()
    cone(bm, 0.42, 0.34, 4.2, 0.0, 8, 0)
    cone(bm, 0.34, 0.05, 0.35, 4.2, 8, 0)
    for side, h, up in ((1, 1.7, 1.6), (-1, 2.4, 1.2)):
        # waagerechtes Stück
        box(bm, (side * 0.75, 0, h), (1.0, 0.5, 0.5), 0)
        # senkrechter Arm
        cone(bm, 0.27, 0.22, up + 0.2, h - 0.2, 8, 0, x=side * 1.15)
        cone(bm, 0.22, 0.04, 0.25, h + up, 8, 0, x=side * 1.15)
    export("kaktus", bm, [("Kaktus", (0.22, 0.42, 0.20))], out_dir)

    # Trockener Busch: flache, zerzauste Klumpen, ca. 0,9 m hoch, ohne Kollision gestreut
    bm = bmesh.new()
    for c, r in (((0, 0, 0.35), 0.6), ((0.45, 0.2, 0.3), 0.45), ((-0.4, -0.25, 0.28), 0.5)):
        ico(bm, r, c, 0, rng, squash=0.65, jitter=0.35)
    export("busch_trocken", bm, [("Gestruepp", (0.58, 0.50, 0.28))], out_dir)

    # Roter Fels: kantiger, geschichteter Block (Sandstein), ca. 2,2 m
    bm = bmesh.new()
    ico(bm, 1.2, (0, 0, 0.55), 0, rng, squash=0.55, jitter=0.3)
    ico(bm, 0.75, (0.3, 0.2, 1.15), 1, rng, squash=0.6, jitter=0.25)
    export("fels_rot", bm, [("Sandstein", (0.66, 0.32, 0.18)), ("Sandstein_hell", (0.80, 0.50, 0.30))], out_dir)

    # --- Schnee (eigener Zufallsstrom)
    rng = random.Random(41)
    snow = ("Schnee", (0.92, 0.95, 1.0))

    # Verschneite Tanne: wie baum_tanne, jede Stufe mit flacherem Schneekegel obenauf, ca. 9 m
    bm = bmesh.new()
    cone(bm, 0.28, 0.2, 2.0, 0.0, 6, 0)
    for r, d, z in ((2.6, 3.4, 1.4), (2.0, 3.0, 3.6), (1.3, 2.8, 5.8)):
        cone(bm, r, 0.05, d, z, 7, 1, jitter=0.15, rng=rng)
        cone(bm, r * 0.62, 0.04, d * 0.42, z + d * 0.5, 7, 2, jitter=0.08, rng=rng)
    export("tanne_schnee", bm, [("Rinde", (0.30, 0.18, 0.10)), ("Nadeln", (0.08, 0.24, 0.16)), snow], out_dir)

    # Verschneiter Fels: Fels + flache Schneehaube, ca. 1,6 m
    bm = bmesh.new()
    ico(bm, 0.9, (0, 0, 0.45), 0, rng, squash=0.7, jitter=0.25)
    ico(bm, 0.72, (0.05, 0.0, 0.78), 1, rng, squash=0.35, jitter=0.12)
    export("fels_schnee", bm, [("Stein", (0.40, 0.40, 0.43)), snow], out_dir)

    # Zaunfeld mit Schneekante auf den Latten und Kappen auf den Pfosten (4 m, entlang X)
    bm = bmesh.new()
    for x in (-1.95, 1.95):
        box(bm, (x, 0, 0.6), (0.14, 0.14, 1.2), 0)
        box(bm, (x, 0, 1.24), (0.2, 0.2, 0.08), 2)
    for z in (0.45, 0.9):
        box(bm, (0, 0, z), (4.0, 0.06, 0.14), 1)
        box(bm, (0, 0, z + 0.09), (3.9, 0.09, 0.05), 2)
    export("zaun_schnee", bm, [("Pfosten", (0.30, 0.20, 0.12)), ("Latte", (0.70, 0.40, 0.18)), snow], out_dir)

    # Schneehaufen/Verwehung: flache Klumpen, ohne Kollision gestreut, ca. 0,6 m hoch
    bm = bmesh.new()
    for c, r in (((0, 0, 0.1), 0.9), ((0.7, 0.3, 0.05), 0.6), ((-0.6, -0.2, 0.05), 0.55)):
        ico(bm, r, c, 0, rng, squash=0.4, jitter=0.2)
    export("schneehaufen", bm, [snow], out_dir)

    # --- Tal (eigener Zufallsstrom)
    rng = random.Random(53)

    # Laubbaum: Stamm + runde grüne Krone, ca. 8 m
    bm = bmesh.new()
    cone(bm, 0.32, 0.2, 3.6, 0.0, 6, 0)
    for c, r in (((0, 0, 5.0), 2.3), ((1.2, 0.3, 4.4), 1.6), ((-1.1, -0.4, 4.6), 1.7),
                 ((0.3, 0.9, 5.9), 1.4), ((-0.2, -0.8, 6.0), 1.3)):
        ico(bm, r, c, 1, rng, squash=0.9)
    export("baum_laub", bm, [("Rinde", (0.32, 0.20, 0.11)), ("Laub", (0.30, 0.52, 0.16))], out_dir)

    # Grüner Busch mit ein paar Blüten: ohne Kollision gestreut, ca. 0,8 m
    bm = bmesh.new()
    for c, r in (((0, 0, 0.35), 0.55), ((0.4, 0.25, 0.3), 0.42), ((-0.4, -0.2, 0.28), 0.45)):
        ico(bm, r, c, 0, rng, squash=0.75, jitter=0.25)
    for c in ((0.15, 0.3, 0.72), (-0.3, 0.1, 0.62), (0.45, -0.1, 0.58)):
        ico(bm, 0.1, c, 1, rng, squash=1.0, jitter=0.1)
    export("busch_gruen", bm, [("Blatt", (0.24, 0.44, 0.14)), ("Bluete", (0.95, 0.85, 0.30))], out_dir)


main()
