#!/usr/bin/env python3
"""Generates the "Material" icon theme and the "Material" cursors into config/includes.chroot/usr/share/icons.

  python3 tools/make-icons.py MaterialIcons-Regular.ttf material-design-icons.css

Glyphs: Google's Material Icons (Apache License 2.0), from Debian's fonts-material-design-icons-iconfont.
Icons carry KDE's ColorScheme classes, so they follow the Material You colors by themselves. Anything not
listed here falls back to Breeze.
"""
import math
import os
import re
import shutil
import struct
import sys

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ICONS = os.path.join(ROOT, "config/includes.chroot/usr/share/icons")

# glyph: the icon names it is used for. "*" = in the accent color (apps and folders, like Android's themed icons),
# "!" = in the error color. Every plain name also gets a -symbolic twin.
MAP = """
add: list-add add tab-new contact-new bookmark-new value-increase zoom-original-add document-new-from-template
remove: list-remove value-decrease bookmark-remove edit-remove
close: window-close dialog-close dialog-cancel tab-close application-exit-tab edit-delete-remove process-stop-small
check: checkmark dialog-ok dialog-ok-apply emblem-ok emblem-default-tick
done_all: edit-select-all
deselect: edit-select-none
check_circle: data-success emblem-success emblem-checked package-installed-updated
cancel: cancel dialog-cancel-circle
block: emblem-unavailable action-unavailable-symbolic edit-none
error: !data-error !dialog-error !emblem-error
warning: data-warning dialog-warning emblem-warning emblem-important messagebox_warning
info: data-information dialog-information documentinfo help-about emblem-information messagebox_info
help: help-contextual dialog-question help-hint
help_outline: help-contents help-browser system-help help
arrow_back: go-previous draw-arrow-back go-previous-view
arrow_forward: draw-arrow-forward go-next-view go-jump
arrow_upward: go-up go-top-arrow
arrow_downward: go-down-arrow
expand_more: go-down arrow-down expand collapse-all pan-down
expand_less: arrow-up collapse pan-up
chevron_left: arrow-left arrow-left-double pan-start
chevron_right: arrow-right go-next pan-end
first_page: go-first
last_page: go-last
vertical_align_top: go-top
vertical_align_bottom: go-bottom
home: go-home user-home
search: search edit-find system-search plasma-search nepomuk
zoom_in: zoom-in
zoom_out: zoom-out
fit_screen: zoom-fit-best zoom-original
refresh: view-refresh refresh reload restart
sync: folder-sync sync-synchronizing view-refresh-sync
undo: edit-undo
redo: edit-redo
content_cut: edit-cut
content_copy: edit-copy edit-copy-path
content_paste: edit-paste klipper
delete: edit-delete user-trash trash-empty
delete_forever: edit-delete-shred
delete_sweep: edit-clear-all edit-clear-history user-trash-full
backspace: edit-clear edit-clear-locationbar-rtl edit-clear-locationbar-ltr
edit: document-edit edit-entry edit-rename
drive_file_rename_outline: edit-rename-field
settings: configure settings-configure emblem-system preferences-other systemsettings-symbolic
tune: preferences-desktop-filter view-filter-options configure-toolbars adjustlevels
filter_list: view-filter edit-filter
sort: view-sort sort-name
north: view-sort-ascending
south: view-sort-descending
menu: application-menu open-menu handle-sort overflow-menu view-list-text
more_vert: view-more overflow-menu-right overflow-menu-left
more_horiz: view-more-horizontal
apps: applications-all view-app-grid start-here start-here-kde start-here-kde-plasma
grid_view: view-list-icons view-grid
view_list: view-list-details view-list-tree
view_column: view-file-columns view-column
view_agenda: view-group
visibility: password-show-on view-visible view-preview
visibility_off: password-show-off view-hidden
lock: system-lock-screen object-locked document-encrypt lock
lock_open: object-unlocked document-decrypt unlock
power_settings_new: system-shutdown power system-shutdown-update
restart_alt: system-reboot system-reboot-update
bedtime: system-suspend weather-clear-night
save: document-save
save_alt: download emblem-downloads folder-download-symbolic
save_as: document-save-as
downloading: install document-import
upload: upload-media document-export
logout: system-log-out application-exit
switch_account: system-switch-user
person: user-identity user-available preferences-system-users-symbolic
group: system-users
note_add: document-new
description: document-properties
folder_open: document-open document-open-folder folder-open
history: view-history document-open-recent player-time
restore: document-revert
send: document-send mail-sent
share: document-share emblem-shared
link: link insert-link edit-link
open_in_new: open-link window-duplicate document-open-remote
print: document-print printer
content_paste_search: klipper-search
push_pin: window-pin
keep_off: window-unpin
minimize: window-minimize
crop_square: window-maximize
filter_none: window-restore
open_in_full: view-fullscreen transform-scale
close_fullscreen: view-restore
open_with: transform-move
rotate_left: object-rotate-left
rotate_right: object-rotate-right
flip_to_front: window-keep-above
flip_to_back: window-keep-below
window: window
add_to_queue: window-new
dashboard: view-dashboard preferences-desktop-plasma
dashboard_customize: widget-alternatives
wallpaper: preferences-desktop-wallpaper show-background
desktop_windows: video-display preferences-desktop-display user-desktop desktop computer preferences-desktop-display-randr
laptop: computer-laptop
tv: video-television
smartphone: smartphone phone
tablet: tablet preferences-desktop-tablet
keyboard: input-keyboard input-keyboard-virtual input-keyboard-virtual-on preferences-desktop-keyboard
keyboard_hide: input-keyboard-virtual-off
keyboard_command_key: preferences-desktop-keyboard-shortcut
mouse: input-mouse preferences-desktop-mouse input-mouse-battery
touch_app: preferences-desktop-touchscreen input-touchscreen
trackpad_input: input-touchpad preferences-desktop-touchpad
gamepad: input-gaming
sports_esports: preferences-desktop-gaming applications-games games-highscores
headphones: audio-headphones
headset_mic: audio-headset
speaker: audio-speakers preferences-desktop-sound
mic: audio-input-microphone microphone-sensitivity-high microphone-sensitivity-medium microphone-sensitivity-low
mic_off: microphone-sensitivity-muted
volume_up: audio-volume-high audio-volume-high-danger audio-volume-high-warning
volume_down: audio-volume-medium
volume_mute: audio-volume-low
volume_off: audio-volume-muted
memory: cpu audio-card device_pci
developer_board: hwinfo
storage: drive-harddisk network-server
usb: drive-removable-media-usb drive-removable-media-usb-pendrive
sd_card: media-flash media-flash-sd-mmc
eject: media-eject
save_outlined: drive-removable-media
devices_other: device-notifier
album: media-optical media-album-cover media-optical-audio
play_arrow: media-playback-start media-playback-playing
pause: media-playback-pause media-playback-paused emblem-pause
stop: media-playback-stop media-playback-stopped
skip_next: media-skip-forward
skip_previous: media-skip-backward
fast_forward: media-seek-forward
fast_rewind: media-seek-backward
shuffle: media-playlist-shuffle
repeat: media-playlist-repeat media-repeat-all
repeat_one: media-playlist-repeat-song media-repeat-single
fiber_manual_record: media-record
wifi: network-wireless network-wireless-on network-wireless-100 network-wireless-connected-100 network-wireless-signal-excellent network-wireless-connected
network_wifi_3_bar: network-wireless-80 network-wireless-connected-75 network-wireless-signal-good network-wireless-60
network_wifi_2_bar: network-wireless-connected-50 network-wireless-signal-ok network-wireless-40
network_wifi_1_bar: network-wireless-connected-25 network-wireless-signal-weak network-wireless-20
signal_wifi_0_bar: network-wireless-connected-00 network-wireless-signal-none network-wireless-0 network-wireless-00
wifi_off: network-wireless-off network-wireless-disconnected
wifi_find: network-wireless-acquiring
wifi_tethering: network-wireless-hotspot
lan: network-wired network-wired-activated network-connect
link_off: network-disconnect network-wired-disconnected network-offline
vpn_key: network-vpn dialog-password preferences-desktop-user-password
signal_cellular_alt: network-mobile-on network-mobile-100
signal_cellular_off: network-mobile-off
airplanemode_active: network-flightmode-on
airplanemode_inactive: network-flightmode-off
bluetooth: network-bluetooth preferences-system-bluetooth network-bluetooth-activated-locked bluetooth
bluetooth_connected: network-bluetooth-activated
bluetooth_disabled: network-bluetooth-inactive
language: globe internet-web-browser applications-internet preferences-desktop-locale
public: applications-network preferences-web-browser-shortcuts
router: network-modem preferences-system-network-proxy
settings_ethernet: preferences-system-network preferences-system-network-connection
battery_full: battery-full battery-100 battery-ups battery-090
battery_6_bar: battery-080
battery_5_bar: battery-070 battery-060 battery-good
battery_4_bar: battery-050
battery_3_bar: battery-040
battery_2_bar: battery-030 battery-low
battery_1_bar: battery-020 battery-010 battery-caution
battery_alert: !battery-000 !battery-empty
battery_unknown: battery-missing
battery_charging_full: battery-full-charging battery-100-charging battery-090-charging battery-080-charging battery-070-charging battery-060-charging battery-050-charging battery-040-charging battery-030-charging battery-020-charging battery-010-charging battery-000-charging
battery_saver: battery-profile-powersave
speed: battery-profile-performance kt-speed-limits speedometer
bolt: preferences-system-power-management
light_mode: brightness-high weather-clear redshift-status-day
brightness_medium: video-display-brightness brightness-low
brightness_6: input-keyboard-brightness
nightlight: redshift-status-on
nightlight_round: redshift-status-off
cloud: weather-overcast weather-clouds weather-many-clouds
partly_cloudy_day: weather-few-clouds
nights_stay: weather-few-clouds-night
foggy: weather-fog weather-mist
water_drop: weather-showers weather-showers-scattered
umbrella: weather-showers-day
ac_unit: weather-snow weather-snow-scattered
thunderstorm: weather-storm
air: weather-wind
notifications: notification-active preferences-desktop-notification preferences-desktop-notification-bell notifications notification-progress-active
notifications_none: notification-inactive notification-progress-inactive
notifications_off: notifications-disabled
event: view-calendar office-calendar x-office-calendar
today: view-calendar-day change-date
calendar_view_week: view-calendar-week
date_range: view-calendar-upcoming-days view-calendar-month
schedule: clock preferences-system-time appointment-new
event_busy: appointment-missed
alarm: alarm-symbolic
palette: preferences-desktop-color preferences-desktop-theme-global applications-graphics input-keyboard-color color-picker-palette
colorize: color-picker
brush: draw-brush preferences-desktop-theme
format_paint: preferences-desktop-theme-applications
style: preferences-desktop-plasma-theme
font_download: preferences-desktop-font
text_fields: preferences-desktop-font-installer
interests: preferences-desktop-icons
ads_click: preferences-desktop-cursors
auto_awesome: preferences-desktop-effects tools-wizard
accessibility_new: preferences-desktop-accessibility
tab: preferences-system-tabbox
web_asset: preferences-desktop-theme-windowdecorations preferences-system-windows
view_carousel: preferences-desktop-virtual virtual-desktops
rule: preferences-system-windows-actions
rocket_launch: preferences-system-splash
play_circle: preferences-system-session-services
login: preferences-system-login
manage_accounts: preferences-system-users
feedback: preferences-desktop-feedback
emoji_emotions: preferences-desktop-emoticons
workspaces: preferences-desktop-activities
saved_search: preferences-desktop-baloo
bug_report: tools-report-bug
spellcheck: tools-check-spelling
extension: preferences-plugin plugins application-x-plasma
build: applications-utilities applications-development tools
get_app: get-hot-new-stuff package-available
system_update: system-software-update-symbolic update-none update-low update-medium
shield: security-low security-medium-symbolic security-high
verified_user: security-high-symbolic
qr_code: view-barcode-qr
content_paste_go: edit-paste-in-place
label: tag
star: bookmarks rating
star_border: rating-unrated
star_half: rating-half rating-half-rtl
percent: format-number-percent
camera_alt: camera-ready camera-photo
videocam: camera-on camera-web
videocam_off: camera-off
cast: video-display-cast
hourglass_empty: process-working
monitor_heart: utilities-system-monitor
terminal: system-run dialog-scripts
timer: chronometer
mail: mail-unread mail-message
license: license
align_horizontal_left: align-horizontal-left
align_horizontal_center: align-horizontal-center
align_horizontal_right: align-horizontal-right
align_vertical_top: align-vertical-top
align_vertical_center: align-vertical-center
align_vertical_bottom: align-vertical-bottom
menu_open: sidebar-collapse-left sidebar-expand-left view-left-close view-left-new
image: image-x-generic image-png image-jpeg image-svg+xml image-webp image-gif
movie: video-x-generic video-mp4 video-x-matroska video-webm
music_note: audio-x-generic audio-mpeg audio-flac audio-ogg audio-x-wav
article: text-x-generic text-plain text-markdown x-office-document application-vnd.oasis.opendocument.text application-msword
picture_as_pdf: application-pdf
table_chart: x-office-spreadsheet text-csv application-vnd.ms-excel application-vnd.oasis.opendocument.spreadsheet
slideshow: x-office-presentation application-vnd.ms-powerpoint
code: text-html text-x-script text-x-python application-json text-x-csrc application-javascript application-xml text-css
folder_zip: application-zip package-x-generic application-x-compressed-tar application-x-tar application-x-7z-compressed application-vnd.rar application-x-archive
android: application-vnd.android.package-archive
inventory_2: application-vnd.debian.binary-package application-x-deb
disc_full: application-x-cd-image application-x-raw-disk-image
insert_drive_file: application-octet-stream unknown text-x-log
settings_applications: application-x-executable application-x-desktop application-x-sharedlib
font_download_off: font-x-generic
folder: *folder *inode-directory *folder-blue *default-folder
download: *folder-download *folder-downloads
photo_library: *folder-pictures *folder-images
library_music: *folder-music *folder-sound
video_library: *folder-videos *folder-video
folder_special: *folder-documents *folder-text
folder_shared: *folder-publicshare *folder-public
folder_copy: *folder-templates
folder_delete: *user-trash-folder
cloud_queue: *folder-cloud *folder-remote *folder-network network-workgroup
create_new_folder: folder-new folder-add
folder_off: folder-locked
folder_shared_2: folder-shared
folder_open_app: *system-file-manager *org.kde.dolphin
settings_app: *preferences-system *systemsettings *preferences-desktop
terminal_app: *utilities-terminal *org.kde.konsole
system_update_alt: *system-software-update *system-software-install
security: *security-medium
laptop_app: preferences-system-linux
install_desktop: *install-app
emoji_app: *preferences-desktop-emoticons-app
sticky_note_2: knotes
wallet: kwalletmanager
accessibility: preferences-desktop-accessibility-app
toggle_on: preferences-desktop-default-applications
file_present: preferences-desktop-filetype-association
"""
ALIAS = {"folder_open_app": "folder", "settings_app": "settings", "terminal_app": "terminal", "laptop_app": "laptop", "emoji_app": "emoji_emotions",
         "folder_shared_2": "folder_shared", "keep_off": "push_pin", "save_outlined": "save", "license": "gavel", "disc_full": "album",
         "font_download_off": "font_download", "deselect": "check_box_outline_blank", "trackpad_input": "touch_app", "partly_cloudy_day": "wb_cloudy",
         "content_paste_search": "content_paste", "content_paste_go": "content_paste", "keyboard_command_key": "keyboard", "folder_copy": "file_copy",
         "wallet": "account_balance_wallet", "license_2": "gavel"}

