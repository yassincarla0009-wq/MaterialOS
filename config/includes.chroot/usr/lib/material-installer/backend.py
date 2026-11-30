#!/usr/bin/python3
"""Material OS installer backend. Runs as root (the UI starts it with sudo).

  backend.py probe            -> prints one JSON object: firmware, disks, partitions, free space,
                                 installed systems, what can be shrunk
  backend.py install < plan   -> reads a JSON plan on stdin, prints JSON lines:
                                 {"progress": 0-100, "step": "..."} / {"log": "..."} /
                                 {"error": "...", "detail": "..."} / {"done": true}

Testing outside a live USB: MOS_SQUASHFS=<filesystem.squashfs> MOS_TARGET=<dir> MOS_NO_EFIVARS=1
  MOS_FIRMWARE=uefi|bios (pretend) MOS_ONLY_DISK=/dev/loopN (look at that disk only, loops allowed)
"""
import glob
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time

MiB = 1024 * 1024
GiB = 1024 * MiB
MIN_ROOT = 20 * GiB          # smallest Material OS partition we create automatically
MIN_ROOT_MANUAL = 15 * GiB   # smallest "/" accepted in manual mode
KEEP_FREE_IN_OTHER_OS = 10 * GiB
TARGET = os.environ.get("MOS_TARGET", "/target")

GPT_TYPES = {
    "linux": "0FC63DAF-8483-4772-8E79-3D69D8477DE4",
    "esp": "C12A7328-F81F-11D2-BA4B-00A0C93EC93B",
    "swap": "0657FD6D-A4AB-43C4-84E5-0933C84B4F4F",
    "biosboot": "21686148-6449-6E6F-744E-656564454649",
}
DOS_TYPES = {"linux": "83", "esp": "ef", "swap": "82"}
ESP_GPT = GPT_TYPES["esp"].lower()
BIOSBOOT_GPT = GPT_TYPES["biosboot"].lower()

MODE = "probe"


class Fail(Exception):
    def __init__(self, msg, detail=""):
        super().__init__(msg)
        self.detail = detail


# ---------------------------------------------------------------- output helpers
def emit(obj):
    if MODE == "install":
        sys.stdout.write(json.dumps(obj) + "\n")
        sys.stdout.flush()


def log(text):
    if MODE == "install":
        emit({"log": text})
    else:
        sys.stderr.write(text + "\n")


def step(text, pct):
    log("== " + text)
    emit({"progress": pct, "step": text})


def run(cmd, input=None, check=True, quiet=False):
    """Run a command (list). Logs it and its output; raises Fail on error."""
    if not quiet:
        log("$ " + " ".join(cmd))
    p = subprocess.run(cmd, input=input, text=True, capture_output=True)
    out = ((p.stdout or "") + (p.stderr or "")).strip()
    if out and not quiet:
        log(out[-3000:])
    if check and p.returncode != 0:
        raise Fail(f"'{os.path.basename(cmd[0])}' failed (exit {p.returncode})", out[-3000:])
    return p


def out(cmd):
    return subprocess.run(cmd, text=True, capture_output=True).stdout.strip()


# ---------------------------------------------------------------- disk facts
def firmware():
    if os.environ.get("MOS_FIRMWARE") in ("uefi", "bios"):
        return os.environ["MOS_FIRMWARE"]
    return "uefi" if os.path.isdir("/sys/firmware/efi") else "bios"


def live_disk():
    """The USB stick (or DVD) we booted from, so we never offer to install onto it."""
    src = out(["findmnt", "-no", "SOURCE", "/run/live/medium"])
    if not src.startswith("/dev/"):
        return None
    parent = out(["lsblk", "-no", "PKNAME", src]).splitlines()
    return "/dev/" + parent[0] if parent and parent[0] else src


def sector_size(disk):
    try:
        return int(out(["blockdev", "--getss", disk]))
    except ValueError:
        return 512


def disk_bytes(disk):
    return int(out(["blockdev", "--getsize64", disk]))


def table(disk):
    p = subprocess.run(["sfdisk", "-J", disk], text=True, capture_output=True)
    if p.returncode != 0 or not p.stdout.strip():
        return None
    return json.loads(p.stdout)["partitiontable"]


def part_number(node):
    m = re.search(r"(\d+)$", node)
    return int(m.group(1))


def fs_info():
    """Filesystem facts for every block device, keyed by path."""
    data = json.loads(out(["lsblk", "-J", "-b", "-o",
                           "PATH,FSTYPE,LABEL,PARTLABEL,MOUNTPOINT,SIZE,TYPE,PARTTYPE"]) or '{"blockdevices":[]}')
    res = {}

    def walk(items):
        for d in items:
            res[d["path"]] = d
            walk(d.get("children") or [])
    walk(data["blockdevices"])
    return res


