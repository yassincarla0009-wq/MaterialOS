"""Material You for the parts of the desktop that aren't ours to redraw: window frames with curved
edges (a generated KWin/Aurorae theme), the terminal's colors, and the startup screen. Called by
material-colors with the palette it picked from the wallpaper.

Frames: the window is inset by BORDER inside a frame whose corners have RADIUS. A square window corner
stays inside the curve as long as RADIUS - BORDER <= RADIUS / sqrt(2); 16 and 5 fit (11 <= 11.3).
"""
import glob
import os
import shutil
import subprocess
import sys
import time

import material_kvantum

RADIUS, BORDER, PAD = 16, 5, 28
HOME = os.path.expanduser("~")
THEMES = os.path.join(HOME, ".local/share/aurorae/themes")
KONSOLE = os.path.join(HOME, ".local/share/konsole")
STATE = os.path.join(HOME, ".config/material-os")


def rgb(h):
    return ",".join(str(int(h[i:i + 2], 16)) for i in (1, 3, 5))


def write(path, text):
    """Write only when different; returns True if the file changed."""
    try:
        if open(path).read() == text:
            return False
    except OSError:
        pass
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(text)
    return True


# ------------------------------------------------------------------ window frames
def frame(prefix, fill, alpha, x0):
    c, r, e = PAD + RADIUS, RADIUS, 4
    far = c + e
    stops = "".join(f'<stop offset="{r / c + (1 - r / c) * t:.3f}" stop-color="#000" stop-opacity="{alpha * (1 - t) ** 2:.3f}"/>'
                    for t in (0, 0.25, 0.5, 0.75, 1))
    lin = "".join(f'<stop offset="{t}" stop-color="#000" stop-opacity="{alpha * (1 - t) ** 2:.3f}"/>' for t in (0, 0.25, 0.5, 0.75, 1))
    out, defs = [], []
    for name, cx, cy, x, y, arc in [
            ("topleft", c, c, 0, 0, f"M{c - r},{c} A{r},{r} 0 0 1 {c},{c - r} L{c},{c} Z"),
            ("topright", far, c, far, 0, f"M{far},{c - r} A{r},{r} 0 0 1 {far + r},{c} L{far},{c} Z"),
            ("bottomleft", c, far, 0, far, f"M{c - r},{far} L{c},{far} L{c},{far + r} A{r},{r} 0 0 1 {c - r},{far} Z"),
            ("bottomright", far, far, far, far, f"M{far},{far} L{far + r},{far} A{r},{r} 0 0 1 {far},{far + r} Z")]:
        g = f"{prefix}-g-{name}"
        defs.append(f'<radialGradient id="{g}" gradientUnits="userSpaceOnUse" cx="{cx}" cy="{cy}" r="{c}">{stops}</radialGradient>')
        out.append(f'<g id="{prefix}-{name}"><rect x="{x}" y="{y}" width="{c}" height="{c}" fill="url(#{g})"/><path d="{arc}" fill="{fill}"/></g>')
    for name, x, y, w, h, grad, sx, sy, sw, sh in [
            ("top", c, 0, e, c, (0, PAD, 0, 0), c, PAD, e, r), ("bottom", c, far, e, c, (0, far + r, 0, far + c), c, far, e, r),
            ("left", 0, c, c, e, (PAD, 0, 0, 0), PAD, c, r, e), ("right", far, c, c, e, (far + r, 0, far + c, 0), far, c, r, e)]:
        g = f"{prefix}-g-{name}"
        defs.append(f'<linearGradient id="{g}" gradientUnits="userSpaceOnUse" x1="{grad[0]}" y1="{grad[1]}" x2="{grad[2]}" y2="{grad[3]}">{lin}</linearGradient>')
        out.append(f'<g id="{prefix}-{name}"><rect x="{x}" y="{y}" width="{w}" height="{h}" fill="url(#{g})"/>'
                   f'<rect x="{sx}" y="{sy}" width="{sw}" height="{sh}" fill="{fill}"/></g>')
    out.append(f'<rect id="{prefix}-center" x="{c}" y="{c}" width="{e}" height="{e}" fill="{fill}"/>')
    return "<defs>" + "".join(defs) + "</defs>" + f'<g transform="translate({x0},0)">' + "".join(out) + "</g>"


def svg(body, w, h):
    return (f'<?xml version="1.0" encoding="UTF-8"?>\n<svg xmlns="http://www.w3.org/2000/svg" '
            f'width="{w}" height="{h}" viewBox="0 0 {w} {h}">{body}</svg>\n')