CLS = {"": ("ColorScheme-Text", "#E6E0E9"), "*": ("ColorScheme-Highlight", "#D0BCFF"), "!": ("ColorScheme-NegativeText", "#F2B8B5")}


class Glyphs:
    def __init__(self, ttf, css):
        self.font = TTFont(ttf)
        self.cmap, self.set, self.path = self.font.getBestCmap(), self.font.getGlyphSet(), ttf
        self.upm = self.font["head"].unitsPerEm
        text = open(css, encoding="utf-8").read()
        self.code = {}
        for block in re.finditer(r'([^{}]+)\{\s*content:\s*"\\([0-9a-fA-F]{4,6})"', text):
            for n in re.findall(r"\.material-icons\.([a-z0-9_]+):+before", block.group(1)) + re.findall(r"\.([a-z0-9_]+):+before", block.group(1)):
                self.code.setdefault(n, int(block.group(2), 16))

    def get(self, name):
        c = self.code.get(name) or self.code.get(ALIAS.get(name, ""))
        return c if c in self.cmap else None

    def svg_path(self, code, size=24):
        # the em square is the icon's 24 grid; ascent is the top of it
        g = self.set[self.cmap[code]]
        pen, s = SVGPathPen(self.set, ntos=lambda v: f"{v:.2f}".rstrip("0").rstrip(".")), size / self.upm
        top = self.font["hhea"].ascent
        g.draw(TransformPen(pen, (s, 0, 0, -s, 0, top * s)))
        return pen.getCommands()


