// Keeps root.volumeIcon in sync with the default output.
import QtQuick
import org.kde.plasma.private.volume

Item {
    readonly property var sink: PreferredDevice.sink
    Binding {
        target: root; property: "volumeIcon"
        value: sink ? AudioIcon.forVolume(Math.round(sink.volume / PulseAudio.NormalVolume * 100), sink.muted, "")
                    : "audio-volume-muted"
    }
}