def gaps(disk, t=None):
    """Unpartitioned space on a disk as [{start, size}] in bytes, 1 MiB aligned, >= 16 MiB."""
    ss = sector_size(disk)
    total = disk_bytes(disk) // ss
    align = MiB // ss
    if t is None:
        t = table(disk)
    if t is None:
        return [{"start": MiB, "size": (total - 2 * align) * ss}]
    first = max(int(t.get("firstlba", align)), align)
    last = int(t.get("lastlba", total - 1))
    res = []

    def add(a, b):  # sectors, inclusive
        a = -(-a // align) * align
        b_excl = ((b + 1) // align) * align
        if b_excl - a >= 16 * MiB // ss:
            res.append({"start": a * ss, "size": (b_excl - a) * ss})

    cur = first
    for p in sorted(t.get("partitions", []), key=lambda p: p["start"]):
        if p["start"] > cur:
            add(cur, p["start"] - 1)
        cur = max(cur, p["start"] + p["size"])
    add(cur, last)
    return res


def shrink_info(node, fstype):
    """How small an existing filesystem can get. Returns (min_bytes, reason_if_not_possible)."""
    if fstype == "ntfs":
        p = subprocess.run(["ntfsresize", "--info", "--no-action", node], text=True, capture_output=True)
        txt = p.stdout + p.stderr
        m = re.search(r"You might resize at (\d+) bytes", txt)
        if m:
            return int(m.group(1)), None
        if "hibernat" in txt.lower() or "unsafe state" in txt.lower() or "fast restart" in txt.lower():
            return None, ("Windows didn't fully shut down (Fast Startup). In Windows: Control Panel > Power "
                          "Options > uncheck 'Turn on fast startup', then Shut down and try again.")
        if "inconsistent" in txt.lower() or "chkdsk" in txt.lower():
            return None, "Windows needs to check this drive first: run 'chkdsk /f C:' in Windows, then try again."
        return None, "This Windows drive can't be resized from here: " + txt.strip().splitlines()[-1][:200] if txt.strip() else "unknown error"
    if fstype in ("ext4", "ext3", "ext2"):
        p = subprocess.run(["resize2fs", "-P", node], text=True, capture_output=True)
        m = re.search(r"minimum size of the filesystem:\s*(\d+)", p.stdout + p.stderr)
        bs = re.search(r"Block size:\s*(\d+)", out(["tune2fs", "-l", node]))
        if m and bs:
            return int(m.group(1)) * int(bs.group(1)), None
        return None, "couldn't measure this Linux partition"
    if fstype == "BitLocker":
        return None, ("This drive is encrypted with BitLocker. Shrink it from Windows instead "
                      "(Disk Management > right-click C: > Shrink Volume), then choose 'Install in free space'.")
    return None, f"{fstype or 'unknown'} partitions can't be shrunk"


def os_prober():
    """Installed systems, e.g. [{'device': '/dev/nvme0n1p1', 'name': 'Windows Boot Manager', 'type': 'efi'}]"""
    res = []
    if not shutil.which("os-prober"):
        return res
    for line in out(["os-prober"]).splitlines():
        parts = line.split(":")
        if len(parts) >= 4:
            dev = parts[0].split("@")[0]
            res.append({"device": dev, "name": parts[1] or parts[2], "short": parts[2], "type": parts[3]})
    return res


def parent_disk(node):
    pk = out(["lsblk", "-no", "PKNAME", node]).splitlines()
    return "/dev/" + pk[0] if pk and pk[0] else None


def probe():
    fw = firmware()
    live = live_disk()
    info = fs_info()
    systems = os_prober()
    disks = []
    for d in json.loads(out(["lsblk", "-J", "-b", "-d", "-o", "PATH,SIZE,TYPE,MODEL,TRAN,RM,RO"]))["blockdevices"]:
        only = os.environ.get("MOS_ONLY_DISK")
        if only:
            if d["path"] != only:
                continue
        elif d["type"] != "disk" or d.get("ro") in (True, "1", 1) or d["path"] == live                 or re.match(r"/dev/(zram|loop|sr|ram)", d["path"]):
            continue
        if int(d["size"]) < 8 * GiB:
            continue
        disk = d["path"]
        t = table(disk)
        parts = []
        for p in (t or {}).get("partitions", []):
            node = p["node"]
            fi = info.get(node, {})
            ss = sector_size(disk)
            ptype = str(p.get("type", "")).lower()
            entry = {
                "path": node, "number": part_number(node),
                "start": p["start"] * ss, "size": p["size"] * ss,
                "fstype": fi.get("fstype") or "", "label": fi.get("label") or fi.get("partlabel") or "",
                "type": ptype,
                "esp": ptype in (ESP_GPT, "ef"),
                "biosboot": ptype == BIOSBOOT_GPT,
                "extended": ptype in ("5", "f", "85"),
                "mounted": fi.get("mountpoint") or "",
                "os": next((s["name"] for s in systems if s["device"] == node), ""),
            }
            if entry["fstype"] in ("ntfs", "ext4", "ext3", "ext2", "BitLocker") and entry["size"] >= MIN_ROOT + 5 * GiB:
                mn, why = shrink_info(node, entry["fstype"])
                if mn:
                    min_keep = max(mn + KEEP_FREE_IN_OTHER_OS, 20 * GiB)
                    entry["shrink"] = {"minSize": min_keep, "maxFree": max(0, entry["size"] - min_keep)}
                else:
                    entry["shrinkBlocked"] = why
            parts.append(entry)
        # systems found on this disk (Windows on UEFI is reported on the ESP)
        on_disk = sorted({s["name"] for s in systems if parent_disk(s["device"]) == disk})
        disks.append({
            "path": disk, "size": int(d["size"]), "model": (d.get("model") or "Disk").strip(),
            "transport": d.get("tran") or "", "removable": d.get("rm") in (True, "1", 1),
            "label": (t or {}).get("label", ""), "partitions": parts, "free": gaps(disk, t),
            "systems": on_disk,
        })
    return {"firmware": fw, "liveDisk": live, "disks": disks, "systems": systems,
            "minRoot": MIN_ROOT, "minRootManual": MIN_ROOT_MANUAL}


# ---------------------------------------------------------------- partitioning
def settle():
    run(["udevadm", "settle", "--timeout=15"], check=False, quiet=True)


def reread(disk):
    settle()
    if run(["blockdev", "--rereadpt", disk], check=False, quiet=True).returncode != 0:
        run(["partx", "-u", disk], check=False, quiet=True)
        run(["partx", "-a", disk], check=False, quiet=True)
    settle()
    time.sleep(1)


def release(disk):
    """Unmount anything on the disk and stop swap there, so we can repartition it."""
    for line in out(["lsblk", "-ln", "-o", "PATH,MOUNTPOINT", disk]).splitlines():
        parts = line.split(None, 1)
        if len(parts) == 2 and parts[1].strip():
            mp = parts[1].strip()
            if mp == "[SWAP]":
                run(["swapoff", parts[0]], check=False)
            else:
                run(["umount", "-l", mp], check=False)


def wait_node(node):
    for _ in range(50):
        if os.path.exists(node):
            return node
        time.sleep(0.2)
    raise Fail(f"{node} didn't appear after partitioning")


def node_at(disk, start_sector):
    for p in table(disk)["partitions"]:
        if p["start"] == start_sector:
            return wait_node(p["node"])
    raise Fail("couldn't find the new partition")


def type_code(disk, kind):
    lab = (table(disk) or {}).get("label", "gpt")
    return (GPT_TYPES if lab == "gpt" else DOS_TYPES)[kind]


def add_partition(disk, start_b, size_b, kind):
    """Create a partition at start_b (bytes) of size_b bytes (aligned). Returns its node."""
    ss = sector_size(disk)
    align = MiB // ss
    start = -(-(start_b // ss) // align) * align
    size = (size_b // ss // align) * align
    # never run past the free gap we're in
    for g in gaps(disk):
        gs, ge = g["start"] // ss, (g["start"] + g["size"]) // ss
        if gs <= start < ge:
            size = min(size, ge - start)
    if size <= 0:
        raise Fail("not enough free space for a new partition")
    spec = f"start={start}, size={size}, type={type_code(disk, kind)}\n"
    run(["sfdisk", "--append", "--no-reread", "--wipe-partitions", "always", disk], input=spec)
    reread(disk)
    return node_at(disk, start)


def wipe_and_label(disk, label):
    release(disk)
    for line in out(["lsblk", "-ln", "-o", "PATH,TYPE", disk]).splitlines():
        path, typ = line.split()
        if typ == "part":
            run(["wipefs", "-a", path], check=False)
    run(["wipefs", "-a", disk])
    run(["sfdisk", "--wipe", "always", disk], input=f"label: {label}\n")
    reread(disk)


def esp_on(disk):
    for p in (table(disk) or {}).get("partitions", []):
        if str(p.get("type", "")).lower() in (ESP_GPT, "ef"):
            return p["node"]
    return None


def biggest_gap(disk):
    g = sorted(gaps(disk), key=lambda g: g["size"], reverse=True)
    return g[0] if g else None


def do_erase(disk, fw):
    big = disk_bytes(disk) > 2 * 1024 * GiB
    if fw == "uefi" or big:
        wipe_and_label(disk, "gpt")
        layout = []
        g = biggest_gap(disk)
        if fw == "uefi":
            esp = add_partition(disk, g["start"], 512 * MiB, "esp")
            layout.append({"dev": esp, "mount": "/boot/efi", "fs": "vfat", "format": True})
        else:
            add_partition(disk, g["start"], MiB, "biosboot")
        g = biggest_gap(disk)
        root = add_partition(disk, g["start"], g["size"], "linux")
    else:
        # legacy BIOS: plain MBR is the most compatible with old firmware
        wipe_and_label(disk, "dos")
        g = biggest_gap(disk)
        root = add_partition(disk, g["start"], g["size"], "linux")
        run(["sfdisk", "--activate", disk, str(part_number(root))])
        layout = []
    layout.insert(0, {"dev": root, "mount": "/", "fs": "ext4", "format": True})
    return layout


def shrink_partition(disk, node, new_size_b):
    ss = sector_size(disk)
    align = MiB // ss
    p = next(p for p in table(disk)["partitions"] if p["node"] == node)
    new_sectors = -(-(new_size_b // ss) // align) * align
    if new_sectors >= p["size"]:
        return
    new_bytes = new_sectors * ss
    fstype = fs_info().get(node, {}).get("fstype")
    step(f"Making room: shrinking {node} to {new_bytes // GiB} GB", 6)
    if fstype == "ntfs":
        run(["ntfsresize", "--no-action", "--size", str(new_bytes), node])
        run(["ntfsresize", "--size", str(new_bytes), node], input="y\n")
    elif fstype in ("ext4", "ext3", "ext2"):
        r = run(["e2fsck", "-f", "-y", node], check=False)
        if r.returncode >= 4:
            raise Fail("the Linux partition has errors that couldn't be fixed", r.stdout + r.stderr)
        run(["resize2fs", node, f"{new_bytes // 1024}K"])
    else:
        raise Fail(f"can't shrink a {fstype} partition")
    # shrink the partition itself to match (start and type stay the same)
    run(["sfdisk", "--no-reread", "-N", str(part_number(node)), disk], input=f",{new_sectors}\n")
    reread(disk)


def do_alongside(disk, fw, plan):
    release(disk)
    sh = plan.get("shrink")
    if sh:
        shrink_partition(disk, sh["partition"], int(sh["newSize"]))
    lab = (table(disk) or {}).get("label")
    layout = []
    g = biggest_gap(disk)
    if not g or g["size"] < MIN_ROOT:
        raise Fail("there isn't enough free space (need at least 20 GB)")
    if fw == "uefi":
        esp = esp_on(disk)
        if esp:
            layout.append({"dev": esp, "mount": "/boot/efi", "fs": "vfat", "format": False})
        else:
            esp = add_partition(disk, g["start"], 512 * MiB, "esp")
            layout.append({"dev": esp, "mount": "/boot/efi", "fs": "vfat", "format": True})
    elif lab == "gpt" and not any(str(p.get("type", "")).lower() == BIOSBOOT_GPT for p in table(disk)["partitions"]):
        add_partition(disk, g["start"], MiB, "biosboot")
    g = biggest_gap(disk)
    root = add_partition(disk, g["start"], g["size"], "linux")
    layout.insert(0, {"dev": root, "mount": "/", "fs": "ext4", "format": True})
    return layout


def do_manual(disk, fw, plan):
    m = plan["manual"]
    release(disk)
    if m.get("newTable"):
        wipe_and_label(disk, "gpt" if (fw == "uefi" or disk_bytes(disk) > 2 * 1024 * GiB) else "dos")
    else:
        nums = [str(part_number(n)) for n in m.get("deletes", [])]
        if nums:
            for n in m.get("deletes", []):
                run(["wipefs", "-a", n], check=False)
            run(["sfdisk", "--no-reread", "--delete", disk, *nums])
            reread(disk)
    layout = []
    for c in sorted(m.get("creates", []), key=lambda c: c["start"]):
        kind = {"root": "linux", "home": "linux", "esp": "esp", "swap": "swap", "biosboot": "biosboot"}[c["kind"]]
        node = add_partition(disk, int(c["start"]), int(c["size"]), kind)
        if c["kind"] == "root":
            layout.append({"dev": node, "mount": "/", "fs": "ext4", "format": True})
        elif c["kind"] == "home":
            layout.append({"dev": node, "mount": "/home", "fs": "ext4", "format": True})
        elif c["kind"] == "esp":
            layout.append({"dev": node, "mount": "/boot/efi", "fs": "vfat", "format": True})
        elif c["kind"] == "swap":
            layout.append({"dev": node, "mount": "swap", "fs": "swap", "format": True})
    for u in m.get("uses", []):
        fs = {"/boot/efi": "vfat", "swap": "swap"}.get(u["mount"], "ext4")
        layout.append({"dev": u["dev"], "mount": u["mount"], "fs": fs,
                       "format": bool(u.get("format")) or u["mount"] == "/"})
    if sum(1 for x in layout if x["mount"] == "/") != 1:
        raise Fail("manual partitioning needs exactly one partition for / (Material OS)")
    if fw == "uefi" and not any(x["mount"] == "/boot/efi" for x in layout):
        raise Fail("on UEFI you need an EFI partition (/boot/efi)")
    return layout


# ---------------------------------------------------------------- checks before anything is changed
EFI_MARKER = "material-os"      # EFI/debian/material-os: that folder was written by this installer


def look_at_esp(dev):
    """Mount an existing EFI partition read-only; return the boot folders in it and whether
    EFI/debian is ours."""
    d = tempfile.mkdtemp(prefix="mos-esp-")
    run(["mount", "-o", "ro", dev, d], quiet=True)
    try:
        efi = next((os.path.join(d, n) for n in os.listdir(d) if n.lower() == "efi"), None)
        folders = [n.lower() for n in os.listdir(efi)] if efi else []
        ours = bool(efi) and any(n.lower() == "debian" and os.path.exists(os.path.join(efi, n, EFI_MARKER))
                                 for n in os.listdir(efi))
        return folders, ours
    finally:
        run(["umount", d], check=False, quiet=True)
        os.rmdir(d)


def preflight(plan, fw, disk):
    """Refuse a bad plan while the disk is still untouched."""
    mode = plan.get("mode")
    user = plan.get("user") or {}
    if not valid_user(user.get("username")):
        raise Fail("that username isn't allowed")
    if not user.get("password") or "\n" in user["password"]:
        raise Fail("a password is required")
    if ":" in (user.get("fullName") or "") or "\n" in (user.get("fullName") or ""):
        raise Fail("your name can't contain ':'")
    squashfs()
    need = ["sfdisk", "blockdev", "partx", "wipefs", "lsblk", "blkid", "mkfs.ext4", "unsquashfs"]
    need += ["mkfs.vfat"] if fw == "uefi" else []
    need += ["efibootmgr"] if fw == "uefi" and not os.environ.get("MOS_NO_EFIVARS") else []
    missing = [t for t in need if not shutil.which(t)]
    if missing:
        raise Fail("missing tools: " + ", ".join(missing))

    t = table(disk)
    parts = {p["node"]: p for p in (t or {}).get("partitions", [])}
    info = fs_info()
    reused_esp = None
    if mode == "erase":
        pass
    elif mode == "alongside":
        sh = plan.get("shrink")
        if sh and sh["partition"] not in parts:
            raise Fail("the partition to shrink isn't on this disk")
        reused_esp = esp_on(disk) if fw == "uefi" else None
    elif mode == "manual":
        m = plan.get("manual") or {}
        creates, uses, deletes = m.get("creates", []), m.get("uses", []), m.get("deletes", [])
        for n in [u["dev"] for u in uses] + list(deletes):
            if n not in parts:
                raise Fail(f"{n} isn't a partition on {disk}")
        if m.get("newTable") and (uses or deletes):
            raise Fail("a new partition table can't keep existing partitions")
        if set(deletes) & {u["dev"] for u in uses} or len({u["dev"] for u in uses}) != len(uses):
            raise Fail("a partition is used twice, or both used and deleted")
        mounts = [{"root": "/", "home": "/home", "esp": "/boot/efi", "swap": "swap", "biosboot": "biosboot"}[c["kind"]]
                  for c in creates] + [u["mount"] for u in uses]
        if any(x not in ("/", "/home", "/boot/efi", "swap", "biosboot") for x in mounts):
            raise Fail("unknown mount point")
        for x in ("/", "/home", "/boot/efi"):
            if mounts.count(x) > 1:
                raise Fail(f"{x} is set on more than one partition")
        if "/" not in mounts:
            raise Fail("choose a partition for Material OS (/)")
        if fw == "uefi" and "/boot/efi" not in mounts:
            raise Fail("on UEFI you need an EFI partition (/boot/efi)")
        ss = sector_size(disk)
        root_size = next((int(c["size"]) for c in creates if c["kind"] == "root"), None)
        if root_size is None:
            root_size = parts[next(u["dev"] for u in uses if u["mount"] == "/")]["size"] * ss
        if root_size < MIN_ROOT_MANUAL:
            raise Fail(f"the Material OS partition needs at least {MIN_ROOT_MANUAL // GiB} GB")
        label = ("gpt" if fw == "uefi" else "dos") if m.get("newTable") else (t or {}).get("label")
        if fw == "bios" and label == "gpt" and "biosboot" not in mounts and not any(
                str(p.get("type", "")).lower() == BIOSBOOT_GPT for n, p in parts.items() if n not in deletes):
            raise Fail("legacy BIOS on a GPT disk needs a 1 MB BIOS boot partition")
        for u in uses:
            fstype = info.get(u["dev"], {}).get("fstype")
            if u["mount"] == "/boot/efi" and not u.get("format"):
                if fstype != "vfat":
                    raise Fail(f"{u['dev']} isn't an EFI (FAT) partition")
                reused_esp = u["dev"]
            if u["mount"] == "/boot/efi" and u.get("format") and fstype == "vfat":
                folders, _ = look_at_esp(u["dev"])
                if set(folders) - {"boot", "debian"}:
                    raise Fail("that EFI partition holds another system's boot files (" + ", ".join(folders)
                               + "). Keep it: turn Format off.")
            if u["mount"] == "/home" and not u.get("format") and fstype != "ext4":
                raise Fail("a kept /home has to be ext4")
            if str(parts[u["dev"]].get("type", "")).lower() in ("5", "f", "85"):
                raise Fail("an extended partition can't be used directly")
    else:
        raise Fail(f"unknown install type {mode}")

    if reused_esp:
        folders, ours = look_at_esp(reused_esp)
        if "debian" in folders and not ours:
            raise Fail("another Debian system already boots from this EFI partition, and installing would replace "
                       "its boot files. Nothing was changed.")


# ---------------------------------------------------------------- install
def uuid(dev):
    return out(["blkid", "-s", "UUID", "-o", "value", dev])


def format_and_mount(layout):
    step("Formatting", 8)
    for x in layout:
        if not x["format"]:
            continue
        if x["fs"] == "ext4":
            run(["mkfs.ext4", "-F", "-q", "-L", "MaterialOS" if x["mount"] == "/" else "home", x["dev"]])
        elif x["fs"] == "vfat":
            run(["mkfs.vfat", "-F", "32", "-n", "EFI", x["dev"]])
        elif x["fs"] == "swap":
            run(["mkswap", x["dev"]])
    os.makedirs(TARGET, exist_ok=True)
    for x in sorted((x for x in layout if x["mount"].startswith("/")), key=lambda x: x["mount"].count("/") + (x["mount"] != "/")):
        mp = TARGET + (x["mount"] if x["mount"] != "/" else "")
        os.makedirs(mp, exist_ok=True)
        run(["mount", x["dev"], mp])


def squashfs():
    for c in [os.environ.get("MOS_SQUASHFS"), "/run/live/medium/live/filesystem.squashfs",
              *glob.glob("/run/live/*/live/filesystem.squashfs")]:
        if c and os.path.exists(c):
            return c
    raise Fail("couldn't find the Material OS system image on the USB")


def copy_system():
    src = squashfs()
    step("Copying Material OS", 10)
    log(f"$ unsquashfs -f -d {TARGET} {src}")
    p = subprocess.Popen(["unsquashfs", "-f", "-percentage", "-d", TARGET, src],
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    last = -1
    tail = []
    for line in p.stdout:
        line = line.strip()
        if line.isdigit():
            pct = int(line)
            if pct != last:
                last = pct
                emit({"progress": 10 + pct * 60 // 100, "step": "Copying Material OS"})
        elif line:
            tail = (tail + [line])[-20:]
    if p.wait() != 0:
        raise Fail("copying the system failed", "\n".join(tail))


def chroot(cmd, input=None, check=True):
    return run(["chroot", TARGET, *cmd], input=input, check=check)


def bind_mounts():
    for src in ("/dev", "/proc", "/sys", "/run"):
        dst = TARGET + src
        os.makedirs(dst, exist_ok=True)
        run(["mount", "--rbind", src, dst], quiet=True)
        run(["mount", "--make-rslave", dst], quiet=True)


def write(path, text, mode=None):
    full = TARGET + path
    os.makedirs(os.path.dirname(full), exist_ok=True)
    with open(full, "w") as f:
        f.write(text)
    if mode is not None:
        os.chmod(full, mode)


def installed(pkg):
    p = subprocess.run(["chroot", TARGET, "dpkg-query", "-W", "-f=${Status}", pkg], text=True, capture_output=True)
    return p.stdout.strip() == "install ok installed"


def valid_user(u):
    return re.fullmatch(r"[a-z_][a-z0-9_-]{0,31}", u or "") and u not in ("root", "material")


def configure(plan, layout, fw):
    step("Setting up your system", 72)
    user = plan["user"]
    if not valid_user(user["username"]):
        raise Fail("that username isn't allowed")
    if not user.get("password"):
        raise Fail("a password is required")
    host = re.sub(r"[^a-zA-Z0-9-]", "-", user.get("hostname") or "material-os").strip("-")[:63] or "material-os"

    # fstab
    lines = ["# /etc/fstab — written by the Material OS installer", ""]
    for x in layout:
        u = uuid(x["dev"])
        if x["mount"] == "/":
            lines.append(f"UUID={u}  /  ext4  errors=remount-ro,noatime  0 1")
        elif x["mount"] == "/boot/efi":
            lines.append(f"UUID={u}  /boot/efi  vfat  umask=0077  0 1")
        elif x["mount"] == "swap":
            lines.append(f"UUID={u}  none  swap  sw  0 0")
        else:
            lines.append(f"UUID={u}  {x['mount']}  ext4  noatime  0 2")
    write("/etc/fstab", "\n".join(lines) + "\n")

    write("/etc/hostname", host + "\n")
    write("/etc/hosts", f"127.0.0.1\tlocalhost\n127.0.1.1\t{host}\n\n::1\tlocalhost ip6-localhost ip6-loopback\n"
                        "ff02::1\tip6-allnodes\nff02::2\tip6-allrouters\n")

    tz = plan.get("timezone") or "UTC"
    if not os.path.exists(f"{TARGET}/usr/share/zoneinfo/{tz}"):
        tz = "UTC"
    if os.path.lexists(TARGET + "/etc/localtime"):
        os.remove(TARGET + "/etc/localtime")
    os.symlink(f"/usr/share/zoneinfo/{tz}", TARGET + "/etc/localtime")
    write("/etc/timezone", tz + "\n")

    locale = plan.get("locale") or "en_US.UTF-8"
    write("/etc/locale.gen", f"{locale} UTF-8\n")
    chroot(["locale-gen"], check=False)
    write("/etc/default/locale", f"LANG={locale}\n")
    if os.path.exists("/etc/default/keyboard") and not os.environ.get("MOS_TARGET"):
        shutil.copy("/etc/default/keyboard", TARGET + "/etc/default/keyboard")

    # the live system's extras go away: live-boot/config and this installer
    step("Removing live USB tools", 76)
    for path in ("/usr/share/applications/material-installer.desktop",
                 "/etc/xdg/autostart/material-installer.desktop",
                 "/etc/skel/Desktop/material-installer.desktop",
                 "/usr/bin/material-installer"):
        if os.path.lexists(TARGET + path):
            os.remove(TARGET + path)
    shutil.rmtree(TARGET + "/usr/lib/material-installer", ignore_errors=True)
    live_pkgs = [p for p in ("live-boot", "live-boot-initramfs-tools", "live-config", "live-config-systemd",
                             "live-tools", "squashfs-tools") if installed(p)]   # Qt for Python stays: Material Settings uses it
    if live_pkgs:
        chroot(["env", "DEBIAN_FRONTEND=noninteractive", "apt-get", "purge", "-y", "-q", *live_pkgs], check=False)
        chroot(["env", "DEBIAN_FRONTEND=noninteractive", "apt-get", "autoremove", "--purge", "-y", "-q"], check=False)

    # a fresh identity for this computer
    write("/etc/machine-id", "")
    if os.path.lexists(TARGET + "/var/lib/dbus/machine-id"):
        os.remove(TARGET + "/var/lib/dbus/machine-id")
    chroot(["systemd-machine-id-setup"], check=False)

    # the user
    step("Creating your account", 80)
    groups_present = {l.split(":")[0] for l in open(TARGET + "/etc/group")}
    groups = [g for g in ("sudo", "audio", "video", "plugdev", "netdev", "bluetooth", "lpadmin", "render", "input")
              if g in groups_present]
    shell = "/usr/bin/fish" if os.path.exists(TARGET + "/usr/bin/fish") else "/bin/bash"
    chroot(["useradd", "-m", "-s", shell, "-c", user.get("fullName", ""),
            "-G", ",".join(groups), user["username"]])
    chroot(["chpasswd"], input=f"{user['username']}:{user['password']}\n")
    chroot(["passwd", "-l", "root"], check=False)
    if user.get("autologin"):
        write("/etc/sddm.conf.d/20-autologin.conf",
              f"[Autologin]\nUser={user['username']}\nSession=plasma.desktop\nRelogin=false\n")

    # Windows keeps the hardware clock in local time; match it so the clock is right in both
    if any("windows" in s["name"].lower() for s in os_prober()):
        write("/etc/adjtime", "0.0 0 0.0\n0\nLOCAL\n")

    step("Preparing startup files", 84)
    chroot(["update-initramfs", "-u", "-k", "all"])


GRUB_DEFAULT = """# Written by the Material OS installer. Run 'sudo update-grub' after changing this file.
GRUB_DEFAULT=0
GRUB_TIMEOUT={timeout}
GRUB_TIMEOUT_STYLE={style}
GRUB_DISTRIBUTOR="Material OS"
GRUB_CMDLINE_LINUX_DEFAULT="quiet splash"
GRUB_CMDLINE_LINUX=""
GRUB_DISABLE_OS_PROBER=false
GRUB_GFXMODE=auto
GRUB_THEME={theme}
"""

KERNEL_HOOK = """#!/bin/sh
# Material OS: refresh the boot menu after kernel updates (we ship the grub *-bin packages)
command -v grub-mkconfig >/dev/null && [ -d /boot/grub ] && grub-mkconfig -o /boot/grub/grub.cfg
exit 0
"""


def bootloader(fw, disk, layout, plan):
    step("Installing the boot menu", 88)
    backup = TARGET + "/var/backups/material-os-install"
    os.makedirs(backup, exist_ok=True)
    if fw == "uefi":
        if os.path.isdir(TARGET + "/boot/efi/EFI"):
            shutil.copytree(TARGET + "/boot/efi/EFI", backup + "/EFI", dirs_exist_ok=True)
    else:
        with open(disk, "rb") as d, open(backup + "/first-megabyte.img", "wb") as f:
            f.write(d.read(MiB))
    others = [s for s in os_prober() if parent_disk(s["device"])]
    theme_src = next((p for p in (os.environ.get("MOS_GRUB_THEME", ""), "/run/live/medium/boot/grub/live-theme")
                      if p and os.path.isdir(p)), None)
    theme = ""
    if theme_src:
        dst = TARGET + "/boot/grub/themes/material"
        shutil.copytree(theme_src, dst, dirs_exist_ok=True)
        theme = "/boot/grub/themes/material/theme.txt"
    write("/etc/default/grub", GRUB_DEFAULT.format(
        timeout=10 if others else 2, style="menu" if others else "hidden", theme=theme))
    write("/etc/kernel/postinst.d/zz-material-update-grub", KERNEL_HOOK, 0o755)
    write("/etc/kernel/postrm.d/zz-material-update-grub", KERNEL_HOOK, 0o755)

    if fw == "uefi":
        # Secure Boot: shim + Debian's signed GRUB. The signed GRUB looks for its config in
        # \\EFI\\debian, so that folder name stays; the firmware menu entry says "Material OS".
        args = ["grub-install", "--target=x86_64-efi", "--efi-directory=/boot/efi",
                "--bootloader-id=debian", "--uefi-secure-boot", "--no-nvram"]
        chroot(args)
        write("/boot/efi/EFI/debian/" + EFI_MARKER, "written by the Material OS installer\n")
        chroot(["grub-mkconfig", "-o", "/boot/grub/grub.cfg"])
        if plan["mode"] == "erase":
            chroot(args + ["--removable"])   # fallback path for picky firmware
        esp = next(x["dev"] for x in layout if x["mount"] == "/boot/efi")
        efi_file = "shimx64.efi" if os.path.exists(TARGET + "/boot/efi/EFI/debian/shimx64.efi") else "grubx64.efi"
        if os.path.isdir("/sys/firmware/efi/efivars") and not os.environ.get("MOS_NO_EFIVARS"):
            for line in out(["efibootmgr"]).splitlines():
                m = re.match(r"Boot([0-9A-Fa-f]{4})\*?\s+Material OS", line)
                if m:
                    run(["efibootmgr", "-q", "-b", m.group(1), "-B"], check=False)
            run(["efibootmgr", "-q", "-c", "-d", parent_disk(esp), "-p", str(part_number(esp)),
                 "-L", "Material OS", "-l", f"\\EFI\\debian\\{efi_file}"])
    else:
        chroot(["grub-install", "--target=i386-pc", disk])
        chroot(["grub-mkconfig", "-o", "/boot/grub/grub.cfg"])


def unmount_all():
    run(["sync"], check=False, quiet=True)
    if os.path.ismount(TARGET):
        run(["umount", "-R", TARGET], check=False, quiet=True)
        if os.path.ismount(TARGET):
            run(["umount", "-R", "-l", TARGET], check=False, quiet=True)


def install(plan):
    fw = firmware()
    disk = plan["disk"]
    if not os.path.exists(disk):
        raise Fail(f"{disk} isn't there anymore")
    if disk == live_disk():
        raise Fail("that's the USB stick Material OS is running from")
    step("Checking everything first", 1)
    unmount_all()
    preflight(plan, fw, disk)
    step("Preparing the disk", 2)
    mode = plan["mode"]
    if mode == "erase":
        layout = do_erase(disk, fw)
    elif mode == "alongside":
        layout = do_alongside(disk, fw, plan)
    elif mode == "manual":
        layout = do_manual(disk, fw, plan)
    else:
        raise Fail(f"unknown install type {mode}")
    log("layout: " + json.dumps(layout))
    format_and_mount(layout)
    copy_system()
    bind_mounts()
    configure(plan, layout, fw)
    bootloader(fw, disk, layout, plan)
    step("Finishing", 98)
    unmount_all()
    emit({"progress": 100, "step": "Done"})
    emit({"done": True})


def main():
    global MODE
    if os.geteuid() != 0:
        print(json.dumps({"error": "the installer backend must run as root"}))
        sys.exit(1)
    MODE = sys.argv[1] if len(sys.argv) > 1 else "probe"
    try:
        if MODE == "probe":
            print(json.dumps(probe()))
        elif MODE == "install":
            install(json.loads(sys.stdin.read()))
        else:
            raise Fail("usage: backend.py probe | install < plan.json")
    except Fail as e:
        if MODE == "install":
            emit({"error": str(e), "detail": e.detail})
            unmount_all()
        else:
            print(json.dumps({"error": str(e), "detail": e.detail}))
        sys.exit(1)
    except Exception as e:  # anything unexpected: report it instead of hanging the UI
        import traceback
        if MODE == "install":
            emit({"error": f"unexpected error: {e}", "detail": traceback.format_exc()})
            unmount_all()
        else:
            print(json.dumps({"error": f"unexpected error: {e}", "detail": traceback.format_exc()}))
        sys.exit(1)


if __name__ == "__main__":
    main()
