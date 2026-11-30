#!/usr/bin/env python3
"""Generates the "Material You" Plasma desktop theme (Material 3 shapes for popups, the floating
shelf, tooltips and widget backgrounds). Only the files we change are written; Plasma falls back to
Breeze for everything else.

  python3 tools/make-plasma-theme.py <out-dir>   (default: config/includes.chroot/usr/share/plasma/desktoptheme/material)

Each frame is a 9-slice: elements topleft/top/topright/left/center/right/bottomleft/bottom/bottomright,
"hint-*-margin" rects (content padding, read from the rect's size) and shadow-* elements (drawn by KWin).
Colors use Plasma's ColorScheme-* classes, so they follow the system color scheme (Material You Dark).
"""
import json
import os
import sys

OUT = sys.argv[1] if len(sys.argv) > 1 else "config/includes.chroot/usr/share/plasma/desktoptheme/material"

STYLE = """<style type="text/css" id="current-color-scheme">
  .ColorScheme-Background { color:#211F26; }
  .ColorScheme-Text { color:#E6E0E9; }
  .ColorScheme-Highlight { color:#D0BCFF; }
</style>"""


def frame(radius, margin, fill_class="ColorScheme-Background", opacity=1.0,
          shadow=24, shadow_alpha=0.30, extra_hints=None, prefix=""):
    """SVG elements for one rounded 9-slice frame (optionally with an id prefix such as 'thick-')."""
    r, e = radius, 4                      # corner size, edge thickness of the stretchable middles
    st = f'class="{fill_class}" style="fill:currentColor;fill-opacity:{opacity}"'
    p = prefix
    els = []
    # corners (quarter circles filling the corner square)
    els.append(f'<path id="{p}topleft" {st} d="M0,{r} A{r},{r} 0 0 1 {r},0 L{r},{r} Z"/>')
    els.append(f'<path id="{p}topright" {st} d="M{r+e},0 A{r},{r} 0 0 1 {2*r+e},{r} L{r+e},{r} Z"/>')
    els.append(f'<path id="{p}bottomleft" {st} d="M0,{r+e} L{r},{r+e} L{r},{2*r+e} A{r},{r} 0 0 1 0,{r+e} Z"/>')
    els.append(f'<path id="{p}bottomright" {st} d="M{r+e},{r+e} L{2*r+e},{r+e} A{r},{r} 0 0 1 {r+e},{2*r+e} Z"/>')
    # edges + center
    els.append(f'<rect id="{p}top" {st} x="{r}" y="0" width="{e}" height="{r}"/>')
    els.append(f'<rect id="{p}bottom" {st} x="{r}" y="{r+e}" width="{e}" height="{r}"/>')
    els.append(f'<rect id="{p}left" {st} x="0" y="{r}" width="{r}" height="{e}"/>')
    els.append(f'<rect id="{p}right" {st} x="{r+e}" y="{r}" width="{r}" height="{e}"/>')
    els.append(f'<rect id="{p}center" {st} x="{r}" y="{r}" width="{e}" height="{e}"/>')
    # content padding hints (Plasma reads their size; fill is irrelevant)
    hx = 2 * r + e + 20
    hints = {"top": margin, "bottom": margin, "left": margin, "right": margin}
    hints.update(extra_hints or {})
    for i, (side, m) in enumerate(hints.items()):
        if side in ("top", "bottom"):
            els.append(f'<rect id="{p}hint-{side}-margin" x="{hx + i*12}" y="0" width="10" height="{m}" style="fill:none"/>')
        else:
            els.append(f'<rect id="{p}hint-{side}-margin" x="{hx + i*12}" y="0" width="{m}" height="10" style="fill:none"/>')
    if not p:
        els += shadow_elements(shadow, shadow_alpha, r, oy=2 * r + e + 40)
    return els


