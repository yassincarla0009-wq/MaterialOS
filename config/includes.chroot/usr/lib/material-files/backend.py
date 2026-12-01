"""Material Files — backend: places, drives, icons, opening files, file operations, trash,
clipboard (shared with other apps through text/uri-list), Material You colors."""
import json
import os
import shutil
import subprocess
import time
import urllib.parse

from PySide6.QtCore import QFileSystemWatcher, QMimeData, QMimeDatabase, QObject, QProcess, QTimer, QUrl, Signal, Slot
from PySide6.QtGui import QGuiApplication

HOME = os.path.expanduser("~")
TRASH = os.path.join(os.environ.get("XDG_DATA_HOME", os.path.join(HOME, ".local/share")), "Trash")
COLORS = os.path.join(HOME, ".config/material-os/colors.json")


def detach(argv):
    try:
        subprocess.Popen(argv, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        return True
    except OSError:
        return False


def user_dir(key, fallback):
    try:
        out = subprocess.run(["xdg-user-dir", key], text=True, capture_output=True, timeout=3).stdout.strip()
        if out and out != HOME:
            return out
    except (OSError, subprocess.SubprocessError):
        pass
    return os.path.join(HOME, fallback)


def unique_name(folder, name):
    """name, or 'name (2)' etc. when it already exists in folder."""
    if not os.path.lexists(os.path.join(folder, name)):
        return name
    stem, ext = os.path.splitext(name)
    if os.path.isdir(os.path.join(folder, name)):
        stem, ext = name, ""
    n = 2
    while os.path.lexists(os.path.join(folder, f"{stem} ({n}){ext}")):
        n += 1
    return f"{stem} ({n}){ext}"


class Backend(QObject):
    colorsChanged = Signal(str)
    opDone = Signal(str, bool, str)        # operation, ok, message
    drivesChanged = Signal()

    def __init__(self):
        super().__init__()
        self._mime = QMimeDatabase()
        self._icons = {}
        os.makedirs(os.path.dirname(COLORS), exist_ok=True)
        self._watch = QFileSystemWatcher([os.path.dirname(COLORS)])
        self._watch.directoryChanged.connect(lambda _p: QTimer.singleShot(150, lambda: self.colorsChanged.emit(self.colors())))
        if os.path.isdir("/media"):
            self._mounts = QFileSystemWatcher(["/media", f"/media/{os.environ.get('USER', '')}"])
            self._mounts.directoryChanged.connect(lambda _p: self.drivesChanged.emit())

    # ------------------------------------------------------------ colors
    @Slot(result=str)
    def colors(self):
        try:
            return open(COLORS).read()
        except OSError:
            return "{}"

    # ------------------------------------------------------------ places & drives
    @Slot(result=str)
    def places(self):
        items = [("Home", HOME, "user-home")]
        for key, fallback, icon in [("DESKTOP", "Desktop", "user-desktop"), ("DOCUMENTS", "Documents", "folder-documents"),
                                    ("DOWNLOAD", "Downloads", "folder-download"), ("PICTURES", "Pictures", "folder-pictures"),
                                    ("MUSIC", "Music", "folder-music"), ("VIDEOS", "Videos", "folder-videos")]:
            path = user_dir(key, fallback)
            if os.path.isdir(path):
                items.append((os.path.basename(path), path, icon))
        items.append(("Trash", os.path.join(TRASH, "files"), "user-trash"))
        return json.dumps([{"name": n, "path": p, "icon": i} for n, p, i in items])

    @Slot(result=str)
    def drives(self):
        try:
            data = json.loads(subprocess.run(
                ["lsblk", "-J", "-b", "-o", "PATH,LABEL,MOUNTPOINT,RM,HOTPLUG,SIZE,TYPE,FSTYPE"],
                text=True, capture_output=True, timeout=5).stdout)
        except (OSError, ValueError, subprocess.SubprocessError):
            return "[]"
        out = []

        def walk(devs):
            for d in devs:
                walk(d.get("children") or [])
                if d.get("type") not in ("part", "disk") or not d.get("fstype") or d.get("fstype") in ("swap", "squashfs", "iso9660") \
                        or int(d.get("size") or 0) < 64_000_000:
                    continue
                mp = d.get("mountpoint") or ""
                if mp in ("/", "/boot", "/boot/efi", "/home") or mp.startswith(("/run/live", "/snap")):
                    continue
                removable = bool(d.get("rm") or d.get("hotplug"))
                if not removable and not mp:
                    continue                     # internal partitions only once mounted (e.g. Windows)
                gb = int(d["size"]) / 1e9
                pretty = f"{gb:.0f} GB" if gb >= 10 else f"{gb:.1f} GB" if gb >= 1 else f"{int(d['size']) // 1_000_000} MB"
                out.append({"device": d["path"], "name": d.get("label") or f"{pretty} drive",
                            "mounted": mp, "removable": removable, "size": d["size"],
                            "icon": "drive-removable-media-usb" if removable else "drive-harddisk"})
        walk(data.get("blockdevices", []))
        return json.dumps(out)

    @Slot(str, result=str)
    def mount(self, device):
        # A Windows drive that wasn't shut down or ejected cleanly can't be written safely: open it read-only.
        msg = ""
        for extra in ([], ["-o", "ro"]):
            try:
                r = subprocess.run(["udisksctl", "mount", "-b", device, *extra], text=True, capture_output=True, timeout=60)
            except (OSError, subprocess.SubprocessError):
                self.opDone.emit("mount", False, "The drive isn't responding. Unplug it and try again")
                return ""
            # "Mounted /dev/sdb1 at /media/user/LABEL"
            if r.returncode == 0 and " at " in r.stdout:
                if extra:
                    self.opDone.emit("mount", True, "Opened read-only: it wasn't ejected safely, or it has errors")
                return r.stdout.strip().split(" at ", 1)[1].removesuffix(".")
            msg = msg or (r.stderr or r.stdout).strip()
            if "NotAuthorized" in msg:
                break
        self.opDone.emit("mount", False, msg.splitlines()[-1][-160:] if msg else "Couldn't open the drive")
        return ""

    @Slot(str)
    def eject(self, device):
        ok = subprocess.run(["udisksctl", "unmount", "-b", device], capture_output=True).returncode == 0
        subprocess.run(["udisksctl", "power-off", "-b", device], capture_output=True)
        self.opDone.emit("eject", ok, "Safe to remove" if ok else "Close files on the drive, then try again")
        self.drivesChanged.emit()

    # ------------------------------------------------------------ icons & info
    @Slot(str, result=str)
    def iconFor(self, path):
        if os.path.isdir(path):
            return "folder"
        ext = os.path.splitext(path)[1].lower()
        if ext in self._icons:
            return self._icons[ext]
        m = self._mime.mimeTypeForFile(path)
        icon = m.iconName() or m.genericIconName() or "text-x-generic"
        self._icons[ext] = icon
        return icon

    @Slot(str, result=str)
    def kind(self, path):
        if os.path.isdir(path):
            return "Folder"
        return self._mime.mimeTypeForFile(path).comment() or "File"

    @Slot(str, result=str)
    def freeSpace(self, path):
        try:
            u = shutil.disk_usage(path)
            return json.dumps({"free": u.free, "total": u.total})
        except OSError:
            return "{}"

    # ------------------------------------------------------------ opening
    @Slot(str)
    def open(self, path):
        detach(["xdg-open", path])

    @Slot(str)
    def openWith(self, path):
        detach(["kioclient", "openWith", path]) or detach(["xdg-open", path])

    @Slot(str)
    def terminalHere(self, folder):
        detach(["material-terminal", "--workdir", folder])

    # ------------------------------------------------------------ file operations
    @Slot(str, str, result=str)
    def newFolder(self, folder, name):
        name = unique_name(folder, (name or "New folder").replace("/", "-"))
        try:
            os.mkdir(os.path.join(folder, name))
            return name
        except OSError as e:
            self.opDone.emit("new-folder", False, e.strerror)
            return ""

    @Slot(str, str, result=bool)
    def rename(self, path, new_name):
        new_name = new_name.strip().replace("/", "-")
        target = os.path.join(os.path.dirname(path), new_name)
        if not new_name or target == path:
            return False
        if os.path.lexists(target):
            self.opDone.emit("rename", False, f"“{new_name}” already exists here")
            return False
        try:
            os.rename(path, target)
            return True
        except OSError as e:
            self.opDone.emit("rename", False, e.strerror)
            return False

    @Slot("QVariantList", str, bool)
    def paste(self, paths, dest, move):
        """Copy or move paths into dest, in the background (cp/mv), then opDone."""
        argv = ["mv" if move else "cp"] + ([] if move else ["-a"])
        pairs = []
        for p in paths:
            name = os.path.basename(p.rstrip("/"))
            if os.path.dirname(p.rstrip("/")) == dest.rstrip("/"):
                if move:
                    continue                     # moving onto itself: nothing to do
                name = unique_name(dest, name)   # copy into the same folder: "name (2)"
            else:
                name = unique_name(dest, name)
            pairs.append((p, os.path.join(dest, name)))
        if not pairs:
            return
        script = " && ".join(f"{argv[0]} {' '.join(argv[1:])} -- {sh_quote(s)} {sh_quote(d)}" for s, d in pairs)
        proc = QProcess(self)
        n = len(pairs)
        proc.finished.connect(lambda code, _st: self.opDone.emit(
            "paste", code == 0, (f"Moved {n} item" if move else f"Copied {n} item") + ("s" if n > 1 else "")
            if code == 0 else bytes(proc.readAllStandardError()).decode(errors="replace").strip()[-200:]))
        proc.start("sh", ["-c", script])

    @Slot("QVariantList")
    def trash(self, paths):
        """Move to the freedesktop Trash (shared with Dolphin and the desktop)."""
        files, info = os.path.join(TRASH, "files"), os.path.join(TRASH, "info")
        os.makedirs(files, exist_ok=True)
        os.makedirs(info, exist_ok=True)
        done, failed = 0, 0
        for p in paths:
            p = p.rstrip("/")
            name = unique_name(files, os.path.basename(p))
            try:
                with open(os.path.join(info, name + ".trashinfo"), "w") as f:
                    f.write("[Trash Info]\nPath=%s\nDeletionDate=%s\n"
                            % (urllib.parse.quote(p), time.strftime("%Y-%m-%dT%H:%M:%S")))
                shutil.move(p, os.path.join(files, name))
                done += 1
            except OSError:
                failed += 1
                try:
                    os.remove(os.path.join(info, name + ".trashinfo"))
                except OSError:
                    pass
        self.opDone.emit("trash", failed == 0,
                         f"Moved {done} item{'s' if done != 1 else ''} to Trash" if not failed else f"{failed} item(s) couldn't be moved to Trash")

    @Slot("QVariantList")
    def restore(self, names):
        for name in names:
            name = os.path.basename(name)
            infof = os.path.join(TRASH, "info", name + ".trashinfo")
            try:
                orig = next(urllib.parse.unquote(l.split("=", 1)[1].strip()) for l in open(infof) if l.startswith("Path="))
                os.makedirs(os.path.dirname(orig), exist_ok=True)
                target = os.path.join(os.path.dirname(orig), unique_name(os.path.dirname(orig), os.path.basename(orig)))
                shutil.move(os.path.join(TRASH, "files", name), target)
                os.remove(infof)
            except (OSError, StopIteration):
                self.opDone.emit("restore", False, f"Couldn't restore {name}")
                return
        self.opDone.emit("restore", True, "Restored")

    @Slot("QVariantList")
    def deleteForever(self, paths):
        for p in paths:
            try:
                if os.path.isdir(p) and not os.path.islink(p):
                    shutil.rmtree(p)
                else:
                    os.remove(p)
                if p.startswith(os.path.join(TRASH, "files")):
                    try:
                        os.remove(os.path.join(TRASH, "info", os.path.basename(p) + ".trashinfo"))
                    except OSError:
                        pass
            except OSError as e:
                self.opDone.emit("delete", False, e.strerror)
                return
        self.opDone.emit("delete", True, "Deleted")

    @Slot()
    def emptyTrash(self):
        for d in ("files", "info"):
            shutil.rmtree(os.path.join(TRASH, d), ignore_errors=True)
            os.makedirs(os.path.join(TRASH, d), exist_ok=True)
        self.opDone.emit("empty-trash", True, "Trash emptied")

    # ------------------------------------------------------------ clipboard (shared with other apps)
    @Slot("QVariantList", bool)
    def setClipboard(self, paths, cut):
        md = QMimeData()
        md.setUrls([QUrl.fromLocalFile(p) for p in paths])
        md.setText("\n".join(paths))
        md.setData("application/x-kde-cutselection", b"1" if cut else b"0")
        QGuiApplication.clipboard().setMimeData(md)

    @Slot(result=str)
    def clipboard(self):
        md = QGuiApplication.clipboard().mimeData()
        if not md or not md.hasUrls():
            return json.dumps({"paths": [], "cut": False})
        paths = [u.toLocalFile() for u in md.urls() if u.isLocalFile()]
        cut = bytes(md.data("application/x-kde-cutselection")).strip() == b"1"
        return json.dumps({"paths": paths, "cut": cut})

    @Slot(str)
    def copyText(self, text):
        QGuiApplication.clipboard().setText(text)

    # ------------------------------------------------------------ folder size (for the details panel)
    @Slot(str, result=str)
    def details(self, path):
        try:
            st = os.stat(path)
        except OSError:
            return "{}"
        size, count = st.st_size, 0
        if os.path.isdir(path):
            size, deadline = 0, time.time() + 1.5
            for root, dirs, files in os.walk(path):
                count += len(files) + len(dirs)
                for f in files:
                    try:
                        size += os.lstat(os.path.join(root, f)).st_size
                    except OSError:
                        pass
                if time.time() > deadline:
                    break
        return json.dumps({"size": size, "count": count, "modified": st.st_mtime * 1000,
                           "kind": self.kind(path), "path": path})


def sh_quote(s):
    return "'" + s.replace("'", "'\\''") + "'"
