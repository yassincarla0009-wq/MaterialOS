// Home screen & taskbar: where the bar and the Start button go, its size, and the Googlebook-style status bar.
import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: page
    spacing: 12
    property var s: ({ found: false })
    property bool busy: false
    property string note: ""
    function refresh() { s = JSON.parse(backend.panelState()) }
    Component.onCompleted: refresh()
    function apply(what, value) {
        busy = true
        note = (what === "start" || what === "apps") ? "The taskbar restarts for a moment…" : ""
        note = backend.panelSet(what, String(value)) || ""
        busy = false
        refresh()
    }

    MTitle { text: "Home screen & taskbar"; subtitle: "Where things are, and how they look" }

    Text {
        visible: !page.s.found
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        color: md.error
        font { family: md.font; pixelSize: 14 }
        text: "The Material taskbar wasn't found. If you changed the desktop layout yourself, these settings can't be used."
    }

    MSection { text: "Layout" }
    MCard {
        enabled: !page.busy
        MItem {
            icon: "dashboard"
            title: "Pixel desktop"
            subtitle: "The time, tray and Quick Settings in a see-through bar at the top, and a small dock in the middle with the Start button. Your pinned apps stay."
            MButton {
                text: page.busy ? "Working…" : "Use it"
                onClicked: page.apply("pixel", "true")
            }
        }
    }

    MSection { text: "Start button" }
    MCard {
        padding: 16
        enabled: page.s.found && !page.busy
        MSegmented {
            options: [{ value: "left", text: "Left corner" }, { value: "apps", text: "With the apps" }, { value: "right", text: "Right corner" }]
            current: page.s.start || "left"
            onPicked: v => page.apply("start", v)
        }
    }

    MSection { text: "Apps on the taskbar" }
    MCard {
        padding: 16
        enabled: page.s.found && !page.busy
        MSegmented {
            options: [{ value: "center", text: "Centered" }, { value: "left", text: "Next to Start" }]
            current: page.s.apps || "center"
            onPicked: v => page.apply("apps", v)
        }
    }

    MSection { text: "Taskbar" }
    MCard {
        enabled: page.s.found && !page.busy
        MItem {
            icon: "view-split-top-bottom"
            title: "Position"
            subtitle: page.s.statusbar ? "At the bottom while the status bar is on" : "Top or bottom of the screen"
            MSegmented {
                Layout.preferredWidth: 220
                enabled: !page.s.statusbar
                options: [{ value: "bottom", text: "Bottom" }, { value: "top", text: "Top" }]
                current: page.s.location || "bottom"
                onPicked: v => page.apply("location", v)
            }
        }
        MItem {
            icon: "zoom-fit-best"
            title: "Size"
            MSegmented {
                Layout.preferredWidth: 280
                options: [{ value: "44", text: "Small" }, { value: "56", text: "Medium" }, { value: "68", text: "Large" }]
                current: String(page.s.height <= 48 ? 44 : page.s.height >= 64 ? 68 : 56)
                onPicked: v => page.apply("height", v)
            }
        }
        MItem {
            icon: "transform-scale"
            title: "Only as wide as its apps"
            subtitle: "A dock in the middle. Off: across the whole screen"
            MSwitch { checked: page.s.length === "fit"; onToggled: on => page.apply("length", on ? "fit" : "fill") }
        }
        MItem {
            icon: "window"
            title: "Floating"
            subtitle: "Rounded, with space around it. Off: from edge to edge"
            MSwitch { checked: !!page.s.floating; onToggled: on => page.apply("floating", on) }
        }
        MItem {
            icon: "view-fullscreen"
            title: "Hide automatically"
            subtitle: "Slides away until you move the pointer to the edge"
            MSwitch { checked: page.s.hiding === "autohide"; onToggled: on => page.apply("hiding", on ? "autohide" : "none") }
        }
    }

    MSection { text: "Status bar" }
    MCard {
        enabled: page.s.found && !page.busy
        MItem {
            icon: "notifications"
            title: "Status bar at the top"
            subtitle: "Like Googlebook and Android: the time on the left, Wi-Fi, sound and battery on the right. Click it for Control Centre."
            MSwitch { checked: !!page.s.statusbar; onToggled: on => page.apply("statusbar", on) }
        }
    }

    Text {
        visible: page.note !== ""
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        color: md.textVariant
        font { family: md.font; pixelSize: 13 }
        text: page.note
    }
}
