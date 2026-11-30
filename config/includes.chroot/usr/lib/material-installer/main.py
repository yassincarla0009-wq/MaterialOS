#!/usr/bin/python3
"""Material OS installer — the window (Qt Quick, Material 3 style). Runs as the live user;
the disk work happens in backend.py, started with sudo (passwordless on the live USB).

  material-installer               open the installer
  material-installer --autostart   open it only when booted with "Install Material OS"
  material-installer --shot DIR    (development) render every page with sample data to PNGs
"""
import json
import os
import subprocess
import sys

from PySide6.QtCore import QObject, QProcess, QTimer, QUrl, Signal, Slot
from PySide6.QtGui import QFont, QGuiApplication, QIcon
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuickControls2 import QQuickStyle

HERE = os.path.dirname(os.path.abspath(__file__))
BACKEND = os.path.join(HERE, "backend.py")

GiB = 1024 ** 3
SAMPLE_PROBE = {
    "firmware": "uefi", "liveDisk": "/dev/sdb", "minRoot": 20 * GiB, "minRootManual": 15 * GiB,
    "systems": [{"device": "/dev/nvme0n1p1", "name": "Windows Boot Manager", "short": "Windows", "type": "efi"}],
    "disks": [{
        "path": "/dev/nvme0n1", "size": 1024 * GiB, "model": "Micron MTFDHBA1T0TCK", "transport": "nvme",
        "removable": False, "label": "gpt", "systems": ["Windows Boot Manager"],
        "free": [{"start": 1000 * GiB, "size": 23 * GiB}],
        "partitions": [
            {"path": "/dev/nvme0n1p1", "number": 1, "start": 1 << 20, "size": 260 << 20, "fstype": "vfat",
             "label": "SYSTEM", "type": "c12a7328-f81f-11d2-ba4b-00a0c93ec93b", "esp": True, "biosboot": False,
             "extended": False, "mounted": "", "os": "Windows Boot Manager"},
            {"path": "/dev/nvme0n1p2", "number": 2, "start": 261 << 20, "size": 16 << 20, "fstype": "",
             "label": "", "type": "e3c9e316-0b5c-4db8-817d-f92df00215ae", "esp": False, "biosboot": False,
             "extended": False, "mounted": "", "os": ""},
            {"path": "/dev/nvme0n1p3", "number": 3, "start": 277 << 20, "size": 999 * GiB, "fstype": "ntfs",
             "label": "Windows", "type": "ebd0a0a2-b9e5-4433-87c0-68b6b72699c7", "esp": False, "biosboot": False,
             "extended": False, "mounted": "", "os": "",
             "shrink": {"minSize": 310 * GiB, "maxFree": 689 * GiB}},
        ],
    }],
}


