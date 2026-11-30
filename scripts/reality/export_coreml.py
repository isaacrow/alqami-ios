"""Exports a trained Reality-mode generator (scripts/reality/train.py) to the Core ML contract the app reads
(docs/REALITY_MODE.md): inputs "image" and "previous" (RGB images, 0-255), output "output" (an RGB image).
Weights are palettised to 6 bits so the model fits the Neural Engine (Tesla runs its model in 8-bit integers).

Usage (on a Mac, or Linux with coremltools):
    pip install torch coremltools
    python scripts/reality/export_coreml.py runs/reality/generator.pt AlqamiReality.mlpackage --size 256
Then install it from the app (Reality mode › chip button › Install a Core ML model), or add it to the app as
AlqamiReality.mlpackage.
"""
import argparse
import os
import sys

import coremltools as ct
import coremltools.optimize.coreml as cto
import torch

sys.path.insert(0, os.path.dirname(__file__))
from train import Generator  # noqa: E402


class ForPhone(torch.nn.Module):
    """0-255 images in and out, as Core ML image inputs and outputs expect."""

    def __init__(self, generator):
        super().__init__()
        self.generator = generator

    def forward(self, image, previous):
        out = self.generator(image / 127.5 - 1, previous / 127.5 - 1)
        return (out + 1) * 127.5


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("weights")
    parser.add_argument("target")
    parser.add_argument("--size", type=int, default=256)
    parser.add_argument("--bits", type=int, default=6)
    args = parser.parse_args()

    generator = Generator()
    generator.load_state_dict(torch.load(args.weights, map_location="cpu"))
    model = ForPhone(generator.eval()).eval()
    shape = (1, 3, args.size, args.size)
    with torch.no_grad():
        traced = torch.jit.trace(model, (torch.rand(shape) * 255, torch.rand(shape) * 255))
    mlmodel = ct.convert(
        traced,
        inputs=[ct.ImageType(name="image", shape=shape, color_layout=ct.colorlayout.RGB),
                ct.ImageType(name="previous", shape=shape, color_layout=ct.colorlayout.RGB)],
        outputs=[ct.ImageType(name="output", color_layout=ct.colorlayout.RGB)],
        compute_units=ct.ComputeUnit.CPU_AND_NE,
        minimum_deployment_target=ct.target.iOS17,
    )
    if args.bits < 16:
        config = cto.OptimizationConfig(global_config=cto.OpPalettizerConfig(nbits=args.bits, mode="kmeans"))
        mlmodel = cto.palettize_weights(mlmodel, config)
    mlmodel.short_description = "Alqami Reality mode: the site as it was"
    mlmodel.save(args.target)
    print("saved", args.target)


if __name__ == "__main__":
    main()
