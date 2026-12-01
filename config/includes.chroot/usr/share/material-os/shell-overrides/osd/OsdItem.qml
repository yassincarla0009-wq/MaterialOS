// Material OS volume / brightness popup. Same properties as KDE's OsdItem.qml (which Plasma sets).
// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

RowLayout {
    id: root
    property int timeout: 1800
    property var osdValue
    property int osdMaxValue: 100
    property string osdAdditionalText: ""
    property string icon
    property bool showingProgress: false
    readonly property color ink: Kirigami.Theme.textColor
    readonly property color accent: Kirigami.Theme.highlightColor
    readonly property real part: Math.max(0, Math.min(1, (Number(osdValue) || 0) / Math.max(1, osdMaxValue)))

    spacing: 14
    Layout.preferredWidth: 340
    Layout.preferredHeight: 52
    Layout.minimumWidth: Layout.preferredWidth
    Layout.minimumHeight: Layout.preferredHeight
    Layout.maximumWidth: Layout.preferredWidth
    Layout.maximumHeight: Layout.preferredHeight
    width: Layout.preferredWidth
    height: Layout.preferredHeight

    Rectangle {
        visible: root.showingProgress
        Layout.fillWidth: true
        Layout.preferredHeight: 48
        radius: 24
        color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.26)
        Rectangle {
            height: parent.height
            width: Math.max(height, parent.width * root.part)
            radius: 24
            color: Number(root.osdValue) > 100 ? Kirigami.Theme.negativeTextColor : root.accent
            Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }
        Kirigami.Icon {
            anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
            width: 22; height: 22
            source: root.icon
            isMask: true
            color: Kirigami.Theme.highlightedTextColor
        }
        Text {
            anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
            text: Math.round(Number(root.osdValue) || 0) + "%"
            color: root.part > 0.85 ? Kirigami.Theme.highlightedTextColor : root.ink
            font { family: "Roboto"; pixelSize: 15; weight: Font.Medium }
        }
        Text {
            anchors { left: parent.left; leftMargin: 48; verticalCenter: parent.verticalCenter; right: parent.right; rightMargin: 64 }
            visible: root.osdAdditionalText !== "" && root.part > 0.5
            text: root.osdAdditionalText
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Kirigami.Theme.highlightedTextColor
            font { family: "Roboto"; pixelSize: 14 }
        }
    }
    Kirigami.Icon {
        visible: !root.showingProgress && valid
        Layout.leftMargin: 12
        Layout.preferredWidth: 24
        Layout.preferredHeight: 24
        source: root.icon
        color: root.ink
    }
    Text {
        visible: !root.showingProgress
        Layout.fillWidth: true
        Layout.rightMargin: 12
        text: root.osdValue !== undefined && root.osdValue !== null ? String(root.osdValue) : ""
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: root.ink
        font { family: "Roboto"; pixelSize: 16; weight: Font.Medium }
    }
}
