// Material You charging animation: plugging in makes a bolt and the battery level ripple out in the
// middle of the screen for a couple of seconds, over everything (like Android's). It takes no clicks and no focus.
import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

Item {
    id: charging
    property Item m
    property bool plugged: false
    property bool ready: false            // no animation for the state at login, only for changes
    property int level: -1

    P5Support.DataSource {
        id: power
        engine: "powermanagement"
        connectedSources: ["AC Adapter", "Battery"]
        onDataChanged: {
            const ac = data["AC Adapter"], bat = data["Battery"]
            if (bat && bat["Has Battery"]) charging.level = Math.round(bat["Percent"])
            if (ac && ac["Plugged in"] !== undefined) {
                const now = !!ac["Plugged in"]
                if (now && !charging.plugged && charging.ready && bat && bat["Has Battery"]) charging.show()
                charging.plugged = now
            }
        }
    }
    Timer { interval: 4000; running: true; onTriggered: charging.ready = true }

    // for trying it out without a charger:
    //   busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s \
    //     'panels().forEach(p => p.widgets("org.materialos.controlcentre").forEach(w => { w.currentConfigGroup = ["General"]; w.writeConfig("chargeTest", String(Date.now())) }))'
    Connections {
        target: Plasmoid.configuration
        function onChargeTestChanged() { if (charging.ready) charging.show() }
    }

    function show() { dialog.visible = true; anim.restart() }

    PlasmaCore.Dialog {
        id: dialog
        type: PlasmaCore.Dialog.OnScreenDisplay
        location: PlasmaCore.Types.Floating
        flags: Qt.WindowDoesNotAcceptFocus | Qt.WindowTransparentForInput
        outputOnly: true
        backgroundHints: PlasmaCore.Types.NoBackground
        visible: false
        x: (Screen.width - width) / 2
        y: (Screen.height - height) / 2

        mainItem: Item {
            width: 320; height: 320
            Rectangle {
                id: ripple
                anchors.centerIn: parent
                width: 120; height: width; radius: width / 2
                color: "transparent"
                border { width: 6; color: charging.m.primary }
                opacity: 0
            }
            Rectangle {
                id: disc
                anchors.centerIn: parent
                width: 168; height: width; radius: width / 2
                color: charging.m.primaryContainer
                scale: 0.4
                opacity: 0
                Column {
                    anchors.centerIn: parent
                    spacing: 2
                    Kirigami.Icon {
                        id: bolt
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 64; height: 64
                        source: "battery-full-charging"
                        isMask: true
                        color: charging.m.primaryContainerText
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: charging.level >= 0
                        text: charging.level + "%"
                        color: charging.m.primaryContainerText
                        font { family: "Roboto"; pixelSize: 26; weight: Font.Medium }
                    }
                }
            }
            SequentialAnimation {
                id: anim
                ScriptAction { script: { disc.scale = 0.4; disc.opacity = 0; ripple.width = 120; ripple.opacity = 0; bolt.rotation = -20 } }
                ParallelAnimation {
                    NumberAnimation { target: disc; property: "opacity"; to: 1; duration: 160 }
                    NumberAnimation { target: disc; property: "scale"; to: 1; duration: 520; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
                    SpringAnimation { target: bolt; property: "rotation"; to: 0; spring: 3; damping: 0.18 }
                    SequentialAnimation {
                        PauseAnimation { duration: 120 }
                        ScriptAction { script: ripple.opacity = 0.8 }
                        ParallelAnimation {
                            NumberAnimation { target: ripple; property: "width"; to: 310; duration: 900; easing.type: Easing.OutCubic }
                            NumberAnimation { target: ripple; property: "opacity"; to: 0; duration: 900; easing.type: Easing.InQuad }
                        }
                    }
                }
                PauseAnimation { duration: 900 }
                ParallelAnimation {
                    NumberAnimation { target: disc; property: "opacity"; to: 0; duration: 220 }
                    NumberAnimation { target: disc; property: "scale"; to: 0.85; duration: 260; easing.type: Easing.InCubic }
                }
                ScriptAction { script: dialog.visible = false }
            }
        }
    }
}
