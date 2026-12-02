/*
    The lock screen's password prompt in Material You: a filled pill and a round unlock button.
    The logic is KDE's MainBlock.qml, line for line: the same properties, signals, PasswordSync and the
    same call that hands the password to KScreenLocker. Only how it looks is different.

    SPDX-FileCopyrightText: 2016 David Edmundson <davidedmundson@kde.org>
    SPDX-FileCopyrightText: 2026 Material OS project
    SPDX-License-Identifier: LGPL-2.0-or-later
*/
import QtQuick 2.2
import QtQuick.Layouts 1.1
import QtQuick.Controls 2.12 as QQC2
import org.kde.plasma.components 3.0 as PlasmaComponents3
import org.kde.plasma.extras 2.0 as PlasmaExtras
import org.kde.kirigami 2.20 as Kirigami
import org.kde.kscreenlocker 1.0 as ScreenLocker
import org.kde.breeze.components     // RejectPasswordAnimation

MaterialSessionScreen {
    id: sessionManager

    readonly property alias mainPasswordBox: passwordBox
    property bool lockScreenUiVisible: false
    property alias showPassword: passwordBox.showPassword

    property int visibleBoundary: mapFromItem(loginButton, 0, 0).y
    onHeightChanged: visibleBoundary = mapFromItem(loginButton, 0, 0).y + loginButton.height + Kirigami.Units.smallSpacing

    signal passwordResult(string password)

    onUserSelected: {
        const nextControl = (passwordBox.visible ? passwordBox : loginButton);
        nextControl.forceActiveFocus(Qt.TabFocusReason);
    }

    function startLogin() {
        const password = passwordBox.text
        loginButton.forceActiveFocus();
        passwordResult(password);
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        PlasmaExtras.PasswordField {
            id: passwordBox
            Layout.fillWidth: true
            Layout.preferredHeight: 56
            font { family: "Roboto"; pixelSize: 17 }
            text: PasswordSync.password
            placeholderText: i18nd("plasma_shell_org.kde.plasma.desktop", "Password")
            focus: true
            enabled: !authenticator.graceLocked
            cursorVisible: visible
            leftPadding: 24
            rightPadding: 52
            topPadding: 0
            bottomPadding: 0
            background: Rectangle {
                radius: height / 2
                color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, passwordBox.hovered ? 0.16 : 0.12)
                border { width: passwordBox.activeFocus ? 2 : 0; color: Kirigami.Theme.highlightColor }
                Behavior on color { ColorAnimation { duration: 120 } }
            }

            onAccepted: {
                if (lockScreenUiVisible) {
                    startLogin();
                }
            }

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Left && !text) {
                    userList.decrementCurrentIndex();
                    event.accepted = true
                }
                if (event.key === Qt.Key_Right && !text) {
                    userList.incrementCurrentIndex();
                    event.accepted = true
                }
            }

            Connections {
                target: root
                function onClearPassword() {
                    passwordBox.forceActiveFocus()
                    passwordBox.text = "";
                    passwordBox.text = Qt.binding(() => PasswordSync.password);
                }
                function onNotificationRepeated() {
                    sessionManager.playHighlightAnimation();
                }
            }
        }
        Binding {
            target: PasswordSync
            property: "password"
            value: passwordBox.text
        }

        QQC2.AbstractButton {
            id: loginButton
            Accessible.name: i18nd("plasma_shell_org.kde.plasma.desktop", "Unlock")
            Layout.preferredWidth: 56
            Layout.preferredHeight: 56
            focusPolicy: Qt.StrongFocus
            hoverEnabled: true
            background: Rectangle {
                radius: loginButton.pressed ? 16 : 28
                color: Kirigami.Theme.highlightColor
                border { width: loginButton.visualFocus ? 3 : 0; color: Kirigami.Theme.textColor }
                Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Rectangle { anchors.fill: parent; radius: parent.radius; color: Kirigami.Theme.highlightedTextColor; opacity: loginButton.hovered ? 0.1 : 0 }
            }
            contentItem: Item {
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: 24; height: 24
                    source: LayoutMirroring.enabled ? "go-previous" : "go-next"
                    isMask: true
                    color: Kirigami.Theme.highlightedTextColor
                }
            }
            onClicked: startLogin()
            Keys.onEnterPressed: clicked()
            Keys.onReturnPressed: clicked()
        }
    }

    component FailableLabel : PlasmaComponents3.Label {
        id: _failableLabel
        required property int kind
        required property string label

        visible: authenticator.authenticatorTypes & kind
        text: label
        textFormat: Text.PlainText
        horizontalAlignment: Text.AlignHCenter
        Layout.fillWidth: true

        RejectPasswordAnimation {
            id: _rejectAnimation
            target: _failableLabel
            onFinished: _timer.restart()
        }

        Connections {
            target: authenticator
            function onNoninteractiveError(kind, authenticator) {
                if (kind & _failableLabel.kind) {
                    _failableLabel.text = Qt.binding(() => authenticator.errorMessage)
                    _rejectAnimation.start()
                }
            }
        }
        Timer {
            id: _timer
            interval: Kirigami.Units.humanMoment
            onTriggered: {
                _failableLabel.text = Qt.binding(() => _failableLabel.label)
            }
        }
    }

    FailableLabel {
        kind: ScreenLocker.Authenticator.Fingerprint
        label: i18nd("plasma_shell_org.kde.plasma.desktop", "(or scan your fingerprint on the reader)")
    }
    FailableLabel {
        kind: ScreenLocker.Authenticator.Smartcard
        label: i18nd("plasma_shell_org.kde.plasma.desktop", "(or scan your smartcard)")
    }
}
