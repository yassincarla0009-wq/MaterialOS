#!/usr/bin/env python3
"""Draws the Material OS wallpaper collection — original, abstract Material You designs
(Pixel-like in spirit: soft shapes, tonal colors). Each becomes a Plasma wallpaper package.

  python3 tools/make-wallpapers.py <wallpapers-dir>     e.g. .../usr/share/wallpapers
"""
import json
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

W, H = 2560, 1440
OUT = sys.argv[1] if len(sys.argv) > 1 else "wallpapers"


def save(name, title, img):
    d = os.path.join(OUT, name, "contents", "images")
    os.makedirs(d, exist_ok=True)
    img.save(os.path.join(d, f"{W}x{H}.png"), optimize=True)
    with open(os.path.join(OUT, name, "metadata.json"), "w") as f:
        json.dump({"KPlugin": {"Id": name, "Name": title, "License": "GPL-3.0",
                               "Authors": [{"Name": "Material OS project"}]}}, f, indent=2)
    print("wallpaper:", name)


def gradient(top, bottom):
    img = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(img)
    for y in range(H):
        t = y / (H - 1)
        d.line([(0, y), (W, y)], fill=tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)))
    return img


def soft(img, radius):
    return img.filter(ImageFilter.GaussianBlur(radius))


def shadowed(base, draw_fn, blur=40, offset=(0, 24), alpha=90):
    """Draw shapes with a soft drop shadow (M3 elevation)."""
    sh = Image.new("L", (W, H), 0)
    draw_fn(ImageDraw.Draw(sh), lambda c: 255)
    sh = sh.filter(ImageFilter.GaussianBlur(blur))
    dark = Image.new("RGB", (W, H), (0, 0, 0))
    mask = Image.new("L", (W, H), 0)
    mask.paste(sh.point(lambda v: v * alpha // 255), offset)
    base = Image.composite(dark, base, mask)
    draw_fn(ImageDraw.Draw(base), lambda c: c)
    return base


# 1. Waves — layered teal hills of sine waves
def waves():
    img = gradient((12, 38, 44), (8, 22, 28))
    d = ImageDraw.Draw(img)
    layers = [((28, 92, 96), 0.48, 140, 1.3), ((38, 122, 120), 0.6, 120, 1.7),
              ((92, 170, 160), 0.72, 100, 2.2), ((160, 214, 200), 0.84, 80, 2.8)]
    for i, (col, base, amp, freq) in enumerate(layers):
        pts = [(x, H * base + amp * math.sin(x / W * math.pi * freq + i * 1.3)) for x in range(0, W + 20, 20)]
        d.polygon(pts + [(W, H), (0, H)], fill=col)
    return img


# 2. Shapes — Material 3 shapes (pill, rounded square, circle, "cookie") floating on blue
def shapes():
    img = gradient((26, 46, 110), (14, 24, 64))

    def draw(d, c):
        d.rounded_rectangle((260, 220, 1060, 520), radius=150, fill=c((120, 160, 255)))          # pill
        d.rounded_rectangle((1640, 160, 2160, 680), radius=130, fill=c((190, 210, 255)))         # rounded square
        d.ellipse((1180, 760, 1700, 1280), fill=c((90, 130, 230)))                               # circle
        # cookie (scalloped circle)
        cx, cy, r = 600, 1020, 260
        pts = [(cx + (r + 28 * math.cos(9 * a)) * math.cos(a), cy + (r + 28 * math.cos(9 * a)) * math.sin(a))
               for a in [i * 2 * math.pi / 360 for i in range(360)]]
        d.polygon(pts, fill=c((160, 190, 255)))
        d.rounded_rectangle((1960, 900, 2400, 1140), radius=120, fill=c((70, 100, 200)))          # small pill
    return shadowed(img, draw)


# 3. Circles — overlapping warm circles (peach/orange)
def circles():
    img = gradient((52, 28, 18), (30, 16, 10))

    def draw(d, c):
        d.ellipse((-200, 500, 900, 1600), fill=c((196, 106, 52)))
        d.ellipse((700, -300, 1900, 900), fill=c((240, 160, 100)))
        d.ellipse((1500, 600, 2700, 1800), fill=c((255, 196, 150)))
        d.ellipse((1100, 820, 1500, 1220), fill=c((150, 74, 36)))
    return shadowed(img, draw, blur=60, offset=(0, 30), alpha=110)


# 4. Hills — soft green rolling hills with a pale sun
def hills():
    img = gradient((210, 232, 200), (150, 196, 150))
    d = ImageDraw.Draw(img)
    d.ellipse((1720, 260, 2080, 620), fill=(244, 248, 226))
    # (color, center x, top of the hill, half-width) — far hills first
    for col, cx, top, rx in [((120, 178, 118), 700, 760, 1500), ((78, 146, 90), 2000, 880, 1400),
                             ((44, 108, 66), 1150, 1040, 1700)]:
        d.ellipse((cx - rx, top, cx + rx, top + 1400), fill=col)
    return img


# 5. Dusk — pink-to-violet sky, setting sun, layered dunes
def dusk():
    img = gradient((255, 176, 160), (110, 60, 140))
    d = ImageDraw.Draw(img)
    d.ellipse((1080, 620, 1480, 1020), fill=(255, 226, 190))
    for col, base, amp, ph in [((150, 74, 130), 0.70, 60, 0.0), ((104, 48, 110), 0.80, 70, 1.6), ((64, 28, 80), 0.90, 50, 3.1)]:
        pts = [(x, H * base + amp * math.sin(x / W * math.pi * 2 + ph)) for x in range(0, W + 20, 20)]
        d.polygon(pts + [(W, H), (0, H)], fill=col)
    return img


# 6. Blobs — the original Material OS look (violet tonal blobs)
def blobs():
    surface = (20, 18, 24)
    img = Image.new("RGB", (W, H), surface)
    glow = Image.new("RGB", (W, H), surface)
    d = ImageDraw.Draw(glow)
    d.ellipse((-400, -500, 1300, 900), fill=(79, 55, 139))
    d.ellipse((1500, 700, 3100, 2000), fill=(99, 59, 72))
    d.ellipse((1800, -350, 2700, 450), fill=(74, 68, 88))
    d.ellipse((700, 900, 1500, 1700), fill=(56, 30, 114))
    return Image.blend(img, soft(glow, 260), 0.9)


for name, title, fn in [("MaterialOS", "Material", blobs), ("MaterialWaves", "Waves", waves),
                        ("MaterialShapes", "Shapes", shapes), ("MaterialCircles", "Circles", circles),
                        ("MaterialHills", "Hills", hills), ("MaterialDusk", "Dusk", dusk)]:
    save(name, title, fn())
