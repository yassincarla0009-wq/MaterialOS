#!/usr/bin/python3
"""Material Settings — the Material You 3 settings app of Material OS.

  material-settings [page]                 open Settings (on a page: network, bluetooth, display,
                                           wallpaper, sound, battery, storage, android, magisk, system)
  material-settings --standalone magisk    just that page as its own app (Magisk Installer)
"""
import os
import sys

from PySide6.QtCore import QUrl
from PySide6.QtGui import QFont, QGuiApplication, QIcon
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuickControls2 import QQuickStyle

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from backend import Backend  # noqa: E402


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    standalone = "--standalone" in sys.argv
    page = args[0] if args else ""

    # Plasma exports QT_QUICK_CONTROLS_STYLE=org.kde.desktop (Breeze); we draw Material ourselves
    os.environ["QT_QUICK_CONTROLS_STYLE"] = "Material"
    os.environ.setdefault("QT_QUICK_CONTROLS_MATERIAL_THEME", "Dark")
    QQuickStyle.setStyle("Material")
    app = QGuiApplication(sys.argv)
    app.setApplicationName("Settings")
    app.setOrganizationName("Material OS")
    own = {"magisk": ("magisk-installer", "security-medium"), "update": ("material-update", "system-software-update"),
           "dualboot": ("dualboot", "system-reboot")}
    desktop, icon = own.get(page, ("", "")) if standalone and page in own else ("material-settings", "preferences-system")
    app.setDesktopFileName(desktop)
    app.setWindowIcon(QIcon.fromTheme(icon))
    app.setFont(QFont("Roboto", 11))

    backend = Backend()
    engine = QQmlApplicationEngine()
    ctx = engine.rootContext()
    ctx.setContextProperty("backend", backend)
    ctx.setContextProperty("startPage", page)
    ctx.setContextProperty("standalone", standalone)
    engine.load(QUrl.fromLocalFile(os.path.join(HERE, "Main.qml")))
    if not engine.rootObjects():
        return 1
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
