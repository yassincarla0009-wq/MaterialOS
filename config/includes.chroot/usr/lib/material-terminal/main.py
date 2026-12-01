#!/usr/bin/python3
"""Material Terminal — the Material You 3 terminal of Material OS (GTK 4 + VTE).

  material-terminal [--workdir DIR] [--hold] [--tweaks] [-e COMMAND ARGS...]

Everything in the Tweaks panel is saved in ~/.config/material-os/terminal.json and applies at once, in
every open window; editing that file by hand works too. Colors follow the wallpaper
(~/.config/material-os/colors.json) unless another color style is picked.
"""
import json
import os
import shlex
import sys

# Old GPUs (and VMs) do badly with GTK's default Vulkan renderer. GTK falls back by itself if GL is missing.
os.environ.setdefault("GSK_RENDERER", "ngl")

import gi  # noqa: E402

gi.require_version("Gtk", "4.0")
gi.require_version("Gdk", "4.0")
gi.require_version("Vte", "3.91")
from gi.repository import Gdk, Gio, GLib, Gtk, Pango, Vte  # noqa: E402

CONF = os.path.expanduser("~/.config/material-os")
SETTINGS, COLORS = os.path.join(CONF, "terminal.json"), os.path.join(CONF, "colors.json")
HOME = os.path.expanduser("~")

DEFAULTS = {"style": "wallpaper", "font": "JetBrains Mono", "size": 12, "line": 1.1, "letter": 1.0, "opacity": 1.0, "padding": 16,
            "corner": 20, "cursor": "ibeam", "blink": True, "bold_bright": False, "scrollbar": True,
            "lines": 10000, "bell": False, "copy_select": False, "close_warn": True, "columns": 96, "rows": 28}
LIMITS = {"size": (6, 32), "line": (1.0, 2.0), "letter": (1.0, 1.6), "opacity": (0.3, 1.0), "padding": (0, 48), "corner": (0, 32),
          "lines": (100, 200000), "columns": (40, 240), "rows": (10, 80)}
CURSORS = {"block": Vte.CursorShape.BLOCK, "ibeam": Vte.CursorShape.IBEAM, "underline": Vte.CursorShape.UNDERLINE}

FALLBACK = {"primary": "#D0BCFF", "onPrimary": "#381E72", "primaryContainer": "#4F378B", "onPrimaryContainer": "#EADDFF",
            "secondaryContainer": "#4A4458", "onSecondaryContainer": "#E8DEF8", "tertiary": "#EFB8C8", "error": "#F2B8B5",
            "onError": "#601410", "surface": "#141218", "surfaceContainer": "#211F26", "surfaceContainerHigh": "#2B2930",
            "surfaceContainerHighest": "#36343B", "onSurface": "#E6E0E9", "onSurfaceVariant": "#CAC4D0", "outline": "#938F99",
            "outlineVariant": "#49454F"}
# name, background, text, accent, then the 8 basic colors
STYLES = {
    "midnight": ("Midnight", "#0B1020", "#DDE4FF", "#A9C7FF", ["#1B2340", "#FF8A8A", "#8CE0A8", "#FFD580", "#8FB4FF", "#D3A6FF", "#7FDCE6", "#DDE4FF"]),
    "forest": ("Forest", "#0F1511", "#DEE5DB", "#9CD49F", ["#253028", "#FFB4AB", "#9CD49F", "#DDC56E", "#9CCBFB", "#DDBCE0", "#84D5C4", "#DEE5DB"]),
    "ember": ("Ember", "#1A110E", "#F1DFD8", "#FFB598", ["#3B2B25", "#FFB4AB", "#B5CE8D", "#F2C06B", "#A9C7FF", "#F0B4D2", "#8AD3CC", "#F1DFD8"]),
    "paper": ("Paper", "#FFF8F1", "#201B13", "#805610", ["#E9DFD2", "#B3261E", "#2E6B34", "#7A5900", "#2C5EA8", "#7A4A8C", "#00696B", "#201B13"]),
    "black": ("Pure black", "#000000", "#E6E6E6", "#D0BCFF", ["#262626", "#FF6E6E", "#7EE787", "#F2CC60", "#79C0FF", "#D2A8FF", "#76E3EA", "#E6E6E6"]),
}


def rgba(h, a=1.0):
    c = Gdk.RGBA()
    c.parse(h)
    c.alpha = a
    return c


def mix(a, b, t):
    x, y = (tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for h in (a, b))
    return "#%02X%02X%02X" % tuple(round(p + (q - p) * t) for p, q in zip(x, y))


def css_rgba(h, a):
    return "rgba(%d,%d,%d,%.3f)" % (*(int(h[i:i + 2], 16) for i in (1, 3, 5)), a)


