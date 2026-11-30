"""DINOv2-small → Core ML for the Museum Lens, matching Alqami 8's recognition index.

Alqami 8 (src/recognize/embedder.ts) embeds a 224 x 224 picture with ImageNet normalisation and keeps the CLS token.
This model takes the picture as an image (RGB, 0-255), normalises it inside, and returns the CLS token ("embedding",
384 floats) and every token ("tokens", 257 x 384: the CLS and the 16 x 16 patches), which the app forks into a
foreground map, a glare mask and an object box as Alqami 8's newer recogniser does (embedder.ts, forkSpatialTokens).
Usage: python scripts/convert_dinov2.py Alqami/Resources/Models/DINOv2Small.mlpackage
"""
import sys

import coremltools as ct
import torch
from transformers import AutoModel

MEAN = torch.tensor([0.485, 0.456, 0.406]).view(1, 3, 1, 1)
STD = torch.tensor([0.229, 0.224, 0.225]).view(1, 3, 1, 1)


class ClsEmbedder(torch.nn.Module):
    def __init__(self):
        super().__init__()
        self.dino = AutoModel.from_pretrained("facebook/dinov2-small").eval()
        # DINOv2 resizes its 37 x 37 position embeddings to the input with bicubic upsampling, which Core ML can't
        # convert. The input is always 224 x 224 (16 x 16 patches), so resize once here and use the result as a constant.
        embeddings = self.dino.embeddings
        tokens = 1 + (224 // 14) ** 2
        with torch.no_grad():
            fixed = embeddings.interpolate_pos_encoding(torch.zeros(1, tokens, embeddings.cls_token.shape[-1]), 224, 224)
        self.register_buffer("fixed_pos", fixed.clone())
        embeddings.interpolate_pos_encoding = lambda _embeddings, _height, _width: self.fixed_pos

    def forward(self, image):
        x = (image / 255.0 - MEAN) / STD
        tokens = self.dino(pixel_values=x).last_hidden_state
        return tokens[:, 0, :], tokens


def main(target: str):
    model = ClsEmbedder().eval()
    example = torch.rand(1, 3, 224, 224) * 255
    with torch.no_grad():
        traced = torch.jit.trace(model, example)
    mlmodel = ct.convert(
        traced,
        inputs=[ct.ImageType(name="image", shape=(1, 3, 224, 224), color_layout=ct.colorlayout.RGB)],
        outputs=[ct.TensorType(name="embedding"), ct.TensorType(name="tokens")],
        compute_units=ct.ComputeUnit.CPU_AND_NE,
        minimum_deployment_target=ct.target.iOS17,
        compute_precision=ct.precision.FLOAT16,
    )
    mlmodel.short_description = "DINOv2-small CLS embedding (Alqami Museum Lens)"
    mlmodel.save(target)
    print("saved", target)


if __name__ == "__main__":
    main(sys.argv[1])
