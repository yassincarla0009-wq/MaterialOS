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
    # bars (the top status bar and the dock): solid and rounded while a window covers the screen. 16 px corners,
    # because Plasma never makes a bar thinner than two corners: the status bar is 32 px.
    "widgets/panel-background.svg": svg(frame(16, 3, opacity=0.94, shadow=20, shadow_alpha=0.30)
                                        + frame(16, 3, opacity=0.94, prefix="thick-")),
    # tooltips: small shape
    "widgets/tooltip.svg": svg(frame(12, 10, fill_class="ColorScheme-Background", shadow=14, shadow_alpha=0.30)),
    # desktop widgets
    "widgets/background.svg": svg(frame(24, 16, shadow=20, shadow_alpha=0.25)),
}



# ---- the small parts: buttons, fields, lists, sliders, switches… (tonal fills, state layers, pills)
def piece(elem, body):
    return f'<g id="{elem}">{body}</g>'


def part(prefix, r, cls="ColorScheme-Text", op=0.0, margin=None, ring=0, inset=None, y=0):
    """A 9-slice with a tonal fill, or only a ring of that width. margin: one number or (top, right, bottom, left)."""
    e, p = 4, prefix + "-" if prefix else ""
    c, f = r, r + e
    st = f'class="{cls}" style="fill:currentColor;fill-opacity:{op}"'
    els = []
    for n, x, yy, w, h in (("top", c, 0, e, r), ("bottom", c, f, e, r), ("left", 0, c, r, e), ("right", f, c, r, e)):
        if ring:
            x, yy, w, h = {"top": (x, 0, w, ring), "bottom": (x, f + r - ring, w, ring), "left": (0, yy, ring, h), "right": (f + r - ring, yy, ring, h)}[n]
        box = {"top": (c, 0, e, r), "bottom": (c, f, e, r), "left": (0, c, r, e), "right": (f, c, r, e)}[n]
        els.append(piece(p + n, f'<rect x="{box[0]}" y="{box[1]}" width="{box[2]}" height="{box[3]}" style="fill:#000;fill-opacity:0"/>'
                                f'<rect {st} x="{x}" y="{yy}" width="{w}" height="{h}"/>'))
    for n, cx, cy, sx, sy in (("topleft", c, c, -1, -1), ("topright", f, c, 1, -1), ("bottomleft", c, f, -1, 1), ("bottomright", f, f, 1, 1)):
        s = 1 if sx * sy > 0 else 0
        d = f"M{cx + sx * r},{cy} A{r},{r} 0 0 {s} {cx},{cy + sy * r} "
        if ring:
            q = r - ring
            d += f"L{cx},{cy + sy * q} " + (f"A{q},{q} 0 0 {1 - s} {cx + sx * q},{cy} Z" if q > 0 else f"L{cx},{cy} Z")
        else:
            d += f"L{cx},{cy} Z"
        els.append(piece(p + n, f'<rect x="{min(cx, cx + sx * r)}" y="{min(cy, cy + sy * r)}" width="{r}" height="{r}" style="fill:#000;fill-opacity:0"/><path {st} d="{d}"/>'))
    els.append(f'<rect id="{p}center" {st if not ring else "style=\"fill:#000;fill-opacity:0\""} x="{c}" y="{c}" width="{e}" height="{e}"/>')
    if margin is not None:
        t, rt, b, l = (margin,) * 4 if isinstance(margin, (int, float)) else margin
        for i, (side, m) in enumerate((("top", t), ("right", rt), ("bottom", b), ("left", l))):
            m = max(m, 1)              # KSvg ignores an empty hint and uses the corner size instead
            w, h = (10, m) if side in ("top", "bottom") else (m, 10)
            els.append(f'<rect id="{p}hint-{side}-margin" x="{80 + i * 14}" y="0" width="{w}" height="{h}" style="fill:none"/>')
    if inset is not None:
        for i, side in enumerate(("top", "right", "bottom", "left")):
            w, h = (10, inset) if side in ("top", "bottom") else (inset, 10)
            els.append(f'<rect id="{p}hint-{side}-inset" x="{140 + i * 14}" y="0" width="{w}" height="{h}" style="fill:none"/>')
    return f'<g transform="translate(0,{y})">' + "".join(els) + "</g>"


