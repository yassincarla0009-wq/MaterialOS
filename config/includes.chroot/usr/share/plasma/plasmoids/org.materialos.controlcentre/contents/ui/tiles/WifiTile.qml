import QtQuick
import org.kde.plasma.networkmanagement as PlasmaNM
import ".."

// "Internet", like Android: the chip turns Wi-Fi on and off, the tile opens the network list.
// Computers without Wi-Fi still see their wired connection here.
Tile {
    PlasmaNM.EnabledConnections { id: nmEnabled }
    PlasmaNM.NetworkStatus { id: nmStatus }
    PlasmaNM.Handler { id: handler }
    readonly property string firstConnection: (nmStatus.activeConnections || "").split("\n")[0].replace(/^.*?:\s*/, "")
    readonly property bool hasWifi: nmEnabled.wirelessHwEnabled
    iconName: hasWifi ? (nmEnabled.wirelessEnabled ? root.wifiIcon : "network-wireless-disconnected") : root.wifiIcon
    title: "Internet"
    subtitle: hasWifi ? (!nmEnabled.wirelessEnabled ? "Wi-Fi off" : (firstConnection || "Choose a network"))
                      : (firstConnection || "Not connected")
    active: hasWifi ? nmEnabled.wirelessEnabled : firstConnection !== ""
    hasDetails: true
    onActivated: { if (hasWifi) handler.enableWireless(!nmEnabled.wirelessEnabled); else qs.page = "wifi" }
    onOpenDetails: qs.page = "wifi"
    onOpenSettings: qs.page = "wifi"
}
