import QtQuick
import org.kde.plasma.private.brightnesscontrolplugin
import ".."

Tile {
    NightLightControl { id: nightLight }
    shown: nightLight.available
    active: nightLight.enabled && !nightLight.inhibited
    iconName: active ? "redshift-status-on" : "redshift-status-off"
    title: "Night Light"
    subtitle: !nightLight.enabled ? "Set up" : (active ? "On" : "Paused")
    onActivated: {
        if (nightLight.enabled) nightLight.toggleInhibition()
        else root.openSettings("display")
    }
    onOpenSettings: root.openSettings("display")
}
