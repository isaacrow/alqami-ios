// Prepares an Alqami 8 GLB for conversion to USDZ:
// - removes meshopt and Draco compression, so Blender's importer reads every model;
// - re-encodes every texture (WebP in Alqami 8) as JPEG, or PNG where the material uses transparency, scaled to at
//   most 1536 px, since USDZ may only hold PNG and JPEG and the app bundles every model.
// Usage: node scripts/decompress_glb.mjs in.glb out.glb [max_texture_px]
import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { MeshoptDecoder } from 'meshoptimizer';
import draco3d from 'draco3dgltf';
import sharp from 'sharp';

const [input, output, maxArg] = process.argv.slice(2);
const limit = Number(maxArg ?? 1536);
await MeshoptDecoder.ready;
const io = new NodeIO()
  .registerExtensions(ALL_EXTENSIONS)
  .registerDependencies({
    'meshopt.decoder': MeshoptDecoder,
    'draco3d.decoder': await draco3d.createDecoderModule(),
  });

const document = await io.read(input);
const root = document.getRoot();

// Textures that a transparent material reads its colour (and so its alpha) from.
const withAlpha = new Set();
for (const material of root.listMaterials()) {
  if (material.getAlphaMode() !== 'OPAQUE' && material.getBaseColorTexture()) withAlpha.add(material.getBaseColorTexture());
}

for (const [index, texture] of root.listTextures().entries()) {
  const image = texture.getImage();
  if (!image) continue;
  const png = withAlpha.has(texture);
  let pipeline = sharp(Buffer.from(image)).resize({ width: limit, height: limit, fit: 'inside', withoutEnlargement: true });
  pipeline = png ? pipeline.png({ compressionLevel: 9 }) : pipeline.flatten({ background: '#000000' }).jpeg({ quality: 85, mozjpeg: true });
  texture.setImage(new Uint8Array(await pipeline.toBuffer()));
  texture.setMimeType(png ? 'image/png' : 'image/jpeg');
  texture.setURI(`texture${index}.${png ? 'png' : 'jpg'}`);
}

const drop = ['EXT_meshopt_compression', 'KHR_draco_mesh_compression', 'KHR_mesh_quantization', 'EXT_texture_webp'];
for (const extension of root.listExtensionsUsed()) {
  if (drop.includes(extension.extensionName)) extension.dispose();
}
await io.write(output, document);
