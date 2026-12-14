"""Erzeugt ein Low-Poly-Rallyeauto und exportiert es als GLB.

Aufruf:
  blender.exe -b --factory-startup --python tools/blender/make_car.py -- <variante> <ausgabe.glb>
  <variante>: kompakt | turbo

Konventionen (ADR 0006):
- Front zeigt nach Blender +Y (glTF/Godot: -Z = vorwärts), Ursprung = Physik-Ursprung des Autos.
- Radmitte liegt bei z = WHEEL_Z; Räder sind eigene Objekte Rad_VL/Rad_VR/Rad_HL/Rad_HR.
- Materialnamen: Lack, Akzent, Glas, Reifen, Felge, Licht, Ruecklicht, Schwarz.
"""
import sys

import bmesh
import bpy

VARIANTS = {
    "kompakt": dict(length=3.8, width=1.72, cabin_rear=-1.55, cabin_front=0.25, roof=0.86,
                    hood_front=0.30, axle=1.22, track=0.74, wheel_r=0.33, spoiler=False, scoop=False),
    "turbo": dict(length=4.25, width=1.80, cabin_rear=-1.15, cabin_front=0.45, roof=0.82,
                  hood_front=0.26, axle=1.32, track=0.78, wheel_r=0.34, spoiler=True, scoop=True),
}
WHEEL_Z = -0.20
BELT_Z = 0.36      # Gürtellinie (Oberkante Karosserie unter den Fenstern)
FLOOR_Z = -0.22


