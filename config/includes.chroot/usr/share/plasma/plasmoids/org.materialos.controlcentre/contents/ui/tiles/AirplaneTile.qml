import QtQuick
import org.kde.plasma.networkmanagement as PlasmaNM
import ".."

Tile {
    PlasmaNM.Handler { id: handler }
    PlasmaNM.AvailableDevices { id: devices }
    shown: devices.wirelessDeviceAvailable || devices.modemDeviceAvailable
    active: PlasmaNM.Configuration.airplaneModeEnabled
    iconName: active ? "network-flightmode-on" : "network-flightmode-off"
    title: "Airplane mode"
    subtitle: active ? "On" : "Off"
    onActivated: {
        const enable = !PlasmaNM.Configuration.airplaneModeEnabled
        handler.enableAirplaneMode(enable)
        PlasmaNM.Configuration.airplaneModeEnabled = enable
    }
}
