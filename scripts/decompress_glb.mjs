// Removes meshopt and Draco compression from a GLB so Blender's importer can read every model.
// Usage: node scripts/decompress_glb.mjs in.glb out.glb
import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { MeshoptDecoder } from 'meshoptimizer';
import draco3d from 'draco3dgltf';

const [input, output] = process.argv.slice(2);
await MeshoptDecoder.ready;
const io = new NodeIO()
  .registerExtensions(ALL_EXTENSIONS)
  .registerDependencies({
    'meshopt.decoder': MeshoptDecoder,
    'draco3d.decoder': await draco3d.createDecoderModule(),
  });

const document = await io.read(input);
for (const extension of document.getRoot().listExtensionsUsed()) {
  const name = extension.extensionName;
  if (name === 'EXT_meshopt_compression' || name === 'KHR_draco_mesh_compression' || name === 'KHR_mesh_quantization') {
    extension.dispose();
  }
}
await io.write(output, document);
