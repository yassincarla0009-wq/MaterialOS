// The pill on the shelf: Wi-Fi, sound, battery and the time. Springs into a tonal primary chip
// while the Control Centre is open.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

MouseArea {
    id: pill
    readonly property var m: root.m
    readonly property color base: root.expanded ? m.primaryContainer : m.containerHigh
    readonly property color ink: root.expanded ? m.primaryContainerText : m.text
    Layout.minimumWidth: bg.width + 6
    Layout.preferredWidth: bg.width + 6
    Layout.fillHeight: true
    hoverEnabled: true
    onClicked: root.expanded = !root.expanded

    Rectangle {
        id: bg
        anchors.centerIn: parent
        height: Math.max(30, Math.min(parent.height - 10, 42))
        width: row.implicitWidth + height * (root.expanded ? 1.1 : 0.9)
        Behavior on width { SpringAnimation { spring: 3.5; damping: 0.35; epsilon: 0.3 } }
        radius: root.expanded ? 16 : height / 2
        Behavior on radius { SpringAnimation { spring: 3.2; damping: 0.32; epsilon: 0.25 } }
        color: pill.pressed ? pill.m.press(pill.base, pill.ink)
             : pill.containsMouse ? pill.m.hover(pill.base, pill.ink) : pill.base
        Behavior on color { ColorAnimation { duration: pill.m.medium2; easing.type: Easing.BezierSpline; easing.bezierCurve: pill.m.standardCurve } }
        scale: pill.pressed ? 0.94 : 1
        Behavior on scale { SpringAnimation { spring: 5; damping: 0.28; epsilon: 0.002 } }

        RowLayout {
            id: row
            anchors.centerIn: parent
            spacing: 10
            Repeater {
                model: [root.wifiIcon, root.volumeIcon, root.batteryPercent >= 0 ? root.batteryIcon : ""]
                delegate: Kirigami.Icon {
                    required property string modelData
                    visible: modelData !== ""
                    source: modelData
                    implicitWidth: 18; implicitHeight: 18
                    isMask: true; color: pill.ink
                    Behavior on color { ColorAnimation { duration: pill.m.medium2 } }
                }
            }
            Text {
                text: Qt.formatTime(root.now, Qt.locale().timeFormat(Locale.ShortFormat))
                color: pill.ink
                font { family: pill.m.font; pixelSize: 15; weight: Font.Medium }
                Behavior on color { ColorAnimation { duration: pill.m.medium2 } }
            }
        }
    }
}
