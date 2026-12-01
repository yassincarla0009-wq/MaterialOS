// Material Update — also its own app: material-settings --standalone update
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import "../components"

ColumnLayout {
    id: page
    spacing: 12
    property bool working: false
    property int result: -1            // material-update's exit code: 0 fine, 1 something failed, 2 refused
    property string log: ""
    property string now: ""

    Connections {
        target: backend
        function onTaskOutput(task, line) {
            if (task !== "update") return
            const clean = line.replace(/\x1b\[[0-9;]*m/g, "")
            if (clean.startsWith("●")) page.now = clean.substring(1).trim()
            page.log = (page.log + clean + "\n").slice(-60000)
        }
        function onTaskDone(task, code) {
            if (task !== "update") return
            page.working = false
            page.result = code
        }
    }

    MTitle { text: "Material Update"; subtitle: "System packages, Flatpak apps and signed Material OS updates" }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: hero.implicitHeight + 48
        radius: 32
        color: page.result > 0 ? md.errorContainer : md.primaryContainer
        Behavior on color { ColorAnimation { duration: 300 } }
        readonly property color ink: page.result > 0 ? md.errorContainerText : md.primaryContainerText
        ColumnLayout {
            id: hero
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 24 }
            spacing: 6
            Text {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                color: parent.parent.ink
                font { family: md.font; pixelSize: 26 }
                text: page.working ? (page.now || "Starting…")
                    : page.result === 0 ? "Finished"
                    : page.result === 2 ? "An update was refused"
                    : page.result === 126 || page.result === 127 ? "Cancelled"
                    : page.result > 0 ? "Something didn't work" : "Check for updates"
            }
            Text {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                color: parent.parent.ink
                opacity: 0.85
                font { family: md.font; pixelSize: 14 }
                text: page.working ? "You can keep using the computer. Don't turn it off."
                    : page.result === 0 ? "See the details for what changed. Log out and back in to see desktop changes."
                    : page.result === 2 ? "It didn't pass the security checks, so none of it was run. Details below."
                    : page.result === 126 || page.result === 127 ? "Nothing was changed."
                    : page.result > 0 ? "Some of it may be installed. Details below; you can try again."
                    : "You may be asked for your password."
            }
        }
    }
    QQC2.ProgressBar { Layout.fillWidth: true; indeterminate: true; visible: page.working }
    MButton {
        text: page.working ? "Updating…" : page.result >= 0 ? "Check again" : "Update now"
        icon: "system-software-update"
        enabled: !page.working
        onClicked: { page.log = ""; page.now = ""; page.result = -1; page.working = true; backend.update() }
    }
    MCard {
        visible: page.log !== ""
        padding: 16
        Text { text: "Details"; color: md.text; font { family: md.font; pixelSize: 15; weight: Font.Medium } }
        Text {
            Layout.fillWidth: true
            text: page.log
            textFormat: Text.PlainText
            color: md.textVariant
            wrapMode: Text.WrapAnywhere
            font { family: "monospace"; pixelSize: 12 }
        }
    }
}
