import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: page
    spacing: 12
    property var s: ({ installed: false, initialized: false, running: false, gapps: false, magisk: false, armTranslation: "libndk" })
    function refresh() { s = JSON.parse(backend.android()) }
    Component.onCompleted: refresh()
    Timer { interval: 6000; running: true; repeat: true; onTriggered: page.refresh() }

    MTitle {
        text: "Android"
        subtitle: "Android apps run in a real Android system (Waydroid) on this computer's kernel — not an emulator."
    }

    MCard {
        MItem {
            icon: "smartphone"
            title: !page.s.initialized ? "Android isn't set up yet" : page.s.running ? "Android is running" : "Android is ready"
            subtitle: !page.s.initialized ? "A one-time download of a few hundred MB"
                    : (page.s.gapps ? "With Google Play" : "Without Google apps")
            iconFill: md.tertiaryContainer; iconInk: md.tertiaryContainerText
            MButton {
                visible: !page.s.initialized
                text: "Set up"
                onClicked: backend.launch("material-terminal --hold -e material-android-setup")
            }
            MButton {
                visible: page.s.initialized
                text: "Open Android"
                onClicked: backend.launch("waydroid show-full-ui")
            }
        }
        MItem {
            visible: page.s.running
            icon: "media-playback-stop"
            title: "Stop Android"
            subtitle: "Frees memory; apps start it again when you open them"
            clickable: true
            onClicked: { backend.launch("waydroid session stop"); page.refresh() }
        }
    }

    MSection { text: "Apps" }
    MCard {
        MItem {
            icon: "application-vnd.android.package-archive"
            title: "Install an APK"
            subtitle: "Double-click any .apk file, or drop it here in Files"
        }
        MItem {
            visible: page.s.gapps
            icon: "google-play"
            title: "Google Play registration"
            subtitle: "Needed once so the Play Store works on Android you installed yourself"
            clickable: true
            onClicked: backend.launch("xdg-open https://www.google.com/android/uncertified/")
        }
        MItem {
            icon: "cpu"
            title: "ARM app support"
            subtitle: "Most Android apps are built for phone chips; " + page.s.armTranslation + " translates them. Offered during setup."
        }
    }

    MSection { text: "Root" }
    MCard {
        MItem {
            icon: "security-medium"
            title: "Magisk & root"
            subtitle: page.s.magisk ? "Magisk is installed" : "Not rooted"
            clickable: true
            onClicked: app.page = "magisk"
        }
    }
}
