#!/usr/bin/env python3
"""Draws "Dunes", the Pixel-desktop wallpaper: blue sky with soft clouds, hazy mountains and layered sand
dunes lit from the left. An original drawing made from math (no photo), so it can ship under the GPL.
Its warm sand gives Material You a golden accent.

  python3 tools/make-dunes.py <wallpapers-dir>     e.g. config/includes.chroot/usr/share/wallpapers
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

W, H = 2560, 1440
OUT = sys.argv[1] if len(sys.argv) > 1 else "wallpapers"
rng = np.random.default_rng(59)

X = np.arange(W, dtype=np.float32)
Y = np.arange(H, dtype=np.float32)[:, None]


def mix(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return np.asarray(a, np.float32) * (1 - t) + np.asarray(b, np.float32) * t


def smooth_noise(gw, gh, seed_scale=1.0):
    """Fractal value noise, W x H, 0..1."""
    acc = np.zeros((H, W), np.float32)
    amp, total = 1.0, 0.0
    for octave in range(5):
        g = rng.random((gh * 2 ** octave + 1, gw * 2 ** octave + 1)).astype(np.float32)
        img = Image.fromarray((g * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC)
        acc += np.asarray(img, np.float32) / 255 * amp
        total += amp
        amp *= 0.5 * seed_scale
    return acc / total


# ---------------------------------------------------------------- sky
horizon = 0.45 * H
t = (Y / horizon).repeat(W, 1)
sky = mix((74, 132, 186), (196, 222, 236), t ** 1.1)

# clouds: soft streaks, stretched sideways, thicker up high
n = smooth_noise(3, 5)
streak = np.asarray(Image.fromarray((n * 255).astype(np.uint8)).resize((W // 3, H), Image.BICUBIC)
                    .resize((W, H), Image.BICUBIC), np.float32) / 255
cover = np.clip((streak - 0.40) * 3.6, 0, 1) ** 1.2
cover *= np.clip(1 - (Y / (horizon * 0.95)) ** 3, 0, 1)
cover = np.asarray(Image.fromarray((cover * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(5)), np.float32) / 255
shade = np.clip(1 - (n - 0.4) * 1.6, 0.72, 1.0)          # the undersides a touch grey-blue
cloud = np.stack([245 * shade, 248 * shade, 252 * shade], -1)
img = mix(sky, cloud, cover * 0.97)

# distant mountains: two hazy blue ranges on the horizon, reaching down behind the first dunes
for lift, tone, ph in ((70, (126, 160, 192), 0.0), (36, (106, 142, 178), 2.2)):
    m = (horizon - lift - 30 * np.sin(X / 260 + 1.3 + ph) - 18 * np.sin(X / 113 + 0.4 + ph)
         - 9 * np.sin(X / 47 + ph) - 4 * np.sin(X / 17 + ph))
    mountain = (Y >= m[None, :]) & (Y < horizon + 0.12 * H)
    fade = np.clip((Y - m[None, :]) / 140, 0, 1)
    img = np.where(mountain[..., None], mix(tone, (150, 178, 204), fade * 0.5), img)


# ---------------------------------------------------------------- dunes, back to front
def ridge(base, parts, xs=X):
    """Crest line: sharp tops, rounded hollows (y in pixels, smaller is higher)."""
    r = np.full(xs.shape, base, np.float32)
    for amp, period, phase in parts:
        s = (np.sin(xs / period + phase) * 0.5 + 0.5) ** 1.7
        r -= amp * s
    return r


LIT_TOP, LIT_LOW = np.array((246, 196, 118), np.float32), np.array((222, 152, 78), np.float32)
SHADE_TOP, SHADE_LOW = np.array((124, 92, 84), np.float32), np.array((92, 70, 74), np.float32)
HAZE = np.array((186, 196, 206), np.float32)

layers = [
    # base y, crest waves, how far the shadow reaches, haze
    (0.485 * H, [(24, 140, 0.3), (12, 61, 2.0)], 70, 0.50),
    (0.545 * H, [(46, 230, 1.9), (18, 83, 0.7)], 110, 0.36),
    (0.640 * H, [(86, 330, 4.1), (26, 120, 1.2)], 170, 0.22),
    (0.780 * H, [(140, 470, 2.6), (34, 170, 5.0)], 260, 0.10),
    (0.990 * H, [(250, 720, 0.9), (40, 260, 3.3)], 400, 0.0),
]
grain = smooth_noise(160, 90) - 0.5
for base, parts, reach, haze in layers:
    r = ridge(base, parts)
    inside = Y >= r[None, :]
    depth = np.clip((Y - r[None, :]) / (H * 0.22), 0, 1)
    lit = mix(LIT_TOP, LIT_LOW, depth)
    shade = mix(SHADE_TOP, SHADE_LOW, depth)
    # lee faces: where the crest falls away to the right, the slope behind it is in shadow. Its lower edge is
    # the crest a little further right; the steeper the fall, the deeper the shadow.
    lee = ridge(base, parts, X + reach) + reach * 0.10
    in_shadow = inside & (Y < lee[None, :])
    edge = np.clip((lee[None, :] - Y) / 5, 0, 1) * np.clip((lee - r)[None, :] / 12, 0, 1)
    col = mix(lit, shade, np.where(inside, edge, 0))
    # wind ripples on the sunny side, faint
    ripple = (np.sin((Y * 0.9 + X[None, :] * 0.35 + grain * 40) / (2.6 + depth * 6)) * 0.5 + 0.5) ** 6
    col = col * (1 - (ripple * 0.06 * (1 - depth) * (~in_shadow))[..., None])
    col += (grain * 14)[..., None]
    col = mix(col, HAZE, np.full((H, W), haze))
    # the crest catches the light: a thin bright line
    crest = np.clip(1 - np.abs(Y - r[None, :]) / 2.2, 0, 1) * (1 - haze)
    col = mix(col, (255, 230, 190), crest * 0.5)
    img = np.where(inside[..., None], col, img)

img = np.clip(img, 0, 255).astype(np.uint8)
out = Image.fromarray(img, "RGB").filter(ImageFilter.GaussianBlur(0.6))

name = "MaterialDunes"
d = os.path.join(OUT, name, "contents", "images")
os.makedirs(d, exist_ok=True)
out.save(os.path.join(d, f"{W}x{H}.jpg"), quality=88, optimize=True, progressive=True)
with open(os.path.join(OUT, name, "metadata.json"), "w") as f:
    json.dump({"KPlugin": {"Id": name, "Name": "Dunes", "License": "GPL-3.0",
                           "Authors": [{"Name": "Material OS project"}]}}, f, indent=2)
    f.write("\n")
print("wallpaper:", os.path.join(d, f"{W}x{H}.jpg"))
