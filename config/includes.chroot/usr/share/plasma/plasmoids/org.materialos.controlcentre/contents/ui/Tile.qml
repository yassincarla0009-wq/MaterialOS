// Quick-settings tile, Pixel (Android 16) style: always a pill.
//  - simple tiles fill with the accent color when on; click toggles.
//  - tiles with details (Wi-Fi, Bluetooth) are split: the rounded-square icon chip toggles (it lights up when
//    on) and the rest of the tile opens the details. Like Android's Internet tile.
// Right-click or long-press opens the settings. Springy press squish and M3 state layers on hover.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Item {
    id: tile
    property string iconName
    property string title
    property string subtitle
    property bool active: false
    property bool shown: true          // hide when the hardware isn't there (not "visible": avoids binding loops)
    property bool hasDetails: false
    signal activated()
    signal openSettings()
    signal openDetails()

    readonly property var m: root.m
    readonly property bool filled: active && !hasDetails
    readonly property color fill: filled ? m.primary : m.containerHighest
    readonly property color ink: filled ? m.primaryText : m.text
    implicitHeight: 64

    Rectangle {
        id: shape
        anchors.fill: parent
        radius: height / 2
        color: body.pressed ? tile.m.press(tile.fill, tile.ink)
             : body.containsMouse ? tile.m.hover(tile.fill, tile.ink) : tile.fill
        Behavior on color { ColorAnimation { duration: tile.m.medium2; easing.type: Easing.BezierSpline; easing.bezierCurve: tile.m.standardCurve } }
        scale: body.pressed || chipArea.pressed ? 0.95 : 1
        Behavior on scale { SpringAnimation { spring: 5; damping: 0.28; epsilon: 0.002 } }

        RowLayout {
            anchors { fill: parent; leftMargin: tile.hasDetails ? 10 : 18; rightMargin: 16 }
            spacing: tile.hasDetails ? 12 : 14

            // split tiles: the toggle chip
            Rectangle {
                id: chip
                visible: tile.hasDetails
                implicitWidth: 44; implicitHeight: 44
                radius: tile.active ? 14 : 22
                Behavior on radius { SpringAnimation { spring: 3.2; damping: 0.32; epsilon: 0.25 } }
                readonly property color base: tile.active ? tile.m.primary : tile.m.containerHigh
                readonly property color ink: tile.active ? tile.m.primaryText : tile.m.text
                color: chipArea.pressed ? tile.m.press(base, ink) : chipArea.containsMouse ? tile.m.hover(base, ink) : base
                Behavior on color { ColorAnimation { duration: tile.m.medium2 } }
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: 20; height: 20
                    source: tile.iconName
                    isMask: true; color: chip.ink
                    Behavior on color { ColorAnimation { duration: tile.m.medium2 } }
                }
                MouseArea {
                    id: chipArea
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: mouse => mouse.button === Qt.RightButton ? tile.openSettings() : tile.activated()
                    onPressAndHold: tile.openSettings()
                }
            }
            // simple tiles: a plain icon
            Kirigami.Icon {
                visible: !tile.hasDetails
                implicitWidth: 20; implicitHeight: 20
                source: tile.iconName
                isMask: true; color: tile.ink
                Behavior on color { ColorAnimation { duration: tile.m.medium2 } }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Text {
                    Layout.fillWidth: true
                    text: tile.title
                    color: tile.ink
                    elide: Text.ElideRight
                    font { family: tile.m.font; pixelSize: 14; weight: Font.Medium }
                    Behavior on color { ColorAnimation { duration: tile.m.medium2 } }
                }
                Text {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: tile.subtitle
                    color: tile.filled ? Qt.rgba(tile.ink.r, tile.ink.g, tile.ink.b, 0.78) : tile.m.textVariant
                    elide: Text.ElideRight
                    font { family: tile.m.font; pixelSize: 12 }
                    Behavior on color { ColorAnimation { duration: tile.m.medium2 } }
                }
            }
        }
    }

    MouseArea {
        id: body
        anchors.fill: parent
        anchors.leftMargin: tile.hasDetails ? 60 : 0
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) tile.openSettings()
            else if (tile.hasDetails) tile.openDetails()
            else tile.activated()
        }
        onPressAndHold: tile.openSettings()
    }
}
