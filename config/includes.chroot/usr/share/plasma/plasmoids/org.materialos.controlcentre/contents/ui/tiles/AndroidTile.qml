// Opens the Android (Waydroid) UI, or the one-time setup when Android hasn't been set up yet.
import QtQuick
import org.kde.plasma.plasma5support as P5Support
import ".."

Tile {
    P5Support.DataSource {
        id: run
        engine: "executable"
        onNewData: (source, data) => disconnectSource(source)
    }
    iconName: "smartphone"
    title: "Android apps"
    subtitle: "Waydroid"
    onActivated: {
        root.expanded = false
        run.connectSource("sh -c 'if [ -e /var/lib/waydroid/waydroid.cfg ]; then waydroid show-full-ui; "
                          + "else material-terminal --hold -e material-android-setup; fi'")
    }
}