def button(glyph, p, danger=False):
    states = [("active", p["surfaceContainerHighest"], p["onSurface"]), ("inactive", p["surfaceContainerHigh"], p["outline"]),
              ("hover", p["error"] if danger else p["secondaryContainer"], p["onError"] if danger else p["onSecondaryContainer"]),
              ("pressed", p["errorContainer"] if danger else p["primaryContainer"], p["onErrorContainer"] if danger else p["onPrimaryContainer"]),
              ("deactivated", p["surfaceContainerHigh"], p["outlineVariant"])]
    body = ""
    for i, (state, bg, ink) in enumerate(states):
        body += (f'<g id="{state}-center" transform="translate({i * 40},0)"><rect width="28" height="28" fill="#000" fill-opacity="0"/>'
                 f'<circle cx="14" cy="14" r="12.5" fill="{bg}"/><path d="{glyph}" fill="none" stroke="{ink}" stroke-width="1.6" '
                 f'stroke-linecap="round" stroke-linejoin="round"/></g>')
    return svg(body, 200, 28)


def window_theme(p, name):
    size = 2 * (PAD + RADIUS) + 4
    d = os.path.join(THEMES, name)
    bar = p["surfaceContainer"]
    body = frame("decoration", bar, 0.34, 0) + frame("decoration-inactive", bar, 0.20, size + 10)
    body += f'<rect id="decoration-maximized-center" x="0" y="{size + 10}" width="8" height="8" fill="{bar}"/>'
    write(f"{d}/decoration.svg", svg(body, 2 * size + 10, size + 30))
    write(f"{d}/close.svg", button("M10,10 L18,18 M18,10 L10,18", p, danger=True))
    write(f"{d}/minimize.svg", button("M9.5,14 L18.5,14", p))
    write(f"{d}/maximize.svg", button("M11.5,9.5 H16.5 A2,2 0 0 1 18.5,11.5 V16.5 A2,2 0 0 1 16.5,18.5 H11.5 A2,2 0 0 1 9.5,16.5 V11.5 A2,2 0 0 1 11.5,9.5 Z", p))
    write(f"{d}/restore.svg", button("M11,11.5 H15.5 A1,1 0 0 1 16.5,12.5 V17 A1,1 0 0 1 15.5,18 H11 A1,1 0 0 1 10,17 V12.5 A1,1 0 0 1 11,11.5 Z M12.5,9.5 H17 A1.5,1.5 0 0 1 18.5,11 V15.5", p))
    write(f"{d}/{name}rc", f"""[General]
ActiveTextColor={rgb(p['onSurface'])},255
InactiveTextColor={rgb(p['outline'])},255
UseTextShadow=false
TitleAlignment=Center
TitleVerticalAlignment=Center
Animation=160
Shadow=true

[Layout]
BorderLeft={BORDER}
BorderRight={BORDER}
BorderBottom={BORDER}
TitleEdgeTop=7
TitleEdgeBottom=5
TitleEdgeLeft=12
TitleEdgeRight=10
TitleEdgeTopMaximized=4
TitleEdgeBottomMaximized=4
TitleEdgeLeftMaximized=10
TitleEdgeRightMaximized=8
TitleBorderLeft=8
TitleBorderRight=8
TitleHeight=28
ButtonWidth=28
ButtonHeight=28
ButtonSpacing=8
ButtonMarginTop=0
ExplicitButtonSpacer=8
PaddingTop={PAD}
PaddingBottom={PAD}
PaddingLeft={PAD}
PaddingRight={PAD}
""")
    write(f"{d}/metadata.desktop", f"[Desktop Entry]\nName={name}\nComment=Material You window frames\n"
          f"X-KDE-PluginInfo-Name={name}\nX-KDE-PluginInfo-License=GPL-3.0\nX-KDE-PluginInfo-EnabledByDefault=true\n")


def kread(file, group, key):
    try:
        return subprocess.run(["kreadconfig6", "--file", file, "--group", group, "--key", key],
                              text=True, capture_output=True, timeout=10).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ""


def kwrite(file, group, key, value):
    subprocess.run(["kwriteconfig6", "--file", file, "--group", group, "--key", key, value], capture_output=True, timeout=10)


def once(what):
    """True the first time: a choice the user makes afterwards is never overridden."""
    f = os.path.join(STATE, "applied-" + what)
    if os.path.exists(f):
        return False
    write(f, "")
    return True


def have(*paths):
    return any(os.path.exists(x) for x in paths)


def kvantum(p):
    """Qt dialogs, menus and file pickers. Only if the style is installed; otherwise Breeze stays."""
    if not have("/usr/lib/x86_64-linux-gnu/qt6/plugins/styles/libkvantum.so"):
        return
    d = os.path.join(HOME, ".config/Kvantum")
    svg_, conf = material_kvantum.theme(p)
    write(f"{d}/MaterialYou/MaterialYou.svg", svg_)
    write(f"{d}/MaterialYou/MaterialYou.kvconfig", conf)
    if once("style"):
        write(f"{d}/kvantum.kvconfig", "[General]\ntheme=MaterialYou\n")
        kwrite("kdeglobals", "KDE", "widgetStyle", "kvantum")


