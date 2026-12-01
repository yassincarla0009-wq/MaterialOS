"""Generates a Material You 3 Kvantum theme (the look of Qt dialogs, menus, file pickers and KDE apps)
from a palette. Called by material_desktop with the colors picked from the wallpaper."""


def theme(p):
    """-> (svg, kvconfig)"""
    out, pos = [], [0]

    def mixed(a, b, t):
        x, y = (tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for h in (a, b))
        return "#%02X%02X%02X" % tuple(round(i + (j - i) * t) for i, j in zip(x, y))

    def nine(elem, fill, r, stroke=None, sw=0):
        """interior + 8 frame pieces; r is the frame size the config gives"""
        e, y = 8, pos[0]
        pos[0] += 2 * r + e + 4
        c, f = r, r + e
        out.append(f'<g transform="translate(0,{y})">')
        out.append(f'<rect id="{elem}" x="{c}" y="{c}" width="{e}" height="{e}" fill="{fill}"/>')
        for n, x, yy, w, h in (("top", c, 0, e, r), ("bottom", c, f, e, r), ("left", 0, c, r, e), ("right", f, c, r, e)):
            out.append(f'<g id="{elem}-{n}"><rect x="{x}" y="{yy}" width="{w}" height="{h}" fill="{fill}"/>')
            if stroke:
                bx, by, bw, bh = {"top": (x, 0, w, sw), "bottom": (x, f + r - sw, w, sw), "left": (0, yy, sw, h), "right": (f + r - sw, yy, sw, h)}[n]
                out.append(f'<rect x="{bx}" y="{by}" width="{bw}" height="{bh}" fill="{stroke}"/>')
            out.append("</g>")
        for n, cx, cy, sx, sy in (("topleft", c, c, -1, -1), ("topright", f, c, 1, -1), ("bottomleft", c, f, -1, 1), ("bottomright", f, f, 1, 1)):
            sweep = 1 if sx * sy > 0 else 0
            arc = lambda q: f"M{cx + sx * q},{cy} A{q},{q} 0 0 {sweep} {cx},{cy + sy * q} L{cx},{cy} Z"      # noqa: E731
            x0, y0 = min(cx, cx + sx * r), min(cy, cy + sy * r)
            out.append(f'<g id="{elem}-{n}"><rect x="{x0}" y="{y0}" width="{r}" height="{r}" fill="#000" fill-opacity="0"/>')
            if stroke:
                out.append(f'<path d="{arc(r)}" fill="{stroke}"/><path d="{arc(r - sw)}" fill="{fill}"/>')
            else:
                out.append(f'<path d="{arc(r)}" fill="{fill}"/>')
            out.append("</g>")
        out.append("</g>")

    def icon(elem, body, size=16):
        y = pos[0]
        pos[0] += size + 4
        out.append(f'<g id="{elem}" transform="translate(0,{y})"><rect width="{size}" height="{size}" fill="#000" fill-opacity="0"/>{body}</g>')

    def line(d, col, w=1.6):
        return f'<path d="{d}" fill="none" stroke="{col}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>'

    tx, sub, bg, hi = p["onSurface"], p["onSurfaceVariant"], p["surfaceContainer"], p["surfaceContainerHigh"]
    top, sec, onsec, pri, onpri = p["surfaceContainerHighest"], p["secondaryContainer"], p["onSecondaryContainer"], p["primary"], p["onPrimary"]
    out_, base, faint = p["outline"], p["surface"], p["outlineVariant"]

    nine("button-normal", sec, 14)
    nine("button-focused", mixed(sec, onsec, 0.10), 14)
    nine("button-pressed", mixed(sec, onsec, 0.18), 14)
    nine("button-toggled", pri, 14)
    nine("tbutton-normal", bg, 12)
    nine("tbutton-focused", top, 12)
    nine("tbutton-pressed", sec, 12)
    nine("tbutton-toggled", sec, 12)
    for el in ("lineedit", "combo", "spin"):
        nine(f"{el}-normal", top, 12)
        nine(f"{el}-focused", top, 12, pri, 2)
        nine(f"{el}-pressed", mixed(top, tx, 0.10), 12)
        nine(f"{el}-toggled", top, 12)
    nine("menu-normal", hi, 12)
    for st, col in (("focused", mixed(hi, tx, 0.10)), ("pressed", sec), ("toggled", sec)):
        nine(f"menuitem-{st}", col, 10)
        nine(f"menubaritem-{st}", col, 10)
    for st, col in (("focused", mixed(base, tx, 0.08)), ("pressed", sec), ("toggled", sec)):
        nine(f"itemview-{st}", col, 8)
    nine("tooltip-normal", p.get("inverseSurface", tx), 8)
    nine("group-normal", hi, 12)
    nine("common-normal", base, 12)
    nine("tab-normal", bg, 12)
    nine("tab-focused", top, 12)
    nine("tab-toggled", sec, 12)
    nine("tabframe-normal", bg, 12)
    nine("header-normal", bg, 4)
    nine("header-focused", top, 4)
    nine("header-pressed", sec, 4)
    nine("header-toggled", bg, 4)
    nine("slider-normal", sec, 3)
    nine("slider-toggled", pri, 3)
    nine("progress-normal", sec, 4)
    nine("progress-pattern-normal", pri, 4)
    nine("progress-pattern-disabled", out_, 4)
    nine("scrollbarslider-normal", mixed(bg, tx, 0.32), 4)
    nine("scrollbarslider-focused", mixed(bg, tx, 0.5), 4)
    nine("scrollbarslider-pressed", pri, 4)
    nine("toolbar-normal", bg, 2)
    nine("dock-normal", bg, 4)
    nine("titlebar-normal", bg, 4)
    nine("titlebar-focused", bg, 4)
    nine("focus-normal", "none", 4)
    for st, col in (("normal", sub), ("focused", tx), ("pressed", pri), ("toggled", pri), ("disabled", faint)):
        for n, d in (("up", "M4,10 L8,6 L12,10"), ("down", "M4,6 L8,10 L12,6"), ("left", "M10,4 L6,8 L10,12"), ("right", "M6,4 L10,8 L6,12"),
                     ("plus", "M6,4 L10,8 L6,12"), ("minus", "M4,6 L8,10 L12,6")):
            icon(f"arrow-{n}-{st}", line(d, col))
    for st, ring in (("normal", sub), ("focused", tx), ("pressed", pri), ("toggled", pri)):
        sq = f'<rect x="1.5" y="1.5" width="13" height="13" rx="3.5" fill="none" stroke="{ring}" stroke-width="1.8"/>'
        full = f'<rect x="0.8" y="0.8" width="14.4" height="14.4" rx="4" fill="{pri}"/>'
        icon(f"checkbox-{st}", sq)
        icon(f"checkbox-checked-{st}", full + line("M4.2,8.3 L6.9,11 L11.8,5.4", onpri, 1.9))
        icon(f"checkbox-tristate-{st}", full + line("M4.5,8 L11.5,8", onpri, 1.9))
        icon(f"radio-{st}", f'<circle cx="8" cy="8" r="6.4" fill="none" stroke="{ring}" stroke-width="1.8"/>')
        icon(f"radio-checked-{st}", f'<circle cx="8" cy="8" r="6.4" fill="none" stroke="{pri}" stroke-width="1.8"/><circle cx="8" cy="8" r="3.5" fill="{pri}"/>')
        icon(f"slidercursor-{st}", f'<circle cx="10" cy="10" r="{9 if st == "normal" else 10}" fill="{pri}"/>', 20)
        icon(f"tab-close-{st}", line("M5,5 L11,11 M11,5 L5,11", ring))
        for n, d in (("close", "M5,5 L11,11 M11,5 L5,11"), ("maximize", "M4.5,4.5 H11.5 V11.5 H4.5 Z"), ("minimize", "M4.5,8 H11.5"), ("restore", "M4.5,6.5 H9.5 V11.5 H4.5 Z")):
            icon(f"mdi-{n}-{st}", line(d, ring))
        icon(f"grip-{st}", "")
        icon(f"splitter-grip-{st}", "")
    icon("slidercursor-disabled", f'<circle cx="10" cy="10" r="9" fill="{out_}"/>', 20)
    icon("sizegrip-normal", "")
    icon("header-separator", f'<rect x="7" width="1" height="16" fill="{faint}"/>')
    icon("menuitem-separator", f'<rect y="7" width="16" height="1" fill="{faint}"/>')
    icon("button-default-indicator", "")
    icon("toolbar-handle", "")
    icon("toolbar-separator", f'<rect x="7" width="1" height="16" fill="{faint}"/>')
    icon("dial", f'<circle cx="8" cy="8" r="7" fill="{sec}"/>')
    icon("dial-handle", f'<circle cx="8" cy="8" r="7" fill="{pri}"/>')
    icon("dial-notches", "")

    svg = (f'<?xml version="1.0" encoding="UTF-8"?>\n<svg xmlns="http://www.w3.org/2000/svg" width="200" height="{pos[0]}" viewBox="0 0 200 {pos[0]}">\n'
           + "\n".join(out) + "\n</svg>\n")

    def sect(name, inherits="Base", **kw):
        lines = [f"[{name}]"] + ([f"inherits={inherits}"] if inherits else [])
        return "\n".join(lines + [f"{k.replace('__', '.')}={v}" for k, v in kw.items()]) + "\n"

    def fr(elem, n, tn=None, tf=None, tp=None, **kw):
        d = dict(frame="true", interior="true", frame__element=elem, interior__element=elem, frame__top=n, frame__bottom=n, frame__left=n, frame__right=n)
        if tn:
            d["text.normal.color"] = tn
        if tf:
            d["text.focus.color"] = tf
        if tp:
            d["text.press.color"] = d["text.toggle.color"] = tp
        d.update(kw)
        return d

    conf = f"""[%General]
author=Material OS project
comment=Material You 3, colors from the wallpaper
x11drag=menubar_and_primary_toolbar
alt_mnemonic=true
left_tabs=false
attach_active_tab=false
joined_inactive_tabs=false
tab_button_extra_margin=2
centered_tabs=false
composite=true
translucent_windows=false
blurring=false
popup_blurring=false
menu_shadow_depth=0
tooltip_shadow_depth=0
submenu_overlap=0
shadowless_popup=false
splitter_width=6
scroll_width=8
scroll_min_extent=40
scroll_arrows=false
transient_scrollbar=false
slider_width=6
slider_handle_width=20
slider_handle_length=20
check_size=18
progressbar_thickness=8
textless_progressbar=true
spread_progressbar=true
button_contents_shift=false
combo_as_lineedit=false
combo_menu=true
tree_branch_line=false
toolbutton_style=0
toolbar_icon_size=20
small_icon_size=16
large_icon_size=32
button_icon_size=18
layout_spacing=8
layout_margin=12
fill_rubberband=true
merge_menubar_with_toolbar=true
menubar_mouse_tracking=true
respect_DE=true
no_window_pattern=true
animate_states=true
no_inactiveness=true

[GeneralColors]
window.color={bg}
base.color={base}
alt.base.color={mixed(base, tx, 0.04)}
button.color={sec}
light.color={top}
mid.light.color={hi}
dark.color={mixed(base, '#000000', 0.4)}
mid.color={faint}
highlight.color={pri}
inactive.highlight.color={sec}
tooltip.base.color={p.get('inverseSurface', tx)}
text.color={tx}
window.text.color={tx}
button.text.color={onsec}
disabled.text.color={mixed(bg, tx, 0.38)}
tooltip.text.color={p.get('inverseOnSurface', bg)}
highlight.text.color={onpri}
link.color={pri}
link.visited.color={p['tertiary']}
progress.indicator.text.color={onpri}

[Hacks]
respect_darkness=false
no_selection_tint=true
transparent_ktitle_label=true
iconless_pushbutton=false
iconless_menu=false
middle_click_scroll=false

"""
    conf += "\n".join([
        sect("Base", None, **{"frame": "true", "interior": "true", "indicator.size": 12, "indicator.element": "arrow", "text.shadow": "false", "text.iconspacing": 8,
                              "text.normal.color": tx, "text.focus.color": tx, "text.press.color": tx, "text.toggle.color": tx,
                              "text.margin": "1", "text.margin.top": 2, "text.margin.bottom": 2, "text.margin.left": 4, "text.margin.right": 4}),
        sect("PanelButtonCommand", **fr("button", 14, onsec, onsec, onsec, **{"text.toggle.color": onpri, "text.margin.top": 0, "text.margin.bottom": 0, "min_height": "+0.4font", "min_width": "+0.6font"})),
        sect("PanelButtonTool", **fr("tbutton", 12, tx, tx, onsec, **{"text.margin.top": 0, "text.margin.bottom": 0, "text.margin.left": 0, "text.margin.right": 0})),
        sect("ToolbarButton", "PanelButtonTool"),
        sect("ToolbarComboBox", "ComboBox"),
        sect("ToolbarLineEdit", "LineEdit"),
        sect("ComboBox", **fr("combo", 12, tx, tx, tx, **{"indicator.element": "arrow", "text.margin.top": 1, "text.margin.bottom": 1})),
        sect("DropDownButton", **fr("combo", 12, frame="false", interior="false", **{"indicator.element": "arrow-down"})),
        sect("LineEdit", **fr("lineedit", 12, tx, tx, tx, **{"text.margin.top": 1, "text.margin.bottom": 1, "text.margin.left": 2, "text.margin.right": 2})),
        sect("IndicatorSpinBox", **fr("spin", 12, tx, tx, tx, **{"indicator.element": "arrow", "text.margin.left": 2, "text.margin.right": 2})),
        sect("IndicatorArrow", **{"indicator.element": "arrow", "indicator.size": 12}),
        sect("TreeExpander", frame="false", interior="false", **{"indicator.element": "arrow", "indicator.size": 14}),
        sect("RadioButton", frame="false", interior__element="radio", **{"text.margin.left": 6}),
        sect("CheckBox", frame="false", interior__element="checkbox", **{"text.margin.left": 6}),
        sect("Focus", frame="false", interior="false"),
        sect("GenericFrame", **fr("common", 12, interior="false", frame="false")),
        sect("Dock", frame="false", interior="true", interior__element="dock"),
        sect("DockTitle", frame="false", interior="true", interior__element="dock", **{"text.bold": "true", "text.margin.left": 8}),
        sect("Tab", **fr("tab", 12, sub, tx, onsec, **{"indicator.element": "tab", "text.margin.left": 4, "text.margin.right": 4, "text.margin.top": 0, "text.margin.bottom": 0})),
        sect("TabFrame", **fr("tabframe", 12)),
        sect("TabBarFrame", frame="false", interior="false"),
        sect("ToolboxTab", "PanelButtonTool"),
        sect("HeaderSection", **fr("header", 4, sub, tx, tx, **{"text.margin.left": 8})),
        sect("SizeGrip", **{"indicator.element": "sizegrip"}),
        sect("Toolbar", **fr("toolbar", 2, tx, tx, tx, **{"indicator.element": "toolbar", "indicator.size": 5, "text.margin": 0})),
        sect("Slider", **fr("slider", 3)),
        sect("SliderCursor", frame="false", interior="true", interior__element="slidercursor"),
        sect("Progressbar", **fr("progress", 4, tx, tx, tx, **{"text.margin": 0})),
        sect("ProgressbarContents", **fr("progress-pattern", 4)),
        sect("ItemView", **fr("itemview", 8, tx, tx, onsec, **{"text.margin.top": 1, "text.margin.bottom": 1, "text.margin.left": 4, "text.margin.right": 4, "min_height": "+0.6font"})),
        sect("Splitter", frame="false", interior="false", **{"indicator.element": "splitter-grip", "indicator.size": 0}),
        sect("Scrollbar", frame="false", interior="false", **{"indicator.size": 0}),
        sect("ScrollbarSlider", **fr("scrollbarslider", 4, **{"indicator.element": "grip", "indicator.size": 0})),
        sect("ScrollbarGroove", frame="false", interior="false"),
        sect("MenuItem", **fr("menuitem", 10, tx, tx, onsec, **{"indicator.element": "arrow", "min_height": "+0.8font", "text.margin.top": 0, "text.margin.bottom": 0, "text.margin.left": 2, "text.margin.right": 2})),
        sect("MenuBarItem", **fr("menubaritem", 10, tx, tx, onsec)),
        sect("MenuBar", frame="false", interior="true", interior__element="toolbar"),
        sect("TitleBar", frame="false", interior="true", interior__element="titlebar", **{"indicator.element": "mdi", "indicator.size": 14}),
        sect("Menu", **fr("menu", 12, tx, tx, tx, **{"text.margin": 0})),
        sect("GroupBox", **fr("group", 12, tx, tx, tx, **{"text.bold": "true", "text.margin": 0})),
        sect("ToolTip", **fr("tooltip", 8, p.get("inverseOnSurface", bg))),
        sect("StatusBar", frame="false", interior="false"),
        sect("Window", frame="false", interior="false"),
        sect("Dialog", frame="false", interior="false"),
    ])
    return svg, conf
