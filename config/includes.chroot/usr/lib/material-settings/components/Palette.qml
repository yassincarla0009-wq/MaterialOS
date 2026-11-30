// Material You palette for Material OS apps — live from ~/.config/material-os/colors.json.
// Use as:  Palette { id: md; source: backend }   (backend needs colors() + colorsChanged(json)).
// Role names never start with "on" (QML reads onX as a signal handler): onPrimary -> primaryText.
import QtQuick

QtObject {
    id: pal
    property QtObject source
    property bool dark: true
    property var p: ({})
    property var raw: ({})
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

    function load(json) {
        try {
            const j = JSON.parse(json)
            raw = j
            const mode = j.mode === "light" ? "light" : "dark"
            dark = mode === "dark"
            p = j[mode] || {}
        } catch (e) {}
    }
    property Connections watcher: Connections {
        target: pal.source
        function onColorsChanged(json) { pal.load(json) }
    }
    Component.onCompleted: if (source) load(source.colors())
}
