#!/usr/bin/env python3
"""Loads the Material SDDM theme like SDDM does (with fake sddm/userModel/sessionModel/config
objects), fails on any QML warning, and saves a screenshot.

  QT_QPA_PLATFORM=offscreen python3 tools/test-sddm-theme.py <theme-dir> <out.png>
"""
import configparser
import os
import sys

from PySide6.QtCore import (QAbstractListModel, QByteArray, QModelIndex, QObject, Property,
                            Qt, QTimer, QUrl, Signal, Slot, qInstallMessageHandler)
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlPropertyMap
from PySide6.QtQuick import QQuickView

theme_dir, out_png = sys.argv[1], sys.argv[2]
problems = []


def on_message(mode, ctx, msg):
    print("qml:", msg)
    if "Retrying to obtain clipboard" not in msg:
        problems.append(msg)


qInstallMessageHandler(on_message)


class ListModel(QAbstractListModel):
    """Same roles SDDM's UserModel / SessionModel expose."""

    def __init__(self, roles, rows):
        super().__init__()
        self._roles = {Qt.UserRole + 1 + i: QByteArray(r.encode()) for i, r in enumerate(roles)}
        self._names = list(roles)
        self._rows = rows

    def rowCount(self, parent=QModelIndex()):
        return len(self._rows)

    def roleNames(self):
        return self._roles

    def data(self, index, role=Qt.DisplayRole):
        if not index.isValid():
            return None
        i = role - Qt.UserRole - 1
        return self._rows[index.row()][i] if 0 <= i < len(self._names) else None

    @Property(int, constant=True)
    def lastIndex(self):
        return 0

    @Property(str, constant=True)
    def lastUser(self):
        return self._rows[0][0]


class Sddm(QObject):
    loginFailed = Signal()
    loginSucceeded = Signal()

    @Property(bool, constant=True)
    def canReboot(self):
        return True

    @Property(bool, constant=True)
    def canPowerOff(self):
        return True

    @Property(str, constant=True)
    def hostName(self):
        return "material-os"

    @Slot(str, str, int)
    def login(self, user, password, session):
        print("login", user, session)

    @Slot()
    def reboot(self):
        pass

    @Slot()
    def powerOff(self):
        pass


app = QGuiApplication(sys.argv)
view = QQuickView()
ctx = view.rootContext()

users = ListModel(["name", "realName", "homeDir", "icon", "needsPassword"],
                  [] if os.environ.get("MOS_NO_USERS") else [["material", "Material", "/home/material", "", True]])
sessions = ListModel(["file", "name", "exec", "comment"],
                     [["plasma.desktop", "Plasma (Wayland)", "startplasma-wayland", ""]])
cfg = QQmlPropertyMap()
ini = configparser.ConfigParser()
ini.optionxform = str
ini.read(os.path.join(theme_dir, "theme.conf"))
for k, v in ini["General"].items():
    cfg.insert(k, v)
sddm = Sddm()
ctx.setContextProperty("sddm", sddm)
ctx.setContextProperty("userModel", users)
ctx.setContextProperty("sessionModel", sessions)
ctx.setContextProperty("config", cfg)
ctx.setContextProperty("screenModel", None)

view.setResizeMode(QQuickView.SizeRootObjectToView)
view.resize(1920, 1080)
view.setSource(QUrl.fromLocalFile(os.path.join(theme_dir, "Main.qml")))
if view.status() != QQuickView.Ready:
    for e in view.errors():
        problems.append(e.toString())
view.show()


def shoot():
    view.grabWindow().save(out_png)
    print("screenshot:", out_png)
    if problems:
        print("FAIL:", len(problems), "QML problem(s)")
        app.exit(1)
    else:
        print("OK: theme loads with no QML errors")
        app.exit(0)


QTimer.singleShot(1500, shoot)
sys.exit(app.exec())
