import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../components"

ColumnLayout {
    id: page
    spacing: 12
    property var s: ({ enabled: false, hardware: false, airplane: false, networks: [], wired: [] })
    property string askingFor: ""
    property string status: ""
    function refresh() { s = JSON.parse(backend.wifi()) }
    Component.onCompleted: refresh()
    Timer { interval: 8000; running: true; repeat: true; onTriggered: page.refresh() }
    Connections {
        target: backend
        function onTaskOutput(task, line) { if (task === "wifi-connect") page.status = line }
        function onTaskDone(task, code) {
            if (task !== "wifi-connect") return
            page.status = code === 0 ? "Connected" : (page.status || "Couldn't connect")
            page.refresh()
        }
    }
    function bars(sig) { return sig > 75 ? "100" : sig > 50 ? "75" : sig > 25 ? "50" : "25" }

    MTitle { text: "Network & internet" }

    MCard {
        MItem {
            icon: "network-wireless"
            title: "Wi-Fi"
            subtitle: !page.s.hardware ? "No Wi-Fi adapter found" : page.s.enabled ? "On" : "Off"
            iconFill: md.primaryContainer; iconInk: md.primaryContainerText
            MSwitch {
                visible: page.s.hardware
                checked: page.s.enabled
                onToggled: on => { backend.setWifi(on); refreshSoon.restart() }
            }
        }
        MItem {
            visible: page.s.wired.length > 0
            icon: "network-wired"
            title: "Ethernet"
            subtitle: "Connected"
        }
        MItem {
            icon: "network-flightmode-on"
            title: "Airplane mode"
            subtitle: "Turns off Wi-Fi and Bluetooth"
            MSwitch {
                checked: page.s.airplane
                onToggled: on => { backend.setAirplane(on); refreshSoon.restart() }
            }
        }
    }
    Timer { id: refreshSoon; interval: 1500; onTriggered: page.refresh() }

    MSection { text: "Wi-Fi networks"; visible: page.s.enabled && page.s.hardware }
    Text {
        visible: page.status !== ""
        Layout.leftMargin: 14
        text: page.status
        color: md.textVariant
        font { family: md.font; pixelSize: 13 }
    }
    MCard {
        visible: page.s.enabled && page.s.hardware
        Repeater {
            model: page.s.networks
            delegate: ColumnLayout {
                id: net
                required property var modelData
                Layout.fillWidth: true
                spacing: 6
                MItem {
                    icon: "network-wireless-" + page.bars(net.modelData.signal) + (net.modelData.secure ? "-locked" : "")
                    title: net.modelData.ssid
                    subtitle: net.modelData.active ? "Connected" : net.modelData.saved ? "Saved" : (net.modelData.secure ? "Secured" : "Open")
                    iconFill: net.modelData.active ? md.primaryContainer : md.containerHighest
                    iconInk: net.modelData.active ? md.primaryContainerText : md.text
                    selected: net.modelData.active
                    clickable: true
                    onClicked: {
                        if (net.modelData.active) backend.disconnectWifi(net.modelData.ssid)
                        else if (net.modelData.saved) backend.connectSaved(net.modelData.ssid)
                        else if (net.modelData.secure) page.askingFor = net.modelData.ssid
                        else backend.connectWifi(net.modelData.ssid, "")
                        refreshSoon.restart()
                    }
                    MButton {
                        visible: net.modelData.saved
                        text: "Forget"; style: "text"
                        onClicked: { backend.forgetWifi(net.modelData.ssid); refreshSoon.restart() }
                    }
                }
                RowLayout {
                    visible: page.askingFor === net.modelData.ssid
                    Layout.fillWidth: true
                    Layout.leftMargin: 70; Layout.rightMargin: 14; Layout.bottomMargin: 8
                    spacing: 10
                    MField {
                        id: pw
                        Layout.fillWidth: true
                        placeholderText: "Password"
                        echoMode: TextInput.Password
                        onVisibleChanged: if (visible) forceActiveFocus()
                        onAccepted: connectBtn.clicked()
                    }
                    MButton {
                        id: connectBtn
                        text: "Connect"
                        onClicked: {
                            if (!pw.text) return
                            page.status = "Connecting to " + net.modelData.ssid + "…"
                            backend.connectWifi(net.modelData.ssid, pw.text)
                            pw.text = ""
                            page.askingFor = ""
                        }
                    }
                }
            }
        }
        Text {
            visible: page.s.networks.length === 0
            Layout.margins: 16
            text: "Looking for networks…"
            color: md.textVariant
            font { family: md.font; pixelSize: 14 }
        }
    }
}
