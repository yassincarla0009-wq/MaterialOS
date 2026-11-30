import QtQuick
import org.kde.plasma.private.volume
import ".."

BigSlider {
    readonly property var sink: PreferredDevice.sink
    readonly property bool available: sink !== null
    iconName: sink ? AudioIcon.forVolume(Math.round(sink.volume / PulseAudio.NormalVolume * 100), sink.muted, "")
                   : "audio-volume-muted"
    value: sink && !sink.muted ? Math.min(1, sink.volume / PulseAudio.NormalVolume) : 0
    onMoved: v => {
        if (!sink) return
        sink.volume = Math.round(v * PulseAudio.NormalVolume)
        sink.muted = v === 0
    }
}
