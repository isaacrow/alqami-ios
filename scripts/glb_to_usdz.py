# Blender 4.2+: imports one GLB and exports it as USDZ with its PBR textures.
# Usage: blender -b --factory-startup -P scripts/glb_to_usdz.py -- in.glb out.usdz
import os
import sys
import tempfile

import bpy

args = sys.argv[sys.argv.index("--") + 1:]
source, target = args[0], args[1]

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=source)

# USDZ may only hold PNG and JPEG; Alqami 8's models use WebP. Re-save anything else as PNG.
folder = tempfile.mkdtemp()
for index, image in enumerate(bpy.data.images):
    if image.source != "FILE" or image.file_format in {"PNG", "JPEG"}:
        continue
    path = os.path.join(folder, f"texture{index}.png")
    image.filepath_raw = path
    image.file_format = "PNG"
    image.save()

bpy.ops.wm.usd_export(
    filepath=target,
    selected_objects_only=False,
    export_materials=True,
    export_textures=True,
    generate_preview_surface=True,
    export_uvmaps=True,
    export_normals=True,
)
