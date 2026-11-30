// Page headline (Material 3 "headline medium") with optional supporting text.
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: t
    property string text
    property string subtitle
    Layout.fillWidth: true
    Layout.bottomMargin: 8
    spacing: 6
    Text {
        Layout.fillWidth: true
        text: t.text
        color: md.text
        font { family: md.font; pixelSize: 34 }
    }
    Text {
        Layout.fillWidth: true
        visible: text !== ""
        text: t.subtitle
        color: md.textVariant
        wrapMode: Text.WordWrap
        font { family: md.font; pixelSize: 15 }
    }
}
