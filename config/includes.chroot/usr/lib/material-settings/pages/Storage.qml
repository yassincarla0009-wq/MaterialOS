import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: page
    spacing: 12
    property var s: ({ volumes: [], trash: 0 })
    function refresh() { s = JSON.parse(backend.storage()) }
    Component.onCompleted: refresh()
    function size(b) {
        if (b >= 1e12) return (b / 1e12).toFixed(1) + " TB"
        if (b >= 1e9) return (b / 1e9).toFixed(1) + " GB"
        return Math.round(b / 1e6) + " MB"
    }

    MTitle { text: "Storage" }

    Repeater {
        model: page.s.volumes
        delegate: MCard {
            id: vol
            required property var modelData
            readonly property real used: modelData.total ? modelData.used / modelData.total : 0
            padding: 20
            spacing: 10
            RowLayout {
                Layout.fillWidth: true
                Text { text: page.size(vol.modelData.used); color: md.text; font { family: md.font; pixelSize: 28 } }
                Text { text: "used of " + page.size(vol.modelData.total); color: md.textVariant; font { family: md.font; pixelSize: 15 } Layout.alignment: Qt.AlignBottom; Layout.bottomMargin: 4 }
                Item { Layout.fillWidth: true }
                Text { text: vol.modelData.label; color: md.textVariant; font { family: md.font; pixelSize: 14 } }
            }
            Rectangle {   // usage bar, fills on open
                Layout.fillWidth: true
                height: 16; radius: 8
                color: md.containerHighest
                Rectangle {
                    id: bar
                    height: parent.height; radius: 8
                    color: vol.used > 0.9 ? md.error : md.primary
                    width: 0
                    Component.onCompleted: width = Qt.binding(() => parent.width * vol.used)
                    Behavior on width { NumberAnimation { duration: 900; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] } }
                }
            }
            Text {
                text: page.size(vol.modelData.total - vol.modelData.used) + " free"
                color: md.textVariant; font { family: md.font; pixelSize: 14 }
            }
        }
    }

    MCard {
        MItem {
            icon: "user-trash"
            title: "Trash"
            subtitle: page.size(page.s.trash)
            MButton {
                text: "Empty"; style: "tonal"
                enabled: page.s.trash > 0
                onClicked: { backend.emptyTrash(); page.refresh() }
            }
        }
        MItem {
            icon: "system-file-manager"
            title: "Files"
            subtitle: "Open the file manager"
            clickable: true
            onClicked: backend.launch("dolphin")
        }
    }
}