def material(name, color, rough=0.7, metal=0.0, emit=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if emit is not None:
        bsdf.inputs["Emission Color"].default_value = (*emit, 1.0)
        bsdf.inputs["Emission Strength"].default_value = 1.0
    return mat


def new_object(name, bm, mats):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for m in mats:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def extrude_profile(bm, profile_yz, half_width, mat_index=0):
    """Extrudiert ein Seitenprofil (Liste (y, z)) symmetrisch in X zu einem geschlossenen Körper."""
    left = [bm.verts.new((-half_width, y, z)) for y, z in profile_yz]
    right = [bm.verts.new((half_width, y, z)) for y, z in profile_yz]
    n = len(profile_yz)
    faces = [bm.faces.new(list(reversed(left))), bm.faces.new(right)]
    for i in range(n):
        j = (i + 1) % n
        faces.append(bm.faces.new((left[i], left[j], right[j], right[i])))
    for f in faces:
        f.material_index = mat_index


def add_box(bm, center, size, mat_index):
    cx, cy, cz = center
    sx, sy, sz = size
    res = bmesh.ops.create_cube(bm, size=1.0)
    for v in res["verts"]:
        v.co.x = cx + v.co.x * sx
        v.co.y = cy + v.co.y * sy
        v.co.z = cz + v.co.z * sz
    for f in {f for v in res["verts"] for f in v.link_faces}:
        f.material_index = mat_index


def build_body(p, mats):
    L, W = p["length"], p["width"]
    hw = W / 2
    yr, yf = -L / 2, L / 2
    bm = bmesh.new()
    body = [
        (yr + 0.10, FLOOR_Z), (yf - 0.18, FLOOR_Z), (yf, FLOOR_Z + 0.16), (yf, p["hood_front"]),
        (p["cabin_front"] + 0.55, BELT_Z + 0.02), (p["cabin_rear"] - 0.05, BELT_Z + 0.02),
        (yr, BELT_Z - 0.04), (yr, FLOOR_Z + 0.14),
    ]
    extrude_profile(bm, body, hw, 0)
    # Kotflügelverbreiterungen (Akzent) über den Rädern
    for y in (p["axle"], -p["axle"]):
        for sx in (-1, 1):
            add_box(bm, (sx * (hw + 0.03), y, WHEEL_Z + p["wheel_r"] + 0.03),
                    (0.08, p["wheel_r"] * 2.5, 0.10), 1)
    # Schweller-Streifen
    for sx in (-1, 1):
        add_box(bm, (sx * (hw + 0.005), 0.0, FLOOR_Z + 0.10), (0.02, L * 0.5, 0.10), 1)
    # Stoßstangen
    add_box(bm, (0, yf - 0.02, FLOOR_Z + 0.06), (W * 0.96, 0.12, 0.16), 7)
    add_box(bm, (0, yr + 0.06, FLOOR_Z + 0.06), (W * 0.96, 0.12, 0.16), 7)
    # Scheinwerfer, Zusatzscheinwerfer, Rückleuchten
    for sx in (-1, 1):
        add_box(bm, (sx * (hw - 0.22), yf + 0.005, p["hood_front"] - 0.12), (0.30, 0.04, 0.10), 5)
        add_box(bm, (sx * 0.22, yf + 0.06, FLOOR_Z + 0.26), (0.18, 0.06, 0.16), 5)
        add_box(bm, (sx * (hw - 0.18), yr - 0.005, BELT_Z - 0.16), (0.26, 0.04, 0.10), 6)
    # Startnummernfelder an den Türen
    for sx in (-1, 1):
        add_box(bm, (sx * (hw + 0.006), (p["cabin_front"] + p["cabin_rear"]) / 2, 0.08),
                (0.012, 0.55, 0.36), 1)
    if p["scoop"]:
        add_box(bm, (0, p["cabin_front"] + 0.95, BELT_Z + 0.02), (0.55, 0.45, 0.10), 7)
    if p["spoiler"]:
        add_box(bm, (0, yr + 0.20, BELT_Z + 0.32), (W * 0.92, 0.32, 0.05), 1)
        for sx in (-1, 1):
            add_box(bm, (sx * W * 0.32, yr + 0.22, BELT_Z + 0.15), (0.05, 0.18, 0.30), 7)
    # Schmutzfänger hinter den Rädern
    for y in (p["axle"] - p["wheel_r"] - 0.12, -p["axle"] - p["wheel_r"] - 0.12):
        for sx in (-1, 1):
            add_box(bm, (sx * p["track"], y, FLOOR_Z - 0.02), (0.26, 0.02, 0.26), 7)
    return new_object("Karosserie", bm, mats)


def build_cabin(p, mats):
    bm = bmesh.new()
    cr, cf, roof = p["cabin_rear"], p["cabin_front"], p["roof"]
    hw = p["width"] / 2 - 0.10
    cabin = [(cr, BELT_Z), (cf + 0.55, BELT_Z), (cf, roof), (cr + 0.25, roof)]
    extrude_profile(bm, cabin, hw, 2)
    add_box(bm, (0, (cr + 0.25 + cf) / 2, roof + 0.025), (hw * 2 + 0.04, cf - cr - 0.20, 0.05), 0)
    add_box(bm, (0, (cr + cf) / 2, roof + 0.06), (0.40, 0.45, 0.03), 1)
    return new_object("Kabine", bm, mats)


def build_wheel(name, x, y, p, mats):
    r = p["wheel_r"]
    width = 0.24
    side = 1 if x > 0 else -1
    bm = bmesh.new()
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=r, radius2=r, depth=width)
    for v in res["verts"]:
        v.co = (v.co.z, v.co.x, v.co.y)
    rim = bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=r * 0.62,
                                radius2=r * 0.62, depth=0.04)
    for v in rim["verts"]:
        v.co = (v.co.z + side * (width / 2 + 0.005), v.co.x, v.co.y)
    rim_faces = {f for v in rim["verts"] for f in v.link_faces}
    for f in bm.faces:
        f.material_index = 1 if f in rim_faces else 0
    obj = new_object(name, bm, mats)
    obj.location = (x, y, WHEEL_Z)
    return obj


def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    variant, out = argv[0], argv[1]
    p = VARIANTS[variant]
    bpy.ops.wm.read_factory_settings(use_empty=True)

    lack = material("Lack", (0.80, 0.12, 0.08), rough=0.35)
    akzent = material("Akzent", (0.95, 0.95, 0.92), rough=0.45)
    glas = material("Glas", (0.06, 0.08, 0.12), rough=0.1)
    reifen = material("Reifen", (0.05, 0.05, 0.05), rough=0.95)
    felge = material("Felge", (0.75, 0.75, 0.78), rough=0.3, metal=0.6)
    licht = material("Licht", (1.0, 0.95, 0.75), rough=0.2, emit=(1.0, 0.95, 0.75))
    rueck = material("Ruecklicht", (0.8, 0.05, 0.05), rough=0.2, emit=(0.6, 0.0, 0.0))
    schwarz = material("Schwarz", (0.08, 0.08, 0.09), rough=0.8)
    body_mats = [lack, akzent, glas, reifen, felge, licht, rueck, schwarz]

    build_body(p, body_mats)
    build_cabin(p, body_mats)
    for name, sx, sy in (("Rad_VL", -1, 1), ("Rad_VR", 1, 1), ("Rad_HL", -1, -1), ("Rad_HR", 1, -1)):
        build_wheel(name, sx * p["track"], sy * p["axle"], p, [reifen, felge])

    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True)
    print("CAR_OK", variant, out)


main()
