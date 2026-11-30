// Footer: your account (opens Settings), lock, and power — which springs open Sleep / Restart /
// Shut down / Sign out.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.coreaddons as KCoreAddons
import org.kde.plasma.private.sessions

ColumnLayout {
    id: row
    property bool powerOpen: false
    readonly property var m: root.m
    spacing: 10

    SessionManagement { id: session }
    KCoreAddons.KUser { id: user }

    Connections { target: root; function onExpandedChanged() { row.powerOpen = false } }

    component PowerChip: Rectangle {
        id: chip
        property string iconName
        property string label
        property int order: 0
        signal clicked()
        readonly property color base: row.m.secondaryContainer
        readonly property color ink: row.m.secondaryContainerText
        Layout.fillWidth: true
        implicitHeight: 52
        radius: 26
        color: ca.pressed ? row.m.press(base, ink) : ca.containsMouse ? row.m.hover(base, ink) : base
        scale: ca.pressed ? 0.94 : 1
        Behavior on scale { SpringAnimation { spring: 5; damping: 0.28; epsilon: 0.002 } }
        RowLayout {
            anchors.centerIn: parent
            spacing: 8
            Kirigami.Icon { source: chip.iconName; implicitWidth: 20; implicitHeight: 20; isMask: true; color: chip.ink }
            Text { text: chip.label; color: chip.ink; font { family: row.m.font; pixelSize: 14; weight: Font.Medium } }
        }
        MouseArea { id: ca; anchors.fill: parent; hoverEnabled: true; onClicked: { root.expanded = false; chip.clicked() } }
        AppearAnim { target: chip; trigger: row.powerOpen ? root.openCount * 2 + 1 : 0; delay: chip.order * 35; fromScale: 0.8 }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        // account chip
        Rectangle {
            id: account
            implicitHeight: 44
            implicitWidth: accountRow.implicitWidth + 20
            radius: 22
            color: aa.pressed ? row.m.press(row.m.containerHigh, row.m.text)
                 : aa.containsMouse ? row.m.hover(row.m.containerHigh, row.m.text) : row.m.containerHigh
            RowLayout {
                id: accountRow
                anchors { left: parent.left; leftMargin: 6; verticalCenter: parent.verticalCenter }
                spacing: 10
                Rectangle {
                    implicitWidth: 32; implicitHeight: 32; radius: 16
                    color: row.m.tertiaryContainer
                    clip: true
                    Text {
                        anchors.centerIn: parent
                        text: (user.fullName || user.loginName || "?").charAt(0).toUpperCase()
                        color: row.m.tertiaryContainerText
                        font { family: row.m.font; pixelSize: 15; weight: Font.Medium }
                    }
                    Image {
                        anchors.fill: parent
                        source: user.faceIconUrl
                        fillMode: Image.PreserveAspectCrop
                        visible: status === Image.Ready
                    }
                }
                Text {
                    text: user.fullName || user.loginName
                    color: row.m.text
                    font { family: row.m.font; pixelSize: 14; weight: Font.Medium }
                }
            }
            MouseArea { id: aa; anchors.fill: parent; hoverEnabled: true; onClicked: root.openSettings("users") }
        }
        Item { Layout.fillWidth: true }
        IconButton {
            iconName: "system-lock-screen"
            visible: session.canLock
            onClicked: { root.expanded = false; session.lock() }
        }
        IconButton {
            iconName: "system-shutdown"
            highlighted: row.powerOpen
            onClicked: row.powerOpen = !row.powerOpen
        }
    }

    GridLayout {
        Layout.fillWidth: true
        visible: row.powerOpen
        columns: 2; rowSpacing: 8; columnSpacing: 8
        PowerChip { order: 0; iconName: "system-suspend"; label: "Sleep"; visible: session.canSuspend; onClicked: session.suspend() }
        PowerChip { order: 1; iconName: "system-reboot"; label: "Restart"; visible: session.canReboot; onClicked: session.requestReboot() }
        PowerChip { order: 2; iconName: "system-shutdown"; label: "Shut down"; visible: session.canShutdown; onClicked: session.requestShutdown() }
        PowerChip { order: 3; iconName: "system-log-out"; label: "Sign out"; visible: session.canLogout; onClicked: session.requestLogout() }
    }
}