class Installer(QObject):
    probed = Signal(str)
    progress = Signal(int, str)
    logLine = Signal(str)
    finished = Signal(bool, str, str)   # ok, message, detail

    def __init__(self, sample=False):
        super().__init__()
        self.sample = sample
        self.proc = None
        self._buf = b""
        self._error = None

    def _cmd(self, *args):
        if os.geteuid() == 0:
            return ["/usr/bin/python3", BACKEND, *args]
        return ["sudo", "-n", "/usr/bin/python3", BACKEND, *args]

    @Slot()
    def probe(self):
        if self.sample:
            QTimer.singleShot(50, lambda: self.probed.emit(json.dumps(SAMPLE_PROBE)))
            return
        p = QProcess(self)

        def done(code, _status):
            data = bytes(p.readAllStandardOutput()).decode(errors="replace").strip()
            err = bytes(p.readAllStandardError()).decode(errors="replace").strip()
            if not data:
                data = json.dumps({"error": "Couldn't read your disks.", "detail": err})
            self.probed.emit(data)
        p.finished.connect(done)
        cmd = self._cmd("probe")
        p.start(cmd[0], cmd[1:])

    @Slot(str)
    def install(self, plan_json):
        self._error = None
        self._buf = b""
        self.proc = QProcess(self)
        self.proc.readyReadStandardOutput.connect(self._read)
        self.proc.readyReadStandardError.connect(
            lambda: self.logLine.emit(bytes(self.proc.readAllStandardError()).decode(errors="replace").rstrip()))
        self.proc.finished.connect(self._done)
        cmd = self._cmd("install")
        self.proc.start(cmd[0], cmd[1:])
        self.proc.write(plan_json.encode())
        self.proc.closeWriteChannel()

    def _read(self):
        self._buf += bytes(self.proc.readAllStandardOutput())
        while b"\n" in self._buf:
            line, self._buf = self._buf.split(b"\n", 1)
            try:
                msg = json.loads(line)
            except ValueError:
                self.logLine.emit(line.decode(errors="replace"))
                continue
            if "log" in msg:
                self.logLine.emit(msg["log"])
            if "progress" in msg:
                self.progress.emit(int(msg["progress"]), msg.get("step", ""))
            if "error" in msg:
                self._error = (msg["error"], msg.get("detail", ""))

    def _done(self, code, _status):
        self._read()
        if code == 0 and not self._error:
            self.finished.emit(True, "", "")
        else:
            msg, detail = self._error or ("The installer stopped unexpectedly.", f"exit code {code}")
            self.finished.emit(False, msg, detail)

    @Slot(result="QVariantList")
    def timezones(self):
        try:
            zones = subprocess.run(["timedatectl", "list-timezones"], text=True,
                                   capture_output=True, timeout=5).stdout.split()
        except (OSError, subprocess.SubprocessError):
            zones = []
        if not zones:
            base = "/usr/share/zoneinfo"
            for root, _dirs, files in os.walk(base):
                rel = os.path.relpath(root, base)
                if rel.split(os.sep)[0] in ("Africa", "America", "Antarctica", "Asia", "Atlantic",
                                            "Australia", "Europe", "Indian", "Pacific"):
                    zones += [os.path.join(rel, f) for f in files]
            zones = sorted(zones) + ["UTC"]
        return zones or ["UTC"]

    @Slot(result=str)
    def currentTimezone(self):
        try:
            return open("/etc/timezone").read().strip() or "UTC"
        except OSError:
            link = os.path.realpath("/etc/localtime")
            return link.split("zoneinfo/", 1)[1] if "zoneinfo/" in link else "UTC"

    @Slot()
    def reboot(self):
        subprocess.Popen(["systemctl", "reboot"])

    @Slot()
    def quit(self):
        QGuiApplication.quit()


def main():
    args = sys.argv[1:]
    if "--autostart" in args:
        cmdline = open("/proc/cmdline").read().split()
        if "material.install=1" not in cmdline or not os.path.isdir("/run/live"):
            return 0
    shot_dir = args[args.index("--shot") + 1] if "--shot" in args else None

    os.environ["QT_QUICK_CONTROLS_STYLE"] = "Material"   # Plasma forces Breeze otherwise
    QQuickStyle.setStyle("Material")
    app = QGuiApplication(sys.argv)
    app.setApplicationName("Install Material OS")
    app.setDesktopFileName("material-installer")
    app.setWindowIcon(QIcon.fromTheme("system-software-install"))
    app.setFont(QFont("Roboto", 11))

    backend = Installer(sample=bool(shot_dir))
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("installer", backend)
    engine.rootContext().setContextProperty("autostarted", "--autostart" in args)
    engine.load(QUrl.fromLocalFile(os.path.join(HERE, "Main.qml")))
    if not engine.rootObjects():
        return 1
    win = engine.rootObjects()[0]

    if shot_dir:
        os.makedirs(shot_dir, exist_ok=True)
        pages = win.property("shotPages").toVariant() if hasattr(win.property("shotPages"), "toVariant") \
            else win.property("shotPages")
        queue = list(pages)

        def next_shot():
            if not queue:
                app.quit()
                return
            name = queue.pop(0)
            win.setProperty("shotState", name)
            QTimer.singleShot(600, lambda: (win.grabWindow().save(os.path.join(shot_dir, name + ".png")),
                                            print("shot", name), next_shot()))
        QTimer.singleShot(800, next_shot)
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
