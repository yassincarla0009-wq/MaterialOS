// Material Settings — Material You 3 settings app for Material OS.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import "components"

QQC2.ApplicationWindow {
    id: app
    width: Math.min(1180, Screen.desktopAvailableWidth - 24); height: Math.min(780, Screen.desktopAvailableHeight - 90)
    minimumWidth: standalone ? 560 : 900
    minimumHeight: 460
    visible: true
    title: standalone && startPage === "magisk" ? "Magisk Installer" : standalone && startPage === "update" ? "Material Update" : standalone && startPage === "dualboot" ? "Dual Boot" : "Settings"
    color: md.surface
    font.family: "Roboto"

    // ------------------------------------------------------------ Material You palette (live)
    QtObject {
        id: md
        property bool dark: true
        property var p: ({})
        function c(role, fallback) { return p[role] !== undefined ? p[role] : fallback }
        readonly property color primary: c("primary", "#D0BCFF")
        readonly property color primaryText: c("onPrimary", "#381E72")
        readonly property color primaryContainer: c("primaryContainer", "#4F378B")
        readonly property color primaryContainerText: c("onPrimaryContainer", "#EADDFF")
        readonly property color secondaryContainer: c("secondaryContainer", "#4A4458")
        readonly property color secondaryContainerText: c("onSecondaryContainer", "#E8DEF8")
        readonly property color tertiaryContainer: c("tertiaryContainer", "#633B48")
        readonly property color tertiaryContainerText: c("onTertiaryContainer", "#FFD8E4")
        readonly property color error: c("error", "#F2B8B5")
        readonly property color errorText: c("onError", "#601410")
        readonly property color errorContainer: c("errorContainer", "#8C1D18")
        readonly property color errorContainerText: c("onErrorContainer", "#F9DEDC")
        readonly property color surface: c("surface", "#141218")
        readonly property color containerLow: c("surfaceContainerLow", "#1D1B20")
        readonly property color container: c("surfaceContainer", "#211F26")
        readonly property color containerHigh: c("surfaceContainerHigh", "#2B2930")
        readonly property color containerHighest: c("surfaceContainerHighest", "#36343B")
        readonly property color text: c("onSurface", "#E6E0E9")
        readonly property color textVariant: c("onSurfaceVariant", "#CAC4D0")
        readonly property color outline: c("outline", "#938F99")
        readonly property color outlineVariant: c("outlineVariant", "#49454F")
        readonly property string font: "Roboto"
        property var raw: ({})
        function load(json) {
            try {
                const j = JSON.parse(json)
                raw = j
                const mode = j.mode === "light" ? "light" : "dark"
                dark = mode === "dark"
                p = j[mode] || {}
            } catch (e) {}
        }
    }
    Connections { target: backend; function onColorsChanged(json) { md.load(json) } }
    Component.onCompleted: md.load(backend.colors())

    // ------------------------------------------------------------ categories
    readonly property var categories: [
        { id: "network",   title: "Network & internet", sub: "Wi-Fi, airplane mode",            icon: "network-wireless",               tone: "primary" },
        { id: "bluetooth", title: "Connected devices",  sub: "Bluetooth",                        icon: "network-bluetooth",              tone: "primary" },
        { id: "display",   title: "Display",            sub: "Size, resolution, night light",   icon: "video-display",                  tone: "secondary" },
        { id: "taskbar",   title: "Home screen & taskbar", sub: "Start button, taskbar, status bar", icon: "dashboard",                    tone: "secondary" },
        { id: "wallpaper", title: "Wallpaper & style",  sub: "Colors, dark theme, wallpapers",  icon: "preferences-desktop-wallpaper",  tone: "tertiary" },
        { id: "sound",     title: "Sound",              sub: "Volume, output",                   icon: "audio-volume-high",              tone: "secondary" },
        { id: "battery",   title: "Battery",            sub: "Battery level, power mode",        icon: "battery-080",                    tone: "primary" },
        { id: "storage",   title: "Storage",            sub: "Space used, trash",                icon: "drive-harddisk",                 tone: "secondary" },
        { id: "dualboot",  title: "Dual boot",          sub: "Add another Linux to the boot menu", icon: "system-reboot",                 tone: "secondary" },
        { id: "android",   title: "Android",            sub: "Android apps, Google Play",        icon: "smartphone",                     tone: "tertiary" },
        { id: "magisk",    title: "Magisk & root",      sub: "Root for Android apps",            icon: "security-medium",                tone: "tertiary" },
        { id: "update",    title: "Updates",            sub: "Keep Material OS up to date",      icon: "system-software-update",         tone: "primary" },
        { id: "system",    title: "System",             sub: "About, updates, date & time",      icon: "computer",                       tone: "secondary" }
    ]
    readonly property var aliases: ({ "users": "system", "notifications": "sound", "wifi": "network", "about": "system" })
    property string page: {
        const p = aliases[startPage] || startPage
        return categories.some(c => c.id === p) ? p : "network"
    }
    function toneFill(t) { return t === "primary" ? md.primaryContainer : t === "tertiary" ? md.tertiaryContainer : md.secondaryContainer }
    function toneInk(t) { return t === "primary" ? md.primaryContainerText : t === "tertiary" ? md.tertiaryContainerText : md.secondaryContainerText }
    function pageFile(id) { return "pages/" + id.charAt(0).toUpperCase() + id.slice(1) + ".qml" }

    // ------------------------------------------------------------ layout
    RowLayout {
        anchors.fill: parent
        spacing: 0

        // categories (hidden in standalone apps like Magisk Installer)
        ColumnLayout {
            visible: !standalone
            Layout.preferredWidth: 360
            Layout.maximumWidth: 360
            Layout.fillWidth: false
            Layout.fillHeight: true
            Layout.margins: 12
            spacing: 10

            Text {
                Layout.leftMargin: 16; Layout.topMargin: 14; Layout.bottomMargin: 4
                text: "Settings"
                color: md.text
                font { family: md.font; pixelSize: 36 }
            }
            MField {
                id: search
                Layout.fillWidth: true
                placeholderText: "Search settings"
                leftPadding: 48
                background: Rectangle {
                    radius: height / 2
                    color: md.containerHigh
                    border.width: search.activeFocus ? 2 : 0
                    border.color: md.primary
                    Kirigami.Icon {
                        anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
                        width: 20; height: 20; source: "search"; isMask: true; color: md.textVariant
                    }
                }
            }
            ListView {
                id: nav
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: app.categories.filter(c => !search.text || (c.title + " " + c.sub).toLowerCase().includes(search.text.toLowerCase()))
                delegate: MItem {
                    required property var modelData
                    width: ListView.view.width
                    icon: modelData.icon
                    title: modelData.title
                    subtitle: modelData.sub
                    iconFill: app.toneFill(modelData.tone)
                    iconInk: app.toneInk(modelData.tone)
                    clickable: true
                    selected: app.page === modelData.id
                    radius: 32
                    onClicked: app.page = modelData.id
                }
                footer: MItem {
                    width: ListView.view.width
                    icon: "configure"
                    title: "Advanced settings"
                    subtitle: "KDE System Settings, for everything else"
                    clickable: true
                    radius: 32
                    onClicked: backend.launch("systemsettings")
                }
            }
        }

        // the page, on a rounded surface
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: standalone ? 0 : 12
            Layout.leftMargin: standalone ? 0 : 0
            radius: standalone ? 0 : 32
            color: standalone ? md.surface : md.container
            clip: true

            QQC2.ScrollView {
                id: scroller
                anchors.fill: parent
                anchors.margins: standalone ? 24 : 32
                contentWidth: availableWidth
                QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                Loader {
                    id: pageLoader
                    width: scroller.availableWidth
                    source: app.pageFile(app.page)
                    transform: Scale { id: pageScale; origin.x: pageLoader.width / 2; origin.y: 0 }
                    onLoaded: fadeIn.restart()
                }
            }
        }
    }

    // Material "fade through": the old page fades out quickly, the new one fades in and scales up
    onPageChanged: fadeIn.stop()
    SequentialAnimation {
        id: fadeIn
        ScriptAction { script: { pageLoader.opacity = 0; pageScale.xScale = pageScale.yScale = 0.94; scroller.contentItem.contentY = 0 } }
        ParallelAnimation {
            NumberAnimation { target: pageLoader; property: "opacity"; to: 1; duration: 220; easing.type: Easing.OutCubic }
            NumberAnimation { target: pageScale; properties: "xScale,yScale"; to: 1; duration: 450; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
        }
    }
}
