// Keeps root.wifiIcon in sync with NetworkManager.
import QtQuick
import org.kde.plasma.networkmanagement as PlasmaNM

Item {
    PlasmaNM.NetworkStatus { id: networkStatus }
    PlasmaNM.ConnectionIcon { id: icon; connectivity: networkStatus.connectivity }
    Binding { target: root; property: "wifiIcon"; value: icon.connectionIcon + "-symbolic" }
}
