// The round Night Light button next to the brightness slider (the moon in Pixel's quick settings).
import QtQuick
import org.kde.plasma.private.brightnesscontrolplugin

IconButton {
    NightLightControl { id: nightLight }
    readonly property bool available: nightLight.available
    readonly property bool on: nightLight.enabled && !nightLight.inhibited
    visible: available
    iconName: "weather-clear-night"
    highlighted: on
    onClicked: {
        if (nightLight.enabled) nightLight.toggleInhibition()
        else root.openSettings("display")
    }
}
