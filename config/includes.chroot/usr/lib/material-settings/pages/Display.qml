import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: page
    spacing: 12
    property var s: ({ outputs: [] })
    function refresh() { s = JSON.parse(backend.display()) }
    Component.onCompleted: refresh()
    Timer { id: soon; interval: 1500; onTriggered: page.refresh() }

    MTitle { text: "Display"; subtitle: "Brightness lives in the Control Centre, on the shelf." }

    Repeater {
        model: page.s.outputs
        delegate: MCard {
            id: out
            required property var modelData
            MItem {
                icon: "video-display"
                title: out.modelData.name
                subtitle: out.modelData.resolution + " · " + out.modelData.refresh + " Hz"
                iconFill: md.primaryContainer; iconInk: md.primaryContainerText
            }
            Text {
                Layout.leftMargin: 16; Layout.topMargin: 6
                text: "Display size (scale " + Math.round(out.modelData.scale * 100) + "%)"
                color: md.text
                font { family: md.font; pixelSize: 15 }
            }
            MSegmented {
                Layout.margins: 12
                options: [
                    { value: "1", text: "100%" }, { value: "1.25", text: "125%" },
                    { value: "1.5", text: "150%" }, { value: "1.75", text: "175%" }, { value: "2", text: "200%" }
                ]
                current: String(Math.round(out.modelData.scale * 100) / 100)
                onPicked: v => { backend.setScale(out.modelData.name, parseFloat(v)); soon.restart() }
            }
        }
    }

    MCard {
        MItem {
            icon: "redshift-status-on"
            title: "Night Light"
            subtitle: "Warmer colors at night, easier on your eyes"
            clickable: true
            onClicked: backend.launch("kcmshell6 kcm_nightlight")
        }
        MItem {
            icon: "preferences-desktop-display"
            title: "More display settings"
            subtitle: "Resolution, refresh rate, arranging screens"
            clickable: true
            onClicked: backend.launch("kcmshell6 kcm_kscreen")
        }
    }
}
