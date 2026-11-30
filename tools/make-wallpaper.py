#!/usr/bin/env python3
"""Draws the default Material OS wallpaper (Material You tonal blobs on a dark surface)."""
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

W, H = 2560, 1440
SURFACE = (20, 18, 24)

img = Image.new("RGB", (W, H), SURFACE)
glow = Image.new("RGB", (W, H), SURFACE)
d = ImageDraw.Draw(glow)
d.ellipse((-400, -500, 1300, 900), fill=(79, 55, 139))      # primary container
d.ellipse((1500, 700, 3100, 2000), fill=(99, 59, 72))       # tertiary container
d.ellipse((1800, -350, 2700, 450), fill=(74, 68, 88))       # secondary container
d.ellipse((700, 900, 1500, 1700), fill=(56, 30, 114))       # deep primary
glow = glow.filter(ImageFilter.GaussianBlur(260))
img = Image.blend(img, glow, 0.9)

for path in sys.argv[1:]:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True)
    print("wallpaper:", path)
