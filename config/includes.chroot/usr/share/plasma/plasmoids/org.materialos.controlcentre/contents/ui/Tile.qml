// Material You quick-settings tile (Material 3 Expressive): a pill that morphs into a rounded square
// when switched on, squishes on press with a spring, and shows M3 state layers on hover.
// Click toggles; right-click / long-press / the arrow opens details or settings.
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
    readonly property color fill: active ? m.primary : m.containerHighest
    readonly property color ink: active ? m.primaryText : m.text
    implicitHeight: 72

    Rectangle {
        id: shape
        anchors.fill: parent
        // shape morph: pill (off) <-> rounded square (on)
        radius: tile.active ? 22 : height / 2
        Behavior on radius { SpringAnimation { spring: 3.2; damping: 0.32; epsilon: 0.25 } }
        color: area.pressed ? tile.m.press(tile.fill, tile.ink)
             : area.containsMouse ? tile.m.hover(tile.fill, tile.ink) : tile.fill
        Behavior on color { ColorAnimation { duration: tile.m.medium2; easing.type: Easing.BezierSpline; easing.bezierCurve: tile.m.standardCurve } }

        // press squish with a spring, like Pixel's tiles
        scale: area.pressed ? 0.94 : 1
        Behavior on scale { SpringAnimation { spring: 5; damping: 0.28; epsilon: 0.002 } }

        RowLayout {
            anchors { fill: parent; leftMargin: 14; rightMargin: tile.hasDetails ? 6 : 18 }
            spacing: 12

            // icon in its own tonal circle (on) / plain (off)
            Rectangle {
                implicitWidth: 44; implicitHeight: 44
                radius: tile.active ? 14 : 22
                Behavior on radius { SpringAnimation { spring: 3.2; damping: 0.32; epsilon: 0.25 } }
                color: tile.active ? Qt.rgba(tile.ink.r, tile.ink.g, tile.ink.b, 0.10) : "transparent"
                Behavior on color { ColorAnimation { duration: tile.m.medium2 } }
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: 22; height: 22
                    source: tile.iconName
                    isMask: true; color: tile.ink
                    Behavior on color { ColorAnimation { duration: tile.m.medium2 } }
                }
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
                    color: tile.active ? Qt.rgba(tile.ink.r, tile.ink.g, tile.ink.b, 0.78) : tile.m.textVariant
                    elide: Text.ElideRight
                    font { family: tile.m.font; pixelSize: 12 }
                    Behavior on color { ColorAnimation { duration: tile.m.medium2 } }
                }
            }
            Rectangle {
                visible: tile.hasDetails
                implicitWidth: 40; implicitHeight: 40; radius: 20
                color: arrowArea.pressed ? Qt.rgba(tile.ink.r, tile.ink.g, tile.ink.b, 0.16)
                     : arrowArea.containsMouse ? Qt.rgba(tile.ink.r, tile.ink.g, tile.ink.b, 0.10) : "transparent"
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: 18; height: 18
                    source: "go-next"
                    isMask: true; color: tile.ink
                }
                MouseArea { id: arrowArea; anchors.fill: parent; hoverEnabled: true; onClicked: tile.openDetails() }
            }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        anchors.rightMargin: tile.hasDetails ? 52 : 0
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => mouse.button === Qt.RightButton ? tile.openSettings() : tile.activated()
        onPressAndHold: tile.openSettings()
    }
}