class Config:
    """Settings + palette, reloaded when either file changes."""

    def __init__(self, changed):
        self.changed = changed
        os.makedirs(CONF, exist_ok=True)
        self.load()
        self.monitor = Gio.File.new_for_path(CONF).monitor_directory(Gio.FileMonitorFlags.WATCH_MOVES, None)
        self.monitor.connect("changed", self.on_file)
        self.pending = 0
        self.save_pending = 0

    def on_file(self, _m, f, other, _event):
        names = {os.path.basename(x.get_path()) for x in (f, other) if x}
        if names & {"terminal.json", "colors.json"} and not self.pending:
            self.pending = GLib.timeout_add(80, self.reload)

    def reload(self):
        self.pending = 0
        if not self.save_pending:              # our own unsaved change wins over what's on disk
            self.load()
            self.changed()
        return False

    def load(self):
        s = dict(DEFAULTS)
        try:
            with open(SETTINGS) as f:
                for k, v in json.load(f).items():
                    if k in s and (type(v) is type(s[k]) or (isinstance(s[k], (int, float)) and not isinstance(s[k], bool)
                                                             and isinstance(v, (int, float)) and not isinstance(v, bool))):
                        s[k] = type(s[k])(v)
        except (OSError, ValueError, AttributeError):
            pass
        for k, (lo, hi) in LIMITS.items():
            s[k] = min(hi, max(lo, s[k]))
        if s["style"] != "wallpaper" and s["style"] not in STYLES:
            s["style"] = "wallpaper"
        if s["cursor"] not in CURSORS:
            s["cursor"] = DEFAULTS["cursor"]
        self.s = s

        pal, self.dark = dict(FALLBACK), True
        try:
            with open(COLORS) as f:
                j = json.load(f)
            self.dark = j.get("mode") != "light"
            pal.update({k: v for k, v in j["dark" if self.dark else "light"].items() if isinstance(v, str) and len(v) == 7})
        except (OSError, ValueError, KeyError, AttributeError):
            pass
        if s["style"] == "wallpaper":
            self.bg, self.fg, self.accent = pal["surface"], pal["onSurface"], pal["primary"]
            d = self.dark
            base = [pal["surfaceContainerHighest"], pal["error"], "#8FD88F" if d else "#2E7D32", "#E8C36A" if d else "#8D6E00",
                    pal["primary"], pal["tertiary"], "#7FD1C7" if d else "#00796B", pal["onSurfaceVariant"]]
        else:
            _n, self.bg, self.fg, self.accent, base = STYLES[s["style"]]
            self.dark = sum(int(self.bg[i:i + 2], 16) for i in (1, 3, 5)) < 384
            m = lambda t: mix(self.bg, self.fg, t)                                  # noqa: E731
            pal.update(surface=self.bg, onSurface=self.fg, primary=self.accent, onPrimary=self.bg, onSurfaceVariant=m(0.78),
                       outline=m(0.5), outlineVariant=m(0.22), surfaceContainer=m(0.06), surfaceContainerHigh=m(0.10),
                       surfaceContainerHighest=m(0.15), secondaryContainer=mix(self.bg, self.accent, 0.28), onSecondaryContainer=self.fg,
                       primaryContainer=mix(self.bg, self.accent, 0.4), onPrimaryContainer=self.fg)
        toward = "#FFFFFF" if self.dark else "#000000"
        self.ansi = base + [pal["outline"]] + [mix(c, toward, 0.22) for c in base[1:]]
        self.p = pal

    def set(self, key, value):
        if self.s.get(key) == value:
            return
        self.s[key] = value
        self.write_soon()
        if key == "style":                     # recompute the palette without reading the disk first
            keep = dict(self.s)
            self.flush()
            self.load()
            self.s.update(keep)
        self.changed()

    def write_soon(self):
        if not self.save_pending:
            self.save_pending = GLib.timeout_add(250, self.flush)

    def flush(self):
        if self.save_pending:
            GLib.source_remove(self.save_pending)
            self.save_pending = 0
        try:
            with open(SETTINGS + ".tmp", "w") as f:
                json.dump(self.s, f, indent=2)
            os.replace(SETTINGS + ".tmp", SETTINGS)
        except OSError as e:
            print("material-terminal: settings not saved:", e, file=sys.stderr)
        return False

    def swatch_css(self):
        """The little previews in Tweaks: one class per color style."""
        pal = dict(FALLBACK)
        try:
            with open(COLORS) as f:
                j = json.load(f)
            pal.update(j["light" if j.get("mode") == "light" else "dark"])
        except (OSError, ValueError, KeyError, TypeError):
            pass
        looks = {"wallpaper": (pal["surface"], pal["onSurface"], pal["primary"])}
        looks.update({k: v[1:4] for k, v in STYLES.items()})
        return "\n".join(f"""window.mterm .art-{k} {{ background: {bg}; border-radius: 14px; border: 1px solid {css_rgba(fg, .25)}; min-width: 76px; min-height: 48px; }}
window.mterm .swatch .art-{k} label {{ color: {fg}; font-family: "JetBrains Mono", monospace; font-size: 15px; }}
window.mterm .swatch .art-{k} label.a {{ color: {accent}; }}""" for k, (bg, fg, accent) in looks.items())

    def css(self):
        p, s = self.p, self.s
        a = s["opacity"]
        return f"""
window.mterm {{ background: transparent; }}
window.mterm, window.mterm * {{ font-family: Roboto, sans-serif; }}
window.mterm.csd {{ border-radius: {s['corner']}px; box-shadow: 0 4px 22px rgba(0,0,0,.38); outline: none; border: none; }}
window.mterm.csd.maximized, window.mterm.csd.fullscreen, window.mterm.csd.tiled {{ border-radius: 0; box-shadow: none; }}
window.mterm .shell {{ background: {css_rgba(p['surface'], a)}; }}
window.mterm button, window.mterm entry {{ text-shadow: none; }}
window.mterm headerbar {{ background: {css_rgba(p['surfaceContainer'], a)}; color: {p['onSurface']}; border: none; box-shadow: none; min-height: 52px; padding: 0 8px; }}
window.mterm .round {{ min-width: 36px; min-height: 36px; padding: 0; border-radius: 18px; background: transparent; color: {p['onSurfaceVariant']};
  border: none; box-shadow: none; outline: none; transition: all 180ms cubic-bezier(.2,0,0,1); }}
window.mterm .round:hover {{ background: {p['surfaceContainerHighest']}; color: {p['onSurface']}; }}
window.mterm .round:active {{ border-radius: 10px; }}
window.mterm .round:checked {{ background: {p['secondaryContainer']}; color: {p['onSecondaryContainer']}; border-radius: 12px; }}
window.mterm .win {{ background: {p['surfaceContainerHighest']}; min-width: 28px; min-height: 28px; border-radius: 14px; }}
window.mterm .win.close:hover {{ background: {p['error']}; color: {p['onError']}; }}
window.mterm .tab {{ background: transparent; color: {p['onSurfaceVariant']}; border-radius: 18px; min-height: 36px; padding: 0 4px 0 14px;
  transition: all 220ms cubic-bezier(.05,.7,.1,1); }}
window.mterm .tab:hover {{ background: {p['surfaceContainerHighest']}; }}
window.mterm .tab.on {{ background: {p['secondaryContainer']}; color: {p['onSecondaryContainer']}; }}
window.mterm .tab label {{ font-size: 14px; font-weight: 500; }}
window.mterm .tab .x {{ min-width: 26px; min-height: 26px; padding: 0; border-radius: 13px; background: transparent; border: none; box-shadow: none; color: inherit; }}
window.mterm .tab .x:hover {{ background: alpha(currentColor, .14); }}
window.mterm .termbox {{ padding: {s['padding']}px; padding-top: {max(4, s['padding'] // 2)}px; }}
window.mterm vte-terminal {{ background: transparent; }}
window.mterm scrollbar {{ background: transparent; border: none; }}
window.mterm scrollbar slider {{ background: {css_rgba(p['onSurface'], .28)}; border-radius: 99px; min-width: 6px; min-height: 36px; border: none; }}
window.mterm scrollbar slider:hover {{ background: {p['primary']}; }}
window.mterm .sheet {{ background: {p['surfaceContainer']}; color: {p['onSurface']}; border-radius: 28px 0 0 28px; }}
window.mterm .sheet .h {{ font-size: 24px; padding: 20px 4px 4px 4px; }}
window.mterm .sheet .sec {{ color: {p['primary']}; font-size: 14px; font-weight: 500; padding: 16px 4px 2px 4px; }}
window.mterm .card {{ background: {p['surfaceContainerHigh']}; border-radius: 24px; padding: 14px 16px; }}
window.mterm .sub {{ color: {p['onSurfaceVariant']}; font-size: 13px; }}
window.mterm scale {{ padding: 8px 0; min-height: 26px; }}
window.mterm scale trough {{ background: {p['secondaryContainer']}; border-radius: 8px; min-height: 16px; border: none; box-shadow: none; outline: none; }}
window.mterm scale highlight {{ background: {p['primary']}; border-radius: 8px 3px 3px 8px; min-height: 16px; min-width: 8px; margin: 0; border: none; }}
window.mterm scale slider {{ background: {p['primary']}; min-width: 4px; min-height: 36px; margin: -10px 0; border-radius: 2px; border: none; box-shadow: none; outline: none; }}
window.mterm switch {{ background: {p['surfaceContainerHighest']}; border-radius: 16px; border: 2px solid {p['outline']}; min-width: 52px; min-height: 28px; outline: none; }}
window.mterm switch image {{ opacity: 0; }}
window.mterm switch slider {{ background: {p['outline']}; border-radius: 14px; min-width: 16px; min-height: 16px; margin: 6px; border: none; box-shadow: none;
  transition: all 220ms cubic-bezier(.05,.7,.1,1); }}
window.mterm switch:checked {{ background: {p['primary']}; border-color: {p['primary']}; }}
window.mterm switch:checked slider {{ background: {p['onPrimary']}; min-width: 24px; min-height: 24px; margin: 2px; }}
window.mterm .seg {{ border-radius: 0; background: transparent; color: {p['onSurface']}; border: 1px solid {p['outline']}; margin-left: -1px; min-height: 38px; box-shadow: none; outline: none; }}
window.mterm .seg.first {{ border-radius: 20px 0 0 20px; margin-left: 0; }}
window.mterm .seg.last {{ border-radius: 0 20px 20px 0; }}
window.mterm .seg:checked {{ background: {p['secondaryContainer']}; color: {p['onSecondaryContainer']}; }}
window.mterm .filled, window.mterm .tonal, window.mterm .textb {{ border: none; box-shadow: none; outline: none; border-radius: 22px; min-height: 40px; padding: 0 20px; font-weight: 500; }}
window.mterm .filled {{ background: {p['primary']}; color: {p['onPrimary']}; }}
window.mterm .tonal {{ background: {p['secondaryContainer']}; color: {p['onSecondaryContainer']}; }}
window.mterm .textb {{ background: transparent; color: {p['primary']}; }}
window.mterm .filled:hover, window.mterm .tonal:hover, window.mterm .textb:hover {{ box-shadow: inset 0 0 0 99px alpha(currentColor, .09); }}
window.mterm .swatch {{ border-radius: 20px; padding: 4px; min-width: 84px; background: transparent; border: none; box-shadow: none; outline: none; }}
window.mterm .swatch:checked {{ background: {p['secondaryContainer']}; }}
window.mterm .swatch label {{ font-size: 12px; color: {p['onSurface']}; }}
{self.swatch_css()}
window.mterm dropdown > button {{ background: {p['surfaceContainerHighest']}; color: {p['onSurface']}; border-radius: 20px; border: none; box-shadow: none; min-height: 40px; padding: 0 16px; }}
window.mterm popover > contents {{ background: {p['surfaceContainerHigh']}; color: {p['onSurface']}; border-radius: 20px; border: none; padding: 8px; box-shadow: 0 6px 20px rgba(0,0,0,.35); }}
window.mterm popover > arrow {{ background: transparent; border: none; }}
window.mterm popover listview {{ background: transparent; }}
window.mterm popover row, window.mterm popover .mi {{ background: transparent; border: none; box-shadow: none; border-radius: 16px; min-height: 40px; padding: 0 14px; color: {p['onSurface']}; font-weight: 400; }}
window.mterm popover row:hover, window.mterm popover .mi:hover {{ background: {p['surfaceContainerHighest']}; }}
window.mterm popover row:selected {{ background: {p['secondaryContainer']}; color: {p['onSecondaryContainer']}; }}
window.mterm entry {{ background: {p['surfaceContainerHighest']}; color: {p['onSurface']}; border-radius: 22px; border: none; box-shadow: none; outline: none; min-height: 42px; padding: 0 16px; caret-color: {p['primary']}; }}
window.mterm .find {{ background: {p['surfaceContainerHigh']}; border-radius: 30px; padding: 6px; margin: 12px; box-shadow: 0 3px 12px rgba(0,0,0,.3); }}
window.mterm .toast {{ background: {p['onSurface']}; color: {p['surface']}; border-radius: 10px; padding: 12px 18px; margin: 16px; }}
window.mterm .scrim {{ background: rgba(0,0,0,.45); }}
window.mterm .dialog {{ background: {p['surfaceContainerHigh']}; color: {p['onSurface']}; border-radius: 28px; padding: 24px; }}
window.mterm .dialog .t {{ font-size: 24px; }}
"""