def sheet(*parts, extra="", stretch=True):
    """Stack parts below each other: (prefix, r, kwargs)."""
    y, body = 0, []
    for prefix, r, kw in parts:
        body.append(part(prefix, r, y=y, **kw))
        y += 2 * r + 24
    if stretch:
        body.append('<rect id="hint-stretch-borders" x="300" y="0" width="4" height="4" style="fill:none"/>')
    return svg(body + ([extra.replace("@Y@", str(y))] if extra else []), 400, max(60, y + 200))


T, H, B = "ColorScheme-Text", "ColorScheme-Highlight", "ColorScheme-Background"
BTN = (6, 10, 6, 10)


def dot(elem, r, cls, op, x, y, box=None, ring=0):
    s = box or 2 * r
    c = s / 2
    shape = (f'<circle class="{cls}" cx="{x + c}" cy="{y + c}" r="{r - ring / 2}" style="fill:none;stroke:currentColor;stroke-width:{ring};stroke-opacity:{op}"/>' if ring
             else f'<circle class="{cls}" cx="{x + c}" cy="{y + c}" r="{r}" style="fill:currentColor;fill-opacity:{op}"/>')
    return piece(elem, f'<rect x="{x}" y="{y}" width="{s}" height="{s}" style="fill:#000;fill-opacity:0"/>' + shape)


def spinner(elem, x, y, s, marker=""):
    r = s * 0.38
    return piece(elem, f'<rect x="{x}" y="{y}" width="{s}" height="{s}" style="fill:#000;fill-opacity:0"/>'
                       f'<path class="{H}" d="M{x + s / 2},{y + s / 2 - r} A{r},{r} 0 1 1 {x + s / 2 - r},{y + s / 2}" '
                       f'style="fill:none;stroke:currentColor;stroke-width:{max(2, s * 0.11)};stroke-linecap:round"/>')


