// The lock screen's Sleep / Switch user buttons: tonal circles with a label, like Android's.
// Same API as KDE's ActionButton (text with & mnemonic, icon.name, clicked).
// SPDX-License-Identifier: LGPL-2.0-or-later
import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

QQC2.AbstractButton {
    id: b
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    implicitWidth: Math.max(72, label.implicitWidth)
    implicitHeight: 64 + 8 + label.implicitHeight
    Kirigami.MnemonicData.enabled: b.enabled && b.visible
    Kirigami.MnemonicData.controlType: Kirigami.MnemonicData.SecondaryControl
    Kirigami.MnemonicData.label: b.text
    Shortcut {
        enabled: !(RegExp(/\&[^\&]/).test(b.text))
        sequence: b.Kirigami.MnemonicData.sequence
        onActivated: b.clicked()
    }
    background: Item {}
    contentItem: Item {
        Rectangle {
            id: blob
            anchors.horizontalCenter: parent.horizontalCenter
            width: 64; height: 64
            radius: b.pressed ? 20 : 32
            Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, b.hovered || b.activeFocus ? 0.36 : 0.24)
            border { width: b.visualFocus ? 2 : 0; color: Kirigami.Theme.textColor }
            Kirigami.Icon { anchors.centerIn: parent; width: 26; height: 26; source: b.icon.name; isMask: true; color: Kirigami.Theme.textColor }
        }
        Text {
            id: label
            anchors { top: blob.bottom; topMargin: 8; horizontalCenter: parent.horizontalCenter }
            text: b.text.replace(/&(?!&)/, "").replace("&&", "&")
            color: Kirigami.Theme.textColor
            font { family: "Roboto"; pixelSize: 14; weight: Font.Medium }
        }
    }
    Keys.onEnterPressed: clicked()
    Keys.onReturnPressed: clicked()
    Accessible.name: label.text
}
