/*
    The lock screen's layout in Material You: avatar, then the prompt, then round action buttons.
    Same properties and signals as KDE's SessionManagementScreen (breeze components), which this is based on.

    SPDX-FileCopyrightText: 2016 David Edmundson <davidedmundson@kde.org>
    SPDX-FileCopyrightText: 2026 Material OS project
    SPDX-License-Identifier: LGPL-2.0-or-later
*/
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components 3.0 as PlasmaComponents3
import org.kde.kirigami 2.20 as Kirigami

FocusScope {
    id: root
    property alias notificationMessage: notificationsLabel.text
    property alias actionItems: actionItemsLayout.children
    property alias actionItemsVisible: actionItemsLayout.visible
    property alias userListModel: userListView.model
    property alias userListCurrentIndex: userListView.currentIndex
    property alias userListCurrentItem: userListView.currentItem
    property bool showUserList: true
    property alias userList: userListView
    property real fontSize: Kirigami.Theme.defaultFont.pointSize + 2
    default property alias _children: innerLayout.children
    signal userSelected()

    function playHighlightAnimation() {
        bounceAnimation.start();
    }

    ListView {
        id: userListView
        visible: root.showUserList && y > 0
        anchors { bottom: parent.verticalCenter; bottomMargin: count > 1 ? Kirigami.Units.gridUnit * 3 : 0; left: parent.left; right: parent.right }
        readonly property string selectedUser: currentItem ? currentItem.userName : ""
        readonly property int userItemWidth: Kirigami.Units.gridUnit * 8
        implicitHeight: 150
        height: 150
        activeFocusOnTab: true
        signal userSelected()
        orientation: ListView.Horizontal
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: width / 2 - userItemWidth / 2
        preferredHighlightEnd: preferredHighlightBegin
        interactive: count > 1
        onUserSelected: root.userSelected()
        delegate: Item {
            id: person
            required property var model
            required property int index
            readonly property string userName: model.name || ""
            readonly property bool current: ListView.isCurrentItem
            width: userListView.userItemWidth
            height: userListView.height
            opacity: current ? 1 : 0.5
            Rectangle {
                id: face
                anchors.horizontalCenter: parent.horizontalCenter
                width: person.current ? 96 : 80; height: width
                radius: width / 2
                color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.3)
                Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                Image {
                    id: photo
                    anchors.fill: parent
                    source: person.model.icon || ""
                    sourceSize: Qt.size(192, 192)
                    fillMode: Image.PreserveAspectCrop
                    visible: false
                }
                Kirigami.ShadowedTexture {
                    anchors.fill: parent
                    radius: width / 2
                    source: photo
                    visible: photo.status === Image.Ready
                    color: "transparent"
                }
                Text {
                    anchors.centerIn: parent
                    visible: photo.status !== Image.Ready
                    text: ((person.model.realName || person.model.name || "?") + "").charAt(0).toUpperCase()
                    color: Kirigami.Theme.textColor
                    font { family: "Roboto"; pixelSize: face.width * 0.42; weight: Font.Medium }
                }
            }
            Text {
                anchors { top: face.bottom; topMargin: 14; horizontalCenter: parent.horizontalCenter }
                width: userListView.count > 1 ? parent.width : implicitWidth
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: person.model.realName || person.model.name || ""
                color: Kirigami.Theme.textColor
                font { family: "Roboto"; pixelSize: 22; underline: person.activeFocus }
            }
            MouseArea { anchors.fill: parent; onClicked: { userListView.currentIndex = person.index; userListView.userSelected() } }
            Accessible.name: person.model.realName || person.model.name || ""
            Accessible.role: Accessible.Button
        }
        Keys.onEscapePressed: userSelected()
        Keys.onEnterPressed: userSelected()
        Keys.onReturnPressed: userSelected()
    }

    ColumnLayout {
        id: prompts
        anchors { top: parent.verticalCenter; topMargin: Kirigami.Units.largeSpacing; left: parent.left; right: parent.right; bottom: parent.bottom }
        Text {
            id: notificationsLabel
            Layout.maximumWidth: 360
            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            color: Kirigami.Theme.textColor
            font { family: "Roboto"; pixelSize: 15 }
            visible: text !== ""
            SequentialAnimation {
                id: bounceAnimation
                NumberAnimation { target: notificationsLabel; property: "scale"; from: 1; to: 1.1; duration: 150; easing.type: Easing.OutQuad }
                NumberAnimation { target: notificationsLabel; property: "scale"; from: 1.1; to: 1; duration: 150; easing.type: Easing.InQuad }
            }
        }
        ColumnLayout {
            Layout.minimumHeight: implicitHeight
            Layout.maximumHeight: Kirigami.Units.gridUnit * 10
            Layout.maximumWidth: 360
            Layout.alignment: Qt.AlignHCenter
            ColumnLayout {
                id: innerLayout
                Layout.alignment: Qt.AlignHCenter
                Layout.fillWidth: true
            }
            Item { Layout.fillHeight: true }
        }
        Item {
            Layout.alignment: Qt.AlignHCenter
            implicitHeight: actionItemsLayout.implicitHeight
            implicitWidth: actionItemsLayout.implicitWidth
            Row {
                id: actionItemsLayout
                anchors.verticalCenter: parent.top
                spacing: 20
            }
        }
        Item { Layout.fillHeight: true }
    }
}
