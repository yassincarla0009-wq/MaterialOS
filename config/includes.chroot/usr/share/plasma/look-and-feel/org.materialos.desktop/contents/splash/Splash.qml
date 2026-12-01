// Material OS startup screen: the "M" tile breathes while the desktop loads.
import QtQuick

Rectangle {
    id: root
    color: "#141218"
    property int stage          // set by ksplashqml, 1..6
    onStageChanged: if (stage === 6) leave.start()

    Item {
        id: middle
        anchors.centerIn: parent
        width: 240; height: 220
        Rectangle {
            id: tile
            anchors.horizontalCenter: parent.horizontalCenter
            width: 120; height: 120
            color: "#D0BCFF"
            radius: 36
            SequentialAnimation on radius {
                loops: Animation.Infinite
                NumberAnimation { to: 60; duration: 900; easing.type: Easing.InOutCubic }
                NumberAnimation { to: 36; duration: 900; easing.type: Easing.InOutCubic }
            }
            Text { anchors.centerIn: parent; text: "M"; color: "#4F378B"; font { family: "Roboto"; pixelSize: 72; weight: Font.Bold } }
        }
        Rectangle {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
            width: 180; height: 6; radius: 3
            color: "#36343B"
            Rectangle {
                width: parent.width * Math.min(1, root.stage / 6); height: 6; radius: 3
                color: "#D0BCFF"
                Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
            }
        }
    }
    ParallelAnimation {
        id: leave
        NumberAnimation { target: middle; property: "opacity"; to: 0; duration: 250 }
        NumberAnimation { target: middle; property: "scale"; to: 1.1; duration: 250; easing.type: Easing.InCubic }
    }
}