def write(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data if isinstance(data, bytes) else data.encode())


def icons(gl):
    out = os.path.join(ICONS, "Material")
    shutil.rmtree(out, ignore_errors=True)
    done, missing = {}, []
    for line in MAP.strip().splitlines():
        glyph, names = line.split(":", 1)
        code = gl.get(glyph)
        if code is None:
            missing.append(glyph)
            continue
        d = gl.svg_path(code)
        for n in names.split():
            kind = n[0] if n[0] in "*!" else ""
            n = n.lstrip("*!")
            cls, col = CLS[kind]
            svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><defs><style type="text/css" id="current-color-scheme">'
                   f'.{cls}{{color:{col}}}</style></defs><path class="{cls}" style="fill:currentColor" d="{d}"/></svg>\n')
            done.setdefault(n, svg)
            if not n.endswith("-symbolic") and not kind == "*":
                done.setdefault(n + "-symbolic", svg)
    for n, svg in done.items():
        write(f"{out}/scalable/{n}.svg", svg)
    write(f"{out}/index.theme", "[Icon Theme]\nName=Material\nComment=Material You icons that follow your colors\nInherits=breeze-dark,breeze,hicolor\n"
          "Example=folder\nFollowsColorScheme=true\nDesktopDefault=48\nDesktopSizes=16,22,32,48,64,128\nToolbarDefault=22\nMainToolbarDefault=22\nSmallDefault=16\n"
          "PanelDefault=48\nDialogDefault=32\nDirectories=scalable\n\n[scalable]\nSize=48\nMinSize=8\nMaxSize=512\nType=Scalable\nContext=Applications\n")
    write(f"{out}/COPYRIGHT", "The glyphs are Material Icons, Copyright 2014-2020 the Material Design Authors, licensed under the Apache License, Version 2.0\n"
          "(https://www.apache.org/licenses/LICENSE-2.0, on Debian: /usr/share/common-licenses/Apache-2.0). They were taken from the font in Debian's\n"
          "fonts-material-design-icons-iconfont and turned into recolorable SVG files by Material OS (tools/make-icons.py).\n")
    print(len(done), "icons;", "no glyph for:", " ".join(missing) or "-")


