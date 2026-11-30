import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: page
    spacing: 12
    property var s: ({ volume: 0, muted: false, outputs: [] })
    function refresh() { s = JSON.parse(backend.sound()) }
    Component.onCompleted: refresh()
    Timer { id: soon; interval: 400; onTriggered: page.refresh() }

    MTitle { text: "Sound" }

    MCard {
        padding: 18
        spacing: 12
        Text { text: "Media volume · " + Math.round(page.s.volume * 100) + "%"; color: md.text; font { family: md.font; pixelSize: 15 } }
        MSlider {
            icon: page.s.muted || page.s.volume === 0 ? "audio-volume-muted" : page.s.volume < 0.4 ? "audio-volume-low" : "audio-volume-high"
            value: page.s.muted ? 0 : Math.min(1, page.s.volume)
            onMoved: v => { backend.setVolume(v); if (page.s.muted && v > 0) backend.setMuted(false); soon.restart() }
        }
    }
    MCard {
        MItem {
            icon: "audio-volume-muted"
            title: "Mute"
            MSwitch { checked: page.s.muted; onToggled: on => { backend.setMuted(on); soon.restart() } }
        }
    }

    MSection { text: "Play sound through"; visible: page.s.outputs.length > 0 }
    MCard {
        visible: page.s.outputs.length > 0
        Repeater {
            model: page.s.outputs
            delegate: MItem {
                required property var modelData
                icon: /hdmi|displayport/i.test(modelData.name) ? "video-display" : /headphone|headset/i.test(modelData.name) ? "audio-headphones" : "audio-speakers"
                title: modelData.name
                subtitle: modelData.default ? "Playing here" : ""
                selected: modelData.default
                clickable: !modelData.default
                onClicked: { backend.setOutput(modelData.id); soon.restart() }
            }
        }
    }
}