def button(cls, icon=None, text=None, tip=None, cb=None, kind=Gtk.Button):
    b = kind()
    if icon:
        b.set_child(Gtk.Image.new_from_icon_name(icon))
    if text:
        b.set_child(Gtk.Label(label=text))
    for c in cls.split():
        b.add_css_class(c)
    if tip:
        b.set_tooltip_text(tip)
    if cb:
        b.connect("clicked", lambda *_: cb())
    b.set_valign(Gtk.Align.CENTER)
    b.set_focus_on_click(False)
    return b


class Page(Gtk.Overlay):
    """One terminal and its tab."""

    def __init__(self, win, argv, cwd, hold):
        super().__init__()
        self.win, self.hold, self.alive = win, hold, True
        t = self.term = Vte.Terminal()
        t.set_hexpand(True)
        t.set_vexpand(True)
        t.set_mouse_autohide(True)
        t.set_allow_hyperlink(True)
        t.set_clear_background(False)               # the window draws it, so opacity and corners work
        try:
            rx = Vte.Regex.new_for_match(r"https?://[^\s<>\"'`]+[^\s<>\"'`.,;:!?)\]}]", -1, 0x00000400)      # PCRE2_MULTILINE
            t.match_set_cursor_name(t.match_add_regex(rx, 0), "pointer")
        except GLib.Error:
            pass
        box = Gtk.Box()
        box.add_css_class("termbox")
        box.append(t)
        self.bar = Gtk.Scrollbar(orientation=Gtk.Orientation.VERTICAL, adjustment=t.get_vadjustment())
        box.append(self.bar)
        self.set_child(box)

        self.tab = Gtk.Box(spacing=2)
        self.tab.add_css_class("tab")
        self.label = Gtk.Label(label="Terminal", ellipsize=Pango.EllipsizeMode.END, max_width_chars=20, width_chars=6, xalign=0)
        self.tab.set_valign(Gtk.Align.CENTER)
        self.tab.append(self.label)
        self.tab.append(button("x", "window-close-symbolic", tip="Close tab (Ctrl+Shift+W)", cb=lambda: win.ask_close_page(self)))
        g = Gtk.GestureClick(button=0)
        g.connect("pressed", self.tab_pressed)
        self.tab.add_controller(g)

        t.connect("window-title-changed", lambda *_: self.retitle())
        t.connect("current-directory-uri-changed", lambda *_: self.retitle())
        t.connect("child-exited", self.exited)
        t.connect("bell", lambda *_: self.win.cfg.s["bell"] and self.win.get_surface() and self.win.get_surface().beep())
        t.connect("selection-changed", self.selected)
        g = Gtk.GestureClick(button=0)
        g.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)
        g.connect("pressed", self.pressed)
        t.add_controller(g)
        z = Gtk.EventControllerScroll(flags=Gtk.EventControllerScrollFlags.VERTICAL)
        z.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)
        z.connect("scroll", self.zoom)
        t.add_controller(z)

        shell = os.environ.get("SHELL") or Vte.get_user_shell() or "/bin/bash"
        env = [f"{k}={v}" for k, v in os.environ.items() if k not in ("GSK_RENDERER", "TERM")] + ["COLORTERM=truecolor", "TERM=xterm-256color"]
        self.command = argv
        t.spawn_async(Vte.PtyFlags.DEFAULT, cwd or HOME, argv or [shell], env, GLib.SpawnFlags.SEARCH_PATH, None, None, -1, None, self.spawned)
        self.apply()

    def spawned(self, _t, pid, err, *_):
        self.pid = pid
        if err is not None:
            self.alive = False
            self.hold = True
            self.term.feed(f"\r\n  Couldn't start it: {err.message}\r\n".encode())

    def exited(self, _t, status):
        self.alive = False
        if self.hold:
            self.term.feed(b"\r\n\x1b[2m  Finished. Press Ctrl+Shift+W to close this tab.\x1b[0m\r\n")
        else:
            GLib.idle_add(lambda: self.win.close_page(self) and False)

    def cwd(self):
        uri = self.term.get_current_directory_uri()
        path = GLib.filename_from_uri(uri)[0] if uri else None
        if not path and self.alive and getattr(self, "pid", 0):
            try:
                path = os.readlink(f"/proc/{self.pid}/cwd")
            except OSError:
                pass
        return path if path and os.path.isdir(path) else HOME

    def busy(self):
        """A program other than the shell is in the foreground."""
        if not self.alive or not self.term.get_pty():
            return False
        try:
            return os.tcgetpgrp(self.term.get_pty().get_fd()) != self.pid or bool(self.command)
        except OSError:
            return False

    def retitle(self):
        title = self.term.get_window_title() or os.path.basename(self.cwd()) or "Terminal"
        self.label.set_text(title)
        self.win.sync_title()

    def selected(self, t):
        if self.win.cfg.s["copy_select"] and t.get_has_selection():
            t.copy_clipboard_format(Vte.Format.TEXT)

    def tab_pressed(self, g, _n, _x, _y):
        if g.get_current_button() == 2:
            self.win.ask_close_page(self)
        else:
            self.win.show_page(self)

    def pressed(self, g, _n, x, y):
        b, state = g.get_current_button(), g.get_current_event_state()
        if b == 1 and state & Gdk.ModifierType.CONTROL_MASK:
            url = self.term.check_hyperlink_at(x, y) or self.term.check_match_at(x, y)[0]
            if url and url.split(":", 1)[0].lower() in ("http", "https", "mailto"):      # nothing that could run a program
                g.set_state(Gtk.EventSequenceState.CLAIMED)
                Gtk.UriLauncher.new(url).launch(self.win, None, None)
        elif b == 3:
            g.set_state(Gtk.EventSequenceState.CLAIMED)
            self.win.context_menu(self, x, y)

    def zoom(self, c, _dx, dy):
        if c.get_current_event_state() & Gdk.ModifierType.CONTROL_MASK:
            self.win.bump_size(-1 if dy > 0 else 1)
            return True
        return False

    def apply(self):
        c, t = self.win.cfg, self.term
        s = c.s
        f = Pango.FontDescription.from_string(f"{s['font']}, Noto Mono, monospace")
        f.set_size(int(s["size"] * Pango.SCALE))
        t.set_font(f)
        t.set_cell_height_scale(s["line"])
        t.set_cell_width_scale(s["letter"])
        t.set_colors(rgba(c.fg), rgba(c.bg, 0.0), [rgba(x) for x in c.ansi])
        t.set_color_cursor(rgba(c.accent))
        t.set_color_cursor_foreground(rgba(c.bg))
        t.set_color_highlight(rgba(mix(c.bg, c.accent, 0.38)))
        t.set_color_highlight_foreground(rgba(c.fg))
        t.set_cursor_shape(CURSORS[s["cursor"]])
        t.set_cursor_blink_mode(Vte.CursorBlinkMode.ON if s["blink"] else Vte.CursorBlinkMode.OFF)
        t.set_bold_is_bright(s["bold_bright"])
        t.set_scrollback_lines(int(s["lines"]))
        t.set_scroll_on_keystroke(True)
        t.set_scroll_on_output(False)
        t.set_audible_bell(False)
        self.bar.set_visible(s["scrollbar"])


