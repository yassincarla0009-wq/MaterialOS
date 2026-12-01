// Magisk Installer — root for Android (Waydroid). Also runs as its own app:
//   material-settings --standalone magisk
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import "../components"

ColumnLayout {
    id: page
    spacing: 12
    property var s: ({ initialized: false, magisk: false, running: false })
    property string method: "magisk"
    property bool working: false
    property string log: ""
    property int lastCode: -1
    function refresh() { s = JSON.parse(backend.android()) }
    Component.onCompleted: refresh()
    Connections {
        target: backend
        function onTaskOutput(task, line) { if (task === "magisk") page.log += line + "\n" }
        function onTaskDone(task, code) {
            if (task !== "magisk") return
            page.working = false
            page.lastCode = code
            page.log += code === 0 ? "\n✓ Finished.\n" : (code === 126 || code === 127 ? "\nCancelled.\n" : "\n✗ Something went wrong (code " + code + ").\n")
            page.refresh()
        }
    }

    // ---- hero
    RowLayout {
        Layout.fillWidth: true
        spacing: 20
        Rectangle {
            implicitWidth: 88; implicitHeight: 88; radius: 28
            color: md.tertiaryContainer
            Kirigami.Icon { anchors.centerIn: parent; width: 48; height: 48; source: "security-medium"; isMask: true; color: md.tertiaryContainerText }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6
            Text { text: "Magisk Installer"; color: md.text; font { family: md.font; pixelSize: 34 } }
            Rectangle {
                implicitWidth: chip.implicitWidth + 24; implicitHeight: 32; radius: 16
                color: page.s.magisk ? md.primaryContainer : md.containerHighest
                Text {
                    id: chip
                    anchors.centerIn: parent
                    text: !page.s.initialized ? "Android isn't set up" : page.s.magisk ? "Magisk installed" : "Not rooted"
                    color: page.s.magisk ? md.primaryContainerText : md.text
                    font { family: md.font; pixelSize: 13; weight: Font.Medium }
                }
            }
        }
    }

    Text {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: "Root gives Android apps full control of the Android system — handy for some apps and tweaks, but it also lets a bad app do more damage. Only root if you know why you need it."
        color: md.textVariant
        font { family: md.font; pixelSize: 15 }
    }

    // ---- method
    MSection { text: "Root method" }
    MCard {
        MItem {
            icon: "security-medium"
            title: "Magisk"
            subtitle: "Official Magisk by topjohnwu — the latest release. Systemless root, modules and per-app root access."
            selected: page.method === "magisk"
            clickable: true
            onClicked: page.method = "magisk"
            iconFill: md.primaryContainer; iconInk: md.primaryContainerText
        }
        MItem {
            icon: "cpu"
            title: "KernelSU"
            subtitle: "Not available on Waydroid. KernelSU roots Android by patching Android's kernel, but Android here shares this computer's Linux kernel — there's no Android kernel for KernelSU to patch."
            opacity: 0.55
        }
    }

    // ---- action
    MCard {
        padding: 16
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            MButton {
                visible: !page.s.magisk
                text: page.working ? "Installing…" : "Install Magisk"
                icon: "download"
                enabled: page.s.initialized && !page.working
                onClicked: { page.working = true; page.log = ""; backend.magisk("install") }
            }
            MButton {
                visible: page.s.magisk
                text: page.working ? "Removing…" : "Remove Magisk"
                icon: "edit-delete"
                style: "tonal"
                enabled: !page.working
                onClicked: { page.working = true; page.log = ""; backend.magisk("remove") }
            }
            MButton {
                visible: !page.s.initialized
                text: "Set up Android first"
                style: "tonal"
                onClicked: backend.launch("material-terminal --hold -e material-android-setup")
            }
            Item { Layout.fillWidth: true }
            QQC2.BusyIndicator { running: page.working; visible: running; implicitWidth: 36; implicitHeight: 36 }
        }
        Text {
            Layout.fillWidth: true
            Layout.topMargin: 8
            wrapMode: Text.WordWrap
            text: "You may be asked for your password. Android restarts while Magisk is installed, then root is checked, and you're told plainly if it doesn't work. Leave this open until it finishes. Magisk (GPL-3.0, topjohnwu) is downloaded from its official GitHub release when you press Install — it isn't part of Material OS."
            color: md.textVariant
            font { family: md.font; pixelSize: 13 }
        }
    }

    // ---- log
    MCard {
        visible: page.log !== ""
        padding: 16
        Text { text: "Details"; color: md.text; font { family: md.font; pixelSize: 15; weight: Font.Medium } }
        Text {
            Layout.fillWidth: true
            text: page.log
            color: md.textVariant
            wrapMode: Text.WrapAnywhere
            font { family: "monospace"; pixelSize: 12 }
        }
    }
}