none = dict(op=0.0)
FILES.update({
    "widgets/button.svg": sheet(
        ("normal", 14, dict(cls=H, op=0.22, margin=BTN)), ("hover", 14, dict(cls=H, op=0.12, margin=BTN)), ("pressed", 14, dict(cls=H, op=0.42, margin=BTN)),
        ("focus", 14, dict(cls=H, op=1, ring=2, margin=BTN)), ("shadow", 14, dict(op=0, margin=0)), ("mask-normal", 14, dict(op=1)),
        ("toolbutton-hover", 14, dict(op=0.09, margin=BTN)), ("toolbutton-pressed", 14, dict(op=0.16, margin=BTN)), ("toolbutton-focus", 14, dict(cls=H, op=1, ring=2, margin=BTN))),
    "widgets/lineedit.svg": sheet(
        ("base", 14, dict(op=0.09, margin=(7, 12, 7, 12))), ("hover", 14, dict(op=0.25, ring=1, margin=0)),
        ("focus", 14, dict(cls=H, op=1, ring=2, margin=0)), ("focusframe", 14, dict(op=0, margin=0)),
        extra='<rect id="hint-focus-over-base" x="300" y="20" width="4" height="4" style="fill:none"/>'),
    "widgets/listitem.svg": sheet(
        ("normal", 12, dict(op=0, margin=8)), ("hover", 12, dict(op=0.08, margin=8)), ("pressed", 12, dict(cls=H, op=0.28, margin=8)), ("section", 12, dict(op=0, margin=8)),
        extra=f'<rect id="separator" class="{T}" x="200" y="20" width="20" height="1" style="fill:currentColor;fill-opacity:0.14"/>'),
    "widgets/viewitem.svg": sheet(
        ("normal", 14, dict(op=0, margin=4)), ("hover", 14, dict(op=0.09, margin=4)), ("selected", 14, dict(cls=H, op=0.26, margin=4)), ("selected+hover", 14, dict(cls=H, op=0.34, margin=4))),
    "widgets/slider.svg": sheet(("groove", 4, dict(cls=H, op=0.26)), ("groove-highlight", 4, dict(cls=H, op=1)),
        extra="".join([dot("horizontal-slider-handle", 10, H, 1, 100, 60), dot("horizontal-slider-hover", 12, H, 0.2, 130, 60), dot("horizontal-slider-focus", 14, H, 0.3, 160, 60),
                       dot("horizontal-slider-shadow", 10, T, 0, 200, 60), dot("vertical-slider-handle", 10, H, 1, 100, 100), dot("vertical-slider-hover", 12, H, 0.2, 130, 100),
                       dot("vertical-slider-focus", 14, H, 0.3, 160, 100), dot("vertical-slider-shadow", 10, T, 0, 200, 100),
                       '<rect id="hint-handle-size" x="300" y="20" width="20" height="20" style="fill:none"/>'])),
    "widgets/switch.svg": sheet(("inactive", 11, dict(op=0.22)), ("active", 11, dict(cls=H, op=1)),
        extra="".join([dot("handle", 8, B, 1, 100, 60, 22), dot("handle-hover", 9, B, 1, 130, 60, 22), dot("handle-pressed", 10, B, 1, 160, 60, 22), dot("handle-focus", 11, H, 0.35, 190, 60, 22),
                       dot("handle-shadow", 8, T, 0, 220, 60, 22), '<rect id="hint-bar-size" x="300" y="20" width="42" height="22" style="fill:none"/>'])),
    "widgets/checkmarks.svg": svg([
        piece("checkbox", f'<rect x="0" y="0" width="22" height="22" style="fill:#000;fill-opacity:0"/><path class="{H}" d="M6,11.5 L9.6,15 L16.2,7.4" style="fill:none;stroke:currentColor;stroke-width:2.4;stroke-linecap:round;stroke-linejoin:round"/>'),
        dot("radiobutton", 5, H, 1, 40, 0, 22)], 80, 40),
    "widgets/radiobutton.svg": svg([dot("normal", 9, T, 0.75, 0, 0, 22, 2), dot("checked", 9, H, 1, 30, 0, 22, 2), dot("hover", 9, T, 0.1, 60, 0, 22), dot("focus", 10, H, 0.9, 90, 0, 22, 2),
        dot("symbol", 5, H, 1, 120, 0, 22), dot("shadow", 9, T, 0, 150, 0, 22), '<rect id="hint-size" x="180" y="0" width="22" height="22" style="fill:none"/>'], 240, 40),
    "widgets/scrollbar.svg": sheet(("slider", 3, dict(op=0.32, inset=3)), ("mouseover-slider", 3, dict(cls=H, op=1, inset=3)), ("background-vertical", 3, dict(op=0, inset=3)), ("background-horizontal", 3, dict(op=0, inset=3)),
        extra='<rect id="hint-scrollbar-size" x="300" y="20" width="12" height="12" style="fill:none"/>'),
    "widgets/tabbar.svg": sheet(*[(f"{side}-active-tab", 14, dict(cls=H, op=0.26, margin=(5, 10, 5, 10))) for side in ("north", "south", "east", "west")]),
    "widgets/bar_meter_horizontal.svg": sheet(("bar-inactive", 4, dict(cls=H, op=0.26)), ("bar-active", 4, dict(cls=H, op=1)),
        extra='<rect id="hint-bar-size" x="300" y="20" width="8" height="8" style="fill:none"/>'),
    "widgets/bar_meter_vertical.svg": sheet(("bar-inactive", 4, dict(cls=H, op=0.26)), ("bar-active", 4, dict(cls=H, op=1)),
        extra='<rect id="hint-bar-size" x="300" y="20" width="8" height="8" style="fill:none"/>'),
    "widgets/plasmoidheading.svg": sheet(("header", 8, dict(op=0, margin=8)), ("footer", 8, dict(op=0, margin=8)),
        extra="".join(f'<rect id="hint-{s}-margin" x="{200 + i * 14}" y="0" width="8" height="8" style="fill:none"/>' for i, s in enumerate(("top", "bottom", "left", "right")))),
    "widgets/frame.svg": sheet(("plain", 14, dict(op=0, margin=8)), ("raised", 14, dict(op=0.06, margin=8)), ("sunken", 14, dict(op=0.05, margin=8)), ("border", 14, dict(op=0.14, ring=1, margin=8))),
    "widgets/toolbar.svg": sheet(("", 8, dict(op=0, margin=4))),
    "widgets/menubaritem.svg": sheet(("normal", 12, dict(op=0, margin=6)), ("hover", 12, dict(op=0.09, margin=6)), ("pressed", 12, dict(cls=H, op=0.26, margin=6))),
    "widgets/line.svg": svg([f'<rect id="horizontal-line" class="{T}" x="0" y="0" width="20" height="1" style="fill:currentColor;fill-opacity:0.14"/>',
                             f'<rect id="vertical-line" class="{T}" x="40" y="0" width="1" height="20" style="fill:currentColor;fill-opacity:0.14"/>'], 60, 30),
    "widgets/busywidget.svg": svg([spinner("busywidget", 0, 0, 64), spinner("22-22-busywidget", 80, 0, 22), spinner("16-16-busywidget", 110, 0, 16),
        piece("stopped", '<rect x="140" y="0" width="22" height="22" style="fill:#000;fill-opacity:0"/>'),
        '<rect id="hint-rotation-angle" x="170" y="0" width="6" height="6" style="fill:none"/>'], 200, 70),
    "widgets/actionbutton.svg": svg([dot(f"{pre}{st}", r, cls, op, 40 * i, 40 * j, s, ring) for j, (pre, s) in enumerate((("", 32), ("24-24-", 24), ("22-22-", 22), ("16-16-", 16)))
        for i, (st, r, cls, op, ring) in enumerate((("normal", s / 2, H, 0.22, 0), ("hover", s / 2, H, 0.14, 0), ("pressed", s / 2, H, 0.42, 0), ("focus", s / 2, H, 1, 2)))], 200, 180),
    "widgets/translucentbackground.svg": svg(frame(24, 16, opacity=0.72, shadow=20, shadow_alpha=0.25)),
})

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
enabled=true
"""

# Pixel desktop: the status bar is a light tint, so the wallpaper shows through like in the video
# (Plasma uses widgets/ or translucent/ for it). material-shell pins the status bar to "translucent", so it
# stays see-through even over a maximized window, and the dock to "opaque" (solid/: the dark pill).
SEE_THROUGH = {"widgets/panel-background.svg": svg(frame(16, 3, opacity=0.35, shadow=0, shadow_alpha=0)
                                                   + frame(16, 3, opacity=0.35, prefix="thick-"))}

for rel, text in FILES.items():
    # same graphics for the normal, translucent (blur) and opaque (no compositing) lookups
    for variant in ("", "translucent/", "opaque/", "solid/"):
        path = os.path.join(OUT, variant + rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write(SEE_THROUGH[rel] if rel in SEE_THROUGH and variant in ("", "translucent/") else text)
with open(os.path.join(OUT, "metadata.json"), "w", encoding="utf-8", newline="\n") as f:
    json.dump(METADATA, f, indent=2)
    f.write("\n")
with open(os.path.join(OUT, "plasmarc"), "w", encoding="utf-8", newline="\n") as f:
    f.write(PLASMARC)
print("Plasma theme written to", OUT)
