// The cards to the left of Quick Settings: disk write rate and the hottest CPU sensor, each with the last
// two minutes as a graph. The samples are taken in main.qml (also while the panel is closed).
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

ColumnLayout {
    id: col
    readonly property var m: root.m
    spacing: 10

    function rate(bps) {
        const u = ["B/s", "KiB/s", "MiB/s", "GiB/s"]
        let i = 0
        while (bps >= 1024 && i < u.length - 1) { bps /= 1024; i++ }
        return (i === 0 ? Math.round(bps) : bps.toFixed(1)) + u[i]
    }
    readonly property real diskTop: {
        const v = root.writeHistory
        let hi = 0
        for (let i = 0; i < v.length; i++) hi = Math.max(hi, v[i])
        return Math.max(1024 * 1024, hi * 1.15)          // at least 1 MiB/s, so an idle disk shows a flat line
    }

    // ---- disk writes
    Rectangle {
        id: disk
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 150
        radius: 24
        color: col.m.containerHigh
        AppearAnim { target: disk; trigger: root.openCount; delay: 20; fromScale: 0.94 }

        Item {
            anchors { fill: parent; margins: 16; bottomMargin: 40 }
            // grid lines with their values, like the video's scale
            Repeater {
                model: 4
                delegate: Item {
                    required property int index
                    width: parent.width
                    y: parent.height * index / 3 - height / 2
                    height: 14
                    Text {
                        id: lbl
                        anchors.verticalCenter: parent.verticalCenter
                        text: col.rate(col.diskTop * (3 - index) / 3)
                        color: col.m.textVariant
                        font { family: col.m.font; pixelSize: 10 }
                    }
                    Rectangle {
                        anchors { left: lbl.right; leftMargin: 6; right: parent.right; verticalCenter: parent.verticalCenter }
                        height: 1
                        color: col.m.outlineVariant
                    }
                }
            }
            Graph {
                anchors { fill: parent; leftMargin: 62 }
                values: root.writeHistory
                maxValue: col.diskTop
                minValue: 0
                line: col.m.primary
            }
        }
        RowLayout {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 16 }
            spacing: 8
            Rectangle { implicitWidth: 4; implicitHeight: 14; radius: 2; color: col.m.primary }
            Text {
                text: "Write rate"
                color: col.m.text
                font { family: col.m.font; pixelSize: 12; weight: Font.Medium }
            }
            Item { Layout.fillWidth: true }
            Text {
                text: root.writeHistory.length ? col.rate(root.writeHistory[root.writeHistory.length - 1]) : "—"
                color: col.m.textVariant
                font { family: col.m.font; pixelSize: 12 }
            }
        }
    }

    // ---- CPU temperature
    Rectangle {
        id: temp
        Layout.fillWidth: true
        implicitHeight: tempCol.implicitHeight + 32
        radius: 24
        color: col.m.containerHigh
        AppearAnim { target: temp; trigger: root.openCount; delay: 60; fromScale: 0.94 }

        ColumnLayout {
            id: tempCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
            spacing: 2
            RowLayout {
                spacing: 8
                Rectangle {
                    implicitWidth: 28; implicitHeight: 28; radius: 9
                    color: col.m.secondaryContainer
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 16; height: 16
                        source: "cpu"
                        isMask: true; color: col.m.secondaryContainerText
                    }
                }
                Text {
                    text: "CPU temperature"
                    color: col.m.text
                    font { family: col.m.font; pixelSize: 13; weight: Font.Medium }
                }
            }
            RowLayout {
                Layout.topMargin: 6
                spacing: 2
                Text {
                    text: root.cpuTemp > 0 ? Math.round(root.cpuTemp) : "—"
                    color: col.m.primary
                    font { family: col.m.font; pixelSize: 44; weight: Font.Medium }
                }
                Text {
                    Layout.alignment: Qt.AlignBottom
                    Layout.bottomMargin: 8
                    visible: root.cpuTemp > 0
                    text: "°C"
                    color: col.m.primary
                    font { family: col.m.font; pixelSize: 18; weight: Font.Medium }
                }
            }
            Text {
                text: root.cpuTemp > 0 ? "Hottest CPU sensor" : "No temperature sensor found"
                color: col.m.textVariant
                font { family: col.m.font; pixelSize: 12 }
            }
            Graph {
                Layout.fillWidth: true
                Layout.topMargin: 6
                implicitHeight: 34
                visible: root.cpuTemp > 0
                values: root.tempHistory
                maxValue: 0; minValue: 0    // fit to the data
                line: col.m.primary
            }
            Text {
                Layout.topMargin: 2
                text: "Last 2 minutes"
                color: col.m.textVariant
                font { family: col.m.font; pixelSize: 11; weight: Font.Medium }
            }
        }
    }
}
