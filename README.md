# Material OS

> [!CAUTION]
> **DISCONTINUED OS. UPDATING MAY BREAK THE SYSTEM AND EFI.**
>
> Material OS is no longer maintained. There will be no more updates or fixes. Don't install it on a computer
> you care about, and if you already run it, back up your files and think twice before installing updates.

A fast, bloat-free Linux desktop where **everything is Material You 3** — from the boot menu to the login
screen to the apps — that also runs **Android apps natively** and installs **.deb, Flatpak and .apk** packages.

> Based on **Debian 13 "trixie"**. Material OS is an independent project and is **not affiliated with,
> or endorsed by, Google or the Debian Project**.

> **This is the stable build**, and it has been installed on a real SSD. Please read [Status](#status) and back up
> before installing it on a computer you care about.

## Features

| | |
|---|---|
| 🎨 **Material You everywhere** | Material 3 boot menu (GRUB), login screen, desktop and apps, all following one palette |
| 📱 **Android apps** | [Waydroid](https://waydro.id) runs Android in a container on the real Linux kernel — no emulator |
| 📦 **Every package type** | `.deb` natively, **Flatpak** with Flathub built in, `.apk` with a double-click |
| 🖼️ **Material apps** | Shell (app drawer, Control Centre, taskbar), Settings, Files, installer and Magisk Installer, colored from your wallpaper |
| ⚡ **Performance** | zram (zstd), BBR, tuned VM/scheduler settings, systemd-oomd, smart I/O schedulers |
| 🧹 **No bloat** | Built from a bare Debian base with recommends turned off — you choose your apps |
| 🔐 **Signed updates** | *Material Update* only runs fixes whose GPG signature checks out |
| 💿 **Boots everywhere** | One hybrid ISO for x86-64 **UEFI** (Secure Boot) and **legacy BIOS** |

## Status

| Part | State |
|---|---|
| Live USB ("Try") | Boots to the desktop in a UEFI virtual machine |
| Boot menu | Checked in UEFI and legacy BIOS virtual machines |
| Secure Boot, legacy BIOS boot of the full system | Not tested yet |
| Shell, Settings | Run in a virtual machine |
| Files | Opens folders and USB drives (exFAT, NTFS, FAT32) in a virtual machine |
| Wi-Fi, fish as the default shell | Included, not tested yet |
| Curved window frames, Material Update app, remembered Wi-Fi password, KDE wallet off (updates 2 and 3) | Tested in a VM with a virtual Wi-Fi card, by updating the 2026-11-30 ISO; not on real hardware |
| Material lock screen, charging animation, taskbar and Start settings, status bar, Android apps in windows (update 8) | On an installed system in a VM: the lock screen unlocks with the right password and without one, taskbar options and status bar work. Android windows and a real charger are untested |
| Reset to the Material OS look: once at the next login, and a button in Wallpaper & style (update 9, taken off the update server on 2026-12-02) | On an installed system in a VM: the look comes back at login and with the button. Also worked on a real laptop |
| The `ssh` command (update 10; no SSH server, so nobody can log in from outside) | In a VM: update 10 installs it, it connects out, nothing listens on port 22 |
| Dual boot — a Settings page / app (**Dual Boot**) that adds another installed Linux to the GRUB menu by its EFI partition; it finds that system's boot loader and chainloads it, then runs `update-grub` (update 12) | Not tested yet. The code finds EFI partitions, writes `/etc/grub.d/41_materialos_dualboot` entries and chainloads; needs trying on a real dual-boot machine. Secure Boot must be off for the other system to start |
| Pixel desktop (update 13) — a see-through status bar at the top (time, tray, Quick Settings chip), a small dock in the middle with the Start button, Android 16-style Quick Settings with disk and CPU temperature cards, and the new **Dunes** wallpaper (golden Material You colors). Accounts switch once at login; your pinned apps stay. Settings → Home screen & taskbar → Pixel desktop. Since update 15 the taskbar is a full-width see-through bar along the bottom (like the video) with Start and the apps in the middle, both bars stay see-through over maximized windows, and the Start menu opens in the middle of the screen | Tested in a VM: the update installs (55/55 update tests), the desktop switches by itself at the next login, the bars turn solid behind maximized windows. Not seen yet on real hardware: the blur behind the bars and the CPU temperature card (the VM has neither) |
| Update system | Tested against the built system (`tools/test-update.sh`) |
| Magisk in Waydroid (installer rewritten in update 4) | Root reported working on a real laptop. Only tried on one machine; modules aren't tested. The installer checks root itself and says so if it doesn't work |
| Material Terminal, widgets and their picker, dialog and menu style (update 4) | Run in a VM. Not tested on many machines |
| Material icons and cursors, Alt+Tab, search, lock screen clock, shutdown screen, light mode, GTK colors (update 7) | Run in a VM, lock screen with a wrong and a right password. Not on real hardware. Firefox keeps its own look; System Settings, tray popups and desktop edit mode are KDE's layout in Material style |
| **Installer** | **Installed on a real SSD.** Also replaced an Ubuntu on a UEFI disk *image*, leaving the other partitions byte-for-byte the same (`tools/test-install-vhdx.sh`). Only tried on one real machine so far. **Back up first.** |

On the live USB the user has no password and admin actions don't ask for one. Installed systems do.

## Install

1. Download the ISO from Releases and check it: `sha256sum -c material-os-*.iso.sha256`
2. Write it to a USB stick (Ventoy, Rufus, balenaEtcher or `dd`)
3. Boot from it and pick **Try Material OS** or **Install Material OS**

## Build it yourself

On Debian/Ubuntu (WSL works):

```bash
sudo bash tools/install-livebuild.sh   # Debian 13's live-build
sudo bash build.sh                     # → out/material-os-<date>-amd64.iso
```

## Updates

`material-update` (or the **Material Update** app) runs `apt full-upgrade`, `flatpak update`, then downloads
`update.sh` + `update.sh.sig` from this repository. It runs `update.sh` **only** if all of these hold:

- its signature is valid for the key below
- the signed file is marked as a Material OS update (the key also signs another project)
- its number is newer than the installed one, so an old update can't be replayed

```
Signing key   2273 F31D 5B37 9E07 C1BE  CC91 5F03 5113 8AFF D8A4
```

The OS files are embedded in `update.sh`, so the signature covers everything it installs. The files it
replaces are saved in `/var/lib/material-os/before-N.tar.gz`.

Since update 6 both files are fetched from one exact commit (GitHub's `main` address can lag behind, or mix an old
signature with a new update), over HTTPS only. If an update fails while it is replacing files, the old files are put
back. A few times a day `material-update --check` looks for a new one: as you, without root, and it never installs
anything. It tells you once. Turn it off with `systemctl --user mask material-update-check.timer`.

### Publishing an update

1. Change files in `config/includes.chroot`, then raise the number in `version`
2. `python3 tools/make-update.py` builds `update.sh`; `sudo bash tools/test-update.sh` tests it
3. `bash sign-update.sh`, on the computer that holds the private key
4. Commit and push `version`, `update.sh` and `update.sh.sig` together

## Licenses and third-party software

The icon theme and some cursors use glyphs from Google's [Material Icons](https://github.com/google/material-design-icons) (Apache-2.0), taken from
Debian's `fonts-material-design-icons-iconfont`; `tools/make-icons.py` turns them into recolorable files.

Material OS's own code is under the **GPL-3.0** (see `LICENSE`). It is built from software made by others,
each under its own license:

- **Debian** packages — their individual licenses (see `/usr/share/doc/*/copyright` on the system).
  "Debian" is a registered trademark of Software in the Public Interest, Inc.; used here only to say what
  Material OS is based on, per the [Debian trademark policy](https://www.debian.org/trademark).
- **Material Home** (`org.materialos.home`) is a modified copy of KDE's desktop containment, GPL-2.0-or-later;
  the original copyright notices are kept in its files.
- **KDE Plasma** — GPL/LGPL. **Waydroid** — GPL-3.0. **Flatpak** — LGPL-2.1.
- **Roboto** font — Apache-2.0. **Material Design** guidelines by Google — Material OS follows the
  publicly documented design system and is not a Google product.
- **Not included in the ISO:** Google apps (Play Store / Play Services), Magisk, and ARM translation
  (libndk / libhoudini). *Material Android* downloads them **only if you choose to**, from their official
  sources, and shows their terms first. Using Google Play requires accepting
  [Google's terms](https://play.google.com/about/play-terms/) and registering the device at
  <https://www.google.com/android/uncertified/>.
