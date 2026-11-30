// Material 3 switch: the thumb grows and shows a check when on, sliding on a spring.
import QtQuick
import org.kde.kirigami as Kirigami

Item {
    id: sw
    property bool checked: false
    signal toggled(bool on)
    implicitWidth: 52; implicitHeight: 32

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: sw.checked ? md.primary : md.containerHighest
        border.width: sw.checked ? 0 : 2
        border.color: md.outline
        Behavior on color { ColorAnimation { duration: 150 } }

        Rectangle {
            id: thumb
            readonly property real size: area.pressed ? 28 : (sw.checked ? 24 : 16)
            width: size; height: size; radius: size / 2
            anchors.verticalCenter: parent.verticalCenter
            x: sw.checked ? parent.width - width - 4 : (area.pressed ? 2 : 8)
            color: sw.checked ? md.primaryText : md.outline
            Behavior on x { SpringAnimation { spring: 4.5; damping: 0.35; epsilon: 0.2 } }
            Behavior on width { SpringAnimation { spring: 5; damping: 0.35; epsilon: 0.2 } }
            Behavior on height { SpringAnimation { spring: 5; damping: 0.35; epsilon: 0.2 } }
            Kirigami.Icon {
                anchors.centerIn: parent
                width: 16; height: 16
                visible: sw.checked
                source: "checkmark"
                isMask: true
                color: md.primary
            }
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        anchors.margins: -8
        onClicked: { sw.checked = !sw.checked; sw.toggled(sw.checked) }
    }
}
