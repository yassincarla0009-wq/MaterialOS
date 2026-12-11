// Material You colors + motion for the Material Shell.
// Colors come from ~/.config/material-os/colors.json (written by material-colors from the
// wallpaper). That file is watched: KDE's color signals don't reach everything that sits in the panel.
// Role names never start with "on" (QML would read "onPrimary" as a signal handler): onX -> xText.
import QtQuick
import QtCore
import Qt.labs.folderlistmodel
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

Item {
    id: md
    visible: false

    property bool dark: true
    property var p: ({})
    function c(role, fallback) { return p[role] !== undefined ? p[role] : fallback }

    readonly property color primary: c("primary", "#D0BCFF")
    readonly property color primaryText: c("onPrimary", "#381E72")
    readonly property color primaryContainer: c("primaryContainer", "#4F378B")
    readonly property color primaryContainerText: c("onPrimaryContainer", "#EADDFF")
    readonly property color secondary: c("secondary", "#CCC2DC")
    readonly property color secondaryContainer: c("secondaryContainer", "#4A4458")
    readonly property color secondaryContainerText: c("onSecondaryContainer", "#E8DEF8")
    readonly property color tertiary: c("tertiary", "#EFB8C8")
    readonly property color tertiaryContainer: c("tertiaryContainer", "#633B48")
    readonly property color tertiaryContainerText: c("onTertiaryContainer", "#FFD8E4")
    readonly property color error: c("error", "#F2B8B5")
    readonly property color surface: c("surface", "#141218")
    readonly property color containerLowest: c("surfaceContainerLowest", "#0F0D13")
    readonly property color containerLow: c("surfaceContainerLow", "#1D1B20")
    readonly property color container: c("surfaceContainer", "#211F26")
    readonly property color containerHigh: c("surfaceContainerHigh", "#2B2930")
    readonly property color containerHighest: c("surfaceContainerHighest", "#36343B")
    readonly property color text: c("onSurface", "#E6E0E9")
    readonly property color textVariant: c("onSurfaceVariant", "#CAC4D0")
    readonly property color outline: c("outline", "#938F99")
    readonly property color outlineVariant: c("outlineVariant", "#49454F")
    readonly property color inverseSurface: c("inverseSurface", "#E6E0E9")
    readonly property color inverseText: c("inverseOnSurface", "#322F35")
    readonly property string font: "Roboto"

    // state layers (M3: hover 8%, press 10-12% of the content color)
    function hover(base, ink) { return Qt.tint(base, Qt.rgba(ink.r, ink.g, ink.b, 0.08)) }
    function press(base, ink) { return Qt.tint(base, Qt.rgba(ink.r, ink.g, ink.b, 0.12)) }

    // Material 3 motion tokens
    readonly property var emphasizedDecelerate: [0.05, 0.7, 0.1, 1.0, 1, 1]
    readonly property var emphasizedAccelerate: [0.3, 0.0, 0.8, 0.15, 1, 1]
    readonly property var standardCurve: [0.2, 0.0, 0.0, 1.0, 1, 1]
    readonly property int short4: 200
    readonly property int medium2: 300
    readonly property int medium4: 400
    readonly property int long2: 500

    P5Support.DataSource {
        id: reader
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source)
            try {
                const j = JSON.parse(data.stdout)
                const mode = j.mode === "light" ? "light" : "dark"
                md.dark = mode === "dark"
                md.p = j[mode]
            } catch (e) { /* no colors.json yet: keep the baseline palette */ }
        }
    }
    function reload() {
        // a unique source name each time, or the engine would hand back the cached result
        reader.connectSource("cat \"$HOME/.config/material-os/colors.json\" 2>/dev/null # " + Date.now())
    }
    FolderListModel {
        id: watch
        folder: StandardPaths.writableLocation(StandardPaths.HomeLocation) + "/.config/material-os"
        nameFilters: ["colors.json"]
        showDirs: false
    }
    Connections {
        target: watch
        function onDataChanged() { again.restart() }
        function onRowsInserted() { again.restart() }
        function onModelReset() { again.restart() }
    }
    readonly property color schemeHighlight: Kirigami.Theme.highlightColor
    readonly property color schemeBackground: Kirigami.Theme.backgroundColor
    readonly property color schemeText: Kirigami.Theme.textColor
    onSchemeHighlightChanged: again.restart()
    onSchemeBackgroundChanged: again.restart()
    onSchemeTextChanged: again.restart()
    Timer { id: again; interval: 200; onTriggered: md.reload() }
    Component.onCompleted: reload()
}