class Window(Gtk.ApplicationWindow):
    def __init__(self, app, cfg):
        super().__init__(application=app, title="Material Terminal", icon_name="utilities-terminal")
        self.cfg, self.pages, self.current, self.sure = cfg, [], None, False
        self.add_css_class("mterm")

        bar = Gtk.HeaderBar(show_title_buttons=False)
        self.tabs = Gtk.Box(spacing=4)
        scroll = Gtk.ScrolledWindow(hscrollbar_policy=Gtk.PolicyType.EXTERNAL, vscrollbar_policy=Gtk.PolicyType.NEVER, propagate_natural_width=True)
        scroll.set_child(self.tabs)
        scroll.set_valign(Gtk.Align.CENTER)
        scroll.set_max_content_width(640)
        self.tab_scroll = scroll
        bar.pack_start(scroll)
        bar.pack_start(button("round", "list-add-symbolic", tip="New tab (Ctrl+Shift+T)", cb=self.new_tab))
        bar.set_title_widget(Gtk.Box())
        bar.pack_end(button("round win close", "window-close-symbolic", tip="Close", cb=self.close))
        bar.pack_end(button("round win", "window-maximize-symbolic", tip="Maximize", cb=lambda: self.unmaximize() if self.is_maximized() else self.maximize()))
        bar.pack_end(button("round win", "window-minimize-symbolic", tip="Minimize", cb=self.minimize))
        self.tweak_button = button("round", "emblem-system-symbolic", tip="Tweaks (Ctrl+,)", kind=Gtk.ToggleButton)
        self.tweak_button.connect("toggled", lambda b: self.show_tweaks(b.get_active()))
        bar.pack_end(self.tweak_button)
        bar.pack_end(button("round", "edit-find-symbolic", tip="Find (Ctrl+Shift+F)", cb=self.find))
        self.set_titlebar(bar)

        self.stack = Gtk.Stack(transition_type=Gtk.StackTransitionType.CROSSFADE, transition_duration=120, hexpand=True, vexpand=True)
        self.revealer = Gtk.Revealer(transition_type=Gtk.RevealerTransitionType.SLIDE_LEFT, transition_duration=260)
        row = Gtk.Box()
        row.add_css_class("shell")
        row.append(self.stack)
        row.append(self.revealer)
        self.over = Gtk.Overlay(child=row)
        self.set_child(self.over)
        self.tweaks = None
        self.dialog = None
        self.build_find()
        self.toast = Gtk.Revealer(transition_type=Gtk.RevealerTransitionType.SLIDE_UP, halign=Gtk.Align.CENTER, valign=Gtk.Align.END, can_target=False)
        self.toast_label = Gtk.Label()
        self.toast_label.add_css_class("toast")
        self.toast.set_child(self.toast_label)
        self.over.add_overlay(self.toast)

        keys = Gtk.EventControllerKey()
        keys.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)
        keys.connect("key-pressed", self.key)
        self.add_controller(keys)
        self.connect("close-request", self.on_close)

    # ---------------------------------------------------------------- tabs
    def open_page(self, argv=None, cwd=None, hold=False):
        page = Page(self, argv, cwd, hold)
        if not self.pages:
            page.term.set_size(int(self.cfg.s["columns"]), int(self.cfg.s["rows"]))
        self.pages.append(page)
        self.stack.add_child(page)
        self.tabs.append(page.tab)
        self.show_page(page)
        return page

    def new_tab(self):
        self.open_page(cwd=self.current.cwd() if self.current else None)

    def show_page(self, page):
        self.current = page
        self.stack.set_visible_child(page)
        for p in self.pages:
            (p.tab.add_css_class if p is page else p.tab.remove_css_class)("on")
        page.term.grab_focus()
        self.sync_title()
        GLib.timeout_add(60, self.scroll_to_tab)

    def scroll_to_tab(self):
        if self.current:
            ok, r = self.current.tab.compute_bounds(self.tabs)
            adj = self.tab_scroll.get_hadjustment()
            if ok and (r.get_x() < adj.get_value() or r.get_x() + r.get_width() > adj.get_value() + adj.get_page_size()):
                adj.set_value(r.get_x() - 8)
        return False

    def sync_title(self):
        if self.current:
            self.set_title(self.current.label.get_text())

    def close_page(self, page):
        if page not in self.pages:
            return
        i = self.pages.index(page)
        self.pages.remove(page)
        self.tabs.remove(page.tab)
        self.stack.remove(page)
        if not self.pages:
            self.sure = True
            self.close()
        elif self.current is page:
            self.show_page(self.pages[min(i, len(self.pages) - 1)])

    def ask_close_page(self, page):
        if self.cfg.s["close_warn"] and page.busy():
            self.ask("Close this tab?", "Something is still running in it and would be stopped.", "Close tab", lambda: self.close_page(page))
        else:
            self.close_page(page)

    def on_close(self, *_):
        n = sum(p.busy() for p in self.pages)
        if not self.sure and n and self.cfg.s["close_warn"]:
            self.ask("Close the terminal?", "Something is still running and would be stopped." if n == 1
                     else f"{n} tabs are still running something that would be stopped.", "Close", self.close_now)
            return True
        self.cfg.flush()
        return False

    def close_now(self):
        self.sure = True
        self.close()

    # ---------------------------------------------------------------- Material dialog, toast, menu
    def ask(self, title, text, yes, cb):
        if self.dialog:
            return
        scrim = Gtk.Box(hexpand=True, vexpand=True)
        scrim.add_css_class("scrim")
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=16, halign=Gtk.Align.CENTER, valign=Gtk.Align.CENTER, hexpand=True)
        box.add_css_class("dialog")
        t = Gtk.Label(label=title, xalign=0)
        t.add_css_class("t")
        box.append(t)
        box.append(Gtk.Label(label=text, xalign=0, wrap=True, max_width_chars=42))
        row = Gtk.Box(spacing=8, halign=Gtk.Align.END)

        def done(go):
            self.over.remove_overlay(scrim)
            self.dialog = None
            if go:
                cb()
            elif self.current:
                self.current.term.grab_focus()
        row.append(button("textb", text="Cancel", cb=lambda: done(False)))
        go = button("filled", text=yes, cb=lambda: done(True))
        row.append(go)
        box.append(row)
        scrim.append(box)
        self.dialog = done
        self.over.add_overlay(scrim)
        go.grab_focus()

    def say(self, text):
        self.toast_label.set_text(text)
        self.toast.set_reveal_child(True)
        GLib.timeout_add(1600, lambda: self.toast.set_reveal_child(False) or False)

    def context_menu(self, page, x, y):
        pop = Gtk.Popover(has_arrow=False, halign=Gtk.Align.START)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)

        def item(text, cb, on=True):
            b = button("mi", cb=lambda: (pop.popdown(), cb()))
            b.set_child(Gtk.Label(label=text, xalign=0))
            b.set_sensitive(bool(on))
            b.set_size_request(220, -1)
            box.append(b)
        link = page.term.check_hyperlink_at(x, y) or page.term.check_match_at(x, y)[0]
        if link and link.split(":", 1)[0].lower() in ("http", "https", "mailto"):
            item("Open link", lambda: Gtk.UriLauncher.new(link).launch(self, None, None))
            item("Copy link", lambda: self.get_clipboard().set(link))
        item("Copy", self.copy, page.term.get_has_selection())
        item("Paste", self.paste)
        item("Select all", page.term.select_all)
        item("Find", self.find)
        item("New tab", self.new_tab)
        item("Clear", lambda: page.term.reset(True, True))
        item("Tweaks", lambda: self.tweak_button.set_active(True))
        pop.set_child(box)
        pop.set_parent(page.term)
        r = Gdk.Rectangle()
        r.x, r.y, r.width, r.height = int(x), int(y), 1, 1
        pop.set_pointing_to(r)
        pop.connect("closed", lambda p: GLib.idle_add(lambda: p.unparent() or False))
        pop.popup()

    def copy(self):
        if self.current and self.current.term.get_has_selection():
            self.current.term.copy_clipboard_format(Vte.Format.TEXT)
            self.say("Copied")

    def paste(self):
        def got(clip, res):
            try:
                text = clip.read_text_finish(res)
            except GLib.Error:
                return
            page = self.current
            if not text or not page:
                return
            # several lines pasted into a shell that doesn't bracket pastes would run at once; VTE brackets when it can
            page.term.paste_text(text)
        self.get_clipboard().read_text_async(None, got)

    # ---------------------------------------------------------------- find
    def build_find(self):
        self.find_bar = Gtk.Revealer(transition_type=Gtk.RevealerTransitionType.SLIDE_DOWN, halign=Gtk.Align.END, valign=Gtk.Align.START, visible=False)
        box = Gtk.Box(spacing=4)
        box.add_css_class("find")
        self.find_entry = Gtk.Entry(placeholder_text="Find in terminal", width_chars=24)
        self.find_entry.connect("changed", lambda *_: self.find_set())
        self.find_entry.connect("activate", lambda *_: self.find_go(False))
        box.append(self.find_entry)
        box.append(button("round", "go-up-symbolic", tip="Previous", cb=lambda: self.find_go(False)))
        box.append(button("round", "go-down-symbolic", tip="Next", cb=lambda: self.find_go(True)))
        box.append(button("round", "window-close-symbolic", tip="Close (Esc)", cb=self.find_close))
        self.find_bar.set_child(box)
        self.over.add_overlay(self.find_bar)

    def find(self):
        self.find_bar.set_visible(True)
        self.find_bar.set_reveal_child(True)
        self.find_entry.grab_focus()

    def find_set(self):
        if not self.current:
            return
        text, t = self.find_entry.get_text(), self.current.term
        try:
            t.search_set_regex(Vte.Regex.new_for_search(GLib.Regex.escape_string(text, -1), -1, 0x00000408) if text else None, 0)   # MULTILINE|CASELESS
            t.search_set_wrap_around(True)
        except GLib.Error:
            pass

    def find_go(self, down):
        self.find_set()
        t = self.current.term
        if self.find_entry.get_text() and not (t.search_find_next() if down else t.search_find_previous()):
            self.say("Not found")

    def find_close(self):
        self.find_bar.set_reveal_child(False)
        self.find_bar.set_visible(False)
        if self.current:
            self.current.term.search_set_regex(None, 0)
            self.current.term.grab_focus()

    # ---------------------------------------------------------------- keys
    def key(self, _c, val, _code, state):
        ctrl, shift, alt = (bool(state & m) for m in (Gdk.ModifierType.CONTROL_MASK, Gdk.ModifierType.SHIFT_MASK, Gdk.ModifierType.ALT_MASK))
        k = Gdk.keyval_name(Gdk.keyval_to_lower(val)) or ""
        if self.dialog:
            if k == "Escape":
                self.dialog(False)
                return True
            return k not in ("Tab", "ISO_Left_Tab", "Return", "KP_Enter", "space", "Left", "Right")
        if k == "Escape" and self.find_bar.get_reveal_child():
            self.find_close()
            return True
        if k == "F11":
            self.unfullscreen() if self.is_fullscreen() else self.fullscreen()
            return True
        if ctrl and shift and not alt:
            act = {"t": self.new_tab, "w": lambda: self.current and self.ask_close_page(self.current), "c": self.copy, "v": self.paste,
                   "f": self.find, "n": lambda: self.get_application().new_window(cwd=self.current and self.current.cwd()),
                   "q": self.close, "a": lambda: self.current.term.select_all(),
                   "plus": lambda: self.bump_size(1)}.get(k)
            if act:
                act()
                return True
        if ctrl and not alt and k in ("plus", "equal", "kp_add", "KP_Add"):
            self.bump_size(1)
            return True
        if ctrl and not shift and not alt:
            if k in ("minus", "KP_Subtract"):
                self.bump_size(-1)
                return True
            if k in ("0", "KP_0"):
                self.cfg.set("size", DEFAULTS["size"])
                return True
            if k == "comma":
                self.tweak_button.set_active(not self.tweak_button.get_active())
                return True
        if ctrl and k in ("Page_Up", "Page_Down") and not alt and not shift and len(self.pages) > 1:
            i = self.pages.index(self.current) + (1 if k == "Page_Down" else -1)
            self.show_page(self.pages[i % len(self.pages)])
            return True
        if alt and not ctrl and not shift and k in "123456789" and len(k) == 1 and len(self.pages) >= int(k) and len(self.pages) > 1:
            self.show_page(self.pages[int(k) - 1])
            return True
        return False

    def bump_size(self, d):
        lo, hi = LIMITS["size"]
        self.cfg.set("size", min(hi, max(lo, self.cfg.s["size"] + d)))
        self.say(f"{self.cfg.s['size']} pt")

    # ---------------------------------------------------------------- tweaks
    def show_tweaks(self, on):
        if on and not self.tweaks:
            self.tweaks = Tweaks(self)
            self.revealer.set_child(self.tweaks)
        self.revealer.set_reveal_child(on)
        if not on and self.current:
            self.current.term.grab_focus()

    def apply(self):
        for p in self.pages:
            p.apply()
        if self.tweaks:
            self.tweaks.refresh()


