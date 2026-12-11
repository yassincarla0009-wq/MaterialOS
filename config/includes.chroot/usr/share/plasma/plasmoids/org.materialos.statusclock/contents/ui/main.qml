/*
 * Material OS status bar clock — the time and date on the left of the top bar (Googlebook / Pixel style).
 * Click it for a month calendar. The calendar sits behind a Loader, so if KDE's calendar module is
 * missing only the popup is lost, never the clock.
 */
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    Material { id: materialColors }
    readonly property Item m: materialColors
    property date now: new Date()
    Timer { interval: 1000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.now = new Date() }

    Plasmoid.title: "Clock"
    Plasmoid.icon: "preferences-system-time"
    toolTipMainText: Qt.formatDate(now, "dddd, d MMMM yyyy")
    toolTipSubText: ""
    preferredRepresentation: compactRepresentation
    hideOnWindowDeactivate: true

    compactRepresentation: MouseArea {
        id: chip
        readonly property var m: root.m
        Layout.minimumWidth: row.implicitWidth + 24
        Layout.preferredWidth: row.implicitWidth + 24
        Layout.fillHeight: true
        hoverEnabled: true
        onClicked: root.expanded = !root.expanded

        Rectangle {
            anchors.centerIn: parent
            width: parent.width - 4
            height: Math.min(parent.height - 6, 28)
            radius: height / 2
            // a soft chip, so the time stays readable on a see-through bar over any wallpaper
            color: root.expanded ? chip.m.primary
                 : chip.containsMouse ? chip.m.hover(chip.m.containerHigh, chip.m.text)
                 : Qt.rgba(chip.m.containerHigh.r, chip.m.containerHigh.g, chip.m.containerHigh.b, 0.78)
            Behavior on color { ColorAnimation { duration: 150 } }
        }
        RowLayout {
            id: row
            anchors.centerIn: parent
            spacing: 8
            Text {
                text: Qt.formatTime(root.now, Qt.locale().timeFormat(Locale.ShortFormat))
                color: root.expanded ? chip.m.primaryText : chip.m.text
                font { family: chip.m.font; pixelSize: 14; weight: Font.Medium }
            }
            Text {
                text: Qt.formatDate(root.now, "ddd, MMM d")
                color: root.expanded ? chip.m.primaryText : chip.m.textVariant
                font { family: chip.m.font; pixelSize: 13 }
            }
        }
    }

    fullRepresentation: Item {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 20
        Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        Layout.minimumHeight: Kirigami.Units.gridUnit * 20
        Layout.preferredHeight: Kirigami.Units.gridUnit * 20
        ColumnLayout {
            anchors { fill: parent; margins: 8 }
            spacing: 4
            Text {
                text: Qt.formatDate(root.now, "dddd")
                color: root.m.primary
                font { family: root.m.font; pixelSize: 15; weight: Font.Medium }
            }
            Text {
                text: Qt.formatDate(root.now, "d MMMM yyyy")
                color: root.m.text
                font { family: root.m.font; pixelSize: 26 }
            }
            Loader {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.topMargin: 8
                source: "Calendar.qml"
            }
        }
    }
}
