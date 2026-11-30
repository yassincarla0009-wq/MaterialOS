// Material 3 tonal icon button with state layers and a springy press.
import QtQuick
import org.kde.kirigami as Kirigami

Rectangle {
    id: b
    property string iconName
    property bool highlighted: false
    signal clicked()
    readonly property var m: root.m
    readonly property color base: highlighted ? m.primary : m.containerHigh
    readonly property color ink: highlighted ? m.primaryText : m.text
    implicitWidth: 44; implicitHeight: 44
    radius: highlighted ? 14 : 22
    Behavior on radius { SpringAnimation { spring: 3.2; damping: 0.32; epsilon: 0.25 } }
    color: area.pressed ? m.press(base, ink) : area.containsMouse ? m.hover(base, ink) : base
    Behavior on color { ColorAnimation { duration: b.m.medium2 } }
    scale: area.pressed ? 0.9 : 1
    Behavior on scale { SpringAnimation { spring: 5; damping: 0.28; epsilon: 0.002 } }
    Kirigami.Icon {
        anchors.centerIn: parent
        width: 20; height: 20
        source: b.iconName
        isMask: true
        color: b.ink
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: b.clicked() }
}
