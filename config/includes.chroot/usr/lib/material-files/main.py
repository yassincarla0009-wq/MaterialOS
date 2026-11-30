#!/usr/bin/python3
"""Material Files — the Material You 3 file manager of Material OS.
  material-files [folder or file://url]
"""
import os
import sys
from urllib.parse import unquote, urlparse

from PySide6.QtCore import QUrl
from PySide6.QtGui import QFont, QGuiApplication, QIcon
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuickControls2 import QQuickStyle

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from backend import Backend  # noqa: E402


def start_folder(args):
    for a in args:
        p = unquote(urlparse(a).path) if a.startswith("file://") else os.path.abspath(os.path.expanduser(a))
        if os.path.isfile(p):
            p = os.path.dirname(p)
        if os.path.isdir(p):
            return p.rstrip("/") or "/"
    return os.path.expanduser("~")


def main():
    os.environ["QT_QUICK_CONTROLS_STYLE"] = "Material"      # Plasma would force Breeze
    os.environ.setdefault("QT_QUICK_CONTROLS_MATERIAL_THEME", "Dark")
    QQuickStyle.setStyle("Material")
    app = QGuiApplication(sys.argv)
    app.setApplicationName("Files")
    app.setOrganizationName("Material OS")
    app.setDesktopFileName("material-files")
    app.setWindowIcon(QIcon.fromTheme("system-file-manager"))
    app.setFont(QFont("Roboto", 11))

    backend = Backend()
    engine = QQmlApplicationEngine()
    ctx = engine.rootContext()
    ctx.setContextProperty("backend", backend)
    ctx.setContextProperty("home", os.path.expanduser("~"))
    ctx.setContextProperty("startFolder", start_folder([a for a in sys.argv[1:] if not a.startswith("-")]))
    engine.load(QUrl.fromLocalFile(os.path.join(HERE, "Main.qml")))
    if not engine.rootObjects():
        return 1
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
