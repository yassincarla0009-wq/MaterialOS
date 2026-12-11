import QtQuick
import org.kde.bluezqt as BluezQt
import ".."

Tile {
    readonly property bool btOn: BluezQt.Manager.bluetoothOperational
    readonly property var connected: BluezQt.Manager.connectedDevices
    shown: BluezQt.Manager.adapters.length > 0 || BluezQt.Manager.bluetoothBlocked
    iconName: btOn ? "network-bluetooth" : "network-bluetooth-inactive"
    title: "Bluetooth"
    subtitle: !btOn ? "Off" : (connected.length ? connected[0].name : "On")
    active: btOn
    onActivated: {
        const enable = !btOn
        BluezQt.Manager.bluetoothBlocked = !enable
        BluezQt.Manager.adapters.forEach(adapter => { adapter.powered = enable })
    }
    hasDetails: true
    onOpenDetails: root.openSettings("bluetooth")
    onOpenSettings: root.openSettings("bluetooth")
}
