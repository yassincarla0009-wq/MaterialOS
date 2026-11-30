// Wi-Fi networks: tap to connect (asks for the password inline), tap the connected one to disconnect.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.plasma.networkmanagement as PlasmaNM

ColumnLayout {
    id: page
    spacing: 10
    property string askingFor: ""       // network waiting for a password

    PlasmaNM.Handler { id: handler }
    PlasmaNM.EnabledConnections { id: nmEnabled }
    PlasmaNM.NetworkModel { id: networkModel }
    PlasmaNM.AppletProxyModel { id: networks; sourceModel: networkModel }
    Timer { interval: 10000; running: nmEnabled.wirelessEnabled; repeat: true; triggeredOnStart: true; onTriggered: handler.requestScan() }

    function needsPassword(m) {
        const staticKey = [PlasmaNM.Enums.StaticWep, PlasmaNM.Enums.WpaPsk, PlasmaNM.Enums.Wpa2Psk, PlasmaNM.Enums.SAE]
        return !m.Uuid && m.Type === PlasmaNM.Enums.Wireless && staticKey.indexOf(m.SecurityType) >= 0
    }
    function tapped(m) {
        if (m.ConnectionState === PlasmaNM.Enums.Activated || m.ConnectionState === PlasmaNM.Enums.Activating) {
            handler.deactivateConnection(m.ConnectionPath, m.DevicePath)
        } else if (m.Uuid) {
            handler.activateConnection(m.ConnectionPath, m.DevicePath, m.SpecificPath)
        } else if (needsPassword(m)) {
            page.askingFor = m.ItemUniqueName
        } else {
            handler.addAndActivateConnection(m.DevicePath, m.SpecificPath)
        }
    }

    // header: back, title, on/off switch
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Rectangle {
            implicitWidth: 40; implicitHeight: 40; radius: 20
            color: backArea.containsMouse ? root.m.containerHighest : "transparent"
            Text { anchors.centerIn: parent; text: "‹"; color: root.m.text; font { family: root.m.font; pixelSize: 28 } }
            MouseArea { id: backArea; anchors.fill: parent; hoverEnabled: true; onClicked: qs.page = "main" }
        }
        Text {
            Layout.fillWidth: true
            text: "Wi-Fi"
            color: root.m.text
            font { family: root.m.font; pixelSize: 22 }
        }
        // Material 3 switch
        Rectangle {
            implicitWidth: 52; implicitHeight: 32; radius: 16
            color: nmEnabled.wirelessEnabled ? root.m.primary : root.m.containerHighest
            border.width: nmEnabled.wirelessEnabled ? 0 : 2
            border.color: root.m.outline
            Rectangle {
                width: nmEnabled.wirelessEnabled ? 24 : 16; height: width; radius: width / 2
                anchors.verticalCenter: parent.verticalCenter
                x: nmEnabled.wirelessEnabled ? parent.width - width - 4 : 8
                color: nmEnabled.wirelessEnabled ? root.m.primaryText : root.m.outline
                Behavior on x { NumberAnimation { duration: 120 } }
            }
            MouseArea { anchors.fill: parent; onClicked: handler.enableWireless(!nmEnabled.wirelessEnabled) }
        }
    }

    Text {
        visible: !nmEnabled.wirelessEnabled
        Layout.fillWidth: true
        text: "Wi-Fi is off."
        color: root.m.textVariant
        font { family: root.m.font; pixelSize: 14 }
    }

    ListView {
        id: list
        visible: nmEnabled.wirelessEnabled
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, Kirigami.Units.gridUnit * 20)
        clip: true
        spacing: 6
        model: networks
        QQC2.ScrollBar.vertical: QQC2.ScrollBar {}

        delegate: Rectangle {
            id: item
            readonly property bool connected: model.ConnectionState === PlasmaNM.Enums.Activated
            readonly property bool connecting: model.ConnectionState === PlasmaNM.Enums.Activating
            readonly property bool asking: page.askingFor === model.ItemUniqueName
            width: ListView.view.width
            height: body.implicitHeight + 20
            radius: 20
            color: connected ? root.m.secondaryContainer
                 : rowArea.containsMouse ? root.m.containerHighest : root.m.containerHigh

            ColumnLayout {
                id: body
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 16; rightMargin: 16 }
                spacing: 10
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    Kirigami.Icon {
                        source: model.ConnectionIcon
                        implicitWidth: 22; implicitHeight: 22
                        isMask: true
                        color: item.connected ? root.m.secondaryContainerText : root.m.text
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Text {
                            Layout.fillWidth: true
                            text: model.ItemUniqueName
                            elide: Text.ElideRight
                            color: item.connected ? root.m.secondaryContainerText : root.m.text
                            font { family: root.m.font; pixelSize: 14; weight: Font.Medium }
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: text !== ""
                            text: item.connected ? "Connected" : item.connecting ? "Connecting…" : (model.Uuid ? "Saved" : "")
                            color: root.m.textVariant
                            font { family: root.m.font; pixelSize: 12 }
                        }
                    }
                }
                RowLayout {
                    visible: item.asking
                    Layout.fillWidth: true
                    spacing: 8
                    QQC2.TextField {
                        id: password
                        Layout.fillWidth: true
                        echoMode: TextInput.Password
                        placeholderText: "Password"
                        color: root.m.text
                        placeholderTextColor: root.m.textVariant
                        font { family: root.m.font; pixelSize: 14 }
                        leftPadding: 14
                        background: Rectangle { radius: 18; color: root.m.surface; border.width: 1; border.color: password.activeFocus ? root.m.primary : root.m.outline }
                        onVisibleChanged: if (visible) forceActiveFocus()
                        onAccepted: connectButton.go()
                    }
                    Rectangle {
                        id: connectButton
                        implicitWidth: 96; implicitHeight: 40; radius: 20
                        color: root.m.primary
                        function go() {
                            if (password.text === "") return
                            handler.addAndActivateConnection(model.DevicePath, model.SpecificPath, password.text)
                            password.text = ""
                            page.askingFor = ""
                        }
                        Text { anchors.centerIn: parent; text: "Connect"; color: root.m.primaryText; font { family: root.m.font; pixelSize: 14; weight: Font.Medium } }
                        MouseArea { anchors.fill: parent; onClicked: connectButton.go() }
                    }
                }
            }
            MouseArea {
                id: rowArea
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: 56
                hoverEnabled: true
                onClicked: page.tapped(model)
            }
        }
    }
}
