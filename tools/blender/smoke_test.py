"""Smoke-Test der Blender-Pipeline: erzeugt einen Würfel mit Material und exportiert ihn als GLB.

Aufruf:
  blender.exe -b --factory-startup --python tools/blender/smoke_test.py -- <ausgabe.glb>
"""
import sys

import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.mesh.primitive_cube_add(size=2)
mat = bpy.data.materials.new("TestLack")
mat.use_nodes = True
mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.8, 0.1, 0.1, 1)
bpy.context.active_object.data.materials.append(mat)

out = sys.argv[sys.argv.index("--") + 1]
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB")
print("GLB_OK", out)
