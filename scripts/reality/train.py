"""Trains Alqami's Reality-mode model: a small one-step image-to-image network (pix2pix style) that redraws a camera
frame of a site "as it was", conditioned on its own previous output the way Tesla's Reality View is.

Data: two folders of matching file names, e.g.
    data/now/hatra-001.jpg   (a photo of the site today)
    data/then/hatra-001.jpg  (the same view restored: a reconstruction painting, an archival photo, an artist's edit)
Train (an RTX 3070 handles 256 px comfortably):
    pip install torch torchvision pillow
    python scripts/reality/train.py --data data --out runs/reality --size 256 --epochs 200
Then export for the iPhone with scripts/reality/export_coreml.py.

"previous" input: real video gives the last generated frame. Pairs don't, so training feeds a shifted, noisy copy of
the target instead (as Tesla adds noise to its previous image), which teaches the model to stay steady but not copy.
"""
import argparse
import os
import random

import torch
import torch.nn as nn
import torch.nn.functional as F
from PIL import Image
from torch.utils.data import DataLoader, Dataset
from torchvision import transforms


class Pairs(Dataset):
    def __init__(self, root, size):
        self.now = os.path.join(root, "now")
        self.then = os.path.join(root, "then")
        self.names = sorted(n for n in os.listdir(self.now) if os.path.exists(os.path.join(self.then, n)))
        self.size = size
        self.to_tensor = transforms.ToTensor()

    def __len__(self):
        return len(self.names)

    def __getitem__(self, index):
        name = self.names[index]
        a = Image.open(os.path.join(self.now, name)).convert("RGB")
        b = Image.open(os.path.join(self.then, name)).convert("RGB")
        # The same random crop and flip for both, so they stay aligned.
        scale = random.uniform(1.0, 1.25)
        side = int(self.size * scale)
        a, b = a.resize((side, side), Image.BICUBIC), b.resize((side, side), Image.BICUBIC)
        x, y = random.randint(0, side - self.size), random.randint(0, side - self.size)
        a, b = a.crop((x, y, x + self.size, y + self.size)), b.crop((x, y, x + self.size, y + self.size))
        if random.random() < 0.5:
            a, b = a.transpose(Image.FLIP_LEFT_RIGHT), b.transpose(Image.FLIP_LEFT_RIGHT)
        return self.to_tensor(a) * 2 - 1, self.to_tensor(b) * 2 - 1


def noisy_previous(target):
    """A stand-in for the last generated frame: the target, nudged a few pixels and noised."""
    dx, dy = random.randint(-6, 6), random.randint(-6, 6)
    shifted = torch.roll(target, shifts=(dy, dx), dims=(2, 3))
    noise = torch.randn_like(shifted) * random.uniform(0.05, 0.35)
    keep = (torch.rand(target.shape[0], 1, 1, 1, device=target.device) > 0.15).float()  # sometimes no previous frame
    return (shifted + noise).clamp(-1, 1) * keep


def block(cin, cout, down=True):
    if down:
        return nn.Sequential(nn.Conv2d(cin, cout, 4, 2, 1), nn.GroupNorm(8, cout), nn.LeakyReLU(0.2))
    return nn.Sequential(nn.ConvTranspose2d(cin, cout, 4, 2, 1), nn.GroupNorm(8, cout), nn.ReLU())


class Generator(nn.Module):
    """A U-Net taking camera (3) + previous output (3) channels, about 8 M parameters."""

    def __init__(self, width=48):
        super().__init__()
        w = width
        self.d1 = nn.Sequential(nn.Conv2d(6, w, 4, 2, 1), nn.LeakyReLU(0.2))
        self.d2, self.d3, self.d4, self.d5 = block(w, w * 2), block(w * 2, w * 4), block(w * 4, w * 8), block(w * 8, w * 8)
        self.u5, self.u4 = block(w * 8, w * 8, False), block(w * 16, w * 4, False)
        self.u3, self.u2 = block(w * 8, w * 2, False), block(w * 4, w, False)
        self.u1 = nn.Sequential(nn.ConvTranspose2d(w * 2, 3, 4, 2, 1), nn.Tanh())

    def forward(self, image, previous):
        x1 = self.d1(torch.cat([image, previous], 1))
        x2 = self.d2(x1)
        x3 = self.d3(x2)
        x4 = self.d4(x3)
        x5 = self.d5(x4)
        y = self.u5(x5)
        y = self.u4(torch.cat([y, x4], 1))
        y = self.u3(torch.cat([y, x3], 1))
        y = self.u2(torch.cat([y, x2], 1))
        return self.u1(torch.cat([y, x1], 1))


class Critic(nn.Module):
    """PatchGAN: judges 70 x 70 patches of (camera, result) pairs."""

    def __init__(self, width=64):
        super().__init__()
        w = width
        self.net = nn.Sequential(
            nn.Conv2d(6, w, 4, 2, 1), nn.LeakyReLU(0.2),
            block(w, w * 2), block(w * 2, w * 4),
            nn.Conv2d(w * 4, w * 8, 4, 1, 1), nn.GroupNorm(8, w * 8), nn.LeakyReLU(0.2),
            nn.Conv2d(w * 8, 1, 4, 1, 1),
        )

    def forward(self, image, result):
        return self.net(torch.cat([image, result], 1))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--data", required=True)
    parser.add_argument("--out", default="runs/reality")
    parser.add_argument("--size", type=int, default=256)
    parser.add_argument("--epochs", type=int, default=200)
    parser.add_argument("--batch", type=int, default=8)
    parser.add_argument("--l1", type=float, default=100.0)
    args = parser.parse_args()

    device = "cuda" if torch.cuda.is_available() else "mps" if torch.backends.mps.is_available() else "cpu"
    data = DataLoader(Pairs(args.data, args.size), batch_size=args.batch, shuffle=True, num_workers=2, drop_last=True)
    generator, critic = Generator().to(device), Critic().to(device)
    opt_g = torch.optim.Adam(generator.parameters(), lr=2e-4, betas=(0.5, 0.999))
    opt_d = torch.optim.Adam(critic.parameters(), lr=2e-4, betas=(0.5, 0.999))
    os.makedirs(args.out, exist_ok=True)
    print(f"{len(data.dataset)} pairs on {device}; generator {sum(p.numel() for p in generator.parameters()) / 1e6:.1f} M parameters")

    for epoch in range(1, args.epochs + 1):
        for now, then in data:
            now, then = now.to(device), then.to(device)
            previous = noisy_previous(then)
            fake = generator(now, previous)

            opt_d.zero_grad()
            real_score, fake_score = critic(now, then), critic(now, fake.detach())
            loss_d = (F.mse_loss(real_score, torch.ones_like(real_score)) + F.mse_loss(fake_score, torch.zeros_like(fake_score))) / 2
            loss_d.backward()
            opt_d.step()

            opt_g.zero_grad()
            score = critic(now, fake)
            loss_g = F.mse_loss(score, torch.ones_like(score)) + args.l1 * F.l1_loss(fake, then)
            loss_g.backward()
            opt_g.step()
        print(f"epoch {epoch}: critic {loss_d.item():.3f}, generator {loss_g.item():.3f}")
        if epoch % 10 == 0 or epoch == args.epochs:
            torch.save(generator.state_dict(), os.path.join(args.out, "generator.pt"))


if __name__ == "__main__":
    main()