class Tweaks(Gtk.ScrolledWindow):
    """The settings sheet. Every control writes one setting; refresh() shows what is set now."""

    def __init__(self, win):
        super().__init__(hscrollbar_policy=Gtk.PolicyType.NEVER, width_request=372, overlay_scrolling=True)
        self.cfg, self.loading, self.updaters = win.cfg, True, []
        self.add_css_class("sheet")
        b = self.box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8, margin_start=16, margin_end=16, margin_bottom=20)
        self.set_child(b)
        h = Gtk.Label(label="Tweaks", xalign=0)
        h.add_css_class("h")
        b.append(h)

        self.section("Colors")
        self.swatches()
        self.slider("opacity", "Background", lambda v: f"{round(v * 100)}%", 0.01)
        self.section("Text")
        self.fonts()
        self.slider("size", "Size", lambda v: f"{round(v)} pt", 1)
        self.slider("line", "Line height", lambda v: f"{v:.2f}×", 0.05)
        self.slider("letter", "Letter spacing", lambda v: f"{v:.2f}×", 0.05)
        self.switch("bold_bright", "Bright bold text", "Bold text uses the brighter colors")
        self.section("Cursor")
        self.segments("cursor", [("block", "Block"), ("ibeam", "Bar"), ("underline", "Line")])
        self.switch("blink", "Blinking cursor")
        self.section("Window")
        self.slider("padding", "Space around the text", lambda v: f"{round(v)} px", 1)
        self.slider("corner", "Corner roundness", lambda v: f"{round(v)} px", 1)
        self.slider("columns", "Width of new windows", lambda v: f"{round(v)} letters", 1)
        self.slider("rows", "Height of new windows", lambda v: f"{round(v)} lines", 1)
        self.switch("scrollbar", "Scrollbar")
        self.section("Behavior")
        self.slider("lines", "Scrollback", lambda v: f"{round(v):,} lines", 100, steps=[1000, 5000, 10000, 50000, 100000, 200000])
        self.switch("copy_select", "Copy on select")
        self.switch("bell", "Bell sound")
        self.switch("close_warn", "Ask before closing", "When something is still running")
        r = button("tonal", text="Reset everything", cb=lambda: win.ask("Reset all tweaks?", "Every terminal setting goes back to how it came.", "Reset", self.reset))
        r.set_margin_top(12)
        b.append(r)
        self.refresh()

    def reset(self):
        self.cfg.s = dict(DEFAULTS)
        self.cfg.flush()
        self.cfg.load()
        self.cfg.changed()

    def refresh(self):
        self.loading = True
        for u in self.updaters:
            u()
        self.loading = False

    def put(self, key, value):
        if not self.loading:
            self.cfg.set(key, value)

    def section(self, text):
        w = Gtk.Label(label=text, xalign=0)
        w.add_css_class("sec")
        self.box.append(w)

    def card(self, *children, orientation=Gtk.Orientation.VERTICAL):
        c = Gtk.Box(orientation=orientation, spacing=8)
        c.add_css_class("card")
        for x in children:
            c.append(x)
        self.box.append(c)

    def slider(self, key, title, fmt, step, steps=None):
        head = Gtk.Box()
        head.append(Gtk.Label(label=title, xalign=0, hexpand=True))
        val = Gtk.Label()
        val.add_css_class("sub")
        head.append(val)
        lo, hi = LIMITS[key] if not steps else (0, len(steps) - 1)
        sc = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, lo, hi, 1 if steps else step)
        sc.set_draw_value(False)
        whole = isinstance(DEFAULTS[key], int)
        wheel = Gtk.EventControllerScroll(flags=Gtk.EventControllerScrollFlags.VERTICAL)      # scroll the sheet, not the slider
        wheel.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)
        wheel.connect("scroll", lambda _c, _x, dy: self.get_vadjustment().set_value(self.get_vadjustment().get_value() + dy * 60) or True)
        sc.add_controller(wheel)

        def moved(s):
            v = steps[round(s.get_value())] if steps else round(s.get_value()) if whole else round(round(s.get_value() / step) * step, 3)
            val.set_text(fmt(v))
            self.put(key, v)
        sc.connect("value-changed", moved)

        def update():
            v = self.cfg.s[key]
            sc.set_value(min(range(len(steps)), key=lambda i: abs(steps[i] - v)) if steps else v)
            val.set_text(fmt(v))
        self.updaters.append(update)
        self.card(head, sc)

    def switch(self, key, title, sub=None):
        text = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, hexpand=True, valign=Gtk.Align.CENTER)
        text.append(Gtk.Label(label=title, xalign=0))
        if sub:
            w = Gtk.Label(label=sub, xalign=0, wrap=True)
            w.add_css_class("sub")
            text.append(w)
        sw = Gtk.Switch(valign=Gtk.Align.CENTER)
        sw.connect("notify::active", lambda s, _p: self.put(key, s.get_active()))
        self.updaters.append(lambda: sw.set_active(self.cfg.s[key]))
        self.card(text, sw, orientation=Gtk.Orientation.HORIZONTAL)

    def segments(self, key, options):
        row, first, made = Gtk.Box(homogeneous=True), None, {}
        for i, (v, text) in enumerate(options):
            b = button("seg" + (" first" if i == 0 else "") + (" last" if i == len(options) - 1 else ""), text=text, kind=Gtk.ToggleButton)
            b.set_hexpand(True)
            if first:
                b.set_group(first)
            first = first or b
            b.connect("toggled", lambda x, v=v: x.get_active() and self.put(key, v))
            row.append(b)
            made[v] = b
        self.updaters.append(lambda: made[self.cfg.s[key]].set_active(True))
        self.card(row)

    def fonts(self):
        names = sorted({f.get_name() for f in self.get_pango_context().list_families() if f.is_monospace() and "Emoji" not in f.get_name()
                        and "SignWriting" not in f.get_name()}, key=str.lower) or ["monospace"]
        d = Gtk.DropDown.new_from_strings(names)
        d.connect("notify::selected", lambda x, _p: x.get_selected() < len(names) and self.put("font", names[x.get_selected()]))
        self.updaters.append(lambda: self.cfg.s["font"] in names and d.set_selected(names.index(self.cfg.s["font"])))
        self.card(Gtk.Label(label="Font", xalign=0), d)

    def swatches(self):
        flow = Gtk.FlowBox(selection_mode=Gtk.SelectionMode.NONE, max_children_per_line=3, min_children_per_line=3, homogeneous=True, row_spacing=4, column_spacing=4)
        made, first = {}, None
        for key, name in [("wallpaper", "Wallpaper")] + [(k, v[0]) for k, v in STYLES.items()]:
            b = Gtk.ToggleButton()
            b.add_css_class("swatch")
            b.set_focus_on_click(False)
            if first:
                b.set_group(first)
            first = first or b
            col = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
            art = Gtk.Box(spacing=6)
            art.add_css_class("art-" + key)
            prompt = Gtk.Label(label="~>", margin_start=12)
            prompt.add_css_class("a")
            art.append(prompt)
            art.append(Gtk.Label(label="ls"))
            col.append(art)
            col.append(Gtk.Label(label=name))
            b.set_child(col)
            b.connect("toggled", lambda x, k=key: x.get_active() and self.put("style", k))
            made[key] = b
            flow.append(b)

        def update():
            made[self.cfg.s["style"]].set_active(True)
        self.updaters.append(update)
        self.card(flow)


