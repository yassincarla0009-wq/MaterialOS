import QtQuick
import org.kde.plasma.networkmanagement as PlasmaNM
import ".."

Tile {
    PlasmaNM.EnabledConnections { id: nmEnabled }
    PlasmaNM.NetworkStatus { id: nmStatus }
    PlasmaNM.Handler { id: handler }
    readonly property string firstConnection: (nmStatus.activeConnections || "").split("\n")[0].replace(/^.*?:\s*/, "")
    shown: nmEnabled.wirelessHwEnabled
    iconName: nmEnabled.wirelessEnabled ? root.wifiIcon : "network-wireless-disconnected"
    title: "Wi-Fi"
    subtitle: !nmEnabled.wirelessEnabled ? "Off" : (firstConnection || "Choose a network")
    active: nmEnabled.wirelessEnabled
    hasDetails: true
    onActivated: handler.enableWireless(!nmEnabled.wirelessEnabled)
    onOpenDetails: qs.page = "wifi"
    onOpenSettings: qs.page = "wifi"
}
