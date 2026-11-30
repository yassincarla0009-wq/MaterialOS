// Material You menu for the desktop (right-click / long-press on empty space), Pixel-style:
// a tonal card that grows out of the click point, items cascading in.
// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

QQC2.Popup {
    id: menu
    property var m
    property var entries: []           // [{ icon, text, action }]
    property int openCount: 0

    padding: 8
    focus: true
    closePolicy: QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnPressOutside
    transformOrigin: QQC2.Popup.TopLeft
    onAboutToShow: openCount++

    function openAt(px, py, bounds) {
        x = Math.min(px, bounds.width - implicitWidth - 8)
        y = Math.min(py, bounds.height - implicitHeight - 8)
        transformOrigin = (px > x + 4 ? QQC2.Popup.TopRight : QQC2.Popup.TopLeft)
        open()
    }

    background: Kirigami.ShadowedRectangle {
        radius: 28
        color: menu.m.containerHigh
        shadow.size: 24
        shadow.yOffset: 6
        shadow.color: Qt.rgba(0, 0, 0, 0.35)
    }

    enter: Transition {
        ParallelAnimation {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 150; easing.type: Easing.OutCubic }
            NumberAnimation { property: "scale"; from: 0.75; to: 1; duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
        }
    }
    exit: Transition {
        ParallelAnimation {
            NumberAnimation { property: "opacity"; to: 0; duration: 140; easing.type: Easing.InCubic }
            NumberAnimation { property: "scale"; to: 0.92; duration: 160; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.3, 0.0, 0.8, 0.15, 1, 1] }
        }
    }

    contentItem: ColumnLayout {
        spacing: 2
        Repeater {
            model: menu.entries
            delegate: Rectangle {
                id: entry
                required property var modelData
                required property int index
                Layout.fillWidth: true
                implicitWidth: Math.max(260, row.implicitWidth + 40)
                implicitHeight: 56
                radius: 28
                color: area.pressed ? Qt.rgba(menu.m.text.r, menu.m.text.g, menu.m.text.b, 0.12)
                     : area.containsMouse ? Qt.rgba(menu.m.text.r, menu.m.text.g, menu.m.text.b, 0.08) : "transparent"
                Behavior on color { ColorAnimation { duration: 100 } }

                RowLayout {
                    id: row
                    anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
                    spacing: 16
                    Rectangle {
                        implicitWidth: 36; implicitHeight: 36; radius: 18
                        color: entry.index === 0 ? menu.m.primaryContainer : menu.m.containerHighest
                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: 20; height: 20
                            source: entry.modelData.icon
                            isMask: true
                            color: entry.index === 0 ? menu.m.primaryContainerText : menu.m.text
                        }
                    }
                    Text {
                        text: entry.modelData.text
                        color: menu.m.text
                        font { family: menu.m.font; pixelSize: 15; weight: Font.Medium }
                    }
                }
                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: { menu.close(); entry.modelData.action() }
                }

                // cascade in
                opacity: 0
                Connections {
                    target: menu
                    function onOpenCountChanged() { cascade.restart() }
                }
                SequentialAnimation {
                    id: cascade
                    ScriptAction { script: { entry.opacity = 0; shift.x = -12 } }
                    PauseAnimation { duration: 40 + entry.index * 35 }
                    ParallelAnimation {
                        NumberAnimation { target: entry; property: "opacity"; to: 1; duration: 200; easing.type: Easing.OutCubic }
                        NumberAnimation { target: shift; property: "x"; to: 0; duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
                    }
                }
                transform: Translate { id: shift }
            }
        }
    }
}