def shadow_elements(s, alpha, r, oy):
    """Soft drop shadow as a 9-slice of gradients (KWin draws it around popups and the shelf)."""
    d = s + r   # shadow corner covers the blur plus the rounding
    defs = f'''<defs>
  <radialGradient id="sc" cx="1" cy="1" r="1"><stop offset="{r/d:.3f}" stop-color="#000" stop-opacity="{alpha}"/><stop offset="1" stop-color="#000" stop-opacity="0"/></radialGradient>
  <linearGradient id="sv" x1="0" y1="1" x2="0" y2="0"><stop offset="0" stop-color="#000" stop-opacity="{alpha}"/><stop offset="1" stop-color="#000" stop-opacity="0"/></linearGradient>
  <linearGradient id="sh" x1="1" y1="0" x2="0" y2="0"><stop offset="0" stop-color="#000" stop-opacity="{alpha}"/><stop offset="1" stop-color="#000" stop-opacity="0"/></linearGradient>
</defs>'''
    x0, y0 = 0, oy
    out = [defs]
    # corners: each a d×d square whose gradient center points at the frame corner
    out.append(f'<rect id="shadow-topleft" x="{x0}" y="{y0}" width="{d}" height="{d}" fill="url(#sc)"/>')
    out.append(f'<rect id="shadow-topright" x="{x0+d+4}" y="{y0}" width="{d}" height="{d}" fill="url(#sc)" transform="matrix(-1,0,0,1,{2*(x0+d+4)+d},0)"/>')
    out.append(f'<rect id="shadow-bottomleft" x="{x0}" y="{y0+d+4}" width="{d}" height="{d}" fill="url(#sc)" transform="matrix(1,0,0,-1,0,{2*(y0+d+4)+d})"/>')
    out.append(f'<rect id="shadow-bottomright" x="{x0+d+4}" y="{y0+d+4}" width="{d}" height="{d}" fill="url(#sc)" transform="matrix(-1,0,0,-1,{2*(x0+d+4)+d},{2*(y0+d+4)+d})"/>')
    out.append(f'<rect id="shadow-top" x="{x0+d}" y="{y0}" width="4" height="{s}" fill="url(#sv)" transform="matrix(1,0,0,1,0,0)"/>')
    out.append(f'<rect id="shadow-bottom" x="{x0+d}" y="{y0+d+4}" width="4" height="{s}" fill="url(#sv)" transform="matrix(1,0,0,-1,0,{2*(y0+d+4)+s})"/>')
    out.append(f'<rect id="shadow-left" x="{x0}" y="{y0+d}" width="{s}" height="4" fill="url(#sh)"/>')
    out.append(f'<rect id="shadow-right" x="{x0+d+4}" y="{y0+d}" width="{s}" height="4" fill="url(#sh)" transform="matrix(-1,0,0,1,{2*(x0+d+4)+s},0)"/>')
    out.append(f'<rect id="shadow-center" x="{x0+d}" y="{y0+d}" width="4" height="4" style="fill:none"/>')
    # how far the shadow reaches past the frame on each side (offset down a little, like M3 elevation)
    for side, m in (("top", s - 6), ("bottom", s + 2), ("left", s - 2), ("right", s - 2)):
        w, h = (10, m) if side in ("top", "bottom") else (m, 10)
        out.append(f'<rect id="shadow-hint-{side}-margin" x="{x0 + 3*d}" y="{y0}" width="{w}" height="{h}" style="fill:none"/>')
    return out


def svg(elements, w=400, h=400):
    return (f'<?xml version="1.0" encoding="UTF-8"?>\n'
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">\n'
            f'{STYLE}\n' + "\n".join(elements) + "\n</svg>\n")


FILES = {
    # popups (launcher, control centre, menus): Material 3 large shape, 28 px
    "dialogs/background.svg": svg(frame(28, 14, shadow=28, shadow_alpha=0.35)),
    # the floating shelf: fully rounded, slightly translucent (blurred by KWin behind it)
    "widgets/panel-background.svg": svg(frame(28, 6, opacity=0.86, shadow=20, shadow_alpha=0.30)
                                        + frame(28, 6, opacity=0.86, prefix="thick-")),
    # tooltips: small shape
    "widgets/tooltip.svg": svg(frame(12, 10, fill_class="ColorScheme-Background", shadow=14, shadow_alpha=0.30)),
    # desktop widgets
    "widgets/background.svg": svg(frame(24, 16, shadow=20, shadow_alpha=0.25)),
}

METADATA = {
    "KPlugin": {
        "Id": "material",
        "Name": "Material You",
        "Description": "Material You (Material 3) shapes for Material OS",
        "Authors": [{"Name": "Material OS project"}],
        "License": "GPL-3.0",
        "Version": "1.0",
        "Website": "https://github.com/yassincarla0009-wq/MaterialOS",
        "EnabledByDefault": True,
    },
    "X-Plasma-API": "5.0",
}

PLASMARC = """[ContrastEffect]
enabled=true
contrast=0.25
intensity=0.7
saturation=1.6

[AdaptiveTransparency]
enabled=false
"""

for rel, text in FILES.items():
    # same graphics for the normal, translucent (blur) and opaque (no compositing) lookups
    for variant in ("", "translucent/", "opaque/", "solid/"):
        path = os.path.join(OUT, variant + rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
with open(os.path.join(OUT, "metadata.json"), "w", encoding="utf-8", newline="\n") as f:
    json.dump(METADATA, f, indent=2)
    f.write("\n")
with open(os.path.join(OUT, "plasmarc"), "w", encoding="utf-8", newline="\n") as f:
    f.write(PLASMARC)
print("Plasma theme written to", OUT)
