// Material 3 filled text field.
import QtQuick
import QtQuick.Controls as QQC2

QQC2.TextField {
    id: f
    implicitHeight: 52
    color: md.text
    placeholderTextColor: md.textVariant
    font { family: md.font; pixelSize: 15 }
    leftPadding: 18; rightPadding: 18
    background: Rectangle {
        radius: 16
        color: md.containerHighest
        border.width: f.activeFocus ? 2 : 0
        border.color: md.primary
    }
}
