"""Material Settings — system backend. Runs as the user; every call is a plain command
(nmcli, bluetoothctl, wpctl, upower, powerprofilesctl, kscreen-doctor, timedatectl, waydroid…),
so it needs no daemon of its own. Results go to QML as JSON strings."""
import glob
import json
import os
import re
import shutil
import subprocess

from PySide6.QtCore import QFileSystemWatcher, QObject, QProcess, QThread, QTimer, Signal, Slot

COLORS = os.path.expanduser("~/.config/material-os/colors.json")


def sh(cmd, timeout=8):
    """Run a command (list); return stdout ('' on any failure)."""
    try:
        return subprocess.run(cmd, text=True, capture_output=True, timeout=timeout).stdout
    except (OSError, subprocess.SubprocessError):
        return ""


def ok(cmd, timeout=20):
    try:
        return subprocess.run(cmd, capture_output=True, timeout=timeout).returncode == 0
    except (OSError, subprocess.SubprocessError):
        return False


def detach(cmd):
    """Start a program and forget it (new session, so it outlives Settings)."""
    try:
        subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        return True
    except OSError:
        return False


class Backend(QObject):
    colorsChanged = Signal(str)
    taskOutput = Signal(str, str)        # task, line
    taskDone = Signal(str, int)          # task, exit code

    def __init__(self):
        super().__init__()
        self._procs = {}
        os.makedirs(os.path.dirname(COLORS), exist_ok=True)
        self._watch = QFileSystemWatcher([os.path.dirname(COLORS)])
        self._watch.directoryChanged.connect(lambda _p: QTimer.singleShot(150, self._emit_colors))

    # ------------------------------------------------------------------ colors (Material You)
    def _emit_colors(self):
        self.colorsChanged.emit(self.colors())

    @Slot(result=str)
    def colors(self):
        try:
            return open(COLORS).read()
        except OSError:
            return "{}"

    # ------------------------------------------------------------------ long-running tasks
    @Slot(str, "QVariantList")
    def runTask(self, name, argv):
        """Run a command, streaming its output to taskOutput(name, line)."""
        if name in self._procs:
            return
        p = QProcess(self)
        p.setProcessChannelMode(QProcess.MergedChannels)
        self._procs[name] = p

        def read():
            for line in bytes(p.readAllStandardOutput()).decode(errors="replace").splitlines():
                self.taskOutput.emit(name, line)

        def done(code, _status):
            read()
            self._procs.pop(name, None)
            self.taskDone.emit(name, code)

        p.readyReadStandardOutput.connect(read)
        p.finished.connect(done)
        p.start(argv[0], [str(a) for a in argv[1:]])

    @Slot(str)
    def launch(self, cmdline):
        detach(["sh", "-c", cmdline])

    # ------------------------------------------------------------------ network
    @Slot(result=str)
    def wifi(self):
        enabled = sh(["nmcli", "-t", "radio", "wifi"]).strip() == "enabled"
        airplane = sh(["nmcli", "-t", "radio", "all"]).strip().count("disabled") >= 2
        nets, seen = [], set()
        if enabled:
            out = sh(["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list", "--rescan", "auto"], 15)
            for line in out.splitlines():
                parts = re.split(r"(?<!\\):", line)
                if len(parts) < 4 or not parts[1]:
                    continue
                ssid = parts[1].replace("\\:", ":")
                if ssid in seen:
                    continue
                seen.add(ssid)
                nets.append({"ssid": ssid, "active": parts[0] == "*", "signal": int(parts[2] or 0),
                             "secure": parts[3] not in ("", "--")})
        saved = set(sh(["nmcli", "-t", "-f", "NAME", "connection", "show"]).splitlines())
        for n in nets:
            n["saved"] = n["ssid"] in saved
        nets.sort(key=lambda n: (not n["active"], -n["signal"]))
        wired = [l.split(":")[0] for l in sh(["nmcli", "-t", "-f", "DEVICE,TYPE,STATE", "dev"]).splitlines()
                 if ":ethernet:connected" in l]
        hw = bool(sh(["nmcli", "-t", "-f", "TYPE", "dev"]).count("wifi"))
        return json.dumps({"enabled": enabled, "hardware": hw, "airplane": airplane, "networks": nets, "wired": wired})

    @Slot(bool)
    def setWifi(self, on):
        ok(["nmcli", "radio", "wifi", "on" if on else "off"])

    @Slot(bool)
    def setAirplane(self, on):
        ok(["nmcli", "radio", "all", "off" if on else "on"])

    @Slot(str, str)
    def connectWifi(self, ssid, password):
        argv = ["nmcli", "dev", "wifi", "connect", ssid] + (["password", password] if password else [])
        self.runTask("wifi-connect", argv)

    @Slot(str)
    def connectSaved(self, ssid):
        self.runTask("wifi-connect", ["nmcli", "connection", "up", "id", ssid])

    @Slot(str)
    def disconnectWifi(self, ssid):
        ok(["nmcli", "connection", "down", "id", ssid])

    @Slot(str)
    def forgetWifi(self, ssid):
        ok(["nmcli", "connection", "delete", "id", ssid])

    # ------------------------------------------------------------------ bluetooth
    @Slot(result=str)
    def bluetooth(self):
        show = sh(["bluetoothctl", "show"])
        if not show.strip():
            return json.dumps({"available": False})
        powered = "Powered: yes" in show
        devices = []
        for line in sh(["bluetoothctl", "devices"]).splitlines():
            m = re.match(r"Device (\S+) (.+)", line)
            if not m:
                continue
            info = sh(["bluetoothctl", "info", m.group(1)])
            devices.append({"address": m.group(1), "name": m.group(2),
                            "paired": "Paired: yes" in info, "connected": "Connected: yes" in info,
                            "icon": (re.search(r"Icon: (\S+)", info) or [None, "bluetooth"])[1]})
        devices.sort(key=lambda d: (not d["connected"], not d["paired"], d["name"].lower()))
        return json.dumps({"available": True, "powered": powered, "devices": devices})

    @Slot(bool)
    def setBluetooth(self, on):
        if on:
            ok(["rfkill", "unblock", "bluetooth"])
        ok(["bluetoothctl", "power", "on" if on else "off"])

    @Slot()
    def scanBluetooth(self):
        self.runTask("bt-scan", ["bluetoothctl", "--timeout", "12", "scan", "on"])

    @Slot(str)
    def pairBluetooth(self, address):
        self.runTask("bt-pair", ["sh", "-c", f"bluetoothctl pair {address} && bluetoothctl trust {address} "
                                             f"&& bluetoothctl connect {address}"])

    @Slot(str, bool)
    def connectBluetooth(self, address, on):
        self.runTask("bt-connect", ["bluetoothctl", "connect" if on else "disconnect", address])

    @Slot(str)
    def forgetBluetooth(self, address):
        ok(["bluetoothctl", "remove", address])

    # ------------------------------------------------------------------ sound
    @Slot(result=str)
    def sound(self):
        vol = sh(["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"])
        m = re.search(r"Volume: ([\d.]+)", vol)
        sinks, section = [], False
        for line in sh(["wpctl", "status"]).splitlines():
            if "Sinks:" in line:
                section = True
                continue
            if section:
                mm = re.match(r"[\s│├└─]*(\*)?\s*(\d+)\.\s+(.+?)(\s+\[vol:.*\])?$", line)
                if not mm:
                    if line.strip(" │") == "" or "Sources:" in line or ":" in line and not re.search(r"\d+\.", line):
                        break
                    continue
                sinks.append({"id": int(mm.group(2)), "name": mm.group(3).strip(), "default": bool(mm.group(1))})
        return json.dumps({"volume": float(m.group(1)) if m else 0.0, "muted": "[MUTED]" in vol, "outputs": sinks})

    @Slot(float)
    def setVolume(self, v):
        ok(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", f"{max(0.0, min(1.5, v)):.2f}"])

    @Slot(bool)
    def setMuted(self, muted):
        ok(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "1" if muted else "0"])

    @Slot(int)
    def setOutput(self, sink_id):
        ok(["wpctl", "set-default", str(sink_id)])

    # ------------------------------------------------------------------ display
    @Slot(result=str)
    def display(self):
        try:
            data = json.loads(sh(["kscreen-doctor", "-j"]) or "{}")
        except ValueError:
            data = {}
        outs = []
        for o in data.get("outputs", []):
            if not o.get("enabled"):
                continue
            modes = {m["id"]: m for m in o.get("modes", [])}
            cur = modes.get(o.get("currentModeId"), {})
            size = cur.get("size", {})
            outs.append({"name": o.get("name"), "scale": o.get("scale", 1),
                         "resolution": f"{size.get('width', '?')} × {size.get('height', '?')}",
                         "refresh": round(cur.get("refreshRate", 0))})
        return json.dumps({"outputs": outs})

    @Slot(str, float)
    def setScale(self, output, scale):
        ok(["kscreen-doctor", f"output.{output}.scale.{scale:g}"])

    # ------------------------------------------------------------------ wallpaper & style
    @Slot(result=str)
    def wallpapers(self):
        found = []
        for pkg in sorted(glob.glob("/usr/share/wallpapers/*/")):
            imgs = glob.glob(os.path.join(pkg, "contents/images/*"))
            if imgs:
                found.append({"name": os.path.basename(pkg.rstrip("/")),
                              "path": max(imgs, key=os.path.getsize)})
        for f in sorted(glob.glob(os.path.expanduser("~/Pictures/Wallpapers/*"))):
            if f.lower().endswith((".png", ".jpg", ".jpeg", ".webp")):
                found.append({"name": os.path.basename(f), "path": f})
        # Material OS wallpapers first
        found.sort(key=lambda w: (not w["name"].startswith("Material"), w["name"]))
        return json.dumps(found)

    @Slot(str)
    def setWallpaper(self, path):
        """Set the wallpaper, then recolor everything from it (Material You)."""
        self.runTask("wallpaper", ["sh", "-c",
                                   f"plasma-apply-wallpaperimage {sh_quote(path)} && "
                                   f"material-colors --wallpaper {sh_quote(path)} --apply"])

    @Slot(str, str)
    def setColors(self, seed, mode):
        """seed: '' = from wallpaper, '#RRGGBB' = basic color. mode: dark|light."""
        argv = ["material-colors", "--apply", "--mode", mode] + (["--seed", seed] if seed else [])
        self.runTask("colors", argv)

    # ------------------------------------------------------------------ battery & power
    @Slot(result=str)
    def battery(self):
        bat = next((d for d in sh(["upower", "-e"]).split() if "battery_BAT" in d), None)
        info = {"present": False}
        if bat:
            txt = sh(["upower", "-i", bat])
            g = lambda k: (re.search(rf"{k}:\s+(.+)", txt) or [None, ""])[1].strip()
            info = {"present": True, "percent": int(float(g("percentage").rstrip("%") or 0)),
                    "state": g("state"), "timeToEmpty": g("time to empty"), "timeToFull": g("time to full"),
                    "health": g("capacity")}
        profiles = re.findall(r"^\s*\*?\s*([\w-]+):$", sh(["powerprofilesctl", "list"]), re.M)
        info["profiles"] = profiles
        info["profile"] = sh(["powerprofilesctl", "get"]).strip()
        return json.dumps(info)

    @Slot(str)
    def setProfile(self, p):
        ok(["powerprofilesctl", "set", p])

    # ------------------------------------------------------------------ storage
    @Slot(result=str)
    def storage(self):
        out = []
        for label, path in (("System", "/"), ("Home", os.path.expanduser("~"))):
            try:
                u = shutil.disk_usage(path)
            except OSError:
                continue
            if out and out[-1]["total"] == u.total and out[-1]["used"] == u.used:
                continue                   # home on the same partition as /
            out.append({"label": label, "path": path, "total": u.total, "used": u.used})
        trash = os.path.expanduser("~/.local/share/Trash/files")
        return json.dumps({"volumes": out, "trash": dir_size(trash)})

    @Slot()
    def emptyTrash(self):
        for d in ("files", "info"):
            shutil.rmtree(os.path.expanduser(f"~/.local/share/Trash/{d}"), ignore_errors=True)

    # ------------------------------------------------------------------ android (waydroid) + magisk
    @Slot(result=str)
    def android(self):
        installed = shutil.which("waydroid") is not None
        initialized = os.path.exists("/var/lib/waydroid/waydroid.cfg")
        status = sh(["waydroid", "status"], 6) if installed else ""
        running = bool(re.search(r"Session:\s+RUNNING", status))
        # waydroid.cfg names the image in its update URL (…/system/…/GAPPS.json or VANILLA.json)
        gapps = "GAPPS" in read1("/var/lib/waydroid/waydroid.cfg").upper()
        magisk = bool(glob.glob("/var/lib/waydroid/overlay/system/etc/init/magisk*")
                      or glob.glob("/var/lib/waydroid/overlay/sbin/magisk*")
                      or glob.glob("/var/lib/waydroid/overlay/system/bin/magisk*"))
        cpu = sh(["sh", "-c", "grep -m1 vendor_id /proc/cpuinfo"]).split(":")[-1].strip()
        return json.dumps({"installed": installed, "initialized": initialized, "running": running,
                           "gapps": gapps, "magisk": magisk,
                           "armTranslation": "libndk" if cpu == "AuthenticAMD" else "libhoudini"})

    # ------------------------------------------------------------------ home screen & taskbar
    def _plasma(self, js):
        """Run a script in Plasma (its own scripting, the same as the desktop layout uses). Returns what it prints."""
        out = sh(["busctl", "--user", "--json=short", "call", "org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell", "evaluateScript", "s", js], 20)
        try:
            return json.loads(out)["data"][0]
        except (ValueError, KeyError, IndexError, TypeError):
            return ""

    FIND = """
var bar = null, tops = [];
panels().forEach(function (p) {
  var t = p.widgets().map(function (w) { return w.type; });
  if (t.indexOf("org.materialos.taskbar") >= 0) bar = p;
  p.widgets("org.materialos.controlcentre").forEach(function (w) { w.currentConfigGroup = ["General"]; if (w.readConfig("layout") === "statusbar") tops.push(p); });
});
"""

    @Slot(result=str)
    def panelState(self):
        out = self._plasma(self.FIND + """
if (!bar) { print(JSON.stringify({found: false})); } else {
  var ids = {}; bar.widgets().forEach(function (w) { ids[w.id] = w.type; });
  bar.currentConfigGroup = ["General"];
  var saved = String(bar.readConfig("AppletOrder") || "").split(";").filter(function (i) { return ids[i]; });
  var t = saved.length === Object.keys(ids).length ? saved.map(function (i) { return ids[i]; })     // the order you see
        : bar.widgets().map(function (w) { return w.type; });
  var L = t.indexOf("org.materialos.launcher"), T = t.indexOf("org.materialos.taskbar");
  var start = L < 0 ? "none" : (L > T ? "right" : (L === T - 1 && L > 0 && t[L - 1] === "org.kde.plasma.panelspacer") ? "apps" : "left");
  var before = t.slice(0, T).filter(function (x) { return x === "org.kde.plasma.panelspacer"; }).length;
  print(JSON.stringify({found: true, start: start, apps: before > 0 ? "center" : "left", location: bar.location, height: bar.height,
                        floating: bar.floating, hiding: bar.hiding, statusbar: tops.length > 0,
                        length: String(bar.lengthMode || "fill")}));
}""")
        return out or json.dumps({"found": False})

    @Slot(str, str, result=str)
    def panelSet(self, what, value):
        if what == "pixel":
            # the whole Pixel desktop at once (top status bar + dock in the middle), like a new account gets;
            # also mends a desktop whose Material taskbar went missing
            out = sh(["/usr/lib/material-os/material-shell"], 90)
            return "" if "is on" in out else (out.strip() or "Couldn't change the desktop.")
        state = json.loads(self.panelState())
        if not state.get("found"):
            return "The Material taskbar wasn't found."
        if what == "location" and value in ("top", "bottom"):
            self._plasma(self.FIND + f'bar.location = "{value}";')
        elif what == "height" and value in ("44", "56", "68"):
            self._plasma(self.FIND + f"bar.height = {value};")
        elif what == "floating":
            self._plasma(self.FIND + f"bar.floating = {'true' if value == 'true' else 'false'};")
        elif what == "hiding" and value in ("autohide", "none"):
            self._plasma(self.FIND + f'bar.hiding = "{value}";')
        elif what == "length" and value in ("fit", "fill"):
            # a dock only as wide as its apps: the spacers stop taking room (they stay, they mark where Start is)
            grow = "true" if value == "fill" else "false"
            self._plasma(self.FIND + f'''bar.lengthMode = "{value}";
bar.widgets("org.kde.plasma.panelspacer").forEach(function (w) {{ w.currentConfigGroup = ["General"];
  w.writeConfig("expanding", {grow}); w.writeConfig("length", 1); w.reloadConfig(); }});''')
        elif what == "statusbar":
            if value == "true" and not state.get("statusbar"):
                # the top bar: time on the left; tray and the Quick Settings chip on the right
                self._plasma(self.FIND + """
bar.location = "bottom";
bar.widgets("org.materialos.controlcentre").forEach(function (w) { w.remove(); });
bar.widgets("org.kde.plasma.systemtray").forEach(function (w) { w.remove(); });
var top = new Panel; top.location = "top"; top.height = 32; top.floating = false; top.hiding = "none";
top.addWidget("org.materialos.statusclock");
top.addWidget("org.kde.plasma.panelspacer");
var tray = top.addWidget("org.kde.plasma.systemtray");
try { var tc = desktopById(tray.readConfig("SystrayContainmentId")); if (tc) { tc.currentConfigGroup = ["General"];
  tc.writeConfig("hiddenItems", ["org.kde.plasma.networkmanagement", "org.kde.plasma.volume", "org.kde.plasma.battery",
                                 "org.kde.plasma.bluetooth", "org.kde.plasma.brightness"]); } } catch (e) {}
var cc = top.addWidget("org.materialos.controlcentre"); cc.currentConfigGroup = ["General"]; cc.writeConfig("layout", "statusbar"); cc.reloadConfig();""")
            elif value == "false" and state.get("statusbar"):
                # everything back on the one bar at the bottom, edge to edge
                self._plasma(self.FIND + """
tops.forEach(function (p) { p.remove(); });
bar.lengthMode = "fill";
bar.widgets("org.kde.plasma.panelspacer").forEach(function (w) { w.currentConfigGroup = ["General"];
  w.writeConfig("expanding", true); w.reloadConfig(); });
if (bar.widgets("org.kde.plasma.systemtray").length === 0) {
  var tray = bar.addWidget("org.kde.plasma.systemtray");
  try { var tc = desktopById(tray.readConfig("SystrayContainmentId")); if (tc) { tc.currentConfigGroup = ["General"];
    tc.writeConfig("hiddenItems", ["org.kde.plasma.networkmanagement", "org.kde.plasma.volume", "org.kde.plasma.battery",
                                   "org.kde.plasma.bluetooth", "org.kde.plasma.brightness"]); } } catch (e) {}
}
if (bar.widgets("org.materialos.controlcentre").length === 0) bar.addWidget("org.materialos.controlcentre");""")
        elif what in ("start", "apps") and value in ("left", "apps", "right", "center"):
            start = value if what == "start" else state["start"]
            apps = value if what == "apps" else state["apps"]
            return self._reorder(start, apps)
        return ""

    def _reorder(self, start, apps):
        """KDE can't move panel widgets while it runs, so: note the new order, restart Plasma with it."""
        info = self._plasma(self.FIND + """
var need = 2 - bar.widgets("org.kde.plasma.panelspacer").length;
for (var i = 0; i < need; i++) bar.addWidget("org.kde.plasma.panelspacer");
if (bar.widgets("org.materialos.launcher").length === 0) bar.addWidget("org.materialos.launcher");
print(JSON.stringify({id: bar.id, w: bar.widgets().map(function (w) { return [w.type, w.id]; })}));""")
        try:
            info = json.loads(info)
        except ValueError:
            return "Couldn't read the taskbar's layout."
        ids = {}
        for t, i in info["w"]:
            ids.setdefault(t, []).append(str(i))
        sp = ids.get("org.kde.plasma.panelspacer", [])
        L, T = ids["org.materialos.launcher"][0], ids["org.materialos.taskbar"][0]
        rest = [i for t, l in ids.items() if t not in ("org.kde.plasma.panelspacer", "org.materialos.launcher", "org.materialos.taskbar") for i in l]
        if start == "apps":
            order = ([sp[0]] if apps == "center" else []) + [L, T] + [sp[1]] + rest
        elif start == "right":
            order = ([sp[0]] if apps == "center" else []) + [T, sp[1]] + rest + [L]
        else:
            order = [L] + ([sp[0]] if apps == "center" else []) + [T, sp[1]] + rest
        extra = [s for s in sp if s not in order]
        if extra:                       # a spacer too many: take it out while Plasma still runs
            self._plasma("panels().forEach(function (p) { p.widgets().forEach(function (w) { if (" +
                         " || ".join(f"w.id === {int(e)}" for e in extra) + ") w.remove(); }); });")
        cfg = os.path.expanduser("~/.config/plasma-org.kde.plasma.desktop-appletsrc")
        ok(["systemctl", "--user", "stop", "plasma-plasmashell.service"], 30)
        ok(["kwriteconfig6", "--file", cfg, "--group", "Containments", "--group", str(info["id"]), "--group", "General",
            "--key", "AppletOrder", ";".join(order)])
        ok(["systemctl", "--user", "reset-failed", "plasma-plasmashell.service"], 10)   # several changes in a row hit systemd's limit
        ok(["systemctl", "--user", "start", "plasma-plasmashell.service"], 30)
        for _ in range(40):                     # back once the taskbar answers again
            if self._plasma("print(panels().length)"):
                break
            QThread.msleep(500)
        return ""

    @Slot(result=bool)
    def androidWindows(self):
        return "multi_windows = true" in read1("/var/lib/waydroid/waydroid_base.prop").replace("=", " = ") or \
            sh(["waydroid", "prop", "get", "persist.waydroid.multi_windows"], 8).strip() == "true"

    @Slot(bool)
    def setAndroidWindows(self, on):
        """Each Android app in its own window (Waydroid's multi-window mode). Needs Android running to be set."""
        v = "true" if on else "false"
        self.runTask("android-windows", ["sh", "-c",
            "waydroid status | grep -q 'Session:.*RUNNING' || { (setsid waydroid session start >/dev/null 2>&1 &); "
            "for i in $(seq 1 60); do waydroid status | grep -q 'Session:.*RUNNING' && break; sleep 2; done; }; "
            f"waydroid prop set persist.waydroid.multi_windows {v} && waydroid session stop && echo done"])

    @Slot()
    def update(self):
        """Material Update, through pkexec (asks for your password)."""
        self.runTask("update", ["pkexec", "/usr/bin/material-update"])

    @Slot()
    def resetLook(self):
        """The whole Material OS look back for this account (no password needed)."""
        self.runTask("look", ["/usr/lib/material-os/material-look"])

    @Slot(str)
    def magisk(self, action):
        """install | remove — through pkexec (asks for your password)."""
        self.runTask("magisk", ["sh", "-c", "waydroid session stop >/dev/null 2>&1; exec pkexec /usr/lib/material-os/magisk-helper " + ("install" if action == "install" else "remove")])

    # ------------------------------------------------------------------ dual boot (GRUB)
    @Slot(result=str)
    def bootParts(self):
        """EFI partitions on this computer — the other system's is the one to pick (this one is marked)."""
        own = (sh(["findmnt", "-n", "-o", "SOURCE", "/boot/efi"]).strip()
               or sh(["findmnt", "-n", "-o", "SOURCE", "/efi"]).strip())
        ESP = "c12a7328-f81f-11d2-ba4b-00a0c93ec93b"
        out = []
        raw = sh(["lsblk", "-b", "-P", "-o", "PATH,SIZE,FSTYPE,LABEL,PARTLABEL,PARTTYPE,MOUNTPOINT"])
        for line in raw.splitlines():
            d = dict(re.findall(r'(\w+)="((?:[^"\\]|\\.)*)"', line))
            if d.get("FSTYPE", "") != "vfat" and d.get("PARTTYPE", "").lower() != ESP:
                continue
            path = d.get("PATH", "")
            out.append({"dev": path, "name": path.replace("/dev/", ""),
                        "size": human(int(d.get("SIZE") or 0)),
                        "label": d.get("LABEL") or d.get("PARTLABEL") or "",
                        "current": bool(own) and path == own})
        out.sort(key=lambda p: (p["current"], p["name"]))
        return json.dumps(out)

    @Slot(result=str)
    def bootEntries(self):
        """Entries this app has already added to the boot menu."""
        entries = []
        for f in sorted(glob.glob("/etc/material-os/dualboot/*.entry")):
            head = (read1(f).splitlines() or [""])[0]
            g = lambda k: (re.search(rf"{k}='([^']*)'", head) or [None, ""])[1]
            entries.append({"name": g("name"), "dev": g("dev"), "loader": g("loader")})
        return json.dumps(entries)

    @Slot(str, str)
    def addBoot(self, dev, name):
        """Add another system's EFI partition to GRUB — through pkexec (asks for your password)."""
        self.runTask("dualboot", ["pkexec", "/usr/lib/material-os/grub-helper", "add", dev, name])

    @Slot(str)
    def removeBoot(self, name):
        self.runTask("dualboot", ["pkexec", "/usr/lib/material-os/grub-helper", "remove", name])

    # ------------------------------------------------------------------ system
    @Slot(result=str)
    def about(self):
        osr = {}
        try:
            for line in open("/etc/os-release"):
                if "=" in line:
                    k, v = line.rstrip("\n").split("=", 1)
                    osr[k] = v.strip('"')
        except OSError:
            pass
        cpu = (re.search(r"model name\s*:\s*(.+)", open("/proc/cpuinfo").read()) or [None, "Unknown"])[1]
        mem = int(re.search(r"MemTotal:\s+(\d+)", open("/proc/meminfo").read()).group(1)) * 1024
        return json.dumps({"name": osr.get("PRETTY_NAME", "Material OS"), "version": osr.get("VERSION_ID", ""),
                           "kernel": os.uname().release, "host": os.uname().nodename,
                           "cpu": re.sub(r"\s+", " ", cpu), "memory": mem,
                           "model": read1("/sys/class/dmi/id/product_version") or read1("/sys/class/dmi/id/product_name"),
                           "vendor": read1("/sys/class/dmi/id/sys_vendor"),
                           "live": os.path.isdir("/run/live")})

    @Slot(result=str)
    def time(self):
        txt = sh(["timedatectl", "show"])
        g = lambda k: (re.search(rf"^{k}=(.*)$", txt, re.M) or [None, ""])[1]
        zones = sh(["timedatectl", "list-timezones"]).split()
        return json.dumps({"timezone": g("Timezone"), "ntp": g("NTP") == "yes", "zones": zones})

    @Slot(str)
    def setTimezone(self, tz):
        ok(["timedatectl", "set-timezone", tz])

    @Slot(bool)
    def setNtp(self, on):
        ok(["timedatectl", "set-ntp", "true" if on else "false"])


def sh_quote(s):
    return "'" + s.replace("'", "'\\''") + "'"


def read1(path):
    try:
        return open(path).read().strip()
    except OSError:
        return ""


def human(n):
    size = float(n)
    for unit in ("B", "KB", "MB", "GB", "TB"):
        if size < 1024 or unit == "TB":
            return f"{size:.0f} {unit}" if unit == "B" else f"{size:.1f} {unit}"
        size /= 1024


def dir_size(path):
    total = 0
    for root, _d, files in os.walk(path):
        for f in files:
            try:
                total += os.lstat(os.path.join(root, f)).st_size
            except OSError:
                pass
    return total
