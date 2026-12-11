// Sleep / Restart / Shut down / Sign out, sprung open by the power button in the header.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.sessions

GridLayout {
    id: grid
    property bool open: false
    readonly property var m: root.m
    columns: 2; rowSpacing: 8; columnSpacing: 8

    SessionManagement { id: session }

    component PowerChip: Rectangle {
        id: chip
        property string iconName
        property string label
        property int order: 0
        signal clicked()
        readonly property color base: grid.m.secondaryContainer
        readonly property color ink: grid.m.secondaryContainerText
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: 52
        radius: 26
        color: ca.pressed ? grid.m.press(base, ink) : ca.containsMouse ? grid.m.hover(base, ink) : base
        scale: ca.pressed ? 0.94 : 1
        Behavior on scale { SpringAnimation { spring: 5; damping: 0.28; epsilon: 0.002 } }
        RowLayout {
            anchors.centerIn: parent
            spacing: 8
            Kirigami.Icon { source: chip.iconName; implicitWidth: 20; implicitHeight: 20; isMask: true; color: chip.ink }
            Text { text: chip.label; color: chip.ink; font { family: grid.m.font; pixelSize: 14; weight: Font.Medium } }
        }
        MouseArea { id: ca; anchors.fill: parent; hoverEnabled: true; onClicked: { root.expanded = false; chip.clicked() } }
        AppearAnim { target: chip; trigger: grid.open ? root.openCount * 2 + 1 : 0; delay: chip.order * 35; fromScale: 0.8 }
    }

    PowerChip { order: 0; iconName: "system-lock-screen"; label: "Lock"; visible: session.canLock; onClicked: session.lock() }
    PowerChip { order: 1; iconName: "system-suspend"; label: "Sleep"; visible: session.canSuspend; onClicked: session.suspend() }
    PowerChip { order: 2; iconName: "system-reboot"; label: "Restart"; visible: session.canReboot; onClicked: session.requestReboot() }
    PowerChip { order: 3; iconName: "system-shutdown"; label: "Shut down"; visible: session.canShutdown; onClicked: session.requestShutdown() }
    PowerChip { order: 4; iconName: "system-log-out"; label: "Sign out"; visible: session.canLogout; onClicked: session.requestLogout() }
}
