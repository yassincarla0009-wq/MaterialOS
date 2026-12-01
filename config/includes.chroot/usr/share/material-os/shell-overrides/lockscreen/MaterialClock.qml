// The lock screen's clock: big and stacked, like the Material widget. Only looks; the login code stays KDE's.
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

ColumnLayout {
    id: root
    property date now: new Date()
    readonly property bool ampm: Qt.locale().timeFormat(Locale.ShortFormat).toLowerCase().includes("ap")
    spacing: 4
    Timer { interval: 1000; repeat: true; running: true; triggeredOnStart: true; onTriggered: root.now = new Date() }
    Text {
        Layout.alignment: Qt.AlignHCenter
        text: (root.ampm ? Qt.formatTime(root.now, "hh AP").substring(0, 2) : Qt.formatTime(root.now, "HH")) + ":" + Qt.formatTime(root.now, "mm")
        color: Kirigami.Theme.highlightColor
        font { family: "Roboto"; pixelSize: 112; weight: Font.Bold }
    }
    Text {
        Layout.alignment: Qt.AlignHCenter
        text: Qt.formatDate(root.now, "dddd, MMMM d")
        color: Kirigami.Theme.textColor
        font { family: "Roboto"; pixelSize: 26; weight: Font.Medium }
    }
}
