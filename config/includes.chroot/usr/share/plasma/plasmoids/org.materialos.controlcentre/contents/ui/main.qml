/*
 * Material OS Control Centre — the status pill on the shelf (Wi-Fi, sound, battery, clock) and the
 * Material You quick settings panel it opens. Colors follow the wallpaper (Material.qml); every
 * system integration lives in its own file behind a Loader, so a missing service (no Bluetooth,
 * no battery…) never breaks the panel.
 */
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    Material { id: materialColors }          // a child, so it hears about color changes
    readonly property Item m: materialColors

    // run a shell command (detached from the panel)
    P5Support.DataSource {
        id: runner
        engine: "executable"
        onNewData: (source, data) => disconnectSource(source)
    }
    function run(cmd) { runner.connectSource(cmd) }
    // the Material Settings app (a page name like "bluetooth" opens that page); KDE's as a fallback
    function openSettings(page) {
        root.expanded = false
        run("material-settings " + (page || "") + " || systemsettings")
    }

    // shared state the pill and the panel both show (filled in by the status loaders below)
    property string wifiIcon: "network-wireless-disconnected"
    property string volumeIcon: "audio-volume-medium"
    property string batteryIcon: ""
    property int batteryPercent: -1
    property bool charging: false
    property date now: new Date()
    property int openCount: 0          // bumped on every open: restarts the entrance animations

    Timer { interval: 5000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.now = new Date() }

    Loader { source: "status/NetworkStatus.qml"; asynchronous: true }
    Loader { source: "status/VolumeStatus.qml"; asynchronous: true }
    Loader { source: "status/BatteryStatus.qml"; asynchronous: true }
    ChargingOsd { m: root.m }
    readonly property bool statusBar: Plasmoid.configuration.layout === "statusbar"

    onExpandedChanged: {
        if (root.expanded) {
            root.now = new Date()
            root.openCount++
        }
    }

    Plasmoid.title: "Control Centre"
    Plasmoid.icon: "preferences-system"
    toolTipMainText: Qt.formatTime(now, Qt.locale().timeFormat(Locale.ShortFormat))
    toolTipSubText: Qt.formatDate(now, "dddd, d MMMM") + (batteryPercent >= 0 ? "  ·  Battery " + batteryPercent + "%" : "")
    preferredRepresentation: compactRepresentation
    hideOnWindowDeactivate: true

    compactRepresentation: root.statusBar ? statusBarRep : pillRep
    Component { id: pillRep; StatusPill {} }
    Component { id: statusBarRep; StatusBar {} }
    fullRepresentation: QuickSettings {}
}
