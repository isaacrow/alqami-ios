# Blender 4.2+: imports one GLB and exports it as a compact USDZ for the iPhone app.
# Usage: blender -b --factory-startup -P scripts/glb_to_usdz.py -- in.glb out.usdz [max_texture_px] [max_triangles]
#
# - Textures: USDZ may only hold PNG and JPEG, and Alqami 8's models embed WebP. Each texture is written out fresh,
#   scaled to at most max_texture_px (default 1536), as JPEG (PNG where the material uses its transparency), and
#   swapped into the materials, so the export can't fall back to the original packed image.
# - Geometry: meshes above max_triangles (default 80,000) are simplified with Blender's Decimate, which looks the
#   same at phone size and keeps the app small.
import os
import sys
import tempfile

import bpy

args = sys.argv[sys.argv.index("--") + 1:]
source, target = args[0], args[1]
limit = int(args[2]) if len(args) > 2 else 1536
max_triangles = int(args[3]) if len(args) > 3 else 80_000

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=source)

# Geometry
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
total = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in meshes)
if total > max_triangles:
    ratio = max_triangles / total
    for obj in meshes:
        modifier = obj.modifiers.new("compact", "DECIMATE")
        modifier.ratio = ratio
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=modifier.name)

# Textures whose alpha feeds a material stay PNG.
with_alpha = set()
for material in bpy.data.materials:
    if material.use_nodes:
        for node in material.node_tree.nodes:
            if node.type == "TEX_IMAGE" and node.image and node.outputs["Alpha"].is_linked:
                with_alpha.add(node.image.name)

folder = tempfile.mkdtemp()
settings = bpy.context.scene.render.image_settings
for index, image in enumerate(list(bpy.data.images)):
    if image.size[0] == 0 or image.type != "IMAGE":
        continue
    width, height = image.size
    if max(width, height) > limit:
        scale = limit / max(width, height)
        image.scale(max(1, int(width * scale)), max(1, int(height * scale)))
    png = image.name in with_alpha
    settings.file_format = "PNG" if png else "JPEG"
    settings.color_mode = "RGBA" if png else "RGB"
    settings.quality = 85
    path = os.path.join(folder, f"texture{index}.{'png' if png else 'jpg'}")
    image.save_render(path)
    fresh = bpy.data.images.load(path)
    fresh.colorspace_settings.name = image.colorspace_settings.name
    image.user_remap(fresh)

bpy.ops.wm.usd_export(
    filepath=target,
    selected_objects_only=False,
    export_materials=True,
    export_textures=True,
    generate_preview_surface=True,
    export_uvmaps=True,
    export_normals=True,
)
