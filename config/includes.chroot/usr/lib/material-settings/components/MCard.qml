// Material 3 card: tonal surface, large rounded corners, content stacked inside.
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: card
    default property alias content: column.data
    property int padding: 8
    property alias spacing: column.spacing
    Layout.fillWidth: true
    implicitHeight: column.implicitHeight + padding * 2
    radius: 28
    color: md.containerLow
    ColumnLayout {
        id: column
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: card.padding }
        spacing: 2
    }
}