# ------------------------------------------------------------------ cursors
def cursors(gl):
    from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont
    out = os.path.join(ICONS, "Material-cursors")
    shutil.rmtree(out, ignore_errors=True)
    S = 8                                                  # supersampling
    INK, RIM = (29, 27, 32, 255), (255, 255, 255, 255)

    def finish(mask, size, rim=1.6):
        """dark shape with a white rim and a soft shadow, from a big L mask"""
        k = max(3, int(rim * S * size / 24) // 2 * 2 + 1)
        fat = mask.filter(ImageFilter.MaxFilter(k)).filter(ImageFilter.GaussianBlur(S * 0.25))
        img = Image.new("RGBA", mask.size, (0, 0, 0, 0))
        sh = fat.filter(ImageFilter.GaussianBlur(S * size / 30)).point(lambda v: v * 70 // 255)
        sh = ImageChops.offset(sh, 0, int(S * size / 32))
        img.paste((0, 0, 0, 255), (0, 0), sh)
        img.paste(RIM, (0, 0), fat)
        img.paste(INK, (0, 0), mask)
        return img.resize((size, size), Image.LANCZOS)

    def canvas(size):
        m = Image.new("L", (size * S, size * S), 0)
        return m, ImageDraw.Draw(m), size * S / 24          # draw on a 24 grid

    def poly(size, pts, r=1.0):
        m, d, u = canvas(size)
        p = [(x * u, y * u) for x, y in pts]
        d.polygon(p, fill=255)
        for a, b in zip(p, p[1:] + p[:1]):
            d.line([a, b], fill=255, width=max(1, int(2 * r * u)))
        for x, y in p:
            d.ellipse([x - r * u, y - r * u, x + r * u, y + r * u], fill=255)
        return m

    def glyph(size, name, scale=0.82, angle=0):
        m, d, u = canvas(size)
        f = ImageFont.truetype(gl.path, int(24 * u * scale))
        d.text((12 * u, 12 * u), chr(gl.get(name)), font=f, fill=255, anchor="mm")
        return m.rotate(angle, Image.BICUBIC) if angle else m

    def bars(size, *rects):
        m, d, u = canvas(size)
        for x0, y0, x1, y1, r in rects:
            d.rounded_rectangle([x0 * u, y0 * u, x1 * u, y1 * u], radius=r * u, fill=255)
        return m

    ARROW = [(4, 3.2), (4, 19), (8.2, 15.2), (14.6, 15.2)]

    def arrow_with(size, name):
        a = poly(size, [(x * 0.8, y * 0.8) for x, y in ARROW], 0.8)
        b = glyph(size, name, 0.46)
        return ImageChops.lighter(a, ImageChops.offset(b, int(size * S * 0.22), int(size * S * 0.22)))

    def spin(size, i, n, small=False):
        m, d, u = canvas(size)
        c, r = (12, 8) if not small else (17, 4.6)
        a = i * 360 / n
        d.arc([(c - r) * u, (c - r) * u, (c + r) * u, (c + r) * u], a, a + 270, fill=255, width=int((2.6 if not small else 1.9) * u))
        if small:
            m = ImageChops.lighter(m, poly(size, [(x * 0.8, y * 0.8) for x, y in ARROW], 0.8))
        return m

    C = (12, 12)
    shapes = {
        ("default", "left_ptr", "arrow", "top_left_arrow", "left-arrow"): ((4, 3), lambda s: poly(s, ARROW)),
        ("text", "xterm", "ibeam"): (C, lambda s: bars(s, (11.2, 4, 12.8, 20, .8), (8.5, 3.4, 15.5, 4.9, .7), (8.5, 19.1, 15.5, 20.6, .7))),
        ("vertical-text",): (C, lambda s: bars(s, (4, 11.2, 20, 12.8, .8), (3.4, 8.5, 4.9, 15.5, .7), (19.1, 8.5, 20.6, 15.5, .7))),
        ("crosshair", "cross", "tcross"): (C, lambda s: bars(s, (11.3, 3, 12.7, 21, .7), (3, 11.3, 21, 12.7, .7))),
        ("pointer", "hand2", "hand1", "pointing_hand", "hand"): ((10, 4), lambda s: glyph(s, "pan_tool_alt" if gl.get("pan_tool_alt") else "touch_app", 0.9)),
        ("openhand", "grab"): (C, lambda s: glyph(s, "pan_tool", 0.8)),
        ("closedhand", "grabbing", "dnd-move", "dnd-none"): (C, lambda s: glyph(s, "back_hand" if gl.get("back_hand") else "pan_tool", 0.72)),
        ("move", "fleur", "all-scroll", "size_all"): (C, lambda s: glyph(s, "open_with", 0.9)),
        ("ew-resize", "e-resize", "w-resize", "sb_h_double_arrow", "size_hor", "col-resize", "split_h", "left_side", "right_side", "h_double_arrow"): (C, lambda s: glyph(s, "height", 0.95, 90)),
        ("ns-resize", "n-resize", "s-resize", "sb_v_double_arrow", "size_ver", "row-resize", "split_v", "top_side", "bottom_side", "v_double_arrow"): (C, lambda s: glyph(s, "height", 0.95)),
        ("nwse-resize", "nw-resize", "se-resize", "size_fdiag", "top_left_corner", "bottom_right_corner"): (C, lambda s: glyph(s, "height", 0.95, 45)),
        ("nesw-resize", "ne-resize", "sw-resize", "size_bdiag", "top_right_corner", "bottom_left_corner"): (C, lambda s: glyph(s, "height", 0.95, -45)),
        ("not-allowed", "no-drop", "forbidden", "crossed_circle", "dnd-no-drop", "circle"): (C, lambda s: glyph(s, "block", 0.82)),
        ("help", "whats_this", "question_arrow", "left_ptr_help"): ((3, 3), lambda s: arrow_with(s, "help")),
        ("copy", "dnd-copy"): ((3, 3), lambda s: arrow_with(s, "add_circle")),
        ("alias", "link", "dnd-link"): ((3, 3), lambda s: arrow_with(s, "link")),
        ("context-menu",): ((3, 3), lambda s: arrow_with(s, "menu")),
        ("cell", "plus"): (C, lambda s: glyph(s, "add", 0.9)),
        ("zoom-in",): (C, lambda s: glyph(s, "zoom_in", 0.86)),
        ("zoom-out",): (C, lambda s: glyph(s, "zoom_out", 0.86)),
        ("color-picker",): ((4, 20), lambda s: glyph(s, "colorize", 0.86)),
        ("pencil",): ((4, 20), lambda s: glyph(s, "edit", 0.86)),
        ("up-arrow", "up_arrow", "center_ptr"): ((12, 3), lambda s: glyph(s, "arrow_upward", 0.9)),
    }
    SIZES, FR = (24, 32, 48, 64), 12
    files = {}
    for names, (hot, draw) in shapes.items():
        files[names] = [(s, hot, finish(draw(s), s), 0) for s in SIZES]
    links = []
    files[("wait", "watch")] = [(s, C, finish(spin(s, i, FR), s), 70) for s in SIZES for i in range(FR)]
    files[("progress", "left_ptr_watch", "half-busy")] = [(s, (3, 3), finish(spin(s, i, FR, True), s), 70) for s in SIZES for i in range(FR)]
    n = 0
    for names, frames in files.items():
        toc, body, pos = b"", b"", 16 + 12 * len(frames)
        for s, (hx, hy), im, delay in frames:
            px = bytearray()
            for r, g, b, a in im.get_flattened_data() if hasattr(im, "get_flattened_data") else im.getdata():
                px += bytes((b * a // 255, g * a // 255, r * a // 255, a))          # premultiplied BGRA
            chunk = struct.pack("<9I", 36, 0xFFFD0002, s, 1, s, s, min(s - 1, round(hx * s / 24)), min(s - 1, round(hy * s / 24)), delay) + bytes(px)
            toc += struct.pack("<3I", 0xFFFD0002, s, pos + len(body))
            body += chunk
        data = b"Xcur" + struct.pack("<3I", 16, 0x10000, len(frames)) + toc + body
        write(f"{out}/cursors/{names[0]}", data)
        links += [f"{a} {names[0]}" for a in names[1:]]
        n += len(names)
    write(f"{out}/index.theme", "[Icon Theme]\nName=Material cursors\nComment=Material You cursors\nInherits=breeze_cursors\n")
    write(f"{out}/aliases", "\n".join(links) + "\n")             # made into links by /usr/lib/material-os/cursor-links
    write(f"{out}/cursor.theme", "[Icon Theme]\nName=Material cursors\nInherits=Material-cursors\n")
    write(f"{out}/COPYRIGHT", "Some shapes are Material Icons glyphs, Copyright 2014-2020 the Material Design Authors, Apache License 2.0.\nThe rest: GPL-3.0, Material OS project.\n")
    print(n, "cursor names,", len(files), "shapes")


if __name__ == "__main__":
    g = Glyphs(sys.argv[1], sys.argv[2])
    print(len(g.code), "glyph names in the font")
    icons(g)
    cursors(g)
