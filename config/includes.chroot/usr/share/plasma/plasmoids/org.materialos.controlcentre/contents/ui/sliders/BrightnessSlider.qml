// One slider per display that supports brightness (built-in laptop screens, DDC monitors).
import QtQuick
import org.kde.plasma.private.brightnesscontrolplugin
import ".."

Column {
    id: column
    readonly property bool available: control.isBrightnessAvailable
    spacing: 10
    ScreenBrightnessControl { id: control; isSilent: true }
    Repeater {
        model: control.displays
        delegate: BigSlider {
            required property string displayName
            required property int brightness
            required property int maxBrightness
            width: column.width
            iconName: "brightness-high"
            value: maxBrightness ? brightness / maxBrightness : 0
            onMoved: v => control.setBrightness(displayName, Math.max(1, Math.round(v * maxBrightness)))
        }
    }
}
