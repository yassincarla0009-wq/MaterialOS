#!/usr/bin/python3
"""Material OS dynamic color ("Material You") — our own implementation, no third-party code.

Picks a seed color from the wallpaper and builds Material 3 tonal palettes from it, the way Pixel
does: tone = CIELAB lightness L*, palettes differ by hue and chroma (TonalSpot style).

  material-colors [--wallpaper FILE] [--seed #RRGGBB] [--mode dark|light] [--apply]

Writes ~/.config/material-os/colors.json (every M3 role, dark and light) and
~/.local/share/color-schemes/MaterialYou{Dark,Light}.colors; --apply switches Plasma to it.
"""
import argparse
import colorsys
import json
import math
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.realpath(__file__)))
sys.dont_write_bytecode = True

# ------------------------------------------------------------------ color math (sRGB <-> CIELAB)
D65 = (0.95047, 1.0, 1.08883)


def _lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def _gam(c):
    return 12.92 * c if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055


def rgb_to_lab(rgb):
    r, g, b = (_lin(v / 255) for v in rgb)
    x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / D65[0]
    y = (0.2126 * r + 0.7152 * g + 0.0722 * b) / D65[1]
    z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / D65[2]
    f = lambda t: t ** (1 / 3) if t > 216 / 24389 else (24389 / 27 * t + 16) / 116
    fx, fy, fz = f(x), f(y), f(z)
    return 116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz)


def lab_to_rgb_raw(L, a, b):
    fy = (L + 16) / 116
    fx, fz = fy + a / 500, fy - b / 200
    inv = lambda t: t ** 3 if t ** 3 > 216 / 24389 else (116 * t - 16) / (24389 / 27)
    x, y, z = inv(fx) * D65[0], inv(fy) * D65[1], inv(fz) * D65[2]
    r = 3.2406 * x - 1.5372 * y - 0.4986 * z
    g = -0.9689 * x + 1.8758 * y + 0.0415 * z
    bb = 0.0557 * x - 0.2040 * y + 1.0570 * z
    return r, g, bb


def lch(tone, chroma, hue):
    """CIELCh -> sRGB hex, keeping tone and hue exact and lowering chroma until it fits sRGB."""
    tone = max(0.0, min(100.0, tone))
    h = math.radians(hue)

    def rgb_at(c):
        return lab_to_rgb_raw(tone, c * math.cos(h), c * math.sin(h))

    def fits(c):
        return all(-1e-4 <= v <= 1.0001 for v in rgb_at(c))

    if fits(chroma):
        c = chroma
    else:                                   # binary search the most colorful in-gamut chroma
        lo, hi = 0.0, chroma
        for _ in range(22):
            mid = (lo + hi) / 2
            if fits(mid):
                lo = mid
            else:
                hi = mid
        c = lo
    return "#%02X%02X%02X" % tuple(round(max(0, min(1, _gam(max(0, v)))) * 255) for v in rgb_at(c))


def to_lch(rgb):
    L, a, b = rgb_to_lab(rgb)
    return L, math.hypot(a, b), math.degrees(math.atan2(b, a)) % 360


