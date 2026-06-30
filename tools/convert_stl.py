"""Blender 4.x background script: convert STL to glTF with size normalization.

Run: blender --background --python convert_stl.py -- <input.stl> <output.glb> <target_size_m>
target_size_m: largest bounding-box dimension after scaling (meters)
"""
import bpy
import sys
import os

argv = sys.argv
argv = argv[argv.index("--") + 1:]
src, dst, target = argv[0], argv[1], float(argv[2])

# wipe default scene
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)

# import STL (Blender 4.1 uses new operator)
try:
    bpy.ops.wm.stl_import(filepath=src)
except AttributeError:
    bpy.ops.import_mesh.stl(filepath=src)

# join all into one
objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
for o in objs:
    o.select_set(True)
bpy.context.view_layer.objects.active = objs[0]
if len(objs) > 1:
    bpy.ops.object.join()

obj = bpy.context.active_object

# make single-user so we can apply transforms
bpy.ops.object.make_single_user(object=True, obdata=True)

# center origin to geometry, then move to world origin
bpy.ops.object.origin_set(type="ORIGIN_GEOMETRY", center="BOUNDS")
obj.location = (0, 0, 0)

# scale so largest dimension == target meters
dims = obj.dimensions
biggest = max(dims.x, dims.y, dims.z)
if biggest > 0:
    s = target / biggest
    obj.scale = (s, s, s)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

# rotate so Z-up STL becomes Y-up for Godot? glTF is Y-up; Blender Y-up export
# handles the axis swap. Beyblade STL is Z-up — after export Z becomes Y.
# But stadium bowl opening must face +Y in Godot. Most thingiverse beyblade
# STLs print upright so bowl opens to +Z. That maps to +Y on glTF export. Good.

print(f"[convert] {os.path.basename(src)} dims after scale: {obj.dimensions}")

# export glTF binary
bpy.ops.export_scene.gltf(
    filepath=dst,
    export_format="GLB",
    export_apply=True,
    export_yup=True,
)
print(f"[convert] wrote {dst}")
