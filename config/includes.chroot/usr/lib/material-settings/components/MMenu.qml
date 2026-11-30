// Material You context menu: a tonal card that grows out of the click point, items cascading in.
// entries: [{ icon, text, action, danger?, enabled? }] — an entry { separator: true } draws a divider.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

QQC2.Popup {
    id: menu
    property var entries: []
    property int openCount: 0
    padding: 8
    focus: true
    closePolicy: QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnPressOutside
    onAboutToShow: openCount++

    function openAt(item, px, py) {
        const p = item.mapToItem(parent, px, py)
        x = Math.max(8, Math.min(p.x, parent.width - implicitWidth - 8))
        y = Math.max(8, Math.min(p.y, parent.height - implicitHeight - 8))
        transformOrigin = p.y > y + 4 ? QQC2.Popup.Bottom : QQC2.Popup.TopLeft
        open()
    }

    background: Kirigami.ShadowedRectangle {
        radius: 24
        color: md.containerHigh
        shadow.size: 22
        shadow.yOffset: 6
        shadow.color: Qt.rgba(0, 0, 0, 0.35)
    }
    enter: Transition {
        ParallelAnimation {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 140; easing.type: Easing.OutCubic }
            NumberAnimation { property: "scale"; from: 0.8; to: 1; duration: 380; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
        }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; to: 0; duration: 120; easing.type: Easing.InCubic }
    }

    contentItem: ColumnLayout {
        spacing: 0
        Repeater {
            model: menu.entries
            delegate: Item {
                id: entry
                required property var modelData
                required property int index
                readonly property bool sep: modelData.separator === true
                readonly property bool usable: modelData.enabled !== false
                Layout.fillWidth: true
                implicitWidth: sep ? 220 : Math.max(220, row.implicitWidth + 36)
                implicitHeight: sep ? 9 : 48

                Rectangle {
                    visible: entry.sep
                    anchors.centerIn: parent
                    width: parent.width - 24; height: 1
                    color: md.outlineVariant
                }
                Rectangle {
                    visible: !entry.sep
                    anchors.fill: parent
                    radius: 16
                    color: area.pressed ? Qt.rgba(md.text.r, md.text.g, md.text.b, 0.12)
                         : area.containsMouse ? Qt.rgba(md.text.r, md.text.g, md.text.b, 0.08) : "transparent"
                }
                RowLayout {
                    id: row
                    visible: !entry.sep
                    anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                    spacing: 14
                    opacity: entry.usable ? 1 : 0.38
                    Kirigami.Icon {
                        implicitWidth: 20; implicitHeight: 20
                        source: entry.modelData.icon || ""
                        isMask: true
                        color: entry.modelData.danger ? md.error : md.textVariant
                    }
                    Text {
                        text: entry.modelData.text || ""
                        color: entry.modelData.danger ? md.error : md.text
                        font { family: md.font; pixelSize: 14 }
                    }
                }
                MouseArea {
                    id: area
                    anchors.fill: parent
                    enabled: !entry.sep && entry.usable
                    hoverEnabled: true
                    onClicked: { menu.close(); entry.modelData.action() }
                }
                // cascade in
                Connections { target: menu; function onOpenCountChanged() { cascade.restart() } }
                SequentialAnimation {
                    id: cascade
                    ScriptAction { script: { entry.opacity = 0; shift.y = -6 } }
                    PauseAnimation { duration: 20 + entry.index * 22 }
                    ParallelAnimation {
                        NumberAnimation { target: entry; property: "opacity"; to: 1; duration: 160 }
                        NumberAnimation { target: shift; property: "y"; to: 0; duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
                    }
                }
                transform: Translate { id: shift }
            }
        }
    }
}
