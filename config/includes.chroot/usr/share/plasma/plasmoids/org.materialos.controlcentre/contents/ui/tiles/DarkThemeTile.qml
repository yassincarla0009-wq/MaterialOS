// Dark theme on/off. Keeps your wallpaper colors (or the basic color you picked); only the mode changes.
import QtQuick
import org.kde.plasma.plasma5support as P5Support
import ".."

Tile {
    P5Support.DataSource {
        id: run
        engine: "executable"
        onNewData: (source, data) => disconnectSource(source)
    }
    iconName: "contrast"
    title: "Dark theme"
    subtitle: root.m.dark ? "On" : "Off"
    active: root.m.dark
    onActivated: run.connectSource("material-colors --apply --keep-seed --mode " + (root.m.dark ? "light" : "dark") + " # " + Date.now())
    onOpenSettings: root.openSettings("wallpaper")
}
