// The Control Centre panel, laid out like Pixel (Android 16) quick settings on a desktop:
//
//   [ disk writes  ]   [settings] [home screen]        [battery] [power ⌄]
//   [   graph      ]   ( brightness ================|   ☀ )  (moon)
//   [              ]   ( volume ==========|          ♪ )  (sound)
//   [ CPU temp 50°C]   [ Internet  ] [ Bluetooth ]
//   [   graph      ]   [ Airplane  ] [ Do not disturb ]
//                      [ Dark theme] [ Android apps ]
//                      Material OS (update 13)
//
// Each open replays a staggered Material entrance. "page" switches to the Wi-Fi list.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Item {
    id: qs
    property string page: "main"      // main | wifi
    property bool powerOpen: false
    readonly property var m: root.m

    readonly property int panelWidth: Kirigami.Units.gridUnit * 23
    readonly property int sideWidth: Kirigami.Units.gridUnit * 12
    readonly property bool showSide: page === "main"
    readonly property int fullWidth: panelWidth + (showSide ? sideWidth + 12 : 0)
    Layout.minimumWidth: fullWidth
    Layout.preferredWidth: fullWidth
    Layout.maximumWidth: fullWidth
    Layout.minimumHeight: (page === "main" ? content.implicitHeight : wifiLoader.implicitHeight) + 12
    Layout.preferredHeight: Layout.minimumHeight

    Connections {
        target: root
        function onExpandedChanged() { if (!root.expanded) { qs.page = "main"; qs.powerOpen = false } }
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

    // ---- the cards on the left
    GlanceColumn {
        visible: qs.showSide
        x: 6; y: 6
        width: qs.sideWidth
        height: content.implicitHeight
    }

    ColumnLayout {
        id: content
        x: qs.showSide ? qs.sideWidth + 18 : 6
        y: 6
        width: qs.panelWidth - 12
        spacing: 12
        visible: qs.page === "main"

        // ---- header: settings and Android on the left, battery and power on the right
        RowLayout {
            id: header
            Layout.fillWidth: true
            spacing: 8
            IconButton { implicitWidth: 40; implicitHeight: 40; iconName: "configure"; onClicked: root.openSettings("") }
            IconButton { implicitWidth: 40; implicitHeight: 40; iconName: "view-grid"; onClicked: root.openSettings("taskbar") }
            Item { Layout.fillWidth: true }
            Rectangle {
                visible: root.batteryPercent >= 0
                implicitWidth: batteryRow.implicitWidth + 22
                implicitHeight: 34
                radius: 17
                color: root.charging ? qs.m.primaryContainer : qs.m.containerHigh
                RowLayout {
                    id: batteryRow
                    anchors.centerIn: parent
                    spacing: 6
                    Kirigami.Icon {
                        source: root.batteryIcon
                        implicitWidth: 16; implicitHeight: 16
                        isMask: true
                        color: root.charging ? qs.m.primaryContainerText : qs.m.text
                    }
                    Text {
                        text: root.batteryPercent + "%"
                        color: root.charging ? qs.m.primaryContainerText : qs.m.text
                        font { family: qs.m.font; pixelSize: 13; weight: Font.Medium }
                    }
                }
            }
            // power with a little arrow: opens Lock / Sleep / Restart / Shut down / Sign out
            Rectangle {
                id: powerButton
                readonly property color base: qs.powerOpen ? qs.m.primary : qs.m.containerHigh
                readonly property color ink: qs.powerOpen ? qs.m.primaryText : qs.m.text
                implicitWidth: powerRow.implicitWidth + 24
                implicitHeight: 40
                radius: qs.powerOpen ? 14 : 20
                Behavior on radius { SpringAnimation { spring: 3.2; damping: 0.32; epsilon: 0.25 } }
                color: pa.pressed ? qs.m.press(base, ink) : pa.containsMouse ? qs.m.hover(base, ink) : base
                Behavior on color { ColorAnimation { duration: qs.m.medium2 } }
                scale: pa.pressed ? 0.92 : 1
                Behavior on scale { SpringAnimation { spring: 5; damping: 0.28; epsilon: 0.002 } }
                RowLayout {
                    id: powerRow
                    anchors.centerIn: parent
                    spacing: 4
                    Kirigami.Icon { source: "system-shutdown"; implicitWidth: 18; implicitHeight: 18; isMask: true; color: powerButton.ink }
                    Kirigami.Icon {
                        source: "arrow-down"; implicitWidth: 14; implicitHeight: 14; isMask: true; color: powerButton.ink
                        rotation: qs.powerOpen ? 180 : 0
                        Behavior on rotation { SpringAnimation { spring: 3; damping: 0.3; epsilon: 0.2 } }
                    }
                }
                MouseArea { id: pa; anchors.fill: parent; hoverEnabled: true; onClicked: qs.powerOpen = !qs.powerOpen }
            }
            AppearAnim { target: header; trigger: root.openCount; delay: 0; fromScale: 0.96 }
        }

        PowerRow {
            Layout.fillWidth: true
            open: qs.powerOpen
            visible: qs.powerOpen
        }

        // ---- brightness with Night Light beside it
        RowLayout {
            id: brightnessRow
            Layout.fillWidth: true
            spacing: 10
            visible: brightness.status === Loader.Ready && brightness.item.available
            Loader {
                id: brightness
                Layout.fillWidth: true
                source: "sliders/BrightnessSlider.qml"
            }
            Loader {
                id: nightLightButton
                Layout.alignment: Qt.AlignTop
                source: "NightLightButton.qml"
                visible: status === Loader.Ready && item.available
            }
            AppearAnim { target: brightnessRow; trigger: root.openCount; delay: 30; fromScale: 0.95 }
        }

        // ---- volume with sound settings beside it
        RowLayout {
            id: volumeRow
            Layout.fillWidth: true
            spacing: 10
            visible: volume.status === Loader.Ready && volume.item.available
            Loader {
                id: volume
                Layout.fillWidth: true
                source: "sliders/VolumeSlider.qml"
            }
            IconButton {
                iconName: "view-media-equalizer"
                onClicked: root.openSettings("sound")
            }
            AppearAnim { target: volumeRow; trigger: root.openCount; delay: 60; fromScale: 0.95 }
        }

        // ---- tiles (Night Light gets a tile only when it has no button beside a brightness slider)
        GridLayout {
            Layout.fillWidth: true
            Layout.topMargin: 2
            columns: 2
            rowSpacing: 8; columnSpacing: 8
            Repeater {
                model: ["WifiTile", "BluetoothTile", "AirplaneTile", "DndTile", "DarkThemeTile", "AndroidTile"]
                       .concat(brightnessRow.visible ? [] : ["NightLightTile"])
                delegate: Loader {
                    id: tileLoader
                    required property string modelData
                    required property int index
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1          // equal columns
                    Layout.preferredHeight: 64
                    source: "tiles/" + modelData + ".qml"
                    visible: status === Loader.Ready && item.shown
                    AppearAnim { target: tileLoader; trigger: root.openCount; delay: 80 + index * 28 }
                }
            }
        }

        // ---- footer: which Material OS this is
        Text {
            id: footer
            Layout.leftMargin: 8
            Layout.topMargin: 2
            text: root.osVersion
            color: qs.m.textVariant
            font { family: qs.m.font; pixelSize: 12; weight: Font.Medium }
            AppearAnim { target: footer; trigger: root.openCount; delay: 260; fromScale: 1 }
        }
    }

    Item {
        id: wifiSlide
        width: qs.panelWidth
        height: wifiLoader.implicitHeight
        Loader {
            id: wifiLoader
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 6 }
            active: qs.page === "wifi"
            source: "WifiPage.qml"
        }
    }
}
