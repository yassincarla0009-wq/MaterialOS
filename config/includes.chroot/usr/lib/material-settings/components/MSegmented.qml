// Material 3 segmented button: a row of choices, the selected one filled with a check.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Rectangle {
    id: seg
    property var options: []          // [{ value, text }]
    property string current
    signal picked(string value)
    Layout.fillWidth: true
    implicitHeight: 44
    radius: height / 2
    color: "transparent"
    border.width: 1
    border.color: md.outline
    clip: true

    RowLayout {
        anchors.fill: parent
        anchors.margins: 1
        spacing: 0
        Repeater {
            model: seg.options
            delegate: Rectangle {
                id: opt
                required property var modelData
                required property int index
                readonly property bool on: seg.current === modelData.value
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: index === 0 || index === seg.options.length - 1 ? height / 2 : 0
                color: on ? md.secondaryContainer : (oa.containsMouse ? Qt.rgba(md.text.r, md.text.g, md.text.b, 0.08) : "transparent")
                Behavior on color { ColorAnimation { duration: 150 } }
                Rectangle {
                    visible: opt.index > 0
                    width: 1; height: parent.height
                    color: md.outline
                }
                RowLayout {
                    anchors.centerIn: parent
                    spacing: 6
                    Kirigami.Icon {
                        visible: opt.on
                        implicitWidth: 16; implicitHeight: 16
                        source: "checkmark"; isMask: true; color: md.secondaryContainerText
                    }
                    Text {
                        text: opt.modelData.text
                        color: opt.on ? md.secondaryContainerText : md.text
                        font { family: md.font; pixelSize: 14; weight: Font.Medium }
                    }
                }
                MouseArea { id: oa; anchors.fill: parent; hoverEnabled: true; onClicked: seg.picked(opt.modelData.value) }
            }
        }
    }
}
