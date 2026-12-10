// Dual boot — add another installed Linux (by its EFI partition) to Material OS's GRUB boot menu.
// Also runs as its own app:  material-settings --standalone dualboot
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import "../components"

ColumnLayout {
    id: page
    spacing: 12
    property var parts: []
    property var entries: []
    property string selected: ""
    property bool working: false
    property string log: ""

    function refresh() {
        parts = JSON.parse(backend.bootParts())
        entries = JSON.parse(backend.bootEntries())
        if (!parts.some(p => p.dev === page.selected)) page.selected = ""
    }
    Component.onCompleted: refresh()
    Connections {
        target: backend
        function onTaskOutput(task, line) { if (task === "dualboot") page.log += line + "\n" }
        function onTaskDone(task, code) {
            if (task !== "dualboot") return
            page.working = false
            page.log += code === 0 ? "\n✓ Done.\n" : (code === 126 || code === 127 ? "\nCancelled.\n" : "\n✗ Something went wrong (code " + code + ").\n")
            page.refresh()
        }
    }
    function selectedPart() { return parts.find(p => p.dev === page.selected) || null }

    // ---- hero
    RowLayout {
        Layout.fillWidth: true
        spacing: 20
        Rectangle {
            implicitWidth: 88; implicitHeight: 88; radius: 28
            color: md.secondaryContainer
            Kirigami.Icon { anchors.centerIn: parent; width: 48; height: 48; source: "system-reboot"; isMask: true; color: md.secondaryContainerText }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6
            Text { text: "Dual boot"; color: md.text; font { family: md.font; pixelSize: 34 } }
            Text {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: "Add another installed Linux — Arch, Omarchy, anything — to Material OS's boot menu, so you can pick it when the computer starts."
                color: md.textVariant
                font { family: md.font; pixelSize: 15 }
            }
        }
    }

    // ---- already added
    MSection { text: "On the boot menu"; visible: page.entries.length > 0 }
    MCard {
        visible: page.entries.length > 0
        Repeater {
            model: page.entries
            MItem {
                required property var modelData
                icon: "system-reboot"
                title: modelData.name
                subtitle: "EFI on " + (modelData.dev || "").replace("/dev/", "") + "  ·  " + (modelData.loader || "")
                iconFill: md.secondaryContainer; iconInk: md.secondaryContainerText
                trailing: MButton {
                    text: "Remove"; style: "text"; danger: true
                    enabled: !page.working
                    onClicked: { page.working = true; page.log = ""; backend.removeBoot(modelData.name) }
                }
            }
        }
    }

    // ---- choose the other system's EFI partition
    MSection { text: "Add another system" }
    Text {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: "Pick the other system's EFI partition — the small FAT partition that holds its boot loader, not the partition with its files. Material OS will hand over to that system's own boot loader; nothing on it is changed."
        color: md.textVariant
        font { family: md.font; pixelSize: 13 }
    }

    MCard {
        RowLayout {
            Layout.fillWidth: true
            Text { text: "EFI partitions on this computer"; color: md.text; font { family: md.font; pixelSize: 15; weight: Font.Medium } }
            Item { Layout.fillWidth: true }
            MButton { text: "Rescan"; icon: "view-refresh"; style: "text"; onClicked: page.refresh() }
        }
        Text {
            visible: page.parts.length === 0
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: "No EFI partitions found. The other system needs to be installed in UEFI mode with its own EFI partition."
            color: md.textVariant
            font { family: md.font; pixelSize: 13 }
        }
        Repeater {
            model: page.parts
            MItem {
                required property var modelData
                icon: modelData.current ? "emblem-system" : "drive-harddisk"
                title: modelData.name + (modelData.label ? "  ·  " + modelData.label : "")
                subtitle: modelData.current ? "Material OS's own EFI — pick a different one"
                                            : modelData.size + " EFI partition"
                iconFill: modelData.current ? md.containerHighest : md.primaryContainer
                iconInk: modelData.current ? md.textVariant : md.primaryContainerText
                opacity: modelData.current ? 0.55 : 1
                clickable: !modelData.current
                selected: page.selected === modelData.dev
                onClicked: {
                    page.selected = modelData.dev
                    if (nameField.text.trim() === "") nameField.text = modelData.label || ""
                }
            }
        }
    }

    MCard {
        padding: 16
        Text { text: "Name on the boot menu"; color: md.text; font { family: md.font; pixelSize: 15; weight: Font.Medium } }
        MField {
            id: nameField
            Layout.fillWidth: true
            Layout.topMargin: 8
            placeholderText: "e.g. Arch, Omarchy, Fedora…"
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 12
            spacing: 10
            MButton {
                text: page.working ? "Adding…" : "Add to boot menu"
                icon: "list-add"
                enabled: page.selected !== "" && nameField.text.trim() !== "" && !page.working
                onClicked: { page.working = true; page.log = ""; backend.addBoot(page.selected, nameField.text.trim()) }
            }
            Item { Layout.fillWidth: true }
            QQC2.BusyIndicator { running: page.working; visible: running; implicitWidth: 36; implicitHeight: 36 }
        }
        Text {
            Layout.fillWidth: true
            Layout.topMargin: 8
            wrapMode: Text.WordWrap
            text: "You'll be asked for your password. The change takes effect at the next restart. (Secure Boot must be off for the other system to start this way.)"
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
