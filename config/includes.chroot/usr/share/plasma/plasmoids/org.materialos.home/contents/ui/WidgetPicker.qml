// Material widget picker: a bottom sheet with the Material widgets. Tap one and it lands on the desktop.
// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import "code/widgets.js" as Widgets

QQC2.Popup {
    id: sheet
    property var m
    property Item area
    signal picked(var widget)
    signal more()

    parent: area
    width: Math.min(area.width - 32, 880)
    height: Math.min(area.height - 48, 520)
    x: (area.width - width) / 2
    y: area.height - height - 80
    padding: 24
    modal: true
    dim: true
    focus: true
    closePolicy: QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnPressOutside
    QQC2.Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.4) }

    background: Rectangle { radius: 32; color: sheet.m.containerLow }
    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 180 }
        NumberAnimation { property: "y"; from: sheet.area.height; duration: 450; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; to: 0; duration: 160 }
        NumberAnimation { property: "y"; to: sheet.area.height; duration: 200; easing.type: Easing.InCubic }
    }

    contentItem: ColumnLayout {
        spacing: 14
        RowLayout {
            Text { Layout.fillWidth: true; text: "Widgets"; color: sheet.m.text; font { family: sheet.m.font; pixelSize: 30 } }
            Rectangle {
                implicitWidth: moreText.implicitWidth + 40; implicitHeight: 40; radius: 20
                color: moreArea.containsMouse ? sheet.m.hover(sheet.m.secondaryContainer, sheet.m.secondaryContainerText) : sheet.m.secondaryContainer
                Text { id: moreText; anchors.centerIn: parent; text: "More from KDE"; color: sheet.m.secondaryContainerText; font { family: sheet.m.font; pixelSize: 14; weight: Font.Medium } }
                MouseArea { id: moreArea; anchors.fill: parent; hoverEnabled: true; onClicked: { sheet.close(); sheet.more() } }
            }
        }
        GridView {
            id: grid
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            readonly property int columns: Math.max(1, Math.floor(width / 260))
            cellWidth: width / columns
            cellHeight: 112
            model: Widgets.list
            QQC2.ScrollBar.vertical: QQC2.ScrollBar { width: 6 }
            delegate: Item {
                id: cell
                required property var modelData
                required property int index
                width: grid.cellWidth
                height: grid.cellHeight
                Rectangle {
                    anchors { fill: parent; margins: 5 }
                    radius: 28
                    color: area.pressed ? sheet.m.press(sheet.m.containerHigh, sheet.m.text) : area.containsMouse ? sheet.m.containerHighest : sheet.m.containerHigh
                    Behavior on color { ColorAnimation { duration: 120 } }
                    scale: area.pressed ? 0.96 : 1
                    Behavior on scale { SpringAnimation { spring: 5; damping: 0.35; epsilon: 0.002 } }
                    RowLayout {
                        anchors { fill: parent; margins: 16 }
                        spacing: 14
                        Rectangle {
                            implicitWidth: 52; implicitHeight: 52; radius: 26
                            color: [sheet.m.primaryContainer, sheet.m.secondaryContainer, sheet.m.tertiaryContainer][cell.index % 3]
                            Kirigami.Icon {
                                anchors.centerIn: parent; width: 26; height: 26; source: cell.modelData.icon; isMask: true
                                color: [sheet.m.primaryContainerText, sheet.m.secondaryContainerText, sheet.m.tertiaryContainerText][cell.index % 3]
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text { Layout.fillWidth: true; text: cell.modelData.name; color: sheet.m.text; elide: Text.ElideRight; font { family: sheet.m.font; pixelSize: 16; weight: Font.Medium } }
                            Text { Layout.fillWidth: true; text: cell.modelData.desc; color: sheet.m.textVariant; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; font { family: sheet.m.font; pixelSize: 13 } }
                        }
                    }
                    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: { sheet.close(); sheet.picked(cell.modelData) } }
                }
            }
        }
        Text { text: "Press and hold a widget to move, resize or remove it."; color: sheet.m.textVariant; font { family: sheet.m.font; pixelSize: 13 } }
    }
}
