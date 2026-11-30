import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: page
    spacing: 12
    property var s: ({ available: true, powered: false, devices: [] })
    property bool scanning: false
    property string status: ""
    function refresh() { s = JSON.parse(backend.bluetooth()) }
    Component.onCompleted: refresh()
    Timer { interval: 5000; running: true; repeat: true; onTriggered: page.refresh() }
    Timer { id: soon; interval: 1200; onTriggered: page.refresh() }
    Connections {
        target: backend
        function onTaskOutput(task, line) { if (task.startsWith("bt-")) page.status = line.replace(/\x1b\[[0-9;]*m/g, "") }
        function onTaskDone(task, code) {
            if (task === "bt-scan") page.scanning = false
            if (task === "bt-pair") page.status = code === 0 ? "Paired and connected" : "Couldn't pair"
            if (task.startsWith("bt-")) page.refresh()
        }
    }
    readonly property var paired: s.devices ? s.devices.filter(d => d.paired) : []
    readonly property var nearby: s.devices ? s.devices.filter(d => !d.paired) : []

    MTitle { text: "Connected devices"; subtitle: page.s.available ? "" : "No Bluetooth adapter found on this computer." }

    MCard {
        visible: page.s.available
        MItem {
            icon: "network-bluetooth"
            title: "Bluetooth"
            subtitle: page.s.powered ? "On — other devices can find this computer while Settings is open" : "Off"
            iconFill: md.primaryContainer; iconInk: md.primaryContainerText
            MSwitch { checked: page.s.powered; onToggled: on => { backend.setBluetooth(on); soon.restart() } }
        }
    }

    MSection { text: "Saved devices"; visible: page.s.powered && page.paired.length > 0 }
    MCard {
        visible: page.s.powered && page.paired.length > 0
        Repeater {
            model: page.paired
            delegate: MItem {
                required property var modelData
                icon: modelData.icon
                title: modelData.name
                subtitle: modelData.connected ? "Connected" : "Not connected"
                selected: modelData.connected
                clickable: true
                onClicked: backend.connectBluetooth(modelData.address, !modelData.connected)
                MButton { text: "Forget"; style: "text"; onClicked: { backend.forgetBluetooth(modelData.address); soon.restart() } }
            }
        }
    }

    MSection { text: "Pair new device"; visible: page.s.powered }
    MCard {
        visible: page.s.powered
        MItem {
            icon: "list-add"
            title: page.scanning ? "Searching…" : "Search for devices"
            subtitle: page.status
            clickable: !page.scanning
            onClicked: { page.scanning = true; page.status = "Put your device in pairing mode"; backend.scanBluetooth() }
        }
        Repeater {
            model: page.nearby
            delegate: MItem {
                required property var modelData
                icon: modelData.icon
                title: modelData.name
                subtitle: "Tap to pair"
                clickable: true
                onClicked: { page.status = "Pairing with " + modelData.name + "…"; backend.pairBluetooth(modelData.address) }
            }
        }
    }
}
