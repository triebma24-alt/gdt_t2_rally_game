"""Erzeugt Low-Poly-Deko-Objekte für die Etappen und exportiert je Objekt ein GLB.

Aufruf:
  blender.exe -b --factory-startup --python tools/blender/make_props.py -- <ausgabe_ordner>

Erzeugt: baum_tanne.glb, baum_herbst.glb, zaun.glb, fels.glb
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


def cone(bm, r1, r2, depth, z, segments, mat_index, jitter=0.0, rng=None):
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=segments, radius1=r1, radius2=r2,
                                depth=depth)
    for v in res["verts"]:
        v.co.z += z + depth / 2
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
    out_dir = sys.argv[sys.argv.index("--") + 1]
    os.makedirs(out_dir, exist_ok=True)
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


main()
