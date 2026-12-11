// Pixel (Android 16) style slider, Material 3 Expressive: a thick accent bar, a gap, a slim handle line,
// another gap, then the empty track. The icon sits at the right end and changes ink when the bar reaches it.
// The bar follows the pointer on a spring and the handle grows while you drag.
import QtQuick
import org.kde.kirigami as Kirigami

Item {
    id: s
    property real value: 0            // 0..1, from the system
    property string iconName
    signal moved(real v)
    readonly property var m: root.m
    implicitHeight: 48

    property real shown: drag.pressed ? drag.dragValue : value
    property real eased: shown
    Behavior on eased { SpringAnimation { spring: 4.5; damping: 0.4; epsilon: 0.001 } }

    readonly property real gap: 5
    readonly property real ends: 8                   // the handle stops this far from each end
    readonly property real handleX: ends + (width - 2 * ends) * Math.max(0, Math.min(1, eased))
    // the icon sits at the right end of the empty track; once the bar reaches it, it rides inside the bar,
    // just left of the handle (like Pixel's brightness sun)
    readonly property real iconHome: width - height / 2 - icon.width / 2
    readonly property bool iconInBar: handleX + 2 + gap + icon.width + 14 > width
    readonly property real iconX: iconInBar ? handleX - 2 - gap - 12 - icon.width : iconHome

    Rectangle {                                     // empty track
        x: s.handleX + 2 + s.gap
        width: Math.max(0, s.width - x)
        height: s.height
        color: s.m.containerHighest
        topLeftRadius: 4; bottomLeftRadius: 4
        topRightRadius: height / 2; bottomRightRadius: height / 2
    }
    Rectangle {                                     // the bar
        x: 0
        width: Math.max(0, s.handleX - 2 - s.gap)
        height: s.height
        color: s.m.primary
        topLeftRadius: height / 2; bottomLeftRadius: height / 2
        topRightRadius: 4; bottomRightRadius: 4
    }
    Rectangle {                                     // handle line
        x: s.handleX - width / 2
        anchors.verticalCenter: parent.verticalCenter
        width: drag.pressed ? 6 : 4
        height: s.height + (drag.pressed ? 10 : 6)
        radius: width / 2
        color: s.m.primary
        Behavior on width { SpringAnimation { spring: 5; damping: 0.35; epsilon: 0.05 } }
        Behavior on height { SpringAnimation { spring: 5; damping: 0.35; epsilon: 0.05 } }
    }
    Kirigami.Icon {
        id: icon
        x: s.iconX
        anchors.verticalCenter: parent.verticalCenter
        width: 20; height: 20
        source: s.iconName
        isMask: true
        opacity: s.iconInBar && x < 10 ? 0 : 1          // a nearly empty bar has no room for it
        color: s.iconInBar ? s.m.primaryText : s.m.textVariant
        Behavior on color { ColorAnimation { duration: 120 } }
    }

    MouseArea {
        id: drag
        anchors.fill: parent
        anchors.topMargin: -4; anchors.bottomMargin: -4
        preventStealing: true
        property real dragValue: 0
        function valueAt(mx) {
            return Math.max(0, Math.min(1, (mx - s.ends) / (width - 2 * s.ends)))
        }
        onPressed: mouse => { dragValue = valueAt(mouse.x); s.moved(dragValue) }
        onPositionChanged: mouse => { if (pressed) { dragValue = valueAt(mouse.x); s.moved(dragValue) } }
        onWheel: wheel => s.moved(Math.max(0, Math.min(1, s.value + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
}
