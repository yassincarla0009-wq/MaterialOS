// Control Centre in the top status bar (Pixel / Googlebook style): a compact chip at the top right with
// Wi-Fi, sound and battery. It fills with the wallpaper's accent while Quick Settings is open.
// The clock on the left of the bar is its own widget (org.materialos.statusclock).
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

MouseArea {
    id: chip
    readonly property var m: root.m
    readonly property color base: root.expanded ? m.primary : m.containerHigh
    readonly property color ink: root.expanded ? m.primaryText : m.text
    Layout.minimumWidth: bg.width + 8
    Layout.preferredWidth: bg.width + 8
    Layout.fillHeight: true
    hoverEnabled: true
    onClicked: root.expanded = !root.expanded

    Rectangle {
        id: bg
        anchors.centerIn: parent
        height: Math.max(22, Math.min(parent.height - 8, 30))
        width: row.implicitWidth + height * 0.9
        Behavior on width { SpringAnimation { spring: 3.5; damping: 0.35; epsilon: 0.3 } }
        radius: height / 2
        color: chip.pressed ? chip.m.press(chip.base, chip.ink)
             : chip.containsMouse ? chip.m.hover(chip.base, chip.ink) : chip.base
        Behavior on color { ColorAnimation { duration: chip.m.medium2; easing.type: Easing.BezierSpline; easing.bezierCurve: chip.m.standardCurve } }
        scale: chip.pressed ? 0.93 : 1
        Behavior on scale { SpringAnimation { spring: 5; damping: 0.28; epsilon: 0.002 } }

        RowLayout {
            id: row
            anchors.centerIn: parent
            spacing: 7
            Repeater {
                model: [root.wifiIcon, root.volumeIcon, root.batteryPercent >= 0 ? root.batteryIcon : ""]
                delegate: Kirigami.Icon {
                    required property string modelData
                    visible: modelData !== ""
                    source: modelData
                    implicitWidth: 15; implicitHeight: 15
                    isMask: true; color: chip.ink
                    Behavior on color { ColorAnimation { duration: chip.m.medium2 } }
                }
            }
            Text {
                visible: root.batteryPercent >= 0
                text: root.batteryPercent + "%"
                color: chip.ink
                font { family: chip.m.font; pixelSize: 12; weight: Font.Medium }
                Behavior on color { ColorAnimation { duration: chip.m.medium2 } }
            }
        }
    }
}
