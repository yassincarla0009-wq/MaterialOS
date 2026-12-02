// Wallpaper & style — like Pixel's: preview, wallpapers, wallpaper colors or basic colors, dark theme.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import "../components"

ColumnLayout {
    id: page
    spacing: 12
    property var walls: []
    property bool busy: false
    property string look: ""          // "", "asking", "working", "done", "failed"
    readonly property string seed: md.raw.seed || "#6750A4"
    readonly property bool fromWallpaper: (md.raw.source || "") !== "custom"
    readonly property string currentWall: md.raw.source && md.raw.source !== "custom" ? md.raw.source : ""
    // Material "basic colors" seeds, like Pixel's
    readonly property var basics: ["#6750A4", "#1E66D0", "#00796B", "#2E7D32", "#B26A00", "#C2185B", "#5D4037", "#455A64"]

    Component.onCompleted: walls = JSON.parse(backend.wallpapers())
    Connections {
        target: backend
        function onTaskDone(task, code) {
            if (task === "wallpaper" || task === "colors") page.busy = false
            if (task === "look") page.look = code === 0 ? "done" : "failed"
        }
    }

    MTitle { text: "Wallpaper & style" }

    // ---- preview: wallpaper with a mini shelf and the color roles
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 300
        radius: 32
        color: md.containerHigh
        clip: true
        Image {
            anchors.fill: parent
            source: page.currentWall ? "file://" + page.currentWall : "file:///usr/share/wallpapers/MaterialOS/contents/images/2560x1440.png"
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 1200
            opacity: page.busy ? 0.5 : 1
            Behavior on opacity { NumberAnimation { duration: 200 } }
        }
        // mini shelf
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 14 }
            height: 40; radius: 20
            color: Qt.rgba(md.container.r, md.container.g, md.container.b, 0.9)
            Rectangle { x: 6; anchors.verticalCenter: parent.verticalCenter; width: 28; height: 28; radius: 14; color: md.primaryContainer }
            Row {
                anchors.centerIn: parent
                spacing: 8
                Repeater { model: 4; Rectangle { width: 24; height: 24; radius: 12; color: index % 2 ? md.secondaryContainer : md.tertiaryContainer } }
            }
            Rectangle {
                anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                width: 86; height: 28; radius: 14
                color: md.containerHighest
            }
        }
        // mini quick settings
        Rectangle {
            anchors { right: parent.right; bottom: parent.bottom; rightMargin: 14; bottomMargin: 64 }
            width: 200; height: 160; radius: 24
            color: md.container
            Column {
                anchors.fill: parent; anchors.margins: 12; spacing: 8
                Rectangle { width: parent.width; height: 22; radius: 11; color: md.primary }
                Grid {
                    columns: 2; spacing: 8
                    Repeater {
                        model: 4
                        Rectangle { width: 82; height: 36; radius: index === 0 ? 12 : 18; color: index === 0 ? md.primary : md.containerHighest }
                    }
                }
            }
        }
        QQC2.BusyIndicator { anchors.centerIn: parent; running: page.busy; visible: running }
    }

    // ---- wallpapers
    MSection { text: "Wallpapers" }
    Flow {
        Layout.fillWidth: true
        spacing: 12
        Repeater {
            model: page.walls
            delegate: Rectangle {
                id: w
                required property var modelData
                readonly property bool current: page.currentWall === modelData.path
                width: 176; height: 112
                radius: current ? 16 : 24
                Behavior on radius { SpringAnimation { spring: 3.2; damping: 0.32; epsilon: 0.25 } }
                color: md.containerHigh
                border.width: current ? 3 : 0
                border.color: md.primary
                clip: true
                scale: wa.pressed ? 0.94 : 1
                Behavior on scale { SpringAnimation { spring: 5; damping: 0.3; epsilon: 0.002 } }
                Image {
                    anchors.fill: parent
                    anchors.margins: w.current ? 3 : 0
                    source: "file://" + w.modelData.path
                    sourceSize.width: 360
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
                MouseArea {
                    id: wa
                    anchors.fill: parent
                    onClicked: { page.busy = true; backend.setWallpaper(w.modelData.path) }
                }
            }
        }
    }

    // ---- colors
    MSection { text: "Colors" }
    MCard {
        padding: 18
        spacing: 14
        Text { text: "Wallpaper colors"; color: md.text; font { family: md.font; pixelSize: 15 } }
        Row {
            spacing: 14
            Swatch {
                seedColor: page.seed
                chosen: page.fromWallpaper
                onPicked: { page.busy = true; backend.setColors("", md.dark ? "dark" : "light") }
            }
        }
        Text { text: "Basic colors"; color: md.text; font { family: md.font; pixelSize: 15 } }
        Flow {
            Layout.fillWidth: true
            spacing: 14
            Repeater {
                model: page.basics
                delegate: Swatch {
                    required property string modelData
                    seedColor: modelData
                    chosen: !page.fromWallpaper && page.seed.toUpperCase() === modelData.toUpperCase()
                    onPicked: { page.busy = true; backend.setColors(modelData, md.dark ? "dark" : "light") }
                }
            }
        }
    }
    MCard {
        MItem {
            icon: "weather-clear-night"
            title: "Dark theme"
            subtitle: "Easier on your eyes at night, saves battery on some screens"
            iconFill: md.tertiaryContainer; iconInk: md.tertiaryContainerText
            MSwitch {
                checked: md.dark
                onToggled: on => { page.busy = true; backend.setColors(page.fromWallpaper ? "" : page.seed, on ? "dark" : "light") }
            }
        }
    }

    MCard {
        MItem {
            icon: "edit-undo"
            title: "Reset to the Material OS look"
            subtitle: page.look === "working" ? "Putting it back…"
                : page.look === "done" ? "Done. Log out and back in to see all of it."
                : page.look === "failed" ? "Some of it couldn't be put back. Log out and back in, then try again."
                : "Theme, colors, icons, cursor, windows, menus and apps back the way Material OS made them. Your wallpaper, files and taskbar stay."
            iconFill: md.secondaryContainer; iconInk: md.secondaryContainerText
        }
        RowLayout {
            Layout.leftMargin: 16
            Layout.bottomMargin: 8
            spacing: 12
            MButton {
                visible: page.look !== "asking"
                text: page.look === "working" ? "Resetting…" : "Reset look"
                style: "tonal"
                enabled: page.look !== "working"
                onClicked: page.look = "asking"
            }
            Text {
                visible: page.look === "asking"
                text: "Put the Material OS look back?"
                color: md.text
                font { family: md.font; pixelSize: 15 }
            }
            MButton {
                visible: page.look === "asking"
                text: "Yes, reset"
                onClicked: { page.look = "working"; backend.resetLook() }
            }
            MButton {
                visible: page.look === "asking"
                text: "Cancel"
                style: "text"
                onClicked: page.look = ""
            }
        }
    }

    // Pixel-style color swatch: a circle split into the seed's tones
    component Swatch: Item {
        id: sw
        property color seedColor
        property bool chosen: false
        signal picked()
        width: 64; height: 64
        Rectangle {
            anchors.centerIn: parent
            width: sw.chosen ? 64 : 56; height: width; radius: width / 2
            Behavior on width { SpringAnimation { spring: 4; damping: 0.3; epsilon: 0.2 } }
            color: "transparent"
            border.width: sw.chosen ? 3 : 0
            border.color: md.primary
            Canvas {        // left half: seed, top-right: light tone, bottom-right: dark tone
                anchors.centerIn: parent
                width: 52; height: 52
                onPaint: {
                    const g = getContext("2d"), r = 26
                    g.reset()
                    const slice = (from, to, col) => { g.beginPath(); g.moveTo(r, r); g.arc(r, r, r, from, to); g.closePath(); g.fillStyle = col; g.fill() }
                    slice(Math.PI / 2, Math.PI * 1.5, sw.seedColor)
                    slice(Math.PI * 1.5, Math.PI * 2, Qt.lighter(sw.seedColor, 1.6))
                    slice(0, Math.PI / 2, Qt.darker(sw.seedColor, 1.5))
                }
            }
            Kirigami.Icon {
                anchors.centerIn: parent
                visible: sw.chosen
                width: 22; height: 22
                source: "checkmark"; isMask: true; color: "white"
            }
        }
        MouseArea { anchors.fill: parent; onClicked: sw.picked() }
    }
}
