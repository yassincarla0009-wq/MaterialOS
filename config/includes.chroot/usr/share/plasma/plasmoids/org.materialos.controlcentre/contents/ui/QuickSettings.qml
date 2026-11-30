// The Control Centre panel, laid out like Pixel quick settings:
//   time + date, battery, settings      brightness
//   tiles (2 columns)                    volume
//   account, lock, power
// Each open replays a staggered Material entrance. "page" switches to the Wi-Fi list.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCMUtils

Item {
    id: qs
    property string page: "main"      // main | wifi
    readonly property var m: root.m

    readonly property int panelWidth: Kirigami.Units.gridUnit * 24
    Layout.minimumWidth: panelWidth
    Layout.preferredWidth: panelWidth
    Layout.maximumWidth: panelWidth
    Layout.minimumHeight: (page === "main" ? content.implicitHeight : wifiLoader.implicitHeight) + 12
    Layout.preferredHeight: Layout.minimumHeight

    Connections {
        target: root
        function onExpandedChanged() { if (!root.expanded) qs.page = "main" }
    }

    // page switch: shared-axis style (the outgoing page fades, the new one slides in)
    states: State { name: "wifi"; when: qs.page === "wifi" }
    transitions: Transition {
        SequentialAnimation {
            ScriptAction { script: { wifiLoader.opacity = 0; wifiSlide.x = 40 } }
            ParallelAnimation {
                NumberAnimation { target: wifiLoader; property: "opacity"; to: 1; duration: 220 }
                NumberAnimation { target: wifiSlide; property: "x"; to: 0; duration: 400; easing.type: Easing.BezierSpline; easing.bezierCurve: qs.m.emphasizedDecelerate }
            }
        }
    }

    ColumnLayout {
        id: content
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 6 }
        spacing: 14
        visible: qs.page === "main"

        // ---- header
        RowLayout {
            id: header
            Layout.fillWidth: true
            Layout.leftMargin: 6
            spacing: 10
            ColumnLayout {
                spacing: 0
                Text {
                    text: Qt.formatTime(root.now, Qt.locale().timeFormat(Locale.ShortFormat))
                    color: qs.m.text
                    font { family: qs.m.font; pixelSize: 40; weight: Font.Normal }
                }
                Text {
                    text: Qt.formatDate(root.now, "dddd, d MMMM")
                    color: qs.m.textVariant
                    font { family: qs.m.font; pixelSize: 14 }
                }
            }
            Item { Layout.fillWidth: true }
            Rectangle {
                visible: root.batteryPercent >= 0
                implicitWidth: batteryRow.implicitWidth + 24
                implicitHeight: 36
                radius: 18
                color: root.charging ? qs.m.primaryContainer : qs.m.secondaryContainer
                RowLayout {
                    id: batteryRow
                    anchors.centerIn: parent
                    spacing: 6
                    Kirigami.Icon {
                        source: root.batteryIcon
                        implicitWidth: 18; implicitHeight: 18
                        isMask: true
                        color: root.charging ? qs.m.primaryContainerText : qs.m.secondaryContainerText
                    }
                    Text {
                        text: root.batteryPercent + "%"
                        color: root.charging ? qs.m.primaryContainerText : qs.m.secondaryContainerText
                        font { family: qs.m.font; pixelSize: 14; weight: Font.Medium }
                    }
                }
            }
            IconButton {
                iconName: "configure"
                onClicked: root.openSettings("")
            }
            AppearAnim { target: header; trigger: root.openCount; delay: 0; fromScale: 0.96 }
        }

        // ---- brightness (Pixel puts it on top)
        Loader {
            id: brightness
            Layout.fillWidth: true
            source: "sliders/BrightnessSlider.qml"
            visible: status === Loader.Ready && item.available
            AppearAnim { target: brightness; trigger: root.openCount; delay: 30; fromScale: 0.95 }
        }

        // ---- tiles
        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: 8; columnSpacing: 8
            Repeater {
                model: ["WifiTile", "BluetoothTile", "AirplaneTile", "DndTile", "NightLightTile", "AndroidTile"]
                delegate: Loader {
                    id: tileLoader
                    required property string modelData
                    required property int index
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1          // equal columns
                    Layout.preferredHeight: 72
                    source: "tiles/" + modelData + ".qml"
                    visible: status === Loader.Ready && item.shown
                    AppearAnim { target: tileLoader; trigger: root.openCount; delay: 50 + index * 28 }
                }
            }
        }

        // ---- volume
        Loader {
            id: volume
            Layout.fillWidth: true
            source: "sliders/VolumeSlider.qml"
            visible: status === Loader.Ready && item.available
            AppearAnim { target: volume; trigger: root.openCount; delay: 230; fromScale: 0.95 }
        }

        // ---- account, lock, power
        Loader {
            id: power
            Layout.fillWidth: true
            Layout.topMargin: 2
            source: "PowerRow.qml"
            AppearAnim { target: power; trigger: root.openCount; delay: 260; fromScale: 0.96 }
        }
    }

    Item {
        id: wifiSlide
        width: parent.width
        height: wifiLoader.implicitHeight
        Loader {
            id: wifiLoader
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 6 }
            active: qs.page === "wifi"
            source: "WifiPage.qml"
        }
    }
}
