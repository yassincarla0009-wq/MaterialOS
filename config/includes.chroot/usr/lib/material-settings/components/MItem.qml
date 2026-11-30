// Material 3 list item: tonal icon circle, title + supporting text, optional trailing item.
// Hover/press state layers and a springy press; set `clickable` to get clicked().
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Rectangle {
    id: item
    property string icon
    property string title
    property string subtitle
    property color iconFill: md.secondaryContainer
    property color iconInk: md.secondaryContainerText
    property bool clickable: false
    property bool selected: false
    default property alias trailing: trail.data
    signal clicked()

    Layout.fillWidth: true
    implicitHeight: Math.max(64, row.implicitHeight + 20)
    radius: 22
    readonly property color base: selected ? md.secondaryContainer : "transparent"
    color: area.pressed && clickable ? Qt.rgba(md.text.r, md.text.g, md.text.b, 0.12)
         : area.containsMouse && clickable ? Qt.rgba(md.text.r, md.text.g, md.text.b, 0.08) : base
    Behavior on color { ColorAnimation { duration: 120 } }
    scale: area.pressed && clickable ? 0.98 : 1
    Behavior on scale { SpringAnimation { spring: 5; damping: 0.3; epsilon: 0.002 } }

    MouseArea {
        id: area
        anchors.fill: parent
        enabled: item.clickable
        hoverEnabled: true
        onClicked: item.clicked()
    }

    RowLayout {
        id: row
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 14; rightMargin: 14 }
        spacing: 16
        Rectangle {
            visible: item.icon !== ""
            implicitWidth: 40; implicitHeight: 40; radius: 20
            color: item.iconFill
            Kirigami.Icon {
                anchors.centerIn: parent
                width: 22; height: 22
                source: item.icon
                isMask: true
                color: item.iconInk
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Text {
                Layout.fillWidth: true
                text: item.title
                color: md.text
                elide: Text.ElideRight
                font { family: md.font; pixelSize: 16 }
            }
            Text {
                Layout.fillWidth: true
                visible: text !== ""
                text: item.subtitle
                color: md.textVariant
                wrapMode: Text.WordWrap
                font { family: md.font; pixelSize: 14 }
            }
        }
        RowLayout { id: trail; spacing: 8 }
    }
}
