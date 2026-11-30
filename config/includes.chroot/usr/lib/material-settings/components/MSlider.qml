// Pixel-style big slider: thick rounded track, primary fill on a spring, icon inside.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Item {
    id: s
    property real value: 0              // 0..1
    property string icon
    signal moved(real v)
    Layout.fillWidth: true
    implicitHeight: 52
    property real shown: drag.pressed ? drag.dragValue : value
    property real eased: shown
    Behavior on eased { SpringAnimation { spring: 4.5; damping: 0.4; epsilon: 0.001 } }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: md.containerHighest
        clip: true
        Rectangle {
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
            width: parent.height + (parent.width - parent.height) * Math.max(0, Math.min(1, s.eased))
            radius: height / 2
            color: md.primary
        }
        Kirigami.Icon {
            anchors.verticalCenter: parent.verticalCenter
            x: (parent.height - width) / 2
            width: 22; height: 22
            source: s.icon
            isMask: true
            color: md.primaryText
        }
    }
    MouseArea {
        id: drag
        anchors.fill: parent
        preventStealing: true
        property real dragValue: 0
        function at(mx) { return Math.max(0, Math.min(1, (mx - height / 2) / (width - height))) }
        onPressed: mouse => { dragValue = at(mouse.x); s.moved(dragValue) }
        onPositionChanged: mouse => { if (pressed) { dragValue = at(mouse.x); s.moved(dragValue) } }
    }
}
