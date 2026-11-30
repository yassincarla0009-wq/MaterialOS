// Material OS login screen — Material You (Material 3, dark).
import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
// No "import SddmComponents": its ComboBox/Button would shadow the Qt Quick Controls ones
// (and they have no contentItem). sddm, userModel, sessionModel and config are context properties.

Rectangle {
    id: root
    width: 1920
    height: 1080
    color: "#141218"

    // Material 3 dark palette. Names start with "c": a property called onSurface next to
    // one called surface would be read by QML as surface's change handler, not a color.
    // Material 3 dark palette (seed #6750A4) — matugen can regenerate theme.conf from the wallpaper
    readonly property color cSurface: config.surface || "#141218"
    readonly property color cSurfaceContainer: config.surfaceContainer || "#211F26"
    readonly property color cSurfaceContainerHigh: config.surfaceContainerHigh || "#2B2930"
    readonly property color cPrimary: config.primary || "#D0BCFF"
    readonly property color cOnPrimary: config.onPrimary || "#381E72"
    readonly property color cPrimaryContainer: config.primaryContainer || "#4F378B"
    readonly property color cOnPrimaryContainer: config.onPrimaryContainer || "#EADDFF"
    readonly property color cOnSurface: config.onSurface || "#E6E0E9"
    readonly property color cOnSurfaceVariant: config.onSurfaceVariant || "#CAC4D0"
    readonly property color cErrorColor: "#F2B8B5"
    readonly property string font: "Roboto"

    property int userIndex: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property int sessionIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0

    Image {
        anchors.fill: parent
        source: config.background || "background.png"
        fillMode: Image.PreserveAspectCrop
    }

    // Big clock, top-left (Android lock screen style)
    Column {
        anchors { left: parent.left; top: parent.top; leftMargin: 96; topMargin: 80 }
        spacing: 4
        Text {
            id: clock
            color: root.cOnSurface
            font { family: root.font; pixelSize: 128; weight: Font.Light }
            text: Qt.formatTime(new Date(), "hh:mm")
        }
        Text {
            id: date
            color: root.cOnSurfaceVariant
            font { family: root.font; pixelSize: 28 }
            text: Qt.formatDate(new Date(), "dddd, d MMMM")
        }
        Timer {
            interval: 1000; running: true; repeat: true
            onTriggered: { clock.text = Qt.formatTime(new Date(), "hh:mm"); date.text = Qt.formatDate(new Date(), "dddd, d MMMM") }
        }
    }

    // Login card
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: 440
        height: column.implicitHeight + 64
        radius: 28
        color: root.cSurfaceContainer

        ColumnLayout {
            id: column
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 32 }
            spacing: 16

            // Avatar: user's picture, or their first letter on a tonal circle
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                width: 96; height: 96; radius: 48
                color: root.cPrimaryContainer
                clip: true
                Text {
                    anchors.centerIn: parent
                    color: root.cOnPrimaryContainer
                    font { family: root.font; pixelSize: 40; weight: Font.Medium }
                    text: (root.userName() || "?").charAt(0).toUpperCase()
                }
                Image {
                    anchors.fill: parent
                    source: userModel.data(userModel.index(root.userIndex, 0), Qt.UserRole + 4) || ""
                    fillMode: Image.PreserveAspectCrop
                    visible: status === Image.Ready
                }
            }

            ComboBox {
                id: userCombo
                Layout.fillWidth: true
                visible: count > 0
                model: userModel
                textRole: "name"
                currentIndex: root.userIndex
                onActivated: root.userIndex = currentIndex
                font { family: root.font; pixelSize: 22 }
                background: Rectangle { color: "transparent" }
                contentItem: Text {
                    text: userCombo.displayText
                    color: root.cOnSurface
                    font: userCombo.font
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }

            // No users listed (hidden or none yet): type the username instead
            TextField {
                id: userField
                visible: userCombo.count === 0
                Layout.fillWidth: true
                Layout.preferredHeight: 56
                placeholderText: "Username"
                placeholderTextColor: root.cOnSurfaceVariant
                color: root.cOnSurface
                font { family: root.font; pixelSize: 18 }
                leftPadding: 16
                focus: visible
                background: Rectangle {
                    radius: 4
                    color: root.cSurfaceContainerHigh
                    Rectangle {
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                        height: userField.activeFocus ? 2 : 1
                        color: userField.activeFocus ? root.cPrimary : root.cOnSurfaceVariant
                    }
                }
                Keys.onReturnPressed: password.forceActiveFocus()
                Keys.onEnterPressed: password.forceActiveFocus()
            }

            // Filled text field (Material 3)
            TextField {
                id: password
                Layout.fillWidth: true
                Layout.preferredHeight: 56
                echoMode: TextInput.Password
                placeholderText: "Password"
                placeholderTextColor: root.cOnSurfaceVariant
                color: root.cOnSurface
                font { family: root.font; pixelSize: 18 }
                leftPadding: 16
                focus: userCombo.count > 0
                background: Rectangle {
                    radius: 4
                    color: root.cSurfaceContainerHigh
                    Rectangle {
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                        height: password.activeFocus ? 2 : 1
                        color: password.activeFocus ? root.cPrimary : root.cOnSurfaceVariant
                    }
                }
                Keys.onReturnPressed: root.login()
                Keys.onEnterPressed: root.login()
            }

            Text {
                id: message
                Layout.fillWidth: true
                color: root.cErrorColor
                font { family: root.font; pixelSize: 14 }
                horizontalAlignment: Text.AlignHCenter
                text: ""
                visible: text !== ""
            }

            // Filled button (pill)
            Button {
                id: signIn
                Layout.fillWidth: true
                Layout.preferredHeight: 48
                onClicked: root.login()
                contentItem: Text {
                    text: "Sign in"
                    color: root.cOnPrimary
                    font { family: root.font; pixelSize: 16; weight: Font.Medium }
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle { radius: 24; color: signIn.down ? Qt.darker(root.cPrimary, 1.1) : root.cPrimary }
            }

            ComboBox {
                id: sessionCombo
                Layout.alignment: Qt.AlignHCenter
                model: sessionModel
                textRole: "name"
                currentIndex: root.sessionIndex
                onActivated: root.sessionIndex = currentIndex
                font { family: root.font; pixelSize: 14 }
                background: Rectangle { color: "transparent" }
                contentItem: Text {
                    text: sessionCombo.displayText
                    color: root.cOnSurfaceVariant
                    font: sessionCombo.font
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }
    }

    // Tonal icon buttons, bottom-right
    Row {
        anchors { right: parent.right; bottom: parent.bottom; margins: 48 }
        spacing: 16
        Repeater {
            model: [
                { icon: "restart", action: function () { sddm.reboot() }, enabled: sddm.canReboot },
                { icon: "power", action: function () { sddm.powerOff() }, enabled: sddm.canPowerOff }
            ]
            delegate: Rectangle {
                width: 56; height: 56; radius: 28
                color: mouse.containsMouse ? root.cPrimaryContainer : root.cSurfaceContainerHigh
                visible: modelData.enabled
                // Icons are drawn, not font glyphs: Roboto has no power symbol
                Canvas {
                    id: glyph
                    anchors.centerIn: parent
                    width: 24; height: 24
                    property color ink: mouse.containsMouse ? root.cOnPrimaryContainer : root.cOnSurface
                    onInkChanged: requestPaint()
                    onPaint: {
                        var g = getContext("2d")
                        g.reset()
                        g.strokeStyle = ink; g.fillStyle = ink
                        g.lineWidth = 2.2; g.lineCap = "round"
                        g.beginPath()
                        if (modelData.icon === "power") {
                            g.arc(12, 13, 8, -Math.PI / 2 + 0.75, -Math.PI / 2 - 0.75 + 2 * Math.PI)
                            g.moveTo(12, 3); g.lineTo(12, 11)
                            g.stroke()
                        } else {
                            g.arc(12, 12, 8, -Math.PI / 2, 1.5 * Math.PI - 0.9)
                            g.stroke()
                            g.beginPath()   // arrow head at the top
                            g.moveTo(12, 0.5); g.lineTo(17, 4); g.lineTo(12, 7.5); g.closePath()
                            g.fill()
                        }
                    }
                }
                MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: modelData.action() }
            }
        }
    }

    function userName() {
        return userCombo.count > 0 ? userCombo.currentText : userField.text.trim()
    }

    function login() {
        message.text = ""
        sddm.login(root.userName(), password.text, root.sessionIndex)
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            message.text = "Wrong password — try again"
            password.text = ""
            password.forceActiveFocus()
        }
    }
}
