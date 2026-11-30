# Reality mode and Memories: the AI models

## Reality mode (after Tesla's Reality View)

Tesla's Reality View runs a ~1-billion-parameter diffusion model (a conditional mean-flow model) on the car's AI4
computer. It takes the previously generated image with noise added, plus features from Tesla's vision encoder,
and produces the next frames, eight at a time at 36 fps. It runs on half of one of three TRIP accelerators, mostly
in 8-bit integers.

Alqami runs the same loop on the iPhone's Neural Engine, in `Alqami/Reality/NeuralRealityEngine.swift`:

```
camera frame ─┐
LiDAR depth  ─┼─▶ Core ML image-to-image model ─▶ redrawn frame ─▶ blended over the live AR view
previous out ─┤                     ▲
strength     ─┘                     └── fed back next frame (temporal steadiness, as Tesla does)
```

It is honest about speed: frames are dropped while the model is busy, and the screen shows the measured fps and
milliseconds. With no model installed it shows a built-in Core Image look, labelled "No AI model installed".

### Model contract

Put a compiled model in the app bundle as `AlqamiReality.mlmodelc`, or install an `.mlmodel` / `.mlpackage`
from Files with the chip button in Reality mode. Inputs are found **by name**:

| Input | Type | Required | Notes |
|---|---|---|---|
| contains `image`, `camera`, `input` or `frame` | Image | yes | The camera frame, portrait. Core ML resizes it to the model's size. |
| contains `previous`, `prev` or `last` | Image | no | The model's own last output. Without it, the app blends frames itself. |
| contains `depth` | Image (grayscale) | no | LiDAR depth (smoothed), on Pro iPhones. |
| contains `strength` | Double or MultiArray [1] | no | The Strength slider, 0…1. |
| **output**: the first Image output | Image | yes | Scaled back to the camera's size. |

### Training your own (included)

`scripts/reality/train.py` trains a 9.4 M-parameter one-step model on pairs of photos (`data/now/x.jpg`, the site today,
and `data/then/x.jpg`, the same view restored). Like Tesla's model, it also takes its previous output, simulated during
training as a shifted, noisy copy, so video stays steady. An RTX 3070 trains 256 px comfortably:

```
python scripts/reality/train.py --data data --out runs/reality --size 256 --epochs 200
```

Then upload `runs/reality/generator.pt` to a GitHub release named `reality-weights` and run
**Actions › Reality model export**: it publishes `AlqamiReality.mlpackage.zip` (6-bit palettised), which you install
from the app's Reality mode (chip button).

### Getting a model that runs on a phone

A 1B-parameter diffusion model at 36 fps isn't realistic on an iPhone today, so use a **one-step** image-to-image
model at 256–512 px:

1. Start from a one-step distilled img2img model (for example a pix2pix-turbo-style or SD-Turbo-style network),
   fine-tuned on pairs of present-day photos of Iraqi sites → reconstructions or archival photographs.
2. Convert with `coremltools` (`ct.convert(..., inputs=[ct.ImageType(name="image", shape=(1,3,512,512))],
   outputs=[ct.ImageType(name="output")], compute_units=ct.ComputeUnit.CPU_AND_NE)`).
3. Palettize the weights to 4–6 bits (`coremltools.optimize`), like Tesla's 8-bit integer path, so the model fits the
   Neural Engine.
4. Expect a few frames per second up to ~15 fps depending on the model and the iPhone. The app reports what it gets.

## Memories (walk into a photo)

`Alqami/Memories/` turns a photo into a 3D scene behind a RealityKit portal (`PortalComponent` + `WorldComponent`).
Walk through the doorway, or tap Step inside, and the scene surrounds you, with a gold `ParticleEmitterComponent`
burst. It uses the best depth it can find:

1. **SHARP Gaussian splats.** Apple's open-source SHARP (github.com/apple/ml-sharp) makes a 3D Gaussian splat scene
   from one photo and saves it as a `.ply`. Run it on a Mac or PC (see its README for the command), then import the
   `.ply` in Memories. `GaussianSplats.swift` reads the standard 3DGS layout (position, `f_dc_*` colour, opacity,
   scale). RealityKit has no splat shader on iOS, so up to 180,000 of the most opaque splats are drawn as small
   coloured quads, with colours packed one pixel per splat in a texture. For true Gaussian rendering, a Metal splat
   renderer such as MetalSplatter could replace `MemoryScene.splatEntity`.
2. **The photo's own depth.** Portrait and spatial photos from an iPhone carry a depth map (`AVDepthData`).
3. **An on-device depth model.** Install a Core ML monocular depth model (for example Apple's Core ML build of Depth
   Anything V2 on Hugging Face) as `AlqamiDepth`. Its image output, brighter meaning nearer, becomes the relief.
4. **No depth.** The photo on a curved screen 4 m away.

Photos become a relief mesh textured with the photo itself, so the photo's own sunset light is kept. Triangles that
cross a depth jump are dropped, so edges stay crisp instead of stretching. As with SHARP, you can only see what the
photo saw: behind the camera there is nothing.
