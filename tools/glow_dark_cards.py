#!/usr/bin/env python3
"""Neon glow for the locked cards of the hangar's collection (after tools/render_robot_cards.gd).

The same bloom as tools/glow_dark_portraits.py, for the whole-robot cards: the dark twin of
every pilot is a black silhouette with its neon lines lit; at card size the thin lines vanish,
so the lit pixels are blurred into a soft halo in their own colour, laid over the black shape
and past its edge, and the pilot glows in the dark.
Rewrites art/ui/cards/robots/cast_*_dark.png in place (keeps a raw copy next to them in
art/ui/cards/robots/raw_dark/, which Godot ignores).

    python3 tools/glow_dark_cards.py
"""
import glob
import os
import shutil

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.join(os.path.dirname(__file__), "..", "art", "ui", "cards", "robots")


def glow(path):
    raw_dir = os.path.join(ROOT, "raw_dark")
    os.makedirs(raw_dir, exist_ok=True)
    open(os.path.join(raw_dir, ".gdignore"), "a").close()
    raw = os.path.join(raw_dir, os.path.basename(path))
    # A fresh render replaces the raw copy; the glow is always laid on the raw one.
    if not os.path.exists(raw) or os.path.getmtime(path) > os.path.getmtime(raw):
        shutil.copy(path, raw)
    source = Image.open(raw).convert("RGBA")
    # The halo is sized for a card about 330 px wide on screen.
    k = source.width / 330.0
    base = np.asarray(source).astype(np.float32) / 255.0
    rgb, alpha = base[..., :3], base[..., 3:]
    # The neon: whatever is lit well above the black body.
    lit = (rgb.max(axis=2, keepdims=True) > 0.18).astype(np.float32) * alpha
    neon = rgb * lit
    layers = []
    for radius, gain in ((2, 1.5), (6, 1.15), (14, 0.85)):
        blurred = []
        for channel in range(3):
            c = Image.fromarray((neon[..., channel] * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius * k))
            blurred.append(np.asarray(c).astype(np.float32) / 255.0)
        layers.append(np.stack(blurred, axis=2) * gain)
    halo = np.clip(sum(layers), 0, 1)
    halo_alpha = np.clip(halo.max(axis=2, keepdims=True) * 1.6, 0, 1)
    # Over the silhouette: add the light; outside it: the halo on its own.
    out_rgb = np.clip(rgb + halo, 0, 1)
    out_alpha = np.maximum(alpha, halo_alpha)
    outside = alpha[..., 0] < 0.5
    out_rgb[outside] = np.clip(halo[outside] / np.maximum(halo_alpha[outside], 1e-3), 0, 1)
    out = np.concatenate([out_rgb, out_alpha], axis=2)
    Image.fromarray((out * 255).astype(np.uint8), "RGBA").save(path)
    print("GLOW", path)


if __name__ == "__main__":
    for file in sorted(glob.glob(os.path.join(ROOT, "cast_*_dark.png"))):
        glow(file)
