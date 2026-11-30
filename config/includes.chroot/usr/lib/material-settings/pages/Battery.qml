import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: page
    spacing: 12
    property var s: ({ present: false, profiles: [], profile: "" })
    function refresh() { s = JSON.parse(backend.battery()) }
    Component.onCompleted: refresh()
    Timer { interval: 10000; running: true; repeat: true; onTriggered: page.refresh() }

    MTitle { text: "Battery"; subtitle: page.s.present ? "" : "This computer runs on mains power (no battery found)." }

    // big battery ring
    MCard {
        visible: page.s.present
        padding: 24
        RowLayout {
            Layout.fillWidth: true
            spacing: 24
            Canvas {
                id: ring
                width: 120; height: 120
                property real level: (page.s.percent || 0) / 100
                property real shownLevel: level
                Behavior on shownLevel { NumberAnimation { duration: 900; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] } }
                onShownLevelChanged: requestPaint()
                onPaint: {
                    const g = getContext("2d"); g.reset()
                    g.lineWidth = 12; g.lineCap = "round"
                    g.strokeStyle = md.containerHighest
                    g.beginPath(); g.arc(60, 60, 50, 0, Math.PI * 2); g.stroke()
                    g.strokeStyle = md.primary
                    g.beginPath(); g.arc(60, 60, 50, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * shownLevel); g.stroke()
                }
                Text {
                    anchors.centerIn: parent
                    text: (page.s.percent || 0) + "%"
                    color: md.text
                    font { family: md.font; pixelSize: 28 }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                Text {
                    text: page.s.state === "charging" ? "Charging" : page.s.state === "fully-charged" ? "Fully charged" : "On battery"
                    color: md.text; font { family: md.font; pixelSize: 20 }
                }
                Text {
                    text: page.s.state === "charging" && page.s.timeToFull ? page.s.timeToFull + " until full"
                        : page.s.timeToEmpty ? "About " + page.s.timeToEmpty + " left" : ""
                    color: md.textVariant; font { family: md.font; pixelSize: 15 }
                }
                Text {
                    visible: !!page.s.health
                    text: "Battery health: " + page.s.health
                    color: md.textVariant; font { family: md.font; pixelSize: 13 }
                }
            }
        }
    }

    MSection { text: "Power mode"; visible: page.s.profiles.length > 0 }
    MCard {
        visible: page.s.profiles.length > 0
        padding: 16
        MSegmented {
            options: page.s.profiles.slice().reverse().map(p => ({ value: p, text: p === "power-saver" ? "Battery saver" : p === "balanced" ? "Balanced" : p === "performance" ? "Performance" : p }))
            current: page.s.profile
            onPicked: v => { backend.setProfile(v); page.refresh() }
        }
    }
}
