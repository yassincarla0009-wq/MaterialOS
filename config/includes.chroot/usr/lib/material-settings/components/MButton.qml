// Material 3 button: style "filled" | "tonal" | "text" | "outlined"; springy press, state layers.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Rectangle {
    id: b
    property string text
    property string icon
    property string style: "filled"
    property bool danger: false
    signal clicked()

    readonly property color base: !enabled ? Qt.rgba(md.text.r, md.text.g, md.text.b, style === "filled" || style === "tonal" ? 0.12 : 0)
        : style === "filled" ? (danger ? md.error : md.primary)
        : style === "tonal" ? md.secondaryContainer : "transparent"
    readonly property color ink: !enabled ? Qt.rgba(md.text.r, md.text.g, md.text.b, 0.38)
        : style === "filled" ? (danger ? md.errorText : md.primaryText)
        : style === "tonal" ? md.secondaryContainerText : (danger ? md.error : md.primary)

    implicitWidth: row.implicitWidth + (icon ? 40 : 48)
    implicitHeight: 44
    radius: height / 2
    border.width: style === "outlined" ? 1 : 0
    border.color: md.outline
    color: area.pressed ? Qt.tint(base, Qt.rgba(ink.r, ink.g, ink.b, 0.12))
         : area.containsMouse ? Qt.tint(base, Qt.rgba(ink.r, ink.g, ink.b, 0.08)) : base
    Behavior on color { ColorAnimation { duration: 120 } }
    scale: area.pressed ? 0.95 : 1
    Behavior on scale { SpringAnimation { spring: 5; damping: 0.3; epsilon: 0.002 } }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 8
        Kirigami.Icon {
            visible: b.icon !== ""
            implicitWidth: 18; implicitHeight: 18
            source: b.icon
            isMask: true
            color: b.ink
        }
        Text {
            text: b.text
            color: b.ink
            font { family: md.font; pixelSize: 14; weight: Font.Medium }
        }
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; enabled: b.enabled; onClicked: b.clicked() }
}
