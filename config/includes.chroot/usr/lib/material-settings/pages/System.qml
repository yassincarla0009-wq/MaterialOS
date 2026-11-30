import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import "../components"

ColumnLayout {
    id: page
    spacing: 12
    property var a: ({})
    property var t: ({ timezone: "", ntp: true, zones: [] })
    Component.onCompleted: { a = JSON.parse(backend.about()); t = JSON.parse(backend.time()) }
    function gb(b) { return (b / 1073741824).toFixed(1) + " GB" }

    MTitle { text: "System" }

    // ---- about (Pixel-style hero card)
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: hero.implicitHeight + 48
        radius: 32
        color: md.primaryContainer
        RowLayout {
            id: hero
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 24 }
            spacing: 20
            Rectangle {
                implicitWidth: 72; implicitHeight: 72; radius: 22
                color: md.primary
                Text { anchors.centerIn: parent; text: "M"; color: md.primaryContainer; font { family: md.font; pixelSize: 40; weight: Font.Bold } }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text { text: page.a.name || "Material OS"; color: md.primaryContainerText; font { family: md.font; pixelSize: 26 } }
                Text {
                    text: (page.a.vendor ? page.a.vendor + " " : "") + (page.a.model || "") + (page.a.live ? "  ·  running from USB" : "")
                    color: md.primaryContainerText; opacity: 0.85
                    font { family: md.font; pixelSize: 14 }
                }
            }
        }
    }
    MCard {
        MItem { icon: "cpu"; title: "Processor"; subtitle: page.a.cpu || "" }
        MItem { icon: "media-flash"; title: "Memory"; subtitle: page.a.memory ? page.gb(page.a.memory) : "" }
        MItem { icon: "preferences-system-linux"; title: "Linux kernel"; subtitle: page.a.kernel || "" }
        MItem { icon: "computer"; title: "Computer name"; subtitle: page.a.host || "" }
    }

    // ---- updates
    MSection { text: "Updates" }
    MCard {
        MItem {
            icon: "system-software-update"
            title: "Material Update"
            subtitle: "System, apps and Material OS fixes (signed). Asks for your password."
            iconFill: md.primaryContainer; iconInk: md.primaryContainerText
            MButton { text: "Check now"; onClicked: backend.launch("konsole --hold -e material-update") }
        }
    }

    // ---- date & time
    MSection { text: "Date & time" }
    MCard {
        MItem {
            icon: "preferences-system-time"
            title: "Set time automatically"
            subtitle: "Uses the internet"
            MSwitch { checked: page.t.ntp; onToggled: on => backend.setNtp(on) }
        }
        MItem {
            icon: "globe"
            title: "Time zone"
            subtitle: page.t.timezone
            QQC2.ComboBox {
                implicitWidth: 260
                model: page.t.zones
                editable: true
                currentIndex: page.t.zones.indexOf(page.t.timezone)
                onActivated: i => { backend.setTimezone(page.t.zones[i]); page.t = JSON.parse(backend.time()) }
            }
        }
    }

    // ---- account
    MSection { text: "Your account" }
    MCard {
        MItem {
            icon: "system-users"
            title: "Change password"
            clickable: true
            onClicked: backend.launch("konsole -e passwd")
        }
        MItem {
            icon: "preferences-system"
            title: "Advanced settings"
            subtitle: "KDE System Settings: keyboard, mouse, accessibility, users and more"
            clickable: true
            onClicked: backend.launch("systemsettings")
        }
    }

    // ---- legal
    MSection { text: "Legal" }
    MCard {
        MItem {
            icon: "license"
            title: "Open source licenses"
            subtitle: "Material OS is free software (GPL-3.0), built on Debian and KDE Plasma"
            clickable: true
            onClicked: backend.launch("xdg-open https://github.com/yassincarla0009-wq/MaterialOS")
        }
    }
}