def terminal():
    """Material Terminal takes over Konsole's place in the taskbar."""
    if not have("/usr/lib/x86_64-linux-gnu/girepository-1.0/Vte-3.91.typelib"):
        return
    if not have(os.path.join(STATE, "applied-terminal-pin")):
        subprocess.Popen([sys.executable, os.path.realpath(__file__), "pin"], start_new_session=True,
                         stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


PIN = """panels().forEach(function (p) { p.widgets().forEach(function (w) {
  if (w.type !== "org.materialos.taskbar") return;
  w.currentConfigGroup = ["General"];
  var l = String(w.readConfig("launchers") || "");
  if (l.indexOf("org.kde.konsole.desktop") < 0) return;
  w.writeConfig("launchers", l.split(",").map(function (x) { return x.replace("org.kde.konsole.desktop", "org.materialos.terminal.desktop"); }));
  w.reloadConfig();
}); });"""


def pin():
    """Swap the pinned Konsole for Material Terminal, through Plasma itself (it owns that file while it runs)."""
    for _ in range(40):
        time.sleep(3)
        try:
            if subprocess.run(["busctl", "--user", "--auto-start=no", "call", "org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell", "evaluateScript", "s", PIN],
                              capture_output=True, timeout=20).returncode == 0:
                once("terminal-pin")
                return
        except (OSError, subprocess.SubprocessError):
            pass


def apply(s, mode):
    if not shutil.which("kwriteconfig6"):
        return
    p = s[mode]
    # KWin only reloads a theme whose name changes, so the name carries the color
    name = f"MaterialYou{mode.capitalize()}{s['seed'].lstrip('#')}"
    window_theme(p, name)
    current = kread("kwinrc", "org.kde.kdecoration2", "theme")
    want = "__aurorae__svg__" + name
    if once("windows") or current.startswith("__aurorae__svg__MaterialYou"):
        if current != want:
            for k, v in (("library", "org.kde.kwin.aurorae"), ("theme", want), ("BorderSizeAuto", "false"),
                         ("BorderSize", "Normal"), ("ButtonsOnLeft", ""), ("ButtonsOnRight", "IAX")):
                kwrite("kwinrc", "org.kde.kdecoration2", k, v)
            try:
                subprocess.run(["busctl", "--user", "call", "org.kde.KWin", "/KWin", "org.kde.KWin", "reconfigure"],
                               capture_output=True, timeout=15)
            except (OSError, subprocess.SubprocessError):
                pass
        for old in glob.glob(os.path.join(THEMES, "MaterialYou*")):
            if os.path.basename(old) != name:
                shutil.rmtree(old, ignore_errors=True)

    # terminal
    dark = mode == "dark"
    ansi = [p["surfaceContainerHighest"], p["error"], "#8FD88F" if dark else "#2E7D32", "#E8C36A" if dark else "#8D6E00",
            p["primary"], p["tertiary"], "#7FD1C7" if dark else "#00796B", p["onSurfaceVariant"]]
    cs = f"[General]\nDescription=Material You\nOpacity=1\nWallpaper=\n\n[Background]\nColor={rgb(p['surface'])}\n\n[BackgroundIntense]\nColor={rgb(p['surfaceContainer'])}\n\n" \
         f"[BackgroundFaint]\nColor={rgb(p['surface'])}\n\n[Foreground]\nColor={rgb(p['onSurface'])}\n\n[ForegroundIntense]\nColor={rgb(p['onSurface'])}\n\n[ForegroundFaint]\nColor={rgb(p['outline'])}\n"
    for i, col in enumerate(ansi):
        cs += f"\n[Color{i}]\nColor={rgb(col)}\n\n[Color{i}Intense]\nColor={rgb(p['onSurface'] if i == 7 else p['outline'] if i == 0 else col)}\n\n[Color{i}Faint]\nColor={rgb(col)}\n"
    write(f"{KONSOLE}/MaterialYou.colorscheme", cs)
    write(f"{KONSOLE}/Material.profile", "[Appearance]\nColorScheme=MaterialYou\n\n[General]\nName=Material\nParent=FALLBACK/\nTerminalMargin=14\nErrorBars=0\nErrorBackground=0\nAlternateBars=0\nSemanticHints=0\n"
          "\n[Scrolling]\nHighlightScrolledLines=false\nScrollBarPosition=2\n\n[Terminal Features]\nBlinkingCursorEnabled=true\n")
    if once("terminal"):
        kwrite("konsolerc", "Desktop Entry", "DefaultProfile", "Material.profile")
        kwrite("konsolerc", "KonsoleWindow", "ShowMenuBarByDefault", "false")
        kwrite("konsolerc", "MainWindow", "MenuBar", "Disabled")
        kwrite("konsolerc", "MainWindow", "ToolBarsMovable", "Disabled")

    kvantum(p)
    terminal()
    if once("splash"):
        kwrite("ksplashrc", "KSplash", "Theme", "org.materialos.desktop")


if __name__ == "__main__" and sys.argv[1:] == ["pin"]:
    pin()
