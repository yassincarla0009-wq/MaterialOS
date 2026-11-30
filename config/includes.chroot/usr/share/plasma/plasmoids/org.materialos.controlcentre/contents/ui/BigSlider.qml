// Pixel-style big slider: a thick rounded track whose primary-colored fill follows the finger on a
// spring, grows slightly while dragging, and carries its icon inside the fill.
import QtQuick
import org.kde.kirigami as Kirigami

Item {
    id: s
    property real value: 0            // 0..1, from the system
    property string iconName
    signal moved(real v)
    readonly property var m: root.m
    implicitHeight: 52

    // what the fill shows: follows the finger while dragging, the system value otherwise
    property real shown: drag.pressed ? drag.dragValue : value
    property real eased: shown
    Behavior on eased { SpringAnimation { spring: 4.5; damping: 0.4; epsilon: 0.001 } }

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: s.m.containerHighest
        clip: true
        transform: Scale {
            origin.x: track.width / 2; origin.y: track.height / 2
            yScale: drag.pressed ? 1.08 : 1
            Behavior on yScale { SpringAnimation { spring: 5; damping: 0.35; epsilon: 0.002 } }
        }

        Rectangle {
            id: fill
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
            width: parent.height + (parent.width - parent.height) * Math.max(0, Math.min(1, s.eased))
            radius: height / 2
            color: s.m.primary
            // the little "handle" bar at the end of the fill (M3 Expressive)
            Rectangle {
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                width: 4; height: parent.height * 0.42; radius: 2
                color: s.m.primaryText
                opacity: fill.width > track.height * 1.6 ? 0.55 : 0
                Behavior on opacity { NumberAnimation { duration: 150 } }
            }
        }
        Kirigami.Icon {
            anchors.verticalCenter: parent.verticalCenter
            x: (parent.height - width) / 2
            width: 22; height: 22
            source: s.iconName
            isMask: true
            color: s.m.primaryText
        }
    }

    MouseArea {
        id: drag
        anchors.fill: parent
        preventStealing: true
        property real dragValue: 0
        function valueAt(mx) {
            const usable = width - height
            return Math.max(0, Math.min(1, (mx - height / 2) / usable))
        }
        onPressed: mouse => { dragValue = valueAt(mouse.x); s.moved(dragValue) }
        onPositionChanged: mouse => { if (pressed) { dragValue = valueAt(mouse.x); s.moved(dragValue) } }
        onWheel: wheel => s.moved(Math.max(0, Math.min(1, s.value + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
}
