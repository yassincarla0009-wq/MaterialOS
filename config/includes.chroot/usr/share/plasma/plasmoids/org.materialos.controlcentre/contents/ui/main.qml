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

    // ---- side cards: hottest CPU sensor and disk write rate, one sample every 3 s, the last 2 minutes kept
    property real cpuTemp: 0                 // °C, 0 = no sensor
    property var tempHistory: []
    property var writeHistory: []            // bytes per second
    property real lastSectors: -1
    property double lastSampleAt: 0
    property string osVersion: "Material OS"
    function keep(list, v) { const l = list.slice(-39); l.push(v); return l }
    P5Support.DataSource {
        id: sampler
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source)
            if (source.indexOf("update-serial") >= 0) {
                const n = (data.stdout || "").trim()
                root.osVersion = "Material OS" + (n ? " (update " + n + ")" : "")
                return
            }
            const f = (data.stdout || "").trim().split(/\s+/)
            const t = parseInt(f[0]) / 1000, sectors = parseFloat(f[1]), at = Date.now()
            if (t > 0) { root.cpuTemp = t; root.tempHistory = root.keep(root.tempHistory, t) }
            if (sectors >= 0 && root.lastSectors >= 0 && at > root.lastSampleAt)
                root.writeHistory = root.keep(root.writeHistory, Math.max(0, (sectors - root.lastSectors) * 512 / ((at - root.lastSampleAt) / 1000)))
            root.lastSectors = sectors
            root.lastSampleAt = at
        }
    }
    Timer {
        interval: 3000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: sampler.connectSource("/usr/lib/material-os/glance-sample # " + Date.now())
    }
    Component.onCompleted: sampler.connectSource("cat /var/lib/material-os/update-serial # update-serial")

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
