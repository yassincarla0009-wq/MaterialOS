// Material OS shutdown / restart / log out screen. Signals and context properties are KDE's
// (ksmserver-logout-greeter); if this ever fails to load, KDE's own screen is used instead.
// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.sessions

Item {
    id: root
    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Window
    height: screenGeometry.height
    width: screenGeometry.width

    signal logoutRequested()
    signal haltRequested()
    signal haltUpdateRequested()
    signal suspendRequested(int spdMethod)
    signal rebootRequested()
    signal rebootRequested2(int opt)
    signal rebootUpdateRequested()
    signal cancelRequested()
    signal lockScreenRequested()
    signal cancelSoftwareUpdateRequested()
    property alias backgroundColor: scrim.color

    readonly property bool all: sdtype === ShutdownType.ShutdownTypeDefault
    property int seconds: 30
    property bool counting: !all
    function go() {
        if (sdtype === ShutdownType.ShutdownTypeReboot) softwareUpdatePending ? rebootUpdateRequested() : rebootRequested()
        else if (sdtype === ShutdownType.ShutdownTypeHalt) softwareUpdatePending ? haltUpdateRequested() : haltRequested()
        else logoutRequested()
    }
    Timer { interval: 1000; repeat: true; running: root.counting; onTriggered: { root.seconds--; if (root.seconds <= 0) { root.counting = false; root.go() } } }
    QQC2.Action { shortcut: "Escape"; onTriggered: root.cancelRequested() }
    SessionsModel { id: sessions; includeUnusedSessions: false }

    Rectangle { id: scrim; anchors.fill: parent; color: "black"; opacity: 0.55 }
    MouseArea { anchors.fill: parent; onClicked: root.cancelRequested() }

    component Choice: Item {
        id: choice
        property string icon
        property string label
        property bool main: false
        signal hit()
        implicitWidth: 104; implicitHeight: 124
        activeFocusOnTab: true
        Keys.onReturnPressed: hit()
        Keys.onEnterPressed: hit()
        Keys.onSpacePressed: hit()
        Keys.onLeftPressed: { const n = nextItemInFocusChain(false); if (n) n.forceActiveFocus() }
        Keys.onRightPressed: { const n = nextItemInFocusChain(true); if (n) n.forceActiveFocus() }
        Rectangle {
            id: blob
            anchors.horizontalCenter: parent.horizontalCenter
            width: 84; height: 84
            radius: area.pressed ? 22 : choice.main ? 28 : 42
            Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            color: choice.main ? Kirigami.Theme.highlightColor : Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, area.containsMouse ? 0.36 : 0.24)
            border { width: choice.activeFocus ? 3 : 0; color: Kirigami.Theme.textColor }
            Kirigami.Icon { anchors.centerIn: parent; width: 32; height: 32; source: choice.icon; isMask: true; color: choice.main ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor }
        }
        Text { anchors { top: blob.bottom; topMargin: 10; horizontalCenter: parent.horizontalCenter } text: choice.label; color: Kirigami.Theme.textColor; font { family: "Roboto"; pixelSize: 15; weight: Font.Medium } }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: choice.hit() }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(root.width - 32, column.implicitWidth + 72)
        height: column.implicitHeight + 64
        radius: 36
        color: Kirigami.Theme.backgroundColor
        MouseArea { anchors.fill: parent }
        NumberAnimation on scale { from: 0.9; to: 1; duration: 380; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
        NumberAnimation on opacity { from: 0; to: 1; duration: 160 }
        ColumnLayout {
            id: column
            anchors.centerIn: parent
            spacing: 18
            Text {
                Layout.alignment: Qt.AlignHCenter
                color: Kirigami.Theme.textColor
                font { family: "Roboto"; pixelSize: 28 }
                text: sdtype === ShutdownType.ShutdownTypeReboot ? "Restart?" : sdtype === ShutdownType.ShutdownTypeHalt ? "Shut down?" : sdtype === ShutdownType.ShutdownTypeNone ? "Log out?" : "Power"
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                visible: !root.all
                opacity: root.counting ? 0.8 : 0
                color: Kirigami.Theme.textColor
                font { family: "Roboto"; pixelSize: 15 }
                text: "Happens by itself in " + root.seconds + " s"
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                visible: sessions.count > 1 && sdtype !== ShutdownType.ShutdownTypeNone
                color: Kirigami.Theme.negativeTextColor
                font { family: "Roboto"; pixelSize: 14 }
                text: "Someone else is logged in and could lose their work."
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                visible: rebootToFirmwareSetup || rebootToBootLoaderMenu
                color: Kirigami.Theme.textColor
                font { family: "Roboto"; pixelSize: 14 }
                text: rebootToFirmwareSetup ? "It will restart into the firmware setup." : "It will restart into the boot menu."
            }
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 12
                Choice { visible: root.all && spdMethods.SuspendState; icon: "system-suspend-symbolic"; label: "Sleep"; onHit: root.suspendRequested(2) }
                Choice { visible: root.all && spdMethods.HibernateState; icon: "system-suspend-hibernate-symbolic"; label: "Hibernate"; onHit: root.suspendRequested(4) }
                Choice { visible: maysd && (root.all || sdtype === ShutdownType.ShutdownTypeReboot); icon: "system-reboot-symbolic"; label: "Restart"; main: sdtype === ShutdownType.ShutdownTypeReboot; focus: main
                         onHit: softwareUpdatePending ? root.rebootUpdateRequested() : root.rebootRequested() }
                Choice { visible: maysd && (root.all || sdtype === ShutdownType.ShutdownTypeHalt); icon: "system-shutdown-symbolic"; label: "Shut down"; main: root.all || sdtype === ShutdownType.ShutdownTypeHalt; focus: main
                         onHit: softwareUpdatePending ? root.haltUpdateRequested() : root.haltRequested() }
                Choice { visible: canLogout && (root.all || sdtype === ShutdownType.ShutdownTypeNone); icon: "system-log-out-symbolic"; label: "Log out"; main: sdtype === ShutdownType.ShutdownTypeNone; focus: main; onHit: root.logoutRequested() }
            }
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: cancelText.implicitWidth + 48; implicitHeight: 44; radius: 22
                color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, cancelArea.containsMouse || activeFocus ? 0.12 : 0)
                activeFocusOnTab: true
                Keys.onReturnPressed: root.cancelRequested()
                Keys.onSpacePressed: root.cancelRequested()
                Text { id: cancelText; anchors.centerIn: parent; text: "Cancel"; color: Kirigami.Theme.highlightColor; font { family: "Roboto"; pixelSize: 15; weight: Font.Medium } }
                MouseArea { id: cancelArea; anchors.fill: parent; hoverEnabled: true; onClicked: root.cancelRequested() }
            }
        }
    }
}
