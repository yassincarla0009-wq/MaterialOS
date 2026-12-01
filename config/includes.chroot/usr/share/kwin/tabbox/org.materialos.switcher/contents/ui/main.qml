// Material You window switcher (Alt+Tab): window cards in a row, the chosen one outlined in the accent color.
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.kwin as KWin
import org.kde.kirigami as Kirigami

KWin.TabBoxSwitcher {
    id: tabBox

    Instantiator {
        active: tabBox.visible
        delegate: PlasmaCore.Dialog {
            location: PlasmaCore.Types.Floating
            visible: true
            flags: Qt.Popup | Qt.X11BypassWindowManagerHint
            x: tabBox.screenGeometry.x + (tabBox.screenGeometry.width - box.width) / 2
            y: tabBox.screenGeometry.y + (tabBox.screenGeometry.height - box.height) / 2

            mainItem: FocusScope {
                id: box
                focus: true
                readonly property real ratio: tabBox.screenGeometry.width / Math.max(1, tabBox.screenGeometry.height)
                readonly property int fit: Math.max(1, Math.min(list.count, Math.floor(tabBox.screenGeometry.width * 0.9 / list.cell)))
                width: Math.max(1, list.count > 0 ? fit : 1) * list.cell
                height: list.thumbH + 92

                ListView {
                    id: list
                    anchors.fill: parent
                    orientation: ListView.Horizontal
                    focus: true
                    clip: true
                    model: tabBox.model
                    currentIndex: tabBox.currentIndex
                    keyNavigationWraps: true
                    highlightMoveDuration: 180
                    highlightMoveVelocity: -1
                    preferredHighlightBegin: 0
                    preferredHighlightEnd: width
                    highlightRangeMode: ListView.ApplyRange
                    readonly property int thumbW: Math.round(Math.min(280, tabBox.screenGeometry.width / 5))
                    readonly property int thumbH: Math.round(thumbW / box.ratio)
                    readonly property int cell: thumbW + 32
                    onCurrentIndexChanged: tabBox.currentIndex = currentIndex

                    delegate: Item {
                        id: card
                        width: list.cell
                        height: list.height
                        readonly property bool on: ListView.isCurrentItem
                        Accessible.name: model.caption
                        Accessible.role: Accessible.ListItem
                        Rectangle {
                            anchors { fill: parent; margins: 4 }
                            radius: 24
                            color: card.on ? Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.26)
                                 : Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, area.containsMouse ? 0.09 : 0.04)
                            border { width: card.on ? 2 : 0; color: Kirigami.Theme.highlightColor }
                            Behavior on color { ColorAnimation { duration: 120 } }
                        }
                        Row {
                            id: head
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 18 }
                            spacing: 10
                            Kirigami.Icon { width: 28; height: 28; source: model.icon }
                            Text {
                                width: parent.width - 38
                                anchors.verticalCenter: parent.verticalCenter
                                text: model.caption
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: Kirigami.Theme.textColor
                                font { family: "Roboto"; pixelSize: 14; weight: card.on ? Font.Medium : Font.Normal }
                            }
                        }
                        Item {
                            anchors { left: parent.left; right: parent.right; top: head.bottom; bottom: parent.bottom; margins: 16; topMargin: 12; bottomMargin: 18 }
                            KWin.WindowThumbnail { anchors.fill: parent; wId: windowId }
                        }
                        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: tabBox.model.activate(index) }
                    }
                }
                Text {
                    anchors.centerIn: parent
                    visible: list.count === 0
                    text: "No open windows"
                    color: Kirigami.Theme.textColor
                    font { family: "Roboto"; pixelSize: 16 }
                }
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Left) list.decrementCurrentIndex()
                    else if (event.key === Qt.Key_Right) list.incrementCurrentIndex()
                }
            }
        }
    }
}
