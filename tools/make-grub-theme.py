#!/usr/bin/env python3
"""
Draws the Material You (Material 3, dark) GRUB theme for the Material OS live USB.
Output: config/bootloaders/grub-pc/live-theme/  (background, menu card, selection pill)
Fonts (Roboto) are converted separately with grub-mkfont by build.sh.
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = sys.argv[1] if len(sys.argv) > 1 else "config/bootloaders/grub-pc/live-theme"
os.makedirs(OUT, exist_ok=True)

# Material 3 dark scheme (seed #6750A4)
SURFACE = (20, 18, 24)
SURFACE_CONTAINER = (33, 31, 38)
SURFACE_CONTAINER_HIGH = (43, 41, 48)
PRIMARY = (208, 188, 255)
PRIMARY_CONTAINER = (79, 55, 139)
TERTIARY = (239, 184, 200)
ON_SURFACE = (230, 224, 233)

W, H = 1920, 1080


def font(size, weight="Regular"):
    for path in (f"/usr/share/fonts/truetype/roboto/unhinted/RobotoTTF/Roboto-{weight}.ttf",
                 f"/usr/share/fonts/truetype/roboto/hinted/Roboto-{weight}.ttf",
                 f"/usr/share/fonts/truetype/roboto/Roboto-{weight}.ttf"):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


# --- background: dark surface with soft tonal "blobs" (Material You wallpaper feel)
bg = Image.new("RGB", (W, H), SURFACE)
glow = Image.new("RGB", (W, H), SURFACE)
g = ImageDraw.Draw(glow)
g.ellipse((-300, -350, 900, 650), fill=PRIMARY_CONTAINER)
g.ellipse((1250, 600, 2300, 1500), fill=(99, 59, 72))  # tertiary container
g.ellipse((1400, -250, 2000, 300), fill=(74, 68, 88))  # secondary container
glow = glow.filter(ImageFilter.GaussianBlur(220))
bg = Image.blend(bg, glow, 0.85)

d = ImageDraw.Draw(bg)
# logo: rounded "M" tile in primary, then the wordmark
tile = (W // 2 - 300, 150, W // 2 - 200, 250)
d.rounded_rectangle(tile, radius=32, fill=PRIMARY)
f_logo = font(72, "Bold")
d.text(((tile[0] + tile[2]) / 2, (tile[1] + tile[3]) / 2 + 2), "M", font=f_logo, fill=PRIMARY_CONTAINER, anchor="mm")
d.text((tile[2] + 32, (tile[1] + tile[3]) / 2), "Material OS", font=font(76, "Medium"), fill=ON_SURFACE, anchor="lm")
d.text((W // 2, 300), "Choose how to start", font=font(30), fill=(202, 196, 208), anchor="mm")
bg.save(os.path.join(OUT, "background.png"), optimize=True)


# --- 9-slice pieces for GRUB's pixmap boxes (corners, edges, center)
def nine_slice(prefix, color, radius, size=None):
    s = radius * 2 + 2
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    ImageDraw.Draw(img).rounded_rectangle((0, 0, s - 1, s - 1), radius=radius, fill=color + (255,))
    r = radius
    parts = {
        "nw": (0, 0, r, r), "n": (r, 0, r + 2, r), "ne": (r + 2, 0, s, r),
        "w": (0, r, r, r + 2), "c": (r, r, r + 2, r + 2), "e": (r + 2, r, s, r + 2),
        "sw": (0, r + 2, r, s), "s": (r, r + 2, r + 2, s), "se": (r + 2, r + 2, s, s),
    }
    for name, box in parts.items():
        img.crop(box).save(os.path.join(OUT, f"{prefix}_{name}.png"))


nine_slice("menu", SURFACE_CONTAINER, 28)        # the rounded card behind the menu
nine_slice("select", PRIMARY_CONTAINER, 14)      # the pill under the selected item (GRUB draws corners OUTSIDE the row, so keep them small)
nine_slice("bar", SURFACE_CONTAINER_HIGH, 6)     # countdown track
nine_slice("barfill", PRIMARY, 6)                # countdown progress

print("theme images written to", OUT)
