# Blender 4.2+: imports one GLB and exports it as a compact USDZ for the iPhone app.
# Usage: blender -b --factory-startup -P scripts/glb_to_usdz.py -- in.glb out.usdz [max_texture_px]
#
# USDZ may only hold PNG and JPEG, and Alqami 8's models use WebP. Textures are scaled down to at most
# max_texture_px (default 2048) and saved as JPEG, or PNG where the material uses the texture's transparency,
# which keeps each model to a few MB so all of them fit inside the app.
import os
import sys
import tempfile

import bpy

args = sys.argv[sys.argv.index("--") + 1:]
source, target = args[0], args[1]
limit = int(args[2]) if len(args) > 2 else 2048

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=source)

# Images whose alpha feeds a material: keep them PNG.
with_alpha = set()
for material in bpy.data.materials:
    if not material.use_nodes:
        continue
    for node in material.node_tree.nodes:
        if node.type == "TEX_IMAGE" and node.image and node.outputs["Alpha"].is_linked:
            with_alpha.add(node.image.name)

folder = tempfile.mkdtemp()
for index, image in enumerate(bpy.data.images):
    if image.source != "FILE" or image.size[0] == 0:
        continue
    width, height = image.size
    if max(width, height) > limit:
        scale = limit / max(width, height)
        image.scale(max(1, int(width * scale)), max(1, int(height * scale)))
    png = image.name in with_alpha
    path = os.path.join(folder, f"texture{index}.{'png' if png else 'jpg'}")
    image.filepath_raw = path
    image.file_format = "PNG" if png else "JPEG"
    bpy.context.scene.render.image_settings.quality = 85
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