# ------------------------------------------------------------------ seed from wallpaper
def seed_from_image(path):
    """Colorful, common hue in the image (like Material's 'score': chroma-weighted hue histogram)."""
    from PIL import Image
    im = Image.open(path).convert("RGB")
    im.thumbnail((96, 96))
    bins = [0.0] * 36
    sums = [[0.0, 0.0, 0.0] for _ in range(36)]
    for px in getattr(im, "get_flattened_data", im.getdata)():
        L, C, H = to_lch(px)
        if C < 8 or L < 8 or L > 95:
            continue
        i = int(H // 10) % 36
        w = min(C, 60) / 60
        bins[i] += w
        for k in range(3):
            sums[i][k] += px[k] * w
    # smooth across neighbouring hues, then take the strongest
    smooth = [bins[i - 1] * 0.5 + bins[i] + bins[(i + 1) % 36] * 0.5 for i in range(36)]
    best = max(range(36), key=lambda i: smooth[i])
    if smooth[best] == 0:
        return (103, 80, 164)              # grey wallpaper: Material baseline purple
    w = bins[best] or 1
    return tuple(int(sums[best][k] / w) for k in range(3))


# ------------------------------------------------------------------ Material 3 scheme (TonalSpot)
def palettes(seed_rgb):
    _, c, h = to_lch(seed_rgb)
    return {
        "a1": (max(c, 48) * 0.85, h),          # primary
        "a2": (22, h),                          # secondary
        "a3": (34, (h + 60) % 360),             # tertiary
        "n1": (5, h),                           # neutral
        "n2": (9, h),                           # neutral variant
        "err": (68, 25),                        # error (red)
    }


ROLES = {
    #  role                     palette  dark  light
    "primary":                  ("a1", 80, 40),
    "onPrimary":                ("a1", 20, 100),
    "primaryContainer":         ("a1", 30, 90),
    "onPrimaryContainer":       ("a1", 90, 10),
    "secondary":                ("a2", 80, 40),
    "onSecondary":              ("a2", 20, 100),
    "secondaryContainer":       ("a2", 30, 90),
    "onSecondaryContainer":     ("a2", 90, 10),
    "tertiary":                 ("a3", 80, 40),
    "onTertiary":               ("a3", 20, 100),
    "tertiaryContainer":        ("a3", 30, 90),
    "onTertiaryContainer":      ("a3", 90, 10),
    "error":                    ("err", 80, 40),
    "onError":                  ("err", 20, 100),
    "errorContainer":           ("err", 30, 90),
    "onErrorContainer":         ("err", 90, 10),
    "surface":                  ("n1", 6, 98),
    "surfaceDim":               ("n1", 6, 87),
    "surfaceBright":            ("n1", 24, 98),
    "surfaceContainerLowest":   ("n1", 4, 100),
    "surfaceContainerLow":      ("n1", 10, 96),
    "surfaceContainer":         ("n1", 12, 94),
    "surfaceContainerHigh":     ("n1", 17, 92),
    "surfaceContainerHighest":  ("n1", 22, 90),
    "onSurface":                ("n1", 90, 10),
    "onSurfaceVariant":         ("n2", 80, 30),
    "outline":                  ("n2", 60, 50),
    "outlineVariant":           ("n2", 30, 80),
    "inverseSurface":           ("n1", 90, 20),
    "inverseOnSurface":         ("n1", 20, 95),
    "inversePrimary":           ("a1", 40, 80),
    "scrim":                    ("n1", 0, 0),
    "shadow":                   ("n1", 0, 0),
}


def scheme(seed_rgb):
    pals = palettes(seed_rgb)
    out = {"seed": "#%02X%02X%02X" % tuple(seed_rgb), "dark": {}, "light": {}}
    for role, (pal, dark_tone, light_tone) in ROLES.items():
        c, h = pals[pal]
        out["dark"][role] = lch(dark_tone, c, h)
        out["light"][role] = lch(light_tone, c, h)
    return out


# ------------------------------------------------------------------ KDE color scheme
def kde_rgb(hexcolor):
    return ",".join(str(int(hexcolor[i:i + 2], 16)) for i in (1, 3, 5))


def kde_scheme(s, dark, name):
    p = s["dark" if dark else "light"]
    c = lambda role: kde_rgb(p[role])
    common = lambda bg, alt, fg: (
        f"BackgroundAlternate={c(alt)}\nBackgroundNormal={c(bg)}\nDecorationFocus={c('primary')}\n"
        f"DecorationHover={c('primary')}\nForegroundActive={c('primary')}\nForegroundInactive={c('onSurfaceVariant')}\n"
        f"ForegroundLink={c('primary')}\nForegroundNegative={c('error')}\nForegroundNeutral={c('tertiary')}\n"
        f"ForegroundNormal={c(fg)}\nForegroundPositive={c('primary')}\nForegroundVisited={c('tertiary')}\n")
    groups = {
        "Colors:Window": common("surfaceContainer", "surfaceContainerHigh", "onSurface"),
        "Colors:View": common("surface", "surfaceContainerLow", "onSurface"),
        "Colors:Button": common("surfaceContainerHighest", "surfaceContainerHigh", "onSurface"),
        "Colors:Selection": common("primary", "primaryContainer", "onPrimary"),
        "Colors:Tooltip": common("inverseSurface", "inverseSurface", "inverseOnSurface"),
        "Colors:Complementary": common("surfaceContainerHigh", "surfaceContainerHighest", "onSurface"),
        "Colors:Header": common("surfaceContainer", "surfaceContainerHigh", "onSurface"),
        "Colors:Header][Inactive": common("surfaceContainer", "surfaceContainerHigh", "onSurfaceVariant"),
    }
    text = [f"[General]\nColorScheme={name}\nName=Material You {'Dark' if dark else 'Light'}\nshadeSortColumn=true\n"]
    for g, body in groups.items():
        text.append(f"[{g}]\n{body}")
    text.append(f"[WM]\nactiveBackground={c('surfaceContainer')}\nactiveBlend={c('onSurface')}\n"
                f"activeForeground={c('onSurface')}\ninactiveBackground={c('surfaceContainer')}\n"
                f"inactiveBlend={c('onSurfaceVariant')}\ninactiveForeground={c('onSurfaceVariant')}\n")
    text.append("[KDE]\ncontrast=4\n\n[ColorEffects:Disabled]\nColorEffect=0\nContrastEffect=1\nContrastAmount=0.55\n"
                "IntensityEffect=2\nIntensityAmount=0.1\n\n[ColorEffects:Inactive]\nEnable=false\n")
    return "\n".join(text)


def wallpaper_path():
    """The current Plasma wallpaper, or the Material OS default."""
    rc = os.path.expanduser("~/.config/plasma-org.kde.plasma.desktop-appletsrc")
    found = None
    try:
        for line in open(rc):
            if line.startswith("Image="):
                found = line.split("=", 1)[1].strip()
    except OSError:
        pass
    path = (found or "/usr/share/wallpapers/MaterialOS/").replace("file://", "")
    if os.path.isdir(path):                   # a wallpaper package: pick its biggest image
        imgs = []
        for root, _d, files in os.walk(os.path.join(path, "contents", "images")):
            imgs += [os.path.join(root, f) for f in files]
        path = max(imgs, key=os.path.getsize) if imgs else path
    return path


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--wallpaper")
    ap.add_argument("--seed")
    ap.add_argument("--mode", choices=["dark", "light"])
    ap.add_argument("--apply", action="store_true")
    ap.add_argument("--keep-seed", action="store_true", help="keep a basic color you picked (only the mode changes)")
    ap.add_argument("--if-changed", action="store_true", help="do nothing if the wallpaper's colors didn't change")
    ap.add_argument("--out", default=os.path.expanduser("~/.config/material-os/colors.json"))
    a = ap.parse_args()

    cfg_old = {}
    try:
        cfg_old = json.load(open(a.out))
    except (OSError, ValueError):
        pass
    mode = a.mode or cfg_old.get("mode", "dark")
    if not a.seed and not a.wallpaper and a.keep_seed and cfg_old.get("source") == "custom" and cfg_old.get("seed"):
        a.seed = cfg_old["seed"]
    if a.seed:
        seed = tuple(int(a.seed.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4))
        source = "custom"
    else:
        wp = a.wallpaper or wallpaper_path()
        seed = seed_from_image(wp)
        source = wp

    s = scheme(seed)
    s["mode"] = mode
    s["source"] = source
    if a.apply:
        try:                                # window frames, terminal, startup screen
            import material_desktop
            material_desktop.apply(s, mode)
        except Exception as e:              # decoration must never keep someone from their desktop
            print("material-colors:", e, file=sys.stderr)
    if a.if_changed and cfg_old.get("seed") == s["seed"] and cfg_old.get("mode") == mode:
        return 0
    os.makedirs(os.path.dirname(a.out), exist_ok=True)
    tmp = a.out + ".tmp"
    with open(tmp, "w") as f:
        json.dump(s, f, indent=2)
    os.replace(tmp, a.out)

    cs_dir = os.path.expanduser("~/.local/share/color-schemes")
    os.makedirs(cs_dir, exist_ok=True)
    for dark in (True, False):
        name = "MaterialYouDynamic" + ("Dark" if dark else "Light")
        with open(os.path.join(cs_dir, name + ".colors"), "w") as f:
            f.write(kde_scheme(s, dark, name))
    print(json.dumps({"seed": s["seed"], "mode": mode, "primary": s[mode]["primary"]}))

    if a.apply:
        name = "MaterialYouDynamic" + ("Dark" if mode == "dark" else "Light")
        # applying the same name twice is a no-op in Plasma, so bounce through the other one
        other = "MaterialYouDynamic" + ("Light" if mode == "dark" else "Dark")
        subprocess.run(["plasma-apply-colorscheme", other], capture_output=True)
        subprocess.run(["plasma-apply-colorscheme", name], capture_output=True)


if __name__ == "__main__":
    sys.exit(main())