class App(Gtk.Application):
    def __init__(self):
        super().__init__(application_id="org.materialos.terminal", flags=Gio.ApplicationFlags.HANDLES_COMMAND_LINE)
        self.cfg = None

    def do_startup(self):
        Gtk.Application.do_startup(self)
        self.css = Gtk.CssProvider()
        Gtk.StyleContext.add_provider_for_display(Gdk.Display.get_default(), self.css, Gtk.STYLE_PROVIDER_PRIORITY_USER + 100)
        self.cfg = Config(self.restyle)
        self.restyle()

    def restyle(self):
        Gtk.Settings.get_default().set_property("gtk-application-prefer-dark-theme", self.cfg.dark if self.cfg else True)
        self.css.load_from_string(self.cfg.css())
        for w in self.get_windows():
            if isinstance(w, Window):
                w.apply()

    def new_window(self, argv=None, cwd=None, hold=False, tweaks=False):
        w = Window(self, self.cfg)
        w.open_page(argv, cwd, hold)
        w.present()
        if tweaks:
            w.tweak_button.set_active(True)

    def do_command_line(self, line):
        args, argv, cwd, hold, tweaks = line.get_arguments()[1:], None, None, False, False
        i = 0
        while i < len(args):
            a = args[i]
            if a in ("-e", "--"):
                argv = args[i + 1:] or None
                if argv and len(argv) == 1 and " " in argv[0] and not os.path.exists(argv[0]):
                    try:
                        argv = shlex.split(argv[0])          # -e "command with args"
                    except ValueError:
                        argv = ["/bin/sh", "-c", argv[0]]
                break
            if a in ("--workdir", "--working-directory") and i + 1 < len(args):
                i += 1
                cwd = args[i]
            elif a.startswith(("--workdir=", "--working-directory=")):
                cwd = a.split("=", 1)[1]
            elif a == "--hold":
                hold = True
            elif a == "--tweaks":
                tweaks = True
            i += 1
        cwd = cwd or line.get_cwd()
        if cwd and not os.path.isabs(cwd):
            cwd = os.path.join(line.get_cwd() or HOME, cwd)
        self.new_window(argv, cwd if cwd and os.path.isdir(cwd) else HOME, hold, tweaks)
        return 0


if __name__ == "__main__":
    sys.exit(App().run(sys.argv))
