// Control Centre as a status bar along the top (Googlebook / Android style): the time and date on the left,
// Wi-Fi, sound and battery on the right. Click anywhere on it for the quick settings.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

MouseArea {
    id: bar
    readonly property var m: root.m
    Layout.fillWidth: true
    Layout.fillHeight: true
    Layout.minimumWidth: 200
    hoverEnabled: true
    onClicked: root.expanded = !root.expanded

    Rectangle {
        anchors.fill: parent
        color: bar.containsMouse || root.expanded ? Qt.rgba(bar.m.text.r, bar.m.text.g, bar.m.text.b, 0.06) : "transparent"
        Behavior on color { ColorAnimation { duration: 150 } }
    }
    RowLayout {
        anchors { fill: parent; leftMargin: 18; rightMargin: 18 }
        spacing: 10
        Text {
            text: Qt.formatTime(root.now, Qt.locale().timeFormat(Locale.ShortFormat))
            color: bar.m.text
            font { family: bar.m.font; pixelSize: 14; weight: Font.Medium }
        }
        Text {
            text: Qt.formatDate(root.now, "ddd, MMM d")
            color: bar.m.textVariant
            font { family: bar.m.font; pixelSize: 13 }
        }
        Item { Layout.fillWidth: true }
        Repeater {
            model: [root.wifiIcon, root.volumeIcon, root.batteryPercent >= 0 ? root.batteryIcon : ""]
            delegate: Kirigami.Icon {
                required property string modelData
                visible: modelData !== ""
                source: modelData
                implicitWidth: 17; implicitHeight: 17
                isMask: true; color: bar.m.text
            }
        }
        Text {
            visible: root.batteryPercent >= 0
            text: root.batteryPercent + "%"
            color: bar.m.text
            font { family: bar.m.font; pixelSize: 13; weight: Font.Medium }
        }
    }
}
